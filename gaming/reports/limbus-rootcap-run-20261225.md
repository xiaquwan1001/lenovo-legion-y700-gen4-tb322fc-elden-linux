# Limbus rootcap 实机一次跑（2026-12-25，本机 Y700 a 槽 ZUXOS + KernelSU-Next）

> 性质：**设备侧实跑记录**。目标 = 本机平板 `HA2EXB0E`（TB322FC / a 槽 ZUXOS 1.5.10.259，Android 16，6.6.118-android15-8）。
> 写面（全部在 `device/scripts/device-lock.sh` 持锁内）：APK 安装、`vbmeta_a`+`init_boot_a` 刷写（经父会话裁定按「人工等价 fastboot 写」）、
> KernelSU-Next Manager APK 安装、Manager 设置里开 `ADB Root`（触发了 Manager 自身安装 ksud 用户态）、tracefs 临时探针（已清）、
> `.sealing_reports` **只读**拷出、`/proc/<pid>/mem` 非 ptrace 读取、`svc power stayon` 临时值（已还原 0）。
> 未做：不改 SELinux（全程 Enforcing）、不 ptrace/Frida/LD_PRELOAD、不写/删 `.sealing_reports`、不装模块/metamodule、
> 不碰 super/userdata/linux17/boot_b/GPT、未 git commit。
> 证据根：`device/out/limbus-rootcap-20261225/`（下称 `OUT`）；备份：`device/backup/limbus-rootcap-20261225/`。

---

## 0. 结论（数字先行）

| 步 | 结果 |
|---|---|
| 装包 | **成功**：`install-multiple -r` Success；`versionName=1.118.0`、`versionCode=487`、`primaryCpuAbi=arm64-v8a`；`resolve-activity` = `com.ProjectMoon.LimbusCompany/.LimbusCompanyActivity` |
| 刷 root | **成功**：EDL 只读备份齐 → 两条 fastboot 写 OKAY → 重启进桌面 → `veritymode=disabled` / `verifiedbootstate=orange` / `_a`；`/proc/modules` 见 `kernelsu`；KSU Manager 显示**工作中**（LKM GKI2, v3.4.2）；`su -c id` = **uid=0(root)**（context `u:r:ksu:s0`）；写后 EDL 读回 sha **逐字节一致** |
| R0 | **通过**：4 个设备侧 selftest 全 PASS（19/19、17/17、14/14、21/21）；identity gate OK |
| R1 | **完成**：`su -c id`=uid0；Enforcing；libc sha=`62aaee6b…c970`（stock 259 对）；tracefs 有 kprobe/uprobe_events（无 `available_filter_functions`、无 `events/syscalls` 组） |
| R2 | **未杀 + 存活 >5 min**（`Kill Process`=0）；AppSealing 2.35.1.0 载入；`.sealing_reports` 只生成 `.str`+`.ro`，**无 `.hkr`**（等到 +5 min / 首启 +10 min 仍无）；`.ro` 有 **ErrCode=70036 / msg=`PackageManager2 size: 1 (RO)` / hackingDetectedTimeFromLaunch=350–425 ms**，`Root_Detection` 字段为空 |
| R3 | **部分通过（有偏离）**：内核无 `events/syscalls` ⇒ 去掉 3 条 `s:` 行；`--place` 成功（kprobe 120 B + uprobe 675 B）但**事件 enable=0**，手工 `echo 1 > events/{kprobes,uprobes}/*/enable` 后才出事件；采到 **416,723 条 rcap 行**；`host-parse-trace.py` 归一 task 名后 **verdict=OK**：`app_rows=11711 / in_window=103 / dump_window=7835 / out_of_window=3773 / non_app=405012`；`TRACE_CLEANED` |
| R4 | **快照通过、全量 dump RED（超 256 MiB 上限）**：`WINDOW_OK elapsed=0.16 s`、`TracerPid=0`、snapshot{status,environ,maps,mounts,mountstats,cmdline} 已取；`maps_plan` 选区 702 个 region / 2,647,547,904 B（2.47 GiB）> cap 256 MiB ⇒ `dump_rc=4`、`regions/` 空。**补充定向 dump**（只读 `libcovault-appsec.so`+`base.apk` 8 个 region，共 11.57 MiB）成功，strings 扫描命中 root/detection 字样 |
| 反作弊探测（证据） | AppSealing `libcovault-appsec.so` 在内存里带 `root_detection / hackingdetectedtimefromlaunch / sealing_reports / kill process / /proc/self/maps / /system/build.prop / frida`；ftrace 抓到进程内 `Thread-4`（pid 15193）**两轮** 49 条 magisk/su/superuser 路径 `faccess`（rel **+5.51 s** 与 **+10.25 s**）、`+10.26 s` 读属性 `supolicy.loaded`/`init.svc.daemonsu`/`sukernel.daemonsu.launch`/`init.svc.su_daemon`、`+0.379 s` 有 `Firebase_Backgr` 线程 `faccess(/system/xbin/su,/system/app/Superuser.apk)` |

---

## 1. 设备身份与执行纪律

