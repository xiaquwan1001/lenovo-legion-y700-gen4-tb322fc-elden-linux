# WiFi「到可用约 2 分钟 / 周期性掉线」根因调查（2026-10-06，vk61 基线）

> 证据层 · 只增不改。结论口径见 `TASKS.md §5 Q26`、`PITFALLS` #117/#118；
> 上游对照见本文 §1，实验矩阵见 §3–§6，资产见 §8。
> 触发：`TASKS.md §5 Q26`（用户明确仍需排查）+ 换到 vk61 载具后复现。

---

## 0. 一句话结论

1. **掉线的直接推手 = 固件 `WMI_ROAM_REASON_BEACON_MISS`（reason 2）**，每 ~16.4–17.7 s 一次；
   它被 ath12k 的 **3 s `connection_loss_work`** 变成硬拆链（`wlan0: Connection to AP … lost`）。
2. **该 bmiss 是「真的」：主机在前 ~100 s 基本收不到 AP 的 beacon**（`beacon rx: 1`），
   之后自行恢复（`beacon rx` 涨到 ~6–7/s），**每次启动都在 ~129 s 附近稳定下来**。
   ⇒ 现象是「关联上但收不到（beacon/ACK）→ 报 bmiss → 拆链」的循环，**不是** DHCP、不是省电、不是双管理器。
3. **两版驱动候选补丁都没能解决**（§5/§6）：v1 判据太松（固件在关联瞬间会送 1 个 beacon）；
   v2 判据收紧后 `Connection to AP … lost` 归零，但 mac80211 的 AP-probe 超时接手，**用户可见掉线节奏不变**。
4. **换真 AP 立刻干净**：`ustcnet`（校园基础设施 AP）首 90 s **0 bmiss / 0 掉线**，`beacon rx` 9.3/s。
   ⇒ 触发条件在 **P40 Pro 手机热点这一侧**（或它与 WCN7850 的交互）。

---

## 1. 上游 / 社区：找到同症状报告（2026-08，ath12k 邮件列表）

- **[PATCH v2 3/3] wifi: ath12k: skip connection_loss_work for MLO beacon miss**
  （Jose Ignacio Tornos Martinez，2026-08-04，WCN7850 实测；2026-09-17 仍在 review）
  原文：*“the firmware does not reliably forward beacon frames to the host via WMI, making the
  cancellation path ineffective. The result is a **full VIF disconnect every ~16 seconds**”*。
  **与我们实测的 17.66 s 周期、`beacon rx: 1` 完全同构**；他们的修法 = 对 MLO **不挂** `connection_loss_work`，
  只靠 mac80211 的 AP probe（mt76/rtw89 本就没有这个备用拆链定时器）。
- 该系列另含「固件崩溃恢复」「恢复期禁扫描」两个补丁（同作者）；均针对 MLO。
- 本树里的相关代码正是上游 **2024-04 v3（WCN7850 beacon-miss 处理）** 引入的；
  「只能靠 beacon 取消」是该补丁的原始设计，其作者当时也注明 *“Firmware doesn't report beacon loss
  events repeatedly”* —— 我们这台固件的实际行为与该假设不符。
- 其他社区同类线索：wlanpi-kernel issue #65（WCN7850 强制重关联后扫描全空，**只能重启/PCIe reload 恢复**，
  本次**未命中**：扫描正常返回 40 BSS）；ratatoskr 2026-04（beacon-loss 状态粘住直到重启）；
  wlanpi issue #54（ath12k 不上报 signal avg，本机 `beacon signal avg` 正常更新，未命中）。

---

## 2. 载具与不变式

- 载具 = `out/boot-elden-vk61.img`（内核/DTB/固件 = 在机 boot_b 逐字节，仅换 `/init`）；
  候选 = 同载具 + 换内核（`RAMDISK_KIND=full`，ramdisk sha 恒为 `98ffc6221191f930…`）。
- **唯一变量**：内核（DTB sha `9d46693b…` 与 ramdisk sha 全程不变）。
- UTS 锁定 `-vk47clean-gbd114ca335e1`（与在机 `/lib/modules/7.2.0-debug-vk47clean-gbd114ca335e1` 一致）；
  运行期区分靠 `uname -v`（构建时间戳），因为 `uname -r` 各候选**完全相同**。

---

## 3. 实验一：换 AP（决定性，2026-10-06）

| AP | 频点/信号 | 90 s 内 bmiss | 90 s 内掉线 | `beacon rx` |
|---|---|---|---|---|
| **P40 Pro**（手机热点） | 5745 MHz / −32 dBm | 每 16.4–17.7 s | 每轮 1 次 | **≈1 / 次关联** |
| **ustcnet**（基础设施 AP） | 5805 MHz / −49 dBm | **0** | **0** | 167→866（**9.3/s** = 100 ms 周期） |

⇒ 触发因素是 AP 侧（或该 AP 与 WCN7850 的交互），不是「PEACH 固件一律不转发 beacon」。
（实测中曾切回 P40 Pro 后 NM 一度停在 `need authentication`(reason 8) 约 2 min，
`nmcli device disconnect/connect` 一次恢复；扫描仍正常 ⇒ 非 wlanpi#65 的 wedge。）

---

## 4. 实验二：单变量（P40 Pro，各 45 s 窗口）

