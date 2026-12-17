# 回执 — r126 lane A · ATH12K-DRV-RETUNE（2026-12-17）

## 1. 结论

**PASS（B20 驱动内修复候选已实测可行：ath12k 在 STA authorized 后自做一次 200 ms 异信道离频→返回；无 rescue 即连上并稳 151/152 s；阴性对照必失败；设备/手机收尾安全态全绿）**

- 只读分析 → 选定最小实现：在 `ath12k_mac_handle_link_sta_state()` 的 `ASSOC→AUTHORIZED` 分支为非 ML 的 STA vif 排
  `wiphy_work`（`arvif->assoc_retune_wk`），work 内从 wiphy 信道表选同 band 异频非 RADAR/DISABLED 信道（5745 时选到 5180），
  调驱动既有 `ath12k_mac_op_remain_on_channel(hw, vif, chan, 200, NORMAL)`（= 用户态 `iw offchannel` 同一路径）。
  不改固件 / 不改 mac80211 公共语义 / 不硬编码 SSID·频段·频点。
- 补丁：`patches/local/ath12k-assoc-retune-20261217/0001-ath12k-retune-channel-after-station-authorization.patch`
  （`core.h` +1、`mac.c` +73，74 行）；`checkpatch --strict --no-signoff` **0E/0W/0C**（110 行）；`git diff --check` rc=0。
- 构建：`scripts/build-kernel.sh` `Image.gz dtbs modules` **rc=0，errors=0，warnings=0**，symbol guard OK；
  Image.gz sha `5cca32e8…d893224c2`、dtb sha `0a4452ac…a2fff53d`（与 vk212 同 ⇒ 零 DT 改动）、1520 个 `.ko`；
  UTS 固定为在机 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb` ⇒ `CONFIG_ATH12K=y` built-in、**零模块部署**；
  boot.img `717efe3f…72cd3f54`（86 257 664 B）；`assert-kernel-sane` PASS；QEMU full-chain 4/4 PASS（12 s）。
- 上机 A/B（P40 5 GHz 热点 `HUAWEI P40 Pro` / 5745 / ch149 / VHT80 无 HE / `f2:7f:5d:3e:3d:36`；两服务每轮均停）：
  - **阴性对照**（现役 vk212 无补丁）：`nmcli_rc=3`（90 s 超时），10 采样中 6 连 4 掉，`beacon rx` 恒 1 无增长，IPv4 0/10，无 `assoc retune` ⇒ **FAIL_AS_EXPECTED**（`probe-stock.log` 另证每循环 `3>4` 后 6 s `BEACON-LOSS` 掉链）。
  - **阳性**（候选核，`fastboot boot` 零写盘投放）：**run2 与 run3 两轮均第 1 次 `nmcli con up` 即 PASS** —— `nmcli_rc=0`、
    `beacon rx` 23→102/103（+10 s）、IPv4 `192.168.43.167/24`、link = P40 5745、dmesg
    `assoc retune: off-channel 5180 MHz for 200 ms`、`reason 2` 0→0（run3 开 WMI debug 仍 0 条）；
    长窗口 **151 s / 152 s，各 15 采样：drops=0、ping_gw 15/15、reason2_bad=0、ip_bad=0、`beacon rx` 113→1577 / 114→1588（≈9.7/s）**。
  - 固件级取证（run3）：`scan event started`→`foreign channel freq 5180 running`→200 ms 后 `scan event completed freq 5180`，随后 beacon 持续上送。
- 诚实记录：run1 候选核第一次尝试因 4-way 未在 6 s 内完成（STA 只到 `2->3`、未 `3->4`）⇒ work 未排、无 retune；
  `probe-stock.log` 显示现役核上 4-way 也 7/8 循环完成（偶发），与补丁无关；之后阳性判据加「最多 3 次 nmcli 重试」，
  run2/run3 均一次命中。边界：触发点依赖 `AUTHORIZED`，4-way 未完成的那一档需重连（留作下一轮候选：assoc+延迟触发）。
- 收尾：候选核零写盘（boot_b 未改，只读备份 sha `d7265948…e46b41`）；`systemctl reboot` 回持久 vk212
  （`uname -v=#1 SMP PREEMPT Wed Dec 16 11:49:25 CST 2026`）；`ustcnet` 5805 `114.214.185.238/20`；
  `wifi-scan-refresh=active`、`wifi-assoc-scan-rescue=active/enabled`、`systemctl --failed=0`、`debug_mask=0`、`device-lock=free`；
  P40 恢复测试前态（热点关、AP 频段 2.4 GHz、WLAN 开、USB 共享网络 on、清 `/data/local/tmp/ui*.xml`）。
- 零越界：未刷写任何分区、未写 vivo、口令明文未入仓/日志（仅 sha256）、未 commit/push、未改 TASKS/INDEX/PITFALLS/既有 patch/其他 lane。

## 2. 产物路径

