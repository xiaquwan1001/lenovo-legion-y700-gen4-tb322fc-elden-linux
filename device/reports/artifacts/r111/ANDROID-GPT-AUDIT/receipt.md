# receipt — r111 lane A · ANDROID-GPT-AUDIT（2026-12-15）

## 1. 结论

- **PASS（调查完成，只读，零设备写）**：历史时间线 + LUN0/LUN4 逐分区 GPT 对账 + 直接结论 + 未取证边界 + 下一步，全部落 `reports/android-gpt-audit-r111-20261215.md`。
- 直接答复（细节与证据见报告 §0/§4）：
  1. **label 改动**：现态/近 1 个月**没有**；唯一改名时段 = 11-16 夜~11-17 18:53「GPT-minimal」（`super→elden-super`、`userdata→elden-data`，当时 ABL `Device Error`），11-17 19:2x T1 写回 stock 后消失。
  2. **大小改动**：**`userdata` 有**（449.748 → 256.748 GiB，2026-11-18 20:09 写 `gpt_post-surgery_main0.bin` 时，尾部让出 `linux17` 193 GiB）。`super`/`metadata`/`vbmeta_system_*`/LUN4 全部 78 项几何**从未变**；12-14 另有 `pstoredump` 128→120 MiB + `pstoreblk` 8 MiB（非 Android 启动链）。
  3. **首次失败（11-18 wipe 后卡动画，≤19:35）发生在同一 stock GPT 下**（与 11-18 两发 `boot_completed=1` 的 GPT 逐字节相同 `a463f39e…`）；`userdata` 缩小在其后（20:09），**不是首败起因**；但「11-18 20:09 之后全败样本都在缩小态」⇒ 二次因素不能靠只读排除。
  4. **新发现（≠大小/label）**：现态 LUN4 `boot_a.type == abl_a.type == 77036cd4…`（**a 侧按 ABL `ValidateSlotGuids` 判据非法**），b 侧合法；该摆位自 11-20 22:35~22:38（`fastboot --set-active` 半完成 + `out/gpt-slotfix-20261120/lun4_main.bin`）起保持至今。11-21 H5 三发与 r110 E1/E3 都在 a 非法下用 `qbootctl -s a`（不搬 GUID）切槽；但 11-20 11:35 在 a 合法时也失败过 ⇒ 不能解释全部。**与 `reports/android-a-slot-r110-20261215.md:26` 的「`boot_a` guid ≠ `abl_a` guid ✅」矛盾，该行应更正。**
  5. **cmdline / fstab**：现有 GPT 改动不进 `androidboot.*`（slot 后缀只看 active）；fstab（`vendor_boot_a` first-stage 实测）用 `by-name/<label>` + `slotselect`、不含大小，现态 label 全在 ⇒ 不影响。a 槽 cmdline/日志样本**不存在**（未取证）。
- 未取证边界与下一步（N1：改用 `fastboot --set-active=a` 搬 GUID 或先修 LUN4 GUID 侧，再复测 a 槽）见报告 §5/§6。

## 2. 产物路径

- 报告：`reports/android-gpt-audit-r111-20261215.md`（sha256 `53e1179c…`）
- 脚本/现态 dump/diff：`out/android-gpt-audit-r111-20261215/`（`gptcmp.py`、`diffall.py`、`summarize.py`、`summarize2.py`、`mktables.py`、`dump-live-gpt.sh`、`verify-live-gpt.sh`、`live-lun{0,4}-gpt-lba0-33.bin`、`verify/lun{0,4}-{primary,backup}.bin`、`diffall.txt`、`tables.md`、`gpt-dump-sha256.txt`、`vendor_boot_x/`）
- 机器可读证据副本：`reports/artifacts/android-gpt-audit-r111-20261215/`（`gpt-diff-matrix.txt`、`tables.md`、`dump-inventory-key.txt`、`dump-inventory-all.txt`、`gpt-dump-sha256.txt`、`vendor_boot_a-first-stage-fstab.qcom`、`qbootctl-uptime-bootid.txt`）
- 本回执：`reports/artifacts/r111/ANDROID-GPT-AUDIT/receipt.md`

## 3. 关键数字

- 清点 GPT dump：**90 份**（`dump-inventory-all.txt`）；对照表覆盖 **LUN0 18 项 + LUN4 78 项 × 4 个状态**（stock / 11-18 成功 / 11-20 22:08 / 现态 17:31）。
- LUN4：几何/label/unique GUID 从 stock 到现态差异 **0 项**；type GUID 差异 **22 项（11 对纯交换）**；`boot_a==abl_a`（现态）vs `20117f86≠bd6928a1`（stock/11-18 成功）。
- LUN0：`userdata` 449.748 → **256.748 GiB**（end 123871226→73277434）；`super` 22.0 GiB（90504..5857671）**全程未变**；`metadata` 5857704..5874087 全程未变；`pstoreblk` 8 MiB 新增（12-14）。
- 现态主备 GPT：`hdr_crc=OK arr_crc=OK`，主备条目字段 diff = **NONE**；17:31 复采 sha 与 17:02 首采相同（LUN0 `813c7b97…`、LUN4 `e91b5bff…`）。
- 设备态：`Active slot: _b`、`_a 0/0/1`、`_b 1/1/1`、`boot_id b6eabae0…`（= r110 收尾同一发）⇒ 本轮无任何设备状态变更。

## 4. 复现命令

```sh
cd /home/xuqianhui/y700-elden
python3 out/android-gpt-audit-r111-20261215/diffall.py          # 全字段 diff 矩阵
python3 out/android-gpt-audit-r111-20261215/mktables.py         # → tables.md
python3 out/android-gpt-audit-r111-20261215/summarize.py        # 关键态清点
# 现态只读复采（零写设备；本轮 17:31 已跑）
timeout -k 5 90 bash scripts/device-lock.sh -w 300 bash out/android-gpt-audit-r111-20261215/verify-live-gpt.sh
```
