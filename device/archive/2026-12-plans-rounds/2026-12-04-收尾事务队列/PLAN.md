# PLAN: 2026-12-04 收尾事务队列（Q1）— `scripts/close-txn.sh`

来源：本轮瓶颈分析结论「Q1 收尾事务 = 最低成本、每天见效」。
动机（数字）：收尾定义五件（产物落盘 / SSOT 同步 / 设备安全态 / `check-doctor` FAIL=0 / commit+push+clean）
现在靠 L0 每轮**凭记忆**逐条跑；2026-12-04 一天 6 轮派发的实测代价是同一批红门反复人工发现
（`05-vk`、`HISTORY` 落后、`scripts/README.md` 过期、`reports/` 孤儿）；且当前 `main` 领先
`github/main` **93 条**、`origin/main` **26 条**（`git rev-list --count <remote>/main..main`）——
「提交+推送绑定」这条硬规则在没有任何工具提醒时已被静默违反。

## 0. 现状读数（父代理，开工实测）

| 项 | 读数 | 命令 |
|---|---|---|
| 生成器新鲜度 | `gen-history --check` rc=**1**（落后 2 条）；`gen-scripts-index --check-struct` rc=0；`reports-index --check` rc=0 | 三条 check 命令 |
| 门禁 | 全量 `check-doctor` 35+ 子门，稳态 11–15 s | `archive/20261219-reports-old/gate-acceptance-matrix-20261201.md` |
| 设备只读回归 | `device-regression --quick` 8 PASS / 0 FAIL / 2 SKIP，5.8 s | `out/device-regression/20261204-174925/` |
| 计数门 | `check-progress-counts.sh --selftest` 断言 36/38、10/13 | 脚本头注释 |
| 推送积压 | github **93** / origin **26** | `git rev-list --count <r>/main..main` |

## 1. lane 表

| lane | 角色 | 文件边界 | gate 命令 | 依赖 | 资源槽 |
|---|---|---|---|---|---|
| **C**（事务件） | parent | `scripts/close-txn.sh`、`scripts/close-txn-selftest.sh`（新建）；`.pi/plans/2026-12-04-收尾事务队列/gate.sh` | `bash .pi/plans/2026-12-04-收尾事务队列/gate.sh --lane c` | — | 无（不编译） |
| **D**（接线） | parent | `.pi/AGENT-OPS.md`（§5 收尾定义加一条指针，不改判据）、`scripts/README.md`（生成器重生成）、`TASKS/NEXT.md`（指针一行） | `bash .pi/plans/2026-12-04-收尾事务队列/gate.sh --lane d` | C | 无 |

两条 lane 均由父代理顺序执行（各 < 1 h，无共享写路径冲突面）。**不碰**设备、不重编内核、不发信。

## 2. 不改动声明

- 不改 `check-doctor.sh` 与 `scripts/doctor/*`（新增门是后续独立工单，本件只**消费**现有门）。
- 不改 `scripts/gen-history.sh` / `gen-scripts-index.py` / `reports-index.py` / `device-regression.sh`（只调用）。
- 不在 gate 或脚本里自动 `git push` 到任何远端：推送只能由使用者显式 `--push` 触发，且只推 `main`、只推
  `github`/`origin` 两个 SSH 远端（禁 force、禁改 remote 名）。
- 不把 `out/`、`logs/`、`.pi/sessions/` 等未跟踪产物塞进提交：默认只 `git add -u`（已跟踪件），
  `--all` 才纳入未跟踪件且先打印清单。

## 3. 事务定义（脚本契约）

顺序（前一步红即停后续**写动作**，只读判据照跑）：

| # | 步骤 | 判据 | 写？ |
|---|---|---|---|
| 1 | `preflight` | 分支 / dirty 数 / 每远端领先条数 | 只读 |
| 2 | `gens` | 三个生成器 `--check` 全 rc=0；`--fix` 才重生成 | 仅 `--fix` |
| 3 | `counts` | `check-progress-counts.sh --selftest` rc=0 | 只读 |
| 4 | `doctor` | `check-doctor --json` 的 `fail` == 0 | 只读 |
| 5 | `device` | `device-regression --quick --json` 的 `summary.fail` == 0 | 只在 `--device` 时跑（只读） |
| 6 | `git` | dirty==0 且每远端 ahead==0；`--commit` / `--push` 才写 | 仅显式开关 |

退出码：`0` = 全绿；`1` = 有 FAIL；`2` = 用法错；`3` = 判据绿但有待人工项（未提交 / 未推送 / 设备未跑）。

## 4. 复核安排（全局规则 7）

| 产出 | 复核者 | 方式 | 必须回报 |
|---|---|---|---|
| C | 父代理独立复跑 | `gate.sh --lane c`（含 `bash -n`、静态不变量 A1–A4、`close-txn-selftest.sh` 全套） | 退出码 + selftest PASS/TOTAL |
| C | 父代理真跑 | `scripts/close-txn.sh`（无 `--fix`/`--commit`/`--push`，只读） | 三态退出码 + 六步表 |
| D | 父代理 | `gate.sh --lane d` + 全量 `check-doctor` | 退出码 + FAIL/WARN 数 |

**阴性对照（门必须会红）**：selftest 内必须出现 `doctor 红 ⇒ 主脚本 rc=1`、`dirty 未提交 ⇒ rc=3`、
`--dry-run 不执行任何步骤`、`--json 只输出 JSON` 四条；gate 断言 TOTAL ≥ 12。

## 5. 裁定记录

| 时间 | lane | 决定 | 依据 |
|---|---|---|---|
| 2026-12-04 | C | `--commit` 默认只 `git add -u`，`--all` 才纳未跟踪件 | 防把 `out/` 大件与 `.pi/sessions/` 塞进提交（`PITFALLS` 资产丢失事故的镜像风险） |
| 2026-12-04 | C | 推送只认 `github`/`origin` 且走 SSH（两远端当前都是 `git@` URL） | 全局规则 14：未登录图形会话禁 HTTPS 远端命令 |
| 2026-12-04 | D | 新增门（把 close-txn 接进 doctor）**不在本工单** | 本件只消费现有门；接门需先有稳定性样本，避免又一条「门自己制造假 FAIL」 |
