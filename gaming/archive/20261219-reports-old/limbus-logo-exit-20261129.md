# Limbus Company（安卓）「看到 logo 动画后退出」—— 精确时间线、分层证据与假说裁决（2026-11-29，lane M）

> 触发：用户新现象「出现 logo 动画后才退出」，比 `archive/20261219-reports-old/limbus-appsealing-20261129.md` 记的 0.1–0.2 s 久。
> 结论先说：**旧记录把「AppSealing 打印 Kill Process 的时刻」当成了死亡时刻，两者相差 3.1 s**；进程从来都是活到 +3.2 s、
> 在 Unity 已经把 Project Moon logo 动画渲染出来之后才死。**死亡真因 = AppSealing 的 `Root_Detection=1`（ErrCode 20059）；SIGALRM 是本库自己挂的看门狗超时，不是第二道检测、也不是外部 kill。**
> 设备：`ssh elden`（xuqianhui1001，passwordless sudo），cell = droidloom `u1001`，`adb -s 10.177.0.2:5555`。
> 取证件目录：`reports/artifacts/limbus-m-20261129/`（19 个文件，1.1 MB，含两帧 logo 原图）。

---

## 1. 精确时间线（4 个时刻 + 死亡时刻）

**T0 = `Zygote: Process <pid> created for com.ProjectMoon.LimbusCompany`**（cell GMT，与宿主同时钟：`CELL_EPOCH 1795929259.305` vs `HOST_EPOCH 1795929259.293`，差 12 ms）。

### Run1（05:04，pid 7951，grim 连拍 + logcat 流）
| 时刻 (GMT) | 相对 T0 | 事件 | 证据 |
|---|---|---|---|
| 05:04:15.240 | +0.000 | 进程创建（Zygote fork） | `Zygote: Process 7951 created for` |
| 05:04:15.269 | +0.029 | `AppSealingLoader` / `BUILD VERSION 2.35.1.0` | logcat |
| 05:04:15.280 | +0.040 | `Initiate AppSealing Security : ARM64` | logcat |
| **05:04:15.394** | **+0.154** | **`E AppSealing: !!!!!!!!!!! Kill Process ..........[20059]`**（判定完成，但进程没死） | logcat |
| 05:04:15.742 | +0.502 | `wm_on_create_called` / `surfaceCreated 3039x1902`（窗口与 GL surface 建好） | logcat |
| 05:04:15.784 | +0.544 | `Unity: SystemInfo CPU=ARM64 ... Memory=14868mb` | logcat |
| 05:04:15.932 | +0.692 | `ANGLE ... Renderer (Vulkan 1.4.363 (Adreno (TM) 830))` | logcat |
| 05:04:16.764 | +1.524 | `IL2CPP: Locale en-US`（引擎首帧前最后一步） | logcat |
| 8656.543 → +1.287 | +1.29 | grim f004：**首个非桌面帧**（整屏纯灰 35,31,32，窗口已映射） | `run1-frame`/`run1-grim.ts` |
| 8656.967 → +1.711 | +1.71 | grim f005：**纯黑** srgba(0,0,0)（Unity splash 背景，logo 未出） | 像素采样 |
| 8657.391 → +2.135 | +2.14 | grim f006：**纯黑** | 同上 |
| **8657.805 → +2.549** | **+2.55** | grim f007：**首帧非黑 = 新月 logo 动画帧**（`run1-frame007-crescent-logo.png`） | 见 §2.6 图 |
| **8658.245 → +2.989** | **+2.99** | grim f008：**完整 logo「PROJECT MOON」**（`run1-frame008-projectmoon-logo.png`） | 见 §2.6 图 |
| **05:04:18.487** | **+3.247** | **`Zygote: Process 7951 exited due to signal 14 (Alarm clock)`** | logcat |
| 8658.756 → +3.500 | +3.50 | grim f009：回到宿主桌面（窗口消失） | `run1-grim.ts` |

