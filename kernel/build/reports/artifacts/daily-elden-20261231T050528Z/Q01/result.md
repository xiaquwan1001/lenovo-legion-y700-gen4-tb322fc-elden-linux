# Q01 10/10

elden-20261231T050528Z · a5148e0bf9 · [vk218](../B01/identity.tsv) · 主机，无设备 boot_id。

[实测矩阵](matrix.tsv)；[启动](replay-commands.sh) 和[串口复核](check.py.txt) 均 rc=0。全链 4/4、5 个重叠窗口均拒绝注册、分离窗口注册 1，尾部配置 19 字节 3 节点。仅 NEG 触发解包错误和 Oops，重复串口行不重复计次。kdump 671088640/0 字节，两次 RESULT=OK。仅 virt；ABL、BT、显示需上机。

[本轮复核与日志摘要](../recheck.txt)。
