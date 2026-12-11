`timescale 1ns/1ps

module optical_probe;
    reg [7:0] lane0 [0:110];
    reg [7:0] lane1 [0:110];
    reg lane0_valid = 0;
    reg lane1_valid = 0;
    reg lane_lost = 0;
    reg old_complete = 0;
    reg [7:0] wire0 = 0;
    reg [7:0] wire1 = 0;
    integer mode;
    integer i;
    integer delta = 0;
    reg [31:0] digest0;
    reg [31:0] digest1;
    initial begin
        if (!$value$plusargs("case=%d", mode)) $finish_and_return(1);
        $dumpfile("build/optical.vcd");
        $dumpvars(1, optical_probe);
        $readmemh("wire/legacy-equal.mem",lane0);
        if (mode==1) $readmemh("wire/legacy-equal.mem",lane1);
        else $readmemh("wire/alternate-same-digest.mem",lane1);
        digest0 = {lane0[12],lane0[11],lane0[10],lane0[9]};
        digest1 = {lane1[12],lane1[11],lane1[10],lane1[9]};
        for (i=0; i<111; i=i+1) begin
            lane0_valid=1;
            lane1_valid=1;
            wire0=lane0[i];
            wire1=lane1[i];
            if (i>=13 && i<109 && wire0!==wire1) delta=delta+1;
            if (i==109 && mode==3) lane_lost=1;
            #1;
            lane0_valid=0;
            lane1_valid=0;
            #3;
        end
        if (digest0 !== digest1) $finish_and_return(2);
        if (mode==1 && delta!=0) $finish_and_return(3);
        if (mode!=1 && delta==0) $finish_and_return(4);
        $display("case=%0d whole_digest_a=%08x whole_digest_b=%08x differing_payload_bytes=%0d lane_cut=%0d old_complete=%0d",
                 mode,digest0,digest1,delta,lane_lost,old_complete);
        $finish;
    end
endmodule
