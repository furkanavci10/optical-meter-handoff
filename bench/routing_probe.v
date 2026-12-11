module routing_probe (
    input sys_clk,
    input lane_clk,
    input [1:0] sys_pads,
    input [1:0] lane_pads,
    output [1:0] sys_read,
    output [1:0] lane_read
);
    reg [1:0] first_sys, last_sys;
    reg [1:0] first_lane, last_lane;
    always @(posedge sys_clk) begin
        first_sys <= sys_pads;
        last_sys <= first_sys;
    end
    always @(posedge lane_clk) begin
        first_lane <= lane_pads;
        last_lane <= first_lane;
    end
    assign sys_read = last_sys;
    assign lane_read = last_lane;
endmodule
