# Limbus droidloom cell 20059 后续：E0a 只读探针补洞 + E0b app 进程快照（设备窗口，2026-12-28）

- 任务：taskboard `t-20261228-77515f`（`[device] Limbus 20059 后续：E0a 只读探针补洞 + E0b app 进程快照（设备窗口）`；执行窗 05:45–05:58 UTC）
- 来源：`integrity/reports/limbus-droidloom-20059-rootcause-static-20261228.md` §4 P0（E0a/E0b）、§3 候选矩阵；`integrity/reports/limbus-droidloom-c1-c4-single-var-20261228.md` §1
- 设备：TB322FC/elden，Linux 槽 `_b`（`device-ctl who`：在线（Linux），kernel `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`，host `elden`，active 槽 `_b ✓ Linux 槽（dtbo_b 假件）`）；**boot_id `d7658960-3b5c-4985-b248-4c4c5b516419` 全程未变**
- cell：`droidloomctl status` = `cell u1001 is running from /etc/droidloom/cell.json; Android is ready`；droidloom release **74**（当日 05:34–05:36 UTC 升级后现态）；adb `10.177.0.2:5555` device；Limbus `com.ProjectMoon.LimbusCompany` 1.122.0（versionCode 514，arm64-v8a）
- 边界：整笔设备动作持 `device/scripts/device-lock.sh`，远端调用全部经 `device/scripts/device-ctl ssh/put/get`；**零系统配置改动**（未改 supervisor/内核/cell.json/属性/GPT/分区/boot/固件；未切槽）；**不做 E1–E6 写实验**；**不 ptrace/Frida/LD_PRELOAD**（只读 `/proc/<pid>/{environ,mounts,mountstats,maps,status,cmdline}` 与 `/proc/<pid>/root/...`）；**不写不删 `.sealing_reports`**（只读拷贝 + sha 核对；本次 launch 产生的文件由 App 自建）；脚本落平板 `/tmp` 后已删并读回；收尾屏态 `fixture-screen-teardown.sh --mode blank` = PASS；**零外发、未 git push/commit**；未回滚/改写他人产物与历史证据。
- 证据根：`integrity/evidence/droidloom-e0a-e0b-20261228/`

## 0. 结论（数字先行）