- `adb devices -l`：`HA2EXB0E device product:TB322FC_PRC model:TB322FC device:TB322FC`（同总线另有 vivo `10AF5J0FHQ0039G`、P40 `MDX5T20730009849`，全程未作为 `-s`）。
- 所有设备动作 `device/scripts/device-lock.sh -w … bash -c`；所有 adb 带 `-s HA2EXB0E`；外部命令 `timeout -k`；设备侧脚本 POSIX sh、`adb push` 到 `/tmp` 再 `sh`。
- 只读核查（`OUT/logs/01-readonly.log`）：起始 a 槽 Android 已进桌面；`ro.boot.slot_suffix=_a`、`ro.boot.veritymode=disabled`、`ro.boot.verifiedbootstate=orange`、`ro.boot.flash.locked=0`、`ro.boot.vbmeta.device_state=unlocked`、`ro.debuggable=0`、`ro.adb.secure=1`、Enforcing；无 `su`（刷前未 root）；Limbus 未装。

## 2. 装包（Limbus 1.118.0）

- sha（主机，与 `device/out/limbus-howto-20261205/40-apk-sha.txt` 一致）：
  `base.apk` = `32cbf497a276f182116f52d2c79ad5c7713ac1cfca374b8552b0c304cb9d22da`（32,089,880 B）；
  `split.arm64_v8a.apk` = `ce2c8ca3dc2bd15583ab41bea0a0a6add986f65e0979a49ebf4ce1b149f4e8aa`（63,989,568 B）。
  （`RUNBOOK §5` 把 split 大小写成 3,164,608 B，与实物不符；sha 对。）
- `adb -s HA2EXB0E install-multiple -r base.apk split.arm64_v8a.apk` → `Success`（`OUT/logs/02-install.log`）。
- `pm path` 两条（`base.apk` + `split_config.arm64_v8a.apk`）；`dumpsys package`：`versionCode=487 versionName=1.118.0 primaryCpuAbi=arm64-v8a`；`resolve-activity` = `com.ProjectMoon.LimbusCompany/.LimbusCompanyActivity`；`pm list packages|grep -i limbus` = `package:com.ProjectMoon.LimbusCompany`（`OUT/logs/02-*.txt`）。
- 未另找「完整数据包」：`device/out`、`device/backup`、`gaming`、`Android` 下另无 limbus 的 obb/数据包（仅上述两 apk）。安装包自带 obb? 否。

## 3. Root 刷入

### 3.1 写前备份（新鲜 EDL 只读）

`device/backup/limbus-rootcap-20261225/pre/`（`qdl -s ufs <loader> read`，只读）：
- `vbmeta_a.bin` = `419e01ac8af7345e69a0f7f43d0e08a71079e912c9add92a5748cf1876716f31`（自签 Flags=1；与 12-21 备份一致）
- `init_boot_a.bin` = `e8206b81d5523d52c96f8f2eb11dfade3e80edcc4b76b796a7f74d6f45c25033`（原厂 259；与 12-21 一致）
- `misc-head4k.bin` = `8ac9baa0ce2f52dda6debef8f8ffb4fcd8e85d44bf05882dbcb552dd06b46881`（内容 = `bootonce-bootloader`；这是 `adb reboot bootloader` 写的 BCB，**非**全 0 件）
- 另有 `OUT/logs/05-edl-backup.log`（qdl 读 3 段成功 + 自动 reset 后 30 s 回 Android）。

### 3.2 门（实测）与两条脚本硬门缺陷

- 任务包自检：`device/out/android-root-20261119` `sha256sum -c SHA256SUMS` = 8/8 OK；`avbtool verify_image`(init_boot_ksu.img) = Successfully verified（`OUT/logs/04-*`）。
- fastboot 实测：`current-slot=a`、`unlocked=yes`、`product=elden_prc_wifi`、`slot-unbootable:a=no`、`slot-successful:a=yes`、`slot-retry-count:a=2`；`partition-size:{init_boot_a,vbmeta_a}` = `0x800000` / `0x10000`；GPT 四尺寸归一后全等（`linux17=0x3040000000`、`userdata=0x402fe53000`、`super=0x580000000`、`pstoreblk=0x800000`）。
- **`android-ksu-flash.sh` §2b 假 DRIFT**：`userdata` 期望小写 `0x402fe53000`，fastboot 返回大写 `0x402FE53000`，脚本 `[ "$_got" = "$_want" ]` 大小写敏感 → `GPT-GUARD FAIL`（另三项因无 A–F 字母才 PASS）→ `--apply` 会 exit 3。**几何实际一致，是脚本缺陷**。
- **`android-ksu-flash.sh` §2c product 门**：脚本要求 `product=TB322FC`，但本机 ABL `getvar product` 恒为 `elden_prc_wifi`（`device/docs/DEVICE/README.md`：TB322FC=代号 elden=`elden_prc_wifi`；`device/scripts/slot-switch.sh` 也按后者匹配）→ `--apply` 会 exit 4。脚本无覆盖开关。
- 两处缺陷由父会话裁定 → **人工等价**执行（不改脚本）：用实测等价判据（slot=a、unlocked=yes、SN/代号、GPT 四尺寸归一、`slot-unbootable:a=no`）。

