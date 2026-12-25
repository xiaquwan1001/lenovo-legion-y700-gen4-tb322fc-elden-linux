# 平板夜间硬复位 × 宿主电源 / USB-C 供电 / 充电器在位 对账（r108 lane A·RESET-CORR）

> lane A（r108）· 对象 `root@192.168.7.1`（elden / TB322FC，内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-gecf6cff7cb06`）
> 上位：`reports/reboot-investigation-20261214.md`、`reports/reboot-investigation-20261215.md`、`-b.md`、`reports/reboot-investigation-hub-20261215.md`、`TASKS/next/T134.md`
> **边界：全程只读**（`device/scripts/device-lock.sh -w 600` 持锁 + `timeout -k` + 只读 ssh / 只读宿主 journal 与 `/var/log/elden-serial`；零写盘、不 launch、不重启、不改系统；未碰他人机 `10AF5J0FHQ0039G`/`MDX5T20730009849`）。
> 写面：本报告 + `out/reboot-r108-correlation/**` + `reports/artifacts/reboot-r108-correlation/**` + `reports/artifacts/r108/RESET-CORR/receipt.md`。
> 时区：全篇 CST(+0800)。设备 RTC 无电池 ⇒ 绝对时刻以 **NTP 后墙钟 + `up=`/`btime`** 互校（同前报口径）；`journalctl --list-boots` 的 FIRST 列有假首条，本报告不使用。

## §0 一页结论

1. **E1/E2/E3 的宿主状态补齐：三次全都发生在宿主关机之后**（宿主 journal 末条 12-13 **23:29:38**，次日 06:00:03 才开机）：E1 晚 5m57s、E2 晚 27m48s、E3 晚 1h15m18s。这段窗口宿主关机 ⇒ 平板 USB-C 无 VBUS、无 USB 枚举、电池供电（与 R4 的 41m31s「纯电池」同形）。⇒ **r104 对 R4 的补正同样适用于 E1–E3**（不是「不知道」，是「宿主已不在线」）。
2. **但把 12-11 起的 15 次硬复位全部对账后：宿主关机/USB 缺位既非必要、也非充分 → 反对**。15 次里 **8 次发生在宿主开机 + USB 在位 + 充电态**（healthd `chg=u`；如 12-13 11:08:09 `l=84 v=4206 st=2 c=12000 chg=u`、18:45:01 `l=84 v=4208 st=2 c=38000 chg=u`），**7 次在宿主关机窗口**；且 **12-12→12-13 夜宿主同样关机整夜（23:58:27→06:00:05）却 0 复位**（boot `8392ff4f` 一口气 56 545 s / 15.7 h）。复位延迟也无聚类（5.9 / 17.1 / 27.8 / 41.5 / 57.9 / 75.3 / 92.9 min）。**口径**：本表 15 次 = 夜间/未计划候选（已排除 12-14 白天开发期 11 个 unclean boot，清单见 §2 脚注）；若计入则宿主 UP:OFF = 18:7，「宿主关机/USB 缺位非必要」的结论只会更强。
3. **「夜间 23:35–01:31 富集」与「宿主关机」在数据里 100 % 共线**（7/7 夜间硬复位都在宿主关机窗；8/8 白天硬复位都在宿主开机窗）⇒ 现有数据**分不开**「时段/用户行为」与「宿主断电/USB 撤电」，二者都是**无区分力**。
4. **新线索（未证，只 1/15 命中）**：设备 `fstrim.timer`（`OnCalendar=weekly` + `RandomizedDelaySec=100min`）的 LAST 触发 = **12-14 00:44:38**，比 E3 的最后一条用户态日志（00:45:00.8）早 **22 s**（`stamp-fstrim.timer` mtime `12月14日 00:44`，`list-timers` LAST 同一秒）。其余 14 次复位 30 min 内无同类定时任务。给单变量检验（§4）。
5. **当前 boot 无新硬复位**（读数见 §3）：12-15 09:39:34→13:32:03 的 boot `c298aa27` 是**计划内重启**（`CLEAN-STOP 2026-12-15 13:32:03 uptime=13948 boot_id=c298aa27…`，lane B 的 HB 验证）；13:31:47 起现役 boot `49f3360c`（`uptime 653 s @13:43`，boot 0 `corrupted or uncleanly` = **0**、`systemctl --failed` 空、pstore 最新 `20261215-133148`、ABL 最新 `1797312697-49f3360c.img`）。
6. 逐假设判词见 §5：**H-A 宿主关机/USB 缺位 反对；H-B 固定延迟 反对；H-C 充电/充电器重协商 无区分力（仅 12-11 22:45 有近因）；H-D USB-C 角色切换 无区分力（不充分）；H-E 夜间时段 无区分力（与 H-A 共线）；H-F 计划任务 反对（fstrim 单点待验）；H-G hub/agent 沿用 r106 判词；H-H 掉电/低电 反对；H-I「AP 静默死 → 固件/安全域 ~20–35 s 后复位」支持（宿主开机的 8 次都在 USB 掉线前 5–30 s 见 `NETDEV WATCHDOG: transmit queue 0 timed out`，与 12-11 目视「卡死 25 s」同形）**。

## §1 口径与命令↔原始件对应

| 面 | 命令（全部只读） | 原始件 |
|---|---|---|
| 宿主开机/关机段 | `journalctl --list-boots --no-pager`；`last -x`；逐 boot `journalctl -b N -n 3 -o short-iso` | `out/reboot-r108-correlation/10-host-facts.txt` |
| 宿主「关机类型」 | `journalctl -b N \| grep -c 'Reached target.*(reboot\|poweroff\|halt\|Shutdown)'`；`grep -icE 'PM: suspend\|Entering sleep\|Lid closed'` | 同上 |
| 宿主平板 USB（`1-7`/`1-1`、`1d6b:0104`、SN `HA2EXB0E`） | `journalctl -b N -k \| grep -E 'usb 1-7: (USB disconnect\|new high-speed)\|1-7:1.0 enx.*NETDEV'` | 同上 |
| 平板 console（宿主侧串口 relay，含 `serial closed/open` 墙钟与 healthd） | `/var/log/elden-serial/ttyACM0.log{,.1,.2.gz,.3.gz,.4.gz}` | 同上（`serial closed/open` 段）+ 本报告 §2 表 |
| 设备当前态 | `cat /proc/sys/kernel/random/boot_id`、`grep btime /proc/stat`、`cat /proc/uptime`、`journalctl --list-boots` | `out/reboot-r108-correlation/01-device-readonly.out` |
| powerlog 二值 | `grep -c '^CLEAN-STOP' /root/powerlog.txt`（=128）；`grep '^CLEAN-STOP' \| tail` | `01-…out`、`07-…out` |
| pstore / ABL | `ls -la /var/log/pstore/`、`ls -la /var/log/elden-abl/` | `01-…out`、`07-…out` |
| probe 边界 | `awk up= 回落 /var/log/elden-probe/probe.log`（29 611 行） | `02-device-readonly.out` |
| 设备定时任务 | `systemctl list-timers --all`；`ls /var/lib/systemd/timers/`；`cat /etc/systemd/system/night-agents.{service,timer}`；`cat /home/xuqianhui1001/bin/night-agents.sh`；`cat ~xuqianhui1001/night-agents/logs/summary.log` | `03-…out`、`04-…out`、`08-…out` |
| 充电/角色 | `cat /sys/class/power_supply/*/{online,status,voltage_now,current_now,input_current_limit}`；`cat /usr/local/sbin/charge-watch.sh` | `01-…out`、`05-…out` |
| 其它 | `/var/log/dmesg-<boot_id>.txt` 目录、`/var/crash` 目录、`findmnt /`、宿主 `fstrim` | `02-…out`、`06-…out`、`08-…out`、`10-host-facts.txt` |

**硬复位判据（沿用，不重推）**：死亡 boot 在 `/root/powerlog.txt` 无 `CLEAN-STOP`（+ journald `corrupted or uncleanly` / ABL `Reset by PSHOLD`）。
**宿主「关机」判据**：`journalctl --list-boots` LAST ENTRY 即为该宿主 boot 最后一条；`last -x` 四次全部记 **`crash`**（无 `shutdown` 记录）⇒ 宿主是**非正常掉电/直接按电源键**（不是 `systemctl poweroff`）；`Reached target shutdown.target` 的 2 次命中都在 06:00 开机早期（`initrd-cleanup`/GNOME 会话重启，非整机关机）；`PM: suspend|Lid closed` = **0**。宿主每次 06:00:01–05 开机（自动）。

## §2 对账表：12-11 起全部硬复位 boot × 宿主电源 × USB/VBUS × 充电 × hub × 计划任务

> 机器可读版：`out/reboot-r108-correlation/hard-reset-correlation.tsv`。
> 表内 `U` = 宿主内核 `usb 1-7: USB disconnect` 毫秒级时刻（= SoC 复位）；宿主关机窗内的复位给的是 probe 末行/新 boot `btime` 推的窗口。
> **口径提醒**：`H1–H11` 的「非计划」属性**不可证**（无 CLEAN-STOP 只证明 unclean；白天刷机/计划 panic 测试同样 unclean —— 已证实例：12-14 18:35 flash-b、18:37 sysrq-c panic 测试，均未计入本表）；只有 H2（用户目视卡死）与 E1–E3/R4 有前报佐证。
> **12-14 白天开发期另 11 个 unclean boot（未计入本表，均宿主 UP）**：10 个 probe 无 CLEAN-STOP 终止（12:17:01、13:32:45、13:38:23、14:53:37、15:10:23、15:15:25、15:24:24、15:31:34、15:36:06、18:35:23）+ 18:37 sysrq-c panic 测试；均有开发者动作/宿主在线，不计入。
> **uptime 列口径**：`uptime_s` 以 `boot_start → soc_reset` 计（与 probe 末条 `up=` 可差数秒采样差）；H6 已按 `09:16:02 → 14:29:39` = 18 817 s 订正（原 17 730 误算；见 `reports/review-r108-20261215.md` Finding A-2）。

| # | 死前 boot（8） | 起点 → 最后活着 | SoC 复位 | uptime | 宿主状态（距宿主开机/关机） | USB/VBUS | 电池 / 充电（最后一次 healthd 或采样） | hub 会话 | 计划任务（±30 min） |
|---|---|---|---|---|---|---|---|---|---|
| H1 | `ff6ec3b6` | 10:06:59 → ~10:08:2x | 12-11 **10:08:32**(U) | 99 s | **UP**（boot -4 起 09:36:58，+31m34s） | 在位（1-7 枚举 10:06:59 → 断 10:08:32；25 s 后回） | 未知（serial 第 5 代已轮转） | n/a（hub 12-12 00:21 才装） | 未知 |
| H2 | `d5e3eb7b` | 10:08:58 → **22:44:47.463**（journal） | 12-11 **22:45:16**(U)；btime 22:45:31 | 45 324 | **UP**（boot -4，+13h08m18s） | 在位（`serial closed 22:45:16`）；**22:42:54–22:43:14 有 7 条 `charge-icl-fix`（→900 mA）+ 22:43:04–10 USB-C 角色切换（xHCI host 枚举到 File-CD Gadget，随后注销）** | resource-sample 22:23:56：70% / 4.310 V / 41.3 ℃ / **Charging** | n/a | 未知 |
| H3 | `4585b543` | 22:45:31 → ? | 12-12 **00:15:11** | 5 380 | **OFF**（宿主末条 12-11 23:58:02，+17m09s） | 无（宿主已关） | 未知 | n/a（hub 00:21 才装） | 未知 |
| H4 | `6d43100e` | 00:15:50 → 00:56:09（probe up=2418） | 12-12 **00:56:09** | 2 419 | **OFF**（+58m07s） | 无 | 未知 | **活跃** B0（446 条，cov300=99.1 %） | **night-agents 第 1 轮 00:32:00→00:40:19（Median rc=0）**，距复位 15m50s |
| H5 | `7d61ed1f` | 00:56:52 → 01:30:56（probe up=2044） | 12-12 **01:30:56** | 2 044 | **OFF**（+1h32m54s） | 无 | 未知 | **活跃** B1（677 条，cov300=97.3 %） | **night-agents 第 2 轮 00:57:37→01:12:52（Median rc=0）**，距复位 18m04s |
| H6 | `81a8c65c` | 09:16:02 → 14:28:56（probe up=18785） | 12-12 **14:29:39**(U)；NETDEV-WD 14:29:29/35 | 18 817 | **UP**（boot -3 起 06:00:03，+8h29m36s） | 在位（1-7 断 14:29:39 → 24 s 后回） | 未知（该 boot healthd 行未落在被解析窗口） | 活跃 B3（329 条，cov300=14.4 %） | 未知 |
| H7 | `ab8c7393` | 14:30:03 → 15:10:52（probe up=2459） | 12-12 **15:11:00**(U) | 2 459 | **UP**（+9h10m57s） | 在位（断 15:11:00 → 23 s 后回） | 未知 | B4（0 条） | 未知 |
| H8 | `d61f6573` | 15:13:16 → 17:47:41（probe up=9274） | 12-12 **17:48:15**(U)；NETDEV-WD 17:48:05/10 | 9 294 | **UP**（+11h48m12s） | 在位 | 17:48:10 `l=89 v=4265 t=34.7 st=2 c=-1091000 chg=u` | B5（0 条） | 未知 |
| H9 | `ef9065d0` | 17:48:40 → 19:24:39（probe up=5769） | 12-12 **19:25:07**(U)；NETDEV-WD 19:24:57/19:25:03 | 5 745 | **UP**（+13h25m04s） | 在位 | 19:24:57 `l=86 v=4239 t=33.3 st=2 c=-119000 chg=u` | B6（0 条） | 未知 |
| H10 | `8392ff4f` | 12-12 19:25:31 → 12-13 11:07:38（probe up=56536） | 12-13 **11:08:09**(U)；NETDEV-WD 11:07:59/11:08:05 | 56 545 | **UP**（boot -2 起 06:00:05，+5h08m04s） | 在位 | 11:08:09 `l=84 v=4206 t=35.5 st=2 c=12000 chg=u` | B7（600 条，cov300=10.7 %） | 未知 |
| H11 | `9a6a6418` | 11:08:32 → 18:44:26（probe up=27363） | 12-13 **18:45:01**(U)；NETDEV-WD 18:44:52/57 | 27 381 | **UP**（+12h44m56s） | 在位 | 18:45:01 `l=84 v=4208 t=32.9 st=2 c=38000 chg=u` | B8（0 条） | 未知 |
| E1 | `3a794ed5` | 20:34:37 → 23:35:35（probe up=10858） | **23:35:35–45**；新 boot 起 23:36:17 | 10 858+ | **OFF**（宿主末条 12-13 23:29:38，**+5m57s**） | 无（宿主关机→VBUS 撤） | 23:34:54 86% / 4197 mV（st 未记） | **活跃**（3 会话，末条距 1.5 s） | 未知 |
| E2 | `08d76a1c` | 23:36:17 → 23:57:26（probe up=1269；journal 23:57:26.533） | **23:57:26–36**；新 boot 起 23:58:32 | 1 269+ | **OFF**（**+27m48s**） | 无 | 83% / 4168 mV | **活跃**（4 会话，11.8 s） | 未知 |
| E3 | `210e2542` | 23:58:32 → 00:44:56（probe up=2784；journal 00:45:00.816） | **00:45:00.8–06**；新 boot `btime` 00:45:33 | 2 784+ | **OFF**（**+1h15m18s**） | 无 | 00:44:38 73% / 4041 mV | **活跃**（2 会话，15.5 s） | **`fstrim.service` 12-14 00:44:38（早 22 s）** |
| R4 | `a4874506` | 18:37:22 → 00:10:49（probe up=20007；journal 00:10:49.480） | **00:10:49–52**；新 boot 起 00:11:09 | 20 007 | **OFF**（宿主末条 12-14 23:29:18，**+41m31s**；**VBUS 23:29:43.733**；xHCI host 23:29:44.097） | 23:29:43.8 起无（此前在位 41 min） | 00:10:27 `l=95 v=4391 t=29.1 st=3 c=-678000 chg=` | **活跃**（4 会话，2.7 s） | daily 定时器组 00:00:02（距 10m47s） |

**非本表但同日 unclean（已定性为计划）**：12-14 18:35（`flash-b` 写 vk211）、18:37（`sysrq-c` panic 测试）——`reports/reboot-investigation-20261215.md` §0；12-15 09:39:19 `CLEAN-STOP`（计划 `systemctl reboot`）；12-15 13:32:03 `CLEAN-STOP`（lane B HB 验证）。

### 2.1 对账表读出的三组数（可直接复算）

- **宿主 UP : OFF = 8 : 7**（H1/H2/H6/H7/H8/H9/H10/H11 对 H3/H4/H5/E1/E2/E3/R4）。
- **夜间（23:35–01:31）7 次全部在宿主 OFF 窗；白天 8 次全部在宿主 UP 窗** ⇒ 两个变量 100 % 共线。
- **VBUS 撤掉 → 复位 的延迟（宿主关机→复位）**：5m57s(E1) / 17m09s(H3) / 27m48s(E2) / 41m31s(R4) / 58m07s(H4) / 1h15m18s(E3) / 1h32m54s(H5) —— 无固定周期、无聚类；同夜三次间隔 21m / 47m（12-13 夜）、41m / 34m（12-11→12 夜）。
- **宿主 OFF 且无复位的整夜**：12-12 23:58:27 → 12-13 06:00:05 宿主关机，期间 boot `8392ff4f`（12-12 19:25:31 起存活到 12-13 11:08:09）**跨整夜 0 复位**。
- **宿主 UP 时的「AP 先静默、后复位」**：H2 25 s（用户目视）、H6 43 s（probe 末 14:28:56→断 14:29:39；NETDEV-WD 起于 14:29:29）、H8 34 s（17:47:41→17:48:15；WD 17:48:05）、H9 28 s（19:24:39→19:25:07；WD 19:24:57）、H10 31 s（11:07:38→11:08:09；WD 11:07:59）、H11 35 s（18:44:26→18:45:01；WD 18:44:52）、H7 8 s（15:10:52→15:11:00，无 WD）。宿主 OFF 时同类间隙也可算：E1 42 s（23:35:35→23:36:17 新 boot）、E2 66 s、E3 32 s（00:45:00.8→00:45:33 `btime`）、R4 20 s（00:10:49→00:11:09）——**与 12-11 目视「卡死 ~25 s 后复位」同族**。

### 2.2 宿主机侧时间线（本表「宿主状态」列的口径）

```
host boot -4  ec6dd8b2  2026-12-11 09:36:58 → 2026-12-11 23:58:02（末条；wtmp=crash）
host boot -3  4c853383  2026-12-12 06:00:03 → 2026-12-12 23:58:27（crash）
host boot -2  57300afe  2026-12-13 06:00:05 → 2026-12-13 23:29:38（crash）
host boot -1  d993f99d  2026-12-14 06:00:03 → 2026-12-14 23:29:18（crash）
host boot  0  726fa958  2026-12-15 06:00:01 → 现役
```
- 宿主 4 次「关机」都是**非正常掉电/直接断电**（无 `shutdown`/`reboot.target`/suspend/Lid 记录；`last -x` 全 `crash`），且**每天 06:00:01–05 自动开机**。⇒ 宿主的「关机」不是一次被记录的系统关机，**USB VBUS 的时刻只能从平板侧反推**（R4：`healthd st 2→3, chg u→''` 23:29:43.733、`xhci-hcd` 23:29:44.097）。
- 平板侧「VBUS 撤 → 切 host 角色」在 R4 已实测（R4 的 pstore console 里 uptime 17541.74 s = 23:29:43.74 的 7 行 `xhci-hcd … new USB bus registered`，全程仅此一次 xHCI；无 `deregister`）；12-11 22:43:04 的同类（`dwc3` + xHCI + 自己的 File-CD Gadget）也在串口留下。**E1/E2/E3 与 H3/H4/H5 当时无 pstore/blk（12-14 才上）、device journal 已轮转（最早只剩 12-14 13:24）⇒ 未直接验证**（推断同型，标注为推断）。

## §3 当前 boot 无新复位的读数（12-15 13:27–13:43 两次取数）

| 时刻 | 读数 |
|---|---|
| 13:27:07（第 1 次） | `boot_id = c298aa27-9ff3-4fb8-9177-b9b0c7ccf45e`；`btime 1797298774`（09:39:34）；`uptime 13652.49` = 13:27:07−09:39:34 **精确一致**；`journalctl --list-boots` 仅 3 条（12-14 13:24 轮转残留），无 unclean 计数；`/var/log/pstore/` 最新 `20261215-093912`；`/var/log/elden-abl/` 最新 `1797298742-c298aa27.img`；`systemctl --failed` 空；电源：`ucsi…01 online=1 Charging`、`qcom-battmgr-usb online=1`、`bat 100 %/4433 mV` |
| 13:31:48 左右 | **计划内重启**（lane B HB 验证）：`CLEAN-STOP 2026-12-15 13:32:03 uptime=13948 boot_id=c298aa27-…`（powerlog 命中 1 条）；新 boot `49f3360c-428c-4b45-8cc9-e7d0d1c10fb2`，`btime 1797312738`（13:32:18，NTP 前早钟）；`/var/log/pstore/20261215-133148-console-pstore_blk-0`（294 214 B）；ABL `1797312697-49f3360c.img`；`elden-hb.service` active |
| 13:43:11（第 2 次） | `boot_id 49f3360c…`；`uptime 653.28`；`journalctl -b 0` 无 `corrupted or uncleanly`（计 0）；`systemctl --failed` 空；`fstrim.timer` LAST 仍 12-14 00:44:38 |

⇒ **09:39 → 13:43 之间没有硬复位；13:32 的这次是带 `CLEAN-STOP` 的计划内重启。**

## §4 逐假设判词（含本轮新证据）

| # | 假设 | 判词 | 依据（本轮读数） |
|---|---|---|---|
| H-A | 宿主关机 / USB VBUS 撤 + 失去充电 是硬复位的**触发/必要**条件 | **反对**（非必要、非充分） | 15 次硬复位 8 次在宿主 UP+USB 在位+充电（H1/H2/H6/H7/H8/H9/H10/H11，healthd `chg=u`）；12-12→12-13 整夜宿主 OFF 且 boot `8392ff4f` 存活 56 545 s 无复位；延迟 5.9–92.9 min 无聚类 |
| H-B | VBUS 撤后有**固定延迟/定时器**（某段时间后必复位） | **反对** | 上述 7 个延迟值无一重复/成群；同夜三复位间隔 21/47 min 与 41/34 min |
| H-C | 充电/充电器重协商（`input_current_limit` 切换、`charge-icl-fix`、ICL 跌落） | **无区分力**；仅 1/15 有近因 | R4：23:29:43.8 前 `online=1`、之后 `online=0`，全程无 `charge-icl-fix`；当前正常 boot（宿主在线）`charge-watch`/`charge-icl-fix` 也会反复改 ICL；12-11 22:45 前 7 条 `charge-icl-fix` + 角色切换是**唯一**近因事件（1.5 min 前）但仅此一次；H8/H9/H10/H11 等无该事件 |
| H-D | USB-C 角色切换（VBUS 撤 → 0.3 s 后 xHCI host 模式；dwc3 重新绑定） | **无区分力（不充分）** | R4 实测 `23:29:43.733 healthd st 2→3` → `23:29:44.097 xhci-hcd` 注册（在 pstore console uptime 17541.74 复核）；12-11 22:43:04 同型；但 VBUS 撤后角色切换是宿主机型的自然结果，12-12→12-13 夜（推断同型）无复位；E1–E3 前是否发生未直接验证（推断） |
| H-E | 夜间时段（23:35–01:31）/ 用户夜间用平板 | **无区分力** | 7/7 夜间复位都在宿主 OFF 窗、8/8 白天复位都在宿主 UP 窗 ⇒ 与 H-A 完全共线，现有数据分不开；另 `awake`：E1/E2=0、E3=1、R4=0 不一致 |
| H-F | 计划任务 | **反对为共同因子**；fstrim 单点待验 | 15 次里只有 E3 的 60 s 内出现定时任务（`fstrim.service` 00:44:38，早 22 s）；12-12 夜 `night-agents`（一次性 `OnCalendar=2026-12-12 00:32:00`，Persistent）两轮 00:32:00–00:40:19 / 00:57:37–01:12:52 与 H4/H5 相距 15m50s/18m04s；R4 的 00:00:02 日定时器组距 10m47s（r104 已判反对）|
| H-G | hub / agent 会话活动 | **沿用 r106 判词**（共同项、非因果） | 本轮扩充：E1–E3/R4 相邻会话 4/4；H4/H5 亦活跃（B0/B1，cov≈99 %/97 %）；但 H7/H8/H9/H11 复位前会话=0，H1/H2 无 hub。夜间带内「活跃」条件概率本来就高 |
| H-H | 电池低电/掉轨/热 | **反对** | 15 次最后电量 73–95 %、3941–4433 mV（VBAT 4040–4414 mV 同量级）；tmax 37.6–79.1 ℃ < 105 ℃ 关机；无 thermal trip；QCOM 硬看门狗「Linux 侧永久禁用」 |
| H-I | **AP 先静默死亡 → 固件/安全域看门狗或复位逻辑在 ~20–35 s 后拉 PS_HOLD**（`Reset by PSHOLD`+`Hard Reset`，APSS 零痕迹） | **支持（仍不知「谁」）** | 宿主 UP 的 8 次里 7 次在 USB 掉线前 5–30 s 出现 `NETDEV WATCHDOG: transmit queue 0 timed out`（设备不再发 NCM 帧，但总线上仍有 SOF ⇒ 电域还活）；12-11 用户目视「整机卡死 ~25 s 后复位」；E1–E3/R4 的「末条 probe/日志 → 新 boot」间隙 20–66 s 同量级；ABL 三行与干净计划重启逐字相同（无区分力，仅 VBAT 排低压） |

## §5 新假设 · 单变量检验

### H10（新，唯一 60 s 内命中的定时任务）：`fstrim.service` on ext4/UFS → E3
- **事实**：设备 `fstrim.timer` = `OnCalendar=weekly` + `AccuracySec=1h` + `RandomizedDelaySec=100min` + `Persistent=true`；`systemctl list-timers --all` LAST = **Mon 2026-12-14 00:44:38 CST**；`/var/lib/systemd/timers/stamp-fstrim.timer` mtime = **12-14 00:44**；root = `/dev/sda17 ext4 rw,noatime`（`/proc/mounts` 无 `discard`）。E3 的 probe 末行 00:44:56、journal 末条 00:45:00.816、`btime` 00:45:33 ⇒ **fstrim 触发 22 s 后 AP 死**。
- **限制（必须写明）**：weekly 定时器 4 夜里只在 12-14 这一次（上一触发应约 12-07；`stamp` 只有最后一次）⇒ 它**不能**解释另外 14 次硬复位；`journalctl -u fstrim.service` 已被轮转（`-- No entries --`）⇒ fstrim 实际跑了多久、跑了哪个 fs 都**未读到**。
- **单变量检验（持 `device-lock`，零破坏；设备空闲、宿主在线时可做）**：
  1. 回归臂：`systemctl start fstrim.service` 或 `timeout 300 fstrim -v /` × 10 轮（每轮前记 `boot_id`/`uptime`/`probe` 末行，轮间等 30 s）；
  2. 对照臂：同宿主机型、同 10 轮 × 300 s 空转（不 fstrim）；
  3. 判据：`boot_id` 换新（且无 `CLEAN-STOP`）在 fstrim 臂 ≥2/10 而对照臂 0 ⇒ 支持；两臂 0 ⇒ 反对（并记录 fstrim 实际耗时以估「AP 死在 fstrim 第几秒」）。
  4. 若不做实验，至少要等下一个周一 00:00–01:40（12-21）看是否再撞上停靠复位——但那是观测，不是检验。

### 其它可做的单变量（沿用 r106/T134 待办，不重开）
- **角色切换/VBUS 撤**（H-D）：需要人做一次「拔 USB 线 / 关宿主」对照（持锁、有 `boot_id` guard、记 `probe` 与 `pstore`），10 轮；判据 = 撤 VBUS 后 30 min 内复位率（背景 ≈ 每夜 0–3 次）。
- **night-agents / hub 会话**：r106 §4 第 2 条（纯读会话 60 min vs 空置 60 min）仍是最廉价的单变量。

## §6 给 lane B（RESET-INSTRUMENT）的埋点必需字段（≤10 项，死前 10–30 s）

> 依据 §2.1：**AP 静默 → 固件复位 20–35 s**（宿主 UP 时可由 `NETDEV WATCHDOG` 看到起止）。⇒ 心跳每 **5 s** 一条、单行 ≤200 B、**直达 `/dev/kmsg`**（console → `pstore/blk` console 归档；勿走 journald 缓冲，勿自激，参见 `PITFALLS #928`/`reports/pstore-blk-console-storm-20261214.md`）；每条带前缀 `elden-hb:`。死前 10–30 s 应能拿到 **2–6 个点**，并能用「最后一条心跳时刻」与「`btime`−20~35 s」互校出静默起点。

