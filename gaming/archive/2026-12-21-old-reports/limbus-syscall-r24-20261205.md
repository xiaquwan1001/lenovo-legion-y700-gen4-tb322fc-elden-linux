# limbus AppSealing「非属性通道 / syscall 面」只读取证（第二十四轮 lane a，2026-12-05）

> **任务**：T57 §4 R5 —— 判定窗口内 app 主进程 + fork 子进程**实际下发的 syscall 集与参数**，与 AppSealing 静态清单点名的通道（`/proc/self/maps` open/read、`/system/build.prop`、`ptrace`、`inotify`）逐条对照。
> **硬线执行情况**：设备锁整笔（`scripts/device-lock.sh sleep 5400`，20:20:06 CST 起）；零分区零槽位（只写 tracefs 临时位 + 设备 `/tmp`）；入口 `ssh root@192.168.7.1`；`MDX5T…` 未接触；设备侧脚本 POSIX sh 整文件 `scp` 到 `/tmp` 再 `sh`；进程判断用 `ps -eo comm | grep -cx` 语义（本轮无按名杀进程动作）；外部命令全部 `timeout -k`；未 git commit/push；未碰 `INDEX.md` / `TASKS/**`。
> **一轮事故已如实登记**：第 5 次采集（run5，cpu5 环形缓冲 256 MB）开始后约 1 s 设备重启（见 §8），该次数据作废、未重试大缓冲；判定全部基于 run2/run3/run4 三次完跑。
> 件：`out/limbus-syscall-r24-20261205/`（采集脚本 + 原始 trace 切片 + 逐 tid 矩阵 + 设备读数）。

## 判据

**四态结论 = 「未观测通道命中」。**

依据（逐条指回命令输出）：

1. 静态清单点名的四个通道里，**三个在 syscall 面被直接观测到**，且**属性面（`__system_property_*` / `getprop` 读数）在原理上看不到这些 syscall**：
   - `/proc/self/maps` open+read：**openat 19 次**（`channels.tsv` → `maps_open_read 19`），另有对 maps fd 的**复读 1130 次**（**口径 = 单 tid 1035085 / fd `0x52`**，`grep -cE "-1035085 \[.*sys_(read|lseek)\(fd: 0x52"` = 1130；**全体 tid 的 fd 82 合计 = 1181 次**，见 §对照表与 `fd-reads-run3.tsv`；两个数不是矛盾，口径不同）；
   - `ptrace`：**3 次**（`Thread-4` tid 1035077：`PTRACE_ATTACH` + 2×`PTRACE_CONT`，目标 = 自己的 fork-only 子进程，见 §4）；
   - `inotify`：**`inotify_init1` 1 次 + `inotify_add_watch` 1 次**（主线程，watch 自己的 `.sealing_reports` 目录）；
   - `/system/build.prop` **0 次**（属性值是走 `/dev/__properties__/*` 读的，86 个事件，属属性面）。
2. 另外还命中三类**属性面完全覆盖不到**的通道：`/proc/self/mounts` 读（1 次/run3，6 次/run2）、**app 自己 `unshare(CLONE_NEWNS)` 2 次 + `mount` 15 次**（自己建 mnt ns，§5）、`/proc/self/fd` 全表枚举（Thread-5：1027 openat + 3270 readlinkat + 3270 newfstatat + 1007 newfstat + 54 getdents64）。
3. **边界（不得当判据用）**：通道命中 ≠ 判据。`mounts` 文本已由 R1（`archive/20261219-reports-old/t57-r1-mounts-20261130.md`，92→31 行仍 kill）判阴性；`maps` 文本上一轮判「不可判定」（`reports/limbus-maps-content-20261205.md`）；本轮 `ptrace` 的目标是自己的子进程（自瞄），不是环境探测器。故本判据只说明「**属性面以外还有真实执行的 syscall 通道，且它们被逐条数出来了**」，不给「哪一条触发 20059」的结论。
4. **方法有效性正对照**：同一管线复现了历轮 kprobe 已知事实（`/proc/self/mounts` 读、su 路径探测 10 次、maps 读），说明「抓得到、切得准」；阴性对照见 §6（phoc 同窗口同 filter = **0 行**通道命中）。

