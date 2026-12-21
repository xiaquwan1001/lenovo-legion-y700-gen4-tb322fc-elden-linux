# LIMBUS-ROOTCAP：用「带 root 的安卓环境」捕获 limbus 反作弊探测点位（r108 lane C，2026-12-15）

> 性质：**主机侧只读研究 + 方案设计**（本 lane **零设备动作**：未 ssh / 未 adb / 未 fastboot / 未 qdl / 未 launch / 未重启 / 未改任何镜像或设备文件）。
> 写面 = 本报告 + `out/limbus-rootcap/**` + `reports/artifacts/limbus-rootcap/**` + `reports/artifacts/r108/LIMBUS-ROOTCAP/receipt.md`；**不写** `TASKS/**`、`versions/**`、`patches/**`，不 git commit。
> 证据分级：**[实测-本轮]**（主机侧本轮命令输出，见 `reports/artifacts/limbus-rootcap/host-checks.log`、`out/limbus-rootcap/**`）/ **[既有实证]**（复用本仓已判词，不重推）/ **[源码]**（本仓或上游代码）/ **[外证-一手]**（本轮抓取的第三方公开原文）/ **[外证-二手]**（转引）/ **[推断]**（外推，未取证）。
> 上位边界：`.pi/plans/2026-12-15-r108.md` lane C 行；已有结论不重推：`TASKS/next/T57.md`、`reports/limbus-cant-run-20261215.md`、`reports/limbus-intel-r96-20261213.md`、`reports/limbus-appsealing-static-r49-20261208.md`、`gaming/archive/2026-12-21-decisions/limbus-verdict-r69-20261209.md`。
> **2026-12-15 用户裁定（H56 根除，已改）**：原文按 SN/物理机区分 U1/U2 与把 U1 物理接线当人项的口径作废并已根除——设备等价，不按 SN/物理区分；不存在单独的 U1 物理机可接；当前在役本机 = `HA2EXB0E`（Linux b 槽、a 槽 stock 259 未 root）；带 root 安卓环境只能来自本机 a 槽 + `out/android-root-20261119` KSU 套件（从未上机，改槽/刷写需 device-lock 与回滚）。

---

## 0. 结论（先看 6 行）

1. **带 root 的安卓环境只能来自本机自身**：不存在单独的 U1 物理机可接（H56 把 U1 接线当人项是幻觉，已作废；设备等价，不按 SN/物理区分）。当前在役本机 = `HA2EXB0E`（Linux b 槽 mainline；a 槽 stock 259 Android 16 **未 root**）。唯一路径 = **本机 a 槽 + `out/android-root-20261119/` 的 KSU 套件**（KSU LKM + vbmeta，一套 8/8 校验过的自建件，**从未上机**；切槽/刷写需父/用户批准 + 物理按键/EDL + device-lock + 回滚，且切 a 槽会让 Linux b 不可用）[实测-本轮 sha 8/8 OK；既有实证 MANIFEST §5]。droidloom cell 无 su 不可用；vivo `10AF5J0FHQ0039G` 与 P40 `MDX5T20730009849` 禁写（非本机）。
2. **droidloom cell 不能当 root 环境**（T57 已证无 su：`compat/no-su → /system/xbin`、release 44 起覆盖；Android uid 0 = 宿主 root 但不给 app）；vivo `10AF5J0FHQ0039G` 与 P40 `MDX5T20730009849` **禁写**（非本机）。
3. **方法学 ≥7 种，主力两条**：内核侧**非侵入**（M1 ftrace kprobe 抓读取集 + M2 uprobe 抓属性 API，复用 T57 r24/r28 方法学）与**内存 dump**（M4 `process_vm_readv`/`/proc/<pid>/mem`，**不用 ptrace**，因此不把 `TracerPid` 变 1，也绕开 Frida task 名检测）；`LD_PRELOAD`/Zygisk/Frida（M5）、外部 ptrace/seccomp（M6）**会自曝**，不作主手段；**`.sealing_reports` 全枚举（M7）零写最高性价比**。
4. **核心矛盾的解法 = 先建立「跑得动」的阴性对照，再做单变量注入**：干净 stock Android（无 root 或 root 隐藏后**能过**）给出基线；之后**每次只注入一种 droidloom 痕迹**（props / mounts / sysfs·mountstats / 包名 / environ / 模块），看 `.hkr` 或详细报告是否从 0 翻 1。**先验风险**：同一款游戏在真机 Magisk+enforce denylist 可过，但**在 KernelSU 下被检出**（NeoZygisk #110，[外证-一手]）⇒ 本机 a 槽 root 目标的 pass-baseline **必须实测、不能假设**；若不通过，本机 a 槽 stock 259 未 root 版可作纯环境对照（R7）。
5. **判定瞬间的抓法**：判定在 launch 后 **47–132 ms**（`hackingDetectedTimeFromLaunch`），但进程实际死于 **+3.1–3.9 s** 的 `signal(14)+alarm` 看门狗 ⇒ 时间窗很宽：**trace 用环形缓冲回看前 ~0.1 s**，**内存 dump 在 +0.2…+2.8 s 做**即可（非 ptrace）。解密字符串（属性键名/su 黑名单/sealed dex）从内存拿，与静态 r49「明文只有 ~17 条」自洽。
6. **修补分三档，只有第一档在项目边界内**：**环境修**（droidloom supervisor/rc/app_properties/cell 模板，单变量、可逐字节回滚）＝ 可做；**镜像修**（重编 image 改 identity/libbinder/SELinux/包名）＝ 超 2026-11-28 裁决，须用户重新裁定；**APK/载荷修**（解 AppSealing 载荷、hook `alarm`/`kill`、改 smali）＝ **越界、不做**（r100 §F-I；且不是 droidloom 的修补）。可验证判据统一为 `Root_Detection=0` ∧ `Kill Process=0` ∧ 存活 >60 s ∧ 阴性对照仍 kill。

