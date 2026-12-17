# r126 lane A — B20 驱动内修复候选：ath12k 在 STA authorized 后做一次短离频→返回工作信道（PASS）

> 结论：**驱动内修复成立**。在 `ath12k` 的 `IEEE80211_STA_ASSOC → AUTHORIZED` 迁移后（非 ML STA），驱动自己
> 调本文件既有的 `ath12k_mac_op_remain_on_channel()` 做一次 200 ms 的异信道离频→返回（与用户态
> `iw dev wlan0 offchannel 5180 200` 同一函数、同一份 WMI scan 参数）；**不用 `wifi-assoc-scan-rescue`**
> （服务全程停着）即可：`nmcli_rc=0`、`beacon rx` 以 ≈9.7/s 增长、IPv4 `192.168.43.167/24`、长窗口 **151/152 s 零掉线、
> `reason 2` 计数 0、网关 ping 15/15**；阴性对照（现役 vk212 无补丁、同条件）必失败。候选核用 `fastboot boot`
> 零写盘投放，`boot_b` 未改，收尾回持久 vk212 且设备安全态复核通过。
> 依据：`.pi/plans/2026-12-17-r126.md` lane A、`reports/ath12k-vht-p40-20261216.md` §6–§10、`TASKS/HUMAN.md` H23。
> 原始读数：`reports/artifacts/r126/ATH12K-DRV-RETUNE/*`（`ab-tablet.log` = 最终 A/B）、`out/ath12k-assoc-retune-20261217/**`。

## §1 执行边界

- 单写者白名单内：`patches/local/ath12k-assoc-retune-20261217/**`、`out/ath12k-assoc-retune-20261217/**`、
  `reports/ath12k-assoc-retune-20261217.md`、`reports/artifacts/r126/ATH12K-DRV-RETUNE/**`。
  未写 `TASKS/**`、`INDEX.md`、`PITFALLS/**`、`patches/local/ath12k-vht-only-20261208/**`、其他 lane 报告；未 commit/push。
- 设备写：全程 `scripts/device-lock.sh -w 3600` 串行（先 `--status`=free）；外命令均 `timeout -k`；
  未刷写任何分区（候选核只 `fastboot boot`）、未写 vivo、未打印口令明文（只核 sha256：UI 显示值 `a34730fa…` = 平板 NM profile psk）。
- 未改固件、未改 mac80211 公共语义、未硬编码 SSID/频段/频点（频点由 wiphy 信道表按当前 band + 当前信道动态选）。

## §2 只读分析 → 选定最小实现（详见 `00-analysis.md`）

源码树 `~/elden-cache/trees/active/ath12k-vht-p40-r118` @ `0c176e8fd5eb`（= 在机 vk212 源码；工作区里的 0003 已证伪不采用）。

关键点：
1. `ath12k_mac_op_remain_on_channel()`（`mac.c:14066`）**就是用户态 `iw offchannel` 走的那条路**：复用已 started 的
   STA arvif（`create=false`）、`ar->scan.is_roc=true`+`roc_freq=freq`、`ath12k_start_scan()` 发 WMI scan
   （`chan_list[0]=freq`、`scan_f_passive=1`、`burst_duration=duration`），`ar->scan.timeout` 到期后
   `ath12k_scan_abort()`→`ath12k_scan_stop()` 让固件回工作信道。§10 A 已证 100–200 ms 纯离频即够。
2. 不触发 mac80211 扫描状态机：`is_roc=true` 时 `__ath12k_mac_scan_finish()` 不调 `ieee80211_scan_completed()`；
   固件在 `WMI_SCAN_EVENT_STARTED` 里回的 `ieee80211_ready_on_channel()` 与收尾的
   `ieee80211_remain_on_channel_expired()` 在 `roc_list` 为空时是空操作（`net/mac80211/offchannel.c:261-290,194-223`）。
