# 整机重启调查 — 2026-12-14 夜 → 2026-12-15 08:4x CST

> 对象：`root@192.168.7.1`（elden / TB322FC），内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-gecf6cff7cb06 #6`（构建 `Mon Dec 14 14:01:58 CST 2026`，= vk211 同内核；`boot_b` sha `ef62f790…c59d03e6`）。
> 本次调查用了 T134 落地后的三件新观测（pstore/blk console、kdump、ABL 自动落盘），全程设备侧只读；原始件 = `out/reboot-inv-20261215/`。
> 时钟口径：本机 RTC 无电池，开机早期墙钟会落后（本次落后 ~11 min，随后 NTP 跳正）⇒ 时刻以 journal 的 NTP 后墙钟 + probe 的 `up=` 互校，boot 起点用 `时间 − up` 反推。

## §0 一页结论

**昨晚（12-14 18:37 → 12-15 00:11）只有一次未计划的硬复位：**

| 项 | 读数 |
|---|---|
| 复位时刻 | **2026-12-15 00:10:49 CST**（`±3 s`；probe 最后一条 00:10:49 `up=20007`，新 boot 首条墙钟 00:11:09） |
| 上一 boot | boot_id `a487450660f44f259054ac231aadf81f`；起始 ≈ **2026-12-14 18:37:22 CST**（= vk211 kdump panic 测试后的重启，`reports/crashkernel-640m-r101-20261214.md` L84）；存活 **5 h 33 m 27 s（20 007 s）** |
| 复位类型 | **硬复位**：powerlog 无该 boot_id 的 `CLEAN-STOP`（count=0，最后一条 CLEAN-STOP 是 16:15:58）；journal 无 shutdown 序列；当前 boot journald 报 `corrupted or uncleanly shut down`（2 个 journal 文件） |
| 启动器读数 | ABL logfs（当前 boot 启动时读回，原件 `out/reboot-inv-20261215/abl-current-logfs.img`）：`PM: Reset by PSHOLD` + `PM: Reset Type: Hard Reset` + `VBAT: 4373mV` + `ddr_init = 1 cold boot` |
| 内核 panic？ | **可排除（观测口径内）**：① pstore/blk console 完整抓到该 boot 的 console（285 116 B / 2 848 行），末尾停在 uptime `19985.37 s` 的 healthd 心跳，**无 panic/Oops/call trace/watchdog/thermal trip**；② kdump 在该 boot 启动时已装载（`kdump-load.service` 成功、`crash_size=805 306 368`），复位后 `/var/crash` **无新 dump**（只有 18:37 那次计划 panic 测试的旧件） |
| 电源/温度 | 死前最后 healthd `00:10:27`：`battery l=95 v=4391 t=29.1 h=2 st=3`（95%、4.391 V、29.1 ℃、充电中）；ABL VBAT 4373 mV 不低 ⇒ **不是电池掉轨**；console 无 thermal trip（probe `tmax` 最后 1 min 在 40–69.9 ℃ 间波动，未到跳闸；非一致性证据） |
| 与 12-13 夜 E1–E3 的关系 | 形态**同族**：硬复位、APSS 零 panic/oops、ABL 同为 `Reset by PSHOLD + Hard Reset`、PON `reason1..3=0x0 rt_sts=0x10`（与干净重启样本同读数，`H55` 已知无区分力）⇒ **仍只能判到「硬复位，非掉电、非内核 panic、非用户态重启」；具体触发方仍在固件/安全侧，APSS 日志答不了** |

**同时翻出一个观测器自身的缺陷（已修）**：`abl-dump.service` 每次都确实写了 `/var/log/elden-abl/<btime>-<boot_id8>.img`，但**裁剪排序用绝对路径做 `sort -t- -k1,1nr`**，`-t-` 被路径里的 `elden-abl` 的连字符切成常量键 ⇒ 留下最旧的 20 份、把**每次新写的那份删掉**。因此 13:24 之后所有 boot 的自动 ABL dump 都没了（含本次复位前那一次）；本轮靠复位后立刻直读 `logfs` 补回当前启动器的原始镜像。
修复 = 只把 basename 喂给 `sort -rn`（`packaging/elden-userland/extra/usr/local/sbin/elden-abl-dump.sh`，设备 sha `f89932a7…b1b6`，已部署；设备 `/tmp` 夹具 `KEEP=3` 实测：新件保留、最旧被删、余 3 份）。新坑 = `PITFALLS #935`。

**排除项**：18:35/18:37 的两次中断 = 会话内计划动作（`flash-b` 写 vk211 + `sysrq-c` panic 测试，`crashkernel-640m-r101-20261214.md`、`reports/kdump-panic-capture-20261214.md`），不是未计划复位。

## §1 时间线（probe 反推 + journal）

```
（前一轮计划动作）18:35:41 boot 1494acb8（vk211 刷后）→ 18:37:2x sysrq-c panic 测试 → kdump 落盘 → reboot
2026-12-14 18:37:22  boot a4874506 起（probe: 18:38:13 up=51；journal 早钟 18:00:06 = NTP 前）
  ... 存活 20 007 s ...
2026-12-15 00:10:27  healthd 最后一条（kernel console 最后一条：uptime 19985.37 s）
2026-12-15 00:10:49  journal 最后一条：tailscaled[1350] netcheck DetectCaptivePortal(found=true,ifName=usb0)
                     probe 最后一条：up=20007 dpu=4 vbl=2 mdss_irq=25714 dsi_irq=129 spi_irq=3637
                     tmax=69900 load1=0.83 phoc=1 awake=0
[硬复位，窗口 (00:10:49, 00:10:52)]
2026-12-15 00:11:09  boot 0eebe23a 起（probe: 00:12:00 up=51；早钟 00:00:23 落后 ~11 min）
2026-12-15 00:43:21Z WCN7861 BT v5 已发（无关，同轮另一件事）
```

