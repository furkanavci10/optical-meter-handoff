`timescale 1ns/1ps
module route_loop_tb;
    reg sys_clk=0, lane_clk=0, run_lane_clk=1;
    reg [1:0] sys_pads=0, lane_pads=0;
    wire [1:0] sys_read, lane_read;
    routing_probe pads(sys_clk,lane_clk,sys_pads,lane_pads,sys_read,lane_read);
    always #25 sys_clk=~sys_clk;
    always #9 if (run_lane_clk) lane_clk=~lane_clk;
    initial begin
        sys_pads=1; lane_pads=2;
        #101;
        if (sys_read!==1 || lane_read!==2) $finish_and_return(1);
        run_lane_clk=0;
        sys_pads=3; lane_pads=1;
        #101;
        if (sys_read!==3 || lane_read!==2) $finish_and_return(2);
        run_lane_clk=1;
        #81;
        if (lane_read!==1 || sys_read!==3) $finish_and_return(3);
        $display("bound netlist pin test sys_while_lane_stopped=3 held_lane_before_restart=2 resumed_lane=1");
        $finish;
    end
endmodule
