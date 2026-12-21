# 平板整机重启调查 — 2026-12-13 20:00 → 2026-12-14 01:00 CST

> 对象：`root@192.168.7.1`（elden / Lenovo Legion Y700 Gen4），内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g06781135fc2d #5`（构建 `Sat Dec 12 15:06:09 CST 2026`）。
> **时区口径**：设备 `timedatectl` = `Asia/Shanghai (CST, +0800)` ⇒ 下文所有设备时刻**先写 CST、括注 UTC**。
> 该机 **RTC 无电池**（`RTC time: 1970-01-28`、`RTC in local TZ: no`）⇒ 每次开机先有一段「1970/回退时钟」的日志，NTP 到位后跳变（见 §1.0）。**boot 顺序以 boot_id + uptime 为准，不以绝对时间单调为准。**
> 边界：本 lane 全程零设备写、零外发；所有读数只读（ssh/journalctl/cat/dmesg/ls/dd 只读/scp 拉取）。

## §0 一页表

**今晚（本窗口）复位 = 3 次，全部为硬复位；另有 1 次干净重启作为阳性对照。**

| # | 时刻 CST | 时刻 UTC | 类型 | 死前 boot_id | 死前 uptime | 末条日志 | 电源/温度（死前最后一次） | 与宿主侧对齐 |
|---|---|---|---|---|---|---|---|---|
| **E0**（对照） | 2026-12-13 **20:34:23** | 12-13 12:34:23 | **干净**（`Reached target reboot.target` + `systemd-shutdown`） | `f8e4e5c9…` | 6547 s | `Journal stopped` | 84 % / 4192 mV（20:33:40）/ 电池 32.3 ℃ / tmax 41.5 ℃（20:34:04） | 宿主在线；r96 D lane 已于 22:46 前收尾 |
| **E1** | 2026-12-13 **23:35:36 ±5 s**（窗口 23:35:35–45） | 12-13 15:35:36 | **硬复位** | `3a794ed5…` | 10858 s+（3 h 00 m） | 23:35:27.484 `as-client cannot connect…`（无关机序列） | 86 % / 4171 mV / 电池 32.9 ℃ / tmax **42.6 ℃** / load1 0.08 / **灭屏** | 宿主 journal 末条 **23:29:38** ⇒ 宿主已不在线 |
| **E2** | 2026-12-13 **23:57:31 ±5 s**（窗口 23:57:26–36） | 12-13 15:57:31 | **硬复位** | `08d76a1c…` | 1269 s+（21 m 09 s） | 23:57:26.533 同款 as-client 行 | 83 % / 4168 mV / 电池 30.7 ℃ / tmax **37.6 ℃** / load1 0.29 / **灭屏** | 宿主仍不在线 |
| **E3** | 2026-12-14 **00:45:03 ±3 s**（窗口 00:45:00.8–06） | 12-13 16:45:03 | **硬复位** | `210e2542…` | 2784 s+（46 m 24 s） | 00:45:00.816 同款 as-client 行 | 73 % / 4041 mV / 电池 35.1 ℃ / tmax **67.6 ℃** / load1 2.37 / **亮屏** | 宿主仍不在线；宿主 06:00:03 才重新开机 |
| 现役 | 2026-12-14 **00:45:33** 起 | 12-13 16:45:33 | — | `0ce0f586…` | 截至 09:09 **8 h 24 m** | — | 46 % / 充电中 | — |

**一句话结论**：三次都是「用户态还活着、日志写到死前 4–10 s、然后零痕迹熄火」的**硬复位**；E3 的启动器记录已取到（ABL log：`PM: Reset by PSHOLD` + `PM: Reset Type: Hard Reset` + `ddr_init = 1 cold boot` + `VBAT: 4040mV`）。E1/E2 的 ABL 块已被后续启动覆盖（logfs 每次启动重写）。