## 1. 方法与实跑参数

设备侧脚本（POSIX sh，整文件 `scp` 到 `/tmp` 后 `sh`）：

| 脚本 | 事件面 | 缓冲 | 窗口 | 结果 |
|---|---|---|---|---|
| `11-capture2.sh`（run2） | 全部 320 个 `sys_enter_*` + `sched_process_fork/exit` | 65538 KB/CPU | launch → +10.4 s | 2 279 090 行；app 族 1 558 166 行；105 个不同 syscall |
| `30-capture3.sh`（run3，**主样本**） | 同上 + 活体 `tid→comm` 与 `/proc/<pid>/fd` 快照 | 65538 KB/CPU | 52296.684–52302.277（5.59 s） | 2 825 187 行；app 族 2 513 483 行；100 个不同 syscall；147 个 tid |
| `40-capture4.sh`（run4） | 同上 + `NSpid` 快照 | 65538 KB/CPU | 52609.35–52615.68 | 2 985 255 行；用于解析 `sys_ptrace` 的 target |
| `50-capture5.sh`（run5） | 同上，cpu5 缓冲 262144 KB | — | — | **设备重启，作废**（§8） |

会话锚点（uptime 秒域，`meta-run*.txt`）：run3 `t_trace_start=52296.97`、`t_launch_done=52297.66`、`t_trace_stop=52302.57`。

sys_enter 事件给的是**符号名 + 参数**（例：`sys_openat(dfd: …, filename: … "/proc/self/maps", flags: O_RDONLY)`、`sys_ptrace(request: 0x10, pid: 0x2a66, …)`），路径类参数直接落原文；无路径参数的调用（`read`/`lseek`）用 run3 的**活体 fd 快照**回溯（`31-ident-run3.txt` 的 `fds:` 段 → `fd→path`）。

## 2. 判定窗口与进程族（run3）

app 族判定方式：`/proc/<pid>/cmdline` 含包名 → 取其 `/proc/<pid>/task` 全 tid 作种子，再用 trace 里的 `sched_process_fork` 边做传递闭包（`33-analyze.py`）。族 = **147 个 tid**。

| pid | 身份 | PPid / Uid | 首活动 (uptime) | 退出 | 本族 syscall 行 |
|---|---|---|---|---|---|
| 1035061 | 主进程 `com.ProjectMoon.LimbusCompany`（comm `n.LimbusCompany`） | 892772 / 10105 | 52296.694337 | 52299.867 | 4 955 |
| 1035076 | 同包名 **fork-only 子进程**（不 exec） | 1035061 / 10105 | 52296.767366 | 52299.943 | 28 |
| 1035156 | `com.ProjectMoon.LimbusCompany_zygote` | 892772 / 10105 | 52297.216560 | 窗口内未退 | 2 756 |
| 1035175 | `…:ip_service:com.inka.appsealing.AppSealingIPService`（**隔离进程 uid 90000**） | 1035156 / 90000 | 52297.259766 | 52298.268 | 834 |
| 1035073 / 1035074 | app fork 出的 **getprop shim**（`execve("/bin/sh")` → `execve("/system/bin/getprop")`） | 1035061 派生 | 52296.753 / 52296.758 | 末活动 52296.758 / 52296.760（短命） | 各 37 个 `/dev/__properties__*` 事件 |

**时间线**：run3 首活动 52296.694337 → 主进程退出 52299.866828（Δ = **3.172 s**）、fork 子进程 52299.943049；run2 的对照更细：族 = 157 个 tid、149 个退出事件，其中 **114 个落在 51731.8133–51731.8757**（< 63 ms 的集团退出；另 34 个是短命线程早退、1 个 `_zygote` 到 51735.285），从首活动 51728.658 算 Δ = **3.155 s** ⇒ 与历轮 SIGALRM 看门狗 +3.13 s 一致（trace 内证，不依赖 logcat 时钟）；`E AppSealing: Kill Process … [20059]` 在 `meta-run2.txt` 里 `kill_count=10`（含历次 launch 的累计行）。

