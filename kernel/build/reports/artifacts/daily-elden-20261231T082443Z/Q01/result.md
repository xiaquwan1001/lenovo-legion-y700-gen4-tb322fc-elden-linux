# Q01 10/10

elden-20261231T082443Z · 5b7d972df3 · [vk218 制品](../B01/identity.tsv)，仅 virt，无设备 boot_id。08:26–08:29 UTC 新目录[重放](replay-commands.sh)；[串口复算](check.py.txt) rc=0，[矩阵](matrix.tsv) 逐字一致，SHA-256 617c514730a922304c0e1582dff64d4567ce21abf88743d5b75393e52c9ce1cb。原始命中行数含重复打印。

全链 4/4；root、reserved、retain、边界页及 bootconfig 尾部均拒绝重叠，未注册，进入 /init；尾部解析 19 字节 3 节点。分离区正常注册。仅去 guard 的 NEG 报 invalid magic 并崩溃，不部署。kdump 保留区正负例分别 671088640/0 字节、iomem 1/0 行，均 RESULT=OK。ABL、显示、功耗和外设需上机。
