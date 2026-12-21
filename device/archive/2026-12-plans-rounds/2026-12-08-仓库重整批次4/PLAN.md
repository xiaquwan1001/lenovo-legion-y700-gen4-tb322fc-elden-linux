# 仓库重整 批次 4（2026-12-08）：精简 / 归档 / 更正 / 删除 + 待办盘点

> 前序：批次 1–3 已收（`../2026-12-08-仓库重整/PLAN.md`，C1–C6 全 ✅；`gate.sh`/`gate-b3.sh` 当时 FAIL=0）。
> 本轮用户需求原文：「整理项目，需要精简、归档、更正和删除。然后检查待办。分派子代理」
> 本轮 = 三件交付物：**文档瘦身（A）**、**磁盘回收（B）**、**现态更正清单（C）**、**待办盘点（D）**。
> 基线：`aa89c652a0`（工作区 clean）；开工现查 `df avail = 117 673 230 336 B`（109.6 GiB）；
> `check-doctor --fast` = FAIL=0 WARN=1（14:4x 实测）；`docs-health --brief` = 0 FAIL / 0 WARN；`proj-audit` = FAIL=0 WARN=104。

## 0. 已知事实（本轮现查，命令见右列）

| 项 | 读数 | 命令 |
|---|---|---|
| `INDEX.md` | 451 行 / 92 171 B，其中 **22 段 `> **★ <日期>` 轮次日志**占 ~80 KB（11-29 → 12-07） | `grep -n '^> \*\*★' INDEX.md`；`wc -lc INDEX.md` |
| `TASKS/NEXT.md` | 190 行 / 59 241 B，单行最长 **3 907 B**（§4.0a 行内叙事） | `awk '{if(length($0)>m)m=length($0)}END{print m}' TASKS/NEXT.md` |
| 大盘 | `out/` 24.8 GB（649 件）· `backup/` 30.3 GB · `wt/` 10.9 GB（7 个 worktree）· `logs/` 243 MB · `.pi/sessions/` 1.19 GB（含 `subagent-artifacts` 267 MB）· `SESSIONS/` 133 MB | `du -sb <dir>` |
| `backup/official-rom-15.10.259` | 16 GB，其中 `super_4.img` 12 GB（原厂 ROM，唯一恢复源） | `du -sh backup/official-rom-15.10.259/*` |
| worktree | 7 个，全部 detached（除 `dts-delta-g4`=main），2 个 dirty（`eas-capacity` 3 件 / `fastrpc-sensorspd-test` 2 件） | `for d in wt/*; do git -C "$d" status --porcelain \| wc -l; done` |
| `out-archive.py` | 只处理 `out/*.img`：现 16 件**全部 KEEP**、归档 0 ⇒ 该工具对 20 GB 的 `out/<dir>` 无作用 | `python3 scripts/out-archive.py` |
| 门禁工具 | `doc-sink-verify.py`（多重集回找，故可做「搬走一行不少」机检）、`scripts/doctor/58-doc-sink.sh`、`scripts/doctor/30-tasks-routing.py`、`check-doc-assets.sh`、`reports-index.py`/`reports-orphan-check.py` | `--selftest` 各自可跑 |
| 纪律（不得违反） | `INDEX.md` §2「会话结束时写什么」：新件只写 `<角度>/sessions/YYYY-MM-DD-<主题>.md`；`HISTORY/` 脚本生成不手写；`SESSIONS/` 冻结；状态数字只在 `TASKS/README.md` §0 | `INDEX.md` §2 |
| 待办面 | `TASKS/NEXT.md` §4.0a（32 行表）· `TASKS/UPSTREAM.md` §7 · `TASKS/HUMAN.md`（A 放行 / B 真手指 / C 等外部）· `.pi/pending/ledger.jsonl` 33 行（B15/B16/B17 open）· `out/mail-20261209/` 定时发送 | `tail .pi/pending/ledger.jsonl` |

## 1. Lane 表（4 lane，只读 2 / 只写面互斥）

