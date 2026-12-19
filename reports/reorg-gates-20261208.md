# 报告：门禁机械化缺口盘点（2026-12-08 · lane B）

> 只读盘点。判据来源 = 用户第二条硬要求「判据/门禁/调度尽量机械化，AI 只负责生产」。
> 逐行台账 = `reports/reorg-gates-20261208.tsv`（125 行，每行一条可复现命令）。本文件只给结论与顺序。
> 本轮未改任何既有文件、未跑任何写盘门（只跑 `check-doctor.sh --list` / `-h`）。

## 0. 计数表

| 项 | 读数 | 证据（可复现） |
|---|---|---|
| plan-local 门文件总数 | **119**（47 `gate.sh` + 72 `gates/*.sh`；`gates/*.py` = 0） | `ls .pi/plans/*/gate.sh .pi/plans/*/gates/*.sh .pi/plans/*/gates/*.py \| wc -l` |
| 其中总行数 / 总字节 | **7675 行 / 374323 B** | `cat .pi/plans/*/gate.sh .pi/plans/*/gates/*.sh \| wc -lc` |
| 带 `gates/` 的计划目录 | 15 / 69 | `ls -d .pi/plans/*/gates \| wc -l`；`ls -d .pi/plans/*/ \| wc -l` |
| 已有 doctor 子门 | **48**（`--list` 现查；PLAN.md §0 写「49 门」⇒ 与实测差 1，见下条注） | `scripts/check-doctor.sh --list \| wc -l` |
| 其中真正执行 plan-local 门的 | **0**（6 处 `pi/plans` 引用全是来由注释 + `45` 的语料面） | `grep -rl 'plans/\*/gate.sh' scripts/doctor/ \| wc -l`；`grep -rn 'pi/plans' scripts/doctor/ \| grep -v pyc \| wc -l` |
| TSV 数据行 | **125**（119 plan-local + 6 个 `checks/*.py` 重复件） | `tail -n +2 reports/reorg-gates-20261208.tsv \| wc -l` |

**裁决分布**（TSV `verdict` 列）：

| 类别 | 行数 | 含义 | 批次 2 动作 |
|---|---|---|---|
| `promote` | **5** | 判据通用、无任何 doctor 门覆盖，且守的是**常驻基础设施** | 提升为 `scripts/doctor/50–54`，`接门` 进 `check-doctor.sh` |
| `dedup` | **17** | 同一判据在多个 plan-local 件里各写一份（含 5 份 `a_check_report`、6 份 `lines_kept/sink_d10`、2 份 mail-ledger、2 份 multiset） | 合成一处真值脚本 + 一条门，其余 `退役` |
| `covered` | **3** | 判据已被现有 23/29/31/33/40/46 门或 `scripts/msg-style-check.py` 覆盖 | 本地副本直接 `退役`（不新建门） |
| `archive` | **100** | 一次性轮次门（报告锚点 / 字节下限 / 关键词面 / 当轮 sha 快照） | `mv` 进 `archive/plans-20261208/<slug>/`，随计划归档 |
| 合计 | 125 | | |

**一句话结论**：118→119 个 plan-local 门里 **100 个（84%）是一次性轮次门**，随计划进 `archive/` 即可；
5 个 `promote` 全是「常驻基础设施的契约门」（pending-queue / close-txn / host-queue / device-job / build-slot）——
这五件基础设施今天**只被一次性轮次门守过一次**，轮次一归档就等于**无人守**。

> 注（口径冲突，不自行抹平）：`PLAN.md` §0 与 `archive/20261219-reports-old/gate-matrix-refresh-20261202.md` 都写「49 个门」，
> 但 `scripts/doctor/` 实有 50 个 `.sh/.py`，其中 `_lib.sh`（共享库）与 `ab-bench.sh`（基准器）不进 `--list` ⇒
> **登记子门 = 48**。差 1 的来源未考（可能是把 `_lib.sh` 算进 49，也可能是清单未随某次退役同步）；
> 本报告一律用现查值 48，后续引用请先跑 `scripts/check-doctor.sh --list | wc -l`。

## 1. 建议提升清单（5 个文件级 + 4 个抽取级）

> 「现有重复」列的命令都现查得到；「fail 时机」= 提升后在什么状态下判红；「阴性控制」= 反作弊/自测怎么证明门有判别力。

