`timescale 1ns/1ps
module host_connector_probe;
    reg sys_clk=0;
    reg in_valid=0, in_ready=1, in_end=0;
    reg [7:0] in_byte=0;
    reg out_valid=0, out_ready=1, out_control=0;
    reg [7:0] out_byte=0;
    integer mode, board_tick=0;
    integer close_end=-1, completion_end=-1, held_cycles=0;
    always #25 sys_clk=~sys_clk;
    always @(posedge sys_clk) begin
        board_tick=board_tick+1;
        if (out_valid && !out_ready) held_cycles=held_cycles+1;
    end
    task send;
        input [7:0] value;
        input last;
        begin
            repeat(2) @(negedge sys_clk);
            in_valid=1;
            in_byte=value;
            in_end=last;
            @(posedge sys_clk);
            #1;
            if (!in_ready) $finish_and_return(2);
            @(negedge sys_clk);
            in_valid=0;
        end
    endtask
    task close_report;
        begin
            send(8'h32,0);
            send(8'hf0,0); send(8'hff,0);
            send(8'h07,0); send(8'hff,0); send(8'hff,0);
            send(8'h60,0); send(8'h60,0); send(8'h60,0); send(8'h60,0);
            send(8'h59,0); send(8'h37,0); send(8'hea,0); send(8'hd1,1);
            close_end=board_tick;
        end
    endtask
    task old_completion;
        input certified;
        begin
            send(8'h33,0);
            send(certified?8'h03:8'h01,0);
            send(8'h03,0); send(8'h07,0); send(8'hff,0); send(8'hff,0);
            send(8'h00,0); send(8'h72,0); send(8'h04,1);
            completion_end=board_tick;
        end
    endtask

    initial begin
        if (!$value$plusargs("connector_case=%d",mode)) $finish_and_return(1);
        $dumpfile("build/connector.vcd");
        $dumpvars(1,host_connector_probe);
        close_report;
        @(negedge sys_clk);
        if (mode==2) begin
            out_valid=1;
            out_ready=0;
            out_control=0;
            out_byte=8'h91;
        end
        if (mode==3) begin
            send(8'h31,0);
            send(8'h44,0);
            send(8'h3f,1);
        end
        old_completion(mode!=3);
        @(negedge sys_clk);
        out_ready=1;
        @(negedge sys_clk);
        if (mode==2 && (held_cycles==0 || out_byte!==8'h91))
            $finish_and_return(3);
        if (close_end<0 || completion_end<=close_end)
            $finish_and_return(4);
        $display("connector=%0d close_eop=%0d completion_eop=%0d preheld_body_clocks=%0d aborted_open=%0d",
                 mode,close_end,completion_end,held_cycles,mode==3);
        $finish;
    end
endmodule
