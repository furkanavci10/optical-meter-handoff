#!/bin/sh
set -eu
sh bench/route-board.sh
yosys -Q -q -p 'read_json build/board.json; write_verilog -noattr build/gates.v'
iverilog -g2005 -DNO_ICE40_DEFAULT_ASSIGNMENTS -s route_loop_tb -o build/route-loop /usr/share/yosys/ice40/cells_sim.v build/gates.v bench/route_loop_tb.v
vvp build/route-loop