> 采样精度诚实说明：宿主 `grim` 单帧 0.42–0.63 s（3040×1902，均值 0.55 s），所以「logo 出现」的界是
> **[+2.14, +2.55]**（f006 纯黑 → f007 有新月）；`adb shell screenrecord` 在本机不可用（3040×1904 编码失败 → 回退 1280×720 时
> `Fatal signal 11 (SIGSEGV) ... pid 7900 (screenrecord)`，见 `run1-screenrecord.log` + crash buffer），故走宿主 grim。

### 三次复现（死亡时刻一致性）
| Run | T0 | Kill Process 打印 | 死亡（signal 14） | 存活 | 打印→死亡 |
|---|---|---|---|---|---|
| Run1 (pid 7951) | 05:04:15.240 | 15.394 (+154 ms) | 18.487 | **3.247 s** | **3.093 s** |
| Run2 (pid 13349) | 05:14:21.349 | 21.492 (+143 ms) | 24.631 | **3.282 s** | **3.139 s** |
| Run3 (pid 206963) | ≈05:17:17.95 | — | 21.190（宿主侧 `[ -d /proc/$P ]` 轮询 ~1 ms 级） | **≈3.21 s** | — |
| H1 (pid 16127) | 05:18:05.338 | 05.482 (+144 ms) | 08.634 | **3.296 s** | **3.152 s** |

打印→死亡 = 3.093 / 3.139 / 3.152 s（**均值 3.128 s，极差 59 ms**）⇒ 判定之后是一个 **≈3 s 的定时/看门狗**，不是第二道检测（H3 见 §3）。

### 关键结构事实
- **判定早于 Unity**（+0.143~0.154 s），**死亡晚于 Unity 首帧**（+3.1 s）⇒ 「检测 → 延迟自杀」两段式，这正是用户看到「logo 动画后才退出」的原因。
- 进程在 3.2 s 内是**完全正常的 Unity**（ANGLE/Vulkan/Adreno 830 起来、Swappy 起来、surface 3039×1902、IL2CPP Locale 打印、115 个线程）⇒ 与 GPU/图形/音频/输入无关，与资产包也无关（`.sealing_reports` 里 `dexLoadedTimeFromLaunch = 0`）。
- 退出后**进程会被重复拉起**（Firebase `JobInfoSchedulerService` bound-service + AppSealing IP service），每次又是 logo→3 s→死：`exit-info` 里 05:14:24.602 / 27.758 / 35.407 / 05:15:27.978 四笔 `status=14`，约 1 分钟内 4 次。

---

## 2. 分层证据

### 2.1 退出记录（三条独立通道互相印证）
```
# dumpsys activity exit-info com.ProjectMoon.LimbusCompany   (reports/artifacts/.../exit-info.txt)
ApplicationExitInfo #3: timestamp=2026-11-29 05:14:24.602 pid=13349 ...
  process=com.ProjectMoon.LimbusCompany reason=2 (SIGNALED) subreason=0 (UNKNOWN) status=14
  importance=100 ... state=empty trace=null description=null anrInfo=null
# logcat
11-29 05:14:24.631   611   611 I Zygote  : Process 13349 exited due to signal 14 (Alarm clock)
```
- `reason=2 (SIGNALED) status=14` = SIGALRM，`trace=null / description=null / anrInfo=null` ⇒ **不是 ANR、不是 Java 异常、不是 tombstone**。
- `/data/tombstones/` 里**只有 1 个 tombstone（05:04 的 `screenrecord` SIGSEGV）**，无本次 app 的 ⇒ SIGALRM 是默认处置（不 dump）。
- `adb shell dmesg` 尾部无信号/oom 记录；`logcat -b crash` 无 app 条目。

### 2.2 【决定性】AppSealing 自报文件 `.sealing_reports`（明文，宿主侧 sudo 直读）
位置：`/var/lib/droidloom/users/1001/data/data/data/com.ProjectMoon.LimbusCompany/.sealing_reports/com_ProjectMoon_LimbusCompany/`
（cell 的 `/data` = 宿主目录 `/var/lib/droidloom/users/1001/data/data`，`data_dir` 见 `/etc/droidloom/cell.json`）。
全量解码见 `sealing-reports-all.txt`（截至本轮末 54 个文件，11-26 起全部一致）。**每次启动写 3 类文件**：`.str`（LAUNCH 时刻）、`.ro`/`.so.hkr`（错误码）、`.hkr`（完整检测结果）。

