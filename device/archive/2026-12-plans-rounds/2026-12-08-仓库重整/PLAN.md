# 仓库重整（2026-12-08）：管理面去重 / 门禁机械化 / 废弃隔离

> 状态：**批次 1 已收（三 lane 全交付，`gate.sh` FAIL=0）；批次 2 进行中**。
> 批次 2 已执行（2026-12-08，全部 `check-doctor --fast` FAIL=0 后才进下一步）：B6 角色卡 9 张搬 `_parked/` + `agentExcludeDirs` 收口 · B2 tablet runner 6 件 → `archive/2026-12-08-retired-tablet-runners/` · B3 `.pi/missions/` 7 件 → `archive/2026-12-08-retired-missions/` · B1 depth 实测后定 3（`.pi/settings.json`）+ `maxConcurrent` 假键名更正 · B5 `CONCURRENCY.md` 收窄到项目增量（worktree/merge 证据交原生）· lane C B0/B1 修 53 处死指针 + `check-doc-assets.sh` 扩扫描面（含 `.pi/plans`）· PITFALLS #864。
> 批次 2 已收（2026-12-08 提交 `a141a1634f` + `b9fa54b8cf`）：doctor 50–54、退役脚本台账 + §4/§24 断言、13 个零引用历史轮次目录归档（`archive/2026-12-plans-rounds/`）。
> **口径修正**：lane A 报 `.pi/missions` 10 件 ⇒ 实测 7 件；角色卡 `tools:` 实测 0/24；`.pi/lanes/*.tsv` = 0（lane 元数据机制已停用，只剩 `alloc` 在用）。lane B 报 doctor 登记门 48（PLAN 原写 49），本轮接线后 = **53**（`--list` 现查）。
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
| 轮次自建门 | `.pi/plans/` 68 个计划目录，**15 个带 `gates/`，plan-local 门脚本 118 个**；`archive/20261219-reports-old/gate-matrix-refresh-20261202.md` 只接了 5 个 | `ls .pi/plans/*/gate.sh .pi/plans/*/gates/*.sh \| wc -l` |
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

## 4. 批次 3 待办（本轮未做，逐条可派/可验收）

| # | 事项 | 判据（机器可判） | 阻塞/风险 |
|---|---|---|---|
| C1 | ✅ **已完成**（2026-12-08，提交 `98ddea97fd`）：`scripts/vk-alloc.sh` 留 alloc/install；`lane.sh` 163→43 行兼容外壳，`new/list/done/merge/remove` 退役并 rc=2 给迁移指引（22 处旧引用不必改） | `lane.sh alloc` 实测返回 vk201 并追加一行（已还原）；`lane.sh new` rc=2；`bash -n` 两件通过；`git worktree list`=1 | 保留外壳是刻意的（旧文档 22 处引用）；vk 撞号风险仍在，分配必须走 `vk-alloc.sh alloc` |
| C2 | 抽 dedup 真值件：**已落 2 件**（`scripts/lane-scope-check.py`+doctor §55、`scripts/comm-monitor.py`+doctor §57）；**余下 4 件**：`lib-gate-report.sh`（5 份 `a_check_report`）、`doc-sink-verify.py`（6 份）、`mail-ledger` 阈值表（3 处）、`no-send-claim`（10+ 份「零外发」正则） | 每件带 `--selftest`；抽完后 `md5sum` 唯一、`grep -rc 'status --porcelain' .pi/plans/*/gate.sh` 归零 | 都在 archive 掉的轮次里，抽出来前先 `git mv` 回来读；纯脚本工作，无设备 |
| C3 | ✅ **已完成**（2026-12-08）：`scripts/comm-monitor.py`（1007 行）+ `versions/lore-watch.tsv`，doctor §57 守不腐 | `--selftest` 8/8；真网络六面合法 JSON（40.3 s）；§57 进 fast | 一度被网关 `APIConnectionError` 打断，重派后完成并由父会话独立复跑 |
| C4 | `TASKS/next/T##`（32 已封账）+ `TASKS/dim/D##`（9 已封账）正文下沉到 `sessions/`，文件留 1 行指针 | `scripts/doctor/30-tasks-routing.py` rc=0 + `check-doc-assets.sh` rc=0 | 只能迁正文不能动行；`TASKS/NEXT.md` 短表与 `next/README.md` 状态表是活面 |
| C5 | **判定「已在 SSOT 声明，不再动」**：`archive/20261219-reports-old/q28-DOSSIER.md` 首块已写「散落过程稿收敛于此、旧报告只作证据附件（见 `q28-INDEX.md`）」⇒ 5 件被取代版**已有上位声明**，再搬会破 6–13 处引用 | `head -5 archive/20261219-reports-old/q28-DOSSIER.md` 含该声明 | 若将来要真隔离，先用 `archive/20261219-reports-old/q28-INDEX.md` 标 superseded 再批量 `git mv` |
| C6 | 派发侧修 `Output path claim`：默认给 `output: false` 或显式路径（PITFALLS #864） | 下一批并行 workflow 全绿且产物落盘 | **对照实验已做**（2026-12-08）：带 `output:false` 的最小 researcher 探针**正常完成、无 claim 冲突**（对照 = 同批不带 output 的三个 workflow child 全部报 `Output path changed after it was claimed.`）⇒ 后续「子代理只交回执、父会话落盘」的派单统一带 `output:false`。附证：探针自报文件「9 行」，父会话 `wc -l`/`awk NR` 现查 = **8 行**（`read` 的分页提示口径 ≠ `wc -l`）—— 再次说明子代理自报必须复核 |