---

## 1. 环境清点（`out/limbus-rootcap/env-inventory.tsv`）

| ID | 环境 | 现态 | root 状态 | 上线/可用前置 | 风险 | 回滚 | 需人 | 判 |
|---|---|---|---|---|---|---|---|---|
| **本机 a 槽 root 安卓目标** | TB322FC（设备等价；当前在役本机 `HA2EXB0E`，不按 SN/物理区分） | 当前本机在 **Linux b 槽**；a 槽 stock 259 Android 16（未 root；r110 两发启动 a 槽失败回落 b；a 槽 super 内容 stock/v1/v3 记载不一） | **未 root**；根套件在主机：`out/android-root-20261119/init_boot_ksu.img`（8 388 608 B，`e30ce75d…`，KSU-Next v3.4.2 LKM）+ `vbmeta_a_root.img`（65 536 B，`5d93ba43…`，AOSP testkey `2597c218`、Flags=1、Rollback 0）+ `revert/*` 3 件；**本轮 `sha256sum -c SHA256SUMS` = 8/8 OK**；MANIFEST §5：**一件都没上机**，成功判据（`ro.boot.veritymode=disabled` + KSU Manager「工作中」）未取得 | **不存在单独 U1 可接**；只能从本机自身建立：a 槽 + 上述 KSU 套件（物理 fastboot/EDL：`scripts/android-ksu-flash.sh --backup-only --apply` 先备份，`current-slot` 必须 = a、`unlocked=yes`、`product=TB322FC`，`slot-attr.py show` 看 `boot_a` byte6 是否含 0x80（UNBOOTABLE，PITFALLS #672）；切 a 槽后 Linux b 不可用，回 Linux 走 `RUNBOOK-BRINGUP/LINUX-STATE-REPRO.md` §3 S3a（**需 C1 放行**）；device-lock + 回滚） | **中-高**：动 init_boot_a/vbmeta_a（`boot_a`/`super`/`abl` 不碰）；AVB 自签；切槽/UNBOOTABLE 风险；a 槽 super 内容到底 stock/v1/v3 三处记载不一致（§6）；未知：limbus 从未在真机 root 上跑过；外证 NeoZygisk #110 说 KernelSU 被检出 ⇒ root 隐藏未必能过 | 主机侧已有回退 dry-run：`out/android-root-20261119/flash-dryrun-revert-20261119.txt`（`revert/init_boot_a_259stock.img` + `revert/vbmeta_a_259stock.img`；另一把 `vbmeta_a_flags1_selfsigned_20261118.img`）；写前 EDL 只读备份 | **YES**：物理进 bootloader/EDL、按电源键 + 父/用户批准切槽/刷写（无额外接线人项） | **唯一候选**（来自本机自身；设备等价，不按 SN 物理区分） |
| **本机 a 槽 stock 259（未 root 对照）** | TB322FC（设备等价；当前在役本机 `HA2EXB0E`） | 当前在 Linux b 槽；a 槽 stock 259 Android 16 未 root（r110 两发启动失败回落 b；a 槽 super 内容 stock/v1/v3 记载不一；`DEVICE/README.md` §2.2 记 stock 259 Android 16 / Widevine L1） | **未 root**（纯对照） | 物理切 a 槽启动 stock Android、device-lock；Linux b 不可用直至切回 | **中**：切槽/UNBOOTABLE 风险；a 槽启动现失败回落 | 切回 b 槽（需 C1 放行/重建路径） | **YES**：物理进 bootloader/EDL + 电源键 + 放行 | **纯 stock 阴性对照**（R7；仅在 root 目标不能建立基线时用） |
| **droidloom cell** | 平板 Linux 上 u1001 cell | 在役可 `Android is ready` | **不可 root**：无 su（cell-template override #50 `compat/no-su → /system/xbin`；上游 release 44 起每 cell 空目录覆盖 `/system/xbin`，issue #33；`archive/20261219-reports-old/limbus-appsealing-20261126.md:91`）；Android uid 0 = 宿主 root 但 app 跑 uid 10273 拿不到（同文 `:92`，issue #19） | — | 极高：加 su 本身就是被测的 root 面，且 T57 已证「无 su + 全阴性面仍 `Root_Detection=1`」 | — | — | **不可作捕获环境**；它是**修补目标** |
| vivo V2454A | `10AF5J0FHQ0039G` | 13:1x 在主机 adb 列表 | 未知/非本机 | **禁写**（r108 §0；AGENTS.md 设备现态判据） | — | — | — | **FORBIDDEN** |
| P40 Pro | `MDX5T20730009849` | 13:1x 在主机 adb 列表 | 未知/他人机 | **禁写**（r108 §0；TASKS/next/T57.md adb 口径） | — | — | — | **FORBIDDEN** |

**现实一句话**：不存在单独的 U1 物理机可接；设备等价、不按 SN 物理区分；带 root 安卓目标的唯一路径 = **本机 a 槽 + `out/android-root-20261119` KSU 套件**（代价 = 切槽 + 刷写 + 槽位/启动风险，套件从未上机，且 a 槽启动现失败回落）；**droidloom cell 无 root 可用**；**vivo/P40 禁写**。

---

## 2. 方法学对比（≥7 种；`out/limbus-rootcap/methods-matrix.tsv`）

