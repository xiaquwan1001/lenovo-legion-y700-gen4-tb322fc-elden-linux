# 内核投稿

[send-gate.sh](scripts/send-gate.sh) 读取系列目录的 `SEND.conf`。[投前检查](scripts/send/preflight.sh)、同版批准和[投递频率](scripts/send/rate.py)是独立检查。`send` 默认预演，`--yes` 才实发。补丁核对本人 DCO，**不代签**。外发前展示定稿与收件人，须本人明确同意；[普通原线程回信](reports/mail-reply-gate-decision-20270101.md#普通回信一次确认)同版确认一次，机检过期只复验。须本人报送的发现不代发。

- [邮件通道与归档](../../upstream/etiquette/upstream-mail-ustc/SKILL.md) · [评审反馈](../../upstream/etiquette/upstream-kernel-style/SKILL.md) · [投递记录](versions/send-log.tsv)
- [MSM cover 样例](https://lore.kernel.org/linux-arm-msm/20261102190010.720443-1-robin.clark@oss.qualcomm.com)：依赖在首行，各版 changelog 附线程 Link，末尾保留 diffstat 和 `base-commit:`，To/Cc 每行一个地址。

## 容易误判的结果

- 对 Git 已跟踪的补丁，checkpatch 按文件名读取可能当作源码，漏查标题、签署和 Fixes；投前检查从 stdin 喂入（#725）。
- lore 挑战页对不存在的 Message-ID 也可能返回 200；归档看 `t.mbox.gz` 或 raw 正文（#444、#457）。
- [草稿发现](scripts/upstream-blob-drift.sh)的 `SERIES_ROOTS` 是替换而非追加，不改变日志搜索范围。[批准记录](scripts/send/approval.sh)按系列名查找、再按原路径验指纹；不同子系统可能重名，搬目录不继承批准。叠层和硬链接见[回归测试](scripts/tests/test-kernel-layout.py)。
