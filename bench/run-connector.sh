#!/bin/sh
set -eu
mkdir -p build
if [ "${1:-1}" = 5 ]; then
    iverilog -g2005 -s compound_link_probe -o build/compound bench/compound_link_probe.v
    vvp build/compound
    exit
fi
iverilog -g2005 -s host_connector_probe -o build/connector bench/host_connector_probe.v
vvp build/connector "+connector_case=${1:-1}"
