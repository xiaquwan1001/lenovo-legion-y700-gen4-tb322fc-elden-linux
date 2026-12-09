# ath12k VHT-only BSS 降级 — 上机测试计划（A/B，需上机）

对象：Y700（TB322FC / SM8750P，WCN7850，ath12k），内核 = 自编 7.3.6 + 本目录 `0001-*.patch`。
被测 AP：P40 热点，5 GHz / 5745 MHz / VHT-only（`iw scan` 读 `HE=0 VHT=1`）；
2.4 GHz P40（HT-only）与校内 HE AP（ustcnet / vivo）作回归对照。

判据只看**固件/驱动侧读得出来的数**，不靠"感觉能上网"。

## 0. 前置（两轮都要做）

```sh
# 目标侧
ssh <dev> 'dmesg -C'                                  # 清环
ssh <dev> 'echo 2 > /sys/module/ath12k/parameters/debug_mask'   # 固件事件可见
# 连接（wpa_supplicant / nmcli 任一，命令按现场现态）
ssh <dev> 'wpa_cli -i wlan0 select_network <id>'
```

## A 轮（现状，无补丁）

预期读数（2026-12-08 已实测，见 `archive/topics/WIFI-BMISS-2026-10-06.md` §15.3）：

- `dmesg | grep 'vdev start'` → `freq 5745 mode 0x1a`（EHT80；20/40 MHz 时 0x19/0x18）
- assoc 与 4-way 成功（`wlan0: associated`、`EAPOL-Key` 4 条）
- `+6~10 s` → `wmi roam event ... reason 2`（BEACON_MISS）
- `iw dev wlan0 link` 变 `Not connected`，无 DHCP 租约
- `ath12k` 的 `beacon rx` 计数停在个位数

A 轮 PASS 定义 = **复现**以上链条（否则整条假设不成立，先停下报告，不改判据）。

## B 轮（打补丁后）

预期：

- 关联完成后有一次 vdev 重起：`dmesg` 里出现
  `mac vdev <id> start ... mode 0x0a`（VHT80）/`0x09`（VHT40）/`0x08`（VHT20）
  ——值对应 `MODE_11AC_VHT80/40/20`；随后 `mac vdev start phymode ... for VHT-only BSS`
  一类的 debug 行（若 `debug_mask` 含 MAC 位）。
- `reason 2` 事件**不再出现**（≥60 s 窗口）
- `iw dev wlan0 link` 的单播收包计数持续增长；`beacon rx` 增长
- 拿到 DHCP 地址并保持 ≥60 s（`ping -c 20 <gw>` 丢包 ≤1）

B 轮 PASS 定义 = 上列 5 条**全部**成立。

## C 回归（B 轮同一次开机内跑，防"修好一个坏一群"）

| 场景 | 不得回归的读数 |
|---|---|
| 5 GHz HE AP（ustcnet 5 GHz） | `vdev start mode` 仍是 EHT/HE（`0x1a/0x19/0x18` 或 `0x12/0x11/0x10`），无 `reason 2`，能 DHCP |
| 2.4 GHz P40（HT-only） | `mode 0x17/0x16`（HE20_2G/HE40_2G 系）保持原值，连接稳定 |
| 断开重连 3 次 | 每次都有 assoc + DHCP，无 `failed to start vdev ... in the mode of the BSS` |

## 已知风险（B 轮要专门盯）

1. **peer 是否被 vdev stop 清掉**：补丁在 `BSS_CHANGED_ASSOC` 里把 vdev stop→start 一次，
   此时固件里 peer（AP sta）已由 `sta_state(NONE→AUTH)` 建好。若固件在 vdev stop 时删 peer，
   随后的 `peer assoc` 会失败 → 现象 = `ath12k: failed to ... peer` / assoc 直接掉。
   出现即 B 轮失败，改走报告 §7 的替代实现（`vdev_start_delay` 路线）。
2. **vdev stop 在"未 up"状态下是否被固件接受**：失败会打
   `failed to stop WMI vdev` 或 `failed to synchronize setup for vdev`，并且补丁会**放弃**降级
   （vdev 保持停止 → 连接必掉），所以这一条必须现场看清。
