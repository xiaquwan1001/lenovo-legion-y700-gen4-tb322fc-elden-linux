# Limbus AppSealing 判据「系统调用层」取证（内核 kprobe 观测，2026-11-29，设备 lane H）

> **约束**：不 ptrace、不改 cell 配置、不改 image、不重启 cell。动作 = 内核 tracing（ftrace kprobe_events，宿主侧、对 cell 进程不可见）+ 2 次 limbus launch（第 1 次因脚本漏 enable 采集 0 条，已向父代理报备并获批准重采）+ 事后清理。原始 trace：宿主 `/tmp/limbus-open.txt`（4417 事件 / 2521 个不同路径），设备侧副本已删。

## 0. 失误披露（父代理要求写明）

第一次 launch 采集 0 条：脚本创建了 kprobe event 但**漏写 `echo 1 > events/kprobes/<ev>/enable`**（kprobe event 创建后默认 disabled）。探针流水线本身（ustring 解引用 + glob filter + buffer）无问题——修复后在宿主侧用 `cat /etc/hostname` 自触发实跑验证全部正确捕获，且采集脚本加了 launch 前 SELFTRIGGER 门（trace 无事件则不 launch）。第 2 次（本次唯一有效样本）即用此脚本，4417 条。

## 1. 探针可用性表

| 探针 | 结果 |
|---|---|
| bpftrace | **未安装**（`bpftrace: 未找到命令`） |
| perf | **未安装** |
| ftrace tracefs | `/sys/kernel/tracing` 挂载正常（rw） |
| `CONFIG_KPROBE_EVENTS` | **=y**（另：`KPROBES=y`、`FTRACE_SYSCALLS=y`、`BPF_SYSCALL=y`、`BPF_EVENTS=y`） |
| 符号 | `do_sys_openat2`、`vfs_statx`、`do_faccessat`、`vfs_open` 均在 `available_filter_functions` |

⇒ 采用 ftrace kprobe events（无 bpftrace 时的任务指定降级路径）。

## 2. 采集命令原文（设备侧脚本 `/tmp/limbus-trace.sh`，事后已删）

```sh
T=/sys/kernel/tracing
echo > $T/kprobe_events
echo 'p:lim_open do_sys_openat2 fname=+0($arg2):ustring' >> $T/kprobe_events
echo 'p:lim_stat vfs_statx fname=+0($arg2):ustring'      >> $T/kprobe_events
echo 'p:lim_acc do_faccessat fname=+0($arg2):ustring'    >> $T/kprobe_events
F='fname ~ "/system*" || fname ~ "/vendor*" || fname ~ "/apex*" || fname ~ "/product*" || fname ~ "/odm*" || fname ~ "/data*" || fname ~ "/sbin*" || fname ~ "/debug_ramdisk*" || fname ~ "/proc/self/mount*" || fname ~ "/proc/mounts" || fname ~ "/droidloom*"'
for e in lim_open lim_stat lim_acc; do
  echo "$F" > $T/events/kprobes/$e/filter
  echo 1 > $T/events/kprobes/$e/enable        # ← 第一次漏掉的行
done
echo 32768 > $T/buffer_size_kb; echo > $T/trace; echo 1 > $T/tracing_on
ls /system >/dev/null   # SELFTRIGGER：确认事件落盘
timeout -k 15 20 droidloomctl launch com.ProjectMoon.LimbusCompany   # → task=96, rc=0
sleep 8; echo 0 > $T/tracing_on
for e in lim_open lim_stat lim_acc; do echo 0 > $T/events/kprobes/$e/enable; done
cat $T/trace > /tmp/limbus-open-raw.txt
echo > $T/kprobe_events; echo 7 > $T/buffer_size_kb; echo > $T/trace; echo 1 > $T/tracing_on
```

事件数：`lim_open`=1663、`lim_stat`=2061、`lim_acc`=693（合计 4417）。
（`vfs_open` 未挂：首参是 `struct file*`，无路径字符串，对取证无增益。）

## 3. 路径 Top-N（App 进程判定窗口内，全事件去重计数）

