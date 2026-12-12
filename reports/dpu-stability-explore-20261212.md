# DPU 卡死 / 整机重启 —— 只读探索与取证件现状（2026-12-12 12:1x–12:2x CST）

> 设备：TB322FC / elden（HA2EXB0E），**恒在 Linux**，`ssh root@192.168.7.1`（USB-NCM）。
> 本次**全程只读**：零设备写、零 cmdline 改动、零 fastboot/重启/刷写/装包；adb 侧其它 serial（`10AF5J0FHQ0039G` / `MDX5T20730009849` = 他人机）**未触碰**。
> 设备动作全程持 `scripts/device-lock.sh`（`--status` 开工时 = `free (/tmp/elden-device-root_192_168_7_1.lock)`），命令逐条 `timeout -k 5 30`。
> 上游：`reports/dpu-hang-evidence-20261212.md`（证据包 `out/dpu-hang-20261212/`，17 文件 / 334,985 B）；`.pi/memory/failures-kernel-display.md`「2026-12-12」条。
> 探测原始输出落在主机 `/tmp/dpu-probe/{01,02,…,75}-*.log`（脚本 `/tmp/dpu-probe-p1..p5.sh`，随本文末「复现命令」逐条可重跑）。
> **收尾复查（12:25:39）**：`journalctl --list-boots -n 1` 仍是 boot `0 / 81a8c65c301e46688523aae43ed843ef`，`/proc/uptime` = **11387.43 s**，`dmesg | grep -c '[dpu error]'` = **0** ⇒ 本文从采集到收尾（~1 h 20 m）**同一 boot、无新增 dpu error**。

---

## 0. 一页数字结论

| # | 事实 | 数字 |
|---|---|---|
| 1 | **设备自证据采集以来没有重启过**：boot 0 的 boot_id 仍是 `81a8c65c301e46688523aae43ed843ef`（与 11:21 那次采集**同一个 boot**） | up 从 7267.5 s → **10767.8 s**（≈ 3 h 06 m），`uname -v` 仍 `#4 SMP PREEMPT Fri Dec 11 10:05:35 CST 2026` |
| 2 | 当前显示栈**完全下电**：`card0-DSI-1/dpms=Off`、`enabled=disabled`、`bl_power=4`；genpd `gfx=off-0 mdss_gdsc=off-0 mdss_int2_gdsc=off-0` | 10 s 采样窗内 `msm_mdss`/`dsi_isr`/`dp_display_isr` 增量 = **0 / 0 / 0**（6058 / 43 / 0 → 6058 / 43 / 0） |
| 3 | 当前 boot 内核侧 **0 条 `[dpu error]`**、0 条 `vblank timeout`；dmesg 关键词计数 `dpu=12 mdss=5 dsi=24 vblank=0 iommu=55 panel=6` | 12 条 dpu 全是 probe/bind 良性行；5 条 mdss = cmdline 1 + `disp_cc_mdss_*: orphan reparent failed: -110` ×4 |
| 4 | 取证件**全部为空档**：`/sys/fs/pstore/` = **0 条**；`/var/lib/systemd/pstore/` 只有 **2 个文件**，且唯一 console 记录内容是 **boot -1 的干净重启**（`grep 指纹 = 0`） | console-ramoops-0 = 88,828 B（ecc=0 ⇒ **内容已是乱码**）、pmsg-ramoops-0 = 513 B |
| 5 | 历史窗口从 8 个 boot 扩到 **9 个**（新增 boot **-8**，`-n 9` 才看得到）；突然中断 = **5 / 8**（原口径）/ **5 / 9**（含 -8，-8 是干净重启） | -8：12-11 10:02:41→10:06:22，存活 **191.1 s**，4 条 PID-1 关机行（干净） |
| 6 | 5 次突然中断的**复位间隔**（末条 wall − 末条 monotonic 反推，复核原表 5/5 全对） | **14.41 / 43.83 / 39.58 / 51.41 / 33.75 s**（原文 14–52 s ✔） |
| 7 | 8 个 boot 的结束方式、dpu error 行、`vblank timeout`、`commit -110`、`pll_lockfail`、pid1 关机行 **与 `summary.tsv` 逐格一致**（0 处偏差） | 见 §4 表 |
| 8 | **5 次突然中断全部发生在同一个内核 `#4 g06781135fc2d` 上**；另外两个内核各只跑过 1 次且都是干净重启 | -8 = `#3 g9dbafbc01466`（干净）、-1 = `#2 g6200ea2b7b49`（干净）、-7…-2 + 0 = `#4 g06781135fc2d` |
| 9 | **复位时电量都在 90–100 %、`STATUS=Charging/Full`**（不是掉电/UVLO）：-6 截断前最后采样 cap=70 → 下一行 cap=100 Full；-5 截断前 cap=100 Full；-4 截断前 cap=92 Charging | `/var/lib/elden/suspend-resource.tsv` 971 行、跨 boot 连续 |
| 10 | 原报告 §3 的「实验 1 加 `hardlockup_panic=1`」在本内核**无效**：`CONFIG_HARDLOCKUP_DETECTOR is not set`；而 `softlockup_panic` **已是 1**、`watchdog_thresh` 已是 **5**（提 10 反而变钝）、`sysrq` 已是 **1** | `/proc/config.gz` + `sysctl` 实测，见 §3.4 |

**一句话**：现在**不需要重启也能继续取证，但已经没什么可取了** —— 这个 boot 干净、显示栈已下电、崩溃转储一个都没有；要把「整机卡住后自己起来」这条钉死，必须加**新的观测器**（磁盘心跳 / DRM devcoredump / PMIC PON 复位原因），而这些都要写设备或放行读 spmi（本文只列方案，未执行）。

---

## 1. 事实 1：当前 boot 身份

命令：`ssh root@192.168.7.1 'uname -a; uname -v; uptime; cat /proc/uptime'`（探测 `01-boot`）