1. **E0a 97 条未覆盖路径已全部闭合**：`present=3` / `absent=93` / `denied=1`（shell 面 `/data/adb/magisk_simple`；app 命名空间 root 视角为 `ENOENT` ⇒ 实为 absent）。其中静态报告 `ROOT_RX` 口径的 **29 条 root/hook 路径：present=0、denied=1（同 `/data/adb/magisk_simple`）、absent=28**；非 root 68 条：present=3（`//system/priv-app` 目录、`/dev/__properties__/u:object_r:build_bootimage_prop:s0` 属性 backing 文件、`/proc/modules`）、absent=65。**cell 上未发现任何首批 root/emulator 路径实体**。
2. **`/vendor/*/su` 与所有 PATH 目录 `su` 均不存在**：`/system/bin/su`、`/system/xbin/su`、`/sbin/su`、`/vendor/bin/su`、`/vendor/xbin/su` 全部 absent；`/vendor/xbin` 目录不存在；`/system/xbin` 仅含 `README`（36 B）；逐条 `command -v su` = rc 1；`/su`、`/su/bin`、`/su/xbin`、`/subin`、`/magisk`、`/system/etc/init.d`、`/system/sd/xbin` 全 absent；`/dev/.su.d`、`/dev/.magisk.unblock`、`/system/lib*/libsupol.so`、`/system/etc/init.d/99SuperSUDaemon` 全 absent。PATH 目录内无 `su` ⇒ 静态分支 `getenv("PATH")→access("%s/su")` 在 cell 上无命中对象。
3. **`/sys/module` 当前仍为 ENOENT（cell shell 与 app 命名空间双面复测）**：`ls -ld /sys/module` rc=1、`stat` rc=1、`test -d` absent、项数 0；`/sys` 仅 **6** 项（`block bus class dev devices fs`）、`/sys/class` 仅 **1** 项（`power_supply`）、`/sys/fs` 3 项（`bpf cgroup fuse`）、`/sys/kernel` ENOENT。app 视角 `/proc/2241308/root/sys/module` 5 个采样点全部 `ENOENT / module_count=0`。与 ZUXOS 有 `/sys/module`（历史 1362 项）的差异**仍然存在**；是否参与 20059 **未证实**。
4. **E0b 一次基线 launch（05:52:21Z，`am start` rc=0）**：app 主进程 host pid `2241308` / cell pid `5215` / uid `10105`；`+0.201s / +0.500s / +1.062s / +1.557s / +2.050s` 五个时点快照落盘（`environ/mounts/mountstats/maps/status/cmdline` + `/proc/<pid>/root/sys` 视图 + 路径 stat）。全部快照可读；`environ` 五次 sha 完全一致（`eded8394…a9703d`），`mounts`/`mountstats` 五次 sha 一致，`maps` 随启动增长 `3187→3193→3614→3970→4370` 行。
5. **U3 首次拿到 cell app `environ` 实读（40 项变量）**：含 **`DROIDLOOM_CELL=1`**、**`LD_PRELOAD=/system/lib64/bootstrap/libclang_rt.hwasan-aarch64-android.so`**，并额外含一组宿主/systemd/locale 泄漏变量：`INVOCATION_ID=b52ef6ee…`、`JOURNAL_STREAM=12:4645484`、`LANG=zh_CN.UTF-8`、`LANGUAGE=zh_CN:zh`、`LC_ADDRESS/IDENTIFICATION/MEASUREMENT/MONETARY/NAME/NUMERIC/PAPER/TELEPHONE/TIME`（9 个 LC_*）、`MEMORY_PRESSURE_WATCH=/sys/fs/cgroup/system.slice/droidloomd.service/memory.pressure`、`MEMORY_PRESSURE_WRITE=c29t…`、`RUNTIME_DIRECTORY=/run/droidloom`、`SYSTEMD_EXEC_PID=2205950`、`USER=root`、`XDG_DATA_DIRS=/var/lib/flatpak/exports/share:/usr/local/share/:/usr/share/`。对照 ZUXOS 同版 app `environ`（19 项，无上述任何一项，亦无 `DROIDLOOM_CELL`/`LD_PRELOAD`，有 `MEMTAG_OPTIONS=off`）。相应 app `maps` 实际加载了 `libclang_rt.hwasan-aarch64-android.so`（3 段映射）；ZUXOS maps 无 hwasan。**是否触发 20059 未证实（未做 E2 单变量写实验）。**
6. **U5 / app mounts·mountstats 实读**：app `mounts` **340 行 / 31,603 B**（与 cell shell `mounts` sha 完全一致 `cdd17c4d…a2c0c`）；`mountstats` **340 行 / 27,677 B**；`seclabel` 0 行；含 **94 行 `droidloom` 挂载**（`/dev/socket/droidloom*` tmpfs、`droidloom-u1001` sysfs bind、`/vendor/etc/init/droidloom-*`、`/vendor/lib64/libdroidloom_*`、`/droidloom/*`、`/apex/com.android.hardware.audio.droidloom`）与 **98 行 `/dev/sda17`**、`/dev/loop0` erofs。内容已落盘；因果仍**未证实**（1.122.0 ZUXOS 全窗未见 app 读 mounts/mountstats；历史 R1 文本洗白仍 kill）。
7. **C2 seccomp 口径闭合**：cell app 进程 `status`：`Uid=10105`、`TracerPid=0`、`NoNewPrivs=0`、**`Seccomp: 2` / `Seccomp_filters: 1`**（5 个时点一致；线程数 25→25→56→91→106）。与 ZUXOS 同版 app 快照（`Seccomp 2 / 1`、`TracerPid 0`、`NoNewPrivs 0`）**同值** ⇒ C2 作为 cell vs ZUXOS 差异面的支持度降级（**未证实**参与 20059；不建议投 C2 单变量）。
8. **基线三判据（一次 launch；与历史基线同向）**：`.hkr` = `Root_Detection=1` / `ErrCode=20059` / `hackingDetectedTimeFromLaunch=84` / `KERNEL_VER=7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb` / `Emulator_Detection=`（空）；logcat `Kill Process` 行 **1** 条、`Kill Process …[20059]` **1** 条（`13:52:21.217`，t0+~0.197 s）；存活 **<60 s**：主进程最后采样 `3231 ms`、下一拍 `3299 ms` 消失，logcat `Process com.ProjectMoon.LimbusCompany (pid 5215) has died` @`13:52:24.290`（t0+~3.25 s，signal 14 Alarm clock）；uid 10105 全部进程 6960 ms 后清空（`alive_at_end=0`）。**根因未解；候选因果未证实。**
9. **`.sealing_reports` 只读且 sha 一致**：launch 前 5 件文件（`AM031127.hkr`、`AM031138.ro`、`AM031138.so.hkr`、`requestExit.ext`、`working`）前后 sha **全部一致**；本次 App 自建 3 件（`PM015221.{hkr,ro,str}`）和稍后自建 2 件（`PM015232.{ro,so.hkr}`，13:55 清理读回可见，内容只读取样）均**未由本任务写入/删除**；拷贝件与原件 sha 一致。本任务对 `.sealing_reports` 零写零删。
10. **收尾与清理**：屏态 `fixture-screen-teardown.sh --mode blank` = **PASS**（`drm_dpms=Off`、`bl_power=4`、`fb_blank=4`）；平板 `/tmp` 的 `e0a-*`/`e0b-*` 与 teardown 夹具 `fixture-*.sh` 均已删并读回 `NO_TASK_TMP_FILES`（05:58:51Z 补清夹具脚本，见 `logs/tmp-cleanup-20261228.txt`）；cell `/data/local/tmp` 仅遗留 2026-12-20 两个旧 sha 文件（未新增/未删）；boot_id 未变；`device-ctl who` active `_b` 在线（Linux）。
11. **后续需批准（全部未上机/未部署）**：按本轮读数，**E1（暴露 `/sys/module` 单变量，supervisor 改挂载编排 + 重启 cell）**与**E2（app environ 干净化：至少 `DROIDLOOM_CELL`/`LD_PRELOAD`，另注意宿主 systemd/locale 泄漏）**并列最高优先；E4（PATH su）因 cell 无任何 PATH `su` 且 `/vendor/*/su` absent，**不再投**（除非仅做阴性对照）；E3（属性组）仍属需批准高风险管理改动；E5/E6 维持低优先/需另批。

## 1. 设备窗口与边界证据

