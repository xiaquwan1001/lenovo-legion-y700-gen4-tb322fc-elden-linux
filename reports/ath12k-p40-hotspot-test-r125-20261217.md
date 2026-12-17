# r125 lane I — P40 5 GHz 热点端到端长窗口验证（wifi-assoc-scan-rescue）— PASS

> 结论：**P40 5 GHz 热点（5745/ch149/VHT80、无 HE）恢复后，systemd 兜底 `wifi-assoc-scan-rescue` 端到端验证全部 PASS**：
> 单次救援 PASS、重连 **3/3 PASS**、长窗口 **332 s / 33 采样零掉线、零 `reason 2`、beacon rx 108→3281、网关与外部 ping 33/33**、
> `ustcnet` 白名单跳过回归 PASS；收尾平板连回 `ustcnet`（5805，`114.214.185.238/20`）、`wifi-scan-refresh` active、
> P40 恢复到测试前态（热点关、WLAN 开、AP 频段还原 2.4 GHz）、lock free。
> 依据 `.pi/plans/2026-12-17-r125.md` lane I、`reports/ath12k-wifi-rescue-r123-20261217.md` §4、`reports/ath12k-vht-p40-20261216.md` §6–§10。
> 原始读数：`reports/artifacts/wifi-r125-20261217/*`（首轮解析器 bug 原始日志保留在 `run1/`，见 §9）。

## §1 执行边界

- 全程经 `scripts/device-lock.sh -w 1800`（先 `--status`=free；平板侧全部步骤在同一把锁内完成）。
- 外命令均 `timeout -k`；平板侧只走 ssh 只读 + `nmcli`/`systemctl`/`iw`，未装/未改设备侧任何文件，未产生设备临时件。
- P40 只经 `adb shell`（shell uid 2000，无 root）：`svc wifi` + Settings UI（uiautomator dump 定位）；**零刷写、零分区写入、零 `cmd wifi` root 需求**；未触碰 vivo（不在线）。
- 口令明文未入仓/日志（只核 sha256：P40 UI 显示值 `a34730fa…5b959` = 宿主 `~/.config/elden/p40-hotspot.psk` = 平板 NM profile 既有值）。
- 未碰内核/槽位/既有脚本/`TASKS/**`/`INDEX.md`/并发 peer；未 commit/push；`git diff --cached` 为空。

## §2 基线（阶段 ①，只读）

| 项 | 读数 |
|---|---|
| 平板内核 | `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`（未重启） |
| `wifi-scan-refresh` | active |
| `wifi-assoc-scan-rescue` | active / enabled（`/etc/conf.d` 白名单 `HUAWEI P40 Pro`，5180MHz/200ms） |
| wlan0 | `Connected to 30:5f:77:13:2d:e0` / `ustcnet` / 5805 MHz / `114.214.185.238/20` |
| P40 adb | `MDX5T20730009849`（ELS-AN00）在线；vivo 不在线 |
| P40 态 | `wifi_on=1`、无 WLAN 连接、**热点关**、`wifi_ap_on=null`、无 `192.168.43.x`、`rndis0 192.168.42.129/24`（USB 共享网络开）、AP 频段 = 2.4 GHz |

原始：`reports/artifacts/wifi-r125-20261217/01-p40-baseline.txt`。

## §3 P40 热点操作（阶段 ②）— PASS

`cmd wifi` / `cmd tethering` / `am start -a com.android.settings.WIFI_TETHER_SETTINGS` 在本机 ROM 上被拒
（`SecurityException: Uid 2000 …`），改走 `svc` + UI：

1. `adb shell svc wifi disable` → `wifi_on=0`、`Wi-Fi is disabled`（**先关 WLAN**，否则热点落 2.4 GHz）。
2. UI：设置→移动网络→个人热点→更多共享设置→**AP 频段 = 5 GHz 频段**。
3. UI：个人热点页核对 `设备名称 = HUAWEI P40 Pro`、密码 sha256 = 宿主 psk（一致，未打印明文）；**开启个人热点**。
4. 读数：P40 `wlan0: 192.168.43.1/24`、`wifi_on=0`；平板 fresh `iw dev wlan0 scan` 扫到：