```
Linux elden 7.4.0-rc6-debug-vk189-suspend-g06781135fc2d #4 SMP PREEMPT Fri Dec 11 10:05:35 CST 2026 aarch64 GNU/Linux
== uname -v
#4 SMP PREEMPT Fri Dec 11 10:05:35 CST 2026
== uptime
 12:15:18 up  2:59,  2 users,  load average: 0.08, 0.07, 0.07
== /proc/uptime
10767.84 84379.48
```

命令：`journalctl --list-boots -n 9 --no-pager`（`02-bootlist`）

```
IDX BOOT ID                          FIRST ENTRY                 LAST ENTRY
 -8 1a9b34565ba3423fbc97edfec265a95a Fri 2026-12-11 10:02:41 CST Fri 2026-12-11 10:06:22 CST
 -7 ff6ec3b62ded4e05951bcad35b38a9dc Thu 2026-11-05 23:40:21 CST Fri 2026-12-11 10:08:32 CST
 -6 d5e3eb7bd32446f88ec97115a61fca82 Thu 2026-11-05 23:40:21 CST Fri 2026-12-11 22:44:47 CST
 -5 4585b543ff934a499062705b39ad4cd8 Thu 2026-11-05 23:40:21 CST Sat 2026-12-12 00:15:11 CST
 -4 6d43100e6e474af9af07e35d5fa977e8 Thu 2026-11-05 23:40:21 CST Sat 2026-12-12 00:56:00 CST
 -3 7d61ed1ff6e04670bf537d2ad9c0c13b Sat 2026-12-12 00:00:11 CST Sat 2026-12-12 01:30:56 CST
 -2 cf63846a1da34a5398b398ebd58518d1 Thu 2026-11-05 23:40:21 CST Sat 2026-12-12 09:08:20 CST
 -1 41ab7f7d9ee0415794bfc455fdb10bd1 Sat 2026-12-12 09:08:18 CST Sat 2026-12-12 09:15:36 CST
  0 81a8c65c301e46688523aae43ed843ef Sat 2026-12-12 09:15:35 CST Sat 2026-12-12 12:15:19 CST
```

**当前 boot 末条（wall / monotonic）**：`03-current-boot-tail` / `04-current-boot-last-uptime`

```
[10768.172170] elden sshd-session[191931]: pam_unix(sshd:session): session opened for user root(uid=0) by root(uid=0)
...
12月 12 12:15:19 elden sshd-session[191931]: pam_unix ... session opened for user root(uid=0)
```
（末条 = 我自己这条 ssh 的 session 行；说明 journal 写入实时正常。稍后复查时 up 已到 **10889.76 s**。）

**要点**
- boot 0 = `81a8c65c…` **与证据报告采集时（11:21 CST，up 7267.5 s）是同一个 boot** ⇒ 证据包采集之后设备**没有重启**，本次观测是同一个 boot 的后续 ~1 h。
- `-n 9` 多出一个 **boot -8**（12-11 10:02:41 → 10:06:22，**干净 reboot**，kernel `#3 g9dbafbc01466`）。原报告用 `-n 8`，窗口刚好从 -7 起 ⇒ 不是错，是**窗口边界**；本报告把它补上。
- 5 个 boot 首条日志仍是陈旧常量 `1793893221` = **2026-11-05 23:40:21**（-7/-6/-5/-4/-2），与原报告「5/8」完全一致，**boot 起点只用 monotonic 反推**这条口径继续有效。

---

## 2. 事实 2：当前显示 / DPU 健康

### 2.1 dmesg 关键词计数（`10-dmesg-counts`）
```
dpu=12  mdss=5  dsi=24  vblank=0  iommu=55  panel=6
```
- `dpu=12` 全是良性 probe/bind：`msm_dpu ae01000.display-controller: bound ae94000.dsi (ops dsi_ops)`、`bound af54000.displayport-controller`、`bound 3d00000.gpu`、`dpu hardware revision:0xc0000000`、`fb0: msmdrmfb frame buffer device` …（`70-dmesg-kw-lines`）
- `mdss=5` = cmdline 1 + `disp_cc_mdss_{pclk0,pclk1,byte0,byte1}_clk_src: orphan reparent failed: -110` **×4**（＋同点 `DSI PLL(0) lock failed, status=0x00000000` ×4）。**当前健康 boot 同样 4+4**，与原报告「无区分度」结论一致。
- `vblank=0`、`[dpu error]` **= 0**（`11-dmesg-dpuerr`）。

### 2.2 `/proc/interrupts`（`12-interrupts` / `54-irq-rate`，两次相隔 10 s）
```
 187:       6058  0 … msm_mdss       0 Edge  msm
 219:         43  0 … msm_mdss       4 Edge  dsi_isr
 220:          0  0 … msm_mdss       5 Edge  dsi_isr
 222:          0  0 … msm_mdss      12 Edge  dp_display_isr
```
10 s 内 **4 个计数器全为 0 增量**（t0=1797049140.86，t1=1797049150.87）⇒ 当前屏已熄、DPU/DSI 无任何活动（与 `dpms=Off`、`gfx/mdss_gdsc=off-0` 一致）。
对比证据包采样时 `msm_mdss=4964 / dsi_isr=41`：3.5 ks 内只涨 **1094 / 2** ⇒ 空闲态 IRQ 速率 ~0.3 s⁻¹，**不能用「IRQ 计数在涨」当活着判据**（要用增量与心跳联动，见 §5 E2）。