**thread 标签修正（重要）**：本轮 `Thread-3`（run3 tid **1035094**）只有 **10 个 syscall**（prctl 3 / mprotect 2 / mmap 2 / rt_sigprocmask 1 / sigaltstack 1 / nanosleep 1），**不是**观测到环境探测的那个线程；探测分散在 `Thread-4`（ptrace + maps）、`Thread-5`（`/proc/self/fd` 全表枚举 + `/system/etc/hosts`）、tid 1035085（maps 复读 1130 次，comm 同主线程名）、`_zygote` 进程（su 清单 + mounts）。⇒ 历轮「判定线程固定 = Thread-3」的线程号口径**不复现**，判定逻辑按**进程族**看才稳（tid 标签见 `tid-labels-run3.tsv`、逐 tid 计数见 `tid-syscall-matrix.tsv`）。

## 3. syscall 全集（run3，app 族 100 个不同 syscall，节选 25 行）

全表 = `syscall-table.tsv`（100 行，含 pid 数与样本线程名）；逐 tid 计数 = `tid-syscall-matrix.tsv`（1 480 行 / 109 个有 syscall 的 tid）。

| syscall | 计数 | pid 数 | 观测到它的线程（样本） | 与判定通道的关系 | 属性面能否覆盖 |
|---|---|---|---|---|---|
| sys_lseek | 1760265 | 18 | Job.Worker 1 / Loading.Preload / Thread-14 | 大文件（dmabuf、APK、`global-metadata.dat`）随机读；含 maps fd 复读 | 否（maps fd 复读属非属性面） |
| sys_read | 692042 | 38 | AChoreographer_ / ANGLE-Worker / FileObserver | 同上 + `/proc/self/maps`、`/proc/self/fd/*` 读 | 否（同上） |
| sys_futex | 8698 | 92 | ANGLE-GC / AssetGarbageCol | 运行时同步 | — |
| sys_ioctl | 4346 | 33 | ANGLE-GC / CodecLooper | 图形（`/dev/dri/renderD128`）/binder | — |
| sys_newfstatat | 4116 | 18 | CloudJob.Worker / FileObserver | 路径探测（含 su 清单、`/dev/__properties__`） | 部分（su 面不可） |
| sys_readlinkat | 3646 | 14 | Thread-5 / CodecLooper | **`/proc/self/fd/N` 全表枚举** | 否 |
| sys_mprotect | 2972 | 105 | 全族 | 运行时 | — |
| sys_openat | 2173 | 27 | CloudJob.Worker / Loading.AsyncRe | 全部路径类通道入口（maps / mounts / properties / fd 枚举） | 否 |
| sys_mmap | 2160 | 105 | 全族 | 运行时 | — |
| sys_newfstat | 1699 | 25 | SharedPreferenc / Thread-14 | 同上（fd 枚举回路） | 否 |
| sys_pread64 | 392 | 9 | Thread-15 / UnityMain | 资源读 | — |
| sys_write | 364 | 22 | CodecLooper / Thread-14 | 日志/管道 | — |
| sys_faccessat | 244 | 15 | Thread-11 / _zygote | **su 清单探测 10 次**（全 ENOENT 语义） | 否 |
| sys_tgkill | 134 | 1 | UnityMain | 线程信号 | — |
| sys_clone | 124 | 18 | Background Job. / ScionFrontendAp | 线程创建 | — |
| sys_getdents64 | 112 | 9 | Thread-14 / Thread-5 | **目录枚举**（`/proc/self/task` 等） | 否 |
| sys_socket | 19 | 7 | Background Job. / ealingIPService | 本地 socket | — |
| sys_connect | 16 | 6 | Thread-16 / ealingIPService | 同上 | — |
| sys_mount | 15 | 2 | 主线程 / _zygote | **app 自己建 mnt ns**（§5） | 否 |
| sys_execve | 4 | 2 | getprop shim 进程 | `popen/exec` 面（`/bin/sh` → `getprop`） | 否（进程级） |
| sys_ptrace | 3 | 1 | **Thread-4** | 反调试自瞄（§4） | 否 |
| sys_unshare | 2 | 2 | 主线程 / _zygote | `CLONE_NEWNS`（0x20000） | 否 |
| sys_setresuid | 3 | 3 | ealingIPService / _zygote | 隔离进程降权 | — |
| sys_inotify_init1 | 1 | 1 | 主线程 | **静态清单点名通道** | 否 |
| sys_inotify_add_watch | 1 | 1 | 主线程 | 同上（watch 自己 `.sealing_reports`） | 否 |

