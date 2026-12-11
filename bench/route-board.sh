#!/bin/sh
set -eu
mkdir -p build
module=${1:-routing_probe}
file=${2:-bench/routing_probe.v}
yosys -Q -q -p "read_verilog $file; hierarchy -check -top $module; proc; select -assert-none t:\$dlatch t:\$adlatch; synth_ice40 -top $module -json build/board.json"
cat > build/clocks.py <<'CLOCKS'
ctx.addClock("sys_clk", 20)
ctx.addClock("lane_clk", 59)
CLOCKS
nextpnr-ice40 --hx8k --package ct256 --seed 121101 --json build/board.json \
    --pcf bench/clock-pins.pcf --pcf-allow-unconstrained \
    --pre-pack build/clocks.py \
    --report build/board-timing.json --asc build/board.asc > build/route.log 2>&1
grep -E 'Max frequency for clock|ICESTORM_LC:|ICESTORM_RAM:' build/route.log
test -s build/board-timing.json
test -s build/board.asc
