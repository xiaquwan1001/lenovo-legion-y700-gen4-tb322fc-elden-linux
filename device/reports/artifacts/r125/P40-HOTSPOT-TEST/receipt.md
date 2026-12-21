# 回执 — r125 lane I · P40-HOTSPOT-TEST（2026-12-17）

## 1. 结论

**PASS（P40 5 GHz 热点端到端 + 重连 3/3 + 长窗口 332 s + 白名单回归 + 收尾全绿）**

- 阶段 ①：`device-lock.sh --status`=free → 持锁 `-w 1800` 完成全部平板侧步骤；基线 = Linux 内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`、`wifi-scan-refresh` active、`wifi-assoc-scan-rescue` active/enabled、wlan0 `ustcnet` 5805、P40 `MDX5T20730009849` 在线。
- 阶段 ②：`adb shell svc wifi disable`（`wifi_on=0`）→ UI 设 AP 频段 **5 GHz** → 开热点（SSID `HUAWEI P40 Pro`，密码 sha256 与 `~/.config/elden/p40-hotspot.psk` 一致，未打印明文）⇒ 平板扫描到 `f2:7f:5d:3e:3d:36`、**5745 MHz / ch149 / VHT80 / 无 HE**。
- 阶段 ③：停 `wifi-scan-refresh` 后 `nmcli con up "HUAWEI P40 Pro"` ⇒ `nmcli_rc=0`、rescue 日志 `authorized → 已做纯离频 5180MHz/200ms`、`beacon rx` 33→112、IPv4 `192.168.43.167/24`、`reason 2` 0→0。
- 阶段 ④：重连 **3/3 PASS**；长窗口 **332 s / 33 采样**：drops=0、`beacon rx` 108→3281、`reason2` 0（33/33）、IPv4 稳定、网关 ping 33/33、外部 ping 33/33。
- 阶段 ⑤：恢复 `ustcnet`（`--check allowed=no`、`--once rc=2`「不在白名单 — skip」、unit 日志无 `authorized`）⇒ 白名单跳过 **PASS**；`wifi-scan-refresh` 回 active。
- 阶段 ⑥：平板连回 `ustcnet`（`114.214.185.238/20`）；P40 还原测试前态（热点关 + AP 频段 2.4 GHz + `svc wifi enable` → `wifi_on=1`）；清 P40 `/data/local/tmp/ui*.xml`；lock free。
- 零越界：未刷写/未改 P40 分区、未写 vivo、口令明文未入仓/日志、未 commit/push、`git diff --cached` 空、写面仅白名单内。

## 2. 产物路径

| 类 | 路径 |
|---|---|
| 报告 | `reports/ath12k-p40-hotspot-test-r125-20261217.md` |
| 平板测试原始日志 | `reports/artifacts/wifi-r125-20261217/tablet-test.log`、`long-window.log`（33 行）、`reconnects-summary.txt`、`attempt{1,2,3}-nmcli-up.txt`、`ustcnet-up.txt` |
| P40 / 扫描 / 收尾读数 | `reports/artifacts/wifi-r125-20261217/{01-p40-baseline.txt,02-tablet-scan-p40-5ghz.txt,03-p40-commands.md,04-final-state.txt}` |
| 首跑（解析器 bug）原始保留 | `reports/artifacts/wifi-r125-20261217/run1/` |
| 宿主驱动脚本 | `out/p40-hotspot-test-r125-20261217/run-tablet-test.sh` |
| 本回执 | `reports/artifacts/r125/P40-HOTSPOT-TEST/receipt.md` |

## 3. 关键数字

- 平板内核未变：`7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`；uptime 2:17→2:52（未重启）。
- P40 扫描：freq `5745.0`、ch `149`、VHT caps `0x0381f1b1`、VHT op width `1 (80 MHz)` center1 `155`、无 HE/EHT、signal −48 dBm、RSN PSK CCMP。
- 单次救援：attempt1 `nmcli_rc=0`、beacon rx `33→112`（+79）、IPv4 `192.168.43.167/24`、reason2 +0；attempt2 `41→121`（+80）；attempt3 `21→100`（+79）；三次日志均有 `bssid=f2:7f:5d:3e:3d:36 authorized → 已做纯离频 5180MHz/200ms`。
- 长窗口：332 s、33 采样、drops **0**、ping_gw **33/33**、ping_net **33/33**、reason2_bad **0**、ip_bad **0**、beacon rx `108→3281`（Δ+3173 ≈ 9.6/s）。
- 白名单回归：`--check` → `ssid=ustcnet allowed=no`；`--once` rc=**2**；恢复后新 unit 日志无 `authorized`；ustcnet 5805 / `114.214.185.238/20`。
- 收尾：`wifi-scan-refresh` active；`wifi-assoc-scan-rescue` active/enabled；`systemctl --failed`=0；`device-lock --status`=free；平板 `/tmp` 无 r125 临时件；P40 `wifi_on=1`、无 `192.168.43.x`、AP 频段 2.4 GHz。
- 写面自证：白名单写面逐文件核对无口令明文（仅 sha256；口令明文零落盘）；`git diff --cached --name-only` = 0。

## 4. 复现命令

```bash
cd /home/xuqianhui/y700-elden

# 0) 锁状态（应 free）
scripts/device-lock.sh --status

# 1) P40 操作（需先解锁；UI 路径见 reports/artifacts/wifi-r125-20261217/03-p40-commands.md）
timeout -k 5 20 adb shell 'input keyevent 224; wm dismiss-keyguard'
timeout -k 5 20 adb shell 'svc wifi disable; settings get global wifi_on'   # 期望 0
# UI：设置→移动网络→个人热点→更多共享设置→AP 频段→5 GHz；返回个人热点页 tap switch 开启
timeout -k 5 20 adb shell 'ip -4 addr show wlan0 | grep 192.168.43'         # 期望 192.168.43.1/24

# 2) 平板扫描确认 5 GHz（见 02-tablet-scan-p40-5ghz.txt）
timeout -k 10 120 scripts/device-lock.sh -w 1800 bash -c 'ssh root@192.168.7.1 "iw dev wlan0 scan" | grep -A60 "SSID: HUAWEI P40 Pro"'

# 3) 全流程（停 scan-refresh → 单次救援 → 重连 x3 → 330 s 长窗口 → 恢复 ustcnet+白名单回归）
timeout -k 10 900 scripts/device-lock.sh -w 1800 bash out/p40-hotspot-test-r125-20261217/run-tablet-test.sh; echo EXIT=$?

# 4) P40 恢复测试前态（见 03-p40-commands.md §3）
# UI：个人热点 switch off；更多共享设置→AP 频段→2.4 GHz
timeout -k 5 20 adb shell 'svc wifi enable; settings get global wifi_on; rm -f /data/local/tmp/ui*.xml'

# 5) 收尾核对
timeout -k 10 60 scripts/device-lock.sh -w 1800 bash -c 'ssh root@192.168.7.1 "systemctl is-active wifi-scan-refresh wifi-assoc-scan-rescue; iw dev wlan0 link | grep -E \"^Connected to|SSID:|freq:\""'
scripts/device-lock.sh --status
```