> **⚠ 2026-12-14 11:19 CST 对照实测后订正（同天，不许据旧句下结论）**：做 T134 ① 上机对照时，一次**计划内的 `systemctl reboot`**（11:19:47 CST，boot `87f95589…`）产出的 ABL 与 E3 **逐字同类**：`PM: Reset by PSHOLD` + `Reset Type: Hard Reset` + `ddr_init = 1 cold boot`（VBAT 4414 mV）。
> ⇒ **`PM: Reset by PSHOLD` 是本机 AP 侧复位的通用标记，不能用来区分「用户态重启 vs 意外复位」**（“不是用户态重启”这句撤销）；仍成立的只有：
> ① 三次都**无关机序列**（powerlog 该 boot_id 无 `CLEAN-STOP`、journal 末条是业务日志）⇒ 「硬复位」仍成立；
> ② `VBAT 4040 mV` 不低 ⇒ 仍可排除 PMIC/电池掉轨（低压类）；
> ③ “长按电源键”当时就由 PON 控制组排除（`reports/abrupt-reset-20261211-2244.md` 记的 `PON by PWR key DEB` 形态），仍成立。
> 现在能区分四类的直接证据 = **PON reason 导出**（T134 ①）：本次干净重启的读数 = `reason1/2/3=0x0 warm_reset=0x0 fault1/2=0x0 rt_sts=0x10 s3_reset=0x0`（第一枚**已知答案的阴性对照样本**）。

**残余不确定**：E3 与 E1/E2 是否同一根因（形态一致、但 ABL 只剩 E3 一块）；以及「为什么会被固件/安全侧复位」——AP 侧日志在任何情况下都答不了。

## §1 逐次时间线（命令原文 + 读数）

### 1.0 时间基线（先钉时钟，否则一切时刻都会错）

```
$ ssh root@192.168.7.1 'timedatectl; grep btime /proc/stat; uptime -p'
  Local time: 一 2026-12-14 08:51:59 CST / Universal time: 00:51:59 UTC
  RTC time: 三 1970-01-28 09:20:30        Time zone: Asia/Shanghai (CST, +0800)
  btime 1797180333                         ⇒ 现役 boot 起点 = 2026-12-14 00:45:33 CST
  up 8:06
```
- `RTC in local TZ: no` + `hwclock -r` = `1970-01-28` ⇒ RTC 不可用于跨越复位的时间对齐。
- 时钟跳变的**直接记录**（不是推测）：boot `-2` 里 tailscaled 打 `rebind-reason=[time-jumped(36m34s)]`（23:37:13）；boot `-1` 里 `[time-jumped(58m50s)]`（23:59:28）。
- 因此 `journalctl --list-boots` 的 FIRST ENTRY 会出现 `2026-11-05 23:40:21`、`23:00:04`、`00:00:11` 这类**假首条**；`--since/--until` 在带跳变的 boot 上会**过滤掉整段**（本 lane 实测：`journalctl -b -2 -k --since "23:50"` 返回空，改用「全量 → grep → tail」才拿到）。
- **boot 起点反推法**：`起点 = 某条 probe 行的墙钟时刻 − 该行 up=`（probe 每 10 s 一行、跨 boot 连续）。

### 1.1 E0 — 20:34:23 干净重启（**阳性对照**，用来证明「干净」这条腿真能读出来）

```
$ journalctl -b -4 -k -o short-precise | tail
  12月 13 20:34:23.235391 elden systemd-shutdown[1]: Syncing filesystems and block devices.
  12月 13 20:34:23.255607 elden systemd-shutdown[1]: Sending SIGTERM to remaining processes…
  12月 13 20:34:23.256012 elden systemd-journald[536]: Received SIGTERM from PID 1 (systemd-shutdow).
$ journalctl -b -4 | tail -6
  … Finished elden-powerlog.service - Record a clean-shutdown marker for post-mortem.
  … Finished systemd-reboot.service - System Reboot.
  … Reached target reboot.target - System Reboot.
```
```
$ grep -c "^CLEAN-STOP" /root/powerlog.txt                      → 115
$ grep -c "f8e4e5c9-19c5-4c91-88c3-d032cfabfc6a" /root/powerlog.txt → 1
$ grep "^CLEAN-STOP" /root/powerlog.txt | tail -1
  CLEAN-STOP 2026-12-13 20:34:23 uptime=6547 boot_id=f8e4e5c9-19c5-4c91-88c3-d032cfabfc6a
```
**判据成立**：`elden-powerlog.service` 是 `class=shutdown`、`Before=shutdown.target` 的 oneshot（`systemctl cat` 原文）；115 条历史 marker 说明「有 CLEAN-STOP ⇒ 判干净」不是空条目。E0 有 marker、且 journal 有关机序列 ⇒ 两腿一致。

### 1.2 marker 缺口 = 三次硬复位（阴性对照 + 一个独立复现的旁证）