### 3.3 刷写与写后读回

- `fastboot -s HA2EXB0E flash vbmeta_a device/out/android-root-20261119/vbmeta_a_root.img` → `Sending 'vbmeta_a' (64 KB) OKAY` / `Writing OKAY`；
  `… flash init_boot_a …/init_boot_ksu.img` → `Sending 'init_boot_a' (8192 KB) OKAY` / `Writing OKAY`；`fastboot reboot` → adb 21 s 上线（`OUT/logs/06-gates-and-flash.log`）。
  （flash 前 fastboot 客户端打印 `Fetching super … FAILED (unknown command)`，属本机 ABL 不支持 fetch 的已知行为，不影响两条 flash。）
- 启动后：`boot_completed=1`、`slot=_a`、`veritymode=disabled`、`verifiedbootstate=orange`；`/proc/modules` 有 `kernelsu 434176 0 - Live (O)`；两次重启均正常回 Android（`OUT/logs/07-post-root-verify.log`、`logs/23-reboot-and-su.log`）。
- **写后 EDL 读回**（`OUT/logs/41-readback-verify.log`，`device/backup/limbus-rootcap-20261225/post/`）：
  `vbmeta_a.bin` = `5d93ba43b0e9b96876ebd1e26e6bb1830d240049ca077a7fceab8f25a20aa7bd`（= `vbmeta_a_root.img`）；
  `init_boot_a.bin` = `e30ce75d380f6b273f6730b127c148edc50438d91144819174113268d118c88b`（= `init_boot_ksu.img`）。读回后 adb 30 s 回 Android。

### 3.4 su 为什么一开始不可用 + 修复（人工代点屏）

- 刷完首启：`su -c id` → `/system/bin/sh: su: inaccessible or not found` rc=127；Manager（已装 `~/下载/KernelSU_Next_v3.4.2_33355-release.apk`，包名 **`com.rifsxd.ksunext`**，`v3.4.2 / 33355-5`）首页显示「**工作中** | LKM (GKI2) | Custom | 超级用户 0 | 模块 0 | 元模块状态 未安装」，`传统 SU 命令支持`=**on** 但 `su` 仍 not found；当时 `/data/adb/ksud` 不存在（LKM 用户态没装）。
- 父会话授权「只为让 KSU 用户态/su 可用」代点屏后：在 Manager **设置** tab 打开 **`ADB Root`** 开关（`以 root 权限运行 adbd`）→ Manager 自动安装 LKM 用户态。
- 结果（`OUT/logs/36-root-state.txt`）：`/data/adb/ksud`（7,059,584 B）、`/data/adb/ksu/bin/{bootctl,busybox,ksud->/data/adb/ksud,resetprop->/data/adb/ksud}`、`/data/adb/ksu/.feature_config`、`/system/bin/su`（7,059,584 B）出现；
  `adb -s HA2EXB0E shell id` → `uid=0(root) … context=u:r:ksu:s0`；`su -c id` → `uid=0(root)`；`adb root` → `adbd is already running as root`。
- 设备上**无任何模块/metamodule/SUSFS/Shamiko/Zygisk**（`/data/adb/modules` 空、`/sys/kernel/susfs` 不存在）。
- 为了截屏/UI dump 期间屏幕不 30 s 就灭：临时 `svc power stayon usb`（`stay_on_while_plugged_in` 0→2），**收尾已改回 0**（`OUT/logs/42-final-state.txt`）。

## 4. R0（部署 + 自测 + 身份闸）— 通过

- 推包到 `/tmp/limbus-rootcap`（注意：r121 包要 `adb push $R121/. /tmp/limbus-rootcap/` 平铺；第一次 `push $R121/` 进了子目录导致 2 个 selftest rc=127，已修）。
- 4 个设备侧 `--self-test`：`device-ftrace-rootcap.sh` 19/19、`device-mem-dump.sh` 17/17、`device-preflight.sh` 14/14、`device-window-sampler.sh` 21/21（`OUT/r0/selftest-summary.txt`）。
- identity：`serial=HA2EXB0E`、`slot_suffix=_a`、`model=TB322FC`、`veritymode=disabled`、`verifiedbootstate=orange`、`build_display_id=TB322FC_CN_OPEN_USER_Q00041.1_W_ZUXOS_1.5.10.259_ST_260611`（`OUT/r0/identity.log`）。

## 5. R1 只读基线（`OUT/r1/`）

- `su -c id` = `uid=0(root)`；`getenforce` = `Enforcing`；`which su` = `/system/bin/su`。
- libc：`62aaee6b74567fcb6c9e604bc3ef5f8b287f15b91fde33a3cbd8a1060a47c970`（=stock 259 期望，1,226,152 B）。
- tracefs：`/sys/kernel/tracing` 在；`kprobe_events`/`uprobe_events` 在；**`available_filter_functions` 不存在**；`events/syscalls` **组不存在**（171 个 event 组）；初始 `buffer_size_kb=7 (expanded 1408)`、`buffer_total_size_kb=56 (expanded 11264)`。
- `.sealing_reports` 启动前不存在；`/data/adb/modules` 空；`/sys/kernel/susfs` 不存在；`/proc/modules` 前 20 无 ksu（但 `grep kernelsu` 有：见 §3.3）。

