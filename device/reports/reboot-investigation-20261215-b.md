# 整机硬复位增量调查（B）— 2026-12-15 00:10:49 复位后续

> 上位：`reports/reboot-investigation-20261215.md`（结论：00:10:49 硬复位，非 panic/非掉电；ABL `Reset by PSHOLD`+`Hard Reset`；APSS 三路阴性）。
> 本轮目标（只做增量）：① 触发者可证伪候选逐项排查（journal 末刻 / USB gadget 角色切换供电 / 充电热 / DPU-DSI-SPI / phoc 用户态 / 定时任务，对比 12-13 E1–E3 与已知干净重启样本）；② `abl-current-logfs.img` 全文解析（不只三行）；③ ABL dump 裁剪修复在下次启动的留存验证。
> 边界：设备操作全程 `device/scripts/device-lock.sh` + `timeout -k`；不改内核/槽位、不刷机、不写代码；写面 `reports/reboot-investigation-20261215-b.md` + `out/reboot-inv-20261215-b/**`。
> 原始件与命令对应表：`out/reboot-inv-20261215-b/`（`COMMANDS.md`、`SHA256SUMS`）。
> **本轮做过一次计划内重启**（09:39，`systemctl reboot`，持 device-lock，未动槽位/未写内核盘）——用于 ③ 验证，设备确认空闲后执行（见 §4、§6）。

## §0 一页结论

1. **触发者：本轮把 APSS/外设侧的所有候选逐项压到「反对」或「无区分力」，未找到新的可指认触发者；结论仍停在「硬复位，具体复位方在固件/安全域侧」。** 没有任何一项在死亡窗口前出现「新事件」。
2. **主要校正（对 `reports/reboot-investigation-20261215.md` §0）**：死前电池 **不是「充电中」而是「放电中」**（`healthd st=3 chg=` 是 discharging；充电时为 `st=2 chg=u`，见当前 boot 实测与 §1 候选 4）。原因 = 宿主 PC 于 23:29:18 关机 → USB 掉线/停止充电 23:29:43 → 之后 41 min 纯电池供电（95%、4.39 V、29 ℃，健康，不构成掉电）。**「非掉电」结论不变，但原因链要改**。
3. **末条 journal `tailscaled netcheck usb0` 是 5 min 周期广播（9 次，~5m10s 一次），不是事件**；`as-client cannot connect` 每 ~6 s 一次。两者都只是「最后一眼还活着的采样」。
4. **ABL full 解析（65012 B / 523 行）无新增触发线索**：唯一有信息量的差异字段是「启动瞬间 USB/充电器是否在位」（`usb: chgr - SDP_CHARGER` + `ConnectSts : Attach ... UFP` + `ICL final 1000mA` vs dead/E3 的 `usb: ldr` + `ICL final 0mA`），由宿主离线解释，**不是故障指示**。`PM: Reset by PSHOLD`/`Hard Reset`/`KeyPress:0`/`HW Wdog Setting from PCD: Enabled`/`Reset notification not located` 在硬复位与干净计划重启样本里逐字相同。
5. **重要陷阱（新发现）**：8 MiB logfs 镜像里不止 1 份日志，而是 **10 个 64 KiB 槽位**：slot0 = 本次启动（本机 serial 0x…5a7fd29739 / 16+512 / slot_b / UEFI 260611），**slot1..9 是另一台 12+256 设备的静态出厂残留**（ECID 0x045AC096892B、HWID SM8750P_12+256_12、slot_a、UEFI 250606；其中 slot5 是 `Reset Type: Shutdown` + `KeyPress:258`）。4 个镜像里 slot1..9 的 sha256 两两一致 ⇒ **绝不能当成本机历史启动/复位记录**（否则会读出「9 次历史复位」的假象）。
6. **③ ABL dump 修复已上机验证通过**：计划内 `systemctl reboot` 后，`abl-dump.service` 写入 `1797298742-c298aa27.img`（8 388 608 B），**只删掉最旧的 `1797180333-0ce0f586.img`**、其余 19 份不动、总数保持 20、`systemctl --failed` 空。同时再次确认计划内重启的 ABL 仍是 `PSHOLD + Hard Reset`（`PITFALLS #926` 仍成立）。

