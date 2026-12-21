# PLAN: 2026-12-04 待批台账队列（Q3）— `.pi/pending/ledger.jsonl` + `scripts/pending-queue.py`

来源：本轮瓶颈分析结论「Q3 待批/等待触发器队列」。动机（数字）：`archive/20261219-reports-old/pending-approvals-20261204.md`
把 21 条待办写成散文，其中 **4 条带日期触发器**（B1/B2 = 12-09；B3/B4 = 12-10）；散文台账的判据是
「人有没有记得重读」，于是每天重写一版（12-03 → 12-04 逐条搬运），到点该做的事靠记性。

## 0. 现状读数（开工实测）

| 项 | 读数 | 命令 |
|---|---|---|
| 散文台账条数 | A 3 / B 9 / C 4 / D 4 / E 7 = 27 条（含已结） | `grep -c '^| ' archive/20261219-reports-old/pending-approvals-20261204.md` |
| 带日期触发器 | 4（12-09 两条、12-10 两条） | 同上 §B |
| 外发批准台账 | `versions/send-approvals.tsv`（pending/approved + 内容指纹） | 头注 |
| 收尾事务 | `scripts/close-txn.sh` 六步已上线（Q1） | `scripts/close-txn.sh` |

## 1. lane 表

| lane | 角色 | 文件边界 | gate 命令 | 依赖 | 资源槽 |
|---|---|---|---|---|---|
| **E**（求值器） | parent | `scripts/pending-queue.py`（新建）；`.pi/pending/README.md`、`.pi/pending/ledger.jsonl`（新建） | `bash .pi/plans/2026-12-04-待批台账队列/gate.sh --lane e` | — | 无 |
| **F**（接线） | parent | `scripts/close-txn.sh`（新增 `pending` 步）、`scripts/close-txn-selftest.sh`（加 pending 用例）、`.pi/AGENT-OPS.md` §5（补一句）、`scripts/README.md`（生成器重生成） | `bash .pi/plans/2026-12-04-待批台账队列/gate.sh --lane f` | E | 无 |

## 2. 不改动声明

- **求值器只读**：不发信、不建 MR、不跑 `git push`、不调 `gh`/`glab`/`send-email`（gate A2 静态判）。
- 到期 ≠ 放行：执行仍走各条 `gate` 字段（外发补丁/信件 = `scripts/send-approval.sh`；issue 评论按现口径报备）。
- 不删 `reports/pending-approvals-*.md`（散文版作为沿革保留；真值改由台账承载，二者冲突时以台账 + 实测为准）。
- 不改 `versions/send-approvals.tsv` 的语义（那边记批准与指纹，这边记「什么时候该做什么」）。

## 3. 判据（脚本契约）

| 用法 | 判据 |
|---|---|
| `--check` | schema 全绿：必填键 / kind / state / owner 枚举 / `trigger.date` 为 `YYYY-MM-DD` / id 唯一 / `draft` 路径存在 |
| `--due` | 只列到今天为止到期的（含逾期天数） |
| `--date D` | 按 D 回放（复盘/自检口径） |
| `--brief` | 一屏：`due=N [ids] scheduled=… conditions=…`（`close-txn` 消费这一行） |
| `--json` | 一行 JSON（rc/today/counts/due/scheduled/conditions） |
| `--selftest` | 夹具台账 + 6 条阴性对照 + 3 条日期回放，全过才绿 |

退出码：`0` 正常 / `1` 台账 schema 坏或自检失败 / `2` 用法错。
`close-txn` 的 `pending` 步：`due>0` ⇒ 退码 **3**（有待人工项），台账坏 ⇒ 退码 1。

## 4. 复核安排（全局规则 7）

| 产出 | 复核者 | 方式 | 必须回报 |
|---|---|---|---|
| E | 父代理独立复跑 | `gate.sh --lane e`（py 语法 / 只读静态 / schema / 自检 / 日期回放双向量） | 退出码 + 自检数 |
| F | 父代理 | `close-txn-selftest.sh` + `close-txn.sh --only pending`（真台账） | PASS 数 + 真台账 due 读数 |

**阴性对照（门必须会红）**：`--date 2026-12-08` 必须 due=0；`--date 2026-12-10` 必须含 B1/B3/B4；
临时台账注入重复 id / 非法日期 / 草稿死链必须 `--check` 判红。

## 5. 裁定记录

| 时间 | lane | 决定 | 依据 |
|---|---|---|---|
| 2026-12-04 | E | 台账放 `.pi/pending/` 而不是 `reports/` | `reports/` 有孤儿真值门（doctor §33），台账是活件不是报告 |
| 2026-12-04 | E | `draft` 死链判红（而不是只警告） | 到点时无件可发＝该条根本不可执行，属可机械判的债 |
| 2026-12-04 | F | `due>0` 记 ATTN（退码 3）而不是 FAIL | 到期是「该做」，不是「坏了」；FAIL 会逼人为了门绿去改日期 |
