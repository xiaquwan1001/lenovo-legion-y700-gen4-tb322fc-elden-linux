# Limbus droidloom cell 1.122.0：AppSealing 1.122.0 进程内 API 面 uprobe（SELinux API / getenv / 动态符号解析，两窗）— 2026-12-30

- 来源/续作：用户「把我们提到…继续调查，可以上机」；承接 `integrity/reports/limbus-droidloom-ftrace-20261230.md` §5 第 5 项（零写加强取证，E8 前置）、第 1 项（E8 SELinux 外观）。
- 设备：TB322FC/elden，Linux 槽 `_b`（`device-ctl who` 在线（Linux），kernel `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`）；boot_id `33fd6cfa-52d0-4286-8e77-0ca9653f6978` 两窗均不变。
- cell：`cell u1001 is running from /etc/droidloom/cell.json; Android is ready`；droidloom release 74；Limbus `com.ProjectMoon.LimbusCompany` 1.122.0（versionCode 514，3 splits 在位）；cell init pid 4289（两窗同）。
- 边界：**零系统配置改动**（未改 supervisor/内核/cell.json/属性/GPT/分区/boot/固件；未切槽/未重启主机）；仅 host tracefs 临时 uprobe 事件（用后清空并还原）+ 每窗 1 次基线 launch；不 ptrace/Frida/LD_PRELOAD；两窗各持 `device-lock.sh` 整窗单次锁，远端全经 `device-ctl ssh/put/get`；零外发、未 commit/push。
- 证据根：`integrity/evidence/cell-uprobe-20261230/`（窗 1）、`integrity/evidence/cell-uprobe2-20261230/`（窗 2）、`integrity/evidence/uprobe-recon-20261230/`（宿主静态物料：取回的 interposer/libc/libselinux/libdl/libcovault 与 `bin/`、recon 日志）。
- 口径注：trace 时间戳是内核 trace 本地时钟，与 `/proc/uptime`（boottime）存在 ~0.7 s 级常量偏移（两窗均见），故**不在窗间做绝对时间对齐**；窗内先后序与 logcat 墙钟对齐。

## 0. 结论（数字先行）

1. **两窗设备窗口成功（零写基线 launch + 宿主 uprobe）**：
   - 窗 1（`cell-uprobe-20261230`）：探针 = cell bionic libc `getenv`/`__system_property_get`/`__system_property_find` + `libdroidloom_selinux_compat.so` 11 个 SELinux 导出函数；原始 trace **89,977 行 / 7,940,347 B**（buffer 16384 KB，`entries 89965/89965` 无覆盖；gzip 后 278,675 B）；app 家族 **127 个 pid/tid、87,104 条事件**（`malformed=0`）。
   - 窗 2（`cell-uprobe2-20261230`）：探针 = interposer 11 个 + **真库** `/system/lib64/libselinux.so` 11 个同名导出 + libdl `dlopen`/`dlsym`/`android_dlopen_ext`；trace **3,268 行 / 346,428 B**（`entries 3256/3256` 无覆盖）；app 家族 **133 个 pid/tid、2,881 条事件**。
   - 两窗自触发门均 PASS（窗 1：`getenforce` 命中 interposer `is_selinux_enabled=1`、`getprop ro.build.fingerprint` 命中 `u_pfind=1`；窗 2：`unset LD_PRELOAD; getenforce` 命中真库 `u_lib_en=1`、`getenforce` 命中 interposer `u_selin_en=1`、`dl=36`）；tracefs 收尾均 `buffer_size_kb=7 tracing_on=1 kprobe=0 uprobe=0`，boot_id 两窗前后同值。
2. **基线两窗仍红**：
   - 窗 1：`.hkr Root_Detection=1 / ErrCode=20059 / hackingDetectedTimeFromLaunch=80`；logcat `Kill Process [20059]` **1 条**（11:25:01.279，Start proc 01.135 后 **+144 ms**）；主进程 `has died` 11:25:04.356（+3.221 s，signal 14 Alarm clock）；uid 10105 清空 `dead_ms=6897`；`alive_at_end=0`。
   - 窗 2：`.hkr Root_Detection=1 / ErrCode=20059 / hackingDetectedTimeFromLaunch=76`；`Kill Process [20059]` **1 条**（11:29:42.341，Start proc 42.188 后 **+153 ms**）；`has died` 11:29:45.413（+3.225 s，signal 14）；`dead_ms=6871`；`alive_at_end=0`。
   - `.sealing_reports` 两窗均只读哈希/取样、零写零删：窗 1 前 27 → 后 30（App 自建 `2026-12-30AM112501.{hkr,ro,str}` 3 件）、窗 2 前 31 → 后 34（自建 `2026-12-30AM112942.{hkr,ro,str}` 3 件），准确集合对比 `removed=0 changed=0`。