| lane | 角色 | 边界（**只允许写**） | 任务 | 判据 | 依赖 |
|---|---|---|---|---|---|
| **A · 文档精简** | worker | `INDEX.md`（仅头部 `> **★` 段）、`TASKS/NEXT.md`（仅 §4.0a 表内行内叙事）、`TASKS/sessions/2026-12-08-INDEX轮次日志下沉.md`（新建 sink）、`scripts/check-doc-assets.sh` 的 ALL-sessions 追加行（仅 1 行） | ① INDEX 头部 22 段轮次日志里 **2026-12-07 及更早**的整段逐字下沉到 sink，头部保留 ≤3 段（最近）+ 1 行指针；② `TASKS/NEXT.md` 单行 >1500 B 的行内叙事**逐字**下沉同一 sink，原位留「原文逐字见 sink §N」指针，**表格列/状态 emoji 一字不动** | `python3 scripts/doc-sink-verify.py --baseline-rev aa89c652a0:INDEX.md --current INDEX.md --sink <sink>` missing=0（NEXT 同法各跑一次）；`docs-health --brief` 0 FAIL；`check-doctor --fast` FAIL=0；`check-doc-assets.sh` rc=0；INDEX ≤ 35 KB 且仍含「入口。新会话：」首行与 §0 标题 | — |
| **B1 · worktree+logs 回收**（B 拆分，2026-12-08 网关瞬断后改派） | worker | `wt/`、`logs/`、`backup/wt-archive-20261208/`、`archive/logs-20261208/`、`reports/repo-slim4-b1-20261208.{md,tsv}` | 见下 B 行前半（worktree 先导出 MANIFEST/dirty.diff 再 remove；logs 老批次 zstd 后比对文件数再删） | `git worktree list` 两处主仓均清爽、`df` 前后入 tsv、门同下 | — |
| **B2 · ROM 压缩 + out 候选**（B 拆分） | worker | `backup/official-rom-15.10.259/`（只压不删的前提 = 解压回读 sha256 一致）、`reports/repo-slim4-b2-20261208.{md,tsv}` | 大件 `zstd -T8 -19` → 解压回读 sha256 与原件一致 → 删原件；`out/` 只出 remove/keep 候选（**删除需 L0 批**） | 压缩件 sha256 校验行数 = 压缩件数；out 候选每行有引用计数命令；`df` 前后入 tsv | — |
| ~~**B · 归档与回收**（原单 lane）~~ | — | 2026-12-08 首次派发因网关 `APIConnectionError` 失败（未动盘，`df` 不变）⇒ 拆为 B1/B2 | — | — | — | 按「可复现 / 唯一证据 / 在机依赖」三分法逐件判定；只执行 **可回滚动作**：`wt/*` 先导出 dirty diff 与 HEAD sha 到 `backup/wt-archive-20261208/` 再 `git worktree remove`；`logs/` 老目录 `tar -I zstd` 进 `archive/logs-20261208/`；`backup/official-rom-15.10.259` 逐件 `zstd -T8` 压缩（压缩后解压校验 sha256 必须与原件一致，校验通过才删原件）；`out/<dir>` 只出候选清单 + 判据（**删除动作需 L0 批准**） | tsv 每行含「路径/字节/性质/引用计数命令/动作/还原命令」；`df avail` 增量 ≥ +10 GiB（现查两次数值入 tsv）；`git worktree list` 只剩主 worktree；压缩件 sha256 校验 pass 行数 = 压缩件数；`git status` 在 A/C 之外仅 B 的产物；`check-doctor --fast` FAIL=0 | — |
| **C · 现态更正审计** | reviewer | `reports/doc-drift4-20261208.md`、`reports/doc-drift4-20261208.tsv`（只读审计，不改任何 SSOT） | 拿最近 3 轮会话结论 + 最近 10 份 `reports/` 当「证据」，逐条比对 `INDEX.md §0`、`TASKS/README.md §0`、`TASKS/NEXT.md §4.0a`、`TASKS/UPSTREAM.md §7`、`TASKS/HUMAN.md`、`DEVICE/README.md §1.1`；点名**过期/自相矛盾/已作废仍当结论**的行，给出现说法 / 证据 / 应改成什么 / 改哪一行 | tsv ≥15 行、`kind` 只取 `stale/contradict/obsolete/dup`，每行 `evidence` 列是可复现命令；md 里按「立即可改 / 需 L0 裁定 / 存量豁免」三段，且每条给 `sed`/`edit` 可落点（文件 + 行号 + 原文片段） | — |
| **D · 待办盘点** | researcher | `reports/backlog-inventory-20261208.md`、`reports/backlog-inventory-20261208.tsv`（只读） | 现役待办全量合并：`TASKS/NEXT.md §4.0a` 未收口行、`TASKS/UPSTREAM.md §7` M 系列在飞行、`TASKS/HUMAN.md` A/B/C 未完成行、`.pi/pending/ledger.jsonl` `state!=done`、`out/mail-20261209/CALENDAR.tsv` 未来 10 天、`TASKS/next/T*.md` 状态；每行标阻塞面（人 / 设备 / 外部 / 无）与「agent 可自主？」 | tsv 每行有指针文件 + 状态行号；行数 = §4.0a 未 ✅ 行 ∪ HUMAN 未完成行 ∪ ledger 非 done ∪ 日历条目的并集（脚本产 count，md 里报三个数）；md 末给「下一轮可自主推进 top 5」（每条含首条命令） | — |

**L0 保留动作**：C 的「立即可改」由 L0 亲自 `edit`（避免 A/C 同写文件）；B 的 `out/<dir>` 删除清单由 L0 批准后单列执行；A 完成后 L0 独立复跑 `doc-sink-verify` 三对 + 复核 INDEX 首屏。

