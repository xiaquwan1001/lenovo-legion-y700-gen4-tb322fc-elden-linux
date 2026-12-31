# Q01 10/10

elden-20261231T004626Z · 仓库 77a59b0753 · vk216 · [内核、UTS 与成品摘要](../B01/identity.tsv) · 主机复核，无设备 boot_id。

[全新十臂](matrix.tsv) [执行](replay-commands.sh) rc=0，[核串口](check.py.txt) rc=0。全链 4/4，guard 5/5 进入 /init 且无注册，单独放置仅注册一次；仅撤 v3 的阴性先 invalid magic 再 Oops（14 行解包失败并非 14 组实验）。尾部 bootconfig 19 字节、3 节点，kdump 正负 671088640/0 字节、iomem 1/0，皆 OK。仅 virt，ABL、用户态、屏幕和外设需上机。
