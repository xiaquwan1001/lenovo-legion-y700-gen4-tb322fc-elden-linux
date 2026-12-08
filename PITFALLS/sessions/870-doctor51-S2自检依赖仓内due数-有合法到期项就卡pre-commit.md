## #870 `doctor §51` 的 S2 自检**依赖仓内 pending 台账的当前状态**：只要有一条**合法到期**的项，S2 就判红，于是 `git commit` 的 pre-commit 被卡

- **何时** 2026-12-08（同一天两次）：一次是 `B12`（aw86927 ping-05 待撤，due 当日），一次是新增 `B14`（Konrad 风格返工，due 当日）。
- **现象** `git commit` 被 pre-commit 拦下，理由是一行看着无关的自检：
  `[FAIL] S2 pending 步期望 rc=0 且 steps[0]=pending/PASS、logdir 在临时目录；现查 rc=3 name=pending status=ATTN …`
  手跑 `bash scripts/close-txn.sh --only pending --json` 得到 `{"rc":3,…,"detail":"due=1 [B12] …"}` —— **ATTN 是真实信息（有到期项）**，不是工具坏了。
- **根因** `scripts/doctor/51-close-txn.sh` 的 S2 用**真件 + 真台账**跑 pending 步，断言 `rc=0/PASS`；而该步的 rc 由「今天有没有到期项」决定
  ⇒ 自检结果 = 仓库状态，不是代码状态。到期项一出现，门就红；把台账项日期推后就绿（本轮两次都是这么过的）。
- **判据（两条，可复现）**
  1. `bash scripts/close-txn.sh --only pending --json` 的 `status=ATTN` 且 `detail` 里 `due=N`（N≥1）；
  2. 同命令若把该台账项 `trigger.date` 推到未来 ⇒ 立刻 `rc=0/PASS`（证明是状态耦合，不是回归）。
- **处置** 短期：到期项若是「今天本来也做不了」（如被频率门挡住到 12-09），把它的 `trigger.date` 设成**真实可做日**，别让它假装今天到期。
  **不要**用 `--no-verify` 绕：那会把真 FAIL 一起放过。
- **长期修法候选** S2 应改用**桩台账**（`CTX_LEDGER=<tmp>` 指向一份手工构造的台账：一份 due=0、一份 due=1 各断言一次），
  与 §51 现有的「副本/桩 doctor」反作弊套路一致；改之前先把本条登记进 `.pi/plans/` 的门禁债。
- **教训** 自检不许读生产状态。凡是「自检断言 rc=0 而 rc 由数据决定」的门，早晚会在真实数据上自己红。

- **长期修法已落地（2026-12-08 第六十二轮）** `scripts/doctor/51-close-txn.sh` 的 S2 改用**桩 repo + 桩台账**：
  临时目录里复制 `close-txn.sh` + `pending-queue.py`，写一份单条台账（`trigger.date` = 2100-01-01 / 今天各一次），
  断言 `due=0 ⇒ rc=0/PASS`、`due=1 ⇒ rc=3/ATTN 且 detail 点名 due=1 [S2X]`，且 logdir 仍在临时目录。
  生产台账一次都不再读 ⇒ 自检结果只反映代码。判别力验证：往生产台账临时插一条**今日到期**的探针条目再跑 §51，
  仍然全绿（旧版此时必红），跑完台账还原、`git status` 干净。
