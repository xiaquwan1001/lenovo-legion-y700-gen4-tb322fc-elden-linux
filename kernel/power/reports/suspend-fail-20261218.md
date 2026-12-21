# 2026-12-18 凌晨两件事取证：05:00 suspend 失败（EBUSY）+ 05:14 suspend entry 后 40 min 无日志

> 只读取证（零写设备）；设备全程在线、boot_id 未变（`b3634e35-…`）。原始件 = `out/suspend-fail-20261218/`。
> 内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`（`#1 SMP PREEMPT Wed Dec 16 11:49:25 CST 2026`）。

## 0. 结论摘要（先纠正一个前提）

**背景里并列的两条 journal 不在同一个 boot 里**，这是本轮最关键的一处修正：

| 事件 | 所在 boot | 时间（真实 CST） | 判词 |
|---|---|---|---|
| `systemd-suspend.service` 失败 `Device or resource busy` | **当前 boot** `b3634e35`（开机 34 s 后） | **05:55:22**（日志戳 `05:00:22`，钟慢 3297.98 s） | **成立**：`alarmtimer.0.auto` 在 device-suspend 阶段返回 `-EBUSY`，成因 = alarmtimer「2 s 内到期」门限 |
| `upowerd` 请求 suspend → `PM: suspend entry (s2idle)` 后无日志 | **上一 boot** `5572dabf` | 05:14:19.987 → 05:14:20.294 | **成立**：之后是 **PMIC PSHOLD 关机**（非硬复位/非看门狗/非 panic），电池 2% / 3.477 V 放电 -1.2 A |
| `systemctl --failed` 里那个 failed 状态 | 当前 boot | 日志戳 `05:00:24` = 真实 05:55:23 | 同第 1 行；**不是**上一 boot 留下的状态 |
| 05:14:20 → 05:54:47 的 40 min 空白 | — | 40 min 27 s | **成立**：关机窗口；05:54:47 重新上电（推断为插入充电器，ABL 只给 `PON by SYSOK` 分不出电源键；旁证 = cmdline `androidboot.mode=charger`） |

一句话：**上一 boot 是「电量耗尽 → PSHOLD 掉电关机」；当前 boot 是「插上充电器自动开机 → 34 s 后 upowerd 见 0% 电量请求 suspend → 被 alarmtimer 的 2 s 门限拒掉」。两件事都是低电触发，不是 suspend 栈故障。**

### 时钟口径（必须先看，否则时间线会对不上）

当前 boot 的 RTC 没保住：`rtc-pm8xxx … setting system clock to 1970-01-02T14:12:16 UTC (137536)`（`12-prevboot-meta-and-rtc.txt`）。
boot 头 55 min 里系统墙钟是 **04:59:49 起（比真实慢 3297.983106 s）**，直到 `chronyd: System clock was stepped by 3297.983106 seconds`（日志戳 `12月 18 05:55:37`）。
因此 **boot 0 里所有 `05:00:xx` 的日志戳，真实时间 = 戳 + 3297.98 s**；`who -b` 显示的 `2026-12-18 05:00` 是校正前写进 utmp 的 BOOT_TIME（`last -F reboot` 无输出，wtmp 无该项）——**boot 真值以 `btime 1797544487` / uptime 反推 = 2026-12-18 05:54:47 CST**（与任务背景一致）。

## 1. 两个 boot 的硬身份

| 项 | 上一 boot | 当前 boot |
|---|---|---|
| boot_id | `5572dabfc075438b8bc142a5923b0d1e` | `b3634e35-c942-4fea-b271-bb7f60ed34f4` |
| btime（epoch / CST） | 1797514620 / 2026-12-17 21:37:00 | 1797544487 / **2026-12-18 05:54:47** |
| 日志跨度 | 21:37:10 → 05:14:20.294（uptime 27381 s） | 04:59:50（钟慢）校正后 05:54:47 → 现在（uptime 24678 s @12:46:05） |
| ABL dump（启动器） | `1797514620-5572dabf.img` | `1797541189-b3634e35.img`（解析见 §2） |
| cmdline 差异 | `ufsffu.boot_mode=normal` | **`androidboot.mode=charger offmode.charge=1 ufsffu.boot_mode=charger`** |