```
$ for id in f8e4e5c9… 3a794ed5… 08d76a1c… 210e2542… 0ce0f586…; do grep -c "$id" /root/powerlog.txt; done
  1 / 0 / 0 / 0 / 0          ← E0 有；E1、E2、E3 全 0（现役 boot 尚未关机，0 属正常）
```
**独立旁证（换一条腿）**：journald 在每次「上一启动非正常关闭」时打一行 corrupted 标记。逐 boot 查：
```
boot -4: `File …/system.journal corrupted or uncleanly shut down, renaming and replacing`  ← 18:00 那次异常关机
boot -3: （无此行）                                    ← 因为 E0 是干净重启 ⇒ **阴性对照成立**
boot -2: 有此行（23:00:04 假时刻）                     ← E1 之后
boot -1: 有此行                                       ← E2 之后
boot  0: 有此行（00:00:11 假时刻）                     ← E3 之后
```
两条互相独立的判据（powerlog marker / journald corrupted 标记）对同一组事件给出同一结论，且都在 E0 上给出相反读数。

### 1.3 E1 / E2 / E3 的死亡窗口（10 s 级，来自 probe 采样器）

`/usr/local/sbin/elden-probe.sh`（`elden-probe.service`，只读采样，每 10 s 一行）——找 `up=` 回落：
```
$ awk '…/^up=/…; if(prev && u<prev){print prevline; print $0}' /var/log/elden-probe/probe.log
  2026-12-13 20:34:04 up=6528  … → 2026-12-13 20:34:28 up=31   …   ← E0（干净）
  2026-12-13 23:35:35 up=10858 … → 2026-12-13 23:00:36 up=41   …   ← E1 后（右侧是假时刻）
  2026-12-13 23:57:26 up=1269  … → 2026-12-13 23:00:35 up=41   …   ← E2 后
  2026-12-14 00:44:56 up=2784  … → 2026-12-14 00:00:32 up=31   …   ← E3 后
```
| 事件 | 最后一条「活着的」证据 | 复位后第一个内核活动 | 死亡窗口 |
|---|---|---|---|
| E1 | probe 23:35:35（`awake=0 load1=0.08 tmax=42600`） | boot `-2` 起点 ≈23:36:17（23:37:48 − up=91） | **(23:35:35, 23:35:45)** |
| E2 | probe 23:57:26（`awake=0 load1=0.29 tmax=37600`） | boot `-1` 起点 ≈23:58:32（00:44:16 − up=2744） | **(23:57:26, 23:57:36)** |
| E3 | journal 00:45:00.816 + probe 00:44:56（`awake=1 load1=2.37 tmax=60700`） | boot `0` 起点 **00:45:33**（btime 硬值） | **(00:45:00.8, 00:45:06)** |

- **口径纪律**：journald 默认 ~5 s 缓冲 ⇒ 「末条 journal」比真实死亡时刻最多早 5 s；probe 的 10 s 采样把窗口压到 ≤10 s。**不要用 journal 末条当死亡时刻**。
- E3 的窗口比 E1/E2 更硬：它同时被 btime（00:45:33）钉住了上界。

### 1.4 死前内核侧：静默（无 panic / 无 oops / 无 watchdog）

```
$ cat /proc/sys/kernel/tainted                    → 0（现役 boot）
$ dmesg | grep -iE 'watchdog|wdog'
  [0.225724] watchdog: NMI not fully supported
  [0.225728] watchdog: Hard watchdog permanently disabled      ← Linux 侧无硬狗
$ dmesg | grep -iE 'ramoops|pstore'
  [0.000000] OF: reserved mem: … (4096 KiB) nomap non-reusable ramoops@c2000000
  [0.026636] ramoops: found existing invalid buffer, size 393204, start 887937
  [0.027286] pstore: Registered ramoops as persistent store backend
  [0.027292] ramoops: using 0x400000@0xc2000000, ecc: 0
$ ls -laR /sys/fs/pstore/                        → 空目录（两次失效 boot 后均如此）
$ ls -la /var/lib/systemd/pstore/
  console-ramoops-0  228296 B  11月5日 23:40      ← **只有 11-05 的旧件，今夜未新增**
  pmsg-ramoops-0        666 B  11月5日 23:40
```
- 逐 boot 内核尾（去掉 healthd 心跳后）：E1 前最后内核行是 23:31:53 `novatek…firmware boot-ready asserted`；E2 前是 23:41:19 同族；E3 的内核日志在 00:00:00 之后**整段无输出**。三次都**没有** oops/panic/call trace/thermal trip。
- 逐 boot 查 `out of memory|oom-kill|killed process` = **0 / 0 / 0**（boot -3/-2/-1）。
- 逐 boot 查 `sysrq|reboot -f|poweroff -f|systemctl reboot` = **0 命中**（唯一命中是 tailscaled 的 `magicsock` 假阳性）⇒ **没有任何「主动硬复位」的用户态/内核入口被使用**。
- **注意 ramoops 这个坑**：`found existing invalid buffer, size 393204` 说明 ramoops 区里**有内容但被判为无效**；且 `console-size` 只有 8 KiB（`-debug` 内核 + `ignore_loglevel`，droidloom/Android 日志全灌进 console）⇒ 「pstore 空」**不能**等价于「没有 panic」，只能等价于「没留下可读 panic」。这条是 E1/E2/E3 的**共同观测缺口**，不是结论。