| 字段 | 读数 |
|---|---|
| SSID / BSSID | `HUAWEI P40 Pro` / `f2:7f:5d:3e:3d:36`（随机本地管理地址，每次起热点可变） |
| freq / channel | **5745.0 MHz / primary 149**（DS ch149） |
| 能力 | HT caps `0x1ef`；VHT caps `0x0381f1b1`；**VHT operation width 1 (80 MHz) / center1 155** |
| HE / EHT | **无 HE capabilities / EHT IE**（块内不存在） |
| RSN / 其他 | PSK CCMP；beacon 100 TU、DTIM 2；signal −48 dBm |

原始：`reports/artifacts/wifi-r125-20261217/02-tablet-scan-p40-5ghz.txt`、`03-p40-commands.md`。

## §4 单次救援 + 重连 3 次（阶段 ③/④）— **PASS 3/3**

前置：`systemctl stop wifi-scan-refresh`（`inactive`）排除 170 s 周期扫描混杂。每次均核：
rescue 日志新行含 `authorized → 已做纯离频 5180MHz/200ms`、`nmcli_rc=0`、IPv4 `192.168.43.x/24`、
`link` = `Connected to f2:7f:5d:3e:3d:36` / `SSID: HUAWEI P40 Pro` / `5745.0`、`dmesg reason 2` 增量 0、`beacon rx` 在 +2 s→+10 s 窗内增长。

| 轮次 | nmcli_rc | beacon rx（+2s → +10s） | IPv4 | reason2 | rescue 日志新行 | 判定 |
|---|---|---|---|---|---|---|
| attempt1（ustcnet → P40） | 0 | 33 → 112（Δ+79） | 192.168.43.167/24 | 0→0 | `bssid=f2:7f:5d:3e:3d:36 authorized → 已做纯离频 5180MHz/200ms` | **PASS** |
| attempt2（down→up） | 0 | 41 → 121（Δ+80） | 192.168.43.167/24 | 0→0 | 同上 | **PASS** |
| attempt3（down→up） | 0 | 21 → 100（Δ+79） | 192.168.43.167/24 | 0→0 | 同上 | **PASS** |

- 每次重连：`nmcli con down "HUAWEI P40 Pro"`（link 空）→ 3 s → `nmcli con up "HUAWEI P40 Pro"`（rc=0）。
- attempt1 的 `before beacon_rx=4842` 是 ustcnet 站点的计数，切到 P40 后 station dump 重置，故判据用关联后 +2 s/+10 s 窗。
- 说明：run1（驱动脚本解析器未修前的首跑）里 attempt2 曾出现一条 `authorized 未就绪 (4s) — 放弃` 后紧接成功触发（该行仍留在设备日志 tail 里）；
  最终跑（14:41–14:48，见 §9）三轮均一次命中，`new_rescue_log` 各只有一条成功行，无「未就绪」重试。

原始：`reports/artifacts/wifi-r125-20261217/tablet-test.log`、`reconnects-summary.txt`、`attempt{1,2,3}-nmcli-up.txt`。

## §5 长窗口 ≥5 min（阶段 ④）— **PASS**

- 窗口：**332 s**（`long-window.log` 行首 `t=1..321`，每 10 s 采样，**33 采样**），期间 `wifi-scan-refresh` 保持 `inactive`。
- 判据与读数：

| 项 | 读数 / 判定 |
|---|---|
| 链路 | 33/33 采样 `Connected to f2:7f:5d:3e:3d:36` + `SSID: HUAWEI P40 Pro` + `freq 5745.0`；**drops=0** |
| `beacon rx` | 108 → 3281（Δ **+3173**，≈ 9.6/s；逐 10 s 采样增量 32 个区间：32/32 > 0，范围 +56（t=291→301）~ +100，典型 +90~100） |
| IPv4 | 33/33 采样 `192.168.43.167/24`（ip_bad=0） |
| `dmesg reason 2` | 0 → 0（33/33 采样 `reason2=0`，reason2_bad=0） |
| 网关 ping（`192.168.43.1`） | **33/33 up** |
| 外部 ping（`223.5.5.5`，经 P40 蜂窝共享） | **33/33 up**（记录边界：依赖 P40 蜂窝数据，非外网可达性验收） |

原始：`reports/artifacts/wifi-r125-20261217/long-window.log`（33 行逐样本）、`tablet-test.log`。

## §6 `ustcnet` 白名单跳过回归（阶段 ⑤）— **PASS**

