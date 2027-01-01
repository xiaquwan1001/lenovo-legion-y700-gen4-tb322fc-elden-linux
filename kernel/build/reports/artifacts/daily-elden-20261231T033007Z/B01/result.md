# B01 1/1

elden-20261231T033007Z · 仓库 55ffcb044b · vk217 [内核及制品](../B01/identity.tsv) · 主机复核，无设备 boot_id。

[身份](identity.tsv) `342b5cb148b10735b80ffc05772546a114f629aa061c73eb2b33804c042b8ce5`。[重放](series.tsv) 27/27，独立租约树从 BASE 构建，13/9 槽申请，build-kernel.sh Image.gz dtbs modules 与仅撤 v3 三文件的 NEG Image 均 rc=0；[日志摘要和复核](../recheck.txt)，0 新增诊断。[配置](final.config.txt) 字节相同；assert-kernel-sane 用相对路径首检提示跳过 mtime，改绝对路径重判全项 rc=0。[O_DIRECT](assets.tsv) 9/9。身份表 --update 新增 1 修改 0，clean ok；--check=1（历史 54/0）、--gate=0（历史 2 FAIL），前后各自 cmp=0。
