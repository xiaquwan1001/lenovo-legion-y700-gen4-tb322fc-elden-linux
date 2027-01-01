# Limbus droidloom：ZUXOS（a 槽）20063 判定块内部 uprobe 取证尝试 — **未采集（root 不可用）** 2026-12-30

- 任务：用户已允许继续；**零写只读**设备窗，到 **ZUXOS（a 槽）** 对 `libcovault-appsec.so` 20063 判定块（`0x988c4–0x98e18`）做 14 点内部 uprobe，验证 cell↔ZUXOS 差异候选 **H1**（ZUXOS Enforcing 拦 netlink 探针 → 不进 20063）还是其它门差异；整窗持 `device/scripts/device-lock.sh`（`run-window.sh`/`run-diag.sh` 自持锁，`LOCK_WAIT=600`）；不 commit。
- 设备：TB322FC/elden，adb 序列号 `HA2EXB0E`（只 `adb -s HA2EXB0E`）；Linux 槽 `_b` 终态在线（`device-ctl who`）；**3 个设备窗全部切回 Linux `_b`**。
- 证据根：`integrity/evidence/zuxos-b63-uprobe-20261230/`（`scripts/` 5：`run-window.sh`/`run-diag.sh`/`preflight.sh`/`postcheck.sh`/`zuxos-b63-probe.sh`；`attempt1/`、`attempt2/`、`logs/`、`raw/`、`restore/`）。
- 边界（全部遵守）：整窗持锁；不装/卸/刷写；不改系统配置；不写不删 `.sealing_reports`；不碰其它 adb 设备（vivo `10AF5J0FHQ0039G`、P40 `MDX5T20730009849` 零命令）；ZUXOS 上只推 `/data/local/tmp/zuxos-b63.sh`（已清，终态 0 残）；**未写/未清 tracefs**（uprobe_events 对 shell 只读，未尝试）；**未 commit/push**。

## 0. 结论（数字先行）

1. **uprobe 未采集**：ZUXOS 当前实例**无可用 root** —— `su -c id` → `/system/bin/sh: su: inaccessible or not found`（`/system/bin/su`、`/system/bin/ksu`、`/system/xbin/su` 均不存在）；`adb root` → `adbd cannot run as root in production builds`（`adb shell id` 恒为 `uid=2000(shell) ... context=u:r:shell:s0`）；**`cat /proc/modules | grep -ic ksu` = 0**（shell 可读 `/proc/modules`，列表无 kernelsu；KSU-Next Manager 包 `com.rifsxd.ksunext` 仍在）。⇒ **14 探针一个未装，`trace-raw` 空，14 事件计数全部 NA**（不是 0/1，是未测）。按任务纪律「su 不可用不强试，记录现状后仍尽量拉 logcat/dmesg avc 并切回 Linux」执行。
2. **tracefs 写门（shell 视角，attempt3）**：`/sys/kernel/tracing` 存在（`drwxr-xr-x root readtracefs`），`/sys/kernel/debug/tracing` ENOENT；`ls -l /sys/kernel/tracing/uprobe_events`、`kprobe_events` → **Permission denied**（root-only，无读无写）；`trace`/`tracing_on`/`buffer_size_kb` 为 `-rw-rw-rw- root readtracefs`（shell 属组 `3012(readtracefs)`，`[ -w ]` 均 `w`，可读 trace：`buffer_size_kb=7 (expanded: 1408)`、`tracing_on=0`、`entries 0/0`）。⇒ 无 root 无法注册 uprobe。
3. **ZUXOS 行为面（attempt2，boot_completed=1 后启动一次 Limbus）**：
   - 启动成功：`am start -n com.ProjectMoon.LimbusCompany/.LimbusCompanyActivity` **rc=0**（`Displayed ... +549ms`）；`first_seen_ms=189`、`dead_ms=(空)`、`loop_end_ms=8416`、**`alive_at_end=1`（存活 8.4 s，无死亡、无 signal 14）**。
   - logcat：`appsealing_lines=5`（pid **6169** AppZygote：`BUILD VERSION : 2.35.1.0` / `DATE Sep 22 2025` / **`ASBA:0x71ee602000`** / `Initiate AppSealing Security : ARM64 (Core Version = C220605-002)`）、`libcovault-appsec.so` 载入于 05:15:11.298（pid 6169）；**`kill_process_lines=0`、`kill_20059_lines=0`、`kill_20063_lines=0`、`limbus_died_lines=0`**。
   - 进程线：主进程 5828 05:15:10.711 起；`AppSealingIPService` 隔离进程 6198 05:15:12.331 被系统杀（`isolated not needed`）；AppZygote 6169 05:15:17.350 `exited due to signal 9`；主进程 5828 至窗末仍活（`Thread-4` 在 05:15:16.359 有 3 条 avc）。
   - 对照 cell e8f（`limbus-droidloom-e8f-uprobe-20261230.md`）：cell 的 AppSealing init + `libcovault-appsec.so` 载入 + `Kill Process ... [20063]` 全在**主进程 pid 1455**（+188 ms 报 20063，+3.2 s signal 14）。ZUXOS 本轮日志里 AppSealing 首启打印落在外包 AppZygote pid 6169，主进程 5828 存活且无 Kill Process —— **「ZUXOS 不报 20063/不杀」行为面再次复现**（与 12-25 ZUXOS 基线一致），但执行路径（AppZygote/隔离服务 vs 主进程）是否影响判定块**未证实**。
