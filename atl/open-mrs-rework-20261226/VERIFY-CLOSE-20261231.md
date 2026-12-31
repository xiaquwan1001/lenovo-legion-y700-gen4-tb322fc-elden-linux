# VERIFY-CLOSE-20261231 — ATL 8 open MR 外发核验与遗留裁决（只读核验 + 决策，无外发）

> 继 [SENT-20261227.md](SENT-20261227.md) 之后（attempt=2）。本轮**未执行**任何 push / PUT / POST / resolve / 转 ready；
> 只读回读 GitLab API（token 来自 `~/.config/pi-auto/tokens.env`，未打印）并落盘本裁决。

## 0. 数字结论

- **live 回读 8/8 一致**：8/8 MR head sha = fork 分支 head；upstream master 仍 `2db81583224fa23503ef38ada9dcc25340a5652a`。
- **流水线 8/8 `success`** 且 sha 与各 MR head 匹配（均为旧流水线结果，非新一轮测试）。
- **线程 8/8 `blocking_discussions_resolved=true`，unresolved resolvable discussions = 0**（`!373` 2 条、`!375` 1 条已 resolved）。
- **描述 8/8 = 2026-12-30 精简稿**（`atl/drafts/upstream/polish-pack-20261230/README.md` 对应英文块，逐字节相等；无尾换行，GitLab 存储口径）。
  **注**：12-26 的旧改稿（`mr*/MR-DESCRIPTION.reworked.md`）已被 12-30 精简稿取代；线上描述**不再**与旧改稿逐字相等，这是后续人工更新，不是漂移。
- **Draft 状态**：`!379`、`!383` 保持 `draft=true`；其余 6 条非 Draft。
- **无新维护者回复**：最新非系统评论仍为 12-27 我方 note（`!374` `4581183207`、`!375` `4581183223`、`!379` `4581183302`）；`!383`/`!376` 0 评论。
- **遗留人工门 未解**：`!374`/`!375`/`!376`/`!379`/`!383` 的线上 6 条 commit message 仍是 agent 建议稿，作者尚未人工重写（Mis012 12-18 `fully human-written`）。

## 1. 回读明细（2026-12-31 UTC）

| MR | sha（MR = fork） | draft | pipeline | unresolved discs | 描述长度（= 12-30 精简稿） |
|---|---|---|---|---:|---:|
| `!368` | `a8abcf5d0eda` | false | `3221266881/success` | 0 | 541 |
| `!369` | `e1de0b74ae48` | false | `3221267313/success` | 0 | 374 |
| `!373` | `c123b7620e0b` | false | `3221264655/success` | 0 | 376 |
| `!374` | `e82ae5459b7c` | false | `3251676072/success` | 0 | 365 |
| `!375` | `ecb8a626c0d0` | false | `3251676594/success` | 0 | 436 |
| `!376` | `db7bf794e84e` | false | `3251680000/success` | 0 | 433 |
| `!379` | `e2301ce3015a` | **true** | `3251680765/success` | 0 | 679 |
| `!383` | `faa531968ffe` | **true** | `3251673365/success` | 0 | 525 |

## 2. 遗留裁决（本轮不执行外发）

### 2.1 `!383` 是否转 ready → **保持 Draft（不转 ready）**

理由（未解条目不冒充已解）：
1. 当前 head `faa53196` 的 commit message 仍是 agent 建议稿；Mis012 12-18 明确 `commit messages must be fully human-written`。
   在作者人工重写提交说明前转 ready，会把该口径问题带到待合入状态。
2. `!379` 的嵌套 `GMainLoop`/30 s 设计问题尚未获维护者答复，`!383` 描述已声明与 `!379` 的关系；
   等作者重写提交说明时一并决定（转 ready 触发条件：作者人工重写并 push 新 sha + 确认接受「点击后是否回调 listener 未证实」边界）。
3. 12-30 精简稿已把无按钮 `window.close` 行为证据与按钮点击后边界写在描述里，无需再改描述。

### 2.2 `!374` 是否拆两 MR / 补 `Signed-off-by` → **不拆、不补**

- **不拆两 MR**：两个缺方法桩同属 `#130` AndroidX 启动 `NoSuchMethodError`（`ViewGroup.setTransitionGroup`、`WindowInsets.inset`）；
  维护者 `4521406221` 只批评 commit message 过长，未要求拆分；我方回帖 `4581183207` 已写明「若更希望拆成两个 MR 请告知」。
  拆分会新建额外 MR 且无维护者请求，保持现状。
- **不补 `Signed-off-by`**：12-30 精简稿未携带签署行（`!373`/`!379`/`!383` 同样移除），项目根 README/CI 与维护者原话未要求 MR 描述必须署名；
  DCO 签署是内核上游口径，ATL 为 GitLab MR 通道；不代签，由作者本人决定是否恢复。
- **附注（未改）**：`!374` 提交说明含 `Closes #130`，当前描述写 `Refs #130`；保持现状不静默改语义，
  作者人工重写提交说明时自行确认合并是否自动关单。

### 2.3 `!368` / `!369` → 不动（无风险，无外发动作）。

## 3. 未做 / 边界

- 未上机、未重跑构建/单测（沿用 12-26 本地构建与 12-26 真机 `!383`/`!379` 读数，及 12-29 AT-SPI 增量已在 12-30 精简单中反映）。
- 未调用已移除的 `upstream-gate`，未重跑 dedup/probe/flood 快照（本轮零外发，无 TTL 需求）。
- 未 `git add`/`git commit`；主仓只新增本文件。