### 2.3 `/sys/kernel/debug/dri/*/` 可读项（`13-dri-debugfs` / `71-dri-subdirs`）
`/sys/kernel/debug/dri/` 有 `0`、`128`、`ae01000.display-controller`、`client-1..9`、`bridges`；`name` = `msm dev=ae01000.display-controller unique=ae01000.display-controller`（client-* 无 `name`）。
`/sys/kernel/debug/dri/0/` 可读清单（root 全部可读）：
```
clients  crtc-0/{state,status,crc}  crtc-1  crtc-2  debug  devfreq
disable_err_irq  DP-1  DSI-1/{output_bpc,vrr_range,force,edid_override,panel/}
encoder-0/{status,bridges}  encoder-1  encoder-2  fb  framebuffer  gem  gem_names
gpu  hangcheck_period_ms=250  hangrd  internal_clients  kms  mm  name  rd
shrink  stall_reenable_time_us  state  Writeback-1
```
- `/sys/kernel/debug/dri/0/kms` = **246,786 B 的 DPU 状态快照（devcoredump 格式）**：头 `--- kernel: 7.4.0-rc6-debug-vk189-suspend-g06781135fc2d / module: msm / dpu devcoredump / time: 1797049226.339818192`，随后是 `dsi0_ctrl` 寄存器 dump。**读它按需生成**（time 就是读取时刻），不是历史快照。
- `/sys/kernel/debug/dri/0/hangcheck_period_ms = 250`（GPU hangcheck 周期）。
- ⚠️ **`/sys/class/devcoredump/` 只有 `disabled` 一项，无 `devcdN`，`/dev/devcd*` 不存在，dmesg 无 `devcoredump` 行** ⇒ **DRM devcoredump 当前是关的**，DPU 楔死时不会自动落 dump。这是一条现成的、零成本的可开启取证点（设备写，见 §5 E1）。

### 2.4 card 状态 / 背光 / genpd（`14-card-status`、`15-backlight`、`72-genpd`）
```
card0-DP-1/status=disconnected   card0-DP-1/dpms=On        card0-DP-1/enabled=disabled
card0-DSI-1/status=connected     card0-DSI-1/dpms=Off      card0-DSI-1/enabled=disabled
card0-Writeback-1/status=unknown card0-Writeback-1/dpms=On card0-Writeback-1/enabled=disabled
drm version = drm 1.1.0 20060810
aw99706-backlight: brightness=1024 max=4095 bl_power=4 actual_brightness=1024
genpd: gfx=off-0  mdss_gdsc=off-0  mdss_int2_gdsc=off-0  mmcx=on  mx=on  cx=on  lcx=off-0
gfx idle_states: S0  11085704 ms  usage=1
```
- `connected` 但 `enabled=disabled` + `dpms=Off` = **屏已熄（不是 Q28 假阳性那种「connected 但管线 hang」）**；`bl_power=4` 是背光关。这与失败面记忆里「`card0-DSI-1/status` 是假阳性」的口径不冲突：**这里要同时看 dpms/enabled/genpd，不能只看 status**。
- 会话活着：`phoc(1832)/phosh(2007)/greetd/phosh-osk-stevia`，load 0.09（`55-session-procs`）。

---

## 3. 事实 3：取证件现状（pstore / cmdline / 串口）

### 3.1 pstore 与 ramoops
命令：`ls -la /sys/fs/pstore/`、`dmesg | grep -iE 'ramoops|pstore'`、`cat /proc/consoles`（`20-pstore` / `22-ramoops` / `51-pstore-ramoops`）
```
== pstore count
0                       # /sys/fs/pstore/ 空（总计 0，仅 . 和 ..）
== ramoops
[    0.000000] OF: reserved mem: 0x00000000c2000000..0x00000000c23fffff (4096 KiB) nomap non-reusable ramoops@c2000000
[    0.027407] printk: legacy console [ramoops-1] enabled
[    0.028051] pstore: Registered ramoops as persistent store backend
[    0.028056] ramoops: using 0x400000@0xc2000000, ecc: 0      # ★ ecc=0
== console list
tty0                 -WU (EC  p  )    4:7
ttyGS0               -W- (E   p  )  507:0
ramoops-1            -W- (E   p a)
```
- **ramoops 已注册**（4 MiB @ `0xc2000000`，`pstore` 后端，`console [ramoops-1] enabled`），**但 `ecc: 0`**。
- ⚠️ **cmdline 里没有 `console=ramoops`**（`21-cmdline` 逐字）——console 是驱动注册并作为次级 console 启用的（`printk: legacy console [ramoops-1] enabled`）。原报告 MANIFEST 写的「ramoops 已用 `console=ramoops` 注册」是**机制写错**（结论不受影响）。

**★ 新发现（原报告漏项）：`/var/lib/systemd/pstore/` 有归档，但里面**不是**崩溃转储**
（`systemctl status systemd-pstore` + `ls -laR /var/lib/systemd/pstore`）：
```
-rw------- 1 root root 88828 11月  5日 23:40 console-ramoops-0
-rw------- 1 root root  513 11月  5日 23:40 pmsg-ramoops-0
```
- `console-ramoops-0` 内容头部 = `Linux version 7.4.0-rc6-debug-vk189-suspend-g6200ea2b7b49 … Sat Dec 12 09:05:21`，尾部 = `[ 405.960659] systemd-shutdown[1]: Sending SIGKILL … Rebooting.` ⇒ **这是 boot -1（405.9 s，我们 09:08 `fastboot boot` 回归那次）的干净重启 console**，不是崩溃。
- 指纹计数：`grep -cE 'Kernel panic|Call trace|BUG:|Oops|soft lockup|hard lockup|watchdog|Unable to handle' console-ramoops-0` = **0**。
- ⚠️ **该文件内容已大范围乱码**（例：`S 0,000000UX " D0] Linqh fersimn 7.4.0…`），与 `ecc: 0` 一致 ⇒ **即使将来真抓到 panic dump，也可能读不出来**。
- ⚠️ **文件 mtime 不可用来定日期**：两份都写 `11月 5日 23:40`（= 陈旧 boot 时钟常量），真实归属只能靠内容里的内核版本串/uptime 判。
- 机制：`systemd-pstore.service` 每次开机把 `/sys/fs/pstore/*` **归档后删除**（boot 0 于 09:15:35 执行，`status=exited`）⇒ 「现在 pstore 空」只能证明**最近一次开机后没留下记录**，不能单独证明历史上没有 panic（详见 §5 的取证陷阱）。

