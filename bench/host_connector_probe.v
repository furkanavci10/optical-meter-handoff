`timescale 1ns/1ps
module host_connector_probe;
    reg sys_clk=0;
    reg in_valid=0, in_ready=1, in_end=0;
    reg [7:0] in_byte=0;
    reg out_valid=0, out_ready=1, out_control=0;
    reg [7:0] out_byte=0;
    integer mode, board_tick=0;
    integer close_end=-1, completion_end=-1, held_cycles=0;
    integer initial_slot_requests=1;
    integer third_open_eop=-1;
    integer lane_strobes_while_held=0;
    reg [15:0] next_ticket=16'hfff1;
    reg legacy_lane_strobe=0;
    reg recovered_lane_strobe=0;
    reg lane_clk=0, lane_running=1;
    always #9 if (lane_running) lane_clk=~lane_clk;
    always @(posedge sys_clk)
        if (out_valid && !out_ready && legacy_lane_strobe && recovered_lane_strobe)
            lane_strobes_while_held=lane_strobes_while_held+1;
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
    task admit_new;
        begin
            send(8'h31,0);
            send(next_ticket[7:0],0); send(next_ticket[15:8],0);
            send(8'h08,0); send(next_ticket[7:0],0); send(8'h00,0);
            send(8'h60,0); send(8'h60,0); send(8'h60,0); send(8'h60,0);
            send(8'h59,0); send(8'h37,0); send(8'hea,0); send(8'hd1,1);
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
        if (mode==4) begin
            admit_new;
            initial_slot_requests=initial_slot_requests+1;
            next_ticket=16'hfff2;
            admit_new;
            third_open_eop=board_tick;
            initial_slot_requests=initial_slot_requests+1;
        end
        @(negedge sys_clk);
        if (mode==2 || mode==4) begin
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
        if (mode==4) begin
            fork
                old_completion(1);
                begin
                    repeat (3) @(negedge sys_clk);
                    lane_running=0;
                    legacy_lane_strobe=1;
                    recovered_lane_strobe=1;
                    repeat (8) @(negedge sys_clk);
                    lane_running=1;
                    repeat (2) @(negedge sys_clk);
                    recovered_lane_strobe=0;
                    legacy_lane_strobe=0;
                end
            join
        end else old_completion(mode!=3);
        @(negedge sys_clk);
        out_ready=1;
        @(negedge sys_clk);
        if ((mode==2 || mode==4) && (held_cycles==0 || out_byte!==8'h91))
            $finish_and_return(3);
        if (close_end<0 || completion_end<=close_end)
            $finish_and_return(4);
        $display("connector=%0d close_eop=%0d completion_eop=%0d preheld_body_clocks=%0d aborted_open=%0d",
                 mode,close_end,completion_end,held_cycles,mode==3);
        if (mode==4) begin
            if (initial_slot_requests!=3 || lane_strobes_while_held!=10
                || third_open_eop<0 || completion_end<=third_open_eop)
                $finish_and_return(5);
            $display("compound open_lifetimes=%0d third_open_eop=%0d held_input_cycles=%0d nonce=%04x",
                     initial_slot_requests,third_open_eop,lane_strobes_while_held,16'h0472);
        end
        $finish;
    end
endmodule
