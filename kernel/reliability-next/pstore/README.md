# pstore/ram：避免 ramoops 覆盖 initrd 页

**v2 已投；v3 有 1 个未解反例。** 只有 bootconfig、没有 cpio 时，裁尾可使 `initrd_end == initrd_start`。旧草稿过早返回，早探测和清指针后的首次模块探测都可能注册重叠的 ramoops。**B2 最小修订已独立落盘：** [候选与 QEMU 报告](reports/pstore-b2-20270101.md) 只把首次判空从 `end <= start` 改成 `end < start`；QEMU arm64 已证旧条件漏检、新条件早/晚 probe 均拒绝，**未上机、未部署、未外发**。历史 [QEMU 对照](../../upstream/reports/artifacts/vk216-p0-review-20261231/README.md#L14-L25) 仍单独保留，不与 B2 新样本混计。

## B2 候选（2027-01-01）

- [最小 delta 与 QEMU 报告](reports/pstore-b2-20270101.md)：相对 v3 仅把 `initrd_phys_range_locked()` 的首次 `end <= start` 改成 `end < start`。
- [独立候选补丁](drafts/pstore-b2-20270101/0001-initramfs-preserve-pure-bootconfig-range.patch) 与 [原始串口/DTB/SHA 证据](reports/artifacts/pstore-b2-20270101/)；覆盖旧/新纯 bootconfig、cpio 尾部、`retain_initrd`、非重叠、无 initrd，以及早期和解包后首次模块 probe。
- 可复跑入口：[`qemu-b2-matrix.py`](scripts/qemu-b2-matrix.py)；本轮实际使用相同配方生成 18 份串口日志。
- 结论是 **QEMU 已证；未上机、未部署、未外发**。`DEBUG_VIRTUAL`/`PHYS_ADDR_MAX` 溢出和真实设备行为仍未证实。

## 草稿和证据

- [v2 的 5 + 11 项评审](reports/pstore-ram-initrd-overlap-v2-sashiko-triage-20261230.md) · [B1 逐项复核](drafts/pstore-review-b1-20261231/README.md) · [回复 1/2](drafts/pstore-review-b1-20261231/reply-v2-1-initrd.txt) · [回复 2/2](drafts/pstore-review-b1-20261231/reply-v2-2-ramoops.txt) · [v3 变更说明](drafts/pstore-review-b1-20261231/v3-changes.txt)。
- [vk213 逐区跳过](reports/vk213-pstore-guard-20261226.md)及[正反对照](reports/artifacts/vk213-pstore-guard-20261226/)不是 v3 验收。[vk214 整块拒绝](reports/vk214-pstore-v3-20261230.md)有[准备记录](reports/artifacts/vk214-pstore-v3-prep-20261230/summary.md)及三种 DT 的历史读回，不能证明纯 bootconfig 修订或日用硬件回归。取证通道另归 [forensic](../../../forensic/)。

## 保留原位的输入

| 原件 | 路径约束 |
|---|---|
| B1 [0001 initrd](../../general/drafts/pstore-review-b1-20261231/0001-initrd-save-page-range.patch) → [0002 ramoops](../../general/drafts/pstore-review-b1-20261231/0002-ramoops-refuse-overlap.patch) | 迁出前须同时让 [blob-drift 根发现](../../upstream/scripts/upstream-blob-drift.sh#L67-L76)覆盖新层级、验证系列不漏不重，并为 [P0 对象命令](../../upstream/reports/artifacts/vk216-p0-review-20261231/qemu-objects.txt)的两轮取件提供新路径重放入口。历史命令不改。 |
| [v2 投递快照](../../general/drafts/pstore-ram-initrd-overlap-v2-20261226/SHA256SUMS) · [v3 单枚原件](../../general/drafts/pstore-ram-initrd-overlap-v3-20261230/0001-local-hardening-v3.patch) · [7.4 QEMU](../../general/reports/artifacts/pstore-initrd-v3-qemu-20261230/summary.md) | v2 有独立投递指纹；[H00](../../build/reports/artifacts/daily-elden-20261231T020934Z/H00/source.tsv#L37-L43)按路径和 SHA 固定 V3 和 PLAN，后者[直接引用 QEMU 摘要](../../build/drafts/vk214-daily-acceptance.md#L232)。 |
| [vk213 真机证据](../../general/reports/artifacts/vk213-ondevice-20261226/) | [去重审计](../../../device/reports/artifacts/repo-slim-audit-20261230/candidates-duplicates.tsv#L832-L833)记录两轮日志路径及摘要，整组保留。 |
| [vk214 真机证据](../../general/reports/artifacts/vk214-ondevice-20261230/summary.md) | [H01](../../build/reports/artifacts/daily-elden-20261230T044140Z/H01/matches.tsv#L2-L31)和 [H03](../../build/reports/artifacts/daily-elden-20261230T044140Z/H03/raw.tsv#L40-L45)记录三臂路径、摘要；[H07](../../build/reports/artifacts/daily-elden-20261230T044140Z/H07/verify.sh#L134)按路径读生产 DT 日志。 |

## 下一步验收与投递

1. B2 的离线候选和 QEMU 矩阵已完成；剩余边界是 `DEBUG_VIRTUAL`/`PHYS_ADDR_MAX` 溢出、不同 bootloader 传参、真机保留/bootconfig 尾部/晚 probe。真机验证需另行授权，不能把本报告当作已修复或硬件回归。
2. [v2 发信记录](../../upstream/versions/send-log.tsv#L102)不授权新稿。两枚拆件缺本人 DCO；按[上游流程](../../upstream/README.md)复核署名来源、披露和[正文](../../upstream/scripts/msg-style-check.py)，经用户二次核对后才走[投递门](../../upstream/scripts/send-gate.sh)。

[M2 迁移核对与回滚](reports/layout-m2-20261231.md)