### 3.2 cmdline 与运行时看门狗参数（`21-cmdline` / `23-sysctl` / `50-config`）
```
cmdline: console=ttyGS0,115200 console=tty0 loglevel=8 ignore_loglevel printk.devkmsg=on panic=15
         clk_ignore_unused pd_ignore_unused arm-smmu.disable_bypass=0 elden_root=LABEL=linux
         androidboot.slot_suffix=_b … msm_drm.dsi_display0=qcom,mdss_dsi_elden_nt36523_csot_3k_dsc_vid: …
         silent_boot.mode=nonsilent
kernel.panic=15           kernel.panic_on_oops=1
kernel.softlockup_panic=1 kernel.watchdog_thresh=5      kernel.watchdog=1      kernel.sysrq=1
kernel.hardlockup_panic=<不存在该 sysctl>
kernel.hung_task_timeout_secs=<不存在该 sysctl>
```
```
CONFIG_HARDLOCKUP_DETECTOR   = # is not set     ★ 硬锁检测没编进内核
CONFIG_SOFTLOCKUP_DETECTOR   = y
CONFIG_BOOTPARAM_SOFTLOCKUP_PANIC = 0           （但运行时 sysctl 覆盖成 1）
CONFIG_DETECT_HUNG_TASK      = # is not set     ★ 无 hung task 检测
CONFIG_MAGIC_SYSRQ = y   CONFIG_PSTORE = y   CONFIG_PSTORE_RAM = y   CONFIG_PSTORE_CONSOLE = y
CONFIG_DRM_MSM = y       CONFIG_USB_CONFIGFS_SERIAL = y
```
**结论**：cmdline 里**没有** `hardlockup_panic` / `softlockup_panic` / `watchdog_thresh` / `sysrq_always_enabled`，但运行时等效能力比原报告以为的**强**：`softlockup_panic` **已经 = 1**、`watchdog_thresh=5`、`sysrq=1`、`panic_on_oops=1`、`panic=15`。
⇒ 一个 CPU 软锁死本应 panic 并留 ramoops；**5 次截断 0 条软锁死行**，说明「连软锁检测都跑不到」或者「复位在内核之外」——后者与原报告一致，但现在这条推理的前提（≈本应有指纹）被 §3.2 的实测强化了。

### 3.3 串口通道现状（设备侧 `24-tty`，主机侧 p5）
设备侧：
```
/dev/ttyACM0: 不存在（设备侧没有 ACM，只有 gadget 串口）
crw------- 1 root tty     507, 0 12月12日 09:17 /dev/ttyGS0
crw-rw---- 1 root dialout 507, 1 12月12日 09:15 /dev/ttyGS1
/sys/class/udc/ = a600000.usb     state = configured
```
主机侧：
```
crw-rw-rw- 1 root dialout 166, 0 Dec 12 09:16 /dev/ttyACM0     # ★ mtime 09:16 = boot 0 之后重新枚举过
crw-rw-rw- 1 root dialout 166, 1 Dec 12 09:16 /dev/ttyACM1
elden-serial-logger.service: active (running) since 2026-12-12 06:00:09, 6h
  └─ scripts/serial-fanout.sh /dev/ttyACM0 /var/log/elden-serial/ttyACM0.log   +  cat /dev/ttyACM0
```
`/var/log/elden-serial/` 三个文件实测（`p5`，**原报告 §5 数字全部复核为真**）：

| 文件 | 行数 | `Linux version` | `Booting Linux` | wall 时间戳行 | panic/lockup/WARNING 行 |
|---|---|---|---|---|---|
| `ttyACM0.log`（现役，mtime 11:56:55） | **556**（原报告 553，+3 来自本轮探测） | 0 | 0 | **0** | **0** |
| `ttyACM0.log.1`（06:48 轮转） | 1367 | 0 | 0 | **0** | **0** |
| `ttyACM0.log.2.gz`（12-11 10:16 轮转） | 59268 | 0 | 0 | **0** | **0** |

**`scripts/serial-logger.sh` 需要什么物理前提（并已被退役）**
1. **物理**：主机↔平板 USB 线保持连接（平板的 gadget 串口 `ttyGS0` 通过 USB 复合设备暴露为主机 `/dev/ttyACM0`）；设备侧 `console=ttyGS0,115200` 已配。**s2idle 下 USB gadget 会断电**，节点消失、重连后 uptime 复位 —— 这正是三份日志里出现「末行 uptime 比首行小」的原因。
2. **但 `scripts/serial-logger.sh` 已退役（`RETIRED-for-forensics`，PITFALLS #622）**：`cat $PORT &` 的重连循环在本机 open/close 狂抖，日志里只有 opened/closed、真数据 0 行；另有孤儿 `cat` 占口。**取证真源 = `scripts/serial-tap.py`（一次 open 长期持有）；现役 daemon = `scripts/serial-fanout.sh`（systemd）**。
3. **现役产物不能当「复位目击器」**：三份日志 **0 个启动头 + 0 个 wall 时间戳**，只有 monotonic `[uptime]`，跨 boot 后 uptime 复位 ⇒ 行间不可比、无法判定「何时被复位」。要它能用，至少得 (a) 保留启动头、(b) 每行打 wall 时间、(c) 轮转边界可判。

### 3.4 PMIC / 电池侧（只读，`73-hwmon-thermal-names`）
```
qcom-battmgr-bat: STATUS=Charging HEALTH=Good VOLTAGE_NOW=4353000 CAPACITY=96 TEMP=305 STATE_OF_HEALTH=52
thermal_zone54 type=qcom-battmgr-bat temp=30500     # 30.5 ℃
rtc0 = rtc-pm8xxx c400000.spmi:pmic@0:rtc@6100  date=1970-01-26 time=12:43:54  since_epoch=2205834  hctosys=1
```
- `rtc0 since_epoch` 从证据包的 **2,202,451** 涨到 **2,205,834**（+3,383 s ≈ 56 min，与 uptime 增量同量级）⇒ **RTC 计数未归零、PMIC 未掉电**，原报告「warm reset 而非整颗掉电」的旁证继续成立。
- `rtc0` 读数仍是 **1970-01-26**（时钟没写回去）⇒ boot 早期 wall clock 不可信，口径不变。