### 1.5 电源/温度/负载（死前最后一次真实读数）

| 事件 | 电量/电压 | 电池温度 | 热区 tmax | load1 | 屏幕 |
|---|---|---|---|---|---|
| E1 | 86 % / 4197 mV（23:34:54 healthd） | 32.9 ℃ | 42.6 ℃ | 0.08 | 灭（23:30:31 起 `awake=0`） |
| E2 | 83 % / 4168 mV（23:56:54） | 30.7 ℃ | 37.6 ℃ | 0.29 | 灭（全程） |
| E3 | 73 % / 4041 mV（00:44:38） | 35.1 ℃ | **67.6 ℃**（00:44:16） | **2.37** | **亮**（全程 `awake=1`） |
- `tmax` 定义 = `max(/sys/class/thermal/thermal_zone*/temp)`（probe 源码 `max_temp()`，毫摄氏度）；该机首个被动 trip = **70 ℃**（`trip_point_2_temp=70000`）、关机 trip = 105 ℃ ⇒ E3 的 67.6 ℃ **未到降频门槛**，更未到关机门槛。
- 阿 BL（bootloader 侧）独立读数：`PM: Loader dbc skipped. VBAT: 4040mV` ⇒ 启动时电池轨健康，**没有低电/UVLO 痕迹**。
- 设备常驻日志活的：`backlight-floor.log`（mtime 09:0x）、`wifi-scan-refresh.log`（09:0x，`interval=170s` 周期扫描）、`lisgd-edge-swipe.log`（00:00）、`dpkg.log`（00:32:38）。**注意**：`backlight-floor.log`/`wifi-scan-refresh.log` 的行内**没有时间戳**（如 `[wifi-scan] wlan0 connected: requested scan (aps before=29, interval=170s)`），因此**无法做分钟级密度对齐**——这一点必须写下来，别用它编时间线。

### 1.6 三次之间与之前到底发生了什么（按证据，不按感觉）

| 时段 | 设备侧 | 宿主侧 |
|---|---|---|
| 20:34:37 → 23:30 | boot `-3` 存活 3 h。**全程 0 条 sudo 命令**（该 boot 内 `COMMAND=` 计数为 0）。22:46:23–22:46:43 `droidloom-66-phase.log` 六行（`boot_id=3a794ed5…`，即升级发生在 boot `-3` 内、`boot_id` 未变 ⇒ 与 r96 D lane 的「无复位」结论一致）。23:31:52 DSI/panel 重初始化（灭屏后）+ 23:31:53 novatek 触控固件重下载。23:30:31 起灭屏。 | 22:00:59 最后一次 git 提交；**宿主 journal 末条 23:29:38** |
| 23:30 → 23:35:35 | 空闲（load1 0.05–0.14）。**23:35:11 设备侧 agent hub 起会话**（`node[222589]: spawn pi --mode rpc --session-id f6c06e58…`）——复位前 16 s。 | 宿主已不在线 |
| 23:36:17 → 23:57:26 | boot `-2`。23:38–23:41 三次 panel 重初始化；23:39:04 `Droidloom SurfaceFlinger bridge disconnected … process died`、`retired destroyed Android task 198`。sudo 记录：23:49:57 五条 `journalctl -b -5..-1 -k`、23:50:35 拷 `android_dropbox/`（含 `system_server_watchdog@1797162088673` = **19:41:28 CST**，早于本窗口，不是本事故）、23:51:40 `dd if=/dev/mem bs=4096 skip=794624`（= 0xC2000000 **ramoops**）与 `skip=530944`（= 0x81A00000 **xbl-dtlog**）、23:56:34 `ls /root`+`find .git`。**23:57:12 又起会话**（`spawn pi … ecc61b53…`）——复位前 14 s。 | 宿主不在线 |
| 23:58:32 → 00:45:00 | boot `-1`。**全程亮屏**。00:19–00:20 设备侧 agent 已在做同一份调查（`journalctl --list-boots`、`tail /root/powerlog.txt`、`journalctl -b -1 -g 'spawn pi --mode rpc'`）。00:30:53/00:31:00/00:31:10 三次 `spawn pi`。**00:32:26 `apt-get install -y libusb-1.0-0-dev … libgmock-dev libicu-dev libssl-dev file`**（dpkg 到 00:32:38）。00:32:34 `printf "TEST …" > /dev/pmsg0`、00:33:51 起 `elden-pmsg-heartbeat.sh`（pmsg 心跳实验）。**00:37:43 起 .NET SDK 10.0.405 首次运行**（`.dotnet/10.0.405.*sentinel` mtime 00:37:43；`.dotnet/TelemetryStorageService/20261213164416…`/`…164431`/`…164433` = **00:44:16/00:44:31/00:44:33**）。00:44:44 `node[1786]: reap 751c6a76… idle 653s` + `exit 143`。 | 宿主不在线 |
| 00:45:33 → 06:00 | boot `0` 稳定运行至今（8 h 24 m）。 | 宿主 06:00:03 才开机 |
- **设备侧 agent 的活动密度**（`node` = `pi-hub-server/bin/pi-hub.mjs serve`，`ps` 原文）在三次复位前都有，但它**不是充分条件**：boot `-1` 里 5 次 `spawn pi` + 3 次 `reap` 只有最后一次之后才复位；`reap` 是 idle 超时（634 s/643 s/653 s）常规事件。**「spawn 后 14–16 s 复位」= 2/2 巧合、不是因果**（boot `-1` 提供 5/5 反例）。