## §1 候选触发者逐项排查（支持 / 反对 / 无区分力）

对象 boot_id = `a487450660f44f259054ac231aadf81f`（18:37:22 → 00:10:49，20 007 s）。各条原始输出在 `out/reboot-inv-20261215-b/journal-*.txt`。

| # | 候选 | 判定 | 证据（原始读数） | 产物 |
|---|---|---|---|---|
| 1 | 最后一条日志 `tailscaled netcheck: DetectCaptivePortal(found=true,ifName=usb0)` @ 00:10:49.480 | **无区分力**（周期噪声） | 该 boot 共 **9 次**，约每 5m10s：18:38:15(dlh1001)、23:34:55(usb0)、23:40:03(lxcbr0)、23:45:15(dlh1001)、23:50:18(found=false)、23:55:26(dlh1001)、00:00:35(usb0)、00:05:42(found=false)、**00:10:49(usb0)**。末条只是周期点落在死亡窗口；E1 前 4 s 也有同款（23:35:23 usb0） | `journal-netcheck-panic.txt`、`journal-usb.txt` |
| 2 | `as-client cannot connect TCP 192.168.7.9:65530`（每隔 ~6 s） | **无区分力** | 该 boot 431 条，最后 00:10:47.885；E1/E2/E3 末条同为该行（12-13 23:35:27 / 23:57:26 / 00:45:00.816） | `journal-last-250.txt`、`out/reboot-inv-20261214/raw/journal-tail-boots.txt` |
| 3 | USB gadget / 角色切换 / 供电 | **反对**（无近因事件；唯一变化在死前 41 min 且由宿主机造成） | 整个 boot 只有 **1 次** xhci 重新枚举：23:29:44（13 行 xhci/hub；`dwc3` 命中 0）；同一秒 23:29:43.8 `healthd st=2 chg=u` → `st=3 chg=`。宿主 journal 该晚 boot 末条 = **12-14 23:29:18**、下一次开机 12-15 06:00:03（`journalctl --list-boots`）⇒ 是**宿主机关机导致 USB/VBUS 掉线**。末 41 min 无任何 usb/xhci/gadget 事件。ABL：dead 启动日志无 `usb: chgr`/`ConnectSts : Attach`（只有 `usb: ldr, 0x2e2`），两个干净样本有 `SDP_CHARGER`+`UFP DEVICE Mode` | `journal-usb.txt`、`journal-misc-candidates.txt`、ABL diff §2.1 |
| 4 | 充电 / 电池 / 热 | **反对**（数值健康，无跳闸） | 23:29:43 起放电 41 min；末次 healthd 00:10:27 `l=95 v=4391 t=29.1 h=2 st=3 c=-678000 chg=`；ABL `VBAT: 4373mV`（E3 4040 / clean 4414 同量级）。tmax：末次 69.9 ℃ 只是 probe 采样尖峰；该 boot `tmax≥60 ℃` **28 次**、最高 82.2 ℃（18:xx），12-13 E1/E2 42.6/37.6、E3 67.6、干净 boot 也常见 68–73 ℃；trip = 70 ℃(被动)/105 ℃(关机)；内核无 thermal/trip 告警（54 条命中全是 `sensors[` 开机枚举） | `journal-kernel-last-250.txt`、`journal-falsepositive-check.txt`、probe 解析（§5） |
| 5 | DPU / DSI / SPI / 面板 | **反对** | `drm:dpu` 全 boot 5 行：1 行 init + **23:11:20** 两对 `vblank timeout: 400000`/`wait for commit done returned -110`（距死 59 min）；面板/SPI 重初始化只在 23:29:43 与 23:32:15（两次，距死 38 min 以上）；**23:34:22 短按电源键关屏**后至死零 `msm_dsi/novatek/spi` 日志；probe `mdss_irq=25714 dsi_irq=129 spi_irq=3637` 自屏灭后恒定（最后 ~36 min 零增量），`dpu=4 vbl=2` 恒定 | `journal-dpu-dsi-spi.txt`、probe |
| 6 | phoc / 用户态 / agent 活动 | **反对**（无崩溃/无重启请求；有未识别的后台网络活动，无因果证据） | phoc 进程全程存活（probe `phoc=1` 到末行）；无 `reboot.target`/`systemd-shutdown`/`sysrq`（唯一 sysrq 命中 = 开机时 Android init 写 `/proc/sys/kernel/sysrq` 失败）；无 OOM（0）；`Power key pressed short` 共 3 次：23:11:25 / 23:32:15 / **23:34:22**（最后距死 36 min，之后无）；`spawn pi` 最后 23:53:32、`reap/exit` 23:56:02；交互 sudo 23:51:31–23:53:19（读 mihomo config）后无；00:00:31 `crontab LIST`、00:01:19 wpa scan reject、00:03:59 dnsmasq RTR-ADVERT、00:07:33 conf2-system inotify。**待记**：mihomo 记录 7 条 `git-remote-http`/`curl` (uid 1001) → boringssl.googlesource.com 代理超时（23:54:05、23:54:58、23:56:04、00:08:52、00:08:57、00:09:36、00:09:46、00:09:56），来源未识别（后台 git/curl 重试，只有网络超时，load1 末值 0.83） | `journal-user-units.txt`、`journal-powerkey-sleep.txt`、`journal-net-git.txt`、`journal-final-counts.txt` |
| 7 | 定时任务 | **反对** | 00:00:02 定时器组：`dpkg-db-backup`、`elden-crash-rotate`（`mode=apply total=731.2 MiB` → `删除 0 组`）、`fake-hwclock-save`（距死 10m47s）；随后无 timer 到 00:10:49；`/etc/crontab` 仅 17 * * * *(hourly) / 6:25 / 6:47 / 6:52，`/etc/cron.d` 仅 `e2scrub_all`，**用户无 crontab**；下一个 timer 是 00:26 的 tmpfiles-clean（未到） | `journal-final-7min-nonnoise.txt`、`cron-and-bootprobe.txt`、`device-overview.txt` |
| 8 | 内核 panic / OOM / watchdog | **反对（观测口径内，沿用上轮）** | 末 11 min（00:00–00:11）`-k` 除 healthd 外**零消息**；全 boot `panic|Oops|BUG:|Call trace` 6 条命中全为 boot 行（`printk: debug`、cmdline、kdump-load 描述、pstore_blk 注册）；pstore/blk console 末行 uptime 19985 s 的 healthd；kdump 该 boot 已装载且 `/var/crash` 无新件 | `journal-falsepositive-check.txt`、`postboot-extra.txt` |
| 9 | 长按电源键 | **无区分力 / 弱反对** | ABL `KeyPress:0, BootReason:0` + `ButtonsDxeTest: Keypress SDAM data payload 0` 在 dead / E3 / 2 个干净样本**逐字相同** ⇒ ABL 读的是 boot 时 SDAM 按键载荷，不记录复位瞬间；PON `reason1..3=0 rt_sts=0x10` 与干净样本同（H55 未做）。只能说死前 36 min 内核未记录任何电源键事件 | ABL diff、`reports/reboot-investigation-20261215.md` §2.4 |
| 10 | 固件 / 安全域（TZ / AOP / Gunyah hyp）硬复位 | **仍不可判（剩余唯一自洽解释）** | ABL `Reset by PSHOLD` + `Hard Reset` + `ddr_init=1 cold boot` + 无 CLEAN-STOP + APSS 三路阴性 + 用户态死前 4 s 仍健康。本轮 ABL full 解析未给出额外可区分字段；`HW Wdog Setting from PCD : Enabled`、`Reset notification not located, Status:Not Found` 在所有样本（含干净计划重启）都有 ⇒ 无区分力 | §2、§3 |