| # | 字段（键名） | 取值来源 | 判什么 |
|---|---|---|---|
| 1 | `up=`（CLOCK_BOOTTIME 秒，2 位小数） + `ts=`（epoch 秒） | `/proc/uptime` + `date +%s` | 钉死死亡窗口；与宿主 journal / USB drop 跨机对表 |
| 2 | `load1` / `nr_running` / `nr_threads` | `/proc/loadavg` 前 3 段 | H4 负载；判断是「满载瞬间死」还是「空闲死」 |
| 3 | `cpu_mhz`（每簇 max `scaling_cur_freq`） + `online_cpus` | `/sys/devices/system/cpu/cpu*/cpufreq/scaling_cur_freq`、`online` | 降频/热保护/核掉线的前兆 |
| 4 | `tmax_c` + `tmax_zone`（最热 zone 名） | `/sys/class/thermal/thermal_zone*/{temp,type}` | 会不会是 70 ℃ 被动 trip/105 ℃ 关机的近因（H-H） |
| 5 | `bat=`（`capacity%` / `voltage_now` / `current_now` / `status`） | `/sys/class/power_supply/qcom-battmgr-bat/*` | 低压/掉轨/放电速率 |
| 6 | `vbus=`（`online` / `voltage_now` / `input_current_limit` / `current_max` / `usb_type`） | `/sys/class/power_supply/qcom-battmgr-usb/*` | H-C 充电重协商（ICL 跌落/撤销） |
| 7 | `ucsi=`（`.01/.02 online+status`） | `/sys/class/power_supply/ucsi-source-psy-pmic_glink.ucsi.0{1,2}/*` | 充电器在位状态（PD/SDP 切换） |
| 8 | `usb_role=`（`host`/`device`，udc state，gadget 是否 bound） | `/sys/class/udc/*/state`、`/sys/class/usb_role/*/role`（或 `lsusb` 有无 xHCI 注册） | H-D 角色切换事件与复位的时间差 |
| 9 | `awake=`（屏/背光亮否） + `last_input_age_s`（最近 input 事件秒数，可来自 `/proc/interrupts` 或 input 事件计数） | 背光/显示器状态、输入计数 | 用户是否正在操作（H-E）；区分「有人碰」与「静置」 |
| 10 | `hub=`（活跃会话数 / 最近会话条目 age / 最近 spawn age） | 读 `~xuqianhui1001/.pi/agent/sessions/**.jsonl` mtime 或 `hub-tick.log` 的最新行 | H-G agent 活动；与心跳同刻比较 |