3. **AppSealing 1.122.0 判定线程 `Thread-3` 对 SELinux API 调用 = 0**（两窗一致）：
   - 窗 1（interposer 11 函数 uprobe）：app 家族仅有 **4 条 `getfilecon`** —— 主进程 `n.LimbusCompany` 126343 在进程初始化阶段（4360.959789/.959791，早于 AppSealing 判定线程启动）2 条 + `sCompany_zygote` 126472 在 4361.452121/.452125 2 条；**`is_selinux_enabled`/`security_getenforce`/`getcon`/`getprevcon`/`getpidcon`/`getpeercon`/`lgetfilecon`/`fgetfilecon`/`security_compute_create`/`selinux_check_access` 在 app 家族 0 条**；Thread-3 0 条。非 app 侧 61 条 `selinux_check_access` 全来自 `servicemanager`（正常 binder 检查）。
   - 窗 2（叠加真库 libselinux.so 11 函数）：**真库探针全窗 0 命中**（自触发门已证探针有效：`u_lib_en=1` 后才清 trace）；interposer 仍仅同形 4 条 `getfilecon`（135560 ×2 进程初始化 4642.011826/.011828；135687 `_zygote` ×2 4642.507106/.507109）+ servicemanager 61 条；全 trace **0 个含 `selinux` 的字符串**（无 `dlopen("libselinux.so")`，无 dlsym 任何 SELinux 符号）⇒ 连 `dlsym(handle)` 旁路也被关闭。
4. **机制新证：判定线程 Thread-3 动态解析 libc 属性接口**：窗 2 Thread-3（tid 135584）全窗只有 2 条 uprobe 事件：`dlopen("libc.so")`（4642.088250）→ `dlsym("__system_property_get")`（4642.095090，间隔 6.84 ms）。这解释了窗 1 属性读取来自 libc `__system_property_get`（以及 12-30 syscall trace 的 59 次 `/dev/__properties__/*` backing openat）：`libcovault-appsec.so` 不导入 `__system_property_get`，而是运行期 `dlopen("libc.so")+dlsym` 取得。
5. **判定线程 Thread-3 属性读集（窗 1）**：Thread-3 共 **29 条 uprobe 事件**，窗宽 **4361.022738–4361.102565（79.827 ms）**：
   - 身份 6 键 / **10 次** `__system_property_get`，与 ZUXOS 12-25b 首代 6 键/10 次**完全同集同计数**：`ro.build.version.incremental`×1、`ro.build.fingerprint`×2、`ro.bootimage.build.fingerprint`×2、`ro.kernel.titan`×1、`ro.package.name`×2、`ro.build.product`×2（集中在 +8 ms 批内；顺序与报告 summary 的 6 键集合一致，没必要逐位对齐）；
   - 追加 4 个 root 检查键 ×1（+27 ms）：`supolicy.loaded`、`init.svc.daemonsu`、`sukernel.daemonsu.launch`、`init.svc.su_daemon`（ZUXOS `collect/props.txt` 中这 4 键同样不存在/为空）；
   - 其他：`u_pfind dalvik.vm.allow_profile_code`×3（+0 ms）、`u_pfind persist.sys.timezone`×1、`u_pfind persist.log.tag.AppSealing`×1、`u_pfind log.tag.AppSealing`×1；`getenv` 仅 **`TZ`×9**。