4. **avc 证据（attempt2 logcat，13 s 窗）**：全 logcat `avc: denied` 共 **8** 条：4× moto desktop（`vendor_audio_prop`）、1× qms（`default_prop`）、**3× Limbus `Thread-4`（pid 5828，`scontext=u:r:untrusted_app:s0:c7,c257,c512,c768`，`name="cache"`，`tclass=lnk_file`，permissive=0，05:15:16.359，audit 0.0:189–191）**。**`netlink_lines=0`；无任何 `avc ... netlink/socket`**（对 Limbus 或其他进程都无）。`dmesg` 侧：shell `dmesg: klogctl: Permission denied` ⇒ **dmesg avc/netlink 不可读**（`dmesg_avc_lines=0` 是拒绝而非无）。
5. **H1 判定：未证实（既未证实也未否证）**。正面线索：Enforcing 下自发起至 8.4 s，logcat 无 netlink/socket 相关 avc detected（同窗 SELinux 对 Limbus 的 cache lnk_file 拒绝正常打印，说明 audit 通道工作）。反面/不确定性：① dmesg 不可读；② SELinux `dontaudit` 可隐藏 socket 被拒；③ 无 trace 证据确认是否到达 `0x9f0a4`/`0x9f0dc`。⇒ 要落锤必须有 root + 14 探针（见 §7）。
6. **lib 身份（attempt3，shell 可读）**：`/data/app/~~qg5oNUl4SaHo2HGk5YDLPw==/com.ProjectMoon.LimbusCompany-aNWxX-Om5UjrBI0UyqxgMw==/lib/arm64/libcovault-appsec.so`，1,774,064 B，inode 40973，`-rwxr-xr-x system:system`，**sha256 `ddc0a18a4d33e0de4a287fa2a2fce9359ac8de767cb36cbc2b522ac6e819f2a4` = 预期**；`versionName=1.122.0 versionCode=514 primaryCpuAbi=arm64-v8a`。
7. **`.sealing_reports` 不可读**：shell 对 `/data/data/com.ProjectMoon.LimbusCompany`、`/data/user/0/.../.sealing_reports` → Permission denied；`run-as` → `package not debuggable`。本轮**未取得** `.sealing_reports` 文件列表/哈希（未写未删）。
8. **切槽与终态**：3 次 `slot-switch.sh a --reboot` 全 **rc=0**（`_a`、fingerprint 含 `ZUXOS_1.5.10.259_260611_PRC`）；3 次 `slot-switch.sh b --reboot` 全 **rc=1**（已知 `slot-attr.py` 缺 `/usr/local/sbin/partlun.py` → `mark_successful` 误判；`qbootctl -m b` 实际打印 `Marked boot successful`/`already marked successful`）——**每次均已确认回到 Linux `_b`**：`device-ctl who` 在线（Linux）、`androidboot.slot_suffix=_b`、`qbootctl -c`=`_b`、`qbootctl -n b`=`SLOT _b: is marked successful`（第三次后 `qbootctl -n a` 亦 successful）；终态 `boot_id=e246474f-3439-4208-a46f-1741869bc9ae`，屏态 **`screen_teardown=PASS`**（`drm_dpms=Off`、`bl_power=4`、`fb_blank=4`），锁 `free`。
9. **残留清理**：attempt3 用 shell 删掉 `/data/local/tmp/zuxos-b63*`（adb push 的 shell 属主文件可删），终态 `tmp_zuxos_b63=0`；平板 Linux `/tmp/zuxos*` = 0。
10. **状态总账**：ZUXOS 侧 20063 块内部 uprobe **未上机完成（阻塞于 root 缺失）**；H1 **未证实**；已取得 = lib sha 核对、ZUXOS 启动行为（存活/无 Kill/无 20063）、Enforcing、logcat avc 快照（无 netlink/socket）、tracefs 权限面、根因线索（`/proc/modules` 无 kernelsu）；设备已回 Linux `_b`、屏熄、无残留、未 commit。