- 加分（若预算允许）：`blocked`（`/proc/stat` 的 `procs_blocked`）或 `/proc/pressure/{cpu,io,memory}` 的 `some avg10`（判挂死前兆）；`mem_avail_mb`。
- **必须保留的另两件事**（非字段但同属可判性）：① 心跳服务自身 **不写盘、不做 syscall 重活**（避免自激/风暴）；② 每次开机后 `elden-hb` 的「第一行」与 `pstore` 里「上一 boot 的最后一行」之间应有可算的缺口（`up_last_hb` 与 `btime_prev + 20..35 s`），这就是「静默期」长度。

### 未取证边界（本轮到这儿封顶）

1. **「谁拉低 PS_HOLD」**：TZ / AOP / Gunyah hyp 侧日志本机无入口（沿用 12-14 §2.1）。
2. **E1/E2 的 ABL logfs 块已被后续启动覆盖**（只剩 E3/R4 的 `PSHOLD`+`Hard Reset` 三行），「15 次同源」是形态一致性推断。
3. **E1/E2/E3、H3/H4/H5 的充电状态、角色切换、VBUS 撤的精确时刻**：device journal 已轮转（`/var/log/journal` 最早只到 12-14 13:24，仅留 75 MB/文件）；当时无 `pstore/blk`（vk209 于 12-14 才上）；宿主关机窗 `/var/log/elden-serial` 无行 ⇒ 只能按「同一宿主机型」推断。
4. **H1（12-11 10:08）的串口/healthd 数据**：`ttyACM0.log` 只剩 `.1/.2/.3/.4.gz`（最早覆盖 12-11 13:45）⇒ H1 的充电读数缺。
5. **H1–H11 里哪些是「非计划」不可证**：无 `CLEAN-STOP` 只证明 unclean；白天刷机/计划 panic 测试同样 unclean（12-14 18:35/18:37 已证）。只有 H2（用户目视）与 E1–E3/R4 有前报的定性佐证。
6. **宿主 4 次「关机」的原因**：`last -x` 全 `crash`（无 shutdown 记录、无 suspend）⇒ 是被断电还是按电源键未取证；每天 06:00 自动开机的原因（BIOS RTC alarm？）未取证。
7. **宿主侧没有**「VBUS 撤」的时刻记录（宿主断电后无 journal）：只有平板侧 `healthd st 2→3` / `xhci-hcd` 提供 **R4 一次**的毫秒级时刻；其余用宿主 journal 末条近似（误差 ≤5 s）。
8. 设备 `fstrim.service` 那次跑的实际耗时/对象不可读（journal 已轮转；`/var/log` 无记录）。