## 4. 静态清单点名的四条通道逐条对照

| 通道（静态清单点名） | syscall 面读数（run3） | 谁做的 | 属性面能否覆盖 | 备注 |
|---|---|---|---|---|
| `/proc/self/maps` open/read | **openat 19**（`/proc/self/maps` **16** + `/proc/<自进程 cell 命名空间 pid>/maps` **3**）+ **maps fd 上 read/lseek 1 181** | 主线程 4、tid 1035088 6、`_zygote` 4、Thread-5 1、UnityMain 1、Thread-4/1035088/1035089 各 1 次 `/proc/10152/maps`（10152 = 自己的 cell 命名空间 pid：run2 交叉印证 —— 该轮 trace 里 `/proc/9150/maps` 4 次，而同轮 logcat 的 `Kill Process` 行 pid 正是 9150） | 否 | 上一轮 maps 文本判「不可判定」（`reports/limbus-maps-content-20261205.md`）；本轮补上「**读了几次**」这个量：单代内 1 181 次复读 |
| `/system/build.prop` | **0** | — | 是（属性值走 `/dev/__properties__`，86 事件） | 与属性面结论一致 |
| `ptrace` | **3**（`request=0x10` PTRACE_ATTACH，随后 2×`request=7` PTRACE_CONT `data=0x12`） | `Thread-4`（tid 1035077，52296.787909 起，launch+~0.09 s） | 否 | **目标 = 自己的 fork-only 子进程**：run4 里 `pid=0x2a66`（cell 命名空间 10854）= host 1041465，`NSpid: 1041465 10854`，`PPid=1041450`（主进程）、cmdline 同包名 ⇒ 自瞄看门狗，不是探测宿主环境 |
| `inotify` | **`inotify_init1` 1 + `inotify_add_watch` 1** | 主线程 1035061 | 否 | watch 目标 = `/data/user/0/com.ProjectMoon.LimbusCompany/.sealing_reports/com…`（自己的取证目录，非环境探测） |
| （附加）`/proc/self/mounts`+`mountstats` | run3 **1**（mounts，`_zygote`）／run2 **6**（mounts 4 + mountstats 2） | `_zygote` / Thread-14 | 否 | 跨轮不稳定（每次 launch 的重试次数不同），R1 已判阴性 |
| （附加）su 清单 | **10**（`/product/bin/su`、`/apex/*/bin/su`、`/system{,_ext}/bin/su`、`/system/xbin/su`、`/odm/bin/su`、`/vendor{,/xbin}/bin/su`） | `_zygote` 1035156（52297.2518，连续 10 次 faccessat） | 否 | 全部由 faccessat 探测，本 cell 无 su（与历轮一致）；run2 同族还有 60 条含 magisk/Superuser/substrate 的 stat/faccessat |
| （附加）hook 库 | run3 **0** / run2 **16**（`libsubstrate`、`libriruloader` 的 stat/faccessat） | run2 各 2 次 | 否 | 跨轮计数不同（进程把同样的清单跑在不同线程上） |
| （附加）`/system/etc/hosts` | **10** 个事件（openat+read） | `Thread-5`（1035090） | 否 | 历轮 kprobe 已见（25 次口径含多代） |
| （附加）`/proc/self/fd` 全表枚举 | **openat 1 027 + readlinkat 3 270 + newfstatat 3 270 + newfstat 1 007 + getdents64 54** | `Thread-5`（1035090，52296.768 起） | 否 | 典型的「枚举自己打开的 fd」反调试手法，历轮未记录 |
| （附加）`/proc/self/task` 枚举 | openat 10 + getdents64 | `Thread-5` | 否 | 同上 |

## 5. 「app 自己建 mnt ns」这条非属性通道