## 1. 14 探针表（本轮全部 NA：未安装）

| # | 事件 | 偏移 | 本轮计数 | 说明 |
|---|---|---|---|---|
| 1 | `b63_branch` | `0x98078` | **NA** | `uprobe_events` 对 shell 只读（Permission denied），无 root |
| 2 | `b63_enter` | `0x988c4` | **NA** | 同上 |
| 3 | `b63_g12pass` | `0x988ec` | **NA** | 同上 |
| 4 | `b63_cpuabi` | `0x989e8` | **NA** | 同上 |
| 5 | `b63_state` | `0x98a04` | **NA** | 同上 |
| 6 | `b63_nl_socket` | `0x9f0a4` | **NA** | 同上 |
| 7 | `b63_nl_cmn` | `0x9f0dc` | **NA** | 同上 |
| 8 | `b63_nl_sockok` | `0x9f0e4` | **NA** | 同上 |
| 9 | `b63_send_ret` | `0x98c4c` | **NA** | 同上 |
| 10 | `b63_sendne` | `0x98c50` | **NA** | 同上 |
| 11 | `b63_send20` | `0x98c54` | **NA** | 同上 |
| 12 | `b63_gate628` | `0x98ca8` | **NA** | 同上 |
| 13 | `b63_emit` | `0x98d04` | **NA** | 同上 |
| 14 | `b63_exit` | `0x98e18` | **NA** | 同上 |

- 探针脚本已备好并推到设备 `/data/local/tmp/zuxos-b63.sh`（`scripts/zuxos-b63-probe.sh`：setup/finish 两段，含 tracefs 前后态、清/还原、14 点注册、事件计数、dmesg avc、`.sealing_reports` 前后 sha 对账），**因 `root_mode=none` 未执行**；下一窗有 root 时可直接复用。
- 结论口径：**本轮 0 个事件有读数**；不可写作「b63_nl_socket=0」等（探针未装 ≠ 未命中）。

## 2. 阻塞证据（attempt3 `raw/zuxos-diag.txt`）

| 检查 | 读数 | 判读 |
|---|---|---|
| `getprop ro.boot.slot_suffix` | `_a` | 在 ZUXOS 槽 |
| `getprop ro.build.fingerprint` | `Lenovo/TB322FC_PRC/TB322FC:16/BQ2A.250610.001-BP2A.250605.031.A3/ZUXOS_1.5.10.259_260611_PRC:user/release-keys` | ZUXOS 259 |
| `uname -a` | `Linux localhost 6.6.118-android15-8-g350f378eb496-ab14943902-4k ... aarch64` | Android GKI |
| `getprop ro.boot.veritymode / verifiedbootstate / flash_locked` | `disabled / orange / 0` | AVB 已解锁态（与 12-25 同） |
| `getprop ro.build.type / tags / debuggable` | `user / release-keys / 0` | 非 userdebug ⇒ `adb root` 被拒符合构建 |
| `getenforce` / `/sys/fs/selinux/enforce` | `Enforcing` / `1` | Enforcing |
| `id` / `cat /proc/self/attr/current` | `uid=2000(shell) ...` / `u:r:shell:s0` | 非 root |
| `su -c id` | `/system/bin/sh: su: inaccessible or not found` | **无 su**（attempt1/2/3 三次一致；attempt2 于 boot_completed 后、attempt3 再等 20 s 仍同） |
| `ls -l /system/bin/su /system/bin/ksu /system/xbin/su` | 三件均 No such file | — |
| `ls -ld /data/adb /data/adb/ksu /data/adb/ksud` | 全 `Permission denied`（shell 不可穿越） | 不能据此断定存在与否 |
| `cat /proc/modules \| grep -ic ksu` | **0**（head：`machine_dlkm`、`wcd9378_dlkm`、`wcd938x_dlkm`） | **kernelsu 模块当前未加载**（12-25 R1 有 `kernelsu` 行） |
| `pm list packages \| grep -iE 'ksu\|...'` | `package:com.rifsxd.ksunext` | Manager 包在，但无 LKM/su |
| `adb root` | `adbd cannot run as root in production builds` | 无 root adbd |
| `/sys/kernel/tracing` 路径 | 存在（root:readtracefs）；`/sys/kernel/debug/tracing` ENOENT | — |
| `uprobe_events`/`kprobe_events` | `Permission denied`（只读/不可见） | **无法注册 uprobe** |
| `buffer_size_kb`/`tracing_on`/`trace` | shell 可读写（0666）；`7 (expanded:1408)` / `0` / `entries 0/0` | 无需更改，未写 |
| `dmesg` | `dmesg: klogctl: Permission denied` | dmesg avc 不可读 |
| `libcovault-appsec.so` sha | `ddc0a18a4d33e0de4a287fa2a2fce9359ac8de767cb36cbc2b522ac6e819f2a4`（1,774,064 B，inode 40973） | = 预期 |
| `.sealing_reports` | `/data/data/com.ProjectMoon.LimbusCompany`: Permission denied；`run-as`: not debuggable | 不可读（未写未删） |