### 1.1 文件级 promote（整文件判据搬进 doctor）

**① `50-pending-ledger.sh`** — 源 `.pi/plans/2026-12-04-待批台账队列/gate.sh`
- 判据：`.pi/pending/ledger.jsonl` schema 合法（`pending-queue.py --check`）+ `--json` 形状 + 日期回放（12-08 due=0 / 12-10 命中 B1,B3,B4）+ 坏台账（重复 id）必红。
- 为何通用：台账是**常驻**真值（`AGENT-OPS.md` §5 明写「待批/等待项的真值」），每天被 `host-queue` 读；轮次门归档后没人再验。
- 现有重复：`grep -rc 'pending-queue' .pi/plans/*/gate.sh` → 2 个文件（本件 + `2026-12-04-第十二轮`）各写一遍。
- fail 时机：台账某行缺 `id/kind/due_at`、id 重复、到期求值器改坏。
- 静/阴性控制：把真台账首行复制成两行喂 `--check --ledger`，必须 `rc=1` 且输出「id 重复」；正常台账必须 `--date 2026-12-08 --brief` 得 `due=0`。

**② `51-close-txn.sh`** — 源 `.pi/plans/2026-12-04-收尾事务队列/gate.sh`
- 判据：`close-txn.sh` 存在三态退码（0/1/3 + 用法 2）、`ALL_STEPS` 含 `pending`、`step_pending()` 在位、`https` 远端拒推分支在位、`timeout -k` 覆盖 ≥3 处。
- 为何通用：收尾唯一命令版，**每条会话都跑**；目前只有一次性门验过它的形状。
- 现有重复：`grep -rc 'ALL_STEPS' .pi/plans/*/gate.sh` → 2 处。doctor 内 0（`grep -rl 'close-txn' scripts/doctor/` 空）。
- fail 时机：步骤被删/改名、退码语义回退成单值、拒推分支被删。
- 阴性控制：`close-txn-selftest.sh` 已 70 断言；门里再跑一次 `--only pending --dry-run`，并断言「删掉 `pending` 后 `ALL_STEPS` 解析必红」的变异用例。

**③ `52-host-queue.sh`** — 源 `.pi/plans/2026-12-04-只读巡检队列/gate.sh`
- 判据：`host-queue.sh` 的 `--dry-run/--json` 面在、`systemd --user` timer 出口在、**零设备通道零外发**（0 处 ssh/fastboot/sendmail/os.system）、`timeout -k` 与 `nice` 在位。
- 为何通用：`elden-host-queue.timer` 每 15 min 无人值守跑；「不碰设备/不外发」是安全边界，不能靠记性。
- 现有重复：doctor 内 0；`grep -rl 'host-queue' scripts/doctor/` 空。
- fail 时机：有人给巡检件加了 ssh/外发调用，或 timer 指向消失。
- 阴性控制：临时把 `ssh` 字样塞进副本脚本，门必须判红（现成 `A2 不碰设备（0 处）` 已是这条，搬过去保留）。

**④ `53-device-job.sh`** — 源 `.pi/plans/2026-12-04-设备窗事务队列/gate.sh`
- 判据：runner 不自造设备通道（0 处）、持锁走 `lib-device-lock.sh`（单一真源）、不自拼锁路径、`timeout -k` 包裹数、`pre` 断言失败即不执行。
- 为何通用：`AGENT-OPS.md` §2「设备窗 = 一笔事务」的机器面；设备动作是全项目最高风险面。
- 现有重复：doctor 内 0；06/17 只查静态卫生（timeout/BatchMode/pkill），不查「持锁走 lib」。
- fail 时机：新 spec 绕开 `device-lock.sh`、或 runner 直接 `ssh`。
- 阴性控制：造一笔 `pre` 必失败的 spec，`--dry-run` 必须 rc≠0 且不打设备动作。

**⑤ `54-build-slot.sh`** — 源 `.pi/plans/2026-12-04-资源槽自取自放/gate.sh`
- 判据：`env-build.sh` 取槽/放槽调用在位、`ELDEN_NO_SLOT` 开关、`ELDEN_SLOT_STRICT` 严格档、**`drop` 必须在 `make` 之后**（行号序）。
- 为何通用：`AGENTS.md`「构建抢槽位」是硬规则；槽泄漏会连累所有并行 lane。
- 现有重复：doctor 内 0（`grep -rl 'build-slot' scripts/doctor/` 空）；`build-slot` 本体在 `~/.local/bin`（仓外，无自检门）。
- fail 时机：`kbuild()` 被改成裸 `make`、`drop` 被移到 `make` 前、严格档被删。
- 阴性控制：句法级断言（`dp > mk` 行号比较）本身就是变异检测；再加一条「临时删 `drop` 行 ⇒ 必红」。

