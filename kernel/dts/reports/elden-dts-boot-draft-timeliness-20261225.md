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

## 处置结果（2026-12-25）

### 逐项动作

1. **CALENDAR 排期**：`device/out/mail-20261209/CALENDAR.tsv` 中 `elden-dts-boot-draft-20261216` 对应行日期列 `2026-12-25` → `2026-12-29`（仍 6 列）；尾部追加 12-25 顺延注释（只增不改），说明 12-25 频率占满、旧 receipt 已归档、12-29 当天须重跑 check/request/approve/send 并同日发已批 reply。
2. **draft 目录清理**（`kernel/dts/drafts/elden-dts-boot-draft-20261216/`）：
   - `README.md`：旧路径更新为现布局（`device/out/...`、`kernel/dts/reference/...`、`device/backup/...`、`kernel/dts/drafts/elden-dts-delta-v2-prep-20261206/`、`kernel/upstream/scripts/msg-style-check.py`）；§5a 按 2026-12-25 现态重写（未发；补丁计划 12-29，12-25 check 得 PREFLIGHT_OK receipt 但 <24h，批准仍 `no-approval`；reply 已 approved `f30c29a9…`、draft `reply.txt` 已同步为 sha256 `cc3e8d53…` 但无发送记录；旧 12-16 指纹 `b65126…` 作废；12-25 当日频率门仍 BLOCKED）；§6 纪律同步（无 SENT.md/无发送记录，补丁未 request/approve，未改在飞系列目录/台账）。
   - `SEND.sh`：`scripts/send-gate.sh` → `kernel/upstream/scripts/send-gate.sh`。
   - `BASELINE.tsv` / `SEND.conf`：复核无旧路径，未改。
   - `reply.txt`：复核 sha256 `cc3e8d53950e2b58fd8af0808b4299716ac4f4f351db6809d8e8ff311e4a1db3` = `device/out/mail-20261216/reply-konrad-elden-dts/reply.txt`。
3. **旧 receipt 归档**：`kernel/dts/reports/artifacts/send-gate/elden-dts-boot-draft-20261216-{20261216T135934Z,20261216T140006Z,20261220T051655Z}.txt` 用 `git mv` 移入 `kernel/dts/reports/artifacts/send-gate/archive/`，每份首行加 `# STALE (2026-12-25): ...` 说明；未删除、未伪造。
4. **worktree prune + 门链验证**：
   - `git -C kernel/cache/src/geekidos-linux worktree prune -v` → rc=0（无输出）。
   - `bash kernel/upstream/scripts/send-gate.sh status --series kernel/dts/drafts/elden-dts-boot-draft-20261216` → rc=0；check 前 `receipt：一份都没有`，approval `no-approval`，rate 判 12-25 BLOCKED（kernel.org / linux-arm-msm@vger.kernel.org / linux-kernel@vger.kernel.org 已用满，占用者 pstore ping-08 05:11:31Z 与 battmgr ping-01 05:15:23Z），结论 `不可发`。
   - `bash kernel/upstream/scripts/send-gate.sh check --series kernel/dts/drafts/elden-dts-boot-draft-20261216 --base ca0eb21c2777 --date 2026-12-29` → **rc=0 / PREFLIGHT_OK**，receipt `device/reports/artifacts/send-gate/elden-dts-boot-draft-20261216-20261225T054612Z.txt`（指纹 `41def58200ad5b8e8f690fd34f00b6a5724e2845192694d7e1c167539ed499e6`，preflight_rc=0，rate_rc=0；12-29 五键 devicetree@vger.kernel.org / family:elden-dts-boot / kernel.org / linux-arm-msm@vger.kernel.org / linux-kernel@vger.kernel.org 全 clear）；preflight G9/G11 仅 warn（既有叙述项缺项/无 maintainer-tree 映射），G10 cross-project-gate 绿（crossgate receipt sha `1f9a0ffe…`）。注意该 receipt 为 12-25 现跑产物，<24h 有效到 2026-12-26T05:46Z，**不能用于 12-29 投递**。
   - check 后复跑 `status` → rc=0：receipt 显「绿且新鲜 <24 h」（上述 12-25 新件），approval `no-approval`，rate 12-25 仍 BLOCKED，结论 `不可发`。
5. **新增产物（check 真实产出，未伪造）**：`device/reports/artifacts/send-gate/elden-dts-boot-draft-20261216-20261225T054612Z.txt`、`device/reports/artifacts/send-preflight/elden-dts-boot-draft-20261216-20261225T054612Z.txt`、`device/reports/artifacts/send-preflight/elden-dts-boot-draft-20261216-crossgate-20261225T054612Z.json`，以及 `device/reports/artifacts/send-preflight/latest.json` 更新。
6. **未发邮件**：全程零外发；未产生 `SENT.md`/发送日志，未改无关未跟踪文件（`gaming/`、`kernel/uefi/`、`upstream-pr-etiquette/`）。

### 仍剩阻塞 / 未证实项

1. **正式投递日需用户 approve**：补丁系列当前 `no-approval`；12-29 当天 `check` 后须 `request` → 用户 `approve` → `send --yes`，不得用 12-25 receipt。
2. **投递日须 <24h 重跑 check**：12-25 receipt 2026-12-26T05:46Z 失效；12-29 当天须重跑（含 `--base ca0eb21c2777 --date 2026-12-29`）。
3. **reply 与补丁同日后置**：reply 已 approved（`f30c29a9…`），无发送记录；须在补丁 1/2 同一天投出并回读 Result 250 / lore，回填 `SENT.md` 与 `kernel/upstream/versions/send-log.tsv`。
4. **12-25 当日不可发**：rate 门对 12-25 仍 BLOCKED（他人/当日的 pstore、battmgr 占用）。