`journalctl --list-boots` 的两个 boot 的 FIRST ENTRY 都是 `2026-11-05 23:40:21`（RTC 未同步的假戳），属正常现象，别拿它推 boot 时刻（`03-journal-prevboot.txt`）。
`/root/powerlog.txt`（678 行）最后一条 `CLEAN-STOP 2026-12-17 21:37:12 boot_id=4d374380-…` ⇒ **21:37 之后这两个 boot 都没写进 CLEAN-STOP**（都没有正常关机流程），与下面的结论一致（`02-powerlog.txt`）。

## 2. 第二件事（05:14:20 → 05:54:47）：PSHOLD 关机，不是硬复位/看门狗/panic

### 2.1 上一 boot 的临终

```
（同一条 healthd 遥测在 pstore 侧为 `[27370.299550]`，journal 墙钟侧显示为 05:14:09；上一 boot 自身墙钟与 btime+monotonic 有 ~49–59 s 差 ⇒ 以下时刻有 ~1 min 不确定度）
05:14:09  healthd: battery l=2 v=3477 t=34.3 h=2 st=3 c=-1219000 fc=6888000 cc=244 chg=
05:14:19.986914  systemd-logind[1287]: suspend requested from client PID 2712 ('upowerd') (unit upower.service)...
05:14:20.264642  systemd[1]: Starting systemd-suspend.service
05:14:20.294369  kernel: PM: suspend entry (s2idle)          ← journal -b -1 最后一条（uptime 27381 s）
```
（`16-prevboot-battery-and-trace.txt`、`03-journal-prevboot.txt`、`07-prevboot-kernel-suspend.txt`）
之后 `journalctl -b -1` **再无任何行**，`PM: suspend exit` 也没出现。

上一 boot 的 `elden-resource-sample` 采样（30 min 一次，`/var/lib/elden/suspend-resource.tsv`）最后一条是 **04:48:38 容量 10% / Discharging**；再下一次本应在 05:18 采样，没采到 = 那时系统已不在跑（`05-suspend-resource.txt`）。

### 2.2 启动器日志（ABL logfs）——决定性的复位原因

当前 boot 开机时 `abl-dump.service` 落盘的那份（`/var/log/elden-abl/1797541189-b3634e35.img`，8 388 608 B；本地副本 sha256 `d3e435ee348fa97d1458751f803a9f122087826c9586b06e39f2269b469cb15c`；解析 = `scripts/abl-log.sh -i`，`abl-current-b3634e35.txt`）：

```
B - 347608 - PM: PM_DT_PARSING_ERR: charger
B - 351360 - PM: Reset by PSHOLD
B - 351360 - PM: Reset Type: Shutdown
B - 351360 - PM: PON by SYSOK
B - 451125 - UFS Gear 1 due to low battery
B - 489616 - PM: ICL final: 1000mA
B - 541344 - PM: Loader dbc skipped. VBAT: 3471mV
B - 579896 - ddr_init = 1 cold boot
```

判读：
- **成立 = PMIC PSHOLD 掉电关机**：`Reset by PSHOLD` + **`Reset Type: Shutdown`**（对比 `reports/reboot-investigation-20261215.md` 的硬复位是 `Reset by PSHOLD` + `Reset Type: Hard Reset`）。`PON by SYSOK` = 重新上电的触发源是 SYSOK（电源键/充电器插入都会拉 SYSOK）。
- **否证 = 硬复位 / 看门狗 / AP panic**：
  - ABL 里没有 `Reset by WDOG`/`Hard Reset` 字样，是 `Shutdown`；
  - `/var/crash` **无新 kdump dump**（仍只有 1970-01-2x 的旧件；`kdump_lock` 是本次开机时 touch 的空文件），`/sys/fs/pstore` 空；
  - 上一 boot 的 pstore/blk console 归档 `/var/log/pstore/20261218-050000-console-pstore_blk-0`（2 097 140 B = 2 MB 上限，19 810 行，覆盖 uptime **3323.08 → 27376.50**，即 22:32:33 → ~05:14:09（墙钟有 ~50 s 偏差））`grep -aiE 'panic|Oops|BUG:|Call trace|watchdog|thermal'` 只命中一处 **OOM-kill 的栈**（01:12:20 `ConnectivitySer invoked oom-killer`，与 suspend 无关，`10-pstore-prevboot.txt`、`16-prevboot-battery-and-trace.txt`）。
  - 覆盖缺口：pstore 记录停在 up=27376（monotonic 27376，约 05:14:09），**比 suspend entry（27381）早 ~4.7 s**，s2idle 期间无 console 捕获（2 MB 已满）——这一点如实登记，不能用它证明「最后 5 s 没 panic」，但 PSHOLD/Shutdown 本身就排除了 panic 路径。
