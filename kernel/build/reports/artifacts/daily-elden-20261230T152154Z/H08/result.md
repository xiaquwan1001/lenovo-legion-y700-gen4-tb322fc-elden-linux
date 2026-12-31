# H08 1/1

elden-20261230T152154Z · vk216 · [成品身份](../B01/identity.tsv) · [本次重放与编译复核](../recheck.txt) · 无真机 boot_id（主机项）。

17 路径 + [24 份原始增量及两枚板级修正](../B01/series.tsv)；全量 dtbs，无新增诊断，152/152 读回，APSS 禁用，8 核保留 perf、撤 OPP/ICC，旧配置仅换 LOCALVERSION。相对 vk215 只变 elden DTS，schema 存量问题沿用[原分析](../../daily-elden-20261230T044140Z/H08/result.md)。共享 DTS 不带地址。本地仅允许核验同机锁定状态、原始快照摘要、设备型号和序列后取 [ODM 属性](../../../../../wifi-bt/scripts/elden-bt-identity.py)，生成 0600 临时输入；不取旧 DT 或 Android 设置，须在控制器报告缺地址后才允许配置，不证明全球唯一。