| 阶段 | 条件 | 掉线次数 |
|---|---|---|
| A | power_save=on，无流量 | 2 |
| B | power_save=off，无流量 | 2 |
| C | power_save=off + 持续 ping | 3 |
| D | power_save=on + 持续 ping | 2 |

⇒ **省电模式无关**（与 2026-10-06 早先结论一致，本次为干净单变量）；
**持续流量也不能压制** ⇒ 不是 inactivity 触发。
（注：ping 本身 100% loss —— P40 热点不回应自身 ICMP，但 802.11 层 TX 持续。）

---

## 5. 实验三：驱动候选 v1（`out/boot-elden-wifi-bmiss-1.img`）—— 失败

- 内核 `a87287633`，`uname -v` = `#1 SMP PREEMPT Tue Oct  6 18:50:19 CST 2026`（已确认启动）。
- 改法：仅当「关联后见过 beacon」才挂 `connection_loss_work`（`beacon_seen` 布尔）。
- 结果：**掉线照旧** —— 28.5 assoc → 40.5 / 58.2 / 75.9 / 99.8 / 117.8 各掉一次（与前基线同节奏）。
- 原因：固件**在关联瞬间会转发 1 个 beacon**（= 实测的 `beacon rx: 1`），布尔判据当场被满足。

## 6. 实验四：驱动候选 v2（`out/boot-elden-wifi-bmiss-2.img`）—— 机制生效、用户可见无改善

- 内核 `5e173b60`，`uname -v` = `#2 SMP PREEMPT Tue Oct  6 19:18:07 CST 2026`。
- 改法：改为 **3 s 新鲜窗口**（`ATH12K_BEACON_FRESH_MSECS=3000` + `last_beacon_jiffies`，关联/去关联清零）。
- 结果（首 200 s）：
  - `Connection to AP … lost` = **0**（v1/基线是 5 次）⇒ **驱动侧强制拆链被切断**；
  - `deauthenticating` = 0；`failed to flush transmit queue` 仅 1 次（58.1 s）；
  - 但 **关联次数不变**：28.5 / 46.5 / 64.2 / 80.1 / 98.2 / 129.3（6 次）⇒
    **拆链改由 mac80211 的 AP-probe 超时完成**（该路径不发 deauth、不打印 `lost`，故计数上看不见）；
  - 稳定点仍在 **~129 s**；`beacon rx` 从 ~1 涨到 437/67 s（6.5/s）。
- ⇒ v2 对**本 AP** 用户可见收益 ≈ 0（链路照旧每 ~17 s 重建一次），但**无回归**，
  且证明了「ath12k 强制拆链」与「mac80211 probe 超时」是两条可独立关闭的路径。

---

## 7. 实验五：扫描不是充分原因 / 仍在持续扫描

- 首 ~4 min 扫描风暴：`scan event started` 17 次 / `completed` 17 / `abort` 1；
  每秒事件密度在 58–127 s 达 **10–27/s**（单次扫描约 6–15 s），`iw dev wlan0 scan` 取到 **EBUSY**；
  到 637 s 时扫描仍在继续（30 s 窗口内仍有大量事件，ring buffer 被冲掉而计数转负）。
- 但 **单变量反证**：在已稳定的链路上手动跑一次扫描（503→518 s，15 s 全程离频），
  之后 90 s 内 **无新关联、无 bmiss、无掉线**，`beacon rx` 从 2580 连续涨到 3085
  ⇒ **扫描本身不足以触发 bmiss/掉线**。
- 现状旁证：稳定期 `beacon rx` 仅 ~6.9/s（< 10/s）而**无** bmiss ⇒ 固件对「少量丢 beacon」是容忍的，
  早期黑屏期（`beacon rx≈1`）才会报 bmiss。

---

## 8. 独立 bug：boot 期回退仍起第二套管理器（设备仍是旧脚本）

- 本次三连启动（vk61 / v1 / v2）**每轮都在 ~115 s 复现**：NM 版 `net-up.sh` 等地址 80 s 超时
  → `exec net-up-manual.sh`（设备上的**旧版**）→ `pkill wpa_supplicant` 杀掉 NM 的实例
  → NM 0.75 s 内重新拉起 + 手动实例 + `udhcpc` ⇒ 一卡两 supplicant。
- 仓库侧已修（提交 `6719e90`，`scripts/net-up-manual.sh` 接管前先 `nmcli device disconnect` +
  `managed no`，命名 SSOT 对齐），**但尚未部署到设备 / 未重打 ramdisk**。

---

## 9. 资产

| 资产 | 内容 | 判定 |
|---|---|---|
| `out/boot-elden-wifi-bmiss-1.img` | vk47clean + `beacon_seen` 布尔判据 | ❌ 实测无效（判据太松） |
| `out/boot-elden-wifi-bmiss-2.img` | vk47clean + 3 s 新鲜窗口 | ⚠️ 机制生效、可见收益为 0；保留备查（无回归） |
| `patches/0012-ath12k-arm-connection-loss-timer-only-if-beacons-are-forwarded.patch` | 两版合并后的补丁（对 bd114ca33 的 diff） | 候选，**不宜按现状提交上游** |
| `~/wt-wifibmiss`（worktree @ bd114ca33 + `a87287633` + `5e173b60`） | 内核构建树（可复跑） | — |
| 提交 `6719e90` | `net-up-manual.sh` 安全接管 + 命名 SSOT 对齐 | ✅ 待部署 |

---

## 10. 未解问题（下一步）

