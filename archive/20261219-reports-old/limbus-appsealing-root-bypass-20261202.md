# Research: Limbus Company × AppSealing 2.35.1 `Root_Detection=1`（ErrCode 20059）在 droidloom cell 里的绕过/解决面

> 性质：**纯只读调研**。本轮对设备只做了一次 `ssh elden 'hostname/uptime/droidloomctl status/ps'`（只读），**未启动/停止 cell、未 launch、未改任何文件**（现场实测 `droidloomctl status` = `Droidloom is stopped`，主机 `15:08 up 2:12`）。
> 产出只写本文件。引用本仓文件带 `路径:行号`，外部资料带 URL。
> 证据分级：**[实测]**（仓内 instrument 原始输出）/ **[源码]**（上游/本仓代码字面）/ **[外证]**（第三方公开资料）/ **[推断]**（由以上外推，未取证）。

---

## Summary（先给结论）

1. **AppSealing 的 `Root_Detection` 不是"检查 su 存在"那一类，而是"进程自身环境是否像被动过手脚"**：它读 `/proc/self/mountstats`、`/proc/self/mounts`、`/proc/self/maps`、一串 su/magisk/Xposed 路径（全 ENOENT 也照杀），第三方逆向还记录了 `fopen("/proc/self/environ")`（[外证] Appsealing-Reversal）。
2. **本仓已把 mounts 文本、SELinux、/data/adb、adbd/USB 调试、调试器 hook 逐条排除**（R1 阴性、R0 阴性）。**剩下的最大盲区是"环境变量"和"mountstats 内容"——两者从未被测过**：cell 的 init 被注入了 `DROIDLOOM_CELL=1` 与 `LD_PRELOAD=/system/lib64/bootstrap/libclang_rt.hwasan-aarch64-android.so`（**该路径被 bind 成 droidloom 的 SELinux interposer**），这两个字符串会出现在**每个 cell 进程（含 app）的 environ/maps 里**（`development.rs:47,52,1016,1023`）。这就是我建议的下一个单变量实验，也是**目前唯一还便宜、且未被否证**的面。
3. **若这两项打掉仍 `Root_Detection=1`，结论就是"当前 droidloom 架构不可绕过"**：剩下的面（`mountstats` 里 16 条 `/dev/sda17`、内核串 `7.3.6-debug-vk189-suspend`、无 selinuxfs、cell uid0=宿主 root）都是"共享宿主内核容器"的形态事实，改不了或要改项目形态（VM）。此时**替代路线已在本机跑通：Steam PC 版**（`archive/20261219-reports-old/limbus-appsealing-20261126.md:269` 记录 `~/limbus-auto` + `limbus-switch` 已在用，有 Steam↔mobile Merge Code 迁进度）。

---

## Findings

### F1. AppSealing `Root_Detection` 的判据清单（外部 + 本仓实测合并）