| # | 手段 | 能拿到什么点位 | 判据 / 读数 | 自曝（TracerPid/检测面） | 能否用于 droidloom 修补 | 前置/成本 |
|---|---|---|---|---|---|---|
| **M1** | 内核 ftrace **kprobe**（复用 T57 r24/r28：`do_sys_openat2`、`vfs_statx`、`do_faccessat`、`sys_enter_*`、`sched_process_fork`） | 判定进程族的完整**文件读取集**（每条 open/stat/access 的路径 + 时间戳 + tid）；定位到哪一代（launch +~0.1 s 与 SIGALRM 重跑 +~3.2 s）；in-window/out-of-window 通道计数 | 事件总数/路径直方图/in-window 切片；阴性对照（无关进程同 filter 命中 0，复用 r24 `phoc` 对照） | **低**：纯内核侧，不改 app 状态；用完清 `kprobe_events` + `tracing_on=0`（`TRACE_CLEANED`） | **能**：T57 已用，直接给文件面候选；是 R3 主手段 | 30–45 min/轮；stock Android root（su）读写 `/sys/kernel/tracing`；**环形缓冲要小**（r24 run5 大缓冲致设备硬复位，`PITFALLS #843`） |
| **M2** | 内核 ftrace **uprobe**（bionic 属性 API：`__system_property_find/get/read_callback/foreach`） | 判定线程实际读的**属性键 + 值**；是否全表枚举（foreach，T57 r28 `foreach=0`） | uprobe 命中的键/值表；与 T57 droidloom 读取集（fingerprint×2 / build.product×2 / incremental / bootimage.build.fingerprint 等，6 ro + 7 非 ro）做 diff | **低**：内核侧；无 TracerPid；用完清 `uprobe_events` | **能**：给属性面基线；T57 r19/r20/r22/r28/r30 已把 droidloom 可写键全阴性，stock 基线用于比对 | 20–30 min；root；**bionic 符号偏移按该 Android build 重算**（`readelf -sW /apex/com.android.runtime/lib64/bionic/libc.so`），**不要**套用 droidloom 的 `0x9e230/0x9e290` |
| **M3** | **eBPF**（kprobe/tracepoint，bpftrace/libbpf） | 同 M1/M2 + 栈回溯、cgroup/pidns 过滤、按 app uid 精准过滤、低开销 | 程序加载成功 + 事件计数 + 读取集 | **低**：内核侧；无 TracerPid；需 root 与内核 BPF/BTF | **能**（M1/M2 的增强版；不必须） | 20–40 min；**前置未验证**：stock/SUSFS 内核是否开 `CONFIG_BPF_SYSCALL` / `CONFIG_DEBUG_INFO_BTF`（本轮主机看不了） |
| **M4** | **进程内存 dump**：`process_vm_readv` / `/proc/<pid>/mem`（非 ptrace）；`gcore`/coredump 仅作退路 | **解密后字符串**：属性键名、su/magisk 路径黑名单、解析格式串、`assets/AppSealing/*` 在内存里解出的明文 dex/载荷、`environ` 原文、maps 全文 | 内存 strings 与静态面 diff（r49：`libcovault-appsec.so` `.rodata` 明文只剩 ~17 条，键名全运行时解密）；是否出现键名/su 路径/sealed dex 明文 | **低-中**：`process_vm_readv` / `/proc/pid/mem` **不改** 目标 `/proc/pid/status` 的 `TracerPid`（[外证-一手] E5：AppSealing 不检测 `proc_vm_readv/writev`）；**高** 若用 ptrace/gcore（`TracerPid=1`，→ 命中 Debugger Detection E3；且判定后 attach 可能在 +3.25 s 触发第二代） | **能**：直接给「判定用了哪些字符串/键」；同一手法在 droidloom cell 上也可由宿主 root 做（同一 3–4 s 窗口） | 30 min；窗口 **+0.2…+2.8 s**（判定在 +47–132 ms，死于 ~+3.1–3.9 s）；只 copy out，不 ptrace |
| **M5** | **LD_PRELOAD / Zygisk / Frida / LSPosed** hook | 拦截 libc/bionic 调用参数与返回值；可 dump 解密后的缓冲区；可实时改返回值 | hook 日志；但结论被 hook 自身混淆 | **高**：Frida 任务名在 `/proc/self/task/<tid>/status` 被查（E4）；`LD_PRELOAD` 进 `/proc/self/environ` + maps（E2 明说看 environ）；注入库进 maps；Zygisk/LSPosed 改 zygote/maps ⇒ 这本身是 root/hook 面 | **不能**用于 droidloom（droidloom 无 Zygisk/Magisk 注入层）；仅可作「pass-baseline 建立后」的确认性取证；**不作主手段** | 30–60 min + 模块配置；在 root 安卓目标上会把「干净基线」污染成「hook 环境」 |
| **M6** | **外部 ptrace / seccomp** | 截获 syscall 与参数、改返回值；seccomp 可 trap 指定 syscall | ptrace trace；seccomp 日志 | **高**：ptrace 使 `/proc/pid/status` 的 `TracerPid≠0`（AppSealing Debugger Detection 就查这一项，E3）；seccomp 只能进程自己装或经 ptrace 装 ⇒ 同自曝；app 还自己 ptrace 自己的 fork 子进程（r24） | **不能**：自曝混淆的捕获手段；记录为「不可用」 | 不推荐 |
| **M7** | **`/proc` 与 `.sealing_reports` 全枚举**（只读） | 报告目录**全部文件**（`.hkr/.ro/.str/.so.hkr/requestExit.ext`；[外证-一手] E1 还有明文主报告 `<pkg>` 的可能）；`mounts` / `mountstats` 内容；`/proc/modules`+`kallsyms`+`/sys/module`；已装包清单；`maps`、`environ`、`TracerPid` | `ls -laR` + sha256 + 文件内容；**有没有点名检测项的明文报告**；包名/内核串是否命中 | **零**（纯读）；**不要写/删 `.sealing_reports` 里的文件**：r24 实测 app 自己对它 `inotify_init1/add_watch`（mask 0xfff）；只 copy out | **能**：性价比最高；直接查 U1–U6 候选（U2 包名、U4 内核模块、U5 mountstats 内容、U3 environ 取样） | 5–20 min；零写；本机 a 槽 root 目标的 root shell 与 droidloom cell（Lane D）都能做 |

**协议要点（M1+M2+M4+M7 组合，stock Android root 上）**：

