# #926 整机硬复位的取证顺序：先读 ABL logfs（`PM: Reset by …`），再用 powerlog 二值 + `btime` 钉时刻；APSS 零痕迹 ≠ 没原因

**现象（2026-12-13 夜 → 12-14 凌晨，平板 elden 连挂 3 次）**

- E1 23:35:36 / E2 23:57:31 / E3 00:45:03（CST）三次：用户态日志写到死前 4–10 s，然后**零痕迹熄火**；
  无 panic/oops（`tainted=0`）、`/sys/fs/pstore` 空、`Hard watchdog permanently disabled`、`bootreason` 只到 `reboot` 大类。
- 同夜 20:34:23 有一次**干净重启**（阴性对照）：`Reached target reboot.target` + `systemd-shutdown` + powerlog `CLEAN-STOP`。

**机制 / 关键事实**

- **第一直接证据在启动器侧，不在 Linux 侧**：ABL logfs 里 `PM: Reset by PSHOLD` + `PM: Reset Type: Hard Reset`
  + `ddr_init = 1 cold boot` + `VBAT: 4040mV` ⇒ 复位由 **AP 子系统/固件侧拉低 PS_HOLD** 产生，
  且 VBAT 正常 ⇒ 排掉「PMIC/电池掉轨」，也排掉长按电源键（控制组：`PON by PWR key DEB`）。
  入口 = 仓内 `scripts/abl-log.sh`（`RDEV=root@192.168.7.1 bash scripts/abl-log.sh -o <out>`）。
- **logfs 每次启动会被重写** ⇒ 复位后必须**在 60 s 内**取，否则 E1/E2 那种现场就没了（本次只剩 E3）。
- **不要用绝对时间判次数**：本机 RTC 无电池（`RTC time: 1970-01-28`），每次开机先有一段「1970/回退时钟」的日志，
  NTP 到位后跳变（本次 boot `-2` 有 `time-jumped(36m34s)` 直证）。判据 = **boot_id 顺序 + `uptime` 增量 + `/proc/stat` 的 `btime`**。
- **宿主 console relay 有盲区**：宿主 23:29:38 关机 → 次日 06:00 才起，这期间 `/var/log/elden-serial/ttyACM0.log.1`
  里 `Booting Linux` 命中 **0** ⇒ 「内核 panic 但现场丢失」这条路**用现有 relay 排不掉**，必须扩 ramoops + 修 relay（`TASKS/next/T134.md`）。
- 同族先例 = `PITFALLS #737/#855/#859`、`reports/abrupt-reset-20261211-2244.md`（12-11 那次没有 ABL 证据，本轮补上了这一类）。

**判据 / 处置（下次遇见按此顺序）**

- **60 s 内**抓 ABL logfs（`scripts/abl-log.sh`），看 `PM: Reset by` / `Reset Type` 两行；
- `/root/powerlog.txt` 里该 `boot_id` 有没有 `CLEAN-STOP`（有 = 干净重启，无 = 硬复位）；
- `/proc/stat` 的 `btime` + `uptime` 定复位时刻（不看 RTC 时间）；
- 再谈 AP 侧（journal tail / dmesg / pstore）——AP 侧干净**不能**推「没发生什么」；
- 要端到端定到「哪一路固件/哪一时刻」：只能上 PON reason 导出 + ramoops 扩容（`T134`），不要为了读寄存器去关 `CONFIG_STRICT_DEVMEM`。

**指针**：`reports/reboot-investigation-20261214.md` §1–§3 · `out/reboot-inv-20261214/{boots.tsv,raw/abl-log-current-boot.txt}` ·
`TASKS/next/T134.md` · `/home/xuqianhui1001/reports/kernel-side-hard-reset-attribution-20261214.md`（设备侧整理，已复核）