- 说明：与 12-25 曾取得的 root 状态（`gaming/limbus/reports/limbus-rootcap-run-20261225.md` §3.4：Manager 打开 `ADB Root` 后出现 `/system/bin/su`、`kernelsu` 在 `/proc/modules`、`su -c id`=`uid=0(root)`）相比，**12-30 当前 a 槽 boot 未加载 kernelsu、su 缺位**。`/data/adb` 对 shell 0700 不可见，无法区分「ksud 用户态被删」还是「LKM 未加载导致 ksud/su overlay 未起」；仓内 `device/backup/stock-259/init_boot_a.img` sha `6c97450e…`（文档记含 `kernelsu.ko`/`init.real`），12-25 刷入件 `init_boot_ksu.img`（sha `e30ce75d…`）所在 `device/out/android-root-20261119/` 现已不在仓内。**恢复 root 需父/用户决策**（重刷 KSU init_boot_a，或屏上 Manager 操作——属人/写设备面，本轮零写不做）。

## 3. ZUXOS 启动行为（attempt2 窗 08:42:48–08:45:39Z；t0 = 08:44:24Z）

- 前置：`sys.boot_completed=1`（`uptime` 0 min），keyguard 从 `ChargingActivity` → `com.zui.launcher`，`resolve-activity` = `com.ProjectMoon.LimbusCompany/.LimbusCompanyActivity`。
- 启动：`am start -n` rc=0；logcat `Displayed ... +549ms`；`first_seen_ms=189`、`loop_end_ms=8416`、`alive_at_end=1`（cap 8 s，未终止）。
- logcat 摘要（`attempt2/raw/logcat-summary.txt`）：`logcat_lines=10368`、`appsealing_lines=11`（含非 AppSealing tag 的 AppSealing 字样 6 行 + 5 行 `AppSealing:` tag）、`kill_process_lines=0`、`kill_20059_lines=0`、`kill_20063_lines=0`、`limbus_died_lines=0`、`avc_lines=8`、`netlink_lines=0`、`start_proc_lines=2`。
- 关键时间线（设备本地钟 05:15:..）：
  - 05:15:10.711 `Start proc 5828:com.ProjectMoon.LimbusCompany/u0a263`（主进程）
  - 05:15:11.279 `AppZygoteInit: Beginning application preload for com.ProjectMoon.LimbusCompany`（pid 6169）
  - 05:15:11.283–.297 `AppSealing: BUILD VERSION 2.35.1.0` / `ASBA:0x71ee602000` / `Initiate AppSealing Security : ARM64`（pid 6169）
  - 05:15:11.298 pid 6169 载入 `.../lib/arm64/libcovault-appsec.so`
  - 05:15:11.312 `Start proc 6198:...:ip_service:com.inka.appsealing.AppSealingIPService`
  - 05:15:12.331 `Killing 6198 ... isolated not needed`；6169 于 05:15:17.350 `exited due to signal 9`
  - 05:15:16.359 主进程 5828 `Thread-4` 3× avc denied（cache lnk_file）
  - 05:15:18.883 主进程仍 `isVisible=true, focused=true`（窗末存活）