## 6. R2 基线（`OUT/r2/`）— 未杀 + 存活 >5 min；有 ErrCode 70036

- 启动：`monkey -p com.ProjectMoon.LimbusCompany -c android.intent.category.LAUNCHER 1` → `Events injected: 1`。
- `logcat -d -s AppSealing`：`BUILD VERSION : 2.35.1.0`、`Initiate AppSealing Security : ARM64 (Core Version = C220605-002)`，主进程 pid 9068 + 隔离服务 9468。
- **`Kill Process` 计数 = 0**（`OUT/r2/kill-count.txt`）；无 `signal(14)+alarm` 杀痕；进程 05:25:53 启动，**05:50:58 仍 ps 在**（pid 9068 / 9146，存活 >5 min，`OUT/logs/38-r2-late-state.txt`）。屏幕截图（`OUT/logs/39-limbus-screen.png`）为系统「目前处于全屏模式」提示 + 游戏助手引导浮层，游戏进程活着。
- `.sealing_reports`（启动前不存在）新建 `com_ProjectMoon_LimbusCompany/`，**只有 `.str` + `.ro` 各 1 个**（`OUT/r2/sealing-post/…`）：
  - `2026-06-11AM052553.str`（627 B）：`Root_Detection` 空、`ErrCode=-1`、`msg=/#@!/LAUNCH`、`dexLoadedTimeFromLaunch=0`。
  - `2026-06-11AM052554.ro`（713 B）：`Root_Detection` 空、**`ErrCode=70036`**、**`msg=/#@!/PackageManager2 size: 1 (RO)`**、**`hackingDetectedTimeFromLaunch=425`**、`dexLoadedTimeFromLaunch=330`。
  - **无 `.hkr`**（+79 s 与 +5 min 各查一次都没有）。
- 套件缺陷记录：`device-window-sampler.sh --wait-death /tmp/... 85` 输出 `NO_PID_TIMEOUT wait_max=15`（`OUT/r2/r2-survival.txt`）——本机 app 进程 comm = **`n.LimbusCompany`**（15 字节截断后的样子，不是 `com.ProjectMoon`），`find_pid` 的 `short=first15(pkg)` 匹配不到；存活结论由 ps 实测（05:25:53 → 05:50:58）给出。

## 7. R3 ftrace（`OUT/r3/`，有经批准的偏离）

- 偏离（父会话批准）：内核**无 `events/syscalls` tracepoint 组**（`ls events` 无 syscalls）⇒ 设备 `/tmp` 用去掉 3 条 `s:` 的 spec 副本（`OUT/r3/probes-stock-r121-nosys.spec`：2 kprobe + 7 uprobe）；采集前 `buffer_size_kb` 设 2048/CPU（实际读到 2051，total 16408 ≤ 65536）。
- `device-preflight.sh`（set buffer 后）：`PREFLIGHT_RED ok=10 warn=1 fails=3`——3 条 FAIL 全是 `events/syscalls/sys_enter_*/enable` 缺失；buffer cap 与 libc sha 均 OK。`--probe-write` → `WRITE_PROBE_OK`。`--plan` rc=0。
- `--place` rc=0：`PLACED … buffer_size_kb=2051 kprobe_bytes=120 uprobe_bytes=675`（kprobe `do_sys_openat2`/`do_faccessat` + 7 个 uprobe 都注册成功）。
- **套件缺陷**：`--place` 后 9 个探针事件 `enable=0`（`events/enable` 也是 0，被 `--cleanup` 写成 0 过），首次 launch 抓到 0 条 rcap（trace 仅 2 条 tracing_mark_write）；手工 `echo 1 > events/kprobes/*/enable`、`events/uprobes/*/enable` 后才出事件（先 `ls /` 验证 1507 行 rcap）。
- 第二次 launch（`OUT/r3/launch2.log`，`t0≈uptime 1222.92`）：trace `entries-in-buffer/entries-written: 416738/628638`（`trace-raw2.txt`，40.7 MB）；`grep rcap_` = 416,723 行（`trace-rcap2.txt`）。
- 解析：`host-parse-trace.py` 直接跑 → `malformed_rows=3381 / verdict=RED`，坏行全是 **task 名带空格**（如 `BckgrndExec HP-2342`）→ 套件解析器缺陷。把 task 名空格换 `_` 归一（`trace-rcap2-norm.txt`）后：**`verdict=OK`**，`parsed_rows=416723`、`app_rows=11711`、`non_app_rows=405012`、`t0=1223.237363`、`in_window=103`、`dump_window=7835`、`out_of_window=3773`、`non_app=405012`（`OUT/r3/parse-summary-norm.txt`、`r3-buckets.tsv`）。
- 清场：`TRACE_CLEANED`（`tracing_on=0`、`kprobe_events_bytes=0`、`uprobe_events_bytes=0`、`trace_bytes=515`、`current_tracer=nop`）。
- 采集到的读取集（app 家族 = 11711 行，`--app-match 'com\.ProjectMoon|LimbusCompany|AppSealing'` + `--app-pid <family2.txt 的 tids>`）：
  - **in_window（0…0.2 s）103 行**：`rcap_pserial` 96、`rcap_pfind` 5（`persist.log.tag.`、`log.tag.`、`persist.log.tag`、`log.tag`、`persist.log.tag` 等 logging 键）、`rcap_faccess` 2（`…/shared_prefs/ASANRCollector.xml(.bak)`）。
  - **dump_window（0.2…2.8 s）7835 行**：`rcap_openat2` 821、`rcap_pserial` 4141、`rcap_faccess` 119、`rcap_pfind` 502、`rcap_pget` 286、`rcap_preadcb` 1964、`rcap_pforeach` 2。路径 top：`/dev/random`(65)、`…/shared_prefs/FirebaseHeartBeat…xml`(18)、`/proc/15146` 与 `/proc/15146/comm`(16 each)、`/system/etc/hosts`(9)、`…/databases`(9)、`/proc/self/task/<tid>/status`（每个 tid 7 次）、`/proc/self/fd`(7)、`/proc/self/task`(7)…；全部 app 路径去重 **323 个**。
  - 属性键：app 的 `pfind/pget/preadcb` 里可打印键 **175 个**；top = `persist.debug.binder.max.data`(241)、`persist.sys.lenovo.is_test_mode`(83)、`debug.vendor.perf.smart_touch*(63)`、`ro.arch`(21)、`persist.debug.binder`(20)、`persist.wm.ov.caption.bar.enabled`(20)、`debug.ui.perfmode.enable`(15)、`debug.sqlite.*`(25)、`persist.log.tag*`/`log.tag*`(多处) …