| 路径 | 次数 | 说明 |
|---|---|---|
| `/data/app/.../com.ProjectMoon.LimbusCompany-.../base.apk` | 142 | 正常 APK 加载 |
| `/data/user/0/.../shared_prefs/FirebaseHeartBeat*.xml` | 52+16 | Firebase |
| `/data/app/.../lib/arm64/libFirebaseCppApp-12_6_0.so` | 35 | |
| **`/system/etc/hosts`** | **25** | AppSealing 常见检测面（hosts 篡改） |
| **`/system/bin`**（目录 stat） | **17** | |
| `/data/user/0/.../.sealing_reports_info/{ro120071,120069,19}` | 各 4 | 取证写盘 |
| **`/proc/self/mounts`** | **6**（仅 app 判定线程） | **mountinfo 检查** |
| `/proc/self/mountstats` | 4 | 同上 |

**Root/hook 检查清单（全部由 app 进程线程执行，每代进程各跑一遍）**（节选，全 2 次/每代）：
`/system/xbin/su`(×11, 含 Firebase 后台线程)、`/system/bin/su`、`/system/xbin/{sugote,sugote-mksh,daemonsu,.tmpsu}`、`/system/usr/we-need-root/su`、`/system/sd/xbin/su`、`/system/bin/{failsafe/su,.ext/.su}`、`/system/etc/init.d/99SuperSUDaemon`、`/system/addon.d/{99-magisk.sh,51-addonsu.sh}`、`/system/app/{Superuser.apk,SuperUser.apk}`、`/sbin/{su,magisk,magiskinit,magiskpolicy,magiskhide,.magisk}`、`/data/adb/{magisk,magisk.db,magisk.img,magisk_simple,.boot_count}`、`/data/local/{su,xbin/su,bin/su}`、`/data/app/eu.chainfire.supersu-1.apk`、`/system/{lib,lib64}/{libsubstrate.so,libsupol.so,libriruloader.so,libhoudini.so,libldutils.so}`、`/system/lib/egl/libGLES{v1_CM,v2}_tiantianVM.so`（Xposed/Substrate/houdini/模拟器翻译层黑名单）。

## 4. 与 A 类 62 条 bind 目标求交

| 路径 | A 类 bind 目标 | 打开/统计次数 | 相对 launch |
|---|---|---|---|
| `/system/lib64/bootstrap/libclang_rt.hwasan-aarch64-android.so` | 是 | 16 | 加载期 |
| `/system/lib64/libEGL_angle.so` | 是 | 1 | EGL 初始化 |
| `/system/lib64/libGLESv1_CM_angle.so` | 是 | 1 | 同上 |
| `/system/lib64/libGLESv2_angle.so` | 是 | 2 | 同上 |
| `/vendor/lib64/libminigbm_gralloc.so` | 是 | 1 | gralloc |
| `/system/xbin`（bind 挂载点本身） | 是 | **0** | — |
| `/system/bin/init`、`/system/etc/vintf/compatibility_matrix.device.xml`、`/system/etc/init/*`、`/vendor/build.prop`、services.jar、SystemUI.apk 等 | 是 | **0** | — |

**62 条 A 类目标里判定窗口内只被碰到 5 个，且全是图形/加载链顺带访问（UnityMain / linker），无一来自 AppSealing 判定线程**；检查清单访问的 `/system/xbin/su` 是 bind 覆盖后目录**内**的文件（ENOENT 语义与真机一致）。

## 5. 结论

