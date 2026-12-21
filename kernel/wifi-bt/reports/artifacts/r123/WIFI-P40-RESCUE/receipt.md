# r123 lane G（WIFI-P40-RESCUE）回执 — 2026-12-17

## 1. 结论

**PARTIAL：unit 部署 PASS / 白名单回归 PASS（ustcnet） / P40 5 GHz 复测 BLOCKED（P40 热点未开）**。
① `wifi-assoc-scan-rescue` systemd unit 已落盘（脚本 `/usr/local/sbin/wifi-assoc-scan-rescue.sh`、unit `/etc/systemd/system/wifi-assoc-scan-rescue.service`、confd `/etc/conf.d/wifi-assoc-scan-rescue`，白名单仅 `HUAWEI P40 Pro`），`daemon-reload` + `enable --now` ⇒ **active/enabled**，日志自证 `ssids=[HUAWEI P40 Pro]` + `ssid='ustcnet' 不在白名单 — 本关联跳过`；回退命令已记录。
② P40 只读现态：在线（`MDX5T20730009849` / ELS-AN00），`wifi_on=1` 但 `DISCONNECTED`；**热点未开**（无 `ap0`、无 `192.168.43.x`、tethering 无 wifi 项；当前是 `rmnet0` + `rndis0 192.168.42.129/24` USB tethering）；平板 fresh `iw dev wlan0 scan` 在 2.4/5/6 GHz **均无 HUAWEI/P40 SSID** ⇒ 如实记 **BLOCKED**，**零写 P40、未反复试错**，给用户开 5 GHz 热点步骤（见报告 §4）。
③ 因 P40 热点不可用，④ 停 `wifi-scan-refresh` + `nmcli con up "HUAWEI P40 Pro"` + 离频日志 + 重连 3 次 + ≥5 min 长窗口 **未执行**。
④ 回归：ustcnet 不在白名单 ⇒ 常驻日志/`--once`（rc=2）/`--check`（`allowed=no`）均不触发，连接正常（5805 / `114.214.185.238/20`）；vivo 设备不在线且扫描无 vivo SSID ⇒ **SKIP**。
⑤ 收尾设备态安全：`wifi-scan-refresh` active、`wifi-assoc-scan-rescue` active、wlan0=ustcnet、`systemctl --failed`=0、device-lock **free**。未碰内核/槽位/P40/vivo 写、未 commit/push。

## 2. 产物路径

- 设备侧（已部署，设备写白名单内）：`/etc/systemd/system/wifi-assoc-scan-rescue.service`（sha256 `a33c7c62…c8366ba0`）、`/etc/conf.d/wifi-assoc-scan-rescue`（`c4ff730d…8990d14285`）、`/usr/local/sbin/wifi-assoc-scan-rescue.sh`（`50724b4c…b5a8b840`，= 仓库脚本零改动）
- 宿主 staging（unit/confd 源）：`out/wifi-p40-r123-20261217/wifi-assoc-scan-rescue.service`、`out/wifi-p40-r123-20261217/wifi-assoc-scan-rescue.confd`
- 报告：`reports/ath12k-wifi-rescue-r123-20261217.md`
- 原始读数：`reports/artifacts/wifi-r123-20261217/{00-adb-devices,01-device-state-initial,02-p40-readonly,03-unit-deploy,04-regression-final}.txt`
- 回执：`reports/artifacts/r123/WIFI-P40-RESCUE/receipt.md`（本件）

## 3. 关键数字

- unit：`is-enabled=enabled` / `is-active=active` / `ActiveState=active SubState=running` / `MainPID=75583` / `NRestarts=0`；`EnvironmentFiles=/etc/conf.d/wifi-assoc-scan-rescue`；`FragmentPath=/etc/systemd/system/wifi-assoc-scan-rescue.service`
- 部署前：unit/脚本/confd 均不存在（`not-found`，无旧件可备份）
- 日志：`[scan-rescue] start: iface=wlan0 ssids=[HUAWEI P40 Pro] delay=0s` · `[scan-rescue] ssid='ustcnet' 不在白名单 — 本关联跳过`
- P40 只读：`wifi_on=1`、`WifiInfo=DISCONNECTED`、`wifi_ap_on=null`、`ip addr` 无 `ap0`/无 `192.168.43.x`、`rndis0 192.168.42.129/24`、`rmnet0 100.175.240.210/32`；平板 fresh scan HUAWEI/P40 命中 0
- 平板 profile：`HUAWEI P40 Pro` wpa-psk；PSK sha256 与主机 `~/.config/elden/p40-hotspot.psk` 一致（`a34730fa…8aa5b959`，明文未打印）
- 回归：`--once` → `ssid='ustcnet' 不在白名单 — skip` rc=2；`--check` → `allowed=no`；ustcnet 5805 / `114.214.185.238/20` / `ustcnet:wlan0:activated`
- 收尾：`wifi-scan-refresh` active（全程未停）、`systemctl --failed`=0、`/tmp/scan.txt`+`/tmp/nmcli-up-*.log` 计数 0、device-lock free
- 边界：P40 只读命令 0 写；vivo 未接触（不在线）；未重启（uptime 单调）；未改内核/槽位

## 4. 复现命令

```bash
cd /home/xuqianhui/y700-elden
timeout -k 5 20 scripts/device-lock.sh --status
timeout -k 5 90 scripts/device-ctl put scripts/wifi-assoc-scan-rescue.sh /usr/local/sbin/wifi-assoc-scan-rescue.sh --mode 755
timeout -k 5 90 scripts/device-ctl put out/wifi-p40-r123-20261217/wifi-assoc-scan-rescue.service /etc/systemd/system/wifi-assoc-scan-rescue.service --mode 644
timeout -k 5 90 scripts/device-ctl put out/wifi-p40-r123-20261217/wifi-assoc-scan-rescue.confd /etc/conf.d/wifi-assoc-scan-rescue --mode 644
timeout -k 5 90 scripts/device-lock.sh -w 1800 bash -c '. scripts/lib-ssh.sh
  S "systemctl daemon-reload && systemctl enable --now wifi-assoc-scan-rescue; systemctl is-active wifi-assoc-scan-rescue; cat /var/log/wifi-assoc-scan-rescue.log" 60'
timeout -k 5 90 scripts/device-lock.sh -w 1800 bash -c '. scripts/lib-ssh.sh
  S "/usr/local/sbin/wifi-assoc-scan-rescue.sh --once; echo rc=\$?; /usr/local/sbin/wifi-assoc-scan-rescue.sh --check" 15'
# 回退：
# timeout -k 5 90 scripts/device-lock.sh -w 1800 bash -c '. scripts/lib-ssh.sh
#   S "systemctl disable --now wifi-assoc-scan-rescue; rm -f /etc/systemd/system/wifi-assoc-scan-rescue.service /etc/conf.d/wifi-assoc-scan-rescue /usr/local/sbin/wifi-assoc-scan-rescue.sh /var/log/wifi-assoc-scan-rescue.log; systemctl daemon-reload" 60'
# P40 5 GHz 测试（待用户开热点后）：
# adb devices -l; adb -s MDX5T20730009849 shell "dumpsys wifi | grep -E 'Wi-Fi is |mWifiInfo'"
# iw dev wlan0 scan | grep -iE 'huawei|P40'  # 先确认 5 GHz 5745/ch149 出现
# systemctl stop wifi-scan-refresh && nmcli con up "HUAWEI P40 Pro"  → 采 beacon rx/IPv4/DHCP + 重连×3 + ≥5 min
# 收尾：systemctl start wifi-scan-refresh && nmcli con up ustcnet
```
