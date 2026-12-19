# PLAN: 2026-12-04 第十二轮 — 待批台账去腐 + T82 收口 + 通信巡检 + 设备出帧复核

> 生成器：`scripts/round-new.sh`（骨架）；判据已逐条填入 `gate.sh`，未填即红。
> 需求 = 用户 2026-12-04 19:2x「可以继续派发待办」。派发入口 = `TASKS/NEXT.md` §4.0a + `.pi/pending/ledger.jsonl`
> （`pending-queue.py --brief` 读数 = due 0 / scheduled 4 / conditions 9 / open 13）。

需求原文（交接 brief）：
1. 把台账里 agent 可自主做的条目做完（D1 / D6 / C4 / D2 裁决）。
2. 每轮必派 D10 通信只读巡检 + bot 全扫。
3. 设备只读回归的截图项红（D5）在设备可交互时复核。

## 0. 开工实测（父代理，2026-12-04 19:20–19:35 CST）

| 项 | 读数 | 命令 |
|---|---|---|
| 仓 | HEAD `9858551e45`，worktree clean | `git log --oneline -1` / `git status --porcelain` |
| 设备 | 在线 Linux；`LockedHint=no`；`phoc`=1 | `scripts/device-ctl who` / `ssh … loginctl show-session` |
| 05-vk | **`FAIL=0 WARN=5`**（23 行走「账本已登记的例外」）⇒ 台账 D1「20 条 FAIL」疑已腐 | `bash scripts/check-doctor.sh --only 05` |
| 第十轮 gate | **rc=0**（`ok: TASKS 未动（只许 L0）`）⇒ 台账 D6「恒红」疑已腐 | `bash .pi/plans/2026-12-04-第十轮-派发/gate.sh` |
| bot 评审 | 全扫 **rc=0**，无未处理 High/Medium | `timeout -k 5 600 python3 scripts/bot-review-check.py --series-dir patches/upstream` |
| pending | 到期 0；scheduled 4（B1/B2 12-09、B3/B4 12-10）；条件触发 9 | `python3 scripts/pending-queue.py --brief` |

判断：D1/D6 属**台账命令债**（已修、未结项）⇒ 本轮用实测复跑读数结项，不重做。

## 1. lane 表

| lane | 角色 | 文件边界（互斥） | gate 命令 | 依赖 | 资源槽 |
|---|---|---|---|---|---|
| a | worker | `.pi/pending/ledger.jsonl`、`archive/20261219-reports-old/pending-ledger-decay-20261204.md` | `bash .pi/plans/2026-12-04-第十二轮-台账去腐与通信巡检/gate.sh --lane a` | — | 无（不重编） |
| b | worker | `TASKS/next/T82.md`、`archive/20261219-reports-old/t82-ledger-close-20261204.md` | `… gate.sh --lane b` | — | 无 |
| c | researcher | `reports/d10-monitor-20261204-g.md`、`reports/bot-review-sweep-20261204-g.md` | `… gate.sh --lane c` | — | 无 |
| P（父代理） | 设备窗串行 | 设备只读、`archive/20261219-reports-old/device-frame-20261204.md`、`TASKS/NEXT.md`、本 PLAN 裁定表 | 见 §3 | — | 设备串行锁 |

## 2. 不改动声明

- a 只改 ledger 与本报告；**不**改 `TASKS/NEXT.md`、**不**改 `scripts/`、**不**外发。
- b 只改 `TASKS/next/T82.md` 与本报告；**不**改 `TASKS/NEXT.md`、**不**碰 `patches-userland/`。
- c **零外发**（不发信、不评论、不建 MR）；只读。
- 三条 lane 都不碰设备；设备动作只由父代理串行做（`scripts/device-lock.sh`）。

## 3. 父代理本面（设备串行，只读）

1. `scripts/wake-screen.sh` 后 `scripts/device-regression.sh --quick`，取 `screenshot` / `topbar-color` 两项读数（D5）。
2. 若仍红：`device-ctl lock-state` + DPMS 读数 + `grab` 原始输出落 `archive/20261219-reports-old/device-frame-20261204.md`，按「设备态 vs 门故障」归类后再定 D5 结项/保持。
3. 收口：C4 在 ledger 结项（依赖 lane b）、`TASKS/NEXT.md` 指针一行、`scripts/reports-index.py --write`、`check-doctor --fast`。

## 4. 复核安排（全局规则 7：不压 L0）

| 产出 lane | 复核者 | 方式 | 必须回报 |
|---|---|---|---|
| a | 父代理（L0 四锚点）+ 独立复跑 | `pending-queue.py --check` + `--ledger` 阴性对照 + 自跑 05/第十轮 gate | 退出码 |
| b | 父代理 | 读 `TASKS/next/T82.md` 对照 `reports/`，确认无新增未证实断言 | 差异数 |
| c | 父代理 | 抽查 3 个对象独立复读（`gh api` / `curl`） | 计数一致 |

**阴性对照（门必须会红）**：每条 lane 的 gate 都有一条「故意造坏 ⇒ 红」的对照（见 `gate.sh` 的 X 段）。

## 5. 裁定记录

| 时间 | lane | 决定 | 依据 |
|---|---|---|---|
| 2026-12-04 | — | 骨架生成 | `scripts/round-new.sh` |
| 19:30 | L0 | D1/D6 按「已修待结项」处理，不重做 | 05 `FAIL=0`、第十轮 gate `rc=0` |
| 19:30 | L0 | 本轮不派 M 系列上游投递 | `TASKS/UPSTREAM.md` §7 需逐次批准，当前无已批件 |
| 19:58 | L0 | gate 修正 1：lane a 不再断言 C4/D5 必须 open，改为「若 done 必须带 evidence」 | C4/D5 由 lane b / 父代理收口，原断言会把正确收口判成越界 |
| 19:58 | L0 | gate 修正 2：lane b 边界不再含 `TASKS/NEXT.md` | PLAN §3 已定 NEXT.md 归父代理同步，原断言把自己的动作判成越界 |
| 20:00 | L0 | 第十二轮 gate 全跑 rc=0（a/b/c 三条 lane） | `gate.sh` 无 lane 参数 |