### 1.2 抽取级（文件仍 `archive`，但先把这条判据搬走）

**⑥ `scripts/lib-gate-report.sh`**（dedup，5 份 `a_check_report`；**不新建门号**，复用 `33-reports-orphan.sh` 的语料面）
- 判据：报告契约（最小字节 + 必备小节 + 阴性对照「桩报告必红」）。
- 现有重复：`grep -ln 'a_check_report()' .pi/plans/*/gates/_common.sh` → 5 份，**5 个不同 md5**（同名函数 5 种口径）。
- 处置：抽成一个库函数（参数：报告路径 / 必需小节表 / 最小字节），5 处改成调用；门本身复用 `33-reports-orphan.sh` 的语料，不新建测量器。

**⑦ `scripts/doc-sink-verify.py` + `55-doc-sink.sh`**（dedup，6 份 + 4 个门）
- 判据：文档下沉的**多重集回找**（搬走的行一行不少）+ 降幅阈值 + 指针行 + 阴性对照（删一行必红）。
- 现有重复：`md5sum .pi/plans/*/checks/lines_kept.py` → 4 份里 3 份同 md5、1 份不同；`sink_d10.py` 2 份 md5 不同。`grep -rl '多重集' .pi/plans/*/gate.sh` → 4 个门各写一遍调用。
- 处置：`scripts/doc-sink-verify.py`（`--baseline --current --sink --negctl`），`55-doc-sink.sh` 在 `55` 位接门。

**⑧ `56-mail-ledger.sh`**（dedup，3 个门重复同一件事）
- 判据：`send-rate.py --check/--stats` 频率读数在报告里、台账末行未被改写、`bot-review-check.py --offline` 的「未核 N / 未投递 M」阈值。
- 现有重复：`grep -rlc 'bot-review-check' .pi/plans/*/gate.sh .pi/plans/*/gates/_common.sh` → 第三十七 / 第三十九 / 第二十九轮三处各写一遍阈值（17/13、0/24、系列 ≥3）。
- 处置：阈值进 `versions/mail-ledger-thresholds.tsv`，门只读表；`fail` 时机 = 台账变差或报告缺读数。

**⑨ `57-lane-scope.sh`**（promote，抽取自 10+ 个派发轮）
- 判据：lane 越界——`git status --porcelain` 的改动集合必须落在本 lane 白名单内。
- 现有重复：`grep -rl 'status --porcelain' .pi/plans/*/gate.sh` → 至少 10 个（六/七/八/九/十/十二/十三/十一轮、第三十八轮、上游发信轮），每个都手写一张正则白名单，**互相不一致**。
- 为何通用：`.pi/CONCURRENCY.md` §2「文件归属不重叠」是并发地基；`scripts/lane.sh` **没有**越界检查（`grep -c boundary scripts/lane.sh` = 0）。
- 阴性控制：造一个白名单外文件（`touch .pi/tmp-scope-probe`）⇒ 必红。

**⑩ `58-no-send-claim.sh`**（promote，抽取自 10+ 轮）
- 判据：报告/草稿自称「零外发」时，正文不得出现实发痕迹（`Result: 250` / `已发送` / `SEND.sh --send` / `gh issue comment --`）。
- 现有重复：`grep -rl '零外发' .pi/plans/*/gate.sh .pi/plans/*/gates/_common.sh` → 10+ 处各写一份正则；`scripts/` 内**无对应实现**（`grep -rl '零外发' scripts/*.sh scripts/*.py` 空）。
- 为何通用：`AGENT-OPS.md` §7 外发闸的**事后**判据；当前只有 `42-send-preflight.sh` 管**事前**。

## 2. 手写纪律 → 机检映射（缺口逐条）

依据 = `.pi/AGENT-OPS.md` §5 收尾判据 + §3 研发纪律、`TASKS/README.md`「维护纪律」、`INDEX.md` §2（会话 8 条 + 时间序裁决）、`.pi/CONCURRENCY.md`。