**净结果**：除候选 10（结构性盲区）外，全部候选在死亡窗口前 36 min 内没有任何新事件。**没有可证伪触发者被新证据支持。**

## §2 ABL logfs 全文解析与对照（`out/reboot-inv-20261215/abl-current-logfs.img`）

解析命令：`uefi/mu-silicium/scripts/abl-log.sh -i out/reboot-inv-20261215/abl-current-logfs.img` → `out/reboot-inv-20261215-b/abl-full-clean.txt`（65 012 B / 523 行，= 65536 B 带 CR）。

### 2.1 四个样本的归一化全文 diff

样本：`dead_00:11`（本轮复位后的启动）、`clean_11:19`（12-14 11:19 计划重启后的启动，`1797218378-87f95589`）、`e3_00:45`（E3 后的启动，`1797180333-0ce0f586`）、`planned_09:39`（本轮 09:39 计划重启后的启动，`1797298742-c298aa27`）。
归一化（数字→N、hex→0xH）后做 diff，**唯一有信息量的差异**：

| 字段 | dead_00:11 | e3_00:45 | clean_11:19 | planned_09:39 |
|---|---|---|---|---|
| `PM: Reset by PSHOLD` | 有 | 有 | 有 | 有 |
| `PM: Reset Type` | Hard Reset | Hard Reset | Hard Reset | Hard Reset |
| `PM: ICL final` | **0mA** | **0mA** | **1000mA** | **1000mA** |
| `usb: chgr - SDP_CHARGER` | 无（`usb: ldr, 0x2e2`） | 无（`usb: ldr, 0x2e2`） | **有** | **有** |
| `ConnectSts : Attach, Data Role : UFP (DEVICE Mode), Lane : CC2` | 无 | 无 | **有** | **有** |
| `PM: Loader dbc skipped. VBAT` | 4373 mV | 4040 mV | 4414 mV | 4401 mV |
| `KeyPress:0, BootReason:0` | 有 | 有 | 有 | 有 |
| `ButtonsDxeTest: Keypress SDAM data payload 0` | 有 | 有 | 有 | 有 |
| `HW Wdog Setting from PCD : Enabled` | 有 | 有 | 有 | 有 |
| `Reset notification not located, Status:Not Found` | 有 | 有 | 有 | 有 |
| `ddr_init = 1 cold boot` | 有 | 有 | 有 | 有 |