## 8. R4 内存（`OUT/r4/`）

- `device-window-sampler.sh --run n.LimbusCompany /tmp/limbus-rootcap/r4`（PKG 用 comm 值绕过 find_pid 缺陷）：
  `WINDOW_OK elapsed=0.16 win_end=2.8`、`snapshot_rc=0`、**`dump_rc=4`**（`SAMPLE_RED`）、pid=17159（`OUT/r4/r4-out/window-timing.txt`）。
- `snapshot/` 齐全（`status`/`environ`/`maps`/`mounts`/`mountstats`/`cmdline`），**`TracerPid: 0`**（`OUT/r4/r4-out/snapshot/status`）⇒ TracerPid 硬门过、非 ptrace。
- 全量 dump RED 原因：`maps_plan` 选 `r` 且（`libcovault-appsec.so|base.apk|\[anon:|\[heap|memfd|dalvik`）或 `^rw` 的所有 region → `MAPS_SUMMARY selected=702 malformed=0 total_bytes=2647547904 cap_bytes=268435456`（2.47 GiB > 256 MiB）⇒ `dump-plan.txt` 后直接 return 4，`regions/` 空。**Unity 类 app 的 rw/anon 区太大，套件选区规则不适用本目标（待修）**。
- **补充定向 dump**（偏离记录，同一套判据/非 ptrace）：只对 `libcovault-appsec.so`（4 段，1.77 MB）+ `base.apk`（4 段，9.80 MB）共 **11.57 MiB** 做 `dd if=/proc/17159/mem bs=4096 skip= …` → `OUT/r4/r4-directed/r4t-out/regions/region_{1..8}_*.bin`，8/8 rc=0 字节齐。
- `host-scan-memory-strings.py` 逐 region（`OUT/r4/r4-directed/strings-summary.txt`）：
  - `region_2`（libcovault-appsec.so rwxp 1.6 MB）：strings=5801、hits=16、关键词 `{/proc/self/maps,/system/build.prop,appsealing,frida,hackingdetectedtimefromlaunch,kill process,root_detection,sealing_reports}` → HITS；
  - `region_6`（base.apk r--p 3.0 MB）：strings=31588、hits=74、关键词 `{/system/xbin/su,appsealing,hackingdetectedtimefromlaunch,ptrace}` → HITS；
  - `region_5`（base.apk 7.1 MB）：strings=79952、hits=4、`frida`；`region_1`（r-xp 16 KB）：strings=91、hits=1、`ptrace`；`region_8`：strings=257、hits=21、`appsealing`；
  - `region_3`（28 KB 无可打印串）→ 工具按设计 RED（阴性对照沿用）；`region_4`/`region_7` CLEAN。
- `.sealing_reports` 运行后（`OUT/r4/sealing-post/`）：共 **8 个文件** = 4 次 launch（05:25:53、05:32:29、05:35:17、05:38:53）× `.str`+`.ro`，**仍无 `.hkr`**；`Kill Process`=0。

## 9. 反作弊探测面（本轮抓到什么）

