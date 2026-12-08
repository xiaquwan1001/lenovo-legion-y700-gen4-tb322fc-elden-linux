## #869 `firmware-swap-a-class.sh --rollback --yes` 会按 ledger **把所有历史行都倒回**（含半年前的 haptic 行）⇒ 超出本轮 apply 范围

- **何时** 2026-12-08 第六十轮 T83 真上机：换装两件 A 类固件失败需回滚时。
- **现象** 先跑 `--rollback` 的 dry-run，输出里出现 **2026-12-01 的 haptic 行**（`/lib/firmware/…haptic…`，sha `7f81d4b1…4440`）——
  那件是几个月前换的、本轮根本没碰。若按 `--rollback --yes` 执行，它会被倒回厂商原件，**越出本轮改动面**（等于顺手回滚别人的实验）。
- **判据（两条）**
  1. `bash scripts/firmware-swap-a-class.sh --rollback`（dry-run）里出现的行数 > 本轮 `--apply` 实际动过的行数；
  2. 其中至少一行的 `ts`/日期早于本轮 apply 时间（本例 2026-12-01 vs 2026-12-08）。
- **处置（本轮实际做法）** 定向手工回滚：逐件 `install -m 644` + `chown` + `mv -f`，回滚后**独立复核 sha 复原** +
  重启后功能面复原（`error -22` 计数 0 / `Adreno (TM) 830v1` / `systemctl --failed` 空）；未注册进 ledger 的件不动。
- **长期修法候选** 给 `--rollback` 加选择器（`--since <ts>` 或 `--only <path,…>` 或「只倒回最后一次 apply 的 batch id」），
  并且 dry-run 默认只列**本轮 batch**。台账记在 `TASKS/next/T83.md`。
- **教训** 有 ledger 的「可回滚」工具，回滚面 ≠ 本次改动面；**回滚前必须看 dry-run 的清单对不对**（这次就是 dry-run 救了 haptic 那件）。