6. **`getenv` 面（窗 1）**：app 家族 85,647 次 `getenv`（其中 `TZ` 85,160 次来自 `UnityMain` 的循环）；Thread-3 仅 `TZ`×9；`PATH` 在 app 家族只出现 **1 次**（`sCompany_zygote` 126472，非判定线程）；`DROIDLOOM_CELL` 全窗只被 `ActivityManager`（system_server，非 app 家族）查询 1 次；**`LD_PRELOAD` 全窗 0 次**。静态定位的 `libcovault-appsec.so` `getenv("PATH")` 分支（`bl getenv@plt @0x91f98`）在本次窗口**未执行**（原因**未证实**；与 12-30 syscall trace 的 `/system/bin/su`、`/system/xbin/su` 等来自硬编码 root 路径表一致）。
7. **app 家族 dlopen/dlsym（窗 2）**：2,792 次 `dlsym`（1,843 个唯一符号）+ 62 次 `dlopen` + 23 次 `android_dlopen_ext`；全部为正常运行库（`libil2cpp`/`libunity`/`libFirebaseCppApp-12_10_1`/`libcrashlytics`/`libvkquality`/`libmain`/`libswappywrapper`/`libcovault-appsec`/`libc`/`libdl`/`libvulkan`/ANGLE/EGL/Mesa 等）与 OAT 文件；**无 `libselinux.so`**、无 SELinux 符号（Thread-3 仅 `libc.so` + `__system_property_get`）。`Thread-3` 的 dl 事件占 2 条。
8. **对 E8（SELinux 外观）候选的判定拆分**：
   - **E8-API（interposer `is_selinux_enabled`/`security_getenforce` 改 1、`getcon` 改未受信标签）**：AppSealing 1.122 判定线程与整个 app 家族既不调用 interposer 也不调用真库 libselinux 的任何 SELinux API，且无 dlsym/dlopen libselinux ⇒ 对 AppSealing **无消费者**（对本检测目标判**不值得投**；本舱未部署）。
   - **E8-F（SELinux 文件外观：`/selinux_version` + `/sys/fs/selinux/load` 只读占位）**：SELinux 面唯一尚未排除的观测通道（12-30 trace：`openat("/selinux_version")` ENOENT×2、`newfstatat("/sys/fs/selinux/load")` ENOENT 紧贴判定末尾）。状态 **未证实 / 未上机 / 未部署**；需 supervisor 根 tmpfs/合成 `/sys` 改动（cell 根为每启 tmpfs，`android_file_overrides` 要求 target 已存在，不能直接注入）⇒ 先主机备料再上机。注：ZUXOS 有 selinuxfs 挂载（`/sys/fs/selinux`），cell 无；ZUXOS `/selinux_version` 是否存在无直接证据（**未证实**）。
9. **其余候选口径更新**：`DROIDLOOM_CELL`/`LD_PRELOAD` 作为**环境变量名**无 libc-getenv 消费者（E2-B1/B3 逐变量改动**不投**；直接扫描进程内存 `environ` 仍不可被 uprobe 观测，**未证实**）；E9 mounts 内容、E10 maps 内容、E3 属性 6 键一致性（本轮确认 6 键 10 次读取都发生在判定线程且值仍是 cell 身份集）均 **未上机/未部署**。
10. **状态总账**：20059 根因 **未解**；AppSealing 1.122 SELinux API 调用 **已实证为 0**（两窗、含真库旁路）；E8-API 无消费者（不投）；E8-F/E9/E10/E3 **未证实 / 未上机**；本轮零常驻改动。

## 1. 探针与物料（宿主静态，`integrity/evidence/uprobe-recon-20261230/`）

