#!/bin/sh
set -eu
mkdir -p build
iverilog -g2005 -s optical_probe -o build/optical bench/optical_probe.v
vvp build/optical "+case=${1:-1}"