## §7 指针 / 原始件

- 原始件目录：`out/reboot-r108-correlation/`（镜像一份到 `reports/artifacts/reboot-r108-correlation/`）
  - `01-device-readonly.{sh,out}`：boot_id/btime/uptime、`journalctl --list-boots`、powerlog、pstore 目录、ABL 目录、probe 尾、power_supply 全字段、timedatectl、failed units
  - `02-device-readonly.{sh,out}`：`/var/log` 与 `dmesg-<boot_id>.txt` 清单、R4 pstore console 的 charge/usb 行、probe 边界（up= 回落全表）、boot 0 unclean 计数、/var/crash
  - `03-device-readonly.{sh,out}`：`systemctl list-timers --all`、cron 目录、`night-agents.sh` 与 unit、night-agents 日志清单、user timers、journal `--header`、probe 12-12 00:50–01:35 切片
  - `04-device-readonly.{sh,out}`：night-agents 的 `summary.log`/`last-status.txt`/`median.log` 头、`target_epoch`、fstrim/elden-crash-rotate/elden-resource-sample/charge-watch/probe/powerlog 单元原文
  - `05-device-readonly.{sh,out}`：`charge-watch.sh` 全文（sag guard/ICL 逻辑）+ 运行态
  - `06-device-readonly.{sh,out}`：kdump meta、boot 0 kdump-load/pstore-catch、ABL meta、复读 boot_id/btime/uptime
  - `07-device-readonly.{sh,out}`：13:32 计划重启后的状态（`CLEAN-STOP` 含 `c298aa27` 1 条、pstore/ABL 新件、boot 0 unclean=0）
  - `08-device-readonly.{sh,out}`：`findmnt /`（ext4/无 discard）、`/var/lib/systemd/timers/stamp-*`、`fstrim.timer` 原文、journal fstrim（无）
  - `10-host-facts.txt`：宿主 `journalctl --list-boots`/`last -x`/各 boot 首末行/关机目标计数/suspend 计数/平板 USB 时间线/串口 `serial closed/open` 墙钟/宿主 fstrim 与定时器
  - `hard-reset-correlation.tsv`：§2 表机器可读版
- 前情：`reports/reboot-investigation-20261214.md`、`reports/reboot-investigation-20261215.md`、`-b.md`、`reports/reboot-investigation-hub-20261215.md`、`reports/abrupt-reset-20261211-2244.md`、`TASKS/next/T134.md`、`PITFALLS #926/#927/#928/#935`
- 回执：`reports/artifacts/r108/RESET-CORR/receipt.md`
