# PLAN: lane-comms-monitor — 2026-12-08

> 判类 = **B（工程面，常设 lane，每轮必派）**。来源 = `reports/paradigm-migration-inventory-20261208.md` §1 行 `D10`。
> 本文件只登记该 B 项的剩余工程动作；本次迁移轮不动 `TASKS/` 下任何文件（指针行由 Lane E 统一处理）。
> 本 lane 的**产出** = `TASKS/UPSTREAM.md` §7 台账的「静默天数 / 阶段」心跳源（报告 §1 D10 行原话）。

## 1. 现状一句话

常设通信巡检（邮件 INBOX / lore / patchwork 与 Mobian·phosh GitLab），口径 **「只读：不回复、不外发、不推 MR」**；
最近轮次 r40–r46（2026-12-06T14:52Z → 2026-12-07T04:10Z）以「六面零增量 + `Sent` 窗内 0（零外发证据）」为主，
`bot-review` 自 r40 起 `rc=0`（71 目标 / 未核 0 / 未处理 0）。

## 2. 开放项清单

- ① 邮件 INBOX 增量 + lore/patchwork 归档复核（口径 = 维护者树或 linux-next 内容级，**不看 `commit_ref` 空值**）。源：`TASKS/dim/D10.md` L7 开放项①。
- ② Mobian：`mobian1/droid-juicer` MR/issue、`Mobian-team/mobian-recipes`、我方 MR 是否有人回复。源：同 L7 开放项②。
- ③ phosh/phoc（gitlab.gnome.org）我方 MR 材料推送前置与上游 #302 状态。源：同 L7 开放项③。
- ④ 只读纪律硬线：不回复、不外发、不推 MR。源：同 L7 开放项④。
- ⑤ **机器人评审纳入每轮**（用户 2026-12-02 要求）：命中 `[High]` 当轮处理。源：`TASKS/dim/D10.md`「★2026-12-02 常设项新增：机器人评审」节 +「★2026-12-02 机器人评审机检口径（PITFALLS #817）」节。
- ⑥ `iris v4l2-compliance` 线程必查（v3 已发、patchwork under-review 175036、之后 0 人类回复）。源：同文件「★2026-11-30 常查清单补充」节。
- ⑦ 静默 ≥7 d 且末封我方的 ping 候选只记不改（r46 读数：pstore v1 12.04 d / P3 7.79 d / A2 7.79 d；龄期从可指发出时刻算）。源：`TASKS/dim/D10.md` r46 行。
- ⑧ 九项必查清单（常设判据）与逐轮读数表在本 lane 内滚动维护（表体已下沉两刀，仅留判定词 + 全账指针）。源：同文件 `## 复扫轮次读数` 表。

## 3. 判据

- 机器人评审门（**每轮唯一硬门**）：
  `python3 scripts/bot-review-check.py --series-dir patches/upstream --done-ledger versions/bot-review-handled.tsv --cache "$(mktemp -d)"`
  → 退码 `1`=未处理 High / `3`=Medium·Low / `2`=扫描不完整 / `0`=无未处理；**任何「未核」都不是绿**。
- 零外发证据：USTC 三箱 `Sent` 窗内计数 = 0（每轮原文报 三箱末 UID）。
- 零增量证据：GNOME/salsa/gitlab.com 组级 `updated_after` 为空 ⇒ 需逐对象 `updated_at` + last-note 双证据兜底；
  lore 7/7 http=200 且**字节数逐轮比对**（r40–r46 恒为 23527/11802/14092/8079/11276/135325/5628 B）。
- 每轮产出：`reports/d10-monitor-r<NN>-2026MMDD.md` 一份（含窗口起止、判定词、需动作条数、口径更正）。
- 台账心跳：把静默天数/阶段回填 `TASKS/UPSTREAM.md` §7 对应行（只回填，不改行文）。

## 4. 指针

- 源：`TASKS/dim/D10.md`（L7 开放项①–④ + 复扫轮次读数表 + ★常设项/机检口径各节 + r40–r46 行）。
- 报告：`reports/d10-monitor-r40…r46-20261207.md`、`archive/20261219-reports-old/mail-inbox-20261121.md`、`archive/20261219-reports-old/mobian-mr-plan-20261122.md`、
  `archive/20261219-reports-old/phosh-mr-power-mode-20261114.md`、`archive/20261219-reports-old/bot-review-backlog-triage-20261202.md`、`reports/mail-target-review-20261206.md`。
- 迁移盘点：`reports/paradigm-migration-inventory-20261208.md` §1（D10 行）、§2 T106 行（「常设抽查并入 lane-comms-monitor」）。
- 并入项：`T106` 的「① 常设抽查」由本 lane 承接（源 `TASKS/next/T106.md` 标题下 ★ 段）；其 ②（fork 修法 MR 未投）属 ＋A 片，不在本 lane。