主进程在 **launch+~1 ms**（52296.695324）执行 `unshare(unshare_flags: 0x20000)`（`CLONE_NEWNS`），紧接着 10 次 `mount`：

```
"/mnt/user/0" → "/storage"（bind, flags 0x5000）
"tmpfs" → "/data/data"、"/data/user"、"/data/user_de"、"/data/misc/profiles/{cur,ref}"
"/data_mirror/data_de/null/0/com.ProjectMoon.LimbusCompany" → …、"/data_mirror/cur_profiles/0/…"、"…/ref_profiles/…"
```

`_zygote` 进程 52297.217245 再走一遍同样的 `unshare` + 5 次 `mount`（`syscall-run3-paths.trace`）。这与 T57 记录「mnt ns 每次 launch 新建」一致，并补上**执行者**：不是宿主侧 droidloomd，而是 **app 进程自己**（+ `_zygote`）。⇒ 若判据看 mounts 文本，文本是 app 自己刚拼出来的（`/data_mirror/*` 这类行本身就很「模拟器/容器」）。

### 5b. 一条没被历轮记录的高频面：`Thread-4` 反复随机读一个大文件

`fd-reads-run3.tsv`（逐 tid × fd × syscall 计数，300 行）里最大一项：

| tid | fd | 路径（同进程 t+0.5 活体快照） | syscall | 计数 |
|---|---|---|---|---|
| 1035077（Thread-4） | 179（`0xb3`） | `/data/app/~~uL5DNlVG8IP2cW3W_xRUhA==/com.xingin.xhs-80tsNQHjVB7ia13tJf-PIQ==/base.apk` | lseek | 1 733 399 |
| 1035077（Thread-4） | 179 | 同上 | read（4 KB） | 659 658 |

偏移跨度 4 304 896 – 182 655 548（1 089 145 个 `sys_lseek` 的 offset 分布），即**在 182 MB 范围内按 4 KB 扫一个大文件**，2.4 M 次 syscall 全落在 cpu5（§7 的 overrun 就是它撑爆的）。
**边界**：fd→路径是**同一进程 t+0.5 时的快照**（假设 fd 未被关闭/复用）；该线程早期事件全在 cpu5 丢失段内（首个被保留的事件 = 52298.453158），所以**起始时刻不可知**。这条事实只能说明「有一次高强度的大文件扫描」，**不能**说明「扫的是别的 app 的 APK」——要定罪需活体 `fdinfo`/读返回值，本轮未做（§10）。

## 6. 阴性对照（门必须能红）

同一 trace 文件、同一 filter（全部 `sys_enter_*`）、**同一窗口**，对无关进程 `phoc`（桌面合成器，pid 1734）：

| 项 | 读数 | 命令 |
|---|---|---|
| phoc syscall 行 | **1 709 行** | `grep -cE '^ *phoc-[0-9]+ ' /tmp/r24/run3.trace` |
| phoc syscall 种类 | **19**（getpid 548 / write 215 / ppoll 206 / recvmsg 196 / ioctl 170 / read 108 / epoll_pwait 104 / sendmsg 76 / lseek 24 / close 24 / rt_sigaction 12 / epoll_ctl 6 / timerfd_settime 5 / getsockopt 3 / fcntl 3 / accept4 3 / munmap 2 / mmap 2 / futex 2） | 同上 + `grep -o ': sys_[a-z0-9_]*'` |
| phoc 命中四条静态清单通道 | **0 行**（maps / mounts / build.prop / ptrace / su / magisk / substrate 全 0） | `grep … \| grep -cE '/proc/(self\|[0-9]+)/(maps\|mounts…)\|build\.prop\|sys_ptrace\|xbin/su\|magisk\|substrate'` |

⇒ 同一管线在无关进程上**明显不同且通道命中 0 行**，判「方法有效」（不是过滤器写错导致全空）。

判定窗口内的 `grep -c` 交叉读数（结构对照）：app 族 = 2 513 483 行 / 100 种，phoc = 1 709 行 / 19 种。

## 7. 数据质量（必须与结论一起看）