3. 触发点 = `ath12k_mac_handle_link_sta_state()` 的 `ASSOC → AUTHORIZED` 分支（`ath12k_mac_station_authorize()` 之后），
   对 `NL80211_IFTYPE_STATION` 且非 MLD 的 vif 排一个 `wiphy_work`（`arvif->assoc_retune_wk`，与既有 `bcn_tx_work`
   同生命周期：`ath12k_mac_init_arvif()` 初始化、`ath12k_mac_remove_link_interface()` 取消）——与用户态 rescue
   「等 authorized」同相位；此时 `arvif->is_up` 已为真（`BSS_CHANGED_ASSOC`/`ath12k_bss_assoc` 置位）。
4. work 内 guard：`ar` 非空、`vdev_type == STA`、`is_up`、非 MLD；从 `link_conf->chanctx_conf->def.chan` 取工作信道，
   在同 band 找第一个 `center_freq` 不同且非 `DISABLED`/`RADAR` 的信道；调
   `ath12k_mac_op_remain_on_channel(hw, vif, chan, 200, IEEE80211_ROC_TYPE_NORMAL)`；失败只打 debug 不重试。

补丁：`patches/local/ath12k-assoc-retune-20261217/0001-ath12k-retune-channel-after-station-authorization.patch`
（`core.h` +1、`mac.c` +73，共 74 行；只动 ath12k 驱动）。

## §3 补丁与构建（离线门）

| 项 | 读数 |
|---|---|
| checkpatch `--strict --no-signoff` | **0 errors / 0 warnings / 0 checks**（110 行）；`git diff --check` rc=0；补丁文件 = worktree diff 逐字一致 |
| 构建树 | `out/ath12k-assoc-retune-20261217/wt`（`git worktree add --detach … 0c176e8fd5eb`，主树未动） |
| 配置 | `patches/config-pstore-blk-20261214` + 冻结 UTS `CONFIG_LOCALVERSION="-debug-vk189-suspend-rustbinder-g0c176e8fd5eb"` / `LOCALVERSION_AUTO=n`；olddefconfig rc=0 |
| 构建入口 | `scripts/build-kernel.sh`（内部 `kbuild()` 走 build-slot；`BUILD_SLOT_OWNER=y700-elden:r126-ath12k-assoc-retune`；`build-slot avail` 构建前 = 可用 -j26、构建后已释放） |
| 构建结果 | `Image.gz dtbs modules` **rc=0，errors=0，warnings=0**；symbol guard OK（gcc_sm8750 / DSI / rpmh） |
| 产物 | `Image.gz` sha256 `5cca32e8…d893224c2`（21 498 406 B）；`dtb` sha256 `0a4452ac…a2fff53d`（**与 vk212 在机 dtb 同 sha ⇒ 零 DT 改动**）；1520 个 `.ko`（与 vk212 同数）；vmlinux 命中 `assoc retune: off-channel %u MHz for %u ms` |
| boot.img | `out/ath12k-assoc-retune-20261217/boot-elden-vk212-ath12k-retune.img` 86 257 664 B，sha256(O_DIRECT) `717efe3fdf52cefdac5afbd1742465f61941de14d55f8269e48bb27372cd3f54`；cmdline 与 vk212 相同（含 `crashkernel=640M`）；`assert-kernel-sane.sh` PASS（ABI 27 项 + UTS 对齐） |
| UTS | `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`（**与在机逐字相同**；`CONFIG_ATH12K=y` built-in、`/lib/modules/<UTS>` 中 ath12k 无模块文件 ⇒ 零模块部署，避免整套模块重写过旧内核的高风险路径） |
| QEMU 对照（上机前） | `scripts/qemu-full-chain-smoke.sh <wt/Image> out/initramfs-slim.cpio.gz` → 12 s，J1–J4 **4/4 PASS**；`build-kernel.sh --selftest` 4/4 PASS |

## §4 上机 A/B（P40 5 GHz 热点：SSID `HUAWEI P40 Pro`，BSSID `f2:7f:5d:3e:3d:36`，5745/ch149/VHT80、无 HE）