> 读法：`usb: chgr`/`ConnectSts Attach`/`ICL 1000mA` 只表示**启动那一刻** USB-C 口有 UFP/充电器接入且 ABL 充电路径在跑（干净样本时宿主在线）；dead/E3 启动时宿主离线 ⇒ 电池供电（`usb: ldr`，`ICL 0mA`）。**不是异常复位指纹**。`PM: PM_DT_PARSING_ERR: charger/display/sw-config` 在四个样本都有（固定噪声）。
> 其余 diff 全是计时数字（`D - N - …` 微秒字段）与 `[LCM]`/`I2CHapticDxe` 输出顺序。**全文没有 reset reason / PMIC fault / USB fault / charger fault / PON 值的新字段**——XBL/ABL 日志面到这里封顶。

### 2.2 其它可读位（非差异）

- 头：`PBL Patch Ver: 15`、`CPBL HW INIT` 0.5 ms 级正常、`UEFI Ver 6.0.260611.BOOT.MXF.2.5.1-00240.1-PAKALA-1`、`Chip ECID 0x045A7FD29739`、`HWID SM8750P_16+512_13`；`Booting from slot (_b)`、`avb_slot_verify … Public key used to sign data rejected`、`VB2: boot state is: orange`（本机一贯的解锁态，非新异常）。
- `PM: PM_DT_PARSING_ERR: charger/display/sw-config`、`PM: PSI: b0x0D_v0x63 OTP: v0x0D`、`PM: Get RID from SDAM: 100000`、`PM: Battery ID: 100000 Ohm`、`PM: CHG Init # SPMI Transn: 56`：四样本一致。
- 无任何 `Wdog` 触发记录（只有 `HW Wdog Setting from PCD : Enabled` 与 `boot_wdog_disable_check`）；`Reset notification not located` 与 12-11 报告结论一致（不能当异常标记）。
- `ButtonsDxeTest: Keypress SDAM data payload 0`、`KeyPress:0, BootReason:0` 在四样本全 0。