1. **前置**：`su -c id` = uid 0；确认 `/sys/kernel/tracing` 可挂/可写（stock GKI 可能把 tracefs 放 `/sys/kernel/tracing`；droidloom 路径同）；`sched_setaffinity`/`taskset` 不必；**环形缓冲 ≤ 2–4 MiB**（PITFALLS #843）。
2. **启动前**：写 `kprobe_events`（`p:op do_sys_openat2 path=+0(%si):string` 等，按该内核实际 ABI 确认寄存器；r24/r28 的探针定义可直接抄，stock 6.6 GKI 同一 syscall 名）；写 `uprobe_events`（先 `readelf` 取 bionic 偏移）；`tracing_on=1`；同步记录 `date +%s.%N` 与 `/proc/uptime` 作对齐锚。
3. **launch**：`monkey -p com.ProjectMoon.LimbusCompany -c android.intent.category.LAUNCHER 1` 或 `am start`；循环 `pidof com.ProjectMoon.LimbusCompany` 抓到主进程 pid；在 **+0.2…+2.8 s** 内做：`cat /proc/<pid>/status`（TracerPid）、`/proc/<pid>/environ`、`/proc/<pid>/maps`、`/proc/<pid>/mounts`、`/proc/<pid>/mountstats`，并用 `process_vm_readv`/`/proc/<pid>/mem` 读 `libcovault-appsec.so` 与匿名 rw 区（sealed dex）到 `/data/local/tmp/` 或直接经 adb 管道回主机。
4. **判后**：`tracing_on=0`；读 `trace` 到主机；清 `uprobe_events`/`kprobe_events`；拷贝 `.sealing_reports` 全目录（只读）；等完整 `.hkr` 落盘（方法学：**完整 `.hkr` 延迟 ~60 s**，窗内只有 164 B `.so.hkr`，r36 方法学）。
5. **分析**：按 pid/tid 家族切 in-window（launch…+200 ms）与 out-of-window；对 M7 的文件做「是否存在明文检测项」判词；对内存 strings 做关键词表（`ro.*` 键名、`su`/`magisk`/`kernelsu`/`apatch`/`mountstats`/`environ`/`hosts`/`frida`/`droidloom`/`Root_Detection`）扫描。

---

## 3. 核心问题

### 3.1 「root Android 上 limbus 同样被判 root」⇒ 阴性对照 + 单变量注入怎么设计

**问题拆成两层，不能混**：① **环境本身**（真机 stock Android）不是 droidloom，用于测「AppSealing 在这台机器上到底判不判」；② **定位变量**（droidloom 的某个痕迹）要逐条注入看它是否单独足以把 0 翻 1。

**三层基线（全部用同一份 APK `versionName 1.118.0` 与同一观测口径：logcat `E AppSealing: Kill Process`、`.sealing_reports` 新件、存活秒）**：

- **B0 纯环境阴性对照（无 root、无 instrumentation）**：本机 a 槽 stock 259（未 root，`DEVICE/README.md` §2.2）或另一台未 root 原厂机。判据 = 启动后无 `Kill Process`、存活 >60 s、`.hkr` 无 `Root_Detection=1`。它回答「这台机器/这个 APK 本身在 stock 环境是不是能跑」；**不能**同时抓读取集。若 B0 也杀 ⇒ 问题不在 droidloom 痕迹，先停下来查 APK/网络/账号。
- **B1 带 root 的阴性对照（instrumented clean baseline）**：本机 a 槽 root 目标（stock 259 + `out/android-root-20261119` KSU/SUSFS 套件，R8 建立；root 隐藏栈按 R1 现查配置）。**先实测**：装 limbus → launch → 看是否过。**外证一手提示它未必过**（NeoZygisk #110：同游戏在 KernelSU 下被检出；在 Magisk + enforce denylist 下可过）⇒ 若 B1 被杀，先在**不引入任何 droidloom 变量**的前提下调 root 隐藏（SUSFS 规则 / 隐藏管理器包 / 关 USB 调试 / 需要时换 Magisk+Shamiko 或 ReZygisk 组合），直到得到「根因是 root-hiding 而不是 droidloom」的 pass-baseline。**B1 不过，单变量注入没有意义**（0 翻 1 的前提是基线是 0）。
- **B2 单变量注入**：在 B1 上，每次只加**一个** droidloom 痕迹，跑一次 launch，读 `.hkr`/logcat/存活；撤销后回 B1 复跑确认 0。**单一变量清单（对应 droidloom 实际痕迹）**：