---

## 4. 事实 4：历史 9 个 boot 的结束方式复核（全部用 monotonic 反推）

命令：`/tmp/dpu-probe-p2.sh <n>`（每 boot 一次 ssh：`first/last short-unix` + `first/last short-monotonic` + `journalctl -k -b n` 计数 + `journalctl -b n -t systemd -t systemd-shutdown -t systemd-journald` 关机标记）。**没有用一次全量 journal 扫描**（boot -6 全量 = 2,265,541 行 / **21.6 s**，会撞 30 s 超时；`-k` 只 2,776 行 / 0.05 s）。

| boot | kernel | 反推起点 | 止 | 末 monotonic | 结束方式 | dpuerr | vblank | commit-110 | pll_fail | pid1 关机行 | 到下一 boot |
|---|---|---|---|---|---|---|---|---|---|---|---|
| -8 | `#3 g9dbafbc01466` | 12-11 10:02:41 | 10:06:22 | 191.12 | 干净 reboot（4 行 PID-1 / 6 条 shutdown.target） | 0 | 0 | 0 | 4 | 4 | 28.0 s |
| -7 | `#4 g06781135fc2d` | 12-11 10:06:50 | 10:08:32 | 102.72 | **突然中断** | 0 | 0 | 0 | 4 | 0 | **14.41 s** |
| -6 | `#4` | 12-11 10:08:47 | 22:44:47 | 45360.60 | **突然中断** | 8 | 4 | 4 | 4 | 0 | **43.83 s** |
| -5 | `#4` | 12-11 22:45:31 | 12-12 00:15:11 | 5379.47 | **突然中断** | 12 | 6 | 6 | 4 | 0 | **39.58 s** |
| -4 | `#4` | 12-12 00:15:50 | 00:56:00 | 2409.58 | **突然中断** | 8 | 4 | 4 | 4 | 0 | **51.41 s** |
| -3 | `#4` | 12-12 00:56:51 | 01:30:56 | 2044.52 | **突然中断** | 0 | 0 | 0 | 4 | 0 | **33.75 s** |
| -2 | `#4` | 12-12 01:31:29 | 09:08:20 | 27410.65 | 干净（预期，被我们关掉） | 4 | 2 | 2 | 4 | 4 | 30.26 s |
| -1 | `#2 g6200ea2b7b49` | 12-12 09:08:50 | 09:15:36 | 405.91 | 干净（预期，09:08 `fastboot boot` 回归） | 0 | 0 | 0 | 4 | 4 | −1.74 s※ |
| 0 | `#4` | 12-12 09:15:35 | 存活（本轮 12:15 仍在） | 10889.76 | 存活 | 0 | 0 | 0 | 4 | 0 | — |

※ -1 末条 wall 09:15:36 / boot 0 首条 09:15:35 = 1.7 s 「负间隔」，是 wall clock 抖动，不是异常。

**逐项核对（对原 `summary.tsv`）**
- 结束方式：`-7/-6/-5/-4/-3` 各 **0** 条 PID-1 关机行（判据 `systemd[1]: Shutting down|systemd-shutdown[1]|Journal stopped`），`-2/-1` 各 **4** 条 ✔ **8/8 一致**。
- `dpuerr = vblank_to × 2`（每条 timeout 必跟一条 `wait for commit done returned -110`）：-6 = 8/4、-5 = 12/6、-4 = 8/4、-2 = 4/2 ✔ **0 处偏差**。
- `pll_fail = 4`、`panel init … failed = 0`、`ctl reset failure = 0`、`command DMA timeout = 0`：**每个 boot 都一样** ✔（即原报告的「不是 Q28 坏发指纹」成立）。
- 真看门狗/崩溃指纹（`soft/hard lockup|rcu stall|BUG:|Oops|Kernel panic|Call trace|Unable to handle`）：**9/9 boot 全 0** ✔。
- 复位间隔 14.41 / 43.83 / 39.58 / 51.41 / 33.75 s ✔（原文「14–52 s」）。
- ⚠️ **关机判据的坑仍然成立**：`Reached target shutdown.target`（`-t systemd` 口径）在 boot -6 有 **261** 条、-5 有 **23** 条，发信者全是 per-user `systemd[NNNNN]`；真关机的三个 boot 该计数分别只有 -8=**6**、-2=**3**、-1=**3**。**只能数 `systemd[1]`。**

### 4.1 截断瞬间的现场（`34-last-30-before-truncation` + spam 过滤版）
- **boot -6（末 5 s 有一次「点亮」）**：
```
[45355.300914] elden elden-unblank[436797]: elden-unblank: watch 533 fired -> 已点亮，无需动作
[45358.970764] elden NetworkManager[1212]: audit: op="connection-add-activate" pid=436228 uid=1001 result="fail" reason="Not authorized to control networking."
[45359.630557] elden NetworkManager[1212]: audit: op="connection-activate" uuid="a9aa90cb…" name="P40 Pro" pid=436228 …
[45360.302098] elden NetworkManager[1212]: audit: op="connection-activate" …        ← 45360.60 后无任何行
```
  `elden-unblank` 是**我们自己的工具**（`tools/elden-unblank.service` → 设备 `/usr/local/bin/elden-unblank`，4088 B），按用户活动点屏。boot -6 死前 5 s 它刚「watch 533 fired」。