### 2.3 logfs 的 10 槽位残留（新发现的取证陷阱）

8 MiB 镜像的 FAT12 根目录只声明 1 个文件（`UEFILOG1.TXT`，65536 B，从 cluster 2 = offset 28672 起），但镜像中实际有 **10 份** 65 536 B 对齐的 `Format: Log Type` 日志块（offset 28672 + k·65536，k=0..9）：

| 槽 | 内容 | 本机校验 |
|---|---|---|
| slot0 | 当前 boot 的 ABL 日志（本机 serial `…5a7fd29739`、ECID `0x045A7FD29739`、`SM8750P_16+512_13`、slot `_b`、UEFI 260611） | 4 个镜像各不相同（随启动变化） |
| slot1..9 | 另一台 **SM8750P_12+256_12**（ECID `0x045AC096892B`、slot `_a`、UEFI `250606`）的 9 份旧日志；slot5 为 `Reset Type: Shutdown` + `KeyPress:258` + `Keypress SDAM payload 1` | **4 个镜像里 slot1..9 的 sha256 完全一致**（`5fa4b089… / 94440851… / 3e14a10f… / f6786c66… / 6e44ce09… / 8f9a363d… / c6c04291… / 1b93fed9… / ff049227…`）⇒ 静态出厂残留 |

⇒ **用途/警告**：读 ABL 镜像必须只取 **slot0（或直接用 `uefi/mu-silicium/scripts/abl-log.sh -i`，它按 FAT 链只读 UEFILOG1.TXT=slot0）**；不要扫全文找历史，否则会把另一台 12+256 机子的槽位读成本机「9 次历史复位」。本轮在 4 个镜像（`abl-current-logfs`、`abl-clean-87f95589`、`abl-e3-0ce0f586`、`abl-planned-1797298742`）上得到同一结论。

## §3 与 12-13 E1–E3 / 干净重启样本的逐项对照（阴性对照）