| 项 | 读数 | 证据 |
|---|---|---|
| 设备现态 | `device-ctl who`：在线（Linux），kernel `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`，host `elden`，active `_b ✓ Linux 槽`；adb `10.177.0.2:5555 device`；注意 who 同时列出他人机 P40（未碰） | `preflight-20261228.txt`、`logs/who-final.txt` |
| cell 现态 | `cell u1001 is running from /etc/droidloom/cell.json; Android is ready`；release 74（升级记录 `droidloom/reports/droidloom-74-upgrade-20261228.md`）；包 `com.ProjectMoon.LimbusCompany` 1.122.0 / versionCode 514 / arm64-v8a | `preflight-20261228.txt`、`e0b/e0b-run.log` |
| boot_id | `d7658960-3b5c-4985-b248-4c4c5b516419`（preflight / E0a / E0b start·end / final / cleanup 全同） | `preflight-20261228.txt`、`e0a/e0a-probe-raw.txt`、`e0b/launch.txt`、`logs/final-readback.txt`、`logs/tmp-cleanup-20261228.txt` |
| 锁 | 所有设备命令经 `device/scripts/device-lock.sh` / `device-ctl`（日志内每段 `[lock] acquired`）；本地 taskboard `locks: device:1` | 各 `*.txt`/`*.log` 首行、`preflight-20261228.txt` |
| 脚本纪律 | POSIX sh 脚本整文件 `device-ctl put` 到平板 `/tmp` 再 `sh`；cell 探针以 `adb shell sh -s < /tmp/e0a-cell.sh` 喂入（cell 内不落文件） | `scripts/e0a-probe.sh`、`scripts/e0a-cell.sh`、`scripts/e0b-capture.sh`、`logs/e0a-probe.stderr` |
| 屏态 teardown | `fixture-screen-teardown.sh --out … --name droidloom-e0a-e0b --mode blank` → `screen_teardown=PASS`（`drm_dpms=Off`, `bl_power=4`, `fb_blank=4`, `verdict=PASS`）；收尾再读 `drm_dpms=Off`, `fb_blank=4` | `restore/screen-teardown-droidloom-e0a-e0b.txt`、`logs/screen-teardown.stdout`、`logs/tmp-cleanup-20261228.txt` |
| 平板 `/tmp` 清理 | `e0a-cell.sh`/`e0a-probe.sh`/`e0b-capture.sh`/`e0b-20261228`/`e0b-20261228.tar` 不存在；teardown 夹具 `/tmp/fixture-screen-teardown.sh`、`/tmp/fixture-readback-restore.sh` 亦已补删，读回 `NO_TASK_TMP_FILES` | `logs/cleanup-readback.txt`、`logs/tmp-cleanup-20261228.txt` |
| cell `/data/local/tmp` | 仅 `droidloom-home.sha256`（12-20）、`droidloom-ime.sha256`（12-28 13:35，他人/前序产物），未新增/未删 | `logs/cleanup-readback.txt`、`logs/final-readback.txt` |
| 零外发/未 commit | 无网络外发，无 git commit/push/stage；本轮只新增本任务报告/证据/日志 | 本报告、`git status` |

> 方法学备注（E0a）：cell toybox `ls -ld` 对部分 absent 路径返回 `Invalid argument` 而非 ENOENT（如 `/system/app/Superuser.apk`、`/data/misc/profiles/...`）；E0a 以 `stat` 的 errno 文本（`No such file` vs `Permission denied`）为主判据、`test -e/-L` 与 `ls` 为副，专门做了 `e0a-errno-investigation.txt` 对照（含 `/tmp/definitely_absent_xyz` 阴性对照），避免把 toybox 报错误判为 present。

## 2. E0a 只读探针补洞（cell shell uid=2000；05:50:00Z 执行）

- 脚本：`scripts/e0a-probe.sh`（平板 wrapper）+ `scripts/e0a-cell.sh`（cell 侧 97 条未覆盖路径 + 对照 + 扩展面；来源 `integrity/evidence/appsealing-static-20261228/unprobed-early-paths.tsv`）。
- 原始输出：`e0a/e0a-probe-raw.txt`（234 行）；结构化：`e0a/paths.tsv`（124 行 = header + 12 controls + 97 unprobed97 + 14 extras）；汇总：`e0a/summary.txt`；toybox errno 调查：`e0a/e0a-errno-investigation.txt`。

### 2.1 逐路径结果

| 分组 | 总数 | present | absent | denied | 说明 |
|---|---|---|---|---|---|
| 未覆盖首批路径（unprobed97） | 97 | **3** | **93** | **1** | denied=`/data/adb/magisk_simple`（shell 权限）；app 命名空间 root 视角 ENOENT |
| 其中 `ROOT_RX` root/hook 29 条（静态脚本同一正则） | 29 | 0 | 28 | 1 | `/data/adb/magisk_simple` 为唯一 denied；其余全部 absent |
| 其中非 root 68 条 | 68 | 3 | 65 | 0 | present 3 条为良性系统对象：`//system/priv-app`（目录）、`/dev/__properties__/u:object_r:build_bootimage_prop:s0`（属性 backing 文件，131072 B）、`/proc/modules`（正常 proc 文件） |
| 阳性对照（ctrl_pos） | 7 | 7 | 0 | 0 | `/system/bin/sh`、`/system/bin/init`、`/system/build.prop`、`/system`、`/data`、`/proc/self/status`、`/sys` 全 present（探针有牙） |
| 阴性对照（ctrl_neg，含 `/system/bin/su` 等） | 5 | 0 | 5 | 0 | `/system/bin/su`、`/system/xbin/su`、`/sbin/su`、`/vendor/bin/su`、`/vendor/xbin/su` 全 absent |
| 扩展面（extras） | 14 | 4 | 10 | 0 | present=`/system/xbin`（仅 README）、`/vendor/bin`（droidloom wrappers + hw）、`/data/adb`（`drwx------ root root 4096`，`ls` 被 Permission denied）、`/dev` |

未覆盖 97 条中 29 条 root/hook 关键读数（全部 absent，除标注者）：

- `/data/adb/magisk_simple`：shell `Permission denied`（`stat_rc=1`）；E0b app 命名空间 root 视角 `/proc/2241308/root/data/adb/magisk_simple` = `ENOENT` ⇒ absent。
- `/dev/.magisk.unblock`、`/dev/.su.d`、`/magisk/xposed/system/lib/libart.so`、`libart-compiler.so`、`libart-disassembler.so`、`libsigchain.so` 全 absent。
- `/sbin/.magisk`、`/sbin/magiskhide`、`/sbin/magiskpolicy` 全 absent。
- `/su/bin/daemonsu`、`/su/bin/su`、`/su/xbin/su`、`/subin`、`/subin/daemonsu` 全 absent。
- `/system/bin/failsafe/su`、`/system/etc/init.d/99SuperSUDaemon`、`/system/lib/libsupol.so`、`/system/lib64/libsupol.so`、`/system/sd/xbin/su`、`/system/xbin/.tmpsu`、`/system/xbin/daemonsu`、`/system/xbin/sugote`、`/system/xbin/sugote-mksh` 全 absent。
- `/data/app/eu.chainfire.supersu-1.apk`、`/.subackup`、`/data/misc/profiles/{cur,ref}/0/eu.chainfire.suhide`、`/data/user_de/0/eu.chainfire.suhide` 全 absent。
- `/vendor/bin/su`、`/vendor/xbin/su`（扩展对照）全 absent；`/vendor/xbin` 不存在；`/vendor/bin` 仅 `droidloom-classpath-wrapper`、`droidloom-lmkd-compat`、`hw/`（无 su）。
- `/system/xbin`：`ls -la` 仅 `README` 36 B（`-rw-r--r-- root root`），无 `su/.tmpsu/daemonsu/sugote*`。