### 1.7 「00:45 是不是第三次」——点名判

任务书里 `journalctl --list-boots` 的 `-1` 结束于 `00:45:00`、`0` 起于 `00:00:11` 看似自相矛盾。三条独立证据判定为**是第三次、且是同一形态**：
1. **btime 硬值**：`grep btime /proc/stat` = `1797180333` = **2026-12-14 00:45:33 CST**（现役 boot 起点，唯一不受日志时钟影响的读数）；`uptime` 8 h 06 m（08:51 时）与之一致。
2. **probe `up=` 回落**：`00:44:56 up=2784` → 下一行 `00:00:32 up=31`；`up` 单调、可跨 boot 计数。
3. **marker + corrupted**：boot `210e2542…` 在 powerlog **0** 条 CLEAN-STOP；boot `0` 启动时 journald 报 `corrupted or uncleanly shut down`。
- `0` 的 FIRST ENTRY `00:00:11` 是**假首条**（NTP 未到时时钟回退 45 m，与 §1.0 同机制），不是「00:00 就起过一次」。

### 1.8 ABL/启动器侧：**E3 的直接证据**（现成只读路径，已取到）

```
$ RDEV=root@192.168.7.1 bash scripts/abl-log.sh -o /tmp/abl-now.txt
  wrote /tmp/abl-now.txt (65536 B)         # 源码：ssh root@… dd if=/dev/sde68  → 只读
$ grep -aiE "PM: Reset by|Reset Type|Hyp version|VBAT|cold boot|Wdog" /tmp/abl-now.txt
  B -    352183 - PM: Reset by PSHOLD
  B -    352183 - PM: Reset Type: Hard Reset
  B -    674202 - PM: Loader dbc skipped. VBAT: 4040mV
  B -    712785 - ddr_init = 1 cold boot
  S -  Secure Boot: On / Hyp version: 1
  HW Wdog Setting from PCD : Enabled
  D -         0 - boot_update_abnormal_reset_status
  D -        91 - boot_smem_store_pon_status
```
**读法（与 12-11 既有结论对齐）**：`PM: Reset by PSHOLD` = PMIC 观察到 **PS_HOLD 被拉低** ⇒ 复位源在 **AP 子系统/固件侧**（TZ / AOP / Gunyah hyp / SoC 复位逻辑），不是 PMIC 自身的故障分支；对照 `reports/abrupt-reset-20261211-2244.md §5.5` 的控制组（用户手动开关机 = `PON by PWR key DEB`）⇒ **可排除「长按电源键」这一类**。同报告已判定：这类 PSHOLD/Hard Reset **不能**区分「异常硬挂」与「软件发起硬复位」（正常刷写重启也是它），但**能排掉供电面**。
- **限制**：logfs 每次启动重写 ⇒ 此处只剩 **E3** 一块。E1/E2 的块已被覆盖（`grep -c "PM: Reset by"` = 1）。

### 1.9 两条「本可以救命」的采集面在窗口内是**盲的**（关键缺口，别误读成阴性）

