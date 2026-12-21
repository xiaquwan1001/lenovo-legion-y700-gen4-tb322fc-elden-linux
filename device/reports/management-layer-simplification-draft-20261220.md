# 管理层简化与单一化 —— 设计草案（2026-12-20）

> 背景 = 本轮 4 例状态漂移（`TASKS/dim/D22.md` 顶行 / 主机 3.0G 半成品 / `.pi/pending/ledger.jsonl` B24↔H43 / 同日两份矛盾报告）
> ＋既有审计 `reports/human-entries-audit-20261212.md`（「8 个写入面 / 3 套编号 / **0 道一致性门**」）
> ＋`reports/agent-degradation-audit-20261219.md`（旧产物/旧报告仍在可命中面，12-19 事故即由此触发）。
> **性质 = 草案（只读设计，不含实现）**；待用户裁 §4 后再分阶段落地。未改 SSOT、未外发、未碰设备。

## 0. 一句话设计

**把「状态」与「叙述」分开**：状态**只存一份机读库（单源）**；所有人类读面（HUMAN / dim / NEXT / UPSTREAM / INDEX §0）**由库生成或只作指针**；
**叙述**（`reports/` / `TASKS/sessions/`）只追加、**永不承载状态**。状态变化是**事件（append）**，不是**改文本**；每一项带**终态锚（anchor）**，由门机检。

## 1. 现状（要消除的面）

| 面 | 现在承载什么 | 本轮暴露的漂移 |
|---|---|---|
| `TASKS/HUMAN.md` | 人工项在办/已办（H 编号，手写） | #436 已在「已完成」表，但 ledger 仍 open |
| `.pi/pending/ledger.jsonl` | 待人工/待外发/待设备（B 编号） | B24 漏改 state |
| `TASKS/next/T*.md` | 任务正文（T 编号） | — |
| `TASKS/dim/D*.md` | 维度顶行状态（手写） | D22 顶行 12-08 未随 12-19/12-20 更新 |
| `TASKS/NEXT.md` | §4 短表 + 轮次段（手写） | D22 写「✅」与 D22.md「⛔」冲突 |
| `TASKS/UPSTREAM.md` §7 | 上游 M 行（手写） | — |
| `INDEX.md` §0 | 路线进度总览（手写） | 核对日期手工维护 |
| `reports/*.md`（~600） | 叙述 + 「待你/待放行」 | 被下游**当状态读**并复制 |

根因 = **状态被写成多份手写文本**，且「办结」只回写其中一处；跨面一致性**没有门**（`50-pending-ledger.sh` 只校 schema/到期；`human-ledger-check.py` 只校 HUMAN.md↔INDEX/NEXT/UPSTREAM/README，**不读 ledger 内容**；`15-timeline.sh` 只比 INDEX §0 日期）。

## 2. 设计

### 2.1 单一状态库（store）

- 位置（待裁，见 §4）：`.pi/pending/ledger.jsonl`（**推荐**，已是对外/人工/设备的既有真值）或新建 `.pi/state/items.jsonl`。
- 每项 schema：
  ```
  id, aliases[], kind, title, owner, state, created, updated,
  trigger{date|condition}, gate, anchors[], evidence[], links{report,issue,file}
  ```
- `state ∈ {open, doing, blocked, done, cancelled, void}`。
- **终态锚（anchor）**：`done`/`cancelled` 必须给可机检的终态证据：
  | 锚形态 | 判据 |
  |---|---|
  | `file:<path>` / `file-gone:<path>` | 存在 / 不存在 |
  | `issue:<host>/<proj>#<iid>=closed` | 在线时查 API state |
  | `smtp:<SENT.md>:Result=250` | SENT.md 内有 250 回执 |
  | `commit:<sha>` / `merge:<mr>=merged` | 在库 / MR merged |
- **事件式**：状态变化 = 追加 transition 行（`{id,from,to,at,by,evidence}`），**不删行**（沿用现有 ledger 纪律）。

### 2.2 生成视图（views）