1. **为什么前 ~100 s 收不到 beacon？**（客户端 RX/固件初始化 vs AP 侧行为）
   - 判别手段：换真 AP 已验证「另一个 AP 不吃这个亏」；下一步建议 **手机热点换 2.4 GHz** 或
     用第二台客户端同期对照同一 AP（AP 侧抓包/客户端列表）。
2. **谁在持续扫描？**（NM 激活/重连扫描 vs gnome-shell/Phosh 的 AP 列表刷新 vs wpa_supplicant 重连扫描）
   - 已知：`iw`/手动单次扫描不是充分原因；`wpa_supplicant.conf` 无 `bgscan`；NM 1.52.2 无 `bgscan` 属性。
   - 建议：给 profile 固定 `802-11-wireless.bssid`（跳过「扫描选 AP」）后复测首个 200 s 的
     `scan started` 计数与掉线次数（单变量）。
3. 是否值得保留「驱动不强制拆链」这条路？（v2 无可见收益）——若第 1 项定位到「客户端 RX 黑屏期」，
   则应优先解决 RX，而不是继续在 bmiss 语义上打补丁。

---

## 11. 追加（2026-10-06 晚）：黑屏期定位到**客户端已关联 STA 的 RX 路径**（非 RF、非省电、非 AP 不发）

方法学更正：用 `Connection to AP lost` 次数做指标会同时混入两条拆链路径；本节改用
**`iw dev wlan0 station dump` 的 `beacon rx` 速率**做第一现场指标（送主机 beacon 数/秒）。

### 11.1 复现率（boot_b 原始镜像，`uname -v`=`#1 …Oct 4 22:53:01`，每轮独立重启）

| # | 开机后前 ~130 s `beacon rx` | 结果 |
|---|---|---|
| vk61 / v1 / v2 / PS=off / 早扫描 | ≈0.5/s（`beacon rx: 1`，connected time 几秒） | ❌ 黑屏 + 每 ~18 s 拆链 |
| 其中 1 轮（我恰好在 30–44 s 手动扫描） | 扫描后 82 → ~10/s | ✅ 干净（**后来复测推翻**，见 11.3） |

**5/6 轮复现**；恢复点稳定落在 **~130–150 s**（此后 `beacon rx` 5–10/s，bmiss 停止、链路稳定）。

### 11.2 省电（PS）最终排除（正确指标）

`nmcli connection modify "P40 Pro" 802-11-wireless.powersave 2`（**在关联前**即关 PS，持久）后重启：

```
t=33  PS=off  beacon rx: 1   connected time: 5 s
t=55  PS=off  beacon rx: 1
t=85  PS=off  beacon rx: 1
t=128 PS=off  lost=4
t=148 PS=off  beacon rx: 45 → 128 → 185      # 仍在 ~140 s 自行恢复
```

⇒ **PS 与黑屏无关**（此前用「掉线次数」做的 A/B 结论粗糙，本次用 `beacon rx` 速率重做，结论不变）。

### 11.3 「关联后立刻扫描」不是修复

同一实验复测：assoc at 31 s → 我在 34–45 s 扫描（`rc=0`，33 BSS）→ **黑屏照旧**
（`beacon rx: 1` @ t=55/85，lost 0→4，~130 s 才恢复）。⇒ 11.1 那轮「干净」属偶然，
**不能用「开机扫一次」当修复**。

### 11.4 ★关键推论：RF/扫描通路正常，坏的是「已关联 STA」这条路径

黑屏窗口内（t=34–45 s）**同一次开机**的扫描能收到 **33–41 个 BSS**，其中包含该 AP 所在的
信道/SSID（早先扫描列表里 `P40 Pro 149 5745` 在列）⇒ **射频与 beacon 接收本身没有问题**；
同一时刻已关联的 STA vif 却只收到 ~0.5 beacon/s。

⇒ 黑屏 = **固件在「已关联」状态下对 AP 帧的上送/睡眠调度**受限（约 1 帧/2 s），
~130 s 后自行校正；不是 RF、不是 PS 设置、不是 AP 不发 beacon、也不是扫描被压制。
固件 build：`WLAN.GNG.1.0-03869-QCAGNGSWPL_V1.0_V2.0_SILICONZ-1.108007.3.112099.4`。

### 11.5 本轮附带完成

- 仓库修复的 `net-up-manual.sh`（提交 `6719e90`，sha `e4d2b322…`）**已部署到设备**
  `/usr/local/sbin/net-up-manual.sh`（sha 一致）⇒ 下轮起回退不再起第二套 supplicant。
- 该修复只消除「双管理器」这一独立 bug，**不改变**黑屏/掉线（黑屏在单管理器下同样复现）。

### 11.6 下一步（修复导向）

1. **固件侧**（成本最低、最可能命中）：换 `ath12k/PEACH/hw2.0/` 固件（`amss.bin`/`m3.bin`/`tmel.bin`…）；
   现用版来自 stock 259，可试其它来源/版本 → 重打 `RAMDISK_KIND=full` 载具（零写盘 `fastboot boot`）。
2. **驱动侧**：关联完成后**重发一次 vdev 参数**（`WMI_VDEV_PARAM_DTIM_PERIOD`/`BEACON_INTERVAL`）或
   做一次「信道重设」以复现「自愈」动作（每次 ~10 min 构建 + 零写盘启动，判据 = 首 60 s `beacon rx` ≥ 5/s）。