1. **主机串口 relay**（`/var/log/elden-serial/ttyACM0.log.1`，含 `serial-fanout.sh` 进程在跑）：
```
$ grep -ac "Booting Linux" /var/log/elden-serial/ttyACM0.log.1   → 0
$ wc -l …                                                        → 36936
$ awk 'uptime 回落' …                                            → 仅两处：56544.5→10033.6、27380.6→10016.9
```
最后一条 `up=27380`（= 12-13 **18:44:26**）之后直接跳到 `up=10016`（= 12-14 **03:32**）；**23:35/23:57/00:45 三个窗口内一条串口行都没有**。原因可查：宿主 journal 在 23:29:38 结束、06:00:03 重开（见下），relay 随宿主一起停 ⇒ 串口这份**不能**当作「没有 panic」的证据。
2. **宿主 journal**：`journalctl --list-boots` = `-1 … Sun 2026-12-13 23:29:38` → `0 … Mon 2026-12-14 06:00:03`；窗口内 `--since 23:35 --until 00:00` 只有 1 行（即 "No entries"）。宿主 `uptime -s` = 2026-12-14 06:00:02。宿主侧近 24 h `PM: suspend|Entering sleep|Suspending system|Lid closed` = **0 命中** ⇒ 宿主是「关机/未记录地停掉」，不是一次被记录的挂起。
   **推论（对排名很关键）**：**三次复位期间宿主不在线** ⇒ (a) 没有主机侧动作可以对齐；(b) 主机侧 `USB disconnect` 毫秒级时刻**不可得**（本次无法像 12-11 那样用 USB 断开来钉复位瞬间）。

---

## §2 候选原因排序（每条：支持 / 反证 / 区分性判据）

### 2.1 第一名（当前最可能）：**固件/安全侧（TZ / AOP / Gunyah hyp）主动拉低 PS_HOLD 的硬复位**，且与 AP 侧软件状态无关
- **支持**
  1. E3 的直接记录 = `PM: Reset by PSHOLD` + `Reset Type: Hard Reset` + `ddr_init = 1 cold boot`（ABL log，只读取回）。
  2. AP 侧**零痕迹**三连：无 panic/oops、`tainted=0`、pstore 无新增；`Hard watchdog permanently disabled` ⇒ **Linux 里没有任何能复位整机的路径**。
  3. **用户态在死前 4–10 s 仍健康**（probe 每 10 s 一行、journal 每 4 s 一行都写到了窗口边缘）⇒ 不是「先挂死很久再被复位」。
  4. 12-11 同症状已定性为同族：`reports/abrupt-reset-20261211-2244.md` §1/§5.5（`PSHOLD`+`Hard Reset`、`Hyp version: 1`、`pvmfw_b` 在引导链里、`kodiak.dtsi` 里同款 wdt 节点标注 `Owned by Gunyah hyp`）。
  5. 本次 ABL 还给了 `HW Wdog Setting from PCD : Enabled` ⇒ 固件层硬狗是**开着**的（与 Linux 侧那句 "permanently disabled" 不矛盾：那是 Linux 驱动视角）。
- **反证 / 说不通的地方**
  1. **解释不了「为什么」**：hyp/TZ 侧日志在 guest 侧没有入口；`Reset notification not located, Status:Not Found` 在 12-11 的 10 个块里**全都有**（含用户手动关机），不能当异常标记。
  2. E1/E2 的 ABL 块已被覆盖，**「三次同源」目前是形态一致性推断，不是取证**。
  3. E1/E2 在**灭屏空闲**（load1 0.08/0.29、tmax 42.6/37.6 ℃）时发生，与任何「负载/热」触发都不吻合；若真是 hyp 狗，它咬的时机无法用现有数据解释。
- **区分性判据**：PON reason1/2/3 位族 + `fault1/fault2`（读得到就能把「固件主动复位」与「PMIC 故障分支」分开）；hyp/TZ 侧日志（当前无入口）。

### 2.2 第二名：**PMIC/电池轨瞬态（≈一次极短掉电）**
- **支持**：完全无声、`ddr_init = 1 cold boot`（DRAM 重新初始化，符合掉电后再上电的形态）。
- **反证**：`VBAT: 4040 mV`、电量 73–86 %、无 UVLO/低电告警；**PSHOLD reason 被记下来本身就说明 PMIC 没死**（PMIC 自身掉电时 PON reason 通常是全 0/读不到，见设备侧报告的判据表）；三次都在电池供电充足时发生。
- **区分性判据**：PON `fault1/fault2` 位 + SDAM `reboot-reason` cell；若为轨跌落，`fault*` 会有 UVLO/OVP 类位。

