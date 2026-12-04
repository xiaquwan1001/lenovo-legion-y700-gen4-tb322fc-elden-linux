# .pi/pending/ — 待人工 / 待外发 / 待设备台账（机器可读）

> 求值器：`scripts/pending-queue.py`（只读；`--check` 校验、`--due` 到期、`--date` 回放、`--brief` 一屏）。
> 本目录取代「每轮手写一版 `reports/pending-approvals-<date>.md`」的口径：**一页散文仍可写，但真值在这里**。
> 已接线：`scripts/close-txn.sh` 的 `pending` 步每轮收尾都会打印到期项（有到期 ⇒ 退码 3 = 有待人工项）。

## 为什么要有它

`reports/pending-approvals-*.md` 里有大量**日期触发器**（「12-09 起且线程仍无人类回就 ping」）。
散文台账的判据是「人有没有记得重读」，本台账的判据是 `python3 scripts/pending-queue.py --due`。
本脚本**不发信、不建 MR、不改任何文件**：到期只代表「该做」，执行仍走 `.pi/AGENT-OPS.md` 的人工闸
（补丁/信件 = `scripts/send-approval.sh --request/--approve`；issue 评论按现口径允许但必须报备）。

## schema（一行一条 JSON）

| 键 | 必填 | 说明 |
|---|---|---|
| `id` | ✅ | 短 id（`B1`/`D4`…），全台账唯一 |
| `kind` | ✅ | `send` / `ping` / `issue` / `mr` / `device` / `human` / `gate-debt` / `external-wait` |
| `title` | ✅ | 一行说清是什么 |
| `action` | ✅ | 到期时**具体做什么**（一句话，可执行） |
| `trigger` | ✅ | `{"date":"YYYY-MM-DD","condition":"..."}` 或 `{"condition":"..."}` / `{"event":"..."}`；无 `date` 时必须有 `condition` 或 `event` |
| `owner` | ✅ | `agent`（可自主做） / `user`（人手/裁决） |
| `state` | ✅ | `open` / `done` / `cancelled` / `blocked` |
| `draft` | — | 草稿路径（相对仓库根）；**存在性由 `--check` 判**，死链即红 |
| `gate` | — | 该条要过哪道闸（如 `send-approval`） |
| `evidence` | — | 报告/日志/MID/note id 指针 |
| `note` | — | 补充（为什么这么定、前置历史） |

## 维护纪律

- **结项就地改 `state`**，不要删行（删了就没有 `closed` 计数，也没法复盘）。
- 改 `trigger.date` 只在「真的重新定时」时做；「今天没空」不是改日期的理由（那属于 `note`）。
- 新条目追加到文件末尾，id 不复用。
- 与 `versions/send-approvals.tsv`（外发批准台账）分工：那边记**批准状态+内容指纹**，这边记**什么时候该做什么**。
