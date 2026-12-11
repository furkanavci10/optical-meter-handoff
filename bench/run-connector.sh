#!/bin/sh
set -eu
mkdir -p build
iverilog -g2005 -s host_connector_probe -o build/connector bench/host_connector_probe.v
vvp build/connector "+connector_case=${1:-1}"
