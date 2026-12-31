# Q01 10/10

elden-20261231T020934Z · 仓库 55ffcb044b · vk217 [内核及制品](../B01/identity.tsv) · 主机复核，无设备 boot_id。

[本次十臂](matrix.tsv) 逐件核输入摘要和 UTS，[执行](replay-commands.sh) 与[串口复核](check.py.txt) rc=0。全链 4/4，5 组重叠均拒绝且未注册，非重叠仅注册一次；尾部解析 19 字节 3 节点。NEG 先 invalid magic 后 Oops，重复日志不累计为多次实验。kdump 671088640/0 字节、iomem 1/0，均 RESULT=OK。仅 virt；ABL、双口 DSI、功耗和外设需上机。