错误码与文案（`.so.hkr`，本次 + 历史全部相同）：
```
ErrCode = 20059 || msg = [20059] Launching the App on rooting device is not allowed. The APP will be closed./#@!/-1 / 0
ErrCode = 20061 || msg = /#@!/Error - -3 / 0            ← .ro，次要错误
```
完整检测表（`.hkr`，**11-26 起共 14 份完整报告，逐字相同**）：
```
Root_Detection = 1                 ← 唯一命中项
Emulator_Detection =               ← 空 = 未命中
Emulator_ProductName =             ← 空
Emulator_Version =                 ← 空
HOUDINI_SYSTEM =                   ← 空
KERNEL_VER = 7.3.1-debug-vk189-suspend-g4da9a8b69fc8-dirty
reporter = AOS | Target = SVC | mode = R | WIFI_SECURITY_PROTOCOL = sealing option disabled
ErrCode = 20059 | hackingDetectedTimeFromLaunch = 76..86 (ms)
```
⇒ **`20059` = 「rooting device」判定码；`Root_Detection=1` 是唯一被置 1 的检测项。**
⇒ 同时**证伪** `archive/20261219-reports-old/limbus-appsealing-20261129.md` 的「定因 = 模拟器检测（`aosp_cf` 产品名）」——模拟器三项全空，本轮及历史共 14 次启动一次都没命中过。

### 2.3 `status=14` 的 SIGALRM 是谁发的：**AppSealing 自己的 alarm 看门狗**
静态（`/tmp/appsec-so/FINDINGS.md`，scout；`aarch64-linux-gnu-objdump -d`）：
```
a7bb0: bl getpid
a7bc8: cmp  w20, w0        ; 校验 pid == 全局槽（父/子身份）
a7bd0: mov  w0, #0xe       ; 14 = SIGALRM
a7bd8: bl signal@plt       ; signal(SIGALRM, SIG_DFL)   ← x1 = 0
a7be0: bl alarm@plt        ; alarm(1)
（第二处 a7e78/a7e80 同形）
```
动态（宿主 root 侧 `/proc/<pid>/status` 三次采样，`run3-proc-dumps.txt`）：
| 采样 | 线程数 | `SigCgt` | SIGALRM(bit13=0x2000) 是否被捕获 |
|---|---|---|---|
| A0 (+0 ms) | 11 | `0x6e400084f8` | 否 |
| A1 (+0.44 s) | 37 | `0x6e400084f8` | 否 |
| A2 (+1.60 s) | 115 | `0x6e608094fc` | **否**（新增位 = SIGQUIT/SIGPIPE/SIGXCPU/SIGPWR，即 ART/Unity 后期装的；bit13 始终未置） |

⇒ 全程 SIGALRM 都不在 `SigCgt`（默认处置 = 终止），与库内 `signal(14, SIG_DFL); alarm(1)` 完全吻合。
⇒ **不是外部 `kill`/`pkill`**（那会是 SIGKILL/SIGTERM）；不是 Unity；不是 system_server（`am_kill` 无记录）。
⇒ 3.13 s ≈ 判定后心跳不再被 `alarm(0)` 复位、看门狗连续到期（库内同时存在 `kill(pid,SIGKILL)` 直 syscall 路径与 `exit(0)` 路径，走哪条取决于内部状态机）。**这条是强相关而非逐指令证明**（见 §7）。

### 2.4 调试器 / hook 面（H2）：干净
- `TracerPid: 0`（三次采样都是 0）⇒ 无 ptrace 附加。
- 宿主 root 可读 `/proc/<pid>/maps`（`/proc/<pid>/maps` 对 sudo 可读；cell 里 shell 读不到），
  `grep -iE "frida|xposed|magisk|substrate|gdbserver|lldb"` **0 命中**；仅见 `libcovault-appsec.so / libil2cpp.so / libunity.so`（`4` 处 appsec 匹配、正常加载）。