| 件 | 路径/主机侧取回 | sha256 / inode | 用到的偏移 |
|---|---|---|---|
| interposer | `/usr/lib/droidloom/current/lib64/libdroidloom_selinux_compat.so`（=cell 内 `/system/lib64/bootstrap/libclang_rt.hwasan-aarch64-android.so` = `/vendor/lib64/libdroidloom_selinux_compat.so`，同 inode 7127052） | `c4e9e187…d5a944`，35,408 B | `is_selinux_enabled 0x4014`、`security_getenforce 0x401c`、`getcon 0x402c`、`getprevcon 0x406c`、`getpidcon 0x40ac`、`getpeercon 0x40ec`、`getfilecon 0x412c`、`lgetfilecon 0x4170`、`fgetfilecon 0x41b4`、`security_compute_create 0x41f8`、`selinux_check_access 0x4238` |
| cell bionic libc | `/proc/<cell_init>/root/apex/com.android.runtime/lib64/bionic/libc.so` | `ca50882f…d50bcdae6`，1,362,528 B | `getenv 0x83280`、`__system_property_get 0x9e290`、`__system_property_find 0x9e230` |
| 真库 libselinux | `/proc/<cell_init>/root/system/lib64/libselinux.so`（app maps inode 27863376） | `973cdf64…7adb95`，135,432 B | `is_selinux_enabled 0xe3f0`、`security_getenforce 0xebc0`、`getcon 0x149a0`、`getprevcon 0x14d00`、`getpidcon 0x14fc0`、`getpeercon 0xef20`、`getfilecon 0xee80`、`lgetfilecon 0x140f0`、`fgetfilecon 0xe610`、`security_compute_create 0xdba0`、`selinux_check_access 0xd500` |
| cell libdl | `/proc/<cell_init>/root/apex/com.android.runtime/lib64/bionic/libdl.so` | `ce8156ba…415eb99fc`，50,832 B | `dlopen 0x4020`（`path=+0(%x0):string`）、`dlsym 0x4070`（`sym=+0(%x1):string`）、`android_dlopen_ext 0x4130` |
| libcovault-appsec | app `lib/arm64/libcovault-appsec.so` | `ddc0a18a…9f2a4`（与 12-28 静态同） | 仅核对符号面/无 SELinux API 标识 |

- cell init pid 用 `/proc/*/root/.../bionic/libdl.so` 动态发现（两窗均 4289；另一 init 4209 为 second_stage）。
- 探针路径对 inode 生效：libselinux/libc/libdl 都用 `/proc/4289/root/...` 注册，app 映射同 inode（自触发门与事件观测共同证明命中）。
- 自触发门读数：窗 1 `SELFTRIGGER_OK lines=136 u_selin_en=1 pget=1`；窗 2 `SELFTRIGGER_OK lines=50 u_selin_en=1 u_lib_en=1 dl=36`。

## 2. 两窗读数对照

| 项 | 窗 1 `cell-uprobe-20261230` | 窗 2 `cell-uprobe2-20261230` |
|---|---|---|
| UTC 窗 | 03:23:13–03:26 附近（launch t0 `03:25:01.107771Z`） | 03:29:40–03:29:54（t0 `03:29:42.162103Z`） |
| 探针组 | libc getenv/pget/pfind + interposer 11 | interposer 11 + 真库 libselinux 11 + libdl dlopen/dlsym/adlopen |
| trace 行/字节 | 89,977 / 7,940,347 B（gz 278,675） | 3,268 / 346,428 B（gz 29,623） |
| entries | 89,965/89,965（无覆盖） | 3,256/3,256（无覆盖） |
| app pid/tid 数 | 127 | 133 |
| app 事件数 | 87,104（getenv 85,647 / pfind 960 / pget 493 / getfilecon 4） | 2,881（dlsym 2,792 / dlopen 62 / adlopen 23 / getfilecon 4） |
| 非 app SELinux | servicemanager `selinux_check_access` 61 | 同 61 |
| Thread-3 | 29 事件 / 79.827 ms（属性 10+4 次 + getenv TZ×9） | 2 事件 / 6.84 ms（dlopen libc.so + dlsym `__system_property_get`） |
| 真库 libselinux 命中 | 未布 | **0** |
| `.hkr` | `Root_Detection=1 / ErrCode=20059 / hackingDetected=80` | `Root_Detection=1 / ErrCode=20059 / hackingDetected=76` |
| `Kill Process [20059]` | 1（Start proc 后 +144 ms，11:25:01.279） | 1（Start proc 后 +153 ms，11:29:42.341） |
| 主进程存活 | has died +3.221 s（signal 14）；uid 清空 6897 ms | +3.225 s（signal 14）；uid 清空 6871 ms |
| 屏态/清理 | `screen_teardown=PASS`，`TMP_REMAINING=0`，boot_id 同 | 同 |
| tracefs 前后 | `buf 7/1/0/0 → 7/1/0/0` | 同 |