1. **加载物**：`lib/arm64/libcovault-appsec.so`（AppSealing 2.35.1.0，`C220605-002`；进程内还映射了 `base.apk` 多个段）。
2. **文件面（ftrace faccess/openat，app 家族）**：
   - **root 扫描清单**（`Thread-4`，R3 pid 15193；`faccess`，一轮 49 条；**两轮**：rel **+5.508 s** 与 **+10.252 s**）：`/data/adb/.boot_count`、`/system/addon.d/99-magisk.sh`、`/magisk/xposed/...`（5 条）、`/cache/magisk.log`、`/cache/.disable_magisk`、`/data/adb/magisk{,_simple,.db,.img}`、`/sbin/magisk{,init,policy,su,hide,.magisk,.magisk.unblock}`、`/sbin/su`、`/system/bin/su`、`/system/bin/.ext/.su`、`/system/bin/.ext/su`、`/system/bin/failsafe/su`、`/system/xbin/su`、`/system/xbin/sugote{,-mksh}`、`/system/xbin/.tmpsu`、`/system/xbin/daemonsu`、`/system/sd/xbin/su`、`/system/usr/we-need-root/su`、`/su`、`/su/bin/{su,daemonsu}`、`/su/xbin/su`、`/subin/{su,daemonsu}`、`/data/local/{su,bin/su,xbin/su}`、`/data/su`、`/cache/su`、`/dev/su`、`/data/.supersu`、`/system/etc/init.d/99SuperSUDaemon`、`/data/app/{eu.chainfire.supersu-1.apk,Superuser.apk}`、`/data/app/Superuser.apk`、`/system/app/Superuser.apk`、`/system/app/SuperUser.apk`、`/data/misc/profiles/{ref,cur/0}/eu.chainfire.suhide`、`/data/data/eu.chainfire.suhide`、`/data/user_de/0/eu.chainfire.suhide`。
   - rel **+10.26 s** 同线程补：`openat2("/system/bin/")` + `pget`：`supolicy.loaded`、`init.svc.daemonsu`、`sukernel.daemonsu.launch`、`init.svc.su_daemon`。
   - rel **+0.379 s**（dump_window）`Firebase_Backgr` 线程 pid 15229：`faccess("/system/app/Superuser.apk")`、`faccess("/system/xbin/su")` 各 4 次（可能为启动早期另一路检查，未证实归属）。
   - 其它：`/proc/self/task/<tid>/status` 全线程批量读（每 tid 7 次）、`/proc/self/fd`、`/proc/self/task`、`/proc/15146(/comm)`、`/system/etc/hosts`、`/dev/random`。
   - **未在 trace 中出现**：`/proc/self/mounts`、`/proc/self/mountstats`、`/proc/modules`、`/proc/kallsyms`、`/sys/module`（本窗口内），**但内存里带 `root_detection`/`hackingdetectedtimefromlaunch`/`sealing_reports`/`kill process`/`/proc/self/maps` 字符串**（见 §8）。
3. **属性面**：175 个可打印键（in/dump/out 全窗合并）；除上面 `supolicy.loaded`/`init.svc.daemonsu`/`sukernel.daemonsu.launch`/`init.svc.su_daemon` 外，多为 logging/调试键（`persist.log.tag*`、`debug.sqlite.*`、`persist.debug.binder.max.*`、`debug.vendor.perf.smart_touch*`、`persist.sys.lenovo.is_test_mode`、`ro.arch` 等），**未见** `ro.boot.veritymode`/`ro.debuggable`/`ro.build.tags` 这类 root 指纹键（未证实是否在更晚时间读）。
4. **报告面**：4 次 launch 每次都产 `.str`(LAUNCH, ErrCode=-1) + `.ro`(**ErrCode=70036, msg=`PackageManager2 size: 1 (RO)`**, hackTime **353/387/425 ms**)，`Root_Detection` 始终空；**无 `.hkr`**（首启 +10 min 仍无）。`.sealing_reports` 只读、无删除/改写（枚举只增：0→2→4→6→8）。
5. **结果**：4 次 launch 都**没被杀**、存活 >5 min、无 `Kill Process`；与 droidloom 上 `Root_Detection=1 / ErrCode=20059 / +3.1–3.9 s 杀` 不同。

## 10. 未证实 / 矛盾（不下结论）

1. **ErrCode=70036 `PackageManager2 size: 1 (RO)` 的含义**：仓内历史只有 20059/20061；本轮 4 次一致出现（hackTime 350–425 ms）却**不杀**。候选解释之一 = 包名黑名单扫描命中 1 项（现场唯一新装的 KSU 管理器包 `com.rifsxd.ksunext`），**未做单变量，不能确认**。`(RO)` 后缀含义未知。
2. 为什么没触发 20059「rooting device」：本轮抓到 `faccess("/system/bin/su")` 等（该文件**确实存在**，7 MB），但 `Root_Detection` 空、不杀；是 AppSealing 在 a 槽 stock 上走了不同分支、还是被 70036 截断/或该进程的 root 判定未升级，**未证实**。
3. `Firebase_Backgr` 线程 `+0.379 s` 的 8 次 `faccess(/system/xbin/su,/system/app/Superuser.apk)` 是不是 root 检查（还是别的 SDK 行为）**未证实**。
4. 没有 `.hkr`：是 a 槽 stock 258/259 版本上报告落盘路径不同、还是 70036 条件下不产、还是需要更长等待，**未证实**（已等 >10 min）。
5. trace 的 `available_filter_functions` 缺失 → `--place` 是唯一 backstop；uprobe 7 个入口都注册成功（`uprobe_events` 675 B）且 `rcap_pfind/pget/preadcb/pforeach` 有命中，但 `rcap_pread`/`rcap_pfindnth`/`rcap_preadcb` 是否有有效 key（`pserial` 只是串行化计数）需看原 trace。