| 读数 | E1 (12-13 23:35:36) | E2 (23:57:31) | E3 (12-14 00:45:03) | **本轮 12-15 00:10:49** | 干净样本 E0 (12-13 20:34:23) / 12-14 11:19 / **12-15 09:39（本轮计划重启）** |
|---|---|---|---|---|---|
| 类型 | 硬复位 | 硬复位 | 硬复位 | **硬复位** | 干净（`reboot.target`+`systemd-shutdown`+powerlog `CLEAN-STOP`） |
| 末条 journal | as-client 23:35:27（+3.7 s 内 netcheck 23:35:23） | as-client 23:57:26 | as-client 00:45:00.816 | as-client 00:10:47.885 + magicsock 00:10:49.15 + netcheck 00:10:49.48 | `Journal stopped`（E0）；本轮 09:39:19 `systemd-shutdown` / `Journal stopped` |
| 无 CLEAN-STOP | ✓ | ✓ | ✓ | ✓ | 有 CLEAN-STOP（E0 20:34:23；12-14 15:46/16:15；**本轮旧 boot 09:39:19 uptime=34089**） |
| 屏幕 | 灭 | 灭 | **亮** | **灭**（23:34:22 起） | 亮/灭皆有（非判据） |
| tmax(末次) | 42.6 ℃ | 37.6 ℃ | 67.6 ℃ | **69.9 ℃**（该 boot ≥60 ℃ 28 次，max 82.2 ℃） | 常见 68–73 ℃ 尖峰 ⇒ 无区分力 |
| 电池/电压 | 86% / 4171 mV | 83% / 4168 mV | 73% / 4041 mV | **95% / 4391 mV（放电 `st=3`）** | 充电 `st=2 chg=u` |
| ABL 复位行 | —（被覆盖） | —（被覆盖） | PSHOLD + Hard Reset | PSHOLD + Hard Reset | 同样有 PSHOLD + Hard Reset（12-14 11:19、本轮 09:39 实证）⇒ 无区分力 |
| ABL VBAT | — | — | 4040 mV | 4373 mV | 4414 / 4401 mV |
| ABL charger/USB attach | — | — | 无（`usb: ldr`, ICL 0mA） | 无（`usb: ldr`, ICL 0mA） | 有（`SDP_CHARGER`+`UFP`, ICL 1000mA） |
| 宿主在线？ | 否（23:29:38 末条） | 否 | 否 | **否（宿主 23:29:18 关机 → 06:00:03 开机）** | 11:19 / 09:39 时在线 |
| PON reason | — | — | 0x0 / rt_sts 0x10 | 0x0 / rt_sts 0x10 | 0x0 / rt_sts 0x10（与上轮同） |
| 内核 panic/oops | 无 | 无 | 无 | 无（末 11 min kernel 除 healthd 零消息） | 无 |

**对照能证明的**：① 「干净 vs 硬」判据（CLEAN-STOP + journal 关机序列）在 E0/计划重启上为阳性、在 4 次硬复位上为阴性——本轮计划重启（09:39:19 `CLEAN-STOP` + `Journal stopped`）又新增一个阳性对照；② 「ABL 的 PSHOLD/Hard Reset」在计划重启上同样出现——`PITFALLS #926` 口径再证；③ 充电/温度/屏幕状态都不构成区分：E3 亮屏 67.6 ℃、本轮灭屏 69.9 ℃、E1/E2 灭屏 38–43 ℃ 都同样复位；④ 宿主离线是 4 次共同的**背景条件**（无法用 USB 断开来钉复位瞬间，12-11 报告同款限制），但 E0 之后的 12-13 20:34 干净重启、12-14 11:19 干净重启、本轮 12-15 09:39 干净重启**宿主都在线**——所以「宿主在线/离线」也不能排除或证明，只说明历次硬复位都没赶上宿主在线可观测窗口。

## §4 ③ ABL dump 裁剪修复验证（一次计划内重启）

### 4.1 前置（设备空闲判定，`out/reboot-inv-20261215-b/device-idle-check.txt`）

- `device/scripts/device-lock.sh --status` = `free`；设备侧只有本 lane 的 root ssh（192.168.7.9）+ 空闲的 `seat0/tty7` phosh 会话（`w` 空闲 9h38m）；`load average 0.06–0.13`；`systemctl --failed` 空；droidloomd active；probe `awake=0`。无其他 agent 会话/命令。
- 设备侧实际单元名 = **`abl-dump.service`**（不是 `elden-abl-dump.service`；T134/report 里的 `elden-abl-dump.service` 是文档漂移——`systemctl list-unit-files | grep abl` 只有 `abl-dump.service enabled`；`ExecStart=/usr/local/sbin/elden-abl-dump.sh`；脚本 sha `f89932a71c5e4bb6965db879b702be00624a7854ff298ace6d7b8eb9d2b6b1b6`）。
- 重启前（`preboot-state.txt`）：boot_id `0eebe23a-a91d-44cc-bba2-935b0abc4fb2`、btime `1797264669`、uptime-s `2026-12-15 00:11:09`、uname `7.4.0-rc6-debug-vk189-suspend-rustbinder-gecf6cff7cb06`、`/boot/Image` sha `0a55e52c…8024d8`、cmdline `androidboot.slot_suffix=_b`；`/var/log/elden-abl/` 20 个 `.img`（最旧 `1797180333-0ce0f586.img`，最新 `1797225872-290a89c0.img`）。

