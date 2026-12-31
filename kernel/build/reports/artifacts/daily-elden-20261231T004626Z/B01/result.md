# B01 1/1

elden-20261231T004626Z · 仓库 77a59b0753 · vk216 · [内核、UTS 与成品摘要](../B01/identity.tsv) · 主机复核，无设备 boot_id。

[身份](identity.tsv) `96d921ef106f2c8ce5cc54f43b73b69dc1b6609cf5c6aee5edfbdf0d5c46ed8c`。针对**同一冻结成品**的用户态再验，不分配新 VK，不重编。空 index 从 BASE 按 [series](series.tsv) 逐步重建，26/26 tree 一致；[复核](../recheck.txt) 原两次 clean 构建日志与对象，[配置](final.config.txt) 与两树一致；assert-kernel-sane rc=0，重新 --stage 打包，1522 个模块逐个比原件路径、字节、模式和长度相同，tar 摘要不同。[O_DIRECT](assets.tsv) 9/9。

首次 --check 56/2，--gate 将 215、216 计入 src_missing：7.5 试迁 clone 自动复制两个同名 tag。核对 origin、两端完整对象后，仅在副本用一次带旧值的 update-ref 事务将两引用改名为 refs/imported/origin/tags/{vk215,vk216}，保留对象与原仓标签，不动工作树。逆事务对调命名空间并核原值。重查两行 clean/ok，--check rc=1（历史 54/0）、--gate rc=0（两项存量 FAIL），与建立 216 时逐字一致。无版本账、门禁或豁免变更。
