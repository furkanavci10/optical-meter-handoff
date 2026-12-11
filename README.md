# 双光口帧回放

输入字节位于 `wire/`，每行一个十六进制原始字节。前三种台架来件看两路相同正文、摘要相同而正文不同、接收片尾时一条链路换代。后一类片尾通知给定 `old_complete=0`。另外三段为相同报文在两路都可接收的后续字节。入口分别为 `sh bench/run.sh 1`、`sh bench/run.sh 2`、`sh bench/run.sh 3`，仿真依赖 Icarus Verilog 11.0。波形在 `build/optical.vcd`；台架观察转换板输入和标记。
