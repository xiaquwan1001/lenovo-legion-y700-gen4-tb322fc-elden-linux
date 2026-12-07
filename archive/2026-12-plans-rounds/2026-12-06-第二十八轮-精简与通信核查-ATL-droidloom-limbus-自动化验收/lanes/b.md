# lane b — 邮件频率 + 收件人防重核查（零外发）

判据：`bash <本轮>/gate.sh --lane b`（b1–b8）rc=0。

## 命令（按执行顺序，均仓根）
```
python3 scripts/send-rate.py --self-test                                   > out/mail-audit-20261206/rate/rate-selftest.txt
python3 scripts/send-rate.py --stats --days 7                              > out/mail-audit-20261206/rate/stats.tsv
python3 scripts/send-rate.py --backfill                                    > …/rate/backfill-dryrun.txt        # dry-run，未写盘
python3 out/mail-audit-20261206/rate/reconcile-scan.py --record-all        > …/rate/record-run.txt             # 13 × --record
python3 out/mail-audit-20261206/rate/reconcile-scan.py --write-tsv         > …/rate/reconcile.tsv
scripts/mail-rcpt-dedup.py --self-test
scripts/mail-rcpt-dedup.py --check out/mail-20261209/ping-0*.txt
scripts/mail-rcpt-dedup.py --date 2026-12-09 --check out/mail-20261209/ping-0*.txt   # 负控，期望 rc=1
scripts/mail-rcpt-dedup.py --tsv --check <4 草稿 + 3 SEND.sh>              > …/rate/dedup.tsv
python3 scripts/reports-index.py ; python3 scripts/reports-orphan-check.py --check   # 新报告入索引/加指针
bash .pi/plans/2026-12-06-…-自动化验收/gate.sh --lane b
```

## 原始读数
- `send-rate --self-test`：**PASS=20 FAIL=0**（含 NEG 同日同域/同族必拦、次日放行、backfill 幂等）。
- `--stats --days 7`：**49 键 / 窗口内 38 条事件**（台账共 53 条）；补记前 42 键 / 31 条 / 总 40 条。
- `--backfill` dry-run：**新事件 0，跳过 3**（3 份日志无 `RCPT/Result:250`）。
- `git diff --stat versions/send-log.tsv` = **13 insertions / 0 deletions**（40 → 53 条）；第二次 `--record-all` 13 条全「在台账（跳过）」。
- `mail-rcpt-dedup --self-test`：**PASS=13 FAIL=0**（硬 NEG：①To∩Cc 必红 ②折行地址必被看见且 Cc 折行数成 3）。
- 4 草稿 To/Cc = 1/4 · 3/8 · 2/5 · 1/8，`To∩Cc=∅`、归一化重复 0 ⇒ 全绿；负控同日 = rc=1，4 键红。
- 唯一红项 = 上面那条**故意**负控；真实排期（12-09/11/12/14）无红。

## 判据 / 回滚
- 对账口径：窗口 = 台账首行 2026-11-17 起；`in_log` 按 source 路径或 `(utc, series, MID)` 命中；补记前每个地址都机器核对
  「逐字出现在 evidence 里」（`reconcile-scan.py::verify`，13/13 通过）⇒ 台账不写猜测行。
- 未补记的 10 组（无地址/日志已失/在 `archive/` 或系列目录 = 超点名面）在 `reconcile.tsv` 后半与报告 §2.4 逐条给因。
- 回滚：`git checkout -- versions/send-log.tsv`（13 行纯新增）；`rm scripts/mail-rcpt-dedup.py out/mail-audit-20261206 -r` 即净。
- 未改：4 封草稿（逐字节未动）、`SEND.sh`、`scripts/send-rate.py`、`scripts/mail-draft-check.py`。跨 lane 只加了
  `TASKS/sessions/2026-12-06-第二十八轮-lane-b-*.md`（指针，满足 orphan 判据）+ 重生成 `reports/README.md`（1184 篇）。
- 交父代理裁：`--stats` 末行「Y 条事件」取的是台账总行数（38 vs 53）；`mail-draft-check.py` 在 4 草稿上是 SKIP 式空绿。