- **AppSealing 的判定执行体 = app 进程内的 `Thread-3`**（两代 10969/11221，对应两代 app 进程 10946/11198）：第一代起于 launch 后 ~0.10 s（658.16 s uptime；`hackingDetectedTimeFromLaunch` 43–86 ms 吻合），先 access/stat libsubstrate 等再扫 su/magisk 清单，~0.15 s 内读 **`/proc/self/mounts`** + `/proc/self/mountstats`；第二代在 +3.25 s（661.41 s）重跑全套 —— 与「自挂 SIGALRM 看门狗 +3.13 s kill」时间线吻合。
- **判据最可能看的文件 = `/proc/self/mounts`（/proc/self/mountinfo）**：`.hkr` 虽无 mount 键（结论不落盘），但这是判定线程唯一系统性读取的「环境证据」源；172 条 droidloom bind（尤其 A 类 `/system/xbin`→README 目录、`/vendor/lib64/libdroidloom_*.so`）在 mounts 文本里全部可见。su 文件清单探测全部 ENOENT（本 cell 无 su/magisk），**不足以**单独触发 Root_Detection=1。
- **证据不足处**：kprobe 为入口探针，拿不到 `access()` 返回值，也无 mounts 内容解析证据；不能排除检测线程对 mounts 行做字符串匹配（如 `/droidloom`、`libdroidloom`、overlay）之外还有别的加权项（如 `/system/etc/hosts`×25、`/system/bin` 目录 stat）。**单文件定罪需摘除实验（§7-1）**，本轮未做（任务禁止先摘除）。
- **A 类 62 条文件本身不是判定线程的检查对象**——「A 类是判据」假说在文件级被削弱：判据更可能是 **mounts 文本**（A 类只是其中可见的痕迹之一，B/C/D 类同样可见）。

## 6. 清理核验（已实跑）

```
kprobe_events=0 字节；buffer_size_kb=7（还原）；tracing_on=1；enables=（空，事件已删）
dmesg grep trace|kprobe → 14 条全为开机期旧日志，无本轮残留
droidloomctl status → cell u1001 Android is ready
systemctl --failed → 0
设备侧 /tmp/limbus-trace.sh、状态文件已删
```

## 7. 下一步（均需父代理批准设备写动作）

1. **单变量对照**：droidloom 侧让 `/proc/self/mounts`（或 cell 内 mountinfo 视图）对 app 隐藏 droidloom 行 → launch → 看 `Root_Detection`。这是 mounts 假说的直接判决实验。
2. **返回值取证**：同一 kprobe 脚本加 `r:lim_acc_ret do_faccessat $retval`（及 statx 返回值），确认黑名单探测是否全 ENOENT、以及是否存在某一条命中（如 `/system/etc/hosts` open 成功后的内容比对）。

## 8. 可复跑命令（本轮实跑）

```sh
# ① 探针自检（1 条，宿主侧触发，实跑输出 10 行 lim_open/lim_acc）
ssh elden-root 'T=/sys/kernel/tracing; echo > $T/kprobe_events; \
  echo "p:lim_open do_sys_openat2 fname=+0(\$arg2):ustring" >> $T/kprobe_events; \
  echo 1 > $T/events/kprobes/lim_open/enable; echo 1 > $T/tracing_on; \
  cat /etc/hostname >/dev/null; sleep 1; echo 0 > $T/tracing_on; \
  grep lim_ $T/trace | head; echo > $T/kprobe_events; echo 7 > $T/buffer_size_kb; echo > $T/trace'
# 实跑输出：cat-10486 ... lim_acc ... fname="/etc/ld.so.preload" / lim_open ... fname="/etc/ld.so.cache" / fname="/etc/hostname"（✓）

# ② 采集（1 条，= §2 脚本；实跑输出 lines=4429 含头、4417 事件）
sh /tmp/limbus-trace.sh && cat /tmp/limbus-trace-start.txt
# 实跑输出：SELFTRIGGER_OK / launched ... task=96 / launch_rc=0 / lines=4429

# ③ 交集统计（1 条）
awk '($4 ~ /^\/usr\/lib\/droidloom/){print $5}' /tmp/cell-mountinfo-live.txt | LC_ALL=C sort -u > /tmp/a.txt; \
grep -v '^#' /tmp/limbus-open.txt | sed 's/.*fname="//;s/"$//' | LC_ALL=C sort -u > /tmp/t.txt; \
LC_ALL=C comm -12 /tmp/a.txt /tmp/t.txt
# 实跑输出：5 行（/system/lib64/bootstrap/libclang_rt.hwasan-aarch64-android.so、libEGL_angle.so、libGLESv1_CM_angle.so、libGLESv2_angle.so、/vendor/lib64/libminigbm_gralloc.so）
```
