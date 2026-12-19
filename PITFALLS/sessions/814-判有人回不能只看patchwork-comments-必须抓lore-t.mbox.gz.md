## #814 判「有没有人回」不能只看 patchwork comments；必须抓 `lore.kernel.org/all/<MID>/t.mbox.gz`

**现象（2026-12-01）**：Konrad Dybcio 对 T82 0001 `pcie vdda-supply` 的拒信（`<b03f2c03-821e-428c-9ea7-8556c62dc9e5@oss.qualcomm.com>`）在 **linux-pci / devicetree / linux-arm-msm 三个 patchwork 实例的 patch comments 全为 0**——按「patchwork 无回复 = 静默」判会漏掉一封直接的拒绝表态。回信只在 **lore 线程**可见：`lore.kernel.org/all/<我方 MID>/t.mbox.gz`（本次 8199 B）里有原 patch + Konrad 回信共 2 封。

**成因**：patchwork 的 comments 字段只收录在 patchwork 网页上留的评论，**邮件列表回帖不进 comments**；cover letter / 单件 patch 的回复状态 = lore 线程才全。

**判据（下次照做）**

- 判某件在飞补丁「有没有人回」：直接
  `curl -sSL 'https://lore.kernel.org/all/<MID>/t.mbox.gz' | zcat | grep -c '^From '`（>1 = 有回帖；再 `grep '^(Subject|From):'` 看是谁）。
- patchwork 只用来查 `state`/`commit_ref`/`events`（#M11 事件 API 口径），**不**用来判有无人类回复。
- 例外：lore 被 Anubis/403 挡时按「未复核」记台账（如 2026-12-02 的 0002/0003），不要拿 patchwork comments=0 顶替。

**同族**：#724（查缺口必须查维护者树）、M11 事件 API 更正（patchwork events 可用）、T82 处置 `archive/20261219-reports-old/reject-handling-20261201.md`。
