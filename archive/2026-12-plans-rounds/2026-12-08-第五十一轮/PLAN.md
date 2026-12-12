# 第五十一轮（2026-12-08）PLAN —— 覆盖面重基线（修后全语料重跑）+ Mobian `#61` 到点催问 / 圆桌复扫

> 上一轮把 ATL 的 GL 归因噪声修掉了（`#865`），但 r49 的覆盖面读数（`ran_ok 11/16`）**是带噪声的版本**；
> 本轮就重出一份**修后基线**，并把 r49 的数字标为「旧口径」。另一条 = 到点外部动作（`qcom-linux#61` 5 d 催问，H9 已立）。

## lane 表

| lane | 目标 | 执行者 | 写面 | gate |
|---|---|---|---|---|
| **A** | **ATL 覆盖面重基线**：用修后夹具（`scripts/atl-run.sh`，默认前缀）重跑全语料 16 枚，出 `matrix-r51.tsv`；与 r49 的 `matrix.tsv` 逐枚对照（哪些归因变了、变的原因是否只由 #865 解释）；报告给新基线读数 + 对 r49 数字的订正说明 | L1 worker（`custom.ustc-pool/ustc-glm`） | `reports/atl-coverage-rebaseline-r51-20261208.md`、`out/atl-coverage-r51-20261208/`；`TASKS/next/T105.md` 只追加 | `gate.sh --lane a` |
| **B** | **通信/外部动作**：① 圆桌复扫（窗口从 `2026-12-07T11:30:16Z`）② `qcom-linux#61` **5 d 到点催问**（H9；发前按 `.pi/AGENT-OPS.md` §7 三件：AI 披露 / 可复现证据 / 逐条回应；发完立刻写 `SENT.md` 式报备）③ 机器人评审复扫（`--sent-mids "$(mktemp)"`） | L1 `mail-io` | `reports/comm-lane-r51-20261208.md`、`out/gitlab-20261208*/SENT.md`（若发） | `gate.sh --lane b` |

## 判据

- **A**：① `matrix-r51.tsv` ≥ **12** 行、列含 `apk/stage/attribution`；② 报告给「新 `ran_ok` n/16」与「r49 旧值 11/16」，并**逐条列出**归因发生变化的 APK + 原因；③ 任何「变了但不由 #865 解释」的行必须标出来（不许默认归功于修法）；④ 夹具自检读数照抄（`atl-sandbox.sh --self-test` 应 = 15/0）；⑤ 跑完 vscreen 无残留。
- **B**：① 窗口时刻 + INBOX 人类计数 + 圆桌逐条；② 若发催问：**改动前先 `send-approval --request`** 走闸、正文含 AI 披露与可复现证据、发后写报备文件（MID/链接/原始输出），并核对频率门；③ 复扫 rc 与三档计数；④ 明写「本轮外发 n 条（逐条列）」或「零外发」。

## 边界

- A 只跑 `vscreen lob-remake`，禁 `:0`；不改基线前缀内容；不改 ATL 源树。
- B 只读为主；唯一允许的写面 = 若催问放行后发到 `gitlab.com/mobian1/qcom-linux` 的**一条评论**；不得开新 issue/MR；不碰内核邮件面。
- 不碰 `TASKS/NEXT.md`/`INDEX.md`/`G2.md`（L0 收口统一写）；外部命令 `timeout -k`；下载/gh 走默认代理。

## 收尾（L0）

`gate.sh --all` rc=0 → `reports-index.py` → `gen-history.sh` → `docs-health` → `check-doctor` FAIL=0 → session → commit。