3. 若 `vdev start mode` 仍是 EHT 而连接变好/变坏：说明 phymode 不是病因，回退补丁并改判责。

## 上机步骤收尾

```sh
ssh <dev> 'dmesg | tail -100 > /tmp/ab-$(date +%s).log'
scp <dev>:/tmp/ab-*.log ./
```

落盘后把两轮读数写回 `reports/ath12k-vht-only-r65-20261208.md` 的 §5 表（替换「未做」）。

## 上机实测（2026-12-09 第一轮）—— 结论：**本判据未达成，先修再测**

实跑记录与读数 = `reports/ath12k-vht-ab-r66-20261209.md`。两条必须先解决：

1. **降级分支没触发**：关联后确实发生 `WMI vdev stop` → `vdev start`，但两次都是 `mode 0x1a`(EHT80)，
   且 `debug_mask=18`(WMI|MAC) 下没有本补丁的 `mac vdev start phymode … the BSS has no HE` 行
   ⇒ 内层判据 `ahvif->vif->cfg.assoc` 在 `BSS_CHANGED_ASSOC` 时为 false（外层 `!he_support` 显然成立）。
   修法方向：内层去掉 `cfg.assoc` 依赖，或把 `he_support` 显式传进 `ath12k_mac_vdev_start_restart()`。
2. **P40 Pro 的 NM profile PSK 是错的**（`WPA: 4-Way Handshake failed - pre-shared key may be incorrect`
   → `SSID-TEMP-DISABLED reason=WRONG_KEY`）⇒ 修好之前 §5 的 B/C 判据无法采数。

另：`fastboot boot` 起的核照旧首探测 `mhi: -110`，需要用户态重绑。
**r67 更正（vk202 实测，见 `reports/ath12k-vht-ab-r67-20261209.md` §2）**：`ath12k-rescan.service`
被 `After=multi-user.target` 串在 `elden-sensorproxy-sync`（`TimeoutStartSec=240`）后面，
`fastboot boot` 上 SSC 加速度计不出流 ⇒ sync 跑满 240 s 超时 ⇒ multi-user +240 s 才完成 ⇒
rescan 实际在 **+4 min** 才跑（vk202 本轮成功）。r66 vk201 的「连续两轮失败」= 在 +4 min 前就判负手工 bind。
⇒ 实验核上机后**至少等 5 min**再判 rescan 死活，或直接手工 bind。

## P40 窗口判据（r67 立，三行；窗口 = 用户告知的 P40 Pro 热点可用时段）

前置（一次性，主机侧；口令明文只在 `~/.config/elden/p40-hotspot.psk`，仓库零明文）：

```sh
# 修 NM profile 的 PSK（r66 因 WRONG_KEY 连 4-way 都没过）：
PSK=$(cat ~/.config/elden/p40-hotspot.psk)   # 0600，仅主机
ssh elden-root "nmcli con mod 'P40 Pro' 802-11-wireless-security.psk '$PSK'"
# 之后才允许设备侧 nmcli con up 'P40 Pro'
```

| # | 判据（缺一即未达成，不许写「能起能编」充数） | 读法 |
|---|---|---|
| 1 | 关联后 vdev 重起以 **VHT** 模式启动：`mode 0x0a`(VHT80)/`0x09`/`0x08` + debug 行 `mac vdev start phymode … the BSS has no HE`（`debug_mask=18`） | `ssh <dev> 'journalctl -k -b \| grep -E "vdev start.*mode 0x0[89a]\|the BSS has no HE"'` |
| 2 | `reason 2`(BEACON_MISS) 在关联后 **≥60 s** 不出现；`beacon rx` 单调增 | `iw dev wlan0 link` + `journalctl -k -b \| grep -c 'reason 2'` |
| 3 | DHCP 拿到并保持 ≥60 s（`ping -c 20 <gw>` 丢包 ≤1） | `ip -4 addr show wlan0` |

回归同窗必测：ustcnet 5 GHz HE AP 仍是 `mode 0x1a` 系、tx bitrate HE-MCS（r67 vk202 已预验：344 MBit/s HE-MCS 7、DHCP 正常）。
状态行：**mode 0x0a 判据 = SKIP-需P40窗口**（r66/r67 两轮均无 P40 窗口，热点被他项占用）。