- **成立（强）= 电池耗尽导致**：suspend 前 1 min 的遥测 `l=2%`、`v=3477 mV`、放电电流 `c=-1219 mA`、`chg=`（没在充电）；开机后 ABL `VBAT: 3471 mV`、`UFS Gear 1 due to low battery`、`PM: ICL final: 1000mA`（充电器在）、cmdline `androidboot.mode=charger offmode.charge=1`（对照上一 boot 是 `ufsffu.boot_mode=normal` 且无 `androidboot.mode=charger`）⇒ **上一 boot 在 s2idle 里把电放到截止点，PMIC 掉 PSHOLD 关机（掉电后 RTC 也丢了 → 下次开机读回 1970）；40 min 后充电器插入 → SYSOK 上电 → 05:54:47 开机。**
- **未证实 = UVLO（欠压截止）还是长按电源键**：ABL 只给 `Reset Type: Shutdown`，不带 PON/关机触发源的细分；两种都能产出同一行。按电量/电压/电流与随后 0% 起机的事实，**电池耗尽是唯一与全部读数一致的解释**，但请把它标成「未逐寄存器证实」。

### 2.3 另外两条只读面

- `/sys/fs/pstore` 空（已被 `pstore-catch` 在开机时归档到 `/var/log/pstore/`，见上）。
- `/var/lib/elden/misc-bcb.bak` 未动（未读未写，文件 mtime 仍是 11月21日）。

## 3. 第一件事（05:00:22 那次）：`-EBUSY` 的成因 = alarmtimer 2 s 门限，**成立**

### 3.1 现场（均属当前 boot `b3634e35`，日志戳 = 回归前墙钟，真实 = 戳 + 3298 s）

```
05:00:21.152  healthd: battery l=0 v=3429 t=28.5 h=2 st=3 c=161000 fc=6822000 cc=244 chg=uw   ← 0%，无线充电中
05:00:22.907736 systemd-logind[1440]: suspend requested from client PID 2559 ('upowerd') (unit upower.service)...
05:00:22.976746 systemd-sleep[8033]: Performing sleep operation 'suspend'...
05:00:22.980555 kernel: PM: suspend entry (s2idle)
05:00:23.454566 kernel: alarmtimer alarmtimer.0.auto: PM: dpm_run_callback(): platform_pm_suspend returns -16
05:00:23.455344 kernel: alarmtimer alarmtimer.0.auto: PM: failed to suspend: error -16
05:00:23.455463 kernel: PM: Some devices failed to suspend, or early wake event detected
05:00:23.456268 kernel: PM: suspend exit
05:00:23.456304 kernel: PM: suspend entry (s2idle)            ← 同一 PID 8033 再试一次
05:00:23.654554 kernel: alarmtimer alarmtimer.0.auto: PM: dpm_run_callback(): platform_pm_suspend returns -16
05:00:23.654941 kernel: alarmtimer alarmtimer.0.auto: PM: failed to suspend: error -16
05:00:23.655424 kernel: PM: Some devices failed to suspend, or early wake event detected
05:00:23.655966 systemd-sleep[8033]: Failed to put system to sleep. System resumed again: Device or resource busy
05:00:23.656581 kernel: PM: suspend exit
05:00:24.570875 systemd[1]: systemd-suspend.service: Main process exited, code=exited, status=1/FAILURE
05:00:24.572499 systemd[1]: Failed to start systemd-suspend.service - System Suspend.
```
（`06-suspend-service-boots.txt`、`14-boot0-suspend-cause.txt`、`17-boot0-upower-trigger.txt`、`08-boot0-timeline.txt`）

### 3.2 内核计数器与 sysfs 读数