| # | 手写纪律（原文出处） | 现有机检 | 状态 |
|---|---|---|---|
| B1 | 收尾①「产物/证据落文件」§5 | `33-reports-orphan.sh`（只管 `reports/` 是否被引用）、`13-assets.sh`（引用路径是否存在） | **半机检**：`sessions/`、`patches/` 的「必须有产物」无门 |
| B2 | 收尾②「同步 SSOT 口径」§5 | `15-timeline.sh`（只管 INDEX §0 核对日期 vs 最新会话证据 + `vkNN` 出现在 DEVICE §1.1） | **半机检**：`TASKS`/`PITFALLS` 口径与实测不一致无门 |
| B3 | 收尾③「设备留安全态并写明」§5 | 无（`46` 查在机 vk ≥ 账本末行，`47` 查单一 DM，都不等于「安全态」） | **缺口** |
| B4 | 收尾④「`check-doctor` FAIL=0」§5 | 门本身 | 已机检 |
| B5 | 收尾⑤「`git commit` 且工作区干净」§5 | 仅 `scripts/close-txn.sh` 的 `git` 步（`dirty==0 且每远端 ahead==0`），**且只在 `--commit/--push` 时才跑** | **缺口（doctor 内 0）**：`grep -rl 'porcelain' scripts/doctor/ \| wc -l` = 0 |
| B6 | 收尾⑥「磁盘减重走 `repo-slim.py`」§5 | 无 doctor 门（`grep -rl 'repo-slim' scripts/doctor/` 空） | **缺口** |
| B7 | 「提交+推送绑定，不留领先提交过夜」§3 | `close-txn` 的 `ahead==0` + 11-hooks；无 timer 级门 | **半机检** |
| B8 | 「设备写文件一律 `device-ctl put`，禁 `ssh 'cat > f'`」§3 | 无（`17-shell-hygiene.sh` 查 timeout/BatchMode/管道/pkill，**不查** `device-ctl put`：`grep -c 'device-ctl put'` = 0） | **缺口** |
| B9 | 「状态词只允许 未解/未证实/未上机」§5 | 无（`grep -rl '未证实' scripts/ scripts/doctor/` 空） | **缺口** |
| B10 | 会话规则 1「只写 1 个新文件、不建索引表」INDEX §2 | 无 | **缺口** |
| B11 | 会话规则 3「文件头 6 字段（含 pi 会话 id / ★SSOT 待并入）」INDEX §2 | 仅 `recent-sessions.sh` 打印该字样，无校验（`grep -rl 'SSOT 待并入' scripts/doctor/` 空） | **缺口** |
| B12 | 会话规则 4「状态数字只改一处」INDEX §2 | `s16-tasks-counts.py`（TASKS §0 ↔ 计数脚本） | 已机检 |
| B13 | 会话规则 6「PITFALLS 索引行 ≤800 B」INDEX §2 | `s07-08-docs.py` §8 | 已机检 |
| B14 | 会话规则 7「不写死计数，必须现查」INDEX §2 | `s16` 只管 TASKS §0 那一处；正文里「共 N 条」无门 | **半机检** |
| B15 | 时间序 1「同一事实只允许一个当前口径」INDEX §2 | `15-timeline.sh` 只管 §0 日期/`vkNN` 两处 | **半机检** |
| B16 | 时间序 3「旧说法就地改 `~~旧~~ 作废（日期+指针）`」INDEX §2 | 无（`grep -rl '作废（20' scripts/doctor/` 空） | **缺口** |
| B17 | 时间序 4「改口径同轮改完所有引用点」INDEX §2 | 部分靠 `33`（孤儿）+ `13`（死链）；「引用点全改」无门 | **半机检** |
| B18 | TASKS 维护纪律「章节标题逐字保留 / 新增行进章文件」 | `30-tasks-routing.py`（6 类坏件自检） | 已机检 |
| B19 | TASKS 维护纪律「本文件目标 < 20 KB」 | 无（`30-tasks-routing.py` 无体积判据） | **缺口** |
| B20 | CONCURRENCY §2「lane 只写自己路径」 | 无（见 §1.2 ⑨；`scripts/lane.sh` 无 plausibility 检查） | **缺口** |
| B21 | CONCURRENCY §1「单写者」 | 无（依赖人工/派工单约定） | **缺口** |
| B22 | ORCHESTRATION「worker 自报不可信 → L1 独立复跑」§3 | 无（`close-txn` 只跑确定性件） | **缺口（人/agent 纪律）** |

