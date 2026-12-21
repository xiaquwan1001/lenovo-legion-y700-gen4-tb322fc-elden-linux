# LANE P3 · 台账/外发判据（只写本表列出的文件）

- 父计划：`.pi/plans/2026-12-08-仓库重整/PLAN.md` §5；验收门 = `gate-b3.sh`（P3 段）。
- 写面：`scripts/mail-ledger-check.py`、`scripts/no-send-claim-check.py`、`versions/mail-ledger-thresholds.tsv`、
  `scripts/doctor/59-mail-ledger.sh`、`scripts/doctor/60-no-send-claim.sh`。
- 判据来源：`reports/reorg-gates-20261208.md` §1.2 ⑧⑩；现有重复 = 第三十七/三十九/二十九轮三处阈值（17/13、0/24、系列 ≥3）。
- mail-ledger：阈值表列 `scope metric op limit evidence`；`mail-ledger-check.py --report FILE [--scope S]` 从报告抽 `未核 N`/`未投递 M`/`rc=N` 与表比对，rc=1 = 违约或读数缺失；`--selftest` 用夹具字符串。
- no-send-claim：报告含 `零外发|未外发` 时，正文不得出现 `Result: 250`/`已发送`/`SEND.sh --send`/`gh issue comment --`/`git send-email` 等实发痕迹；`--selftest` 正/负样本。
- gate：两脚本 `--selftest` rc=0；`bash scripts/doctor/59-mail-ledger.sh`、`60-no-send-claim.sh` 无 `[FAIL]`；两门各自带反作弊自检。
- 不许改 `scripts/check-doctor.sh`；不改 `.pi/plans/*` 里的历史门（它们是一次性轮次门，登记为历史即可）。