| 项 | 读数 | 影响 |
|---|---|---|
| run3 全机 `entries-in-buffer/entries-written` | 2 825 168 / 3 892 960 | 1 067 792 条丢在 **cpu5** 环形缓冲（cpu5 `overrun: 1067792`，保留窗口从 52298.453 起；其余 7 个 CPU `overrun: 0`） |
| app 族行的 CPU 分布 | cpu5 **1 492 809** / cpu0 400 621 / cpu2 296 640 / cpu6 245 521 / 其余 < 51 k | 丢的那段主要是 cpu5 上那个「大文件随机读」线程（dmabuf/APK），**syscall 种类不因此缺失** |
| 通道命中行的 CPU 分布（run3） | maps openat：[1]×1 [2]×8 [3]×4 [6]×2 [7]×4；mounts：[7]；su：[7]；inotify：[3]；properties：[0]×38 [1]×21 [2]×21 [3]×1 [4]×5 | **cpu5 上 0 条通道命中** ⇒ 通道结论不受 cpu5 丢失影响 |
| run2 交叉验证 | 通道命中同样全在 cpu0/1/2/3/4/7（cpu5 = 0 条） | 两次独立 run 一致 |

## 8. 事故：run5 采集期间设备重启（如实登记）

- run5 = run4 脚本 + `per_cpu/cpu5/buffer_size_kb = 262144`（256 MB）、cpu4 = 131072，目的 = 消掉 cpu5 overrun。
- 时间线：`20:47:53` run5 `t_trace_start=52924.27`、`t_launch_done=52924.99`；`20:47:54` 上一 boot 的 journal 末行是 `Droidloom SurfaceFlinger bridge disconnected: peer closed the protocol connection`，之后**无关机序列**（`journalctl -b -1` 无 shutdown/reboot 记录，`/sys/fs/pstore` 空）⇒ 硬复位。
- 现态：设备 20:48 前后重启，`uptime` 5 min 时读数；`systemctl --failed` = **0**；`droidloomctl status` → **`Android is ready`**；内核仍是 `7.3.6-debug-vk189-suspend-ga6726a2def8f`（`60-device-after-reboot.txt`）。run5 的 `/tmp` 件随重启清空，该次数据作废。
- 归因：**未证**。候选 = ① 256 MB/CPU 环形缓冲的内存/锁压力（40 MB→256 MB 是唯一变量，run2/3/4 的 64 MB 全部跑完）② 系统级全 syscall 跟踪本身的负载 ③ 既有的电源/过热不稳定（`PITFALLS` 设备内外史）。本轮**不再重试大缓冲**，改用 §7 的披露 + 双 run 交叉。

## 9. 清理与设备收尾

`TRACE_CLEANED`（三次采集每次自清 + 收尾现查，原文在 `32-meta-run3.txt` / `42-meta-run4.txt` 的 `== cleanup ==` 段）：

```
tracing_on=0
buffer_size_kb=16387
kprobe_events_bytes=0
uprobe_events_bytes=0
enabled_syscalls=0
enabled_sched=0
```

- 重启后 tracefs 回到内核默认（重启后首查：`tracing_on=1`、`buffer_size_kb=1410`、`enabled_syscalls=0`、kprobe/uprobe 空 —— 与重启前被历轮留下的 16387 KB/CPU 不同，本轮不恢复旧值，按内核默认留），收尾把 `tracing_on` 置 0 与历轮口径一致。收尾现查（`70-final-device-state.txt`）：

```
tracing_on=0   current_tracer=nop   buffer_size_kb=1410
kprobe_bytes=0   uprobe_bytes=0   enabled_syscalls=0   enabled_sched=0
/tmp/limbus-syscall-r24* → none     systemctl --failed=0
droidloomctl status → cell u1001 … Android is ready
```
- 设备侧临时件 `/tmp/limbus-syscall-r24*`（脚本 + trace）随重启清空；本轮未在设备留常驻文件。
- 设备锁：整笔持有（`scripts/device-lock.sh sleep 5400`，20:20:06 CST 起，收尾 kill 释放，状态见 `00-lock-holder.log` 与 `--status`）。
- 唯一写盘面：宿主 `out/limbus-syscall-r24-20261205/`、`reports/limbus-syscall-r24-20261205.md`；设备侧只有 tracefs 临时位与 `/tmp`。