| 变量族 | droidloom 现值（T57 证据） | root 安卓目标（本机 a 槽）上的单变量注入手法 | 期望/判词 |
|---|---|---|---|
| **props** | `ro.product.name=aosp_cf_arm64_only_phone`、`ro.build.flavor=…-user`、fingerprint 含 `aosp_cf`、`ro.product.device=droidloom`、`ro.build.version.incremental=15885347`、`ro.bootimage.build.fingerprint` 空 | `resetprop` **单键**（Magisk 工具；ReSukiSU 也可用 `resetprop` 类工具）——每键一轮 | T57 在 droidloom 上六键全阴性 ⇒ 这里可作**方法灵敏度对照**：若注入后不翻 1，说明该键不在判据（与 T57 一致）；翻 1 则说明是 stock 与 droidloom 的差异条件让同键生效 |
| **mounts** | 92 行 `droidloom` 字样 / 327 行；A/B/C/D/E 五类 bind；`/system/xbin` 被覆盖成只剩 README；`/dev/sda17` 设备名；sysfs 源字段 | **单条** `mount --bind`：a) 源路径含 `droidloom` 的一条 bind；b) `/system/xbin/README` 覆盖 `/system/xbin/su`；c) 一条带宿主设备名（`/dev/...`）的挂载；**逐个**做 | R1（droidloom 上洗文本 92→31 仍杀）已说「文本匹配」大概率阴性；但**「换干净 ns」vs「洗字符串」**不同（NeoZygisk 帖是换干净 ns）⇒ 注入测的是「单条可疑 bind 是否足以翻 1」 |
| **sysfs / mountstats** | 61 条 sysfs 桥（`s_id` 品牌串）、`/proc/self/mountstats` 内容（T57 从未改过内容，U5 未测） | 单处 `mount -t sysfs` 或 bind 让 `mountstats` 行出现品牌/异常 source；**与 mounts 文本分离**（改 stats 不改 `mounts` 文本） | 首次把 U5 从「未测」变「已判」 |
| **包名** | cell 里 `DroidloomFrameworkDisplayOverlay.apk`（PascalCase，r23 漏检教训 `PITFALLS #840`）；AppSealing 已知黑名单（MT Manager、Lucky Patcher 等，外证 E6） | `adb install` **单个**占位包：a) 一个 `com.droidloom.*` 包；b) `bin.mt.plus`；c) Lucky Patcher；每包一轮，装完卸载 | 建**阳性对照**（黑名单包应翻 1 ⇒ 证明方法有牙）；同时回答包名面（r96 取证编号 U2） |
| **environ** | droidloom init 注入 `DROIDLOOM_CELL=1`、`LD_PRELOAD=/system/lib64/bootstrap/libclang_rt.hwasan-aarch64-android.so`（`development.rs:1016/1023`，r100 发现；T57 从未测） | 真机只能经 **Zygisk/LD_PRELOAD 包装**注入（自曝面高，M5）；替代 = 只读对照 `/proc/<pid>/environ` 的 stock 原文（M7） | 若只能用 hook 注入，结论须标「hook 自曝混淆」；**优先级低**，先做只读对照 |
| **模块 / 内核** | 宿主内核 7.x 模块列表、`/proc/modules`、`kallsyms`（U4 从未看内容）；本机 a 槽 6.6.118 GKI+root 栈模块列表不同 | 只读比对两边的 `/proc/modules`、`/sys/module`、`/proc/kallsyms` 品牌串（**不注入**，注入模块 = 又加 root 面） | 回答「是否靠内核模块名/可见性判 root」 |
| **库内容** | `libbinder.so` 里 `DROIDLOOM_CELL`、`u:r:droidloom_unconfined:s0`（r23 等长中性化 → cell 起不来） | stock Android 上不改 libbinder（SELinux enforcing + 系统签名）；**只做只读基线**（`strings libbinder.so` 对照） | 这一族**不建议注入**；若真被指名，只能走镜像修（超裁决） |

**为什么这个设计能定位**：场景是「droidloom 上必杀（Root_Detection=1），stock 上可过（0）」。在 stock 上**只注入一个** droidloom 变量 ⇒ 若 0→1，则该变量是**充分触发项**；若所有单变量都不翻 1，但组合翻 1，则说明是**合取判据**（需要做两两组合，按 O(n²) 排）；若连 droidloom 全部痕迹都注入仍 0，则触发器不在这些面（回到「容器形态/共享内核」类结构假设，如 unshare ns 血缘、内核版本数值段等）。**同时**，每次注入时用 M1/M2 看判定线程读取集是否变化——若读取集不变却翻 1，说明是新分支/值比较；若读取集里多了被注入的那一项，则点名了它。

### 3.2 如何抓「判定瞬间」（判定前 ~0.1 s 的读取集 / 解密字符串）

- **时间线已知（T57/r22/r36）**：launch 后 47–132 ms 写 `hackingDetectedTimeFromLaunch`（判定完成）；判定线程从 **+~0.10 s** 起读；+~3.13 s 到 +3.9 s `signal(14,SIG_DFL)+alarm` 杀进程；完整 `.hkr` 落盘延迟 ~60 s。
  ⇒ **不需要**在 0.1 s 内做慢操作：**读取集用 trace 环形缓冲回看**（判定前 ~0.1 s 的 syscall/uprobe 全在缓冲里）；**内存 dump 放在 +0.2…+2.8 s 的活窗**（进程还活着，且未到 SIGALRM；用 non-ptrace 读法）。
- **读取集**：M1（文件面）+ M2（属性面）双探针同时挂；按 `pid/tid` 家族切 in-window（launch…+200 ms）；对每条事件记 `path`/`key`、返回值（如 kretprobe 拿返回值；uprobe 的 `key=+0(%x0):string`）；**与 T57 已有 droidloom 读取集并排**（mounts×6、mountstats×4、su 六连、maps、6 个 ro 属性 + 7 个非 ro 键）。
- **解密字符串**：M4 在 +0.2–2.8 s 读
  - `libcovault-appsec.so` 的 rw/anon 映射、`base.apk` 映射、匿名/`memfd` 映射（sealed dex 解密后在 `InMemoryDexClassLoader` 内存里；[外证-一手] E7「dump from memory」）；
  - 读出后主机侧 `strings -a -n 4` + 关键词表（属性键名如 `ro.`、`su`/`magisk`/`kernelsu`/`apatch`、`mountstats`、`environ`、`hosts`、`frida`、`droidloom`、`Root_Detection`、`20059`、`sealing`），与静态 r49 明文（`/proc/self/maps`、`/system/build.prop`、`ptrace`、sealed 自校验）diff；
  - **自曝控制**：不 ptrace（保 `TracerPid=0`）；不 attach 在判定前；不改 `.sealing_reports`（inotify watch）。
- **判定后取证**：`.sealing_reports` 全目录（M7）只读拷贝（含 `<pkg>` 裸文件若存在）——若 2.35.1.0 也有明文详细报告（E1），这一步**直接给答案**，不必做内存 dump。

### 3.3 拿到点位后怎么修补（环境修 / 镜像修 / APK 或载荷修）