> `.sealing_reports` 准确对账用 Python 按 `{path: sha256}` 集合比较（两窗均 new=3 / removed=0 / changed=0）；`sealing/new-files.sha256`、`removed-files.sha256` 由设备侧 `comm+sort -k2` 产生，排序键与 `comm` 整行比较不一致时会误报 `requestExit.ext`（报告 §0.2 的数字不采用该误报）。

## 3. 与 12-30 syscall trace 的合并图景（Thread-3）

| 观测面 | 12-30 syscall trace（`cell-ftrace-20261230`） | 本两窗 uprobe（`cell-uprobe*`） |
|---|---|---|
| 属性读取 | Thread-3 判定期打开 59 个 `/dev/__properties__/*` backing 文件 | Thread-3 先 `dlopen("libc.so")+dlsym("__system_property_get")`，再读 6 身份键×10 + 4 root 键×1；键名见 §0.5 |
| SELinux | `openat("/selinux_version")` ENOENT×2；`newfstatat("/sys/fs/selinux/load")` ENOENT（判定末尾） | **无任何 SELinux API（interposer 与真库均 0）**；无 libselinux dlopen/dlsym；唯一 4 次 `getfilecon` 是主线程/_zygote 进程初始化通用路径，不属于 Thread-3 |
| root/PATH | Thread-3 faccessat 扫 `/system/bin/su`、`/system/xbin/su` 等 root 路径，返回 ENOENT | Thread-3 没有 libc `getenv("PATH")`、`getenv("LD_PRELOAD")`、`getenv("DROIDLOOM_CELL")`；仅 `TZ` |
| 环境 | `/proc/self/environ` openat EACCES | app 家族 `LD_PRELOAD` getenv=0；`DROIDLOOM_CELL` 仅 system_server 查询 |

⇒ 1.122.0 的判定线程在当前 cell 里：**属性面（身份 6 键）= 数值检查；SELinux = 纯文件存在性探测；环境 = 只读 TZ（用于日志时区）**。E2 清 19 项宿主变量阴性、E1 `/sys/module` 阴性、E8-API 无消费者，均与「首批未实质命中 root/emulator 实体」的既有读集一致。

## 4. 候选矩阵（状态词只用 未解/未证实/未上机/未部署）

| 候选 | 本轮新证据 | 判词 |
|---|---|---|
| **E8-API**（SELinux API 外观/返回值） | 两窗 app 家族 SELinux API=0（含真库 11 函数、dlsym 0、dlopen libselinux 0） | **已证无消费者（不投；未部署）** |
| **E8-F**（`/selinux_version` + `/sys/fs/selinux/load` 文件外观） | 12-30 明确有这两条文件探测；API 面归零后它是 SELinux 唯一未排除通道；ZUXOS `/selinux_version` 存在性**未证实** | **未证实 / 未上机 / 未部署**（需 supervisor 备料：root tmpfs 文件 + 合成 `/sys/fs/selinux/load`，备份/回滚） |
| **环境变量名（E2-B1/B3）** | libc `getenv` 无 `DROIDLOOM_CELL`/`LD_PRELOAD` 消费者；仅自扫内存 `environ` 未被此方法覆盖 | **未证实 / 不投**（libc getenv 维度）；直接内存枚举仍 **未证实** |
| **PATH→su 分支（E4）** | 判定线程未调用 `getenv("PATH")`；`/su` 等来自硬编码 root 表 | **未证实 / 不投** |
| **mounts（C4/U5 → E9）** | 12-30 末次 `openat("/proc/self/mounts")` +80 成功；内容清洗仍**未上机** | **未证实 / 未上机** |
| **maps（U2 → E10）** | 12-30 maps +0x52/+0x50 成功；内容**未上机** | **未证实 / 未上机** |
| **属性 6 键一致性（E3）** | 本轮定位到判定线程动态 dlsym `__system_property_get` 后整组读取 6 键×10（值仍为 cell 身份集）；组合改动**未上机** | **未证实 / 未上机** |
| `/sys/module`（E1）/ 宿主环境 19 项（E2） | 沿用 12-28 上机阴性 | **未证实**（已阴性） |
| 20059 根因 | — | **未解** |

## 5. 下一步（全部 **未上机 / 未部署 / 需批准**）