未覆盖 97 条中 emulator/VM 类读数：`//sys/module`、`//sys/module/vboxsf`、`//sys/devices/virtual/misc/vboxguest|vboxuser`、`/sys/module/vboxsf/{coresize,notes,sections,srcversion,uevent}`、`/sys/bus/pci/drivers/vboxguest/{bind,uevent,unbind}`、`/sys/bus/platform/drivers/vfb_redfinger`、`/sys/class/redfinger_sensor`、`/sys/devices/virtual/{misc/vbox*,redfinger_*}`、`/data/{misc/profiles,user,user_de}/0/com.bignox.appcenter|com.microvirt.memuime|com.ldmnq.launcher3|com.android.ld.appstore`、`/storage/emulated/0/Android/data/com.android.ld.appstore|com.redfinger.appstore/files`、`/system/app/com.mumu.{launcher,store}`、`/system/lib/egl/libGLESv1_CM_tiantianVM.so`、`/init.remixos.keymap.rc` 均 absent；`//system/priv-app/LDAppStore` absent，`//system/priv-app` 目录 present（44 项，含系统包，未见 LDAppStore）。

### 2.2 `/sys`、`/sys/module`、`/proc/modules` 读数

- `/sys/module`：`ls -ld` = `No such file or directory`（rc=1）；`stat` = `No such file or directory`（rc=1）；`test -d` = absent；`ls /sys/module | wc -l` = 0；`//sys/module` 同样 absent。
- `/sys`：`ls -la` 共 **6** 项目录：`block bus class dev devices fs`；`/sys/class` = 1 项 `power_supply`；`/sys/fs` = `bpf cgroup fuse`；`/sys/devices` = `system virtual`；`/sys/bus` = `platform`；`/sys/kernel` = ENOENT；`/proc/1/root/sys/module` = `Permission denied`（shell uid，未能借道）。
- `/proc/modules`：**52 行**（`head -5`：`xt_conntrack`/`af_alg`/`sch_ingress`/`veth`/`uinput`）；`grep -icE "kernelsu|ksu|susfs|vbox|goldfish|ranchu|qemu"` = **0**；地址列在 shell 面全零化（`0x0000000000000000`），app 命名空间 root 视角可见真实地址（`0xffffd1a74c6da000` 等）。
- 探针进程自读 `/proc/self/status`：`TracerPid:0`、`NoNewPrivs:0`、`Seccomp:2`、`Seccomp_filters:1`（与历史一致）。

## 3. E0b app 进程快照（1 次 launch；05:52:20–05:52:28Z）

- 脚本：`scripts/e0b-capture.sh`（平板 host side root；经 host `/proc/<hostpid>/...` 读取 app 进程自身视图，**无 ptrace attach、无 Frida、无 LD_PRELOAD 注入**；`am start` 一次 → 每 ~50 ms 扫 uid 10105 → 在 +200/+500/+1000/+1500/+2000 ms 抓快照 → logcat → `.sealing_reports` 只读拷贝）。
- launch：`am start -n com.ProjectMoon.LimbusCompany/.LimbusCompanyActivity` rc=0；`t0_epoch=1798437141.020496718`（05:52:21.020Z）；`first_seen_ms=68`；app 主进程 host pid `2241308` / cell pid `5215`（`NSpid: 2241308 5215`），uid `10105`；`uid_10105_procs: 2241308 2207226 n.LimbusCompany`；其他同 uid 进程 `2241338`（136–3231 ms）、`2241856`（929–6960 ms）。
- 快照时点：`200/`（实际 elapsed **201 ms**，task 25）、`500/`（500 ms，25）、`1000/`（**1062 ms**，56）、`1500/`（**1557 ms**，91）、`2000/`（**2050 ms**，106）；每份含 `environ/mounts/mountstats/maps/status/cmdline` + `.err` + `meta.txt` + `app-view.txt`。快照文件均在，无 `READ_FAIL`（`meta.txt` 无 READ_FAIL；`.err` 全 0 字节）。

### 3.1 app `environ`（6458 B，40 项变量；5 时点 sha 一致 `eded8394f7ab0867d3b3482d3e66dfccffee1c40a910a7636b8b741e35a9703d`）