| 档 | 要改什么 | 边界 | 判据（可验证） | 回滚 | 判 |
|---|---|---|---|---|---|
| **A 环境修**（droidloom 侧） | supervisor/rc/app_properties/cell 模板：如给 app/zygote 去掉品牌 env、`LD_PRELOAD` 注入范围收窄到框架进程、去品牌 bind 源、改 overlay 包名等——**只改被判 1 的那一个点** | **在项目边界内**（改 droidloom，不改 APK；T57 r22/r29 已有在役件可复现配方 `scripts/droidloom-supervisor-repro.sh` 与单变量流程） | **三判据**：`Root_Detection=0` ∧ `Kill Process`=0 ∧ 存活 >60 s；**且**阴性对照复跑仍 kill（证明判据没被吞）；**前置门** `resolve-activity com.ProjectMoon.LimbusCompany/.LimbusCompanyActivity` 可解析（六键同改曾打断 PM，T57）；在 root 安卓目标上注入验证则要求「注入翻 1 / 撤销回 0」 | 逐字节回滚（在役 `droidloom-supervisor` sha `0f175d5c…` 等）+ 阴性对照 | **可做**（若 R4/R5 找到点；T57 的「推翻条件」之一由父会话裁定） |
| **B 镜像修**（droidloom image 重编） | 改 droidloom-supervisor/identity 生成方式、`libbinder.so` 里的 `DROIDLOOM_CELL`/SELinux 串、SELinux policy（需宿主内核加 `CONFIG_SECURITY_SELINUX`，当前结构不可达）、镜像内包名/属性 | **超 2026-11-28 用户裁决**（r69 R-a 不做；r23 libbinder 等长替换已证「cell 起不来」，重编超本轮裁决）；T57 已记「不立项 spawn-watch hook」 | 同上三判据 + `resolve-activity` | 需重编镜像 + 换件回滚；风险高 | **不做**（除非用户重新裁定；且需先有 R4/R5 点位证明命中） |
| **C APK / 载荷修** | 解 `assets/AppSealing/*` 密文载荷（内存 dump 后可取）、改 sealed dex / `libcovault-appsec.so`、hook/smali 改 `showAlertDialog`/`killMyProcess`、Dobby hook `alarm`/`kill`、Xposed/LSPosed（[外证-一手] E8）、NOP `__NR_kill`/`__NR_exit` 或 `signal+alarm` | **越界、不做**：r100 §F-I「patch/hook AppSealing（Dobby/Xposed/改 smali）— 反篡改对抗 — 越界，不做」；且 AppSealing 有自完整性（sealed dex/so 哈希）、改 APK 违反 G2「取证判定」口径、不是 droidloom 的修补；只作为**研究理解**（离线读判定逻辑）不落地 | 若仅在研究机临时验证，判据只能是「进程不死」，**不等于** droidloom 通过 | 恢复原 APK | **越界、不可行**（不承诺、不建议；用户若另有授权另议） |
| **D 结构/形态外** | 换 VM/Gunyah 真内核（per-cell 真内核）、或换台真机/串流、或 Steam PC 版 | 远期拓展线/替代路线；r69 推荐 R-d 放弃在 droidloom 上过关；Steam 已是现成替代 | 形态级实现后重测；当前不投 | — | **不投**（记录） |

**「不可行」清单**：SELinux enforcing（宿主内核无 `CONFIG_SECURITY_SELINUX`、`getenforce` 恒 0）、TEE/keybox、`ro.*` 键单改（T57 全阴性）、mounts 文本洗字符串（R1 阴性）、`/data/adb` 删（阴性）、USB 调试（已证伪）、`CONFIG_LOCALVERSION` 后缀（A/B 两臂都 kill）、`/system/etc/hosts`（与 AOSP 逐字节同）。

---

## 4. 实验矩阵（R0–R8；`out/limbus-rootcap/experiment-matrix.tsv`）

> 本轮**只执行 R0**（主机只读）。R1 起全部是**下一轮/父会话派发**才执行；设备动作一律 `scripts/device-lock.sh` 串行。优先序：零写/只读在前。