3. **AP 侧对照**（1 分钟，用户可做）：黑屏窗口内用另一台设备（手机/笔记本）连同一热点，
   确认它是否正常 —— 用于最终钉死「AP 无辜」。
4. 若 1/2 都不成：按「该 AP 组合的已知限制」归档，日常用真 AP（`ustcnet` 首 90 s 0 bmiss 已实测），
   并把 2 分钟黑屏作为 G1-12 的残留项。

---

## 12. 追加（2026-10-06 深夜）：固件变体排除、时序补发失败、被动扫描定案「AP 无辜」

### 12.1 固件变体 A/B（stock 两套）——非-20 变体不兼容

stock ROM `backup/fw/modem/image/peach/` 带两套：设备在用 `amss20.bin`(6,959,168 B, `848a2f04…`)
+ `phy_ucode20.elf`(→`m3.bin`) + `aux_ucode20.elf`(→`aux_ucode.bin`)；另一套 `amss.bin`(7,041,088 B,
`2dc20cdc…`)+`phy_ucode.elf`+`aux_ucode.elf`。
在设备上换成非-20 套（备份在 `/root/fw-backup/`）后重启：

```
failed to set mhi state: POWER_ON(2) → failed to start mhi: -110 → probe failed with error -110
ath12k-retry: bind write failed (try 1…19)      # 19 次全失败，phy0 永不出现
```

⇒ 该变体与本芯片不兼容；已按备份回滚（`amss.bin` sha 回到 `848a2f04…`）。**固件换版不是可行路线**（除非找到其它来源且能过 MHI）。

### 12.2 候选 `wifi-timing-1`（关联后补发 beacon interval / DTIM）——未解决

- 假设：黑屏期 `beacon rx ≈ 0.5/s` ≈ **每 2 s 醒一次**，而 AP 为 `beacon int 100 TU` + `dtim 2`
  （正常 200 ms ⇒ 5/s）；2 s ≈ DTIM × 1000 TU ⇒ 固件在用**时序默认值**。而 mac80211 的
  `BSS_CHANGED_BEACON_INT`/`BSS_CHANGED_BEACON_INFO` 在 vdev 建立过程中下发（`mlme.c:9724` 早于
  `sta_info_insert`），可能落在 vdev/peer 不存在时被丢弃。
- 补丁：`ath12k_bss_assoc()` 在 vdev up + BSS peer 授权之后补发 `WMI_VDEV_PARAM_BEACON_INTERVAL`
  与 `WMI_VDEV_PARAM_DTIM_PERIOD`（内核 `6ac05658d`，镜像 `out/boot-elden-wifi-timing-1.img`）。
- 实测（`uname -v`=`#3 …20:13:34`）：首窗口仍 `lost=5`（75.7/99.4/117.0 s…），节奏不变；
  两条补发命令无 `failed to set …` 警告（被固件接受但不是杠杆）。**⇒ 时序参数不是症结。**

### 12.3 ★被动扫描定案：AP 在发 beacon，问题在客户端「已关联 STA」的睡眠拍子

黑屏窗口内跑 **`iw dev wlan0 scan passive`（只听 beacon，不发 probe request）**：

| 时机 | 结果 |
|---|---|
| t=58 s（黑屏，首次尝试） | `rc=240`、BSS=0（扫描被占用/未跑成，无效样本） |
| **t=88 s（黑屏）** | `rc=0`、**BSS=36、SSID 命中 `P40 Pro`=1** |
| t=114 s（已恢复，对照） | `rc=0`、BSS=34、命中=1 |

⇒ **AP 的 beacon 在黑屏期就在空中**（被动扫描不带 probe request，能听到就只能来自 beacon）
⇒ 射频/AP 无辜；同一时刻已关联 STA 只上送 ~0.5 beacon/s。**结论锁定在客户端固件对已关联 vdev
的休眠/唤醒调度（~2 s 周期），~130 s 后自校正。**
（方法学：诊断这一步必须用**被动**扫描，主动扫描会伪造「AP 正常」的结论。）

### 12.4 嫌疑方向：首次探针失败 + 二次 bind 留下的半初始化状态

每次启动的序列固定为：内建探针 8.16 s `MHI POWER_ON -110` 失败（设备 unbound）→
`ath12k-retry.sh` 21.5 s 用 sysfs `bind` **二次探针**成功 → 固件以
**`qmi TME-L power-on hardware-restricted (stock-compatible, continuing)`** 起来。
半初始化 + 容错继续 很可能是「调度拍子不对、~2 min 后自校正」的来源。

下一步（需构建 + 部署）：**把 `CONFIG_ATH12K` 改为 `=m`**（项目 `patches/config-vk50-modular` 本就
是 `=m`，且 `ath12k-load.sh` 就是为它写的），让 WCN 在芯片就绪后**只探一次**（无失败首探、无二次 bind）
→ 零写盘启动比 `beacon rx` 速率。需要的额外工作：构建 `ath12k*.ko` 并部署到磁盘根
`/lib/modules/7.2.0-debug-vk47clean-gbd114ca335e1/`（现无该目录）。

### 12.5 本轮附带交付

- `scripts/net-up.sh`（NM 版）**删除自动回退**，等待改 ~200 s：实测「NM 独占」在本机是可用终态
  （本次启动 connected + IP，1 个 supplicant、0 个 udhcpc）；自动回退既制造双 supplicant，也可能
  在手动路径失败时留下 unmanaged 死状态（已实测到）。`net-up-manual.sh` 保留为独立工具。
