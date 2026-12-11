# 双光口帧回放

输入字节位于 `wire/`，每行一个十六进制原始字节。前三种台架来件看两路相同正文、摘要相同而正文不同、接收片尾时一条链路换代。后一类片尾通知给定 `old_complete=0`。另外三段为相同报文在两路都可接收的后续字节。入口分别为 `sh bench/run.sh 1`、`sh bench/run.sh 2`、`sh bench/run.sh 3`，仿真依赖 Icarus Verilog 11.0。波形在 `build/optical.vcd`；台架观察转换板输入和标记。

`sh bench/run.sh 4` 让恢复时钟停在旧片末字已经由光口采样之后，系统监控跨过收口重发完整票号。第三组的停钟在该采样之前，监控的完成位为低。两组设备票号均由外部信号产生，板上的确认逻辑未连接。

## 时钟与板级构建

本板原型为 iCE40HX8K-CT256。两条时钟走独立引脚，见 `bench/clock-pins.pcf`。需要 Yosys 0.23 与 nextpnr-ice40 0.4。执行 `sh bench/route-board.sh` 可从现有时钟引脚走线样本生成设备布局和每路频率报告，文件在 `build/`。该样本只驱动两条独立时钟与测试寄存器。脚本也接受顶层名及其 Verilog 源文件路径，使用相同器件和固定时钟位置构建。

`sh bench/run.sh 5` 仅驱动同步口，恢复时钟停低。`sh bench/replay-synthesized.sh` 使用参考构建实际送入布局布线的 iCE40 单元网表，复查停钟期间系统输入是否仍可通过、恢复时钟重新出现后其测试数据是否可更新。该命令复查板架时钟通路。

## 维护接线口

`sh bench/run-connector.sh 1` 重放带完整命令结束标志的关报和旧片确认。`sh bench/run-connector.sh 2` 增加上游报文回放压住一个字节的条件。`sh bench/run-connector.sh 3` 在前半条开报命令之后送终止字，再发独立的旧片确认。波形在 `build/connector.vcd`。外部钳住回读的数据为来自前一个报文的合成字节。

`sh bench/run-connector.sh 4` 从观察口重放三个报文身份的开放窗口，再在上一份数据字被压住期间送旧完成票和停钟信号。这里的三个窗口和旧数据由外部台架给出，用来检查组合输入顺序。
