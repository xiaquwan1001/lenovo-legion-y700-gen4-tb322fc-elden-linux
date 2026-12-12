# 第三十七轮（2026-12-06 UTC 下午）lane 表

> L0 = 本会话。开工核实：`scripts/recent-sessions.sh 3`、交接件 `.pi/plans/2026-12-06-第三十六轮-交接.md`、
> `scripts/check-doctor.sh --fast` = **FAIL=0 / WARN=3**（存量 C 类）。用户本轮授权原文：「开始新一轮任务。派子代理。可以发邮件，但是注意每个投递对象的频率」。

## lane 表

| lane | 类型 | 边界（只写这些） | gate | 依赖 | 资源槽 |
|---|---|---|---|---|---|
| **E** 发信 | L0 自做 | `patches/upstream/elden-dts-v10-delta-20261205/**`（SENT.md/sent 日志）、`versions/send-*.tsv`、`out/mail-20261206/**`、`reports/mail-round-20261206b.md` | `send-preflight.sh` + `send-rate.py --check` 当场 rc=0 + lore `t.mbox.gz` 200 ×2 | 无 | 邮件：UTC 日 1 投（本日仅此 1 封） |
| **W1** 工具口径 | worker | `scripts/bot-review-check.py`、`versions/bot-review-undelivered.tsv`（新建）、`reports/bot-review-undelivered-r37-20261206.md` | `bash .pi/plans/2026-12-06-第三十七轮/gate.sh W1` | 无 | 纯本地；lore 只在 `--verify` 时 1 req/s |
| **R1** 未核判读 | researcher（只读） | 只写 `reports/bot-review-class-c-r37-20261206.md` | 报告逐条 = 系列名 + 结论（已投/未投/拆件随大系列/不可判）+ 证据（MID 或 file:line） | 无 | lore 串行 1 req/s |
| **R3** ping 候选三道核对 | researcher（只读） | 只写 `reports/ping-candidates-r37-20261206.md` | 每条 = 地址核对/订阅/机器人反馈三绿 + 判定 PING/NO-PING + 建议发送日 | 无 | lore 1 req/s |
| **R2** 外部回复巡检 | researcher（只读） | 只写 `reports/comm-triage-r37-20261206.md` | 每条 = 对象 + 最后人类发言时间 + 球在谁 + 建议动作 | 无 | GitLab/lore 只读，1 req/s |

**互斥**：W1 只碰 `scripts/bot-review-check.py`；R1/R2 报告文件互不相同；E 只碰 delta 系列与发信台账。
**零外发范围**：W1/R1/R2 一律不发邮件、不投 MR、不写设备。

## W1 任务要点（现状读数，2026-12-06 13:5xZ 实测）

```
python3 scripts/bot-review-check.py --series-dir patches/upstream --offline
⇒ 未核 20 / 未投递 10 / rc=2
```

本轮要做的是把这 8 个「自述未投递」但工具仍判未核的系列摘出来（**不加新来源、不做语义猜测**）：
`ath12k-bdf-20261201`、`charger-icl-20261125`、`elden-dts-v10-delta-20261205`（今天 E lane 真发后应自动转已核，若发完仍判未投递要复查）、
`iris-rc5-20261130`、`m6-b5-v2-20261102`、`wayland-navigation-intent-20261129`、
`wcn7861-bt-binding-20261204`、`wcn7861-bt-v3-20261205`。

要求：
1. 每条必须有**证据指针**（文件:行 + 命中的原话），不允许只加关键字白名单而不打印证据。
2. `未投递` 与 `未核` 分列，`未投递` **不计** rc=2（与现有 10 条同口径）。
3. 自检新增覆盖：①命中 → 未投递；②证据行被删 ⇒ 退回未核（fail-closed）；③正面件（真有 MID）不受新规则影响。
4. 报告里写清「变异验证」：删掉新判据后哪条自检变红。

## R1 任务要点（类 C 8 条 + m-gic MID 查证）

类 C：`camss-drop-contiguous-20261113`、`camss-icc-20261031`、`dispcc-reset-v2-20261113`、
`m3-1-v5-dt-resend-20261102`、`m3-4-2026-10-13`、`phoc-im-keyboard-grab-2026-10-18`、
`wcn7861-bt-driver-20261205`、`wl2868c-driver-20261028`。
另：`m-gic-its-claim-20261024` README 记的 MID `20261024073343.795643-1-…` lore 404 ⇒ 找正确 MID 或判「记错」。

## R3 任务要点（2026-12-06 用户新指令）

静默 >7 天且最后发言是我方 ⇒ 允许 ping 一次，但先过三道核对（地址正确 / 已订阅 / 机器人反馈已读）；
applied / 被他人做掉 / 撤回 / 未投 / 被新版本取代 ⇒ NO-PING。候选 = `versions/send-log.tsv` 现算的 ≥7 d 清单。

## R2 任务要点

ATL `!368`/`!369`、droidloom `#106`、M 系列线程（M11 pstore、M8 mdss v6、D9、M2/P3）、`TASKS/HUMAN.md` C 类三条的现态。

## 收尾

`bash scripts/check-doctor.sh`（FAIL=0）、`python3 ~/.pi/agent/bin/docs-health --brief`（0 FAIL）、
`python3 scripts/reports-orphan-check.py --check`（0 孤儿）；E lane 的 SENT.md 落盘 + `send-rate.py --record`。
