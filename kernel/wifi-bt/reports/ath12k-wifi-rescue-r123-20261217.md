# r123 lane G — wifi-assoc-scan-rescue systemd 常驻部署 + P40 现态只读复测（2026-12-17）

> 结论：**unit 已落盘并 `enable --now`（active，白名单 `HUAWEI P40 Pro`，ustcnet 常驻跳过自证）**；
> **P40 测试 = BLOCKED**（P40 热点当前未开，平板 2.4/5 GHz 均扫不到 `HUAWEI P40 Pro`；按纪律零写 P40、未反复试错）；
> 白名单回归 ustcnet PASS、vivo SKIP；收尾设备态安全（ustcnet 在线 / scan-refresh active / lock free）。
> 依据派单 `.pi/plans/2026-12-17-r123.md`、`reports/ath12k-vht-p40-20261216.md` §6–§11、`TASKS/HUMAN.md` H23。
> 原始读数：`reports/artifacts/wifi-r123-20261217/*.txt`、宿主 staging `out/wifi-p40-r123-20261217/`。

## §1 执行边界

- 全程经 `scripts/device-lock.sh -w 1800` 串行（初始 `--status` = free，无 r122-F 持锁）；设备写文件走 `scripts/device-ctl put`（自带锁 + 两侧 sha256）。
- **零写 P40**（只用 `adb shell getprop/settings get/dumpsys wifi/dumpsys tethering/ip addr/ip route` 只读）；**vivo 不在线**未接触。
- 未碰内核/槽位/既有脚本/`TASKS/**`/`INDEX.md`；未 commit/push。
- 未打印任何口令明文（PSK 仅比 sha256）。

## §2 设备现态（只读，阶段 ①）

| 项 | 读数 |
|---|---|
| 内核 | `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`（持久 vk212；未重启） |
| uptime | 3334 s |
| wifi-scan-refresh | active / enabled（全程未停） |
| wifi-assoc-scan-rescue | 部署前 `inactive` / `not-found`（无 unit、无脚本、无 confd → 无需备份） |
| wlan0 | `Connected to 30:5f:77:13:2d:e0` / SSID `ustcnet` / freq 5805 / IPv4 `114.214.185.238/20` |
| NetworkManager active | ustcnet:wlan0:activated / tailscale0 / lo / lxcbr0 |
| iw | `iw version 6.17` |
| 宿主 adb | `MDX5T20730009849`（P40，ELS-AN00）在线；**vivo（10AF5J0FHQ0039G）不在线** |

## §3 unit 部署（阶段 ②）— PASS

在设备侧落三件（脚本字节 = 仓库 `scripts/wifi-assoc-scan-rescue.sh`，零改动）：

| 设备路径 | mode | sha256 | 来源 |
|---|---|---|---|
| `/usr/local/sbin/wifi-assoc-scan-rescue.sh` | 755 | `50724b4c…b5a8b840` | 仓库既有脚本（只读拷贝） |
| `/etc/systemd/system/wifi-assoc-scan-rescue.service` | 644 | `a33c7c62…c8366ba0` | `out/wifi-p40-r123-20261217/wifi-assoc-scan-rescue.service` |
| `/etc/conf.d/wifi-assoc-scan-rescue` | 644 | `c4ff730d…8990d14285` | `out/wifi-p40-r123-20261217/wifi-assoc-scan-rescue.confd` |

unit 形状（对齐同机 `wifi-scan-refresh.service` 口径：`Type=simple`、`Restart=always`/`RestartSec=5`、日志 append `/var/log/wifi-assoc-scan-rescue.log`、`EnvironmentFile=-/etc/conf.d/wifi-assoc-scan-rescue`、`WantedBy=multi-user.target`；另加 `ConditionPathExists=` 防脚本缺失）：

```ini
[Unit]
Description=Post-assoc short off-channel rescue for whitelisted SSIDs (WCN7850 beacon-stall fallback)
Requires=dbus.service
After=NetworkManager.service
ConditionPathExists=/usr/local/sbin/wifi-assoc-scan-rescue.sh

[Service]
Type=simple
ExecStart=/usr/local/sbin/wifi-assoc-scan-rescue.sh --loop
EnvironmentFile=-/etc/conf.d/wifi-assoc-scan-rescue
Restart=always
RestartSec=5
StandardOutput=append:/var/log/wifi-assoc-scan-rescue.log
StandardError=append:/var/log/wifi-assoc-scan-rescue.log

[Install]
WantedBy=multi-user.target
```

`/etc/conf.d/wifi-assoc-scan-rescue`：`RESCUE_SSIDS="HUAWEI P40 Pro"`（**白名单唯一待测 SSID**）、`RESCUE_IFACE=wlan0`、`RESCUE_DELAY=0`、`RESCUE_AUTH_WAIT=4`、`RESCUE_FREQ=5180`、`RESCUE_DUR_MS=200`。

启用自证：

```
systemctl daemon-reload && systemctl enable --now wifi-assoc-scan-rescue
is-enabled=enabled  is-active=active  ActiveState=active SubState=running  MainPID=75583
EnvironmentFiles=/etc/conf.d/wifi-assoc-scan-rescue (ignore_errors=yes)
/var/log/wifi-assoc-scan-rescue.log:
  [scan-rescue] start: iface=wlan0 ssids=[HUAWEI P40 Pro] delay=0s
  [scan-rescue] ssid='ustcnet' 不在白名单 — 本关联跳过
```

### 回退命令

