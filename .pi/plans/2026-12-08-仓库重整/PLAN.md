# 仓库重整（2026-12-08）：管理面去重 / 门禁机械化 / 废弃隔离

> 状态：**批次 1 已收（三 lane 全交付，`gate.sh` FAIL=0）；批次 2 进行中**。
> 批次 2 已执行（2026-12-08，全部 `check-doctor --fast` FAIL=0 后才进下一步）：B6 角色卡 9 张搬 `_parked/` + `agentExcludeDirs` 收口 · B2 tablet runner 6 件 → `archive/2026-12-08-retired-tablet-runners/` · B3 `.pi/missions/` 7 件 → `archive/2026-12-08-retired-missions/` · B1 depth 实测后定 3（`.pi/settings.json`）+ `maxConcurrent` 假键名更正 · B5 `CONCURRENCY.md` 收窄到项目增量（worktree/merge 证据交原生）· lane C B0/B1 修 53 处死指针 + `check-doc-assets.sh` 扩扫描面（含 `.pi/plans`）· PITFALLS #864。
> 批次 2 待收：doctor 50–54（worker）、退役脚本台账 + §4/§24 断言（worker）、48 个历史轮次目录归档（等 50–54 落地后一次 `mv`）。
> 裁定的两处 lane 冲突：① lane A 要删 `close-txn` 的 `pending` 步但 lane B 的 51 门要断言它在位 ⇒ **保留**（同一求值器 `pending-queue.py`，两处只是触发面不同，不算重复判据）；② lane A 要「退役 `.pi/missions`」与 lane C 的 B6 重叠 ⇒ 已由 A 的行吸收，C 不再重复执行。
> 用户三条硬要求（判据口径，不是愿景）：
> ① **能复用 pi 原生能力/插件的部分不造轮子**；② **判据/门禁/调度机械化，agent 只负责生产**；③ **无用/过时/废弃件隔离**。

## 0. 已知事实（本轮现查，2026-12-07/08）

| 项 | 读数 | 命令 |
|---|---|---|
| pi 原生面已确认存在 | pi-subagents：`missions`（durable run 记录）、`schedules`（cron/interval，落 `.pi/subagents/schedules/`）、`worktree: true` 托管工作树、`lane-management` 动作、`.pi/agents/**/*.md` 自动发现 | `~/.pi/agent/npm/node_modules/pi-subagents/docs/{missions,agents,configuration}.md` |
| 项目自建管理面 | `scripts/lane.sh`（工作树+分支+vk 分配）、`scripts/host-queue.sh`（+`elden-host-queue.timer`，15 min）、`scripts/pending-queue.py`（`.pi/pending/ledger.jsonl` 33 行）、`scripts/device-job.sh`（`.pi/device-jobs/` 2 件）、`.pi/missions/`（10 件）、`.pi/agents/`（24 张角色卡）、`.pi/ORCHESTRATION.md` + `.pi/CONCURRENCY.md` | 见各文件 |
| 与全局规则已知冲突 | `ORCHESTRATION.md` 写 `maxSubagentDepth: 2`、角色卡白名单 `tools:`；全局 `~/.pi/agent/AGENTS.md` 规则 18/24 已定「3 层、只三个标签、`tools: inherit`」 | `grep -n maxSubagentDepth .pi/ORCHESTRATION.md` |
| 门禁面板 | `scripts/doctor/` 49 个门 + `scripts/check-doctor.sh`（full/fast 两档）+ `scripts/gate-matrix`（`--measure`/`--plan`，40 项实测在 `reports/gate-matrix-20261202.tsv`） | `scripts/check-doctor.sh --list` |
| 轮次自建门 | `.pi/plans/` 68 个计划目录，**15 个带 `gates/`，plan-local 门脚本 118 个**；`reports/gate-matrix-refresh-20261202.md` 只接了 5 个 | `ls .pi/plans/*/gate.sh .pi/plans/*/gates/*.sh \| wc -l` |
| 废弃面 | `archive/` 入库 875 件 / 58 MB；`.pi/plans/` 3.2 MB 历史轮次；`.pi/lanes/` 10 件；`SESSIONS/archive` 127 MB（ignore）；`reports/` 4632 入库件 | `git ls-files archive \| wc -l` |
| 通用工具（不得重写） | `proj-audit`（tool/doc/danger/junk/dup，本轮实测 FAIL=0 WARN=100 INFO=644）、`docs-health`（每日 09:00 timer，0 FAIL 才收尾）、`host-budget`（host-load/build-slot/mem-slot）、`mem`/`sessfind`、`mailbox-send` + systemd timer（pi-auto 的跨天路径） | `proj-audit --quiet .` |

## 1. Lane 表（批次 1：只读，文件互斥）

| lane | 边界（只写） | 任务 | gate | 依赖 |
|---|---|---|---|---|
| **A · 管理面去重** | `reports/reorg-mgmt-20261208.md`、`reports/reorg-mgmt-20261208.tsv` | 逐个自建管理面出「pi 原生对应物 / 30 天使用证据 / 裁决（retire·merge·keep）/ 迁移步骤 / 风险」 | A 行数 ≥ 8 且每行有 native 列或显式 `none` | — |
| **B · 门禁机械化** | `reports/reorg-gates-20261208.md`、`reports/reorg-gates-20261208.tsv` | ① 118 个 plan-local 门分类（可提升 / 一次性 / 重复）；② 文档里的手写纪律逐条找「有没有门」；③ 同一判据的多份实现 | B 行数 ≥ 50 且 `status` 列只取 `promote/archive/dedup/covered` | — |
| **C · 废弃隔离** | `reports/reorg-obsolete-20261208.md`、`reports/reorg-obsolete-20261208.tsv` | 过时/无用/重复件清点：引用计数、性质（历史/一次性/重复/失效）、处置（archive·retire-gate·keep）、风险 | C 行数 ≥ 20 且每行有引用计数来源命令 | — |

三 lane 全部只读；**L0 不派 L2**（每 lane 单文件产出，无需递归）。

## 2. 机械判据（批次 1 验收，全部可脚本化）

1. 三份 `.tsv` 存在、表头列数固定、行数达上表下限；每行「证据」列必须含一条可复现命令（`grep`/`git ls-files`/`wc`）。
2. 三份 `.md` 结论段必须给**可执行动作**（`mv`/`git rm`/`改名`/`接门`），禁止只写「建议精简」。
3. `scripts/check-doctor.sh --fast` FAIL=0（lane 只读，不得把门弄红）。
4. 三条 lane 各自的 `gate.sh` 不新建（本 PLAN 的 gate 统一在 `.pi/plans/2026-12-08-仓库重整/gate.sh`）。

## 3. 批次 2 预设（等批次 1 裁定，不预先开工）

- A 的 `retire` 行 → 真退役：删 timer/unit、`scripts/` 内件移 `archive/<date>-retired/<name>/` 首行写退役理由+取代者，SSOT 指针同步。
- B 的 `promote` 行 → 提升为 `scripts/doctor/` 子门（复用 `gate-matrix` 定档，不新写测量器）。
- C 的 `archive` 行 → `mv` 进 `archive/<date>-<topic>/` 并补一行索引；`retire-gate` 行 → 落成一条机检（优先接现有 `38-repo-boundaries.sh` / `24-scripts-index.sh`，不新建门）。