| 类 | 路径 |
|---|---|
| 报告 | `reports/ath12k-assoc-retune-20261217.md` |
| 补丁目录 | `patches/local/ath12k-assoc-retune-20261217/{0001-*.patch,README.md}` |
| 构建/投放件 | `out/ath12k-assoc-retune-20261217/{build.sh,make-boot-img.sh,boot-elden-vk212-ath12k-retune.img,*.manifest,wt/,rollback/boot_b-vk212-orig.img}` |
| 测试脚本 | `out/ath12k-assoc-retune-20261217/{run-ab.sh,p40-hotspot.sh,p40-ui.py,probe-stock.sh}` |
| 分析/门/构建读数 | `reports/artifacts/r126/ATH12K-DRV-RETUNE/{00-analysis.md,01-checkpatch.log,02-build-run.log,02-olddefconfig.log,03-manifest.txt,04-build.log}` |
| A/B 原始读数 | `.../{ab-tablet.log,ab-tablet-run1.log,ab-tablet-run2.log,05-neg-samples.log,06-pos-long-window.log,06b-pos-long-window-run3.log,07-pos1-nmcli-up.txt,07b-pos1-nmcli-up-run3.txt,08-neg-nmcli-up.txt,probe-stock.log,10-dmesg-retune-trace.log,09-post-state.log}` |
| 本回执 | `reports/artifacts/r126/ATH12K-DRV-RETUNE/receipt.md` |

## 3. 关键数字

- 补丁：74 行（`core.h` +1 / `mac.c` +73）；checkpatch strict **0 errors, 0 warnings, 0 checks**（110 行）。
- 构建：rc=0、errors=0、warnings=0；`build-slot avail` 构建前可用 -j26，构建后已释放；`assert-kernel-sane` ABI 27 项一致 + UTS 对齐；`build-kernel.sh --selftest` 4/4；QEMU 4/4（12 s）。
- 候选核身份：UTS `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`（= vk212）＋ `uname -v=#1 SMP PREEMPT Thu Dec 17 17:29:05 CST 2026`。
- 阴性（vk212，无补丁）：`nmcli_rc=3`；connected 6/10、drops 4；`beacon rx` 1；ipv4 0/10。
- 阳性 run2：`nmcli_rc=0`；beacon 23→102；ipv4 192.168.43.167/24；dmesg retune 5180/200 ms；长窗 151 s/15 采样 drops=0、ping 15/15、reason2 0、beacon 113→1577（Δ1464）。
- 阳性 run3（debug_mask=0x12）：`nmcli_rc=0`；beacon 23→103；长窗 152 s/15 采样 drops=0、ping 15/15、reason2 0/0、beacon 114→1588（Δ1474）。
- 收尾：`device-lock --status=free`；`wifi-scan-refresh` active；`wifi-assoc-scan-rescue` active/enabled；`systemctl --failed=0`；`uname -r` 回 vk212；boot_b sha `d7265948…e46b41` 未变。

## 4. 复现命令

```bash
cd /home/xuqianhui/y700-elden
scripts/device-lock.sh --status                      # 期望 free

# 1) 补丁 + checkpatch
perl out/ath12k-assoc-retune-20261217/wt/scripts/checkpatch.pl --strict --no-signoff \
  patches/local/ath12k-assoc-retune-20261217/0001-*.patch

# 2) 构建（已在 wt 内编过；重编走同一入口，内部 build-slot）
bash out/ath12k-assoc-retune-20261217/build.sh
LOCALVERSION= bash out/ath12k-assoc-retune-20261217/make-boot-img.sh
bash scripts/qemu-full-chain-smoke.sh out/ath12k-assoc-retune-20261217/wt/arch/arm64/boot/Image out/initramfs-slim.cpio.gz

# 3) P40 5 GHz 热点（UI 自动化；详见 out/ath12k-assoc-retune-20261217/p40-hotspot.sh）
bash out/ath12k-assoc-retune-20261217/p40-hotspot.sh on

# 4) A/B 全流程（neg -> fastboot boot 候选 -> pos(1..3 次重试) -> 长窗口 -> 回 boot_b -> P40 恢复）
timeout -k 10 3400 scripts/device-lock.sh -w 3600 bash out/ath12k-assoc-retune-20261217/run-ab.sh all
#   或（P40 热点已开时）：
R126_DBG_MASK=0x12 timeout -k 10 3400 scripts/device-lock.sh -w 3600 \
  bash out/ath12k-assoc-retune-20261217/run-ab.sh all3

# 5) 收尾核对
ssh root@192.168.7.1 'uname -v; systemctl is-active wifi-scan-refresh wifi-assoc-scan-rescue; systemctl --failed | wc -l'
d=$(ssh root@192.168.7.1 'dd if=/dev/disk/by-partlabel/boot_b bs=1M 2>/dev/null' | sha256sum | cut -d' ' -f1); echo "$d"   # 期望 d7265948…e46b41
```