| 类别 | 变量（原样） | 与 ZUXOS app environ 对照 |
|---|---|---|
| droidloom 注入 | `DROIDLOOM_CELL=1` | ZUXOS 无 |
| 预加载 | `LD_PRELOAD=/system/lib64/bootstrap/libclang_rt.hwasan-aarch64-android.so` | ZUXOS 无（且 ZUXOS 有 `MEMTAG_OPTIONS=off`，cell 无） |
| 宿主/systemd 泄漏 | `INVOCATION_ID=b52ef6ee5ea44b9e829c865407af3219`、`JOURNAL_STREAM=12:4645484`、`MEMORY_PRESSURE_WATCH=/sys/fs/cgroup/system.slice/droidloomd.service/memory.pressure`、`MEMORY_PRESSURE_WRITE=c29tZSAyMDAwMDAgMjAwMDAwMAA=`、`RUNTIME_DIRECTORY=/run/droidloom`、`SYSTEMD_EXEC_PID=2205950`、`USER=root`、`XDG_DATA_DIRS=/var/lib/flatpak/exports/share:/usr/local/share/:/usr/share/` | ZUXOS 全无 |
| 宿主 locale | `LANG=zh_CN.UTF-8`、`LANGUAGE=zh_CN:zh`、`LC_ADDRESS/IDENTIFICATION/MEASUREMENT/MONETARY/NAME/NUMERIC/PAPER/TELEPHONE/TIME=zh_CN.UTF-8`（共 11 项） | ZUXOS 全无 |
| Android 标准 | `ANDROID_DATA=/data`、`ANDROID_ROOT=/system`、`ANDROID_STORAGE=/storage`、`ASEC_MOUNTPOINT=/mnt/asec`、`LOOP_MOUNTPOINT=/mnt/obb`、`PATH=…`（与 ZUXOS 相同：`/product/bin:/apex/com.android.runtime/bin:/apex/com.android.art/bin:/apex/com.android.virt/bin:/system_ext/bin:/system/bin:/system/xbin:/odm/bin:/vendor/bin:/vendor/xbin`）、`ANDROID_BOOTLOGO=1`、`ANDROID_ASSETS=/system/app`、`ANDROID_ART_ROOT=/apex/com.android.art`、`ANDROID_I18N_ROOT=/apex/com.android.i18n`、`ANDROID_TZDATA_ROOT=/apex/com.android.tzdata`、`EXTERNAL_STORAGE=/sdcard`、`DOWNLOAD_CACHE=/data/cache`、`BOOTCLASSPATH=…`、`DEX2OATBOOTCLASSPATH=…`、`SYSTEMSERVERCLASSPATH=…`、`STANDALONE_SYSTEMSERVER_JARS=…`、`ANDROID_SOCKET_zygote=22`、`ANDROID_SOCKET_usap_pool_primary=23` | 同源（socket 号 ZUXOS 24/25 不同属正常） |

> 完整原文：`e0b/app/2241308-2000/environ`（NUL 分隔）与 `environ.txt`（换行版）；五时点一致。ZUXOS 对照：`device/out/limbus-rootcap-20261225b/r3r4/r4b-out/snapshot/environ`（19 项）。

### 3.2 app `status`（5 时点；`e0b/app/<pid>-*/status`）

| 时点 | State | Threads | TracerPid | NoNewPrivs | Seccomp | Seccomp_filters |
|---|---|---|---|---|---|---|
| +201 ms | S (sleeping) | 25 | 0 | 0 | 2 | 1 |
| +500 ms | S | 25 | 0 | 0 | 2 | 1 |
| +1062 ms | S | 56 | 0 | 0 | 2 | 1 |
| +1557 ms | S | 91 | 0 | 0 | 2 | 1 |
| +2050 ms | R (running) | 106 | 0 | 0 | 2 | 1 |

Uid/Gid 均 `10105`；`CapEff=0`；`VmRSS` 863,224 kB（+2050 ms）；`Threads` 增长反映启动期线程创建。cell shell 经 adb 读同一进程 `cat /proc/5215/status` rc=0（1179 B），读数一致（`Name: n.LimbusCompany`, `Pid 5215`, `TracerPid 0`, `Seccomp 2/1`）；shell 读 `environ`/`mountstats`/`maps` 被 Linux proc 权限拒绝（`Permission denied`，`e0b/shell/shell-*.err`）属预期，改由 host root `/proc/<hostpid>/...` 无 attach 读取成功。

### 3.3 app `mounts` / `mountstats`

- `mounts`：**340 行**、31,603 B、sha256 `cdd17c4d9adfb1108cee4b746b7e3d02e4ae3551db97ba27cf403b6593df2a0c`（与 cell shell `shell-mounts.out` 同 sha；5 时点一致）。`seclabel` 0 行；`/dev/loop0` erofs（`/apex`, `/bootstrap-apex`, `/config`, `/data`, `/data_mirror` 等）；`/dev/sda17` ext4 rw（`/data`, `/data/media/0/*`, `/data/user/0` 等，98 行）；`droidloom` 串 **94 行**（`/apex/com.android.hardware.audio.droidloom` 2 行；`/dev/socket/droidloom*` 15 行；`droidloom-u1001` sysfs bind 61 行；`/vendor/etc/init/droidloom-*` 2 行、`/vendor/lib64/libdroidloom_*.so` 11 行、`/droidloom/{ime,classpath-compat,wifi}` 3 行等）。
- `mountstats`：**340 行**、27,677 B、sha256 `945d76e6827bbce24b5644e7f0c6a38511a93b16ce39adbe38ae3df6dc351056`（5 时点一致）；行格式为 `device <src> mounted on <dst> with fstype <fs>`，与 mounts 一一对应（`droidloom` 94 行、`/dev/sda17` 98 行）；无 per-mount 统计计数行（当前内核/Android 视图仅列设备/挂载点/fstype）。
- 对照：ZUXOS 同版 app `mounts`/`mountstats` 各 164 行；历史 c14（该日 67 期）cell shell mounts 332 行（现态 340 行；差异来源 74 升级或现态编排，**未证实**，本轮不归因）。

### 3.4 app `maps`（3187→4370 行，随启动增长；`e0b/app/.../maps`）

- 行数：+201ms `3187`、+500ms `3193`、+1062ms `3614`、+1557ms `3970`、+2050ms `4370`（unique path 1927）。含 `(deleted)` 行 42（memfd jit-cache / MessageQueue / fontMap 等）。
- 关键映射（+2050ms）：`libcovault-appsec.so` 4 段（含 `rwxp` 代码段 `ff8cc4406000-…`）、`libclang_rt.hwasan-aarch64-android.so` 3 段（`/system/lib64/bootstrap/…`，对应 environ `LD_PRELOAD`）、`DroidloomFrameworkDisplayOverlay.apk` 2 段 + 其 idmap、`android-droidloom_dynamic_0` idmap、`cuttlefish_overlay_nfc.apk` + idmap、`libil2cpp.so`/`libunity.so`/`libmain.so`/`base.odex`/`base.apk`/`global-metadata.dat` 等正常 app 映射。
- 敏感关键词 `magisk|supol|xposed|frida|substrate|kernelsu|riru|zygisk` 命中 **0**；`libbinder` 10 行（品牌串内容不在 maps 文本里）。ZUXOS 同版 maps 3457 行，无 hwasan（有同样 `libcovault-appsec.so` 4 段）。