| 读数 | 值 | 含义 |
|---|---|---|
| `/sys/power/suspend_stats/fail` | **2** | 两次 suspend 尝试都失败（=上面两对 entry/exit） |
| `/sys/power/suspend_stats/success` | **0** | 本 boot 至今没成功 suspend 过（0/2 也是 `suspend-resource.tsv` 里本 boot 每行的 `suspend_success/fail` 列） |
| `failed_suspend` | **2** | 失败点在 device-suspend 阶段 |
| `last_failed_dev` | **`alarmtimer.0.auto`** | 点名 |
| `last_failed_errno` | **-16**（EBUSY） | 与 systemd-sleep 的 "Device or resource busy" 对上 |
| `last_failed_step` | `suspend` | — |
| `/sys/power/state` / `mem_sleep` | `freeze mem` / `[s2idle] deep` | s2idle 生效 |
| `/sys/power/pm_debug_messages` | 0 | 未开 verbose debug（所以没有更细的 dpm 细节） |
| `/etc/systemd/sleep.conf` | 只有 `[Sleep]` 段头，无键；无 `sleep.conf.d/`、无 `/var/lib/systemd/sleep.conf*` | 没有本地 sleep 覆写 |
| `/sys/power/wakeup_count` | 13480（检查时现值） | 本次失败与 wakeup_count 竞态无关（失败在 device 阶段，非 `-EBUSY` 于 `enter_state` 的 `system_mutex`/autosleep 分支） |
| `debugfs wakeup_sources` | `alarmtimer.0.auto`：`active_count=1 event_count=2 expire_count=1 max_time=2221 ms`；其余 `gpio-keys`/`pwrkey`/`mmc0`/`remoteproc`/`a600000.usb`/热敏全 0 | 两次失败都来自 alarmtimer；**没有任何「唤醒源卡住导致 suspend 被拒」的迹象**（`wakeup_count` 列全 0，没人 `pm_stay_awake`） |
| `/proc/timer_list` | clock base 2 有 `alarmtimer_fired` 一条在册 | 现存 alarmtimer 登记（仅说明有 alarmtimer 在用，**不指向具体进程**） |
| `/proc/interrupts` | `pm8xxx_rtc_alarm`=1、`pmic_pwrkey`=4、`temp-alarm`=17433181、各 thermal 不等 | 仅记录，未用于归因 |

### 3.3 机制（源码级）

`out/kernel-r102/wt/kernel/time/alarmtimer.c:258-263`（7.4.0-rc6 树）：

```c
	if (min == 0)
		return 0;

	if (ktime_to_ns(min) < 2 * NSEC_PER_SEC) {
		pm_wakeup_event(dev, 2 * MSEC_PER_SEC);
		return -EBUSY;
	}
```

即：**只要有一个 alarmtimer 的到期时间在 2 s 以内，`alarmtimer_suspend()` 就主动返回 `-EBUSY` 拒掉这次 suspend**（并登记 2 ms 的 wakeup event 避免竞争）。这不是驱动故障、不是硬件错误，是内核的「闹钟马上要响，别睡」门限。
`alarmtimer_suspend` 挂在 `alarmtimer.0.auto` 的 dev_pm_ops（同文件 `.suspend = alarmtimer_suspend`），与 dmesg 的 `alarmtimer.0.auto: platform_pm_suspend returns -16` 完全对应。

### 3.4 为什么是 upowerd 发起

- 开机后 healthd 报 **`l=0`（0%）`v=3429 mV`**；`/etc/UPower/UPower.conf`：`PercentageAction=2.0`、`CriticalPowerAction=Auto`、`UsePercentageForPolicy=true`（`13-upower-alarms-irq.txt`）。
- 0% ≤ 2% ⇒ upower 走「临界电量动作」（Auto 在此平台落成 suspend）⇒ `systemd-logind: suspend requested from client PID 2559 ('upowerd')`。
- 时间对得上：`upower.service` 在 `05:00:02.47` 起（真实 05:54:5x），0% 电量下 20 s 后（`05:00:22.907` = 真实 **05:55:21.9**，开机 ~34 s）发请求。
- 上一 boot 的 05:14:19 那次也是同一路径（PID 2712 `upowerd`，当时 2% 电量）。

### 3.5 判词汇总（第一件事）