- attempt1（08:35:50–08:38:30Z）：切 a 后立即采样时 `sys.boot_completed` 空、前台 `FallbackHome`、`resolve-activity` 无结果 → `am start` 失败（`Bad component name: No`）、未启动 app；据此 attempt2 加入 boot_completed 等待与解锁、attempt3 加 20 s settle。
- 注：app 进程 comm = `n.LimbusCompany`（15 字节截断），与 12-25 一致；本轮监控用 `ps -A | grep LimbusCompany` 捕获正常。

## 4. avc 证据（attempt2 logcat；dmesg 不可读）

- 全量 `avc: denied` 8 条（`raw/zuxos-launch-observation.txt`、`attempt2/raw/logcat-dump.txt`）：
  - 4× `com.motorola.mobiledesktop.core`（`vendor_audio_prop`，platform_app）
  - 1× `com.qualcomm.qti.qms.service.connectionsecurity`（`default_prop`，vendor_cs_app）
  - **3× `Thread-4`（pid 5828，app=com.ProjectMoon.LimbusCompany，`u:r:untrusted_app:s0:c7,c257,c512,c768`）`{ read } name="cache" ... tclass=lnk_file permissive=0`（audit 0.0:189–191，05:15:16.359）**
- `avc: ... netlink` / `avc: ... socket` = **0**；logcat `netlink` = **0**。
- `su -c dmesg | grep -iE 'avc|netlink'` **未能执行**（无 su；shell `dmesg` → `klogctl: Permission denied`）。
- 判读：未观察到 SELinux 拦 netlink/socket 的直接证据；但 dmesg 不可读 + 可能 dontaudit ⇒ **不足以否证 H1**。

## 5. 对 H1 与 cell↔ZUXOS 差异的判读

- **H1（ZUXOS Enforcing 拦 netlink 探针 → `0x9f0dc` skip → 不发 20063）**：**未证实**。本轮无法装入探针，`b63_nl_socket/nl_cmn/nl_sockok/send_ret/send20` 全 NA；行为面无 Kill Process[20063] 与「ZUXOS 不进 20063/不杀」相容，但 H2–H5 或 AppSealing 在 ZUXOS 走 AppZygote/隔离服务路径的差异同样未被排除（本轮观察到 ZUXOS 的 AppSealing init 日志来自 AppZygote pid 6169 而非主进程，cell e8f 在同窗全在主进程 pid 1455 —— 这是**新差异面 H6（执行载体）**，未证实）。
- 唯一新增阴性线索：轮内 logcat 无 netlink/socket avc（cache lnk_file avc 正常出现，说明 audit 输出通道有效）。
- 未解项不变：ZUXOS 侧 20063 块的逐门运行期状态（是否到达 `0x988c4`、哪道门跳）**未测**。

## 6. 切槽 / 终态 / 残留

| 窗 | UTC | 切 a | ZUXOS 关键读数 | 切 b | 回 Linux 校验 | 屏态 |
|---|---|---|---|---|---|---|
| attempt1 | 08:35:50–08:38:30 | rc=0 `_a` | boot 未完成（FallbackHome），未 launch，无 su | rc=1（已知） | `who` Linux `_b`；boot_id `23663c38…` | `screen_teardown=PASS` |
| attempt2 | 08:42:48–08:45:39 | rc=0 `_a` | boot_completed=1，launch 成功，存活 8.4 s，无 Kill，无 su，adb root 拒 | rc=1（已知） | `who` Linux `_b`；boot_id `23663c38…`（同窗末） | `screen_teardown=PASS` |
| attempt3 | 08:48:49–08:51:48 | rc=0 `_a` | 20 s settle 后 diag：无 su、无 kernelsu 模块、uprobe_events 拒绝、lib sha 相符；清理 `/data/local/tmp/zuxos-b63*`=0 | rc=1（已知） | `who` Linux `_b`；boot_id `e246474f-3439-4208-a46f-1741869bc9ae`；`qbootctl -c=_b`、`-n b=successful`、`-n a=successful` | `screen_teardown=PASS` |

- 终态（`logs/12-final-residue.log`，08:54:19Z）：`device-ctl who` 在线（Linux `_b`，kernel `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`）；`boot_id=e246474f-3439-4208-a46f-1741869bc9ae`；`qbootctl -n b` successful；`dpms=Off bl_power=4 fb_blank=4`；平板 `/tmp` `zuxos*`=0；设备锁 `free`（`/tmp/elden-device-root_192_168_7_1.lock`）；adb 列表仍只有两台禁碰机（未动）。
- `slot-switch b` rc=1 原因（两次脚本均同 12-30 zuxos-selinux-stat 报告）：`mark_successful` 调 `slot-attr.py show` 找 `boot_b .*succ=1`，本机缺 `/usr/local/sbin/partlun.py` → traceback；`qbootctl -m b` 已成功。**不作为失败**；`qbootctl -n b` 读回已核。
- 另：attempt1/2 遗留的 `/data/local/tmp/zuxos-b63.sh`（adb push 属主 shell）在 attempt3 用 shell `rm` 清掉，`ls -d /data/local/tmp/zuxos-b63*` = 0。