前置：P40 `svc wifi disable` → UI AP 频段 = 5 GHz 频段 → UI 开热点（wlan0 `192.168.43.1/24`）；平板 `iw dev wlan0 scan freq 5745`
复核到 SSID。每轮均**临时停 `wifi-scan-refresh` 与 `wifi-assoc-scan-rescue`**（排除 170 s 周期扫描与用户态兜底）。

### 4.1 阴性对照（现役 vk212，无补丁）— **FAIL_AS_EXPECTED**

`debug_mask=0x10`（MAC），`nmcli con up "HUAWEI P40 Pro"` 后每 4 s 采样 10 次（`05-neg-samples.log`）：

| 项 | 读数 |
|---|---|
| `nmcli_rc` | **3**（90 s 超时） |
| P40 已连采样 / 掉线 | 6/10 已连、4 次 link=none（每 ~6 s 循环：连上→`beacon rx=1`→丢） |
| `beacon rx` | 恒 **1**（增长区间 0） |
| IPv4 | **0/10** 采样有 `192.168.43.x` |
| `assoc retune` 日志 | 0（无补丁） |

另做 `probe-stock.log`（同条件 3 轮）：每轮都出现多个
`sta f2:7f:5d:3e:3d:36 2>3 … 3>4 … 4>3` 循环 + wpa_supplicant `CTRL-EVENT-CONNECTED` → 6 s 后 `CTRL-EVENT-BEACON-LOSS`
→ `DISCONNECTED reason=4 locally_generated`。⇒ **authorized 能到达（7/8 循环）**，但 6 s 后必丢；链路无法存活。

### 4.2 阳性（候选核，`fastboot boot` 零写盘投放）— **PASS**

`to-bootloader.sh`（rc=0）→ `fastboot -s HA2EXB0E boot boot-elden-vk212-ath12k-retune.img`（rc=0，12.1 s）→ SSH 回来；
候选核身份：`uname -v = #1 SMP PREEMPT Thu Dec 17 17:29:05 CST 2026`（UTS 与 vk212 相同，**构建时间/ boot_id 区分**）。

**跑了两轮**（run2 = `debug_mask=0x10`；run3 = `debug_mask=0x12` = WMI|MAC，用来把 `reason 2` 也算出来），两轮均一次命中：

| 项 | run2（18:02，`06-pos-long-window.log`） | run3（18:11，`06b-pos-long-window-run3.log`） |
|---|---|---|
| `nmcli_rc` | **0** | **0** |
| `beacon rx`（+2 s → +10 s） | 23 → **102** | 23 → **103** |
| IPv4 | `192.168.43.167/24` | `192.168.43.167/24` |
| link | `Connected to f2:7f:5d:3e:3d:36` / `SSID: HUAWEI P40 Pro` / 5745.0 | 同 |
| `dmesg assoc retune` | `assoc retune: off-channel 5180 MHz for 200 ms`（t=57.97） | 同（t=57.81） |
| `reason 2`（dmesg `grep -c`） | 0 → 0 | 0 → 0（WMI debug 开，仍 0 条） |
| 长窗口 | **151 s / 15 采样**：drops=0、ping_gw 15/15、reason2_bad=0、ip_bad=0、`beacon rx` 113→**1577**（Δ1464 ≈9.7/s） | **152 s / 15 采样**：drops=0、ping_gw 15/15、reason2_bad=0、ip_bad=0、`beacon rx` 114→**1588**（Δ1474 ≈9.7/s） |

**固件级取证**（run3 现场 dmesg，`10-dmesg-retune-trace.log`）：驱动工作队列在 authorized 后发出离频请求，固件侧
`scan event started (freq 5745)` → `scan event foreign channel freq 5180 … running` → 200 ms 后
`scan event completed type 2 reason 0 freq 5180`（回到工作信道）。此后 beacon 持续上送（≈9.7/s，beacon int 100 TU）。

### 4.3 第一轮（run1）的失败与解释（诚实记录）