## 10. 未覆盖面（不给承诺）

1. **返回值面**：`sys_enter` 只有入口，没有 retval（`openat` 成功/ENOENT、`faccessat` 的 EACCES 都看不到）。补 retval 要挂 `sys_exit_*`（事件数翻倍，cpu5 压力更大）。历轮 kprobe 已给 su 面全 ENOENT 的结论。
2. **文件内容面**：本轮只证「读了 maps/mounts 多少次」，没证「读到的文本被怎么判」。maps 文本已判不可判定；mounts 文本 R1 阴性。
3. **自瞄 ptrace 的用途**：`PTRACE_ATTACH` + 2×`PTRACE_CONT` 到自己的子进程，语义上是「父当 tracer / 子当 watchdog」，但**没有证据**说明它参与 20059 判定；要判需改 vendor 侧行为（超本轮只读硬线）。
4. **cpu5 早期段**：run3 52296.69–52298.45 期间 cpu5 上的 app 事件丢失；该段已由 run2（同样 cpu5 缺口但时段不同）与通道命中 cpu 分布交叉验证。

## 11. 件索引

| 文件 | 内容 |
|---|---|
| `10-capture.sh` / `11-capture2.sh` / `30-capture3.sh` / `40-capture4.sh` / `50-capture5.sh` | 设备侧采集脚本（POSIX sh，run1–run5） |
| `20-analyze.py` / `21-deep.py` / `33-analyze.py` | 分析器（进程族闭包、通道匹配、fd 回溯） |
| `31-ident-run3.txt` / `41-ident-run4.txt` | 活体 `/proc/<pid>/task`+`comm`+`fds`（run3）/ `NSpid`（run4）快照 |
| `32-meta-run3.txt` / `42-meta-run4.txt` | 采集元数据 + per-CPU stats + 清理读数（`TRACE_CLEANED`） |
| `syscall-table.tsv` | run3 app 族 100 个 syscall 的计数/pid 数/样本线程 |
| `tid-syscall-matrix.tsv` / `tid-labels-run3.tsv` | 逐 tid syscall 计数（1 480 行）/ tid→comm 标签（134 个） |
| `channels.tsv` | 静态清单通道命中明细（含具体路径与 pid） |
| `fd-reads-run3.tsv` | 逐 tid × fd × `read/lseek/pread64` 计数（fd→路径取同进程活体快照，300 行） |
| `syscall-run3-paths.trace` | **带路径参数的原始 trace 切片**（10 406 行；全量 245 MB 族切片未入仓，可由脚本复跑） |
| `raw/syscall-run3-head.txt` | 原始 trace 头段样本（前 2 000 行，含 provenance 注释） |
| `syscall-events-enabled.trace` | 收尾现查的 tracefs `sys_enter_*` 事件名清单（320 条，= 本轮开启的事件面） |
| `34-analysis-run3.txt` / `13-analysis-run2.txt` / `14-deep-run2.txt` | 分析输出 |
| `60-device-after-reboot.txt` / `61-prev-boot-cause.txt` | 重启后现态 / 上一 boot journal 末段 |
| `70-final-device-state.txt` / `71-lock-window.txt` | 收尾设备现态（tracefs/`--failed`/cell）/ 设备锁窗与释放 |

**报告数字的最小复核命令**（只用仓内件）：

```sh
cd out/limbus-syscall-r24-20261205
grep -cE 'sys_openat\(.*/proc/(self|[0-9]+)/maps' syscall-run3-paths.trace   # → 19
grep -cE 'sys_openat\(.*/proc/(self|[0-9]+)/mount' syscall-run3-paths.trace  # → 1（run3）
grep -cE 'sys_faccessat\(.*/su"' syscall-run3-paths.trace                   # → 10
awk -F'\t' '$2==82' fd-reads-run3.tsv                                       # maps fd 复读 595 read + 586 lseek
grep -c '^name: sys_enter' syscall-events-enabled.trace                      # → 320
grep -cE 'sys_ptrace|sys_inotify|/dev/__properties__' syscall-run3-paths.trace
```