1. **E8-F 主机备料（优先度中）**：若继续 SELinux 线，只做文件外观单变量——supervisor 在 cell root tmpfs 写只读占位 `/selinux_version`，在合成 `/sys/fs` 里挂只读 `selinuxfs` 形态占位（至少 `load` 可 stat），不触碰 interposer API 返回值（已证无消费者）。需先确认 ZUXOS 侧 `/selinux_version` 是否真实存在（查 a 槽镜像或只读探测记录），不要先上机。
2. **E9 mounts 全净 / E10 maps 内容 / E3 属性组一致性**：维持 12-30 §5 排序；每臂单变量、备份/回滚、三判据 + 阴性对照。
3. **进一步零写取证（可选）**：uprobe `stacktrace` 或对 `libc openat` 的调用点回溯，确认 4 条 `getfilecon` 的调用方（当前判为进程初始化通用路径，非 AppSealing 判定线程）；也可在判定窗口把 `getenv("TZ")` 之外的所有 `u_getenv` 键按线程归属导出（已落 `app-events.tsv`）。
4. **不投**：E8-API（无消费者）、E2-B1/B3（libc getenv 无消费者）、E4（无 getenv PATH）、C2 seccomp、`/sys/module`。

## 6. 复跑入口与证据索引

```sh
cd <repo-root>
# 窗 1（单次持锁；~20 s）：upload→capture→tar→get→cleanup→屏态 teardown→who
LOCK_WAIT=600 device/scripts/device-lock.sh -w 600 bash integrity/evidence/cell-uprobe-20261230/scripts/run-window.sh
# 窗 2（真库 libselinux + libdl）
LOCK_WAIT=600 device/scripts/device-lock.sh -w 600 bash integrity/evidence/cell-uprobe2-20261230/scripts/run-window.sh
# 主机解析（读 device-results/trace-raw.txt[.gz]；写 app-events.tsv + summary.{txt,json}）
python3 integrity/evidence/cell-uprobe-20261230/scripts/parse-uprobe.py --self-test
python3 integrity/evidence/cell-uprobe-20261230/scripts/parse-uprobe.py integrity/evidence/cell-uprobe-20261230
python3 integrity/evidence/cell-uprobe2-20261230/scripts/parse-uprobe.py integrity/evidence/cell-uprobe2-20261230
```

| 路径 | 内容 |
|---|---|
| `integrity/evidence/cell-uprobe-20261230/scripts/{run-window.sh,cell-uprobe.sh,parse-uprobe.py}` | 窗 1 宿主驱动 / 设备侧 POSIX sh 探针与 launch / 解析（selftest = `SELFTEST_OK`） |
| `integrity/evidence/cell-uprobe2-20261230/scripts/{run-window.sh,cell-uprobe2.sh,parse-uprobe.py}` | 窗 2 同上（加真库 libselinux 与 libdl） |
| `integrity/evidence/cell-uprobe-20261230/device-results/` | `trace-raw.txt.gz`（窗 1 原始 trace）、`pids.tsv`、`launch.txt`、`cell-uprobe.log`、`logcat/`、`sealing-before/after.sha256`、`sealing/new-contents.txt`、`app-events.tsv`（87,104 行）、`summary.{txt,json}` |
| `integrity/evidence/cell-uprobe2-20261230/device-results/` | 窗 2：`trace-raw.txt.gz`、`pids.tsv`、`launch.txt`、`cell-uprobe2.log`、`logcat/`、`sealing*`、`app-events.tsv`（2,881 行）、`summary.{txt,json}` |
| `integrity/evidence/cell-uprobe-20261230/{logs,restore}/` | 每步原始日志、`restore/screen-teardown-cell-uprobe.txt`（`screen_teardown=PASS`）；窗 2 同 |
| `integrity/evidence/uprobe-recon-20261230/` | `recon1.log`/`recon2.log`、`bin/{libdroidloom_selinux_compat.so,libc.so,libselinux.so,libdl.so,libdl-apex.so,libcovault-appsec.so}`（宿主静态物料/符号偏移复核）、`scripts/uprobe-selftest{,2}.sh`、`uprobe-rate.sh`（探针可用性与空载速率验证） |

> 未 commit/push（与工作区既有未提交改动并存）。设备侧 `/tmp` 本任务目录两窗均已清空（`TMP_REMAINING=0`），无残留探针（`uprobe_events` 0 B）。