```sh
systemctl disable --now wifi-assoc-scan-rescue
rm -f /etc/systemd/system/wifi-assoc-scan-rescue.service \
      /etc/conf.d/wifi-assoc-scan-rescue \
      /usr/local/sbin/wifi-assoc-scan-rescue.sh \
      /var/log/wifi-assoc-scan-rescue.log
systemctl daemon-reload
```

### 遗留（建议，不在本轮写面）

- 设备侧 unit 是手工落盘；`wifi-scan-refresh.service` 的注释表明 systemd unit 由 `packaging/elden-userland/tools/render.py` 从 `services.tsv` 生成。后续若保留本兜底为常驻，应把 `wifi-assoc-scan-rescue` 条目写进 `packaging/elden-userland/services.tsv` + `files/usr/local/sbin/wifi-assoc-scan-rescue.sh` + `files/etc/conf.d/wifi-assoc-scan-rescue`（本轮写面不含 `packaging/**`，未做）。
- 该 unit 是固件问题的**用户态兜底**（根因 = WCN7850 固件需一次真离频→返回调谐才打开已关联 vdev 的 beacon 上送，见 `reports/ath12k-vht-p40-20261216.md` §10）；驱动内修复仍是长期方向。

## §4 P40 5 GHz 热点复测（阶段 ③/④）— **BLOCKED**

只读检查（`reports/artifacts/wifi-r123-20261217/02-p40-readonly.txt`）：

- P40（ELS-AN00）在线：`wifi_on=1`，但 `WifiInfo = DISCONNECTED`（10:03:24 从 us1A58F3BE 断开后未再连）。
- **热点未开**：`ip -4 addr` 无 `ap0` / 无 `192.168.43.x`，只有 `rmnet0`（蜂窝）与 `rndis0 192.168.42.129/24`（USB tethering）；`dumpsys tethering` 无 wifi 项；`settings get global wifi_ap_on` = null。
- 平板 fresh `iw dev wlan0 scan`（2.4+5+6 GHz）：**无任何 HUAWEI/P40 SSID**（现有 ustcnet/eduroam/ustc-guest/iPhone 18 Duo）⇒ 不是「仅 2.4 GHz」而是热点未广播。
- 平板侧 profile 就绪：`HUAWEI P40 Pro`（wpa-psk），PSK sha256 与主机 `~/.config/elden/p40-hotspot.psk` **一致**（未打印明文）。

⇒ 按派单「若 P40 不在线/热点非 5 GHz/未开 ⇒ 如实 BLOCKED 并给用户步骤，不反复试错」：
**未执行** 停 `wifi-scan-refresh`、`nmcli con up "HUAWEI P40 Pro"`、离频日志验证、重连 3 次、≥5 min 长窗口。

### 需用户做的步骤（恢复后下一轮直接跑 ④）

1. 在 P40 上 **关闭 WLAN**（设置→WLAN 关；手机连 5 GHz WLAN 时热点会落 2.4 GHz，见报告 §3）。
2. 设置→移动网络→个人热点→**开启热点**；热点设置里「AP 频段」选 **5 GHz**。
3. 确认热点 SSID 为 `HUAWEI P40 Pro`、密码与平板 NM profile 一致（当前 profile PSK 与主机 `~/.config/elden/p40-hotspot.psk` 的 sha256 已一致，无需改；若手机侧改了密码请告知，勿在仓库写明文）。
4. 告知 agent「P40 5 GHz 热点已开」，并保持 P40 adb 在线（`MDX5T20730009849`）；届时复测：先 `systemctl stop wifi-scan-refresh` 排除混杂 → `nmcli con up "HUAWEI P40 Pro"` → 核对日志 `authorized → 已做纯离频 5180MHz/200ms` → 采 beacon rx / IPv4 / DHCP → 重连 3 次 + ≥5 min → 收尾恢复。

## §5 白名单回归（阶段 ⑤）

| 项 | 读数 | 判定 |
|---|---|---|
| ustcnet 常驻跳过 | unit 日志 `ssid='ustcnet' 不在白名单 — 本关联跳过`；`--once` 输出 `ssid='ustcnet' 不在白名单 — skip` rc=2；`--check` → `allowed=no` | **PASS**（不触发） |
| ustcnet 连接正常 | `Connected to 30:5f:77:13:2d:e0` / SSID ustcnet / 5805 / `114.214.185.238/20` / `ustcnet:wlan0:activated` | **PASS** |
| vivo 热点在场复测（§11.4） | vivo 设备不在 adb、平板 fresh scan 无 vivo SSID | **SKIP** |

## §6 收尾设备态（阶段 ⑥）

- `wifi-assoc-scan-rescue`：**active/enabled**，NRestarts=0，MainPID 75583。
- `wifi-scan-refresh`：**active**（全程未停）。
- `wlan0`：**ustcnet** 在线（5805，`114.214.185.238/20`）。
- `systemctl --failed` = 0；本轮设备侧未产生临时件（`/tmp/scan.txt`、`/tmp/nmcli-up-*.log` 计数 0）。
- `scripts/device-lock.sh --status` = **free**。
- P40：**未做任何写操作**；仍 USB tethering + 蜂窝，热点关（与检查时一致）。
- 读秒间观察：设备无重启（uptime 持续增长），内核未变。

## §7 下一步

1. 用户按 §4 步骤开 P40 5 GHz 热点后，补做 ④（重连 3 次 + ≥5 min 长窗口 + 与长窗口内 `beacon rx` 稳态）。
2. （可选，独立车道）把该 unit/脚本/confd 登记进 `packaging/elden-userland/` 生成链，避免手落 unit 被 render 覆盖。
3. 长期：驱动内「assoc 后一次短离频/信道重调谐」候选（H23 剩余项）。