- 线程表 115 线程里无 `DFC`/`AppSealing` 命名线程（`signal(SIGALRM)` 那条路径的线程名未暴露）。
- 结论：**没有可被 hook/调试检测抓到的东西** ⇒ 不构成本次命中面。

### 2.5 与「会不会 shell 出去查 root」有关的一次探针（run4，负面）
库 import 了 `popen/system/fork/execv*`，所以用宿主侧 ~18 ms 轮询抓 app 的直接子进程：
```
PID 213663 05:20:48.399
CHILD pid=213697 at 05:20:48.465 comm=n.LimbusCompany cmdline=[com.ProjectMoon.LimbusCompany ...]
END 05:20:51.625 loops=176
```
⇒ 3.2 s 内只 fork 出 **AppZygote**（`com.ProjectMoon.LimbusCompany_zygote`），**没有 `sh -c ...` 子进程**。
（诚实：18 ms 采样可能漏掉 <20 ms 的 `popen`，而本机无 `su`，`popen("su")` 必然快速失败。）

### 2.6 logo 帧（人眼判据，原图已存档）
| 文件 | 内容 | 观察 |
|---|---|---|
| `run1-frame007-crescent-logo.png` | 黑底 + 白色/橙色新月弧 | 3040×1902，`+2.55 s` |
| `run1-frame008-projectmoon-logo.png` | 黑底 + 完整新月徽标 + 下方「PROJECT MOON」 | 3040×1902，`+2.99 s` |

### 2.7 设备侧可疑面（供 §5 排序，非本轮改动）
| 面 | 现值 | 命令 |
|---|---|---|
| SELinux | **`getenforce` = `Disabled`**；`ro.boot.selinux=permissive`；`/sys/fs/selinux` 不存在 | `adb shell getenforce` |
| 容器挂载痕迹 | `/proc/self/mountinfo` 里 **171 行** 引用 `/usr/lib/droidloom/...`，且源设备是宿主 `/dev/sda17`（ext4 rw），bind 覆盖了 `/system/bin/init`、`/system/framework/services.jar`、`/system/lib64/libEGL.so`、`/system/bin/vold`、`/system_ext/priv-app/SystemUI/SystemUI.apk` 等 | `cell-mountinfo.txt` |
| `/data/adb` | **存在**（`root:root 700`，空目录，创建于 11-26 14:21 = droidloom 部署时） | `stat /data/adb` |
| 内核串 | `7.3.1-debug-vk189-suspend-g4da9a8b69fc8-dirty`（`-debug` + `-dirty`） | `uname -a` |
| su / magisk | `/system/bin/su`、`/system/xbin/su`、`/sbin/su`、`/sbin/.magisk`、`init.magisk.rc` 全不存在 | 逐条 `ls` |
| debug 面 | `ro.debuggable=0`、`ro.build.type=user`、`ro.build.tags=release-keys`、`ro.secure=1` | getprop |
| 静态串面 | `libcovault-appsec.so` 明文**无** su 路径 / magisk / test-keys / mountstats / getenforce（判据字符串运行时解密；可用原语 = `stat/access/open/opendir/popen/system/fork/execv/ptrace/dlsym` + `/proc/self/maps` 行解析 + `/system/build.prop`） | `/tmp/appsec-root/FINDINGS.md` |

---

## 3. 假说表与实验裁决（含**失败的实验**）