### 3.5 app 命名空间 `/sys/module` 与 `/proc/modules`、路径 stat 视图（`app-view.txt`，5 时点一致）

- `/proc/2241308/root/sys/module`：`stat_rc=1`（`No such file or directory`）、`ls` ENOENT、`module_count=0`（5 个时点均同）。
- `/proc/2241308/root/sys`：6 项（`block bus class dev devices fs`）；`/sys/class`=`power_supply`；`/sys/fs`=`bpf cgroup fuse`（与 shell 视图一致，**app 视角与 shell 视角同构**）。
- `/proc/2241308/root/proc/modules`：**52 行**（与 shell 面同行数；地址列非零，如 `xt_conntrack … 0xffffd1a74c6da000`）。
- `/proc/2241308/root` 路径 stat（host-root 读取 app 命名空间 root）：`/data/adb` stat_rc=0（目录存在）；`/data/adb/magisk_simple`、`/system/bin/su`、`/system/xbin/su`、`/vendor/bin/su`、`/vendor/xbin/su`、`/sbin/su`、`/su`、`/subin`、`/system/lib/libsupol.so`、`/system/lib64/libsupol.so`、`/system/etc/init.d/99SuperSUDaemon`、`/dev/.su.d`、`/dev/.magisk.unblock`、`/sbin/.magisk`、`/system/xbin/{.tmpsu,daemonsu,sugote,sugote-mksh}`、`/system/app/Superuser.apk`、`/system/lib/egl/libGLESv1_CM_tiantianVM.so`、`/system/priv-app/LDAppStore` 全部 `stat_rc=1` ENOENT。⇒ E0a 的 `denied` 项已由 app 命名空间 root 视角闭合为 absent。

### 3.6 基线三判据与 `.sealing_reports`（只读）

| 判据 | 本次读数 | 证据 |
|---|---|---|
| `.hkr Root_Detection` | `Root_Detection=1`、`ErrCode=20059`、`hackingDetectedTimeFromLaunch=84`、`KERNEL_VER=7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`、`Emulator_Detection=`（空）、`createdTime=2026-12-28 05:52:21AM GMT`、`GUID=b6289b0b-…`（App 自建 `2026-12-28PM015221.hkr`，779 B） | `e0b/sealing/files/com_ProjectMoon_LimbusCompany/2026-12-28PM015221.hkr`、`e0b/baseline/sealing-new-contents.txt` |
| logcat `Kill Process` | `Kill Process` 行 **1** 条：`12-28 13:52:21.217 5215 5239 E AppSealing: !!!!!!!!!!! Kill Process ..........................[20059]`；`20059` 行 1 条；`AppSealing` 总行 13；`Initiate` `13:52:21.094`；t0 `05:52:21.020Z` ⇒ Kill 约 **+0.197 s** | `e0b/logcat/appsealing-extract.txt`、`e0b/logcat/logcat-dump.txt` |
| 存活时长 | 主进程 host pid 2241308：`68 ms` 首见 → `3231 ms` 仍见 → `3299 ms` 消失；logcat `Process com.ProjectMoon.LimbusCompany (pid 5215) has died` @`13:52:24.290`（signal 14 Alarm clock，t0+~3.25 s）；uid 10105 全部进程 `6960 ms` 清空；`alive_at_end=0`；**<60 s** | `e0b/alive-samples.txt`、`e0b/launch.txt`、`e0b/logcat/appsealing-extract.txt` |
| 旁文件 | `PM015221.ro` 703 B：`Root_Detection=`（空）、`ErrCode=20061`、`hackingDetectedTimeFromLaunch=73`；`PM015221.str` 634 B；稍后 App 自建 `PM015232.ro`（20061）与 `PM015232.so.hkr`（20059）——13:52:32 命名/13:55 读回可见 | `e0b/sealing-late-files-content.txt`、`logs/cleanup-readback.txt` |
| `.sealing_reports` 前后 sha | 前 5 件 `AM031127.hkr` `930e6b33…`、`AM031138.ro` `33b2e024…`、`AM031138.so.hkr` `e36c4d2b…`、`requestExit.ext` `6e340b9c…`、`working` `e3b0c442…`：**前后逐一相等**；新增 3 件由 App 自建（拷贝件 sha 与原件一致）；清理后复读 5 件旧件 sha 仍一致（新增 2 件 `PM015232` 由 App 自建，sha `8d3f45f2…`/`24993d3f…`） | `e0b/baseline/sealing-before.sha256`、`e0b/sealing/sealing-after.sha256`、`e0b/sealing/sealing-copies.sha256`、`logs/cleanup-readback.txt`、`logs/tmp-cleanup-20261228.txt` |

## 4. 对静态报告 §3 候选面的逐项判读（本轮读数更新；因果状态只用未解/未证实/未上机/未部署）