- **boot -5**：死前最后 15 行是 `mihomo` + `firefox-bin` 的 DNS 解析失败刷屏（`api.accounts.firefox.com:443 error: dns resolve failed`），无 DRM/DPU 行；最后的 dpu error 在 uptime 4998（**死前 381 s**）。
- **boot -4**：死前是 `node[12550] pi --mode rpc` 会话增删 + `droidloom-applications` + `elden-resource-sample.service` 正常跑；无异常行。
- **boot -3**：死前 `sudo[x] xuqianhui1001 … COMMAND=/usr/bin/ln -sfn …/android-dev/sdk`（Median 项目）+ `wpa_supplicant: wlan0: Reject scan trigger since one is already pending`。
- ⇒ **5 次截断的最后一屏都是普通用户态/网络活动，没有任何内核异常前导**；唯一可复述的时间关联是 -6 的「死前 5 s 有一次 unblank」。

### 4.2 旁证：设备侧跨 boot 采样文件（**独立于 journal 的第二证据源**）
`/var/lib/elden/suspend-resource.tsv`（`elden-resource-sample.timer` 每 30 min 一行，**971 行**，含 `ts / up / cap / status / bat_temp / uA / uV / uts`）：
```
1796993586  up=38659  load=1.59  cap=54  Discharging  btemp=259  uA=-181000  uV=3910000
1796995403  up=40476  load=0.17  cap=54  Charging     btemp=305  uA=124000   uV=3926000
1796999036  up=44109  load=0.14  cap=70  Charging     btemp=413  uA=9329000  uV=4310000   ← boot -6 最后一个样本（22:23:56）
1797000933  up=602    load=0.11  cap=100 Full         btemp=371  uA=-19000   uV=4418000   ← boot -5 第一个样本
…
1797006354  up=604    load=1.10  cap=92  Discharging  btemp=357  uA=-3554000 uV=4239000   ← boot -4 唯一样本（00:25:54）
1797010892  up=602    load=0.03  cap=100 Full         btemp=353  uA=0         uV=4421000   ← boot -2 第一个样本
```
- 该文件里 `up` 由大变小 = 重启，全文件共 **13 次**（本地 awk 复核）。**电池不是死因**：-5 前容量 100 % `Full`、-4 前 92 % `Charging`、-2 前 100 %；电池温度 25.9–41.3 ℃，无过温/过放。
- 该采样**只在 boot 内每 30 min** 落一行 ⇒ 对 34–51 s 的复位间隔无分辨率（boot -3/-4 各自都没赶上一次采样）。**这正好说明为什么需要 §5 的 10 s 心跳。**

---

## 5. 事实 5：现在能不能不重启继续取证？

**能，而且不需要重启也不会打断任何东西；但当前 boot 的可采信息已接近枯竭**：
- ✅ 可继续（零风险）：journal 全量历史（3.1 G，`/var/log/journal/63060d15…`）、`/var/lib/elden/suspend-resource.tsv`、`/var/lib/systemd/pstore/`、`/sys/kernel/debug/dri/0/{kms,state,clients}` 按需快照、`/proc/interrupts` 采样。
- ❌ 已无可取：`/sys/fs/pstore/` 空；唯一归档记录是 boot -1 的干净重启；本 boot `[dpu error]=0` 且显示栈已下电（IRQ 增量 0）。
- ⛔ 真正的瓶颈不是「要不要重启」，而是**没有观测器**：5 次截断发生在「用户态最后一行 → 14–52 s 后新 boot」之间，**本机现有仪器一条都没记录到那个窗口**（ssh 随整机死、串口日志无时间戳无启动头、pstore 无 dump、硬锁检测未编入内核）。

### 5.1 取证陷阱（先记下来，否则下一轮还会假阴性）
1. **pstore 空 ≠ 没 panic**：`systemd-pstore.service` 每次开机归档并**删除** `/sys/fs/pstore/*`；要看历史必须查 `/var/lib/systemd/pstore/`，且**不能靠 mtime**（mtime = 陈旧 boot 时钟常量 `11-05 23:40`），只能读内容里的版本串。
2. **ramoops `ecc: 0`**：现有归档 88 KB 已乱码。要指望它当崩溃转储，得先解决可读性（换 record_size / 加 ECC / 或改用 pmsg 定向写）。
3. **正则 `iommu.*fault` 是假阳性制造机**：`iommu: Default domain type: Translated` 会被匹配——因为 **`Default` 里含 `fault`**。我首轮计数得 `smmu_fault=2/boot`，逐行核实后**全部是这条误报**，真 iommu/SMMU fault = **0**（与原报告一致）。以后用 `Unhandled context fault|arm-smmu.*: *Unhandled` 这类显式串。
4. **`Reached target shutdown.target` 不是关机判据**（boot -6 有 261 条 per-user 噪声）。
5. **`card0-DSI-1=connected` 不是活着判据**（当前 boot connected 但 dpms=Off/enabled=disabled）。
6. **一次全量 `journalctl -b N` ≈ 21.6 s**，9 个 boot 串行会撞 30 s 超时；用 `-k` / `-t <ident>` 收窄，或按 boot 拆 ssh。

### 5.2 「下一次上机」最小实验清单（每步单变量；未执行）