| # | 假说 | 做了什么 | 结果 | 裁决 |
|---|---|---|---|---|
| **H1** | **USB 调试检测**（SDK 里有多语言 "USB debugging mode has been detected"） | `settings put global adb_enabled 0`（实测 droidloom 的 adbd 是 cell 内独立服务，`init.svc.adbd=running`、`service.adb.listen_addrs=tcp:5555`，**设置值不影响它，adb 全程在线**）→ 再 `droidloomctl launch` | pid 16127：+144 ms 仍 `Kill Process [20059]`；`.hkr` 仍 `Root_Detection = 1`、`Emulator_*` 空、ErrCode 20059；+3.296 s 仍 `signal 14` | **证伪**：关掉 USB 调试状态不改变任何一项 |
| **H2** | 调试器 / maps / hook 检测 | 宿主 root 在存活窗口内读 `/proc/<pid>/{status,maps,task/*/comm}`（3 个采样点） | `TracerPid=0`；无 frida/xposed/gdbserver/magisk 映射；无 DFC 线程名；`SigCgt` 不含 SIGALRM | **证伪（作为命中面）**：没有可被抓的东西 |
| **H3** | 「logo 阶段才 kill」= Unity 初始化后的**第二道检测** | 比对 4 次运行的「打印→死亡」间隔；在 `Kill Process` 与死亡之间搜 AppSealing 日志 | 间隔 3.093 / 3.139 / 3.152 s（极差 59 ms）；期间 **0 条** AppSealing 新日志（只有 Unity/Firebase/图形日志）；`.hkr` 只有一排 flag、`hackingDetectedTimeFromLaunch` 单值 76–86 ms | **证伪**：只有一次判定（+0.15 s），之后是固定 ≈3.13 s 定时器 |
| **H4** | 20059 的含义 | 读 `.so.hkr`（解码 20059 → 文案）；`strings`/`objdump -T`/立即数扫描 `.so` | **20059 = "Launching the App on rooting device is not allowed"**（与 `Root_Detection=1` 同文件出现，14/14 份完整报告一致）；但 20059 **不是** .so 内静态常量（u32/u16/movz/cmp 立即数全 0 命中），是运行时算出来/加密表里的 | **已定位语义，未定位指令级来源** |
| **H5** | 本体是「shell 出去查 root」（`popen/system` 原语存在） | run4：18 ms 轮询 app 的直接子进程 + `cmdline` | 只抓到 AppZygote，3.2 s 内无 `sh -c` | **未证实**（采样可能漏 <20 ms；且本机无 su，`popen("su")` 会快速失败） |
| **H6** | 「换 prop（`aosp_cf`→真机名）就能过」 | 未做（本轮硬边界禁改 prop；上一轮已证明会打断 PM 解析：`resolve-activity` → No activity found） | — | **本轮不测**，且据 §2.2 该方向**本来就不是命中项**（模拟器三项全空）→ 上一轮那次 prop 伪装实验**投在了错误的目标上** |

---

## 4. 现在能确定 / 还差什么

**能确定（有权重更高的证据）**
1. 死亡 = **SIGALRM（signal 14）** 在 `T0 + 3.09~3.30 s`；`reason=2 status=14`，无 tombstone、无 ANR、无异常栈。（exit-info + Zygote + tombstone 目录 + dmesg）
2. **判定发生在 `T0 + 0.143~0.154 s`**（AppSealing native 线程），令牌 = `ErrCode 20059`。
3. **命中项 = `Root_Detection = 1`**，模拟器/产品名/版本/Houdini **全部未命中**（14/14 份完整自报文件，`Emulator_Detection` 非空计数 = 0）。
4. **Unity 本身完全正常**：ANGLE/Vulkan/Adreno 830、Swappy、3039×1902 surface、IL2CPP 起来、logo 动画渲染出来 ⇒ 「安卓版跑不起来」的真因**不在**图形/Unity/资产，而在反作弊。
5. SIGALRM 由 **AppSealing 自己的 `signal(SIGALRM,SIG_DFL)+alarm()` 看门狗**产生（静态反汇编 + 运行时 `SigCgt` 不含 bit13 双向印证），非外部 kill。
6. 「0.1–0.2 s 就死」的旧口径错误：那是**日志打印时刻**，不是死亡时刻。

**还差什么（未闭环，按重要性）**
1. **`Root_Detection` 到底被哪一条判据置 1** —— 判据字符串在库里运行时解密，静态不可见；只能在有 root 的测试面 hook `stat/faccessat/open/popen` 才能定案。
2. 本机三个最强嫌疑（SELinux `Disabled`、171 条 droidloom bind-mount（源 = 宿主 `/usr/lib/droidloom` + `/dev/sda17`）、`/data/adb` 存在）**都还没做单变量对照**：它们都要动 cell 启动参数/挂载/prop（本轮硬边界外）。
3. `alarm()` 看门狗是「3 次 1 s 到期」还是独立 3 s 定时器 —— 只到强相关，未做 ptrace/ltrace 级取证。
4. 未测「其它 AppSealing 系游戏」是否同样以 `Root_Detection` 命中（样本 1）。