## 11. 套件/脚本缺陷（待修，本轮均未改仓内文件）

| # | 位置 | 现象 / 修法 |
|---|---|---|
| 1 | `Android/scripts/android-ksu-flash.sh` §2b | `partition-size` 比较大小写敏感（`0x402FE53000` vs `0x402fe53000`）⇒ 假 DRIFT、`--apply` exit 3。修：两边 `tr 'A-F' 'a-f'` |
| 2 | 同 §2c | `product` 硬比 `TB322FC`，ABL 恒返回 `elden_prc_wifi`（TB322FC 代号，见 `device/docs/DEVICE/README.md`、`slot-switch.sh`）⇒ `--apply` exit 4。修：接受 `elden_prc_wifi`（或改比 `hwboardid TB322FC*`） |
| 3 | `device-ftrace-rootcap.sh --place` | 创建 kprobe/uprobe 事件后未写 `events/{kprobes,uprobes}/*/enable=1`（`events/enable` 被 cleanup 置 0 后新事件默认 enable=0）⇒ 抓到 0 条 rcap。修：place 末尾逐个 `echo 1 > events/<group>/<event>/enable` |
| 4 | `device-preflight.sh` | (a) 要求 `events/syscalls/sys_enter_{openat,statx,faccessat}/enable`，本机内核没有 `events/syscalls` 组（171 组，无 syscalls）⇒ 必 3 FAIL；(b) `buffer_total_size_kb ≤ 65536` 与 `--cleanup` 的 `RESTORE_BUF_KB=16387` × 8 CPU = 131096 冲突 ⇒ cleanup 后 preflight 必 1 FAIL。修：syscalls 缺失降级为 WARN/跳 s: 行；total cap 改按每 CPU 或 8×；或 cleanup 还原到原值（本机原值=7） |
| 5 | `device-window-sampler.sh find_pid` | 只匹配 `first15(pkg)` 或全 pkg；本机 comm=`n.LimbusCompany` ⇒ `--wait-death`/`--family-tids`/`--run` 默认 PKG 全 `NO_PID_TIMEOUT`（`--run` 用 `PKG=n.LimbusCompany` 绕过）。修：按 `/proc/<pid>/cmdline` 的包名 hash 或允许 `PKG=<comm>` 文档化 |
| 6 | `host-parse-trace.py` `LINE_RE` | task 名含空格（`BckgrndExec HP-2342`）被算 `malformed_rows` ⇒ `verdict=RED`（3381 行）。修：`task` 允许空格（`(?P<task>.+?)-\d+`） |
| 7 | `device-mem-dump.sh maps_plan` | 选区规则含所有 `^rw` + `[anon:` ⇒ Unity app 702 region / 2.47 GiB > 256 MiB cap ⇒ dump RED。修：加「定向 pattern」模式（本轮用 `libcovault-appsec.so|base.apk` 11.57 MiB 替代）或按 `total_bytes` 截断优先级 |
| 8 | `RUNBOOK §5` 文档 | split apk 大小写 3,164,608 B，实物 63,989,568 B（sha 对） |

## 12. 下一步

1. **R5 单变量（需逐项批准）**：最优先验证 70036 = 「包名命中」。候选单变量：临时卸载 `com.rifsxd.ksunext`（会丢 root，不建议）或改用它法；更稳的是先查 AppSealing 是否在 scanner 里列了常见 root manager 包名（静态 strings 可从 `base.apk`/`libcovault-appsec.so` 查包名表）。
2. 继续找 `.hkr`：观察更长窗口（≥ 数分钟）+ 用 logcat 更宽的 AppSealing 过滤；对比 droidloom 的 `.hkr` 触发条件。
3. 用 R3 的 trace 细查 `rcap_pread`/`rcap_pfindnth`/`rcap_preadcb` 的 key 值（`pserial` 是计数噪声，149 万次）；把 in_window 的 103 行（多半是 logging + SharedPrefs）与「判定时刻」对齐（t0 = 首 app 事件，非严格 launch 时刻；建议下次用 anchor uptime 做 t0）。
4. 补 R4 全量/分层 dump：按 cap 分配（比如先挑 `[anon:` 中带 sealed dex 特征者 ≤ 256 MiB），或把 cap 提到 512 MiB（需批准）。
5. 修上表 1–7（另开工单；本轮不改仓）。
6. 若要 R2 真「阴性对照」：本轮基线是 **有 70036 检测事件 + 未杀**，不是一个干净 PASS；下一轮可先做「KSU Manager 未装」对照或 Magisk 对照（需裁定）。

