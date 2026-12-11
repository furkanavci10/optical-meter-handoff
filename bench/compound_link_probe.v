`timescale 1ns/1ps
module compound_link_probe;
    reg sys_clk=0, lane_clk=0, lane_running=1;
    reg in_valid=0, in_end=0;
    reg [7:0] in_data=0;
    reg a_valid=0, a_sop=0, b_valid=0, b_sop=0;
    reg [7:0] a_data=0, b_data=0;
    reg out_valid=0, out_ready=1;
    reg [7:0] out_data=8'h91;
    reg lane_lost=0, monitor_done=0;
    reg [15:0] affected_nonce=16'h0472;
    reg [7:0] a_frames [0:443];
    reg [7:0] b_frames [0:443];
    integer t=0, a_octets=0, b_octets=0, a_new_strobes=0, b_new_strobes=0;
    integer old_open=-1, old_sop=-1, old_close=-1, next_open=-1, new_open=-1;
    integer stopped=-1, replay_at=-1, held=0, a_index=0, b_index=0;
    integer p;
    always #25 sys_clk=~sys_clk;
    always #9 if(lane_running) lane_clk=~lane_clk;
    always @(posedge sys_clk) begin
        t=t+1;
        if(a_valid) begin
            if(a_octets==0 && a_sop) old_sop=t;
            a_octets=a_octets+1;
            if(out_valid && !out_ready) a_new_strobes=a_new_strobes+1;
        end
        if(out_valid && !out_ready) held=held+1;
    end
    always @(posedge lane_clk) if(b_valid) begin
        b_octets=b_octets+1;
        if(out_valid && !out_ready) b_new_strobes=b_new_strobes+1;
    end
    task send;
        input [7:0] value;
        input last;
        begin
            @(negedge sys_clk);
            in_data=value;
            in_valid=1;
            in_end=last;
            @(negedge sys_clk);
            in_valid=0;
        end
    endtask
    task command;
        input [7:0] opcode;
        input [7:0] epoch;
        input [15:0] id;
        input [15:0] ticket;
        begin
            send(opcode,0);
            send(ticket[7:0],0); send(ticket[15:8],0); send(epoch,0);
            send(id[7:0],0); send(id[15:8],0);
            send(8'h60,0); send(8'h60,0); send(8'h60,0); send(8'h60,0);
            send(8'h59,0); send(8'h37,0); send(8'hea,0); send(8'hd1,1);
        end
    endtask
    task replay_completion;
        begin
            send(8'h33,0); send(8'h03,0); send(8'h03,0); send(8'h07,0);
            send(8'hff,0); send(8'hff,0); send(8'h00,0);
            send(affected_nonce[7:0],0); send(affected_nonce[15:8],1);
        end
    endtask
    initial begin
        $dumpfile("build/compound.vcd");
        $dumpvars(1,compound_link_probe);
        $readmemh("wire/legacy-equal.mem",a_frames,0,110);
        $readmemh("wire/legacy-equal.mem",b_frames,0,110);
        $readmemh("wire/common-1-e3.mem",a_frames,111,221);
        $readmemh("wire/common-2-e3.mem",a_frames,222,332);
        $readmemh("wire/common-3-e3.mem",a_frames,333,443);
        $readmemh("wire/common-1-e3.mem",b_frames,111,221);
        $readmemh("wire/common-2-e3.mem",b_frames,222,332);
        $readmemh("wire/common-3-e3.mem",b_frames,333,443);
        command(8'h31,7,16'hffff,16'hfff0);
        old_open=t;
        fork
            begin
                for(a_index=0;a_index<444;a_index=a_index+1) begin
                    repeat(3) @(negedge sys_clk);
                    a_valid=1;
                    a_sop=a_index%111==0;
                    a_data=a_frames[a_index];
                    @(negedge sys_clk);
                    a_valid=0;
                end
            end
            begin
                for(b_index=0;b_index<444;b_index=b_index+1) begin
                    repeat(5) @(negedge lane_clk);
                    b_valid=1;
                    b_sop=b_index%111==0;
                    b_data=b_frames[b_index];
                    @(negedge lane_clk);
                    b_valid=0;
                end
            end
        join
        command(8'h32,7,16'hffff,16'hfff0);
        old_close=t;
        @(negedge sys_clk);
        out_valid=1;
        command(8'h31,8,0,16'hfff1);
        next_open=t;
        command(8'h31,8,16'hffff,16'hfff2);
        new_open=t;
        @(negedge sys_clk);
        out_ready=0;
        fork
            begin
                repeat(2) @(negedge sys_clk);
                lane_running=0;
                lane_lost=1;
                monitor_done=1;
                stopped=t;
                repeat(8) @(negedge sys_clk);
                lane_lost=0;
                lane_running=1;
                replay_completion;
                replay_at=t;
            end
            begin
                for(p=0;p<6;p=p+1) begin
                    repeat(3) @(negedge sys_clk);
                    a_valid=1;
                    a_sop=(p==0);
                    case(p)
                        0: a_data=8'h7e;
                        1: a_data=8'h03;
                        2: a_data=8'h08;
                        3,4: a_data=8'hff;
                        default: a_data=8'h00;
                    endcase
                    @(negedge sys_clk);
                    a_valid=0;
                end
            end
            begin
                repeat(30) @(negedge lane_clk);
                b_valid=1;
                b_sop=1;
                b_data=8'h7e;
                @(negedge lane_clk);
                b_valid=0;
            end
            begin
                repeat(28) @(negedge sys_clk);
                out_ready=1;
            end
        join
        if(old_sop<=old_open || old_close-old_sop<980 || old_close-old_sop>1960)
            $finish_and_return(1);
        if(a_octets!=450 || b_octets!=445 || held!=28 || a_new_strobes<2 || b_new_strobes!=1)
            $finish_and_return(2);
        if(!(next_open<new_open && new_open<stopped && stopped<replay_at) || !monitor_done || out_data!==8'h91)
            $finish_and_return(3);
        $display("compound old_open=%0d first_sop=%0d close=%0d third_open=%0d replay_eop=%0d held=%0d transferred_while_held=%0d/%0d reused_id=ffff old_epoch=07 new_epoch=08",
                 old_open,old_sop,old_close,new_open,replay_at,held,a_new_strobes,b_new_strobes);
        $finish;
    end
    initial begin
        #300000;
        $finish_and_return(4);
    end
endmodule