| 命题 | 判词 | 依据 |
|---|---|---|
| `-EBUSY` 来自 `alarmtimer.0.auto` 的 suspend 回调返回 -16 | **成立** | `last_failed_dev=alarmtimer.0.auto`、`last_failed_errno=-16`、`failed_suspend=2`、两处 dmesg `platform_pm_suspend returns -16` |
| 根因 = alarmtimer「2 s 内到期」门限 | **成立**（源码 + 计数器 + wakeup_sources 三方一致） | `alarmtimer.c:258-263`；`wakeup_sources: alarmtimer.0.auto event_count=2 expire_count=1` |
| 是某驱动/硬件 suspend 挂掉或超时 | **否证** | 无 timeout/oops；错误码是 -16 且由 alarmtimer 主动返回；`failed_prepare/_late/_noirq` 全 0 |
| 是 wakeup 源卡住 / wakeup_count 竞态 | **否证** | `wakeup_sources` 无 active_since 长期占用、`wakeup_count` 列全 0；失败点在 device 阶段而非 `enter_state` 入口 |
| 是 systemd/sleep.conf 配置错误 | **否证** | `/etc/systemd/sleep.conf` 无键、无 drop-in |
| 「2 s 内到期的那个 alarmtimer 属于哪个进程」 | **未证实** | journal 无任何一行点名写 alarm 的调用方；`/dev/alarm` 不存在；`/proc/timer_list` 只有现值；droidloom/waydroid 容器在 05:00:00.32 已启动（候选之一），但无法证实 |
| 两次 entry/exit（间隔 0.2 s）由谁重试 | **未证实** | 两对都是同一 PID 8033（systemd-sleep），与「systemd-sleep 重试循环」或「两次写 `/sys/power/state`」都相容；未逐行核对 systemd 源码（`pm_suspend` 本身一次调用只打一对 entry/exit） |

## 4. 真实时间线（合并两件事）

```
12-17 21:37:00  boot -1 开机（5572dabf），cmdline boot_mode=normal
12-18 04:48:38  资源采样：容量 10%，Discharging
      05:14:09  pstore console 最后一条（2 MB 满，monotonic up=27370）：l=2% v=3477 mV c=-1219 mA（未充电）
      05:14:19.987  upowerd(2712) → logind：suspend
      05:14:20.294  kernel: PM: suspend entry (s2idle)   ← boot -1 journal 最后一行
      ~05:14–05:5x  电池放到截止 → PMIC 掉 PSHOLD → 关机（ABL: Reset by PSHOLD / Reset Type: Shutdown）
                    ⚠ s2idle 里无 console/journal 捕获，关机具体分秒不可知
      (40 min 27 s 无日志)
      05:54:47  （推断）充电器插入 → PON by SYSOK → boot +0（b3634e35）
                    RTC 丢 → 读回 1970；cmdline androidboot.mode=charger；ABL VBAT 3471 mV、ICL 1000 mA
      05:00:02(真05:54:5x) upower.service 起
      05:00:21(真05:55:19) healthd l=0 v=3429 st=3 chg=uw
      05:00:22.907(真05:55:21.9) upowerd(2559) → suspend
      05:00:23.45/23.65(真05:55:22) alarmtimer.0.auto -16 ×2 → suspend 失败
      05:00:24.57(真05:55:23.5) systemd-suspend.service failed（这就是今天 systemctl --failed 那 1 个）
      05:55:37  chronyd 把钟前拨 3297.983 s（btime 定型 05:54:47）
      之后   无新的 suspend 尝试（suspend_stats 仍 0/2），设备在线充电至今
```

## 5. 只读收尾核对（本轮未重启、未写设备）