| # | 检测项 | 外部依据 | 本仓实测（AppSealing 2.35.1 判定线程真的读了什么） | droidloom 现值 | 可观测 | 可改 |
|---|---|---|---|---|---|---|
| 1 | `/proc/self/mountstats` | [外证] "Rooting" 节第一条：`fopen -> /proc/self/mountstats`（[Appsealing-Reversal](https://github.com/ARandomPerson7/Appsealing-Reversal)） | **读了 4 次**（`archive/20261219-reports-old/limbus-syscall-20261129.md:55`、`archive/20261219-reports-old/t57-r0-selinux-refuted-20261130.md:15`） | 未中性化（R1 明写"mountstats 内容未改"，`archive/20261219-reports-old/t57-r1-mounts-20261130.md` §2.6） | 只读可读 | ⚠️ 内核生成，**实质不可伪造**（只能减少 bind 源） |
| 2 | `/proc/self/mounts` | 同上（Magisk 系痕迹） | **读了 6 次**（`archive/20261219-reports-old/limbus-syscall-20261129.md:55`） | 327 行 / `droidloom` 字样 92 行；R1 洗到 31 行/316 行后**照杀** | 只读 | ✅ 已试 ⇒ **已排除** |
| 3 | `/proc/self/environ` | [外证] 同上："`fopen -> /proc/self/environ // maybe check environment variables for su`" | **从未被探针覆盖**（R0 过滤器集合里没有 environ，`archive/20261219-reports-old/t57-r0-selinux-refuted-20261130.md:30-32`） | **含 `DROIDLOOM_CELL=1` + `LD_PRELOAD=/system/lib64/bootstrap/libclang_rt.hwasan-aarch64-android.so`**（见 F2） | 只读 | ✅ 改 supervisor 一行 |
| 4 | `/proc/self/maps`（hook/注入） | [外证] Frida 检测走 `/proc/self/task/<tid>/status` 任务名；maps 用来找注入库 | **读了 38 次**（R0 轮 2；`archive/20261219-reports-old/t57-r0-selinux-refuted-20261130.md:35`） | 若 #3 的 `LD_PRELOAD` 生效 ⇒ maps 里多一条 bootstrap interposer | 只读 | ✅ 与 #3 同源 |
| 5 | su / Superuser / 各大 root 管理器路径（`/system/xbin/su`、`/sbin/magisk*`、`/data/adb/magisk*`、`Superuser.apk`、`eu.chainfire.supersu-1.apk` …） | [外证] 同类 RASP 常规项 | **逐条 faccessat，全 ENOENT**（`archive/20261219-reports-old/limbus-syscall-20261129.md:57`；R0 `:33-38`） | 无 su：`cell-template.json` override #50 `compat/no-su → /system/xbin`；`/data/adb` 空目录已删过一次仍杀 | 只读 | ❌ 已排除（阴性对照已做） |
| 6 | Substrate/Xposed/houdini 系库（`libsubstrate.so`、`libhoudini.so`、`libGLESv2_tiantianVM.so` …） | [外证] 同上 | 判定线程 first-gen 先 access 这些再扫 su（`archive/20261219-reports-old/limbus-syscall-20261129.md:57`） | `libhoudini` 不存在（本机 arm64 原生跑，无翻译层） | 只读 | ❌ 已天然满足 |
| 7 | 调试器：`/proc/<pid>/status` 的 `TracerPid` | [外证] Debugger Detection 节 | `TracerPid=0`（三次采样） | 干净 | 只读 | ❌ 已排除（H2） |
| 8 | `/system/etc/hosts` 被改（逆向记录把它归到"Payment Bypass"，**但它会置 Root/篡改位**） | [外证] "Payment Bypass Detection" 节 | **`open`/`fopen` 共 25 次**（`archive/20261219-reports-old/limbus-syscall-20261129.md:53`） | `cell.json` **没有** `/system/etc/hosts` override（`cell-template.json` 51 条 override 全表核对，见 F2）⇒ 是镜像原版 | 只读 | ➖ 现值应"未改"，**未做内容比对**（缺口） |
| 9 | 构建标签 / props（`ro.debuggable`、`ro.secure`、`ro.adb.secure`、`ro.build.tags/type`、`test-keys` …） | [外证] 常规项 + 官方"Rooting/Emulator"能力面 | **看不到 syscall**（bionic 属性走 ashmem 共享内存）⇒ 探针**天然盲区**（本仓自己已注明，`TASKS/next/T57.md` 剩余候选①②） | 已被 droidloom 投影成 release 风格（`app_properties.rs:45-52,61-79`） | 只能 `getprop` 对照 | ✅ 已做（但换了 `ro.product.*` 会打断 PM，`archive/20261219-reports-old/limbus-prop-experiment-20261129.md`） |
| 10 | SELinux 状态（`getenforce` / selinuxfs / `attr/current`） | [外证] RootBeer 系 `ro.build.selinux`、Waydroid 社区同款抱怨 | **0 命中**（两轮 trace：`/sys/fs/selinux/*`、`/proc/self/attr/*` 全 0） | `Disabled`（permissive 硬编码 `development.rs:2170`；宿主内核无 `CONFIG_SECURITY_SELINUX`） | — | ❌ **已排除**（R0 否证） |
| 11 | `uname` / 内核版本（AppSealing 会把 `KERNEL_VER` 上报） | [外证] Java 侧 analytics 明确上报 "Kernel Version" | **探针看不到**（`uname(2)` 无路径） | `7.3.6-debug-vk189-suspend`（`.hkr` 里逐字记录） | 只读 | ❌ 宿主内核全局，**per-cell 改不了** |
| 12 | 黑名单包（Manifest 直列，无需 `QUERY_ALL_PACKAGES`） | [外证] AndroidManifest 节（MT Manager / 抓包 / 作弊类） | 未测 | cell 只有 6 个应用，未见命中 | 只读 | ✅ 低风险 |
| 13 | USB 调试 / 开发者选项 | [外证] Others 节 | — | adbd 是 cell 内独立服务，`settings put global adb_enabled 0` 不影响 ⇒ **已证伪**（H1） | — | ❌ 已排除 |
| 14 | 退出机制 | [外证] 2.33 起改裸 `__NR_kill`/`exit`；`kill`/`signal`/`alarm` 组合 | 本机实测 = `signal(14,SIG_DFL)+alarm`（`archive/20261219-reports-old/limbus-logo-exit-20261129.md` §2.3） | — | — | ❌ 属"patch 保护壳"，**越界，不做** |

**判读（[推断]，中置信）**：2.35.1 的 `Root_Detection` 落地执行体是 app 进程内 `Thread-3`，读取面窄（mounts/mountstats/su 清单/maps，见 R0 `§0`）。"su 清单全 ENOENT"和"mounts 洗干净"都已否证 ⇒ **判据必落在剩下三类：environ、mountstats 内容、或 maps 内容**（外加看不见的 uname/属性面）。这三类中**只有 environ 是 droidloom 主动注入的、可一行改掉的**。

### F2. droidloom cell 现态的"root 面"（源码级，含新发现）

| 面 | 现值 | 证据 |
|---|---|---|
| **环境变量（★新发现，未被任何报告覆盖）** | cell 的 `/init` 被 exec 时注入 6 个 env，其中两个是品牌/注入特征：`DROIDLOOM_CELL=1`、`LD_PRELOAD=/system/lib64/bootstrap/libclang_rt.hwasan-aarch64-android.so`（该路径是 droidloom 的 SELinux interposer 的 bind 目标） | [源码] `build/droidloom-54-src/runtime/droidloom-supervisor/src/development.rs:1016`（`DROIDLOOM_CELL`）、`:1023`（`LD_PRELOAD`）、`:47`/`:52`（常量定义）；`LD_PRELOAD` 的 arch 分支见 `:50-53` |
| 该 env 是否传到 app | Android init 不做 env 清洗（`android/framework/droidloom-window-policy/droidloom-framework.rc` 无 `unsetenv`；zygote/app 由 init 派生）⇒ **init 的 environ 就是全 cell 祖先环境** | [源码]（同上）+ [推断]（未在设备上直接读 app 的 environ，见 §4-E1） |
| 该 interposer 是否真被加载 | launch 窗口内 `/system/lib64/bootstrap/libclang_rt.hwasan-aarch64-android.so` 被 `open` **16 次**（且在 A 类 bind 目标表里） | [实测] `archive/20261219-reports-old/limbus-syscall-20261129.md:66`、`:117` |
| `DROIDLOOM_CELL` 的用途 | 是 binder/apex/netd 的 compat 开关（`android/aosp-patches/*.patch`、`android/binder-compat/*`）⇒ 不能简单删；但**只需在 app/zygote 分支里不设**（或设成空） | [源码] `android/binder-compat/0002-…patch:30`、`android/apex-compat/0001-…patch:19` |
| su | 无。override #50 `compat/no-su → /system/xbin` | [源码] `packaging/debian/.work/payload49/runtime/usr/share/droidloom/cell-template.json`（`android_file_overrides[50]`） |
| 属性投影 | `ro.debuggable=0`、`ro.force.debuggable=0`、`ro.secure=1`、`ro.adb.secure=1`、`ro.build.type=user`、`ro.build.tags=release-keys`；`userdebug/eng→user`、`test-keys/dev-keys→release-keys` | [源码] `app_properties.rs:45-52`（DEFAULTS）、`:61-79`（build_words） |
| `/system/etc/hosts` | 51 条 override 里**没有**它 ⇒ 镜像原版（不是我们改的） | [源码] cell-template.json 全表（本轮逐条遍历） |
| adbd | cell 内 `init.svc.adbd=running`、`tcp:5555`；`settings get global adb_enabled` 不控制它 | [实测] `archive/20261219-reports-old/limbus-logo-exit-20261129.md` §3 H1 |
| SELinux | `getenforce=Disabled`；`androidboot.selinux=permissive` 是 `concat!` 常量；宿主内核 `CONFIG_LSM` 无 selinux | [源码] `development.rs:2170`；[实测] `archive/20261219-reports-old/limbus-selinux-enforcing-20261129.md` §2.2 |
| uid 0 | cell 在初始 user namespace ⇒ Android uid 0 **就是宿主 root**，但 app 拿不到 | [外证] droidloom issue #19（`archive/20261219-reports-old/limbus-appsealing-20261126.md` §2.1 引） |
| 挂载 | 327 行，`droidloom` 92 行；R1 洗到 31 行/316 行仍被杀；**剩余 16 条 `sda17` + 13 tmpfs + 2 loop** | [实测] `archive/20261219-reports-old/t57-r1-mounts-20261130.md` §1.4、§2.6 |
| 内核串 | `7.3.6-debug-vk189-suspend`；`.hkr` 逐字记录 `KERNEL_VER` | [实测] `.hkr` 字段（`archive/20261219-reports-old/limbus-logo-exit-20261129.md` §2.2） |

**关键新事实（本轮增量）**：`LD_PRELOAD` 指向的**不是** droidloom 自己的文件名，而是 AOSP 镜像里真实存在的 HWASan 运行库路径（`/system/lib64/bootstrap/libclang_rt.hwasan-aarch64-android.so`）——即 droidloom 用一个"合法系统文件名"承载自己的 interposer，并且**通过 LD_PRELOAD 注入到每一个 Android 进程**。这正是 Magisk/Riru 类 hook 框架的形态签名；而 AppSealing 的 root 检查历史实现里**确实 open 过 `/proc/self/environ`**。⇒ 这条组合（environ 里的 `LD_PRELOAD` + `DROIDLOOM_CELL`）**与"被判 root"高度契合**（[推断]，中高置信，需 E1/E3 取证）。

### F3. 外部同类先例：Limbus 在"真机 + root"上是**可以过的**

- [外证] NeoZygisk #110/#102（2026-03）：同一款游戏 `com.ProjectMoon.LimbusCompany`，真机 Android 16 + Magisk，**打开 "Enforce denylist" 后不再被判 root**；作者定位失败根因 = "只清 app 进程的挂载，**漏了 app_zygote 进程**，导致 `zygote 进程的 /proc/self/mounts 或 /proc/self/maps` 留下痕迹"（原文：*"it will umount module files in app process … but left app zygote process unchanged … which lead significant trace in zygote process' /proc/self/mounts or /proc/self/maps"*）。
  URL: https://github.com/JingMatrix/NeoZygisk/discussions/110
- 意义（[推断]）：① 该游戏的判据**确实包含"进程（含 app_zygote）的 mounts/maps 是否有非原厂痕迹"**，与本仓 kprobe 结果（读 mounts/mountstats/maps）一致；② 但**"洗掉品牌串"并不够**（本仓 R1 已证），Magisk 的做法是给目标进程**换成一个完全干净的 mount namespace**，而不是把脏文本改得不显眼。
- 同帖还显示：Limbus 在 **KernelSU** 下更容易被判（维护者称 "Magisk is very easy to be detected"，但用户实测 KernelSU 也被判）⇒ 说明判据对"内核/挂载异常"敏感，而这正是**共享宿主内核**的 droidloom 永远无法规避的维度。

### F4. 所以「可行解法」到底剩下几条真路

| 路线 | 真正要改什么 | 可逆性 | 影响其他 App | 本机可验证 | 判断 |
|---|---|---|---|---|---|
| **A. 让 app/zygote 的 environ 干净**（去 `DROIDLOOM_CELL`、去 `LD_PRELOAD`，interposer 改用 rc `setenv` 只给框架进程 / 或改链接方式） | supervisor 1 处 + 可能 1 个 rc；重编 `droidloom-supervisor` | 高（换回二进制即可，R1 已有成熟换件/回滚脚本流程） | 低-中（若某些框架进程依赖 interposer 的 readlink 重写，可能崩 zygote ⇒ 需先在 QEMU 或单 key 试探） | ✅ | **唯一还便宜、且未被否证的项 → 先试** |
| B. mountstats 中性化 | 无解（内核按 superblock 生成；只能删 bind 源） | — | — | 只读可确认"内容确实脏" | **记录为结构性** |
| C. 给 app 一个"Magisk 式干净 mnt ns"（app 里看不到任何宿主 bind，只剩镜像挂载） | droidloom 新增 spawn-watch + setns + 反向 unmount（= 自研 MagiskHide） | 中 | 低 | ✅ 但成本高 | **不推荐**（T57 已决定"不立项 spawn-watch hook"，`TASKS/next/T57.md`） |
| D. 属性面再伪装（`ro.product.*`） | 已有先例但**阴性 + 打断 PM** | 高 | 中 | 已试 | **不做**（`archive/20261219-reports-old/limbus-prop-experiment-20261129.md`） |
| E. SELinux enforcing | 需重编宿主内核加 `CONFIG_SECURITY_SELINUX` + policy + cmdline | 低 | 全局 | ❌（且与 G1 内核口径冲突） | **不可行**（`archive/20261219-reports-old/limbus-selinux-enforcing-20261129.md` §2.2） |
| F. 关 adbd root / 关 USB 调试 | 已证伪；且断掉 split 安装唯一通道 | — | 高 | 已试 | **不可行** |
| G. 以非 root 用户跑 app | app 本来就是 uid 10273 | — | — | — | **无意义**（纯误导项） |
| H. 换 VM（Gunyah + GKI 内核） | 形态级：per-cell 真内核 ⇒ uname/mounts/SELinux 都变真机样 | 低 | 全局 | 远期 | 唯一"原理上能过"的形态，但属 `TASKS/README.md` §4 拓展线，**性价比极低** |
| I. patch/hook AppSealing（Dobby/Xposed/改 smali） | 反篡改对抗 | — | — | — | **越界，不做**（项目边界；`archive/20261219-reports-old/limbus-appsealing-20261126.md` §5 止损条件） |
| J. AppSealing 白名单/企业模式 | 需 **Project Moon 侧**在 AppSealing 控制台关掉 Root Detection | — | — | ❌ | **不可得**（我们不是客户） |
| K. 换渠道包/版本回退 | 韩服/全球包同为 AppSealing；回退旧版会失去登录 | — | — | ❌ | **不可行**（且 AppSealing 2.33 起加强） |
| **L. 真机（第二台安卓）跑 + 串流到本机** | 外部设备 | — | — | 需硬件 | **可行**（成本=一台机器；`scrcpy`/Sunshine+Moonlight 均可） |
| **M. Steam PC 版（推荐）** | 无（G3 线已在跑，`~/limbus-auto` + `limbus-switch`） | — | — | ✅ 已在用 | **首选替代**；进度用游戏内 Merge Code 迁移（`archive/20261219-reports-old/limbus-appsealing-20261126.md:269`、[ProtonDB 1973530](https://www.protondb.com/app/1973530)） |

---

## Contradictions / Missing evidence

**Contradictions（记录，不擅自消解）**

1. 外部逆向（2.32/2.33）称 AppSealing "root 检查很弱"，作者用 KernelSU/KitsuneMagisk 实测**都没被检出**；本机却是 `Root_Detection=1` 且**没有 root**。⇒ 不矛盾但要点明：**"弱"指的是它不查 su**，它查的是"进程环境像被动过"（environ/mountstats/maps）。这条恰恰把"补一个 su 检查项"的方向排除掉。
2. R1「mounts 洗干净仍被杀」与 NeoZygisk 帖「清 mounts 就能过」表面冲突。差异在**做法**：Magisk 是给目标进程**换干净 namespace**（内容整体换掉），R1 只是**把品牌串改成中性词**（31 条 droidloom 行仍在、`/system/xbin` 挂载仍在、`/dev/sda17` 设备名仍在）。⇒ R1 只否证了"品牌串文本匹配"，**没有**否证"挂载内容/设备名"（R1 自己也写了这个边界，`archive/20261219-reports-old/t57-r1-mounts-20261130.md` §2.1/§2.6）。
3. `archive/20261219-reports-old/limbus-appsealing-20261126.md` §1.4/§3 早期把死因归到"模拟器/虚拟化 + attestation"，已被 §9 与 `archive/20261219-reports-old/limbus-logo-exit-20261129.md` §2.2 推翻（`Emulator_*` 全空、14/14 份 `.hkr`）；引用旧文时须以 §9 为准。

**Missing evidence（本轮确认仍缺）**

1. **app / app_zygote 进程的 `/proc/self/environ` 实际内容**——本轮 cell 处于 `Droidloom is stopped`，无法读；源码只能证明"init 有这两个 env 且没人 unset"，**不能**证明 app 进程真的继承（[推断]）。
2. **`/proc/self/mountstats` 的实际文本**（是否含 `/dev/sda17`、有没有 `rootfs`/计数异常）——R1 明确"内容未改"，也**没有**人 dump 过它。
3. **`/system/etc/hosts` 内容**是否等于镜像原版（25 次 open 的语义未取证）。
4. AppSealing **2.35.1 是否仍在判据里读 environ**（外部逆向基于 2.32/2.33；2.35.1 的判据字符串运行时解密，`archive/20261219-reports-old/limbus-logo-exit-20261129.md` §2.7 记"静态明文 0 命中"）。
5. Limbus 在 **Waydroid** 上的实测（本仓判"预期同样被杀"，未实测；`archive/20261219-reports-old/limbus-appsealing-20261126.md` §3.4）。

---

## Sources

**Kept**

- `archive/20261219-reports-old/limbus-logo-exit-20261129.md`（§1 时间线、§2.2 `.hkr` 全字段、§2.3 SIGALRM 反汇编、§3 H1-H6 假说裁决、§2.7 可疑面现值）—— 本主题最硬的证据基线。
- `archive/20261219-reports-old/limbus-appsealing-20261129.md`（§9 更正：定因 = `Root_Detection`）—— 纠错链。
- `archive/20261219-reports-old/limbus-syscall-20261129.md`（§3 路径 Top-N：`mounts`×6、`mountstats`×4、`hosts`×25、su 清单；§4 与 A 类 bind 求交；`:66` bootstrap lib 16 次）—— 唯一"判据线程读了什么"的实测。
- `archive/20261219-reports-old/t57-r0-selinux-refuted-20261130.md`（§0 判定线程**完整读取集**；SELinux 面 0 命中）—— 排除 SELinux 的决定性件。
- `archive/20261219-reports-old/t57-r1-mounts-20261130.md`（§1.4 洗后仍 31 行；§2.6 边界"mountstats 内容未改"；§1.2 cell 入口二进制 = `droidloom-supervisor`）—— mounts 假说否证件 + 换件流程。
- `archive/20261219-reports-old/limbus-selinux-enforcing-20261129.md`（§2.1-2.3 三层判死 enforcing）—— 说明"补 SELinux"不可行。
- `archive/20261219-reports-old/limbus-appsealing-20261126.md`（§1.1 厂商能力面、§4 Steam 版 + Merge Code、§5 止损条件、§9 更正）—— 替代路线的依据。
- `TASKS/next/T57.md`（剩余候选①②③：bionic 属性面 / maps 内容 / popen 子进程；"不立项 spawn-watch hook"决定）。
- 源码：`build/droidloom-54-src/runtime/droidloom-supervisor/src/development.rs:47,50-53,1016-1023,2170`；`.../src/app_properties.rs:45-52,61-79`；`packaging/debian/.work/payload49/runtime/usr/share/droidloom/cell-template.json`（51 条 override 全表）；`android/selinux-compat/selinux_compat.c:22-23`。
- [Appsealing-Reversal（第三方逆向，2.32/2.33）](https://github.com/ARandomPerson7/Appsealing-Reversal) — 唯一给出"root 检查 = mountstats + environ"和 `.sealing_reports` 明文位置的一手逆向；也给出 2.33 起裸 syscall kill。
- [NeoZygisk Discussion #110](https://github.com/JingMatrix/NeoZygisk/discussions/110) / [Issue #102](https://github.com/JingMatrix/NeoZygisk/issues/102) — **同一款游戏**在真机 + root 上的通过/失败差异（app_zygote 的 mounts/maps），最有价值的对照。
- [AppSealing 官方：Detecting and Blocking KernelSU](https://appsealing.com/how-to-detect-and-block-kernelsu) — 厂商口径：把 KernelSU 定义为"内核级"威胁，说明其判据含内核/挂载维度。
- [ProtonDB: Limbus Company (1973530)](https://www.protondb.com/app/1973530) — 替代路线（Linux/Proton 可玩）。

**Rejected**

- [TrueSight《边狱公司 Root/越狱检测机制深度拆解》](https://tsight.io/articles/13952371) — 页面自带 "AI GENERATED INTELLIGENCE（gemini-3.1-flash-lite）"水印，无原始日志/命令，仅作"民间流传的检测清单"参照，不作证据。
- XDA "Hide root from appsealing.com" 帖 — 只到"换 Magisk Alpha/Kitsune + Shamiko 试试"的经验级，无机制；且与我们形态（容器、非 Magisk）不可迁移。
- Waydroid #935/#1060/#1280 等 root 检测 issue — 只说明"容器会被判 root"这一常识，与本仓已实测的结论重复。
- 各类 props 伪装脚本（waydroid-small-cookie-fixer 等）— 属性层已证明不是本案命中面。

---

## Next steps（真值得做的只有前两条）

1. **E1+E3（一次上机窗，≤30 min）**：先只读读 environ/mountstats（拿到"脏在哪"的事实），再打掉 `DROIDLOOM_CELL`+`LD_PRELOAD` 单变量复测。**阴性即收手**（见 §4 判据）。
2. 若阴性：把结论写回 `TASKS/next/T57.md`（"当前架构不可绕过"的完整证据链 = mounts(R1) + SELinux(R0) + adbd(H1) + hook(H2) + environ/mountstats(E3) + uname/mountstats 结构性不可改），并把 Limbus 的验收载体正式固定在 **Steam/Proton（G3）**。
3. （可选、非主线）给 `denialwm/droidloom` 提一条 issue/备注：`LD_PRELOAD` 注入到 app 进程 + `DROIDLOOM_CELL` env 会被商业 RASP 当作 hook/root 特征；建议上游把 interposer 的注入范围限制在框架进程（对项目 G2 的其他强检测 App 也通用）。**按 §7 口径，需用户批准后才外发。**

---

## §4 最小验证实验清单（含批准点）

> 全部命令都在**宿主 `ssh elden` / `ssh elden-root`** 上跑；`adb -s 10.177.0.2:5555 shell …` 只用于 cell 内**只读**取数。
> ⚠️ **E1 及之后都需要把 cell 从 `stopped` 启动（`droidloomctl start` / `systemctl --user start droidloom.service`）= 写操作，需用户批准**。当前现场：`droidloomctl status` → `Droidloom is stopped`（本轮实测）。

### E0（零成本，已可做）：dump mountstats / hosts 的"脏点"
```sh
# 需 cell 运行；只读
adb -s 10.177.0.2:5555 shell 'head -40 /proc/self/mountstats; echo ---; cat /system/etc/hosts'
ssh elden 'sudo -n head -5 /var/lib/droidloom/users/1001/data/data/data/com.ProjectMoon.LimbusCompany/.sealing_reports/*/*.hkr 2>/dev/null | tail -20'
```
- 预期读数：mountstats 里出现 `device /dev/sda17` 之类宿主设备名；hosts 为 `127.0.0.1 localhost` 两行原版。
- 判定：若 hosts 与原版一致 ⇒ 排除 #8；若 mountstats 出现 `sda17`/`loop` ⇒ 记录为"结构性脏点"（不可改）。
- 回退：无（纯读）。

### E1（★最关键，只读）：app / app_zygote 的 environ 是否带 droidloom 标记
```sh
# cell 已起；launch 后 3 s 内从宿主 root 读
adb -s 10.177.0.2:5555 shell 'droidloomctl 2>/dev/null'   # 无关，仅确认 adb 在线
droidloomctl launch com.ProjectMoon.LimbusCompany
for p in $(ssh elden-root 'pgrep -f com.ProjectMoon.LimbusCompany' ); do
  ssh elden-root "tr '\0' '\n' < /proc/$p/environ | grep -E 'DROIDLOOM_CELL|LD_PRELOAD' && echo \"  ^ pid=$p\""; done
```
- 预期读数：每个 app 进程出现 `DROIDLOOM_CELL=1` 与 `LD_PRELOAD=/system/lib64/bootstrap/libclang_rt.hwasan-aarch64-android.so`。
- 判定：**出现 = F2 的推断成立**（判据面确实存在且可改）；不出现 = 该假说当场否证，直接跳到"不可绕过"结论。
- 回退：无（纯读；launch 本身可用 `droidloomctl` 关闭，且 3 s 后进程自杀）。
- **需批准**（含一次 launch）。

### E2（只读，与 E1 同窗）：给 kprobe 补上 environ 过滤器
```sh
T=/sys/kernel/tracing
echo 'p:lim_open do_sys_openat2 fname=+0($arg2):ustring' >> $T/kprobe_events
echo 'fname ~ "/proc/self/environ" || fname ~ "/proc/self/mountstats"' > $T/events/kprobes/lim_open/filter
echo 1 > $T/events/kprobes/lim_open/enable; echo 1 > $T/tracing_on
# launch → sleep 8 → 关 tracing、cat trace、清事件、buffer 回 7（照 reports/t57-r0 脚本）
```
- 预期读数：判定线程（`Thread-3`）在 +0.10 s 与 +3.25 s 各出现一次 `openat("/proc/self/environ")`。
- 判定：命中 ⇒ 判据面确认（与 E1 互补：E1 证明"有脏内容"，E2 证明"它确实读"）。
- 回退：清空 `kprobe_events`、`buffer_size_kb=7`、`tracing_on=1`（R0 的清理串已验证）。

### E3（写操作：换 `droidloom-supervisor`，单变量）：把两个 env 从 app 侧摘掉
```sh
# 1) 停 cell；备份在役两件（照 R1 的成熟流程）
ssh elden      'systemctl --user stop droidloom.service'
ssh elden-root 'mkdir -p /root/droidloom-e3-backup && cp -a /usr/bin/droidloomd /usr/bin/droidloom-supervisor /root/droidloom-e3-backup/ && sha256sum /root/droidloom-e3-backup/*'
# 2) 源码改动（build/droidloom-54-src/runtime/droidloom-supervisor/src/development.rs）
#    (a) :1016 删除 .env(DROIDLOOM_CELL_MARKER_ENV,"1")  → 改为放进 zygote 的 rc: `setenv DROIDLOOM_CELL 1`
#        （或先在 init 的 rc 里 `setenv DROIDLOOM_CELL ""` 试验；binder-compat 只在 ==nullptr 时走老路，需注意）
#    (b) :1023 删除 .env("LD_PRELOAD", …)（interposer 已 bind 到 /vendor/lib64/libdroidloom_selinux_compat.so，
#        需要它的框架进程可在各自 rc 里 setenv LD_PRELOAD）
# 3) 编译（build-slot + trixie arm64 sysroot，同 reports/t57-r1 §1.1）
build-slot take y700-elden:t57e3 --jobs 6
cd build/droidloom-54-src && cargo build --release --locked --target aarch64-unknown-linux-gnu -p droidloom-supervisor -j6
build-slot drop <id>
# 4) ⚠️ 必须同时换 /usr/bin/droidloom-supervisor（cell 入口真身，PITFALLS #798；只换 droidloomd 静默不生效）
ssh elden-root 'install -m755 /tmp/droidloom-supervisor-e3 /usr/bin/droidloom-supervisor && systemctl restart droidloomd.service'
ssh elden 'systemctl --user start droidloom.service && sleep 25 && droidloomctl status'
# 5) 判据
adb -s 10.177.0.2:5555 logcat -c
droidloomctl launch com.ProjectMoon.LimbusCompany ; sleep 12 ; sleep 50
adb -s 10.177.0.2:5555 logcat -d | grep -c 'E AppSealing: Kill Process'      # 期望 0
adb -s 10.177.0.2:5555 shell pidof com.ProjectMoon.LimbusCompany              # 期望非空且 >60 s 仍活
tr '|*|' '\n' < <最新>.hkr | grep -E 'Root_Detection|ErrCode'                  # 期望 Root_Detection 空
```
- **阳性判据**：`Kill Process` = 0 ∧ 存活 >60 s ∧ 新 `.hkr` 无 `Root_Detection`（三条全中）。
- **阴性判据**：仍 `[20059]` + `Root_Detection=1` ⇒ 该面排除。
- **回退**：`install` 回 `/root/droidloom-e3-backup/*`、`systemctl restart droidloomd.service`、起 cell、复核 `droidloomctl status=Android is ready` 与 `grep -c droidloom /proc/self/mounts = 92`（R1 的回滚串可照抄）。
- **需用户批准**：换件 + 重启 cell（stop/start 会中断当前 cell 内的任何工作）。

### E4（只在 E3 阳性时做，阴性对照，防"其实是别的东西"）
- 4a：**只**去掉 `DROIDLOOM_CELL`，保留 `LD_PRELOAD` → 若仍被杀，说明 `LD_PRELOAD` 是主因。
- 4b：**只**去掉 `LD_PRELOAD`，保留 `DROIDLOOM_CELL`。
- 4c（反向阴性对照，用来证明"实验装置本身不会让 AppSealing 放行"）：只删一条无关 env（如 `ASEC_MOUNTPOINT`），应**仍然**被杀。
- 判据同上；每步之间必须回滚到基线再改下一项（避免叠加）。

### E5（阳性之后的工程化，非本轮）
- 把 interposer 的注入范围收到框架进程（zygote/system_server/netd 等），并用 **QEMU 对照**先验（`scripts/qemu-full-chain-smoke.sh`）避免"起不来要上机才发现"。
- 若 E3/E4 全阴性：**停止**，不做 C（自研 MagiskHide）与 I（patch 保护壳）。

---

## §5 若结论是「当前 droidloom 架构下不可绕过」——证据链与替代路线

**证据链（全部本仓实测，按面的强弱排）**

| 面 | 判否证? | 证据（文件:行/节） |
|---|---|---|
| adbd / USB 调试 | ❌ 已否证 | `archive/20261219-reports-old/limbus-logo-exit-20261129.md` §3 H1 |
| 调试器 / hook / maps 里的注入库 | ❌ 已否证（`TracerPid=0`、无 frida/xposed/gdbserver） | 同上 §2.4 |
| su / magisk / `/data/adb` | ❌ 已否证（faccessat 全 ENOENT；删 `/data/adb` 仍杀） | `archive/20261219-reports-old/limbus-appsealing-20261129.md` §9 |
| SELinux `Disabled` | ❌ 已否证（0 命中；且本栈 enforce 不可达） | `archive/20261219-reports-old/t57-r0-selinux-refuted-20261130.md` §0/§2；`archive/20261219-reports-old/limbus-selinux-enforcing-20261129.md` §2 |
| mounts 文本（品牌串 / 11 条 mask） | ❌ 已否证（92→31 行仍杀，kill 计数逐项相同） | `archive/20261219-reports-old/t57-r1-mounts-20261130.md` §0/§1.4 |
| 模拟器 / 产品名 | ❌ 已否证（`Emulator_*` 42 次全空，14/14 `.hkr`） | `archive/20261219-reports-old/limbus-logo-exit-20261129.md` §2.2 |
| **environ（`LD_PRELOAD`/`DROIDLOOM_CELL`）** | ⏳ **未测**（本文 F2 新增，唯一便宜可改项） | `development.rs:1016,1023` vs 探针过滤器缺项 `archive/20261219-reports-old/t57-r0-selinux-refuted-20261130.md:30-32` |
| **mountstats 内容（`/dev/sda17`）** | ⏳ 未测且**不可伪造** | `archive/20261219-reports-old/t57-r1-mounts-20261130.md` §1.4/§2.6 |
| **内核身份（`uname` = `7.3.6-debug-vk189-suspend`）** | ❌ 结构不可改（共享宿主内核；per-cell 无 kernel） | `.hkr` `KERNEL_VER`；`archive/20261219-reports-old/limbus-selinux-enforcing-20261129.md` §2.2（同一事实的旁证） |

⇒ 若 E3/E4 阴性，则"能改的都改了、剩下三项（mountstats 设备名 / 内核身份 / 无 selinuxfs）都是**共享宿主内核容器**的定义性特征"。这与 droidloom 上游威胁模型的口径一致（不承诺 attestation / PI，`archive/20261219-reports-old/limbus-appsealing-20261126.md` §2.2 引 threat-model-v2）。**结论 = 在当前 droidloom 架构下不可绕过（高置信），唯一原理性出路是 per-cell 真内核（Gunyah VM + GKI），属拓展线且性价比极低。**

**替代路线（按推荐度）**

1. **Steam PC 版（首选，已在跑）**：`~/limbus-auto` + `limbus-switch` 已在使用（`archive/20261219-reports-old/limbus-appsealing-20261126.md:269`）；ProtonDB 判 playable（<https://www.protondb.com/app/1973530>）；进度用游戏内 **Merge Code** 从 mobile 迁到 Steam。安卓侧不再投入。
2. **第二台真机安卓 + 串流**：真机（非 root）跑安卓版，画面/输入串到本机（scrcpy over USB/Wi-Fi，或 Sunshine+Moonlight 低延迟）。成本 = 一台机器；**零对抗**。
3. **Waydroid（冷备）**：与 droidloom 同机同内核 ⇒ 同样无 selinuxfs、同样 userdebug/test-keys 画像，社区先例显示同类 RASP 判 root（`archive/20261219-reports-old/limbus-appsealing-20261126.md` §3.3）。作"换实现再测一次"的备选，**不预期能过**。
4. **云游戏**：Limbus 无官方云版（第三方云机=同样跑 AppSealing 的容器/虚拟机，会命中同一判据）⇒ **不可行**。

---

## 验收自评

- 只读性：本轮对设备仅 `ssh elden` 只读查询（`hostname/uptime/droidloomctl status/ps`），未启动 cell、未 launch、未改任何文件；现场 `Droidloom is stopped` 已记录。
- 未执行任何写操作、未下载/运行破解工具、未外发任何内容。