### 2.3 第三名：**AP 挂死 → 固件/PMIC 狗咬**
- **支持**：12-11 先例（AP 硬挂 ~25 s → 26 s 后复位，APSS 零痕迹）。
- **反证（本次很强）**：probe 采样器**在三次死亡前都还在写**（E1 到 23:35:35、E2 到 23:57:26、E3 到 00:44:56），journal 也写到 00:45:00.816 ⇒ 若「挂死」必须先有 ≥10 s 停摆，与数据冲突；除非狗在 T−10 s 内咬（阈值不明）。
- **区分性判据**：`softlockup_panic`/`watchdog_thresh`（12-11 已调成 5）本可留下全 CPU 栈；本次**仍无** ⇒ 要么不是挂死，要么 printk 路径同时死。

### 2.4 第四名：**长按电源键 / pwrkey 误触**
- **反证**：ABL 记录 `PSHOLD` 而非 `PWR key DEB`（12-11 控制组证明两者可分）；E1/E2 时屏灭且 load≈0，无人在操作面（宿主 23:29:38 起不在线，SSH 最后断开 23:28:39）；journal 里**没有**任何 `KEY_POWER`/`pwrkey`/`resin` 输入事件（该机默认不记录输入事件，见下）。
- **缺口**：内核不把输入事件写 journal ⇒ 「有没有人碰电源键」在 AP 侧**永远查不到**，只能靠 PON reason。
- **区分性判据**：PON reason 的 KPDPWR 位（唯一的直接判据）。

### 2.5 第五名：**内核 panic 但现场丢失**
- **支持**：`console-size` 只有 **8 KiB**，`-debug`+`ignore_loglevel` 下 droidloom/Android 日志全灌进 console，panic 前几秒足以冲掉；`panic=15` 会在 15 s 后自动重启，与观测到的 27–42 s 空档量级相容。
- **反证**：ramoops 已注册且 `/sys/fs/pstore` 空、`/var/lib/systemd/pstore/` 无今夜新件；**但**最该留下 panic 尾巴的两条通道（串口 relay / 宿主 journal）在窗口内都是盲的（§1.9）⇒ **这一条不能排掉，只是暂无证据**。
- **区分性判据**：扩 `record-size`/`console-size` 后重放 panic 样本；或修好 console 采集（§4 第 2 条）。

### 2.6 第六名（**已否证**）：**用户态干净重启被误判**
- 否证三连：powerlog 115 条 CLEAN-STOP 的阳性对照（含 E0=20:34:23）+ 三次均 0 条 + journald 的 `corrupted or uncleanly shut down` 标记（E0 之后的 boot `-3` 恰好**没有**这行 ⇒ 阴性对照）+ 三次 boot 的用户态末尾均**无** `systemd-shutdown`/`Reached target … Power-Off|Reboot`。
- 附带否证：`sysrq`/`reboot -f`/`poweroff -f`/`systemctl reboot` 全库 0 命中（唯一的 `reboot.target` 出现在 E0）。

---

## §3 还差什么才能定论

1. **「谁复位」的最后一层**：PON reason 位族（reason1/2/3 + `fault1/fault2` + KPDPWR/ps-hold 位）。这是唯一能把 §2.1 / §2.2 / §2.4 三选一钉死的直接证据；当前内核**不导出**（设备侧报告已列任务 1：在 `pm8941-pwrkey.c` probe 里一次性读完并缓存，**注意 read-to-clear**）。本 lane 不实现，仅引用。
2. **「为什么」**：AP 侧日志结构上答不了（12-11 已钉：能复位整机的那一路不在 Linux 里）。要么拿 hyp/TZ 侧日志面，要么用可控复现缩小范围。
3. **panic 分支的排除**（§2.5 目前排不掉）：需要 (a) ramoops `record-size`/`console-size` 扩容（现 8 KiB，任务 2）；(b) **一条不再断流的 console 采集**——本 lane 已证现有 relay 在窗口内是盲的，这比扩 ramoops 更廉价且当轮就能修。
4. **E1/E2 与 E3 是否同源**：ABL logfs 每次启动重写，E1/E2 的块已丢。要么接受「形态一致」的推断，要么把 logfs 在下一次启动**立即**读出（窗口只有一次开机）。
5. **`ramoops: found existing invalid buffer` 的解释**：需要一次有意的 panic 注入对照（否则「pstore 空」这个观测本身的可信度存疑）。

---