| # | 单变量 | 判据（可测） | 谁做 | 职责归属 |
|---|---|---|---|---|
| **E0** | 修「复位目击器」：`scripts/serial-fanout.sh` 每行加 wall 时间戳 + 启动头不被轮转掉（或直接用 `scripts/serial-tap.py` 常驻） | 一次干净 `reboot` 后日志里出现 `Linux version` **1 条** + wall 时间戳列**非 0**；跨 boot 能判边界 | agent（**主机侧**，不碰设备） | 本项目职责 |
| **E1** | 打开 DRM devcoredump：`echo 0 > /sys/class/devcoredump/disabled`（当前=`disabled`、无 `/dev/devcd*`） | 下一次 DPU 楔死后 `/sys/class/devcoredump/devcdN` 出现，且能读到 `dpu devcoredump` 的 dsi0_ctrl/clk 寄存器面 | agent（**设备写 1 次 sysfs**，需放行） | 本项目职责 |
| **E2** | **10 s 磁盘心跳**（最高优先）：新加 systemd timer，把 `ts / uptime / msm_mdss+dsi_isr 计数 / dmesg 中 [dpu error] 计数 / dpms / genpd gfx` 追加到 `/var/lib/elden/hang-heartbeat.tsv`（复用现有 `suspend-resource-sample.sh` 模式，30 min → 10 s） | 挂死时**最后一行 ts** = 最后存活时刻（误差 ≤10 s）；且能回答「msm_mdss IRQ 先停还是整机先死」= 原报告实验 2 的问题，但**不依赖 ssh 活着** | agent（设备写：装 timer+脚本） | 本项目职责 |
| **E3** | 复现条件控制：每次 wedge 前 60 s 内是否有 **blank/unblank** 事件（已观察到 -6 死前 5 s `elden-unblank: watch 533 fired`） | 5/5 wedge 前 ≤60 s 有 blank/unblank ⇒ 亮/熄屏路径为嫌疑；0/5 ⇒ 排除 | 由 E2 日志自动带上 | 本项目职责 |
| **E4** | PMIC PON 复位原因只读（`spmi` 读 `PON_PON_REASON*` 寄存器） | 5 次截断逐一对到 `KPDPWR / RESIN / UVLO / WDOG / KYPDPWR` 之一；若全 `WDOG` ⇒ 硬件看门狗复位（与本内核「Hard watchdog permanently disabled」冲突则另有源） | agent（**只读 spmi**，需父会话/用户放行 root 寄存器读） | 本项目职责（读法需先定，不写） |
| **E5** | 人的物理记录：挂死/自动重启瞬间记一次钟表时间（手机拍屏或手表） | 与 E2 最后心跳差 ≤60 s 即对齐成功；若人观察到「没自己起来、是我按了电源」则直接推翻「14–52 s 自起」 | **用户**（物理动作） | 需人配合 |
| **E6** | 硬件串口保底（仅在 E0/E1/E2 都失败时）：确认 `/dev/ttyACM0` 全程不掉（s2idle 会掉） | 一整夜 **0 次** `serial closed`/`opened`；且能抓到 `Linux version` | 用户插线保线 + agent 判读 | 本项目职责（条件：人保线） |

**明确不要做（会白花一轮）**：
- ❌ cmdline 加 `hardlockup_panic=1` —— `CONFIG_HARDLOCKUP_DETECTOR` **没编**，参数无效。
- ❌ cmdline 加 `watchdog_thresh=10` —— 现在已是 **5**，改 10 只会**更晚**发现软锁。
- ❌ cmdline 加 `sysrq_always_enabled` —— `kernel.sysrq` **已 = 1**，且整机僵死时 sysrq 也跑不到。
- ❌ 指望 `-2` 的「同签名仍活 7 h 37 m」当免疫证明 —— `-2` 只出现 2 条 vblank，且它最后被我们干净关掉，样本 n=1。

---

## 6. 事实 6：与 `reports/dpu-hang-evidence-20261212.md` 的数字核对

**逐格复核结果：§1 表格 8 行 × 9 列、§2 判据、§4 缺口表，除下列 6 条外全部一致。**

| # | 原文位置 | 原文说法 | 实测 | 性质 |
|---|---|---|---|---|
| 1 | MANIFEST §已做判据 3 / §1 | 「`watchdog: Hard watchdog permanently disabled`（**×2/boot**）」 | 该行 **1 条/boot**（9/9）；同 boot 另有 1 条 `watchdog: NMI not fully supported` —— 原文大概率把两条并计 | **表述偏差**（结论不变） |
| 2 | §1 / MANIFEST §6 | 「ramoops 已由 **`console=ramoops`** 注册」 | cmdline **无** `console=ramoops`；`/proc/consoles` = `ramoops-1 … (E p a)`，来自驱动注册的次级 console | **机制写错**（结论不变） |
| 3 | §3 实验 1 | 「cmdline 加 `hardlockup_panic=1 softlockup_panic=1 watchdog_thresh=10 sysrq_always_enabled`」 | `CONFIG_HARDLOCKUP_DETECTOR` 未编（参数无效）；`softlockup_panic` 已 =1；`watchdog_thresh` 已 =5（改 10 是**退步**）；`sysrq` 已 =1 | **方案失效**，必须改（见 §5.2） |
| 4 | §4 缺口表 | 「崩溃转储（ramoops/pstore）**无**」 | 结论正确，但**漏了 `/var/lib/systemd/pstore/`**：有 2 份归档，内容是 boot -1 的干净重启（指纹 0）、且已乱码（`ecc: 0`）、mtime 不可信 | **遗漏**（不影响结论，影响下一轮取证） |
| 5 | §5 父会话追加 | 「`scripts/serial-logger.sh` 接 ttyACM0 需先修现有 service」 | 该脚本**已被标记 RETIRED-for-forensics**（PITFALLS #622）；现役 daemon 是 `scripts/serial-fanout.sh`，取证真源是 `scripts/serial-tap.py` | **方案过期** |
| 6 | §1 表格范围 | 8 个 boot（`-n 8`） | `-n 9` 多出 **boot -8**（12-11 10:02:41→10:06:22，191.1 s，**干净 reboot**，kernel `#3`）；「突然中断」口径变为 **5/9** | **窗口边界**（非错） |

**同时复核为「原文正确」的关键数字**（防止下一轮被翻案）：
- 5 次突然中断 + 复位间隔 14.41/43.83/39.58/51.41/33.75 s ✔
- `-6` 4 次 vblank / `-5` 6 次 / `-4` 4 次 / `-2` 2 次，每条跟一条 `-110` ✔
- 9/9 boot 真看门狗/崩溃指纹 **0** ✔
- `DSI PLL(0) lock failed` ×4 + `orphan reparent failed: -110` ×4 **每个 boot 都有**（含健康 boot）✔
- 5 个 boot 首条日志 = 陈旧常量 `2026-11-05 23:40:21`（`1793893221`）✔
- 串口三份日志行数 553/1367/59268（现役已 +3 = 556）、`Linux version` 0、启动标记 0、wall 时间戳 0 ✔
- 当前 boot IRQ 4964→**6058**、dsi_isr 41→**43**，boot_id 未变（**证据采集后未重启**）✔