| # | 候选面 | 本轮读数（E0a/E0b） | 判读与后续 |
|---|---|---|---|
| 1 | 首批属性 6 键 | 未新增 6 键系统化采样；E0a 只读 `getprop ro.build.fingerprint`=`Lenovo/droidloom_elden/elden:17/CP2A.260605.016/15885347:user/release-keys`（与基线一致）；E0b 包信息确认 1.122.0/versionCode 514；app environ 中无属性值 | 单键历史阴性不变；**组合/一致性未证实**，需 **E3**（改 supervisor 身份生成，高风险，需批准；本轮**未上机/未部署**） |
| 2 | PATH 目录 `su` 检查（静态分支） | cell app/shell PATH 相同（含 `/system/bin`、`/system/xbin`、`/vendor/bin`、`/vendor/xbin`）；上述目录下 `su` 全部 absent；`/vendor/xbin` 不存在；`command -v su` rc=1 | 该分支在 cell **无命中对象** ⇒ 降级；**E4 不再投**（仅当后续出现 PATH 内 su 才需）；因果**未证实** |
| 3 | root/hook 路径清单（首批 55 项） | 29 条未探针 root/hook：28 absent + `magisk_simple` shell denied/app root ENOENT ⇒ **0 present**；历史 31 项已 absent；`/system/xbin` 仅 README；`/dev/__properties__/u:object_r:build_bootimage_prop:s0` 为正常属性文件（非 root hook）；未发现 su/magisk/xposed/supol/subin/sugote/daemonsu/superuser 实体 | 文件存在类 root 路径候选**大幅降级**（cell 上无可命中实体）；剩余可能仅在运行时解密路径/未列路径/非文件判据；因果**未证实** |
| 4 | 模拟器/VM 路径（79 项首批） | 未被覆盖的 68 条非 root 路径：65 absent；3 present 均为正常系统对象（`//system/priv-app` 目录、`build_bootimage_prop` 属性文件、`/proc/modules`）；全部 `/sys/module/*`、vbox/redfinger、nox/memu/ld 数据/存储路径 absent；`.hkr Emulator_Detection=` 空 | 模拟器路径存在候选**降级**（无模拟器实体）；`//sys/module` 缺失另归 #5；因果**未证实** |
| 5 | `/sys/module` 可见性 | **当前 cell 仍 ENOENT**：shell 与 app root 视角双面复测，`/sys` 仅 6 项、`/sys/class` 1 项、`/sys/kernel` ENOENT；`/proc/modules` 52 行 | 结构差异**仍然存在** ⇒ 升为最高价值单变量候选；**E1**（暴露 `/sys/module`，需改 supervisor 挂载编排/重启 cell）**需批准、未上机/未部署**；是否触发 20059 **未证实** |
| 6 | `/proc/modules` 内容 | app/shell 均 52 行；无 `kernelsu/ksu/susfs/vbox/goldfish/ranchu/qemu` token；ZUXOS 499 行含 kernelsu 却存活；9 次 open 目标模块名仍未知（无 ftrace，只读窗不做） | 方向相反（更"干净"仍杀）⇒ 维持**未证实**；不建议改模块（需内核，超边界） |
| 7 | app `environ`（U3） | **已实读**：40 变量，含 `DROIDLOOM_CELL=1`、`LD_PRELOAD=…libclang_rt.hwasan-aarch64-android.so`、8 项 systemd/宿主变量、11 项中文 locale 变量；ZUXOS 仅 19 项无上述变量；app maps 实载 hwasan 3 段 | 差异**客观存在**；因果**未证实** ⇒ 升为最高价值单变量候选；**E2**（干净化 app/zygote environ；注意 `DROIDLOOM_CELL` 被多处补丁消费、`LD_PRELOAD` 影响 SELinux interposer；需改 supervisor/framework 并重启 cell）**需批准、未上机/未部署** |
| 8 | app `maps` 内容 | 5 时点快照落盘（3187→4370 行）：含 `libcovault-appsec.so`、hwasan、droidloom overlay/idmap、cuttlefish overlay；敏感 root/frida 关键词 0；含 `DroidloomFrameworkDisplayOverlay.apk`/idmap、`android-droidloom_dynamic_0` idmap | 内容已取到；因果**未证实**（1.122.0 ftrace 未见 app 读 maps；maps 语义难单变量）⇒ 维持低-中优先，不单独投 |
| 9 | mounts / mountstats（C4/U5） | app 两面 340 行实读，mounts sha 与 shell 相同；`seclabel` 0；94 行 droidloom + 98 行 `/dev/sda17`；ZUXOS 164 行；内容已存证 | 文本匹配历史 R1 阴性；`mountstats` 内容已首次落盘供后续比对；因果**未证实** ⇒ 降级，不新增写实验（C4 低优先） |
| 10 | SELinux（C1） | 本轮未重测 `getenforce`/`/sys/fs/selinux`（前轮同 cell 读数 Disabled）；app status 无 SELinux 面新增读数 | 维持历史阴性 + **未证实**；E5 需重编内核，成本高/低优先，**未上机/未部署** |
| 11 | seccomp（C2） | cell app `Seccomp=2/1`、`TracerPid=0`、`NoNewPrivs=0`；与 ZUXOS app 快照**同值** | C2 差异面**降级/排除**（app 对 app 无差异）；不投单变量；因果**未证实** |
| 12 | 内核 uname / `KERNEL_VER` | uname 与 `.hkr KERNEL_VER` 同为 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`；无新差异证据 | 维持历史单变量阴性（后缀）/平台串需整核；E 类低优先，**未上机/未部署** |
| 13 | 包名 / `//system/priv-app` | `//system/priv-app` 目录存在（44 项），`LDAppStore` absent；未做 droidloom 包匹配测试 | 包名候选**未证实**；需 ZUXOS 阳性对照（E6）或重建镜像，**未上机/未部署** |
| 14 | `/proc/<tid>/status` 线程扫描 | app `status` 5 时点：`TracerPid=0`、线程 25→106；无 tracer；未做线程名枚举 | 无差异证据；维持**未证实**低优先 |
| 15 | `libbinder.so` 品牌串 / cell 运行形态 | app maps 仅见 10 行 libbinder 映射路径（无内容串）；未对 `/system/lib64/libbinder.so` 内容复测；cell 保持运行（未改镜像） | 维持**未证实**，须重建镜像（超边界）；不投 |

**候选降级清单**：PATH-su（#2）、root/hook 路径存在（#3）、emulator 路径存在（#4）、seccomp（#11）、mounts 文本（#9 保持历史阴性）、属性单键（#1 历史阴性）。**仍高价值、待批准单变量**：`/sys/module` 可见性（#5，E1）与 app environ/`LD_PRELOAD`/宿主环境泄漏（#7，E2）；属性组一致性（#1，E3）保留但风险高；其余低优先/超边界。

## 5. 建议的后续批准实验（本轮均未上机/未部署）