- `scripts/blackout-passive-scan.sh`：本次黑屏判定用的可复跑被动扫描脚本（含恢复后对照）。
- 设备侧已部署：`/usr/local/sbin/net-up.sh`（sha `4dad8ea5…`）、`net-up-manual.sh`（sha `e4d2b322…`）。
- FASTBOOT 流程改由 agent 直执行已验证：`reboot2 bootloader` →（host）`fastboot boot <img>`
  （注：设备 `/sbin/reboot` 被包装成 `busybox reboot -f`，不入 fastboot；须用 `/usr/local/sbin/reboot2`）。

---

## 13. ★收口快照与下一步操作手册（handoff，2026-10-06 深夜）

### 13.1 一句话现状

「WiFi 到可用 ~2 min」= **开机头 ~100 s 固件对已关联 vdev 只上送 ~0.5 beacon/s（≈2 s 唤醒拍子），
导致固件报 bmiss → 链路被拆 → DHCP 慢**；**~130 s 自校正**；**AP 与射频无辜（被动扫描已证）**。
已试三条修复（拆链语义×2、时序参数、固件换版）均未解决；双管理器为独立 bug 已修；下一步 = `=m` 单次探针。

### 13.2 设备与资产现状（handoff 起点）

| 项 | 状态 |
|---|---|
| 设备 | `HA2EXB0E`（U2），当前是 `fastboot boot out/boot-elden-vk61.img` 的**临时启动**（重启回 boot_b 原始 `vk47clean`） |
| 固件 | `/lib/firmware/ath12k/PEACH/hw2.0/` = stock `amss20` 套（`848a2f04…`）；备份在 `/root/fw-backup/` |
| 已部署修复 | `/usr/local/sbin/net-up.sh`（`4dad8ea5…`，NM 独占、无回退）、`net-up-manual.sh`（`e4d2b322…`） |
| NM 配置 | `P40 Pro`（`powersave`=默认）；`ustcnet` 存在但 `autoconnect=no` |
| 候选镜像 | `out/boot-elden-wifi-bmiss-1/2.img`（拆链语义，均无效/无可见收益）、`out/boot-elden-wifi-timing-1.img`（时序补发，无效） |
| 内核构建树 | `~/wt-wifibmiss`（分支 `wifitim`=`6ac05658d`；`wifibmiss-v1v2`=`5e173b60`；基底 `bd114ca33`） |
| 诊断脚本 | `scripts/blackout-passive-scan.sh`（scp 到设备 `/tmp` 再 `sh` 跑；`/tmp` 是 tmpfs，每启动清空） |
| 专题档案 | 本文（§3–§6 实验矩阵、§11 黑屏定象、§12 三条尝试、§13 本手册） |

### 13.3 下一步方法（按推荐顺序，每步都有终止判据）

**Step A（推荐、本轮未做）：`CONFIG_ATH12K=m` 单次干净探针**

假设：每次启动都是「内建首探 8.16 s `MHI POWER_ON -110` 失败 → `ath12k-retry` 21.5 s 二次 `sysfs bind`
→ 固件以 `qmi TME-L power-on hardware-restricted (stock-compatible, continuing)` 起来」，半初始化态是 2 s 拍子的头号嫌疑。让 WCN 在芯片就绪后**只探一次**。

1. 构建（基底仍是 `bd114ca33`，另开 worktree；`CONFIG_ATH12K=m` 即项目自带的 `patches/config-vk50-modular` 口径）：
   ```
   git -C ~/y700-elden/linux worktree add --detach ~/wt-athm bd114ca33
   ssh root@192.168.7.1 cat /proc/config.gz > /tmp/cfg.gz && zcat /tmp/cfg.gz > ~/wt-athm/.config
   # .config: CONFIG_ATH12K=y → m（连同 ATH12K_PCI / wifi7 子项）；CONFIG_LOCALVERSION_AUTO=n
   make -C ~/wt-athm -j16 LOCALVERSION=-vk47clean-gbd114ca335e1 Image.gz dtbs modules
   ```
2. 部署（磁盘根，单一变量）：把 `ath12k*.ko`（+ `mac80211.ko`/`cfg80211.ko` 若也随之 `=m`）拷到
   `/lib/modules/7.2.0-debug-vk47clean-gbd114ca335e1/`（**现无该目录**，需建 `extra/` 并 `depmod -a`），
   同时确保 `ath12k-load.sh` 已部署（它本来就为此写的：`modprobe ath12k_pci` + 失败时 `bind` 重试）。
   ⚠️ 注意：内置探针没了以后，`/init` 的 `ath12k-retry.sh` 仍会 bind —— 先确认两者不打架（`ath12k-load.sh` 是 `modprobe` 路径）。
3. 零写盘验收（agent 自己执行）：
   ```
   ssh root@192.168.7.1 'sync; setsid /usr/local/sbin/reboot2 bootloader'
   sleep 20; fastboot devices            # 期望 HA2EXB0E
   fastboot boot out/boot-elden-<candidate>.img
   ```
   然后 scp `scripts/blackout-passive-scan.sh` 到 `/tmp` 并 `sh` 跑（或在关联后每 10 s 采 `beacon rx`）。

   **终止判据**：首 130 s `beacon rx` ≥ 5/s 且 0 次 `Connection to AP 00:00` / `failed to flush transmit`，
   `nmcli` 在 ~40 s 内 connected + IPv4 ⇒ **修好**，按 G1-12 收口并考虑向上游提交（上游对应：
   ath12k 2026-08「skip connection_loss_work for MLO beacon miss」系列的空白——非-MLD 固件不转发 beacon 的情形）。
   **失败判据**：`beacon rx` 仍在首 130 s ≈0.5/s ⇒ 进 Step B。

