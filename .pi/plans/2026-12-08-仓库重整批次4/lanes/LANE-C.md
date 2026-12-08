# LANE C · 现态更正审计（reviewer，只读）
- 只写：`reports/doc-drift4-20261208.{md,tsv}`。
- 比对面：`INDEX.md §0`、`TASKS/README.md §0`、`TASKS/NEXT.md §4.0a`、`TASKS/UPSTREAM.md §7`、`TASKS/HUMAN.md`、`DEVICE/README.md §1.1` × 证据（最近 3 轮会话结论 + 最近 10 份 reports）。
- tsv 列：`path,line,kind,current,evidence,correct,fix`（kind ∈ stale/contradict/obsolete/dup）≥15 行；md 分「立即可改 / 需 L0 裁定 / 存量豁免」。
- 禁：不改任何 SSOT；不发信；不碰设备。
- 回报：≤15 行（条数分布、最重要的 3 条、判据命令）。