### 4.2 动作与结果

- 动作（持锁）：`device/scripts/device-lock.sh bash -c 'ssh root@192.168.7.1 "logger -t LANE-B-planned-reboot …; sync; systemctl reboot"'`；设备 33 s 后回来。
- 重启后（`postboot-state.txt` / `postboot-extra.txt` / `abl-trim-diff.txt`）：
  - boot_id `c298aa27-9ff3-4fb8-9177-b9b0c7ccf45e`、btime `1797298742`、`uptime -s 09:39:02`；uname 与 `/boot/Image` sha **与重启前逐字相同**（`0a55e52c…8024d8`）；cmdline 仍 `slot_suffix=_b`（未动槽位/未写内核盘）。
  - `abl-dump.service` 在 09:39:12 `wrote /var/log/elden-abl/1797298742-c298aa27.img (8388608 B) meta=…/1797298742-c298aa27.meta`，code=exited status=0。
  - 名单差：`removed=['1797180333-0ce0f586.img']`、`added=['1797298742-c298aa27.img']`；`.img` 总数 20 → 20；**只裁最旧、新件留存**（旧实现会删新件）。其余 19 份全保留（含同名 btime 的 5 个 `1797225872-*`）。
  - `systemctl --failed` 空；`pstore-catch` 正常归档新 console `20261215-093912-console-pstore_blk-0`（329 959 B）。
  - `/root/powerlog.txt` 新增 `CLEAN-STOP 2026-12-15 09:39:19 uptime=34089 boot_id=0eebe23a…`（旧 boot 的干净关机标记；例证判据的另一条腿）。
  - 新 `.img` 解析（`abl-planned-1797298742.clean.txt`）：`PM: Reset by PSHOLD` + `Reset Type: Hard Reset` + `VBAT 4401mV` + `ICL final 1000mA` + `usb: chgr - SDP_CHARGER` + `ConnectSts : Attach … UFP` + `KeyPress:0, BootReason:0`；slot1..9 仍为同一静态残留 → 再证 §2.1 / §2.3。
- 注意：本次裁剪删掉的 `1797180333-0ce0f586.img`（E3 后那次启动的 ABL 原件）已在本轮开始时备份到 `out/reboot-inv-20261215-b/abl-e3-0ce0f586.img`（sha `0916dc95…`），未丢证据。
- 重启后健康：uptime 4 min、load 0.45、`systemctl --failed` 空、`loginctl` seat0 会话恢复（tty7）、`droidloomd` active、`pgrep -x phoc` 在（1915）、`healthd st=2 chg=u`（宿主在线，恢复 USB 充电）。

## §5 probe 读数（`out/reboot-inv-20261215/probe.log`，本地解析）

- dead boot 末 35 点（00:05:06–00:10:49）：`mdss_irq=25714 dsi_irq=129 spi_irq=3637` 全程不变；`dpu=4 vbl=2`；`phoc=1`；`awake=0`；`load1` 0.91→0.83；`tmax` 37–39.6 ℃ 为主，末 3 点 58.0/57.6→40.3/41.9→68.8→**69.9 ℃**。
- `tmax≥60 ℃` 频次：本 boot 28 次（max 82.2 ℃，在 18:xx），12-13 E3 boot 22 次（max 76.0），E1 boot 16 次（max 71.0），E2 boot 5 次（max 81.5），当前 boot 14 次 → 69.9 ℃ 并不异常，且未到 70 ℃(被动)/105 ℃(关机)，内核无 trip 日志。
- 屏幕自 23:34:22（短按电源键）后 `awake=0` 至死（36 min），与 DSI/SPI 零活动互证。