1. **E1（P0 候选，需批准）**：单变量在 cell 命名空间暴露 `/sys/module`（改 supervisor `/sys` 挂载编排或增加只读 bind，需 release 74 源码/在役件可复现、备份 sha、重编/替换 `droidloom-supervisor`、重启 cell）。判据：`ls /sys/module` 出现且项数>0 + 三判据（`.hkr Root_Detection=0` ∧ logcat `Kill Process=0` ∧ 存活>60 s）；阴性对照回滚旧件重启仍 20059。风险：中（cell 入口二进制/重启；需在役件备份与读回）。
2. **E2（P0 候选，需批准）**：单变量干净化 app/zygote 环境。本轮实测不仅 `DROIDLOOM_CELL`/`LD_PRELOAD`，还泄漏 8 项宿主/systemd 变量与 11 项宿主 locale；建议最小步骤先只摘 `DROIDLOOM_CELL` 或只摘 `LD_PRELOAD`（一次一项），并同步评估是否还需清理其余宿主变量（否则单项阴性不能排除组合）。**注意**：`DROIDLOOM_CELL` 被 12+ 处 AOSP/droidloom 补丁消费，`LD_PRELOAD` 是 SELinux interposer/hwasan preload，改动可能致 cell 不 ready；若必须改 framework/zygote/image ⇒ 另行批准（超本轮边界）。判据同上 + app environ 读回差异变量消失。
3. **E3（P1/P2，需批准、高风险）**：属性组一致性（6 键整组视为单变量）仍可投，但历史同改曾打断 PM 解析；仅在 E1/E2 均阴性后再议。
4. **E4 不投**：cell 上 PATH 目录无 `su`，`/vendor/*/su` absent；除非仅做阴性对照。
5. **E5/E6**：SELinux 内核重建（E5）与 ZUXOS 包名阳性对照（E6）维持低优先/需另行批准（含切槽/刷写门槛）；本轮不投。
6. 任何写实验前均须重新取当日基线三判据、备份/读回、遵守 `.sealing_reports` 只读与屏态 teardown。

## 6. 证据索引（`integrity/evidence/droidloom-e0a-e0b-20261228/`）

| 路径 | 内容 |
|---|---|
| `preflight-20261228.txt` | 设备/cell/包/preflight 读数（boot_id、uname、droidloomctl、adb、包版本、sealing 前 sha） |
| `scripts/e0a-probe.sh`、`scripts/e0a-cell.sh` | E0a wrapper 与 cell 侧只读探针（97 路径 + 对照 + `/sys`/extras） |
| `e0a/e0a-probe-raw.txt` | E0a 原始输出（234 行；含 lock/时间/全部 probe 行） |
| `e0a/e0a-errno-investigation.txt` | toybox `ls -ld` EINVAL 误报调查（stat errno 对照；阴性/阳性样例） |
| `e0a/paths.tsv` | 124 行结构化结果（header + controls 12 / unprobed97 97 / extras 14；含 result/stat_rc/test_e/test_L/note） |
| `e0a/summary.txt` | E0a 汇总计数（97 = 3 present + 93 absent + 1 denied；root 29；sysmodule ENOENT；proc/modules 52 行） |
| `scripts/e0b-capture.sh` | E0b 采集脚本（一次 launch + 5 时点快照 + logcat + sealing 只读拷贝） |
| `e0b/e0b-run.log` | E0b wrapper 全日志 |
| `e0b/launch.txt`、`launch-t0-utc.txt`、`am-start.txt`、`alive-samples.txt` | t0/首见/主进程/存活采样/死亡判据 |
| `e0b/app/2241308-{200,500,1000,1500,2000}/` | 每时点 `environ(.txt)`、`mounts`、`mountstats`、`maps`、`status`、`cmdline`、`meta.txt`、`app-view.txt`（含 `.err` 空文件） |
| `e0b/shell/` | cell shell 经 adb 对 app pid `5215` 的对照读取（status/mounts 成功；environ/mountstats/maps Permission denied 记录） |
| `e0b/baseline/`、`e0b/sealing/` | `.sealing_reports` 前/后 sha、文件表、拷贝件与内容；`sealing-late-files-content.txt`（PM015232 只读内容） |
| `e0b/logcat/{logcat-dump.txt,appsealing-extract.txt}` | logcat 全量与 AppSealing/Kill Process 提取（Kill [20059] 1 条 @13:52:21.217） |
| `logs/cleanup-readback.txt`、`logs/final-readback.txt`、`logs/who-final.txt`、`logs/tmp-cleanup-20261228.txt` | 清理与收尾读回（平板 `/tmp`、cell `/data/local/tmp`、boot_id、who、sealing 后 sha、屏态、补清夹具） |
| `restore/screen-teardown-droidloom-e0a-e0b.txt`、`logs/screen-teardown*.out` | 屏态收尾 `fixture-screen-teardown.sh --mode blank` = PASS 证据 |

复跑说明：E0a/E0b 脚本在 `scripts/`（host wrapper 与 cell 侧脚本；本次运行经 `device-lock` + `device-ctl put /tmp` + `sh`，跑完已删平板 `/tmp`）。本轮只读证据均已回拷到本目录，无设备侧残留。

## 7. 状态分档（状态词严格限定：未解 / 未证实 / 未上机 / 未部署）

- **未解**：droidloom cell `Root_Detection=1/20059` 根因。
- **未证实**：`/sys/module` ENOENT 是否触发 20059；app environ（`DROIDLOOM_CELL`/`LD_PRELOAD`/宿主 systemd·locale 变量）是否触发 20059；属性组一致性；mounts/mountstats 内容；maps 语义；`/proc/modules` 9 次 open 的模块名；包名面。已降级候选（PATH-su、root/emulator 路径存在、seccomp、mounts 文本）同样**未证实**参与 20059。
- **未上机**：E1–E6 全部写实验（未执行；本轮仅 E0a/E0b 只读窗已执行）。E0a/E0b 的脚本与读数已在设备上跑过，但**任何写实验、替换 supervisor/内核/镜像、切槽**均未上机。
- **未部署**：本轮零系统配置/二进制/镜像/supervisor/cell.json 改动；未部署任何候选修复；`.sealing_reports` 未写未删；未 commit/push。