## §2 证据原文与命令

### 2.1 硬复位二值（powerlog + journald）

```sh
# 上一 boot_id（journalctl -b -1 首条 _BOOT_ID）
ssh root@192.168.7.1 'journalctl -b -1 -o verbose -n 1 | grep _BOOT_ID'
  _BOOT_ID=a487450660f44f259054ac231aadf81f
# 该 boot_id 在 CLEAN-STOP 台账的命中数 = 0
ssh root@192.168.7.1 'grep -c a487450660f44f259054ac231aadf81f /root/powerlog.txt' → 0
# 当前 boot 启动时 journald 的 unclean 标记
journalctl -b 0 | grep "corrupted or uncleanly"  → 2 行（system.journal / user-1001.journal）
```
`/root/powerlog.txt` 最后两条 CLEAN-STOP：`15:46:23`、`16:15:58`；此后无。

### 2.2 内核侧无遗言（pstore/blk console + kdump）

- 当前 boot 启动时 `pstore-catch.service` 归档上一 boot console：
  `/var/log/pstore/20261215-000003-console-pstore_blk-0`（285 116 B、2 848 行；因早钟，文件名 00:00:03）。
  `grep -aiE 'panic|Oops|BUG:|Call trace|Watchdog|thermal'` ⇒ 仅启动 banner 与 pstore 注册行；末尾：
  `[19985.371489][T4384] healthd: battery l=95 v=4391 t=29.1 h=2 st=3 c=-678000 ...`
- kdump 该 boot 已装载：`journalctl -b -1 -u kdump-load.service` 有 `loaded: Image-…gecf6cff7cb06 + initrd-kdump.cpio.gz（预留 805306368 B）`；
  当前 `/var/crash` 目录：最后新增的 dump 是 `dmesg-kdump-19700128T190532Z.txt`（227 350 B，18:37 那次计划 panic 测试，`crashkernel-640m-r101-20261214.md`），**00:10 之后无新增**。

### 2.3 启动器 logfs（本次复位）

当前 boot 启动时 `logfs` 已被重写（旧 ABL dump 被上面那个排序 bug 删了），直接在复位后首次 `ssh` 前就 `dd` 存了整块镜像：
`out/reboot-inv-20261215/abl-current-logfs.img`（8 388 608 B，sha `8d132a4c…`）；解析（`uefi/mu-silicium/scripts/abl-log.sh -i`）：

```
B -    351970 - PM: Reset by PSHOLD
B -    351970 - PM: Reset Type: Hard Reset
B -    542900 - PM: Loader dbc skipped. VBAT: 4373mV
B -    555557 - sbl1_ddr_init, Start
B -    581421 - ddr_init = 1 cold boot
```
对照：计划内 `systemctl reboot`（`abl-87f95589-clean`）与 12-13 E3（`abl-0ce0f586`）同样是这三行 ⇒ **ABL 三行不能区分正常重启 vs 意外复位**（`PITFALLS #926` 订正口径仍成立）；能排除的只有低压掉轨（VBAT 4373 mV）。

### 2.4 PON reason（T134 ①）

当前 boot `dmesg | grep "elden: pon"`：
`reason1..3=0x0 warm_reset=0x0 fault1=0x0 fault2=0x0 rt_sts=0x10`（与 `pon-reason-export-20261214.md` 的干净重启样本逐字同）⇒ 本轮同样**没有区分力**（H55 已把 PON 降级为只验「按键类」）。

### 2.5 ABL 自动落盘缺陷（观测器自伤，已修）

```
journalctl -b -1 -u abl-dump.service  → 18:00:07 wrote /var/log/elden-abl/1797242396-a4874506.img
journalctl -b 0  -u abl-dump.service  → 00:00:02 wrote /var/log/elden-abl/1797263992-0eebe23a.img
现查：ls /var/log/elden-abl/*.img | wc -l → 20（全是 1797180333…1797225872，最旧 20 份）
两个新文件都不在盘上
```
根因：`ls "$OUTDIR"/*.img | sort -t- -k1,1nr`，`-t-` 把 `/var/log/elden-abl/…` 先按 `-` 切开（字段 1 恒为 `/var/log/elden`）⇒ 排序键常量，`tail -n +21` 剪掉的是**新文件**。
修复：`( cd "$OUTDIR" && ls -1 *.img ) | sort -rn | tail -n +$((KEEP+1))`；仓库件 + 设备件已同步（sha `f89932a7…b1b6`），设备夹具实测通过。

## §3 尚存缺口（下一步）

1. **具体触发者仍不可判**：APSS 侧三路（console / kdump / PON）全为阴性，ABL 只到「硬复位 + PSHOLD」，与 12-13 夜 E1–E3 同族；要再进一步只能从 XBL/安全域侧取证（本机无该面通道）。
2. **H55（长按电源键）** 还需一次人工样本做 PON 判据的第三类；但对本次这类「硬复位」按已知读数也不会给出新位。
3. **ABL dump 修复后需下次复位验证**：下次启动应看到 `/var/log/elden-abl/<新btime>-<bootid8>.img` 留存且只裁最旧。

## §4 指针 / 原件

- 原件目录 `out/reboot-inv-20261215/`：`probe.log`、`powerlog.txt`、`console-prevboot-00-boot.log`、`console-180007-2MB.log`、`console-180006.log`、`abl-current-logfs.img`、`abl-current.log`（14 MB）。
- 前情：`reports/reboot-investigation-20261214.md`、`TASKS/next/T134.md`、`PITFALLS #926/#927/#928/#929/#930/#931/#935`。
