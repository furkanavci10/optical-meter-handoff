`timescale 1ns/1ps

module optical_probe;
    reg sys_clk = 0;
    reg lane_clk = 0;
    reg lane_clock_enable = 1;
    reg lane0_valid = 0;
    reg lane1_valid = 0;
    reg lane0_sop = 0;
    reg lane1_sop = 0;
    reg lane_lost = 0;
    reg old_complete = 0;
    reg report_open = 0;
    reg report_close = 0;
    reg old_replay_valid = 0;
    reg old_ack_seen = 0;
    integer replay_after_close = 0;
    reg [7:0] wire0 = 0;
    reg [7:0] wire1 = 0;
    reg [11:0] nonce = 12'h472;
    reg [7:0] old_epoch = 3;
    reg [7:0] new_epoch = 4;
    reg [7:0] epoch0 = 3, epoch1 = 3;
    reg recovered_present = 1;
    integer monitor_was_complete = 0;
    reg [7:0] frame0 [0:443];
    reg [7:0] frame1 [0:443];
    integer mode;
    integer a,b,k;
    integer delta = 0;
    integer sent0 = 0;
    integer sent1 = 0;
    integer observed_end = 0;
    integer board_tick = 0;
    reg [31:0] digest0;
    reg [31:0] digest1;
    reg [15:0] residue0, residue1;
    integer frag, pos;
    function [15:0] update;
        input [15:0] incoming;
        input [7:0] current_octet;
        integer bit_index;
        reg [15:0] residue;
        begin
            residue=incoming^{current_octet,8'h00};
            for (bit_index=0;bit_index<8;bit_index=bit_index+1)
                residue=(residue<<1) ^ (residue[15]?16'h1021:16'h0);
            update=residue;
        end
    endfunction

    always #25 sys_clk=~sys_clk;
    always #9 begin
        if (lane_clock_enable) lane_clk=~lane_clk;
    end
    always @(posedge sys_clk) board_tick = board_tick + 1;
    always @(posedge lane_clk)
        if (lane1_valid && b==110) observed_end=1;

    initial begin
        #250000;
        $finish_and_return(7);
    end

    initial begin
        if (!$value$plusargs("case=%d", mode)) $finish_and_return(1);
        if (mode==5) begin
            recovered_present=0;
            lane_clock_enable=0;
        end
        $dumpfile("build/optical.vcd");
        $dumpvars(1,optical_probe);
        $readmemh("wire/legacy-equal.mem",frame0,0,110);
        if (mode==1) $readmemh("wire/legacy-equal.mem",frame1,0,110);
        else $readmemh("wire/alternate-same-digest.mem",frame1,0,110);
        $readmemh("wire/common-1-e3.mem",frame0,111,221);
        $readmemh("wire/common-2-e3.mem",frame0,222,332);
        $readmemh("wire/common-3-e3.mem",frame0,333,443);
        if (mode==3 || mode==4) $readmemh("wire/common-1-e4.mem",frame1,111,221);
        else $readmemh("wire/common-1-e3.mem",frame1,111,221);
        if (mode==3 || mode==4) $readmemh("wire/common-2-e4.mem",frame1,222,332);
        else $readmemh("wire/common-2-e3.mem",frame1,222,332);
        if (mode==3 || mode==4) $readmemh("wire/common-3-e4.mem",frame1,333,443);
        else $readmemh("wire/common-3-e3.mem",frame1,333,443);
        for (frag=0;frag<444;frag=frag+111) begin
            residue0=16'hffff;
            residue1=16'hffff;
            for (pos=frag+1;pos<frag+109;pos=pos+1) begin
                residue0=update(residue0,frame0[pos]);
                residue1=update(residue1,frame1[pos]);
            end
            if (residue0!=={frame0[frag+110],frame0[frag+109]}) $finish_and_return(9);
            if (residue1!=={frame1[frag+110],frame1[frag+109]}) $finish_and_return(10);
        end
        digest0 = {frame0[12],frame0[11],frame0[10],frame0[9]};
        digest1 = {frame1[12],frame1[11],frame1[10],frame1[9]};
        for (k=0; k<444; k=k+1)
            if (k%111>=13 && k%111<109 && frame0[k]!==frame1[k])
                delta=delta+1;
        repeat (2) @(negedge sys_clk);
        report_open=1;
        @(negedge sys_clk);
        report_open=0;
        fork
            begin
                for (a=0;a<444;a=a+1) begin
                    repeat (3) @(negedge sys_clk);
                    wire0 = frame0[a];
                    lane0_sop=a%111==0;
                    lane0_valid=1;
                    @(negedge sys_clk);
                    sent0=sent0+1;
                    lane0_valid=0;
                end
            end
            begin
                for (b=0;b<(mode==5 ? 0 : 444);b=b+1) begin
                    repeat (5) @(negedge lane_clk);
                    wire1 = frame1[b];
                    lane1_sop=b%111==0;
                    if ((mode==3 && b==110) || (mode==4 && b==111)) begin
                        lane_clock_enable=0;
                        @(negedge sys_clk);
                        lane_lost=1;
                        old_complete=mode==4;
                        monitor_was_complete=old_complete;
                        repeat (40) @(negedge sys_clk);
                        lane_lost=0;
                        lane_clock_enable=1;
                        epoch1=4;
                        if (mode==4) begin
                            // 该场景从暂停前已经采样的末字续到下一片。
                            lane1_valid=1;
                            @(negedge lane_clk);
                            sent1=sent1+1;
                            lane1_valid=0;
                        end
                    end else begin
                        lane1_valid=1;
                        @(negedge lane_clk);
                        sent1=sent1+1;
                        lane1_valid=0;
                    end
                end
            end
        join
        repeat (8) @(negedge sys_clk);
        report_close=1;
        if (mode==3 || mode==4) begin
            @(negedge sys_clk);
            report_close=0;
            old_replay_valid=1;
            if (nonce!=12'h472 || observed_end!=(mode==4) || old_epoch==new_epoch) $finish_and_return(8);
            repeat (3) @(negedge sys_clk);
            old_ack_seen=0;
            old_replay_valid=0;
            replay_after_close=1;
        end
        if (digest0 !== digest1 || sent0 != 444 || (mode==5 && sent1!=0)) $finish_and_return(2);
        if (mode==1 && delta!=0) $finish_and_return(3);
        if (mode!=1 && mode!=5 && delta==0) $finish_and_return(4);
        if (mode==3 && (sent1!=443 || observed_end!=0)) $finish_and_return(5);
        if (mode!=3 && mode!=5 && (sent1!=444 || observed_end!=1)) $finish_and_return(6);
        $display("case=%0d a=%0d b=%0d digest=%08x differing_bytes=%0d final_old_octet=%0d clock_tick=%0d replay_old_nonce=%0d monitor_old_complete=%0d",
                 mode,sent0,sent1,digest0,delta,observed_end,board_tick,replay_after_close,monitor_was_complete);
        $finish;
    end
    initial begin
        #110000;
        $finish_and_return(7);
    end
endmodule