## 7. 未完成项 / 下一步（需父会话决策）

1. **阻塞项 = ZUXOS root**：当前 a 槽 boot `/proc/modules` 无 kernelsu、`/system/bin/su` 缺失、`adb root` 被 production 构建拒。要跑 14 探针必须恢复 root，候选路径（本任务零写不做）：
   - (a) 屏上 KernelSU-Next Manager（`com.rifsxd.ksunext`）操作（12-25 路线）使 LKM/ksud/su 起来——需人/父会话批准；
   - (b) fastboot 重刷 KSU `init_boot_a`（12-25 刷入件 `e30ce75d…` 不在仓内；需重新取件/构建）；写分区要备份与批准。
2. root 恢复后直接复用 `scripts/zuxos-b63-probe.sh` + `scripts/run-window.sh`（先验证 `su -c id`=uid0 或 `adb root`，`uprobe_events` 可写、`lib` sha 相符；然后 14 点采集、`dmesg avc`、`.sealing_reports` 前后 sha 对账）。
3. 若最终无法恢复 root：可退而求其次的零写观测只有行为面（本轮已做：存活/无 Kill/无 20063）——**不足以判 H1**。
4. 新差异面 **H6（执行载体）**：ZUXOS 本轮 AppSealing 首启日志/库载入在 AppZygote pid 6169（`AppSealingIPService` 隔离进程 6198 被系统杀），主进程 5828 存活且无 Kill Process；cell e8f 全在主进程 pid 1455。是否只是启动时序（主进程后载库，日志窗口未覆盖）抑或真差异：**未证实**，下一窗可加长 logcat 窗并记录主进程 5828 是否载入 `libcovault-appsec.so`。

## 8. 复跑命令 / 证据索引

```sh
cd /home/xuqianhui/y700-elden
# 本轮驱动（整窗自持 device-lock；会切 a → ZUXOS 取样 → 切 b）
bash integrity/evidence/zuxos-b63-uprobe-20261230/scripts/run-window.sh
bash integrity/evidence/zuxos-b63-uprobe-20261230/scripts/run-diag.sh
# 单步
SER=HA2EXB0E timeout 400 bash device/scripts/slot-switch.sh a --reboot
adb -s HA2EXB0E shell 'getprop ro.boot.slot_suffix; getprop ro.build.fingerprint; su -c id; cat /proc/modules | grep -ic ksu'
SER=HA2EXB0E timeout 500 bash device/scripts/slot-switch.sh b --reboot   # rc=1 已知（partlun.py 缺）
device/scripts/device-ctl who
```

- 证据：`integrity/evidence/zuxos-b63-uprobe-20261230/`
  - `scripts/`：`run-window.sh`（切 a→启动/采集→切 b）、`run-diag.sh`（root/tracefs 诊断窗）、`zuxos-b63-probe.sh`（设备侧 setup/finish，待 root）、`preflight.sh`、`postcheck.sh`
  - `attempt1/`：第一次窗（boot 未完成）；`attempt2/`：启动/存活/logcat/avc 窗（**主行为证据**，`raw/logcat-dump.txt`、`raw/launch.txt`、`raw/logcat-summary.txt`）
  - `logs/`、`raw/`：第三次诊断窗（**root 阻塞证据** `raw/zuxos-diag.txt`、`logs/04-diag.log`）；`raw/zuxos-launch-observation.txt`（attempt2 派生摘录）
  - `restore/screen-teardown-zuxos-b63-uprobe.txt`（最终屏态 PASS）
- 相关：`integrity/drafts/libcovault-appsec-20063-20261230.md` §7（本文已追加实测指针）；`integrity/reports/limbus-droidloom-e8f-uprobe-20261230.md`（cell 侧 14/14 对照）；`integrity/reports/limbus-droidloom-e8f-host-20261230.md`（ZUXOS 12-25 root 运行态对照见 `gaming/limbus/reports/limbus-rootcap-run-20261225.md`）。