**Step B（若 A 失败）：加一层“探针后重启/FLR”对照**

同一 worktree 改为「首探成功后不二次 bind」的另一个等价实现，或试 `echo 1 > /sys/bus/pci/devices/0000:01:00.0/remove; echo 1 > /sys/bus/pci/rescan` 后**一次干净探针**
（⚠️ 项目纪律：对**在用** ath12k 设备 `remove`/`rescan` 曾观测到挂内核，仅可在确认挂起可接受时试）。

**Step C（若 A/B 均失败）：按已知限制归档 + 环境绕过**

- 把「P40 Pro 热点 + WCN7850 首 ~130 s 黑屏」写成 Q26 的终态（已有 6/7 轮复现率、判据、被动扫描证据）；
- 日常使用改真 AP（`ustcnet` 首 90 s **0 bmiss / 0 掉线**，已实测）；
- 用户态缓解（不治本，但把“可用”从 ~140 s 提到 ~40 s 的方向）：让首个 DHCP 事务存活到恢复点
  —— 例如 `ipv4.may-fail=yes`（已默认）+ 不要因为拆链重算 activation；实测 NM 自己最终能拿到 IP，
  所以**不要**再加第二套管理器（那是 #117 的返祖）。

### 13.4 复现与取数的最小命令集（供后续任何一轮直接复制）

```
# 零写盘启动后立刻（usb0 一通就能 ssh，uptime ~10 s）
ssh root@192.168.7.1 'uname -v; cut -d. -f1 /proc/uptime'
ssh root@192.168.7.1 'for i in $(seq 1 14); do printf "t=%s %s\n" "$(cut -d. -f1 /proc/uptime)" "$(iw dev wlan0 station dump 2>/dev/null | grep -E "beacon rx|connected time" | tr -s " " | tr "\n" " ")"; sleep 10; done'
# 固件侧证据（短窗开，别忘了关）
ssh root@192.168.7.1 'echo 2 > /sys/module/ath12k/parameters/debug_mask; sleep 30; dmesg | grep -aE "roam event|scan event started" | tail; echo 0 > /sys/module/ath12k/parameters/debug_mask'
# AP 是否在发 beacon（被动扫描，含恢复后对照）
scp scripts/blackout-passive-scan.sh root@192.168.7.1:/tmp/ && ssh root@192.168.7.1 'sh /tmp/blackout-passive-scan.sh'
```

### 13.5 不要重走的路（已验证无效）

1. `power_save`（关联前就关也一样）；持续流量；`dhcpcd` 后端；单次手动扫描。
2. 只在 bmiss 语义上打补丁（`patches/0012` 两版）：`lost` 归零但 mac80211 的 probe 超时接手，关联次数不变。
3. 关联后补发 `BEACON_INTERVAL`/`DTIM_PERIOD`（`wifi-timing-1`）：无效。
4. stock 非-20 固件变体：MHI POWER_ON `-110`，不兼容。
5. 把「换 AP 能好」当成修复：真 AP 只是**绕过**（`ustcnet` 不触发），不解决该 AP 组合。




---

## ⚠️ 2026-10-08 口径更正（只增不改，目标结论以 `TASKS.md §5 Q26` 为准）

**§0 第 4 条「触发条件在 P40 Pro 手机热点这一侧」与「P40 Pro 已知限制」结论已撤销**：

- 用户指出 **同一 P40 Pro 热点在早期（≤2026-10-04）版本可正常连接**（`archive/topics/PROXY-WAYDROID-2026-10-02.md` 即以该热点为上行、设备 `wlan0` 正常 DHCP，会话索引中设备多次拿到 `192.168.43.78`）。
- 故本文「换真 AP（ustcnet/vivo）即正常」只能证明**触发需 AP 侧时序配合**，**不能**排除**版本/DTB 变量**——若为 DTB 增量连带副作用，则只在特定 AP 的 beacon/DTIM 时序下暴露是合理的。
- 本文关于**机制**的观测（`beacon rx` ~0.5/s、每 ~16.4–17.7 s bmiss、~130 s 自校正、被动扫描能收到该 AP、双管理器/PS/DHCP 已排除）**仍然有效**，保留作证据。
- **下一步**：版本/DTB 单变量 bisect（`fastboot boot` vk40/vk47/vk53/vk61/vk63 零写盘），见 `TASKS.md §5 Q26`。

---

## 14. 追加（2026-12-08）：口径更正 + 频段/带宽收窄（P40 热点 2.4 GHz 模式实测正常）

> 用户口径（2026-12-08）：**不是「5 GHz 不行」**——同机连 ustcnet 5805 MHz 正常、连 vivo 也正常，是这个 AP 本身（`beacon rx` 恒 1、每 10–15 s 拆链、200 s 拿不到 IPv4，关 powersave 无效）。

### 14.1 本节新实测（平板 = 在机 vk200/7.3.6，ath12k WCN7861；P40 Pro 热点）