- `nmcli con up ustcnet` rc=0（5805 MHz，`114.214.185.238/20`）；`systemctl start wifi-scan-refresh` → **active**。
- `/usr/local/sbin/wifi-assoc-scan-rescue.sh --check` → `iface=wlan0 bssid=30:5f:77:13:2d:e0 ssid=ustcnet allowed=no`（rc=0）。
- `--once` → `[scan-rescue] ssid='ustcnet' 不在白名单 — skip`，**rc=2**。
- 恢复后新增 unit 日志只有 `ssid='ustcnet' 不在白名单 — 本关联跳过`（**无 `authorized` / 无离频触发**）。
- 结论：白名单机制正常，非白名单 AP 不触发。

原始：`reports/artifacts/wifi-r125-20261217/tablet-test.log`（`[whitelist-regression]` 段）。

## §7 收尾态（阶段 ⑥）

- 平板：`wifi-scan-refresh` **active**；`wifi-assoc-scan-rescue` **active/enabled**；wlan0 连回 **ustcnet**（5805，`114.214.185.238/20`）；
  `systemctl --failed`=0；`/tmp` 无 r125/scan/nmcli-up 临时件；`scripts/device-lock.sh --status` = **free**。
- P40 恢复到测试前态（命令与读数见 `03-p40-commands.md` §3）：
  - UI 个人热点 switch → **off**（`ip -4 addr` 无 `192.168.43.x` / 无 AP 接口）；
  - UI 更多共享设置 → AP 频段 → **2.4 GHz 频段**（还原测试前原值）；
  - `adb shell svc wifi enable` → `wifi_on=1`、`Wi-Fi is enabled`；
  - `rndis0 192.168.42.129/24`（USB 共享网络）保持 on（测试前已开）；
  - `adb shell rm -f /data/local/tmp/ui*.xml` 清临时件。
- 差异核对：测试前后 P40 态一致（热点关 / WLAN 开 / AP 频段 2.4 GHz / USB 共享网络开）；未改设备名称或密码。

原始：`reports/artifacts/wifi-r125-20261217/04-final-state.txt`。

## §8 零越界自证

- 未刷写/未改 P40 分区（全程无 fastboot/EDL/root/文件系统写入；仅 `svc` + Settings UI + 临时 UI dump 清理）。
- 未写 vivo（设备不在 adb；未调用任何 vivo 序列号）。
- 口令明文未入仓/日志（仅比 sha256；写面逐文件核对无口令明文）。
- 写面仅：`out/p40-hotspot-test-r125-20261217/**`、`reports/artifacts/wifi-r125-20261217/**`、本报告、`reports/artifacts/r125/P40-HOTSPOT-TEST/receipt.md`。
- 未 commit/push；`git diff --cached --name-only` 计数 0。

## §9 诚实记录：run1 驱动解析器 bug（非链路失败）

首跑（14:25–14:32，日志保留在 `reports/artifacts/wifi-r125-20261217/run1/`）实际链路/救援全部正常，
但宿主驱动脚本 `run-tablet-test.sh` 有两处解析 bug，导致脚本自判 FAIL：

1. `link_sum()` 只打印 BSSID/`SSID=HUAWEI`（空格截断），verdict 里 `grep 'Connected to'` 永不命中；
2. attempt1 把 ustcnet 站点的 `beacon rx`（79154）与切网后 P40 站点计数（102）相减，得负增量。

修正后（`link_sum()` 输出完整 `Connected to … SSID: HUAWEI P40 Pro`；`beacon rx` 增量改用关联后 +2 s→+10 s 窗；长窗口判据按逐样本 `link=`/`ping_gw=`/`ping_net=`/`reason2=`/`ipv4=` 匹字段）
于 14:41–14:48 重跑，得当前顶层 `tablet-test.log` / `long-window.log` / `reconnects-summary.txt` 全 PASS。
**权威读数 = 顶层文件（14:41–14:48 最终跑）**；`run1/` 为 14:25–14:32 首跑原始件，保留未删改，仅作 bug 取证。

## §10 遗留/风险

1. 用户态兜底仍依赖 `auth 后 ≤ ~6.4 s` 的触发窗口；run1 观察到一次「快速 down/up 时首次 `authorized 未就绪 (4s)`」后由后续关联救回。
   若后续要上长期常驻，可评估该竞态（`RESCUE_AUTH_WAIT`/重试策略）；本轮未改设备侧脚本/unit（写面不含）。
2. `packaging/elden-userland/` 纳入该 unit 由 lane J 负责；本轮未碰。
3. 长窗口外网 ping 依赖 P40 蜂窝共享，仅作参考读数；核心判据为网关 ping + beacon rx + 无 reason 2 + 无掉线。
