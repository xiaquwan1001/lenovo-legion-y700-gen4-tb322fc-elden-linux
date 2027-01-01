# #976 不同 LUN 跨启动可得到同一分区设备号

[B16 第一组的 LUN 0](../../reports/artifacts/h2-c1-early-lun-20270102/set1.txt#L13) 和[同设备的 LUN 1](../../reports/artifacts/h2-c1-early-lun-20270102/set1.txt#L105) 分别是 sda17、sdb17，但两次都是 259:0。另一反例只换虚拟设备序列，连盘符、diskseq 也都没变。相同 LABEL、PARTUUID、FS UUID 和文件内容来自整盘复制。三段照抄外部预期中的父盘摘要，旧核对器无法指出哪段挂错。

[核对器](../../scripts/h2_early_root.py#L55)在每段按挂载设备号对块节点、分区、父盘和 SCSI 路径；fd、分区 uevent 和父盘的 diskseq 只在同次比。跨启动按独立冻结的存储标识、控制器、LUN 和几何复算，不从盘符、hostN、diskseq 推断。缺父链不能归属；[回放](../../scripts/test-h2-early-lun.py)另保留[同位同标识副本不可区分的边界](../../reports/h2-c1-early-root-20270101.md#b16-双-lun-只读对照)。未上机。