| 项 | 读数 | 判据 |
|---|---|---|
| P40 当前热点形态 | `dumpsys wifi`：`mCurrentSoftApConfiguration.mBand: 1`、`SoftApInfo{bandwidth=2, frequency=2457, wifiStandard=4}` = **2.4 GHz / 20 MHz / 11n** | P40 adb `shell dumpsys wifi`（2026-12-08 21:5x） |
| P40 2.4 GHz 连接 | assoc→4-way→DHCP 一次成，`192.168.43.167/24`；90 s 窗口 `beacon rx` 50→881（**9.8/s**，= 100 TU）、`connected time` 连续、0 次 BEACON-LOSS | 平板 `iw dev wlan0 station dump` 每 5 s 采样 18 次 |
| P40 5 GHz 模式的 AP 侧参数 | `frequency=5745, bandwidth=4`(=80 MHz), `generation=5`(=11ac)，唯一 BSS；事件日志里 client 1↔0 反复抖动 | P40 `dumpsys wifi` 的 `mWifiLogProto` event_type=2 记录（21:11–21:17） |
| P40 5 GHz 模式的客户端失败链 | `RX AssocResp … status=0` → 6 s 后 `CTRL-EVENT-BEACON-LOSS` → `reason=4 locally_generated` → `WPA: 4-Way Handshake failed - pre-shared key may be incorrect`（PSK 与 2.4 GHz 模式同一把，误报） | 平板 `journalctl -b`（21:12:57–21:17，138 次 `freq=5745` 重试） |
| 对照 ustcnet 5 GHz | 5805 MHz，`VHT operation: channel width 0 (20 or 40 MHz)` = **20 MHz**，`beacon rx` ≈6/s | `iw dev wlan0 scan` + station dump |
| 对照 vivo 5 GHz | 5180 MHz，assoc 后 4-way 立即完成（`CTRL-EVENT-CONNECTED`），15 s 拿 IPv4 | `journalctl -b`（21:32:55） |

### 14.2 结论与剩余变量

1. **推翻「5 GHz 频段不行」**：同机 5 GHz 在 ustcnet(5805/20 MHz) 与 vivo(5180) 均正常；P40 热点 5 GHz 模式失败。
2. **推翻「P40 热点整体不可用」**：同一 SSID/同一 PSK 的 **2.4 GHz 模式**（2457/20 MHz/11n）实测全好（DHCP、beacon 速率、无拆链）。
3. 失败面收窄为：**该 AP 的 5 GHz 模式（5745/80 MHz/11ac）× WCN7861**。assoc 能成、AssocResp 能收到，之后连 EAPOL/beacon 都收不到（`beacon rx` 恒 1）⇒ 疑点在 **80 MHz/VHT 关联后的客户端 RX（调谐/带宽切换）**，而不是 PS、DHCP、AP 不发 beacon（2.4 GHz 模式已把这些全部排除）。
4. 与 §12.3 的老结论关系：那条「客户端固件对已关联 vdev 的睡眠拍子」是在 **5 GHz/80 MHz** 下测的；2.4 GHz 模式不复现 ⇒ 该机制只在 80 MHz 场景触发（此前「~130 s 自校正」在 2026-12-08 的 5 GHz 模式里也未出现，是持续失败而非 2 min 黑屏）。

### 14.3 下一步（一次只需用户切一次热点频段）

1. 手机热点切回 5 GHz（设置→个人热点→AP 频段→5 GHz）后：
   - 复现基线（正常关联）→ 记录 `iw dev wlan0 info` 的 channel/width 与 assoc 后 `beacon rx`；
   - 客户端单变量：停 NM 管理该设备，用自定义 `wpa_supplicant.conf` 加 `disable_vht=1`（或 `disable_he=1` + `disable_ht40=1`）重连，看是否仍 BEACON-LOSS。
   - 判据：禁用 VHT 后 `beacon rx` ≥5/s 且 4-way 完成 ⇒ 命中 80 MHz/VHT；仍失败 ⇒ 转抓 AP beacon（monitor）对比 vivo 5 GHz 的 HT/VHT/HE IE 与 DTIM。
2. 若确认 80 MHz 为触发面：AP 侧无法选带宽（Huawei 热点无宽度选项），客户端规避 = 该 profile 固定禁用 VHT/HE；根治仍需 ath12k 侧定位（`bmiss` 语义补丁已证明无效，见 §5/§6）。

---

## 15. 追加（2026-12-08 夜）：5 GHz 复测收口 —— 客户端单变量 + 固件事件 + 空口抓包，判「Y700/ath12k 侧」

> 前置：用户把 P40 热点切回 5 GHz（`dumpsys wifi`：`frequency=5745, bandwidth=4(=80MHz), wifiStandard=5(11ac)`）。
> 方法：停 NetworkManager，用自定义 `wpa_supplicant`（`/tmp/wpa-p40-*.conf`）+ `iw dev wlan0 station dump` 采样；空口用 `mon0` + tcpdump；固件侧 `ath12k.debug_mask=2`。

### 15.1 客户端单变量（同一 AP/同一 PSK，2026-12-08 22:16–22:28）