| 编号 | 实验 | 写/读 | 成本 | 单变量 | 前置门 | 判据 | 回滚 | 需人动作 |
|---|---|---|---|---|---|---|---|---|
| **R0** | 主机复核：`out/android-root-20261119` SHA256SUMS 8/8 + 引用件在位（本轮已做） | 只读/主机 | 5 min | — | — | 8/8 OK + 件在位（`reports/artifacts/limbus-rootcap/host-checks.log`） | — | 无 |
| **R1** | root 安卓目标（本机 a 槽）上线只读取证：`adb -s "$SERIAL" shell`（serial 自动认领 / `--serial`，不按 SN 区分）→ `uname -a`、`su -c id`、KSU/SUSFS 状态、`getenforce`、已装包、limbus 是否已装 | **只读** | 10–15 min | 无（基线） | **本机 a 槽已切到 root 目标**（KSU 套件已上机并首启成功）+ device-lock；无 USB 接线人项 | 读数落盘；确认 stock 259 + root 隐藏栈 active；记录现 root-hiding 配置/已装包；不写盘不 launch | 无 | **物理切槽/刷写 + 电源键（需父/用户批准）；无 USB 接线人项** |
| **R2** | root 安卓目标（本机 a 槽）limbus 基线（阴性对照）：装 APK（若未装）→ launch → 观察 >60 s | 最小写（装/清 APK） | 15–20 min | 无 | R1 通过；device-lock；`resolve-activity` 可解析 | PASS-baseline = 无 `Kill Process`、存活 >60 s、`.hkr Root_Detection=0`；FAIL-baseline = 被 kill/`Root_Detection=1`（如实记） | `adb uninstall` / `pm clear`；不改系统 | 无（装 APK 可由 agent 做） |
| **R3** | root 安卓目标（本机 a 槽）ftrace **kprobe+uprobe** 抓判定读取集（复用 T57 r24/r28；按 stock Android 重算路径/符号） | 只读（tracefs 临时位） | 30–45 min | 无 | T57 脚本取回；`readelf` 算 bionic 偏移；小环形缓冲；device-lock | ≥1 代完整采集；路径 + 属性键/值 + 时间戳落盘；与 T57 droidloom 读取集 diff；`TRACE_CLEANED` | 清 `uprobe_events`/`kprobe_events` + `tracing_on=0` | 无 |
| **R4** | root 安卓目标（本机 a 槽）报告全枚举 + 内存 dump（`process_vm_readv`/`/proc/<pid>/mem`，**不 ptrace**）+ environ/status/maps/mounts/mountstats | 只读（copy out） | 30 min | 无 | R2/R3 同窗；不写 `.sealing_reports` | 回答「有无明文详细报告」；内存 strings 是否含解密键/su 黑名单/sealed dex；`TracerPid` 保持 0；与静态 r49 明文 diff | 无（只读） | 无 |
| **R5a** | root 安卓目标（本机 a 槽）单变量注入：**属性**（`resetprop` 单键：`ro.product.name` / `ro.build.flavor` / `ro.build.fingerprint` 各一轮） | 设备写（可逆） | 每键 15 min | 单键 | 必须有 PASS-baseline（B1）；每轮后回基线 | 注入后 `Root_Detection` 0→1 且/或 `Kill Process` 出现、存活变短；撤销回 0 | revert prop + reboot；记录命令 | 无 |
| **R5b** | root 安卓目标（本机 a 槽）单变量注入：**mounts**（单条 bind：源含 `droidloom` / `/system/xbin/README` 覆盖 `/system/xbin/su` / 带宿主设备名，逐个） | 设备写（可逆） | 每条 15 min | 单条 bind | 同上 | 同上（`.hkr` 翻 1） | `umount` + 删临时件 | 无 |
| **R5c** | root 安卓目标（本机 a 槽）单变量注入：**sysfs/mountstats 内容**（单处 source 字段，与 mounts 文本分离） | 设备写（可逆） | 15 min | 单处 | 同上 | 同上 | umount/reboot | 无 |
| **R5d** | root 安卓目标（本机 a 槽）单变量注入：**包名**（单包：`com.droidloom.*` / `bin.mt.plus` / Lucky Patcher，各一轮） | 设备写（可逆） | 每包 10–15 min | 单包 | 同上 | 安装后翻 1 / 卸载后回 0（建立**阳性对照**） | `adb uninstall` | 无 |
| **R5e** | root 安卓目标（本机 a 槽）单变量注入：**environ**（`DROIDLOOM_CELL=1` / `LD_PRELOAD=…`，需 Zygisk/LD_PRELOAD 包装） | 设备写（高风险） | 30–60 min | 单 env | 仅当 R5a–d 阴性且已有 pass-baseline；接受 hook 自曝混淆 | 翻 1 / 撤销回 0（报告须标混淆） | 卸载模块/还原 | 无 |
| **R5f** | `/proc/modules` 面：只读比对本机 a 槽 root 目标（stock 6.6.118 GKI + root 栈）vs droidloom 宿主内核（`/proc/modules`、`/sys/module`、`/proc/kallsyms` 品牌串） | 只读 | 10 min | 无 | R1 通过 | 差异表；是否含品牌/kernelsu 串 | 无 | 无 |
| **R6** | 据 R4/R5 结果做 **droidloom 环境修单变量**（supervisor/rc/app_properties/cell 模板/去品牌 env 等），复跑 T57 三判据 | 设备写（**需父/用户批准**；T57 重启条件） | 40–60 min + 编译 | 单点 | 父/用户批准；`resolve-activity` 前置门；在役件可复现（r29 配方）；device-lock | `Root_Detection=0` ∧ `Kill Process`=0 ∧ 存活 >60 s ∧ 阴性对照仍 kill；逐字节回滚 sha 核 | 逐字节还原 + 阴性对照 | 父会话批准 |
| **R7** | 本机 a 槽 stock 259 未 root 纯对照（若 root 目标无法建 pass-baseline）：切 a 槽 stock 259 未 root → 装 limbus → launch | 设备写/物理 | 30–60 min | 无 | R2 为 FAIL-baseline；父/用户批准；核清 a 槽内容；物理切槽（Linux b 不可用） | 无 `Kill Process`、存活 >60 s ⇒ 真机 stock 可过；否则记录 | 切回 b 槽（需 C1 放行/重建路径） | 物理 bootloader 切槽 + 重启 |
| **R8** | 本机 a 槽刷 KSU 根套件（`out/android-root-20261119`）建立 root 安卓目标 | 设备写（EDL/fastboot） | 1–2 h | 无 | R1/R7 均不可用；父/用户批准；EDL 备份；`current-slot=a`/`unlocked=yes`/`TB322FC`；查 `boot_a` UNBOOTABLE 位 | `ro.boot.veritymode=disabled`、`verifiedbootstate=orange`、KSU Manager Working、`su -c id`=uid 0；随后可复用 R3/R4 | `flash revert/init_boot_a_259stock.img` + `revert/vbmeta_a_259stock.img`；切回 b | 物理 fastboot/EDL + 电源键 + 审批 |

**建议顺序**：R0（已做）→ **R8（本机 a 槽刷 KSU 套件建立 root 目标，需批准/device-lock/回滚）→ R1 → R2 → R4（M7 先看）→ R3 → R5a–d → R5f →（R5e）→ R6（需批准）**；R7 是本机 a 槽 stock 未 root 对照（root 目标不能建立基线时用），**非主线**。

---

## 5. 一手外证核对（`out/limbus-rootcap/external-evidence.md`）