## §6 校正 / 文档漂移 / 缺口

**校正（上一轮报告）**
1. `reports/reboot-investigation-20261215.md` §0/§2 写「95%、4.391 V、29.1 ℃、**充电中**」→ 实为 **放电中**（`st=3 chg=`；`c=-678000` 负值；充电时实测 `st=2 chg=u`，如 09:42 `c=+413mA`）。原因 = 宿主 23:29:18 关机带走 USB；电池仍健康，不改变「非掉电」结论。
2. 该报告/T134 的单元名 `elden-abl-dump.service` → 设备上是 **`abl-dump.service`**（`ExecStart=/usr/local/sbin/elden-abl-dump.sh`）；脚本文件名才是 `elden-abl-dump.sh`。
3. 「末条 journal = netcheck usb0」易被读成事件 → 它是 ~5m10s 周期（9 次清单见 §1）。

**缺失证据 / 不能下的结论**
- 触发者依旧不可判：APSS 三路 + ABL 全文 + 本轮全候选排查都无新支持；剩余解释仍指向固件/安全域（TZ/AOP/hyp）或未建模的 SoC 内部复位路径。若要再进一步需 XBL/TZ/hyp 侧日志面（本机无通道）或人工可控复现（充电插拔/角色切换作为单变量，归 H55 这类人工样本）。
- mihomo 里 7 条 `git-remote-http`/`curl` 到 `boringssl.googlesource.com` 的代理超时（uid 1001，00:08:52–00:09:56）**来源未识别**（后台 git/curl 重试，只是网络超时）；无因果证据，但列此待查（可能只是某个后台 clone/update）。
- H55 长按电源键样本仍缺；PON reason 对所有硬复位/干净样本目前都给 `0x0`/`0x10`（无区分力）。
- 本轮计划重启新增了一个已知干净重启样本（boot `c298aa27`，09:39）；旧 boot `0eebe23a` 从此刻起在 powerlog 有 CLEAN-STOP（不再是"未关机"状态），后续调查引用请以 09:39 为界。

## §7 原始件清单（`out/reboot-inv-20261215-b/`）

- `COMMANDS.md`（命令↔产物）、`SHA256SUMS`
- journal：`journal-last-250.txt`、`journal-kernel-last-250.txt`、`journal-usb.txt`、`journal-dpu-dsi-spi.txt`、`journal-user-units.txt`、`journal-powerkey-sleep.txt`、`journal-netcheck-panic.txt`、`journal-last-nonnoise.txt`、`journal-final-7min-nonnoise.txt`、`journal-final-counts.txt`、`journal-net-git.txt`、`journal-misc-candidates.txt`、`journal-falsepositive-check.txt`、`journal-files*.txt`、`journal-boot-probe.txt`
- 设备/任务：`device-overview.txt`、`device-idle-check.txt`、`cron-and-bootprobe.txt`、`preboot-state.txt`、`postboot-state.txt`、`postboot-extra.txt`
- ABL：`abl-full-parsed.txt`、`abl-full-clean.txt`、`abl-clean-87f95589.{img,clean.txt}`、`abl-e3-0ce0f586.{img,clean.txt}`、`abl-planned-1797298742.{img,clean.txt,meta}`、`abl-meta-clean.txt`、`abl-trim-diff.txt`
- 上位原件：`out/reboot-inv-20261215/`（`probe.log`、`powerlog.txt`、`abl-current-logfs.img` 等；本轮未改）
- 指针：`reports/reboot-investigation-20261215.md`、`reports/reboot-investigation-20261214.md`、`PITFALLS #926/#927/#935`、`TASKS/next/T134.md`