| 项 | 值 |
|---|---|
| `scripts/device-ctl who` | 在线（Linux），内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`，host=elden |
| `/proc/sys/kernel/random/boot_id` | `b3634e35-c942-4fea-b271-bb7f60ed34f4`（**与取证开始时一致，未变**） |
| uptime | 24678 s（12:46:05）→ 24841 s（12:48:49），连续无重启 |
| `systemctl --failed` | 1 个：`systemd-suspend.service`（`Active: failed since 05:00:24`，即真实 05:55:23） |
| `/sys/power/suspend_stats` | `fail=2 success=0 last_failed_dev=alarmtimer.0.auto last_failed_errno=-16`（与取证开始一致） |

## 6. 没做的事 / 边界

- 未做任何 EDL、fastboot、块设备写入、重启、`sysrq`；ABL 镜像走的是 `/var/log/elden-abl/` 里已有的开机落盘（`ssh cat`），不读裸 `/dev/sde68`。
- 未动 `/var/lib/elden/misc-bcb.bak`、未改任何配置、未提交/未外发、未派子代理。
- 未写 `TASKS/**`、`versions/**`、`INDEX.md`、`patches/**`。
- 观测外仍缺：s2idle 期间的电池遥测（pstore 2 MB 满 —— 若要复盘「关机到底是哪一秒、哪种触发」，需要在 s2idle 前主动抓一次电量和 `pshutdown`/`pon` 状态，或把 pstore console 上限、healthd 采样留口子）。

## 7. 原始件清单（`out/suspend-fail-20261218/`）

| 文件 | 内容 |
|---|---|
| `01-boot-identity.txt` | date/boot_id/uptime/btime/uname/`who -b`/`last -F reboot` |
| `02-powerlog.txt` | `/root/powerlog.txt` 尾 60 行 + CLEAN-STOP 尾 8 条 |
| `03-journal-prevboot.txt` | `journalctl -b -1 -n 200` 尾、boot -1 总行数 284280、`--list-boots` |
| `04-curboot-head.txt` | `systemctl --failed`、`systemctl status systemd-suspend.service`、`journalctl -b -o short-precise \| head -30`、`dmesg -T \| tail -30` |
| `05-suspend-resource.txt` | `/var/lib/elden/suspend-resource.tsv` 头 3 行 + 尾 40 行（1257 行、338 364 B） |
| `06-suspend-service-boots.txt` | `/sys/power/suspend_stats/*` 全量 + `-b 0`/`-b -1` 的 `systemd-suspend.service` 日志 |
| `07-prevboot-kernel-suspend.txt` | `journalctl -b -1 -k` 过滤 suspend/PM/wakeup/EBUSY 尾 120 行 |
| `08-boot0-timeline.txt` | boot 0 `05:00:15..05:00:39` 上下文、钟跳边界（第 297 行起 `12月 18 05:00:00`） |
| `09-crash-artifacts.txt` | `/var/log/elden-abl`、`/sys/fs/pstore`、`/var/crash`、`/var/log/pstore`、`/var/lib/elden` 列表 |
| `10-pstore-prevboot.txt` | 上一 boot pstore console 头尾 + panic/oops/thermal 过滤 + suspend 相关行 |
| `11-power-settings.txt` | `/sys/power/{wakeup_count,state,mem_sleep,pm_debug_messages,pm_test}`、sleep.conf、`/sys/class/wakeup/*/name` |
| `12-prevboot-meta-and-rtc.txt` | 上一 boot ABL `.meta` + `dmesg` 里 alarmtimer/rtc/wakeup（含 `setting system clock to 1970-01-02`） |
| `13-upower-alarms-irq.txt` | `/etc/UPower/UPower.conf`、`/proc/timer_list`、`debugfs wakeup_sources`、`/proc/interrupts` 头 |
| `14-boot0-suspend-cause.txt` | boot 0 里 logind/upower/alarmtimer 逐行（`05:00:22..05:00:26`） |
| `15-pstore-coverage-and-misc.txt` | pstore console 覆盖起止（3323.08→27376.50）、boot -1 journal 尾（short-monotonic）、kdump_lock stat、systemd timers |
| `16-prevboot-battery-and-trace.txt` | boot -1 `05:14:05..05:14:21`、healthd 尾 8 条、01:12 OOM 栈 |
| `17-boot0-upower-trigger.txt` | boot 0 `upower.service` 日志、logind suspend 请求、healthd 首 5 条 |
| `18-closing-readonly-check.txt` | 收尾只读核对（boot_id / uptime / `--failed` / suspend_stats / date） |
| `19-alarm-owner-hints.txt` | `/dev/alarm` 不存在、容器启动时刻、boot 0 里 "alarm" 字样全量 |
| `abl-current-b3634e35.img` | 原始抓取（8 388 666 B，含 `device-lock.sh` 的 58 B stdout 前缀） |
| `abl-current-b3634e35.stripped.img` | 去前缀后的 8 388 608 B 镜像，sha256 `d3e435ee348fa97d1458751f803a9f122087826c9586b06e39f2269b469cb15c` |
| `abl-current-b3634e35.txt` | `scripts/abl-log.sh -i` 解析结果 |
| `abl-current-b3634e35.meta` / `abl-1797514620-5572dabf.meta` | 两个 boot 的 ABL 落盘 sidecar（btime/boot_id/uname/cmdline） |