| 客户端配置 | assoc 后 channel/width | 4-way | `beacon rx` | 链路寿命 | 结果 |
|---|---|---|---|---|---|
| NM 默认（VHT/HE 全开） | 149 / **80 MHz**（center1 5775） | ❌ 未完成（6 s 时 BEACON-LOSS） | **恒 1** | ~6 s | ❌ |
| `disable_vht=1` | 149 / **40 MHz**（center1 5755） | ✅ `Key negotiation completed` | **恒 1** | ~9–12 s 后 BEACON-LOSS | ❌ |
| `disable_vht=1` + `disable_ht40=1` | 149 / **20 MHz**（center1 5745） | ✅ 完成 | **恒 1** | ~9–12 s 后 BEACON-LOSS | ❌ |
| 对照：ustcnet（HE AP） | 161 / 40 MHz | ✅ 完成 | 51→255（**9.8/s**）、DHCP 拿到 `114.214.230.81/21` | 稳定 | ✅ |

⇒ **与带宽/VHT 无关**：20 MHz、主信道与 AP 完全对齐时仍收不到 beacon 上送。
附：本机 wpa_supplicant 2.11 **不支持 `disable_he`**（`Line 8: unknown network field 'disable_he'` ⇒ 配置整体不加载），要用 HE 相关开关得先确认该构建的 `CONFIG_HE`。

### 15.2 空口抓包：AP 一直在发 beacon（不是 AP 停发）

`mon0`（type monitor，ch149/HT20）+ `tcpdump -i mon0` 30 s（当时无客户端关联）：
- 抓到 **166 个 Beacon**（BSSID `b6:bc:5e:67:dc:df`、6 Mb/s、5745 MHz、signal −52…−54 dBm），另有邻区 RTS；
- ⇒ 空口上 AP 的 beacon 正常；**客户端已关联时收不到/不上送**才是问题面（与 §12.3 被动扫描结论一致）。
- 方法坑：先建 `mon0` 会占住信道 ⇒ `wpa_supplicant` 无法扫描、根本不发起 assoc（本次第一版抓包 0 个客户端帧即因此）；先关联再建 `mon0` 则 `iw dev mon0 set channel` 报 `Device or resource busy`。同 phy 上 monitor+managed 不能并发工作。

### 15.3 固件事件（`debug_mask=2`，HT20 配置）

```
WMI peer create vdev_id 0 peer_addr b6:bc:5e:67:dc:df ml_flags 0x0
vdev start id 0x0 freq 0x1671 mode 0x1a      # 0x1671=5745; mode 0x1a=MODE_11BE_EHT80
vdev start id 0x0 freq 0x1671 mode 0x19      # 0x19=EHT40
vdev start id 0x0 freq 0x1671 mode 0x18      # 0x18=EHT20
WMI mgmt vdev up id 0x0 assoc id 11 bssid b6:bc:5e:67:dc:df
+6.3 s: wmi roam event vdev 0 reason 2 rssi -49      # reason 2 = WMI_ROAM_REASON_BEACON_MISS
        time out while waiting for fw stats done → WMI vdev down/stop → peer delete
```
- `mode` 语义：`ath12k_phymodes[band][width]`（`mac.c:199`）+ `ath12k_mac_check_down_grade_phy_mode()`（`mac.c:11255`）只按**设备是否支持 EHT** 降级，**从不按 BSS 能力降级**；STA 侧 phymode 永远是 EHT20/40/80（本 AP 是 VHT-only）。
- 即：固件被要求以 **EHT 模式**跑一个 **11ac(VHT-only) BSS**，随后固件自报 beacon miss。

### 15.4 现场 AP 普查：唯一的「5 GHz 且无 HE」就是 P40 热点

`iw dev wlan0 scan` 全量（2026-12-08 22:5x，5 GHz 段）：P40 `5745 HE=0 VHT=1`；校园网所有 5 GHz BSS（5240/5300/5805/5825）全部 `HE=1`。2.4 GHz 的 P40（HT-only，HE=0 VHT=0）实测可用（§14）。

⇒ 相关性成立：**失败 ⇔ 5 GHz BSS 为 VHT-only（无 HE Operation）**；HE AP（ustcnet/vivo）与 2.4 GHz HT AP 都不触发。

### 15.5 判责与下一步（Y700/ath12k 侧）

证据链：AP beacon 在空口（15.2）→ 关联/unicast 在 20/40 MHz 正常（EAPOL 完成，15.1）→ 固件报 `BEACON_MISS`（15.3）→ `connection_loss_work` 拆链 → 无 DHCP。**这是客户端固件/驱动侧问题**，AP 侧不可改（Huawei 热点无带宽/HE 开关）。

给 y700 项目 agent 的候选方向：
1. **驱动侧候选**：`ath12k_mac_vdev_start()` 在 STA 关联 VHT-only BSS 时把 `arg.mode` 降到 `MODE_11AC_VHT*`（判据：`link_conf->he_support/eht_support` 或 beacon 的 HE Operation 存在性）。现在代码只做 EHT→HE 降级（`mac.c:11255`），从不降到 VHT。
2. **固件侧**：现用 `WLAN.GNG.1.0-03869…`（2025-05-29 build）；项目已知只能跑 stock `amss20` 套（§12.1），若要换版先解决 MHI `-110`。
3. **旁路验证**（10 秒，任何人可做）：另一台客户端（vivo/笔记本）连同一 P40 5 GHz 热点，若能稳定在线 ⇒ 彻底排除 AP 侧。
4. 判别「固件是否真收到 beacon」：`ath12k` 目前只有 host 侧 `beacon rx` 计数；要拿固件侧计数需 `WMI_REQUEST_STATS` 的 pdev/vdev stats（本机触发就 `time out while waiting for fw stats done`，本身也是一条待查线索）。