- **[外证-一手] `ARandomPerson7/Appsealing-Reversal`**（GPL-3.0，88★；本轮抓 README 全文，2026-12-15）：E1 明文详细报告位于 `/data/user/0/<pkg>/.sealing_reports/<pkg>`（"contains a more detailed report of what was detected, which is not even encrypted… plain text"）；E2 `fopen /proc/self/mountstats`、`fopen /proc/self/environ`；E3 Debugger Detection = `TracerPid`；E4 Frida = task status；E5 `proc_vm_readv/writev` 不被检测；E6 hosts + Manifest 包名黑名单 + USB 调试；E7 内存 dump 可取解密 dex，退出 = signal+alarm（2.33 改裸 syscall）；E8 Xposed/Dobby 旁路（**越界**）。**版本漂移**：作者针对 2.32/2.33，我们 2.35.1.0（且 2.35 实测仍走 `signal(14)+alarm`）⇒ **情报 ≠ 判据**。
- **[外证-一手] `JingMatrix/NeoZygisk` Discussion #110**（本轮重抓）：同款游戏 Android 16 + Magisk，报告者称 **enforce denylist** 后可过（即使 NeoZygisk/LSPosed 开着）；「it is also been detected on kernelsu (with neozygisk)」；维护者："This game do detect root. … Magisk is very easy to be detected."；**app_zygote 根因是报告者猜测，未被维护者确认**（r100 引用需降级）。
- **[外证-二手]** XDA 4426615 p2（STRONG 全绿 + HMA 仍被检测）、XDA 4637429（KSU+ZygiskNext+PIF+Shamiko）、r96 酷安 23 行（无 limbus 专用绕过）——沿用 r96/r100，不重推。

---

## 6. 矛盾 / 未取证 / 需人项

**矛盾（如实登记，不静默消解）**

1. **root 隐藏栈版本未现查（原 U1 台账条目仅作历史登记，设备等价不区分物理机）**：`DEVICE/README.md` §2.2 记「SUSFS 6.6.118+KSU+ZN/Shamiko/PIF」，而 2026-10-02 的 `archive/topics/SUSFS-KERNEL-2026-10-02.md` 只列「Zygisk Next 在跑、已加载 PIF」，**没有 Shamiko 记录**；设备台账非当前在役现态。⇒ R1 只读 `ls /data/adb/modules` 现查（若 R8 重新刷 root 套件则以实际配置为准）。
2. **本机 a 槽 super 内容三处记载不一**：r108 §0 说「stock 259 / 精简 v1」；`DEVICE/README.md` §2.2 说「stock 259（Android 16；Widevine L1）」；`archive/20261219-reports-old/android-slim-v3-20261119.md` 说 11-19 已 EDL 写 super=v3（首启未取证）。⇒ R7 前先用只读/EDL 核清。
3. **切槽方式**：`out/android-root-20261119/MANIFEST.md` / `flash-dryrun` 写「★必须是 a。不是 a 就停……**不要**用 `--set-active` 去切（PITFALLS #60/#114）」；而 `DEVICE/README.md` §2.2 说「进 Android = `fastboot --set-active=a` + `fastboot reboot`（实测 2026-10-11）」。两句针对的场景/时点不同，**执行前按 PLAN 与执行单逐条核对**。
4. **明文详细报告（E1） vs 我们的 `.hkr` 23 键**：外证说报告明文含「what was detected」；我们有 `*.hkr` 只有 4 个结论位（无检测项名），r106 半枚举见 `.hkr/.ro/.str/.so.hkr/requestExit.ext`。可能 2.35.1.0 换了文件名/格式，或 r106 没看到裸 `<pkg>` 文件。⇒ **root 目标全枚举（Lane D 同时在 droidloom cell 做）直接判**。
5. **NeoZygisk #110 的「app_zygote 根因」**：r100 把它当根因引用；重抓原文显示这是报告者的调试猜测（维护者复现不了）。⇒ 降级为「报告者假设」，不写入判据。
6. **AppSealing 版本漂移**：外证 2.32/2.33（含 2.33 裸 syscall kill）vs Limbus 2.35.1.0（实测 SIGALRM）。所有 E2–E6 的「检测项清单」只作线索。

**未取证（本轮）**

- 本机 a 槽 root 目标是否在线/当前系统态/limbus 是否装过；本机 a 槽上 limbus 是否可过（**无任何记录**）。
- 2.35.1.0 是否存在明文详细报告（E1）。
- stock Android 上 bionic 偏移、tracefs 可用性、eBPF/BTF 配置。
- 本机 a 槽真实内容、KSU 套件从未上机。
- 任何「在真机 root 上捕获 → droidloom 修补」的实测（本轮只是设计）。

**需人项**

1. **物理进 bootloader/EDL + 按电源键** 切 a 槽并刷 `out/android-root-20261119` KSU 套件（建立 root 安卓目标的前置；需父/用户批准；无额外接线人项——不存在单独 U1 可接，设备等价不按 SN 区分）。
2. **切槽/EDL 备份放行**：切 a 槽会让 Linux b 不可用，回 Linux 需 C1 放行。
3. 若 R4/R5 拿到点位要动 droidloom（R6）：**父会话/用户批准**（T57 的「推翻条件」裁定）。

---

## 7. 本轮边界与复现

- 本轮**未**：ssh / `device-ctl` / `adb` / `fastboot` / `qdl` / launch / 重启 / 写设备；未改镜像/补丁/`TASKS/**`/`versions/**`/`patches/**`；未 git commit。
- 唯一写入 = 白名单文件：本报告、`out/limbus-rootcap/**`（5 件）、`reports/artifacts/limbus-rootcap/host-checks.log`、`reports/artifacts/r108/LIMBUS-ROOTCAP/receipt.md`。
- 复现（主机只读）：
  ```bash
  cd /home/xuqianhui/y700-elden
  ( cd out/android-root-20261119 && sha256sum -c SHA256SUMS )   # 8/8 OK
  cat out/limbus-rootcap/env-inventory.tsv out/limbus-rootcap/methods-matrix.tsv out/limbus-rootcap/experiment-matrix.tsv
  ls -l reports/limbus-rootcap-plan-20261215.md out/limbus-rootcap reports/artifacts/limbus-rootcap
  ```