## 13. 证据索引（均在 `device/out/limbus-rootcap-20261225/`，除非另注）

| 路径 | 内容 |
|---|---|
| `logs/01-readonly.log` | 刷前只读核查（identity/props/su/包/tracefs） |
| `logs/02-*.txt/log` | APK sha、install 输出、pm path、dumpsys、resolve-activity、pm list |
| `logs/03-enter-fastboot.log`、`04-*` | fastboot getvar、ksu dry-run（GPT-GUARD 4 行，userdata 大小写 FAIL）、sha256sum 8/8、avbtool |
| `logs/05-edl-backup.log` + `device/backup/limbus-rootcap-20261225/pre/` | 写前 EDL 只读备份（vbmeta_a/init_boot_a/misc-head4k + SHA256SUMS） |
| `logs/06-gates-and-flash.log` | 门读数 + 两条 flash OKAY + 重启上线 |
| `logs/07-post-root-verify.log`、`08-*`、`09-*`、`11-*`、`12-*` | 刷后 props、Manager 安装/UI 文本、ksud 缺失现象 |
| `logs/13-*`…`logs/22-*` | Manager 点按探路（设置项、ADB Root 开关、su 请求无弹窗） |
| `logs/23-reboot-and-su.log`、`logs/24-*` | 重启后 su 仍 127 |
| `logs/25-*`…`logs/34-*` | 安装菜单 UI、设置页 UI、ADB Root 打开、`adb root` 结果 |
| `logs/35-*`、`36-root-state.txt` | `adb root` / uid0 / /data/adb/ksud 等 |
| `logs/37-*`、`38-r2-late-state.txt`、`39-limbus-screen.png` | R2 后 app 存活状态、屏幕截图 |
| `logs/40-tracing-events.txt` | tracefs 目录/events 组（无 syscalls） |
| `logs/41-readback-verify.log` + `device/backup/limbus-rootcap-20261225/post/` | 写后 EDL 读回 sha（与刷写件逐字节一致） |
| `logs/42-final-state.txt` | 收尾态（boot=1、slot=_a、verity=disabled、su=uid0、stay_on=0、sealing=8、limbus 已停） |
| `logs/INCIDENT-adb-missing-s.log` | **自报违规**：一次 `adb exec-out uiautomator dump` 漏 `-s`，被 adb-guard 的 `default-serial`(=P40 `MDX5T20730009849`) 接走，做了**只读** UI dump（P40 零写）；后续所有 adb 均带 `-s HA2EXB0E` |
| `r0/` | selftest 汇总（19/17/14/21）、identity、push、device listing |
| `r1/` | `r1-readonly.log`、`r1-extra.log`、`r1-summary.txt` |
| `r2/` | launch、logcat、kill-count、r2-survival、sealing-pre/post（`.str`/`.ro`）、summary |
| `r3/` | `preflight*.log`、`probe-write.log`、`plan.log`、`place*.log`、`enable.log`、`anchor*.log`、`launch*.log`、`trace-raw2.txt`(40.7 MB)、`trace-rcap2.txt`、`trace-rcap2-norm.txt`、`r3-buckets.tsv`(29 MB)、`parse-summary*.txt`、`cleanup.log`、`probes-stock-r121-nosys.spec`、`sealing-post-r3/` |
| `r4/` | `preflight.log`、`sampler-stdout.txt`/`sampler-rc.txt`、`r4-out/`（snapshot、dump-plan、window-timing、dump.log）、`r4-directed/`（定向 regions + strings-*.tsv + strings-summary.txt）、`sealing-pre/post/` |
| `runblocks/` | r1–r4 的路径适配副本（仅参考；本轮命令是在块内手工等价执行） |

## 14. 红线与自报

- 未改 SELinux（全程 Enforcing）；未 ptrace/Frida/LD_PRELOAD；未写/删 `.sealing_reports`；未装任何模块/metamodule；未碰 super/userdata/linux17/boot_b/GPT/misc（除 `adb reboot bootloader` 自然写入的 `bootonce-bootloader` BCB 外，未主动写 misc）。
- 设备侧持久改动仅：`vbmeta_a`、`init_boot_a`、`/data/adb/{ksud,ksu/*}`、`/system/bin/su`（KSU 注入）、APK（Limbus + KernelSU-Next Manager）、Manager 设置 `ADB Root=on`。
- 设备收尾：`stay_on_while_plugged_in` 已回 0；tracefs `tracing_on=0`、`kprobe_events`/`uprobe_events` 0 字节、`buffer_size_kb` 回原值 7；`/tmp/limbus-rootcap` 已删；Limbus 已 `am force-stop`；device-lock `free`。
- 自报违规 1 件：`INCIDENT-adb-missing-s.log`（见上，只读、零写）。
- 本轮**未 git commit**。