---

## 7. 复现命令（只读，逐条；均 `timeout -k 5 30`）

```bash
# 0) 设备锁 + 在线确认
scripts/device-lock.sh --status
scripts/device-ctl who

# 1) boot 身份
ssh root@192.168.7.1 'uname -a; uname -v; uptime; cat /proc/uptime'
ssh root@192.168.7.1 'journalctl --list-boots -n 9 --no-pager'
ssh root@192.168.7.1 'journalctl -b 0 -o short-monotonic --no-pager | tail -5'

# 2) 显示/DPU 健康
ssh root@192.168.7.1 'for k in dpu mdss dsi vblank iommu panel; do printf "%s=%s\n" "$k" "$(dmesg | grep -icE "$k")"; done'
ssh root@192.168.7.1 'dmesg | grep -c "\[dpu error\]"; grep -E "msm_mdss|dsi_isr|dp_display_isr" /proc/interrupts'
ssh root@192.168.7.1 'grep -E "msm_mdss|dsi_isr|dp_display_isr" /proc/interrupts; sleep 10; grep -E "msm_mdss|dsi_isr|dp_display_isr" /proc/interrupts'
ssh root@192.168.7.1 'ls -la /sys/kernel/debug/dri/0/; cat /sys/kernel/debug/dri/0/name'
ssh root@192.168.7.1 'for f in /sys/class/drm/card0*/status /sys/class/drm/card0*/dpms /sys/class/drm/card0*/enabled; do printf "%s=%s\n" "$f" "$(cat $f)"; done'
ssh root@192.168.7.1 'ls /sys/class/devcoredump/; ls -l /dev/devcd* 2>&1; dmesg | grep -i devcoredump'
ssh root@192.168.7.1 'for d in gfx mdss_gdsc mdss_int2_gdsc mmcx mx cx; do printf "%s=%s " $d "$(cat /sys/kernel/debug/pm_genpd/$d/current_state)"; done'

# 3) 取证件现状
ssh root@192.168.7.1 'ls -la /sys/fs/pstore/; ls -1 /sys/fs/pstore/ | wc -l'
ssh root@192.168.7.1 'cat /proc/cmdline; cat /proc/consoles; dmesg | grep -iE "ramoops|pstore"'
ssh root@192.168.7.1 'for k in kernel.panic kernel.panic_on_oops kernel.hardlockup_panic kernel.softlockup_panic kernel.watchdog_thresh kernel.sysrq; do printf "%s=%s\n" $k "$(sysctl -n $k 2>&1)"; done'
ssh root@192.168.7.1 'zcat /proc/config.gz | grep -E "^CONFIG_(HARDLOCKUP_DETECTOR|SOFTLOCKUP_DETECTOR|DETECT_HUNG_TASK|PSTORE|PSTORE_RAM|MAGIC_SYSRQ)"'
ssh root@192.168.7.1 'systemctl status systemd-pstore.service --no-pager; ls -laR /var/lib/systemd/pstore'
ssh root@192.168.7.1 'head -3 /var/lib/systemd/pstore/console-ramoops-0; tail -5 /var/lib/systemd/pstore/console-ramoops-0'
ssh root@192.168.7.1 'ls -l /dev/ttyACM0 /dev/ttyGS0; ls /sys/class/udc/; cat /sys/class/udc/*/state'
ls -l /dev/ttyACM*; systemctl status elden-serial-logger.service --no-pager
for f in /var/log/elden-serial/ttyACM0.log{,.1,.2.gz}; do echo "== $f"; (case $f in *.gz) zcat $f;; *) cat $f;; esac) | grep -cE 'Linux version|Booting Linux'; done

# 4) 历史 boot 复核（逐 boot 拆 ssh，避免 21.6 s 全量扫描撞 30 s）
for n in -8 -7 -6 -5 -4 -3 -2 -1 0; do bash /tmp/dpu-probe-p2.sh $n; done     # 脚本内容见文首说明
ssh root@192.168.7.1 'for n in -8 -7 -6 -5 -4 -3 -2 -1 0; do printf "BOOT %s " $n; journalctl -k -b $n --no-pager | grep -m1 "Linux version"; done'
ssh root@192.168.7.1 'journalctl -b -6 -n 400 -o short-monotonic --no-pager | grep -viE "iio-sensor-proxy|droidloom|Message 1025|Light level" | tail -18'
ssh root@192.168.7.1 'awk -F"\t" "NR>1{printf \"%s %s %s %s\n\", \$1,\$2,\$14,\$15}" /var/lib/elden/suspend-resource.tsv'

# 5) 交叉验证：正则会假阳性（"Default" 里含 "fault"）
ssh root@192.168.7.1 'journalctl -k -b 0 --no-pager | grep -iE "smmu.*(fault|unhandled)|iommu.*(fault|unhandled)"'
```

---

## 8. 给父会话/人的三项（非本文可自行推进）

1. **放行 E1（devcoredump 开启）与 E2（10 s 磁盘心跳）** —— 都是设备写，但都是**零重启**可生效；这两个是唯一能在「整机僵死」窗口留下证据的手段（E5 之外）。E2 只需 1 个 timer + 1 个脚本，复用现有 `suspend-resource-sample.sh` 模式。
2. **放行 E4（spmi 只读读 PON 复位原因）** —— 这是**唯一**能直接回答「谁复位了整机」的通道，且只读、不需要重启；需要先定寄存器读法（`devmem`/`regmap` 只读）。
3. **E5 需要人**：下次「卡住→自己起来」时记一次钟表时间；若人观察到是「手动长按才起来」，原报告「14–52 s 自起」这个结论要整体重判。

> 另：`reports/dpu-hang-evidence-20261212.md` 的 §3 实验 1 方案（cmdline 四参数）在本内核上 **3/4 无效或退步**，建议由总管按 §6 第 3 条改写后再上机。