`ab-tablet-run1.log`：候选核第一次 `nmcli con up` 出现 `psk mismatch reported by supplicant` / `WRONG_KEY`
（wpa_supplicant），dmesg 里 P40 的 `sta_state` 只走 `2->3`，**没有 `3->4`**（4-way 未在 6 s 内完成，随即
`BEACON-LOSS`）⇒ 我们的 work 只在 `AUTHORIZED` 排，因此那一轮根本没触发（dmesg 无 `assoc retune`）。
`probe-stock.log` 显示 P40 的五次四路握手在现役核上也非 100% 一次成（7/8 循环到达 `3->4`），故判为**四路握手的偶发未完成**
（与补丁无关：补丁在 authorized 之前不执行任何代码路径）。run1 之后把阳性判据改为**最多 3 次 `nmcli con up` 重试**
（每次失败后 14 s 退避），run2/run3 都是**第 1 次尝试即 PASS**。

边界（如实）：本补丁的触发点依赖 4-way 完成（`AUTHORIZED`）；若某次关联在 6 s 内 4-way 未完成，驱动这一轮不会离频，
需要重连（NM/supplicant 会自动重试，见 `probe-stock.log` 的循环）。若要覆盖「assoc 后立即离频」，可把触发点挪到
`BSS_CHANGED_ASSOC` + 小延迟（§6 轨迹 `s2412 delay=3` 已证可行）——留作下一轮候选，不在本轮改。

## §5 收尾与回滚自证

- 候选核全程 **零写盘**（`fastboot boot`）；现役 boot_b 只读备份到
  `out/ath12k-assoc-retune-20261217/rollback/boot_b-vk212-orig.img`（100 663 296 B，sha256 `d7265948…e46b41`
  = r102 归档的 vk212 签名件 sha）——收尾后与设备 boot_b 一致，证明未改。
- `step_back`：候选核上 `systemctl reboot` → 回持久 boot_b（vk212）；复核
  `uname -v = #1 SMP PREEMPT Wed Dec 16 11:49:25 CST 2026`、boot_id 变新、`failed=0`。
- 最终态（`09-post-state.log`，18:18）：`uname_r=…g0c176e8fd5eb`（vk212）、`ustcnet` 5805 `114.214.185.238/20`、
  `wifi-scan-refresh=active`、`wifi-assoc-scan-rescue=active/enabled`、`systemctl --failed=0`、`debug_mask=0`、
  `device-lock=free`、无 `/tmp` 遗留。
- P40 恢复测试前态：`wifi_on=1`、热点关（无 `192.168.43.x`）、AP 频段 = 2.4 GHz 频段（UI 复核）、USB 共享网络 on、
  `/data/local/tmp/ui*.xml` 已清；零刷写/零 root/未改密码/未写 vivo。

## §6 下一步（建议，不在本轮写面）

1. **驱动内候选的投递口径**：本件是本地件（`patches/local/ath12k-assoc-retune-20261217/`），按 `TASKS/README.md` §7
   逐次批准后才考虑上游；若要投递，需补 `Signed-off-by` 与 WCN7850 stock 固件版本、上游可复现材料。
2. **触发点增强候选**：把 work 在 `BSS_CHANGED_ASSOC` 时也排（延迟 ~500–1000 ms）并在 `AUTHORIZED` 时取消/改为立即，
   可覆盖「4-way 未在 6 s 内完成」那一档（本轮 run1 命中过）；需要上机确认不干扰正常 HE AP 的 4-way。
3. **把本次结论写进 SSOT**（父会话收口）：ledger B20 / `TASKS/next/T57.md` / H23 —— 驱动内修复候选**已实测可行**，
   用户态 `wifi-assoc-scan-rescue` 可作白名单兜底保留或退役（由用户/父会话裁）。
4. 若决定持久化该内核：`scripts/flash-b.sh out/ath12k-assoc-retune-20261217/boot-elden-vk212-ath12k-retune.img --reboot`
   （UTS 相同 ⇒ 无需模块部署；回滚 = 用 §5 的 boot_b 备份件签名后 `flash-b`）。本轮未做。
