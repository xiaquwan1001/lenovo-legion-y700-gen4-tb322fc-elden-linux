# elden-dts-boot-draft-20261216 时效性复核（2026-12-25，独立子代理只读）

对象：`kernel/dts/drafts/elden-dts-boot-draft-20261216/`（2 枚 DTS 增量 + reply）。

## 结论

**内容时新、不废弃；但 2026-12-25 当日不宜投，建议推迟到最早空日（推荐 12-29）。**

## 核实读数

- **上游无漂移**：qcom for-next `fe13a9e3e62e`（12-14）与 torvalds master `8e6c3adc3`（12-23）里
  `sm8750-lenovo-elden.dts` 仍为 129 行 / blob `73f4452f46120`（= `BASELINE.tsv` 第三列）；
  git.kernel.org 该文件历史自 `ca0eb21c2777`（12-04）后无新提交。
- **仍可干净 apply**：`0001→0002` rc=0；`v13→0001→0002` rc=0（offset 4）；`0001→0002→v14` rc=0（offset 21）。
- **未被覆盖**：v13 只加 `&iris status`（`@@ -61,6 +61,10 @@`），v14 只加 `firmware-name`（`@@ -61,6 +61,12 @@`），
  与 draft 的 PMIC/RPMh/UFS/chosen 及注释 hunk 互不重叠；Konrad 12-16 三条意见至今无己方回复
  （`send-log.tsv` 无 `reply-konrad-elden-dts`，`device/out/mail-20261216/reply-konrad-elden-dts/` 无 SENT.md）。
- **内容门现跑**：`msg-style-check.py` 补丁目录 GREEN（0001 8 行 / 0002 5 行），`--reply` GREEN；
  `checkpatch --strict` 两枚 0E/0W/0C；AI 披露段两枚各 1。

## 阻塞项（2026-12-25 当日）

1. **频率门**：今日 `kernel.org` 与 `linux-kernel@vger.kernel.org` 已被 pstore ping-08（05:11Z）与
   battmgr ping-01（05:14Z）占满；`send-gate status` 判拒发。
2. **receipt 缺/过期**：旧 receipt 在 `kernel/dts/reports/artifacts/send-gate/`，gate 现扫
   `device/reports/artifacts/send-gate/` ⇒ 显示「一份都没有」；12-16/20 三份均 >24 h；系列 `no-approval`。
3. **门链路径 reorg 后未同步**：`send/preflight.sh:102/107` 仍指 `~/elden-cache`（现不存在）；
   `kernel/cache/trees/active/send-preflight-apply-ca0eb21c2777/.git` gitdir 悬空需 prune；
   draft README/CALENDAR/BASELINE 仍写旧 `patches/upstream/...` 与根 `scripts/send-gate.sh`。
4. **draft 内 `reply.txt` 是旧工作副本**（sha `abf710dc…`）≠ 已批正式件
   `device/out/mail-20261216/reply-konrad-elden-dts/reply.txt`（sha `cc3e8d53…`）；只能从已批路径发送。

## 建议动作（按序）

1. 修门链路径（恢复 `~/elden-cache` 软链或改 preflight 默认路径），`git ... worktree prune` 后用新路径重跑 check。
2. 把 CALENDAR 的 12-25 行改到最早空日（12-26 m8-mdss-v9、12-27 dwc3-v18、12-28 elden-dts-v14 已占，推荐 12-29）。
3. 投递日：`check --series kernel/dts/drafts/elden-dts-boot-draft-20261216 --base ca0eb21c2777` → `request` →
   用户 `approve` → `send --yes`；同日随后发已批 reply（`send-mail-ustc.py .../reply.txt --send`）。
4. 投递轮顺手同步 draft 内旧 reply.txt 与 README 过期读数（指纹 `b65126…`→`f30c29a9…`、旧路径）。