人类读面**由 store 生成**（regen + diff 门）：
- `TASKS/HUMAN.md` §A/§B/§C ← `owner=user & state∈open/blocked`；「已完成」← `state∈done/cancelled`
- `TASKS/dim/D*.md` 顶行 ← 对应 item 的 state 一句话
- `TASKS/NEXT.md` §4 短表 ← area 分组
- `TASKS/UPSTREAM.md` §7 行 ← `kind=upstream`
- `INDEX.md` §0 路线进度 ← 聚合（每路线：在飞/已办 + 最后 transition）
- `.pi/taskboard-pointer.md` 已是生成件（沿用其「生成块入库 + `--check` 门」先例）
- **叙述**（reports/sessions）不生成，只追加；**禁止把状态文本复制进叙述**，改为 `see item <id>`。

### 2.3 门（`scripts/doctor/NN-state-consistency.sh`）

| 腿 | 判据 |
|---|---|
| A | schema / id 唯一 / 必填字段 |
| B **锚门** | `done` ⇒ anchors 全过；`open/blocked` ⇒ anchors 的**终态条件不得已成立**（**这正是抓 B24↔#436、3.0G、D22 的那道**） |
| C **视图新鲜** | regen 后 diff 为空 |
| D **别名一致** | H/B/T/M/R 是同一 store 的别名，别名↔id 唯一映射 |
| S 自测 | 坏样本必红（done 无锚 / open 但锚已成立 / 视图漂移 / 别名重复）；**空夹具必 SKIP 不得 PASS** |
| X 阴性对照 | 注入坏值必红（技能 `criterion-self-proof` 口径） |

### 2.4 办结钩子（hooks）

- 唯一状态写入口 = `scripts/state.py done|block <id> --anchor ...`（其余面禁手改 state）
- `scripts/close-txn.sh` 收尾步：regen 视图 + 跑 state-consistency
- 上游办结（issue closed / MR merged）→ 收尾时 append transition（堵 #436 型漏改）

### 2.5 陈旧物标记

- `out/` 与旧报告加机读 `obsolete` 标记（如 `OBSOLETE.tsv` 或 front-matter `obsolete: <date> <reason>`）；
- 门扫「正文含可复制命令但已 obsolete」⇒ WARN（防 12-19 型「照抄旧报告命令」事故）。

## 3. 迁移（分阶段，行为先不改）

| 阶段 | 动作 | 退出判据 |
|---|---|---|
| **P0** | 从现有 ledger + HUMAN + dim + NEXT + UPSTREAM 一次性迁移成 store（逐项补 anchors）；门以 **WARN** 上线；视图**同时**保留手工版与生成版做只读 diff | diff 差异清单成文；store schema 全绿 |
| **P1** | 视图切生成；手工段落冻结为叙述；写入口收敛到 `state.py` | 视图 diff 为空；手写 state 文本计数 → 0 |
| **P2** | 门转 **FAIL**；hooks 接线；旧面标「只读/生成」 | 任取 open 且锚已成立 ⇒ 必红（阴性对照）；doctor FAIL=0 |

## 4. 待裁

1. **单库选型**：扩展 `.pi/pending/ledger.jsonl`（保 B 号，最小改动）**（推荐）** / 新建 `.pi/state/items.jsonl`（更干净） / 统一到 `taskboard`（已有 CLI+pointer 门，但语义偏「机械领取」）。
2. **编号**：保留 H/B/T/M/R 别名（历史引用多），store 内 `aliases[]` 唯一映射；**不重排**。
3. **视图是否入库**：按 `taskboard-pointer` 先例（生成块入库 + `--check` 门）。

## 5. 判据（草案自证）

- 任取一 `done` 项：anchors 可机检过。
- 任取一 `open` 项且其锚的终态条件已成立 ⇒ 门**必红**（阴性对照，证判别力）。
- 视图 regen diff 为空；store schema 全绿。
- 面数口径：**8 面 → 1 库 + N 生成视图 + 1 门**；手工状态文本计数 = 0（除叙述）。

## 6. 不做什么

- 不删历史叙述；不重排编号；不引 DB（JSONL 足够）；不一次性大改（分阶段、门先 WARN）。

## 7. 指针

- 漂移实例：`reports/human-decisions-20261220.md`、`reports/incident-20261219-mobian-rootfs-mistake.md`、`.pi/pending/ledger.jsonl` B24/B34、`TASKS/dim/D22.md`
- 既有审计与门：`reports/human-entries-audit-20261212.md`、`reports/agent-degradation-audit-20261219.md`、`scripts/doctor/50-pending-ledger.sh`、`scripts/human-ledger-check.py`、`scripts/doctor/15-timeline.sh`