---

## 5. 下一步（≤3 条，按成本排序）

1. **（最低成本，纯取证）宿主侧对 AppSealing 做动态 hook 以定案判据** —— 在有 root 的测试面（例如临时给 cell 一个 `adb root`/test-keys image，或 QEMU 侧）用 `frida-server`/`strace -f -e trace=openat,stat,access,execve` 附到 app，跑一次，抓它到底 `stat/access` 了哪些路径。
   注意：**hook 本身会进 `SigCgt`/maps**，需要在「只抓 syscall 不注入 maps」的模式下做（`strace` 从父进程 attach，注入面更小），否则又会触发 H2 那类检测。产出 = 「root 判据清单」，对后续所有 AppSealing 系游戏通用。
2. **（一次性可验证目标）单变量打掉 SELinux 这一个面**：cell 现在 `getenforce=Disabled`（`ro.boot.selinux=permissive`、`/sys/fs/selinux` 不存在）。让 cell 以 **enforcing + 加载策略** 启动（droidloom 自带 `libdroidloom_selinux_compat.so` 与 compat 层，说明这条路是设计内），然后只测 `Root_Detection` 是否还 =1。
   判据：`.hkr` 里 `Root_Detection` 变空 + 进程存活 >60 s + grim 出游戏画面。**需要 cell 重启（本轮硬边界外，交父代理）**；回滚 = 复原 cell 配置再重启。
3. **（若 1/2 都不通，转而验证「能不能不动 image 就过」的最短路径）先解决上一轮 PM 副作用再谈 prop**：上一轮把 `ro.product.name/device/flavor/fingerprint` 全改真机值导致 `resolve-activity` 挂掉（PM 身份不一致），
   而本轮已确认**这组 prop 不是命中项**，所以 prop 线**优先级应降到最低** —— 除非第 2 条判定「容器挂载/产品血统」才是命中面（那时正确的做法是 image 级 `product/build.prop` + `/data/adb` 清理一起做，而不是运行时 overlay）。

---

## 6. 设备恢复基线证据（本轮全部写操作均已复原）

本轮对设备只做了 **1 个** 可逆写操作：`settings put global adb_enabled`（0 → 实验 → 1）。未改 prop、未替换二进制、未 `pm clear`、未重启 cell/系统。

```
# 实验前
settings get global adb_enabled = 1 ; adb devices = 10.177.0.2:5555  device
# 实验后（05:19:00 复原，05:19:25 复验）
$ adb -s 10.177.0.2:5555 shell "settings get global adb_enabled; getprop init.svc.adbd; getprop service.adb.listen_addrs"
1
running
tcp:5555
$ adb devices
List of devices attached
10.177.0.2:5555	device
$ adb shell "getprop ro.product.name; getprop ro.build.fingerprint; ps -A | grep -ci limbus"
aosp_cf_arm64_only_phone
Lenovo/aosp_cf_arm64_only_phone/droidloom:17/CP2A.260605.016/15885347:user/release-keys
0
$ droidloomctl status
cell u1001 is running from /etc/droidloom/cell.json; Android is ready
$ systemctl --user is-active droidloom.service
active
```
⇒ `ro.product.name` / `fingerprint` 与 `archive/20261219-reports-old/limbus-prop-experiment-20261129.md` 回滚后的值**逐字一致**；无残留 app 进程；adb 在线；cell ready。

---

## 7. 未闭环 / 诚实边界