## §4 下一步动作清单（每条：前置 / 判据 / 成本）

| # | 动作 | 前置 | 判据（可执行） | 成本 | 谁做 |
|---|---|---|---|---|---|
| 1 | **每次复位后 60 s 内读 ABL logfs 并落盘**（`RDEV=root@192.168.7.1 bash scripts/abl-log.sh -o out/…/abl-<event>.txt`） | 设备已回到 Linux、logfs 未被下一次启动覆盖 | 文件里 `PM: Reset by` + `Reset Type` 两行存在且与事件对应 | ~1 min，只读 | agent（本轮已验证可行，E3 已取到） |
| 2 | **修好 console 采集不断流**：给 `serial-fanout.sh` 加 `systemd` 单元 + 断线自动重连 + 独立于宿主 journal 的落盘；或改成装置端 `pmsg` 心跳（`/dev/pmsg0`，00:32 已实测可写） | 宿主开机 | 人为制造一次「宿主停机 8 h、装置期间复位 1 次」，事后 console 日志里**有**该时段的 kmsg 行（当前是 0 行 ⇒ 现状必红） | ~1 h + 1 次对照 | agent + 一次用户配合（断电/重启） |
| 3 | **PON reason 导出**（设备侧报告任务 1） | 构建机出 patch（版本串 `g06781135fc2d`） | 四类样本（干净重启 / panic / 长按 / 断电）读数至少 3 类互不相同，且去掉导出项后 gate 必红 | ~80 行 patch + 4 次样本 | 下一 lane（内核侧），**本 lane 不实现** |
| 4 | **ramoops 扩容**（`record-size=0x100000`、`console-size` 8 KiB→64 KiB） | DT 改 + 出镜像 | 注入 `echo c > /proc/sysrq-trigger` 后 `/sys/fs/pstore/dmesg-ramoops-0` 含 `Kernel panic` 且行数显著多于 8 KiB 上限 | DT 改动 + 1 次上机 | 下一 lane |
| 5 | **零写盘复现缩小范围**（单变量：充电插拔/USB-C 角色切换/触控手势/`cell` 启停，各 10 循环 + 静置 2 h 对照） | device-lock；记录每循环 `boot_id` | 某单变量下复位率显著高于对照（≥2 次/10 循环 vs 0） | ~2–3 h 设备时间 | agent（串行、持锁） |
| 6 | **给 `probe.sh` 的 stall 触发加注释/降噪**（本 lane 证明它不可当复位前兆：boot `-3` 存活 3 h 时 66 % 采样「冻结」，boot `-2` 复位却 0 %）＋顺手项：boot `0` 从起来就 `mdss_irq` ≈ **166 次/s**（`00:47→00:59` 涨 119 589，8 h 不变）而 boot `-3` 只有 1–3 次/s ⇒ 现役桌面有常驻无效重绘 | 无 | `mdss-freeze-stat.txt` 的数字不再被误读；停掉该客户端后 `mdss_irq` 增速降到个位数/min | ~40 min | agent（下一轮） |

---

## 证据来源（唯一允许出现设备侧 home 路径的行）

- 设备侧既有整理（**已独立复核，不照抄**，且成文于 00:25 ⇒ **不含 E3**）：`/home/xuqianhui1001/reports/kernel-side-hard-reset-attribution-20261214.md`、`/home/xuqianhui1001/hw-stability/evidence/inbox/2026-12-13-elden-autoreboot/MANIFEST.md`（副本见 `out/reboot-inv-20261214/device-evidence/`）。
- 设备侧原始读数：`/root/powerlog.txt`、`/var/log/elden-probe/probe.log`（+ `snap/`）、`/var/log/dmesg-<boot_id>.txt`、`/home/xuqianhui1001/.dotnet/10.0.405.*`。
- 宿主侧：`journalctl --list-boots`、`git log`、`/var/log/elden-serial/ttyACM0.log.1`。
- 仓库内既有结论：`reports/abrupt-reset-20261211-2244.md`（同症状先例 + ABL PON 读法 + 控制组）、`archive/20261219-reports-old/b5-apss-wdt-static-review-20261126.md`、`scripts/abl-log.sh`、`reports/round-96-summary-20261213.md`、`reports/droidloom-66-land-r96-20261213.md`。
- 本 lane 原始件：`out/reboot-inv-20261214/boots.tsv`、`raw/{list-boots,journal-tail-boots,probe-timeline,mdss-freeze-stat,powerlog-relevant,host-serial-and-journal-gap,abl-log-current-boot}.txt`。