## 5. 批次 3 执行（2026-12-08，L0 派单 + 独立复核）

> **状态（2026-12-08）：全部完成。** C2 = 提交 `1b293a8dce`（P1/P2/P3 三 lane，父会话独立复跑 selftest 与 50 条行为夹具）；
> C4 = 本批提交（40/40 多重集 0 缺，L0 用唯一行删行做负控 ⇒ missing=1/rc=1）；`gate-b3.sh` = FAIL=0；
> 连带：§44 A5 允许经下沉指针追一层（断链仍红，+3 条自检）、`check-doc-assets` 扫面收本 sink。

> 开工前现查（2026-12-07T09:3xZ）：`gate.sh`（批次 1）FAIL=0；`check-doctor --fast` FAIL=0；工作区 clean @ `d39465c4c6`。
> 批次基线 commit（C4 多重集回找取原文用）= **d39465c4c6**。

| lane | 边界（只写） | 任务 | 判据 |
|---|---|---|---|
| **P1 · 报告契约库** | `scripts/lib-gate-report.sh`；5 处 `a_check_report` 定义点（`.pi/plans/2026-12-05-{第十五轮,第十七轮,第十八轮,第十九轮,第二十轮,ATL-P2}*/` 内 `gate.sh`/`gates/_common.sh`） | 把 5 份同名不同口径压成 1 个可参数化函数（最小字节 + N 组 `\|` 交替 pattern），5 处改成调用本库 | `bash scripts/lib-gate-report.sh --selftest` rc=0（含每条 pattern 缺失必红的阴性控制）；5 处旧门对同一组正/负夹具的判定**与改前逐条一致**（改前先跑一遍留输出） |
| **P2 · 文档下沉多重集** | `scripts/doc-sink-verify.py`、`scripts/doctor/58-doc-sink.sh`、4 份 `.pi/plans/*/checks/lines_kept.py`、2 份 `sink_d10.py` | 抽 1 个多重集回找器（`--baseline/--baseline-rev/--current/--sink/--negctl/--selftest`，支持 `git show <rev>:<path>` 取基线），4 份 lines_kept 改薄壳调用；2 份 sink_d10 = 已执行的一次性搬运器，退役留 README 指针 | `python3 scripts/doc-sink-verify.py --selftest` rc=0（删一行必红）；`md5sum .pi/plans/*/checks/lines_kept.py \| awk '{print $1}' \| sort -u \| wc -l` = 1；`58-doc-sink.sh` 自检含反作弊 |
| **P3 · 台账/外发判据** | `scripts/mail-ledger-check.py`、`scripts/no-send-claim-check.py`、`versions/mail-ledger-thresholds.tsv`、`scripts/doctor/59-mail-ledger.sh`、`scripts/doctor/60-no-send-claim.sh` | 阈值表化（第三十七/三十九/二十九轮三处读数）+ 「自称零外发 ⇒ 正文不得有实发痕迹」判据（`Result: 250`/`已发送`/`SEND.sh --send`/`gh issue comment --` 等） | 两脚本 `--selftest` rc=0（含阴性控制）；tsv 表头固定且每行带 `evidence`；`59/60` 单独手跑无 `[FAIL]` |
| **T · 已封账正文下沉**（P2 落地后） | `TASKS/next/T*.md`（**31**）、`TASKS/dim/D*.md`（**9**）、`TASKS/sessions/2026-12-08-已封账T-D文下沉.md`、`.pi/plans/2026-12-08-仓库重整/c4-manifest.tsv` | 已封账 40 件正文逐字下沉一个 sessions 文件，原位留 1 行指针（标题 + 🔒 + 指针）；**只迁正文，不动 `TASKS/next/README.md`/`TASKS/dim/README.md` 状态表行** | 每件：`doc-sink-verify.py --baseline-rev d39465c4c6:<path> --current <path> --sink <sink>` 多重集 0 缺 + 当前位置 ≤ 6 行且含指向 sink 的指针；`30-tasks-routing.py` rc=0；`check-doc-assets.sh` rc=0；`c4-manifest.tsv` **40 行**（现查：`grep -l '已封账' TASKS/next/T*.md` = 31、`TASKS/dim/D*.md` = 9；PLAN 原写 32+9 已按现查更正） |

**门**：`gate-b3.sh`（本目录）把上表判据机械化为 A 静态 + S 自测两层；L0 在 P1–P3 合并后自己登记 doctor 58–60（避免三 worker 同写 `check-doctor.sh`），再跑 `--fast`。

**禁**：worker 不改 `scripts/check-doctor.sh`；不碰 `TASKS/next/README.md` 状态行；不发任何邮件；不写 `archive/`（退役件留 README 指针即可，隔离动作单列）。