1. **`Root_Detection` 的具体判据**未定案（库内判据字符串运行时解密，明文 0 命中；见 `/tmp/appsec-root/FINDINGS.md` §④）。
2. 「3.13 s = alarm 看门狗到期」是**静态代码 + `SigCgt` 双向强相关**，不是逐指令动态证明（没做 ltrace/ptrace）。
3. **run1 的 ps 轮询无效**（脚本漏了 `sleep`，70 次采样只花 1.9 s 就结束，全程都看到进程活着）——死亡时刻改由 Zygote 日志与 run2/3 的毫秒轮询给出，已在 §1 表里区分。
4. **`adb shell screenrecord` 在本机不可用**（3040×1904 编码失败 → 1280×720 回退时 `Fatal signal 11 SIGSEGV in CodecLooper, pid 7900 (screenrecord)`），时间线靠宿主 `grim`（0.55 s/帧）+ logcat 毫秒日志。
5. run2 的 grim 连拍**全部失败**（`failed to copy output DSI-1`，全屏 app 抢 plane 时 compositor 拒绝 screencopy，40 帧 0 张），故视觉证据只有 run1 一组；重试属可选。
6. H5 的 shell-out 探针采样 18 ms，可能漏 <20 ms 的 `popen`；本机无 `su` 会掩盖该路径。
7. 只测了 limbus 一个包；`Emulator_Detection` 空也只说明「本轮没命中」，不能推出「该机永不会被判模拟器」。
8. **`archive/20261219-reports-old/limbus-appsealing-20261129.md` 的「定因 = 模拟器检测 / `aosp_cf` 产品名」已被本轮证据推翻**；该文件本轮未改（本 lane 产物只写本文件 + artifacts），建议父代理在该文加 §9 更正并指向本文。

---

## 8. 复跑命令（全部套 `timeout`）

```sh
# 时间线（宿主 grim 连拍 + cell 内毫秒轮询 + logcat 流）
scp /tmp/lm-capture.sh elden:/tmp/ && ssh elden 'sh /tmp/lm-capture.sh /tmp/lm1'
scp /tmp/lm-poll.sh /tmp/lm-run2.sh elden:/tmp/ && ssh elden 'sh /tmp/lm-run2.sh /tmp/lm2'
# H2：宿主 root 侧 /proc 内省（cell 有独立 pid/user ns，必须从宿主 root 读）
scp /tmp/lm-run3.sh elden:/tmp/ && ssh elden 'bash /tmp/lm-run3.sh'
# H5：抓 app 的短命子进程
scp /tmp/lm-run4.sh elden:/tmp/ && ssh elden 'bash /tmp/lm-run4.sh'
# 【最便宜的一条】直接读 AppSealing 自报文件（不用 adb、不用进 cell）
ssh elden 'sudo -n ls -t /var/lib/droidloom/users/1001/data/data/data/com.ProjectMoon.LimbusCompany/.sealing_reports/com_ProjectMoon_LimbusCompany | head; \
  sudo -n cat <...>/$(sudo -n ls -t <dir> | head -1) | sed "s/\$%\^/ = /g; s/|\*|/ || /g"'
```

## 9. 产物清单（`reports/artifacts/limbus-m-20261129/`）
| 文件 | 内容 |
|---|---|
| `sealing-reports-all.txt` / `sealing-reports-ls.txt` | **决定性证据**：54 个 AppSealing 自报文件全量解码 + 目录清单（14 份完整 `.hkr` 全部 `Root_Detection=1` / `Emulator_*=空` / `ErrCode=20059`） |
| `exit-info.txt` | `dumpsys activity exit-info`（含 4 笔 status=14） |
| `run1-logcat-window.txt` / `run2-logcat-window.txt` | 两次运行的 app 窗口 logcat（已剔除 codec 噪声） |
| `run1-grim.ts` / `run1-ps.log` / `run1-events.ts` / `run1-launch.out` / `run1-screenrecord.log` | run1 时间线原始记录（含 screenrecord 失败证据） |
| `run1-frame007-crescent-logo.png` / `run1-frame008-projectmoon-logo.png` | **logo 动画原图**（3040×1902） |
| `run2-incell-poller.log` / `run2-clock.txt` / `run2-events.ts` | cell 内毫秒轮询 + 时钟对齐（HOST vs CELL 差 12 ms） |
| `run3-proc-dumps.txt` | H2：`/proc/<pid>/{status,task,maps}` 三采样（`SigCgt`/`TracerPid`/线程表） |
| `cell-mountinfo.txt` | cell 的 `/proc/self/mountinfo`（171 条 droidloom bind-mount） |
| `baseline-facts.txt` | SELinux/`/data/adb`/build 属性等可疑面现值 |