## 2. 机械判据（`gate.sh`）

1. A：`INDEX.md` 字节 ≤ 35 000，且含 sink 指针、含 §0 标题；`doc-sink-verify` 三对 `missing=0`。
2. B1/B2：两份 tsv `disposition` 只取 `archive|compress|remove|keep`；压缩件 sha 校验表全 pass；`df avail` 增量记录成对出现；`git worktree list`（本仓与 geekidos-linux 两处）均只余在用项。
3. C/D：tsv 表头固定、行数达下限、每行 `evidence` 列含 `grep|git |wc |ls |python3`。
4. 全局：`scripts/check-doctor.sh --fast` FAIL=0；`~/.pi/agent/bin/docs-health --brief` 0 FAIL；`python3 scripts/reports-index.py --check` rc=0；`python3 scripts/reports-orphan-check.py --check` rc=0；工作区新增件全部被本轮 commit 收口。
5. 诚实 SKIP：任何一项缺夹具/缺网络必须打 `[skip]` 并写原因，**不得**当绿。

## 3. 禁

- 不改 `TASKS/README.md §0` 数字（封账）、不改 `TASKS/G1.md`/`G2.md` 行内标记、不改 `DEVICE/README.md §1.1`。
- 不发任何邮件 / 不推任何 MR / 不碰 `send-approval`、`SEND.sh --send`、`mailctl` 实发路径。
- 不碰设备（本轮零上机）；不删 `backup/<SN>-*/`、不删 `out/*.img`、不删 `versions/`、不删 `patches/`。
- 不重跑 `scripts/vk-identity.py`（全局项目硬线）。
- 不新增 doctor 子门（要接线由 L0 裁定后单独派）。

## 4. 验收后待办（本轮产出，L0 收口时写进 §5）

1. C 的「立即可改」逐条落地 + 复跑门；
2. B 的 `out/<dir>` 删除候选由 L0 批准/驳回，并把结论写进 `RESOURCES/README.md §3` 指针；
3. D 的 top 5 排进下一轮派单（本对话内继续，或 `auto_switch handoff`）。

## 5. 执行记录（2026-12-08 收口）

> 结论：**全部落地**，`gate.sh` **FAIL=0**；`check-doctor --fast` **FAIL=0 WARN=0**；`docs-health` 0 FAIL；
> `reports-index --check` / `reports-orphan-check --check` rc=0；工作区 clean（提交 `ea323c7ab1` / `79e5d4e88b` / `cee35bfd24`）。

| lane | 结果 | 复核方式（L0 独立跑） |
|---|---|---|
| A 文档精简 | INDEX 92 171→30 359 B（21 段下沉）、NEXT 59 241→53 932 B | `doc-sink-verify` 两对：missing 4 行**全部**是本轮有意更正（`doc-sink-allowed.tsv` 逐行申报）；删掉一条申报 ⇒ gate 判红（负控实测） |
| B1 worktree+logs | wt/ 7 件 10.11 GiB + logs 5 批（净 122 MB） | `git worktree list`（主仓 + geekidos）均清爽；MANIFEST 7 份在 `backup/wt-archive-20261208/` |
| B2 ROM 压缩 | 5 件 zstd，16.79→11.31 GB，逐件解压回读 sha256 | `compressed-img-manifest.py --pkg` 5/0 failures；§18 端到端负控点名判红 |
| B3 out/ 回收 | 3 项 831 MB（8 项因活引用/禁删台账留 keep） | `out-status` / `out-candidate-sha` 全绿；`out/g7-20261121` 按 L0 裁定 A 保留 |
| C 更正审计 | 26 行（① 18 已落 / ② 4 由 L0 裁定 / ③ 4 豁免） | 逐条 `git diff` 抽查 5 条；`30-tasks-routing`、`check-doc-assets` rc=0 |
| D 待办盘点 | 61 行（autonomous 24 / human 19 / external 25 / device 7） | 三个计数（20/19/12）与 blocker 分布独立复跑一致 |
| E 更正落地 | 17/17 条 + UPSTREAM §60 假自述作废 + LEDGER_DOCS 增 UPSTREAM | `no-send-claim-check --selftest` 16/16 + 手造阴性对照（普通报告仍判红） |

**新增/改动的判据件**：`scripts/compressed-img-manifest.py`（新，4/4 自测）、`scripts/rawprogram-preflight.py`（`--allow-compressed` + 2 例 selftest）、`scripts/doctor/18-flashpkg-geometry.sh`（压缩态降级 + `FLASHPKG_PKG` 正/负控）、`versions/repo-boundaries.tsv`（47 行）、`versions/out-artifacts.tsv`（atl-r28 → superseded）。

**未做**：`.pi/sessions/` 1.19 GB（需用户裁决）；`out/` 8 项 keep（需先改活脚本默认根）；`§29` 存量 WARN 1 条（`out/d23-kdump` 记录指向已归档的 vk199 件）。
