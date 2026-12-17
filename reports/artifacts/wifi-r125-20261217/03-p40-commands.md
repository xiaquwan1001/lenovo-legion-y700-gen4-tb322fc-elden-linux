# r125 lane I — P40（ELS-AN00 / MDX5T20730009849）操作命令与读数（口令不落盘）

只经 `adb shell`（shell uid 2000，无 root；`cmd wifi`/`cmd tethering` 被 ROM 拒绝，改用 `svc` + uiautomator UI 路径）。
零刷写、零分区写入、零 root；未触碰 vivo（10AF5J0FHQ0039G）。

## 1. 测试前只读态（reports/artifacts/wifi-r125-20261217/01-p40-baseline.txt 为初查 stdout）

- `getprop ro.product.model` = `ELS-AN00`；`ro.build.display.id` = `ELS-AN00 2.0.0.166(C00E160R6P6)`
- `settings get global wifi_on` = `1`；`dumpsys wifi | grep 'Wi-Fi is'` = `Wi-Fi is enabled`（未连任何 WLAN）
- `settings get global wifi_ap_on` = `null`；`ip -4 addr` 只有 `rndis0 192.168.42.129/24`（USB 共享网络，测试前已开）+ 蜂窝 `rmnet*`；无 `192.168.43.x`
- UI `个人热点` 页：**个人热点 switch=off**；`设备名称 = HUAWEI P40 Pro`；密码显示值 sha256 = `a34730faa1acba15b460c311458179f9e4e324fc5c6a9b0f7bcbc5dd8aa5b959`（与宿主 `~/.config/elden/p40-hotspot.psk` 一致；明文未入仓/日志）
- UI `更多共享设置` 页：**AP 频段 = 2.4 GHz 频段**（原始值）；USB 共享网络 = on；蓝牙共享 off

## 2. 测试操作（开启 5 GHz 热点）

| 步骤 | 命令 / UI 动作 | 读数 |
|---|---|---|
| 解锁 | `adb shell input keyevent 224; adb shell wm dismiss-keyguard` | `isStatusBarKeyguard=false` |
| 关 WLAN | `adb shell svc wifi disable` | `settings get global wifi_on` = `0`；`dumpsys wifi` = `Wi-Fi is disabled` |
| 设 AP 频段 | 设置→移动网络→个人热点→更多共享设置→AP 频段→`5 GHz 频段`（bounds `[119,2216][1114,2375]`） | 页面 summary = `5 GHz 频段` |
| 回个人热点 | 期间绕行：`am start -n com.android.settings/.Settings\$TetherSettingsActivity`（WifiApSettingsActivity 被 ROM 权限拒绝） | — |
| 开热点 | UI `个人热点` switch（bounds `[981,367][1140,526]`）tap | `ip -4 addr` → `wlan0: 192.168.43.1/24`；`wifi_on=0`；`wifi_ap_on` 仍 null（Huawei 自管） |
| 平板扫描 | `iw dev wlan0 scan`（见 02-tablet-scan-p40-5ghz.txt） | `f2:7f:5d:3e:3d:36`，5745 MHz/ch149/VHT80，无 HE |

说明：`cmd wifi` / `cmd tethering` / `am start -a com.android.settings.WIFI_TETHER_SETTINGS` 在本机 ROM 上均返回
`Security exception: Uid 2000 ...`（Huawei 签名权限），故全程用 `svc` + Settings UI（uiautomator dump 定位 bounds）。

## 3. 测后恢复（恢复到测试前态）

| 步骤 | 命令 / UI 动作 | 读数 |
|---|---|---|
| 关热点 | UI `个人热点` switch tap（off） | `ip -4 addr` 无 `192.168.43.x`、无 wlan0 AP |
| 还原 AP 频段 | 更多共享设置→AP 频段→`2.4 GHz 频段` | summary = `2.4 GHz 频段`（= 测试前原始值） |
| 开 WLAN | `adb shell svc wifi enable` | `wifi_on=1`；`dumpsys wifi` = `Wi-Fi is enabled` |
| 清临时件 | `adb shell rm -f /data/local/tmp/ui*.xml` | 已清 |
| 不变项 | rndis0 `192.168.42.129/24`（USB 共享网络）保持 on | 与测试前一致 |

测试前后 P40 差异：无（热点关、WLAN 开、AP 频段 2.4 GHz、USB 共享网络开）。未改 WLAN 密码/设备名称。
