# REPORT: 2026-12-04 待批台账队列（Q3）— 验收读数

## 0. 交付件

| 件 | 作用 |
|---|---|
| `scripts/pending-queue.py`（430 行） | 台账求值器：`--check` / `--due` / `--date` / `--brief` / `--json` / `--selftest`；**只读**（gate A2 静态判 0 处外发/写盘调用） |
| `.pi/pending/ledger.jsonl`（20 条） | 待人工/待外发/待设备台账（11 open / 2 blocked / 6 done / 1 cancelled），从 `archive/20261219-reports-old/pending-approvals-20261204.md` 机械搬运 |
| `.pi/pending/README.md` | schema + 维护纪律（结项改 `state` 不删行；改日期不是「今天没空」的出口） |
| `scripts/close-txn.sh` | 新增 `pending` 步（`ALL_STEPS` 变 7 步）：`due>0` ⇒ 退码 3，台账坏 ⇒ 退码 1 |
| `.pi/AGENT-OPS.md` §5 | 一句接线：真值在台账，散文版降为沿革 |

## 1. 验收读数（父代理独立复跑）

| # | 判据 | 命令 | 读数 |
|---|---|---|---|
| 1 | 求值器自检 | `python3 scripts/pending-queue.py --selftest` | **14/14 PASS** |
| 2 | lane E 门 | `bash .pi/plans/2026-12-04-待批台账队列/gate.sh --lane e` | **rc=0**（14 项） |
| 3 | lane F 门 | `...gate.sh --lane f` | **rc=0**（11 项，含全量 doctor FAIL=0） |
| 4 | 收尾事务自检 | `bash scripts/close-txn-selftest.sh` | **70/70 PASS**（Q1 时 63，本轮 +7） |
| 5 | 真台账今日 | `bash scripts/close-txn.sh --only pending` | rc=0：`due=0 [-] scheduled=4 conditions=7 open=11 closed=9` |
| 6 | 12-10 回放 | `python3 scripts/pending-queue.py --date 2026-12-10 --brief` | `due=4 [B1,B2,B3,B4]` —— 与散文台账的「12-09 起 / 12-10 起」口径一致 |

## 2. 阴性对照（门会红）

| 对照 | 做法 | 实测 |
|---|---|---|
| 日期回放阴性 | `--date 2026-12-08` | `due=0`（不是「什么都命中」）✅ |
| 重复 id | 同 id 两行 | `--check` rc=1 且报「id 重复」✅（gate X） |
| 非法日期 | `trigger.date=2026-13-01` | 判红 ✅（selftest） |
| 草稿死链 | `draft=/nonexistent` | 判红 ✅（selftest；理由：到点无件可发＝该条不可执行） |
| 空 trigger | `trigger={}` | 判红 ✅（selftest） |
| 台账坏了 | `STUB_PENDING_FAIL=1` 注入 `close-txn` | `[FAIL] pending` + 总退码 1 ✅（自检） |
| 到期 | `STUB_PENDING_DUE=2` | `[ATTN] pending` + 总退码 3 ✅（自检） |

## 3. 与既有台账的分工（避免两套真值）

- `versions/send-approvals.tsv`：**批准状态 + 内容指纹**（发信前的硬闸）。
- `.pi/pending/ledger.jsonl`：**什么时候该做什么**（日期/事件触发器）。
- `reports/pending-approvals-*.md`：沿革散文（不再逐日重写；冲突时以台账 + 实测为准）。

## 4. 未做

- **没有 timer/cron**：本轮只做「求值 + 收尾提醒」。真正的每日自动求值（`systemd --user` timer 或
  `tablet-night-runner --host`）属于 Q4，等 Q3 跑几轮有真实读数再接。
- **没有自动执行**：到期条目一律留给人/前后续动作，脚本连 `gh` 都不调。