**小计：纯缺口 12 条**（B3、B5、B6、B8、B9、B10、B11、B16、B19、B20、B21、B22）+ **半机检 6 条**（B1、B2、B7、B14、B15、B17）+ 已机检 4 条（B4、B12、B13、B18）。
批次 2 优先吃 3 条成本最低、收益最大的：**B5（工作区干净）→ 接进 `51-close-txn.sh`**、**B8（`device-ctl put`）→ 规则加进 `17-shell-hygiene.sh` 的 `check-shell-hygiene.py`**、**B16（作废标记格式）→ 加进 `s07-08-docs.py`**。

## 3. 批次 2 执行顺序（每步带验证命令）

> 原则：**先建真值脚本、再接门、最后归档**。任一步 `check-doctor.sh --fast` 必须 FAIL=0 才允许下一步。

1. **建 5 个真值脚本 + 5 个门（50–54）**，只搬判据、不搬报告路径。
   验证：`for f in 50-pending-ledger 51-close-txn 52-host-queue 53-device-job 54-build-slot; do bash scripts/doctor/$f.sh | grep -E '\[FAIL\]' ; done` 全空。
2. **`接门`**：在 `scripts/check-doctor.sh` 的 `ALL`/`FAST` 里登记 50–54，并同步 `-h` 头注释。
   验证：`scripts/check-doctor.sh --list | wc -l` = 54；`scripts/check-doctor.sh --fast` FAIL=0。
   定档：50/51/52/54 进 fast（纯文本 + 本地脚本），53 进 full（可能要 jq/锁）。
3. **抽 3 个 dedup 真值件**（`lib-gate-report.sh`、`doc-sink-verify.py`、`56-mail-ledger.sh`），5 份 `a_check_report` + 6 份 `lines_kept/sink_d10` 改调用后**逐份比对行为不变**。
   验证：`md5sum .pi/plans/*/checks/lines_kept.py | awk '{print $1}' | sort -u | wc -l` = 1；`bash scripts/check-doctor.sh --fast` FAIL=0。
4. **抽 2 个越界/零外发门（57/58）**，先把 10+ 份手写正则压成一张 `versions/lane-scope.tsv`。
   验证：`grep -rc 'status --porcelain' .pi/plans/*/gate.sh | grep -v ':0' | wc -l` → 0（全部改走 57）。
5. **`退役` 一次性门**：100 个 `archive` 行连同计划目录 `mv .pi/plans/<slug> archive/plans-20261208/<slug>/`，每个 slug 首行写「门已退役 + 取代者（50–58 或 doctor 编号）+ 日期」。
   验证：`ls .pi/plans/*/gate.sh .pi/plans/*/gates/*.sh 2>/dev/null | wc -l` → 0；`ls archive/plans-20261208 | wc -l` = 15（带 gates 的目录）+ 派发轮。
6. **补 3 条便宜缺口**：B5 进 `51`、B8 进 `check-shell-hygiene.py`、B16 进 `s07-08-docs.py`。
   验证：`sed -n '1,3p' TASKS/README.md >/dev/null`（不写盘）；造一条 `~~旧~~ 无作废行` 的临时 md 喂 `s07-08-docs.py --only 7` 应判红；`git status --porcelain` 手工造一个脏文件后 `51` 必红。
7. **收口**：`scripts/close-txn.sh`（只读跑）→ FAIL=0；`reports/gate-matrix-*.tsv` 用 `scripts/gate-matrix.py --measure` 重出一份，确认 fast 档墙钟没被 4 个新门拖破 5 s 软阈值。
   验证：`scripts/check-doctor.sh --json | python3 -c 'import json,sys;d=json.load(sys.stdin);print(d["fail"],d["warn"])'` → `0 0`（WARN 若升必须逐条归类）。

> **不做什么**：不新建「门禁框架」、不写第六套报告契约解析器、不把 `archive` 行的判据再实现一遍——
> `archive` 的一律照 §3.5 `退役`，需要持续守的已经在 §1 的 50–58 里各就各位。
