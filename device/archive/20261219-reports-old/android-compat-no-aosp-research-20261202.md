# Research: 主线 Linux（非 Android 宿主）跑 Android 应用的真实可行路径

- **取数窗口**：2026-12-02（UTC 02:00–04:30 之间多次在线读取；每条附日期）
- **性质**：只读调研。零设备动作、零 git 写、未改仓内任何文件（本文件落 subagent-artifacts 输出目录）。
- **口径**：每条标 **实测**（在线 API/源码原文/本仓文件）／**二手**（新闻、博客）／**推断**（我的判断，已显式标注）。
- **公式**：本文出现的所有数字都带出处；取不到的页面写「取不到」。

---

## Summary

「不依赖 Android 宿主」这个前提在 2026 年是**已被三种形态满足**的：容器（Waydroid / redroid / droidloom）、Java API 层重实现（android_translation_layer 及其 `bionic_translation` + `art_standalone`）、虚拟机（Anbox Cloud 的 Cuttlefish 模式 / ChromeOS ARCVM）。**没有任何一条路线是"自建最小兼容层 + 内核契约对齐"从零开始的**——真实存在的最小实现已经把答案写好了：**内核对齐只需 binder + memfd + dma-heap 三件**（ashmem 在 5.18 已删、SELinux 无法按容器隔离），**真正的硬骨头不在内核、而在图形合成契约（gralloc/SurfaceFlinger/HWC）与身份（Play Integrity / Widevine）**。对本项目（droidloom 主线）最省事的结论是：**阶段 1、2 有现成实现可直接消费，阶段 3、4 是不可绕的硬骨头，且 droidloom 已经在阶段 3 上付出了"自己写 Composer + 改 SurfaceFlinger"的全部代价**。

---

## A) 用户四阶段思路的逐条事实判定

> **口径声明（推断）**：任务里的"四阶段"我按 A 段列出的五项依赖还原为：① 内核对齐 Android 契约（binder/ashmem/dma-buf）；② 最小用户空间（bionic/libc/property/liblog/SELinux 语义）；③ 图形与系统服务契约（gralloc/SurfaceFlinger/HWC/PMS）；④ 应用运行与身份（ART/GMS/PI/Widevine）。若原意不同，A–C 的结论按条目独立成立，不依赖这个分组。

### A.1 Binder：主线现状 + `android-mainline` 是否仍有 `CONFIG_ANDROID_BINDER_IPC`

| 事实 | 证据 | 类型 | 置信 |
|---|---|---|---|
| **Linux 7.4 起主线只剩 Rust binder，C 实现被删（−11,470 行）**，删除补丁在 7.4 merge window 合入；7.3 是 2026 年的 LTS | LWN《Removing binder.c》2026-10-30：*"the patch removing the C implementation was merged as part of the 7.4 merge window, so that is the version past which the Rust implementation is required. 7.3 is the designated long-term-support release for 2026."* <https://lwn.net/Articles/1102982/> | 直接（一手报道 Llamas/Ryhl 的 Kangrejos 2026 演讲） | 高 |
| **7.3 的 Kconfig 有 4 个符号**：`ANDROID_BINDER_IPC`、`ANDROID_BINDER_IPC_RUST`（`!ANDROID_BINDER_IPC`）、`ANDROID_BINDERFS`（`depends on ANDROID_BINDER_IPC`）、`ANDROID_BINDER_DEVICES` | `torvalds/linux` v7.3 `drivers/android/Kconfig` 原文（本机 2026-12-02 取）<https://raw.githubusercontent.com/torvalds/linux/v7.3/drivers/android/Kconfig> | 直接（源码） | 高 |
| **7.4-rc3 与 master 的 Kconfig 只剩 `ANDROID_BINDER_IPC_RUST` + `ANDROID_BINDER_DEVICES`；`CONFIG_ANDROID_BINDER_IPC` 与 `CONFIG_ANDROID_BINDERFS` 两个符号都不存在了** | 本仓树 `build/elden-tree` = 7.4.0-rc3：`drivers/android/Kconfig` 仅上述两项；master 同 <https://raw.githubusercontent.com/torvalds/linux/master/drivers/android/Kconfig>。全树 grep `ANDROID_BINDERFS` 只命中 `samples/Kconfig:254 config SAMPLE_ANDROID_BINDERFS` | 直接（源码 + 本机 grep） | 高 |
| **binderfs 没有消失，它被并进 binder 驱动本体**（`rust_binderfs.c` 里 `register_filesystem(&binder_fs_type)`，`.name = "binder"`），所以 7.4 上挂载动作不变，只是不再有独立 config | 本仓树 `drivers/android/binder/rust_binderfs.c:784,813`；挂载法见 <https://docs.kernel.org/admin-guide/binderfs.html>：`mount -t binder binder /dev/binderfs`，`binder-control` + `BINDER_CTL_ADD`，「can be mounted in user namespaces」 | 直接 | 高 |
| **android-mainline（ACK）里 C binder 仍在**，且 `ANDROID_BINDERFS` 仍是独立符号 | 2026-12-02 取 <https://android.googlesource.com/kernel/common/+/refs/heads/android-mainline/drivers/android/Kconfig?format=TEXT>：`config ANDROID_BINDER_IPC`、`config ANDROID_BINDER_IPC_RUST (depends on RUST && … && !ANDROID_BINDER_IPC)`、`config ANDROID_BINDERFS (depends on ANDROID_BINDER_IPC)` | 直接（源码） | 高 |
| **Rust binder 是 6.18 上游化的**；厂商被 vendor hook 绑在 C 版上，所以 ACK 不能跟主线一起删 | hwbusters 2026-09-19：「the Rust Binder driver, upstreamed in Linux 6.18, inherits Android IPC outright in Linux 7.4」<https://hwbusters.com/news/linux-7-4-deletes-11470-lines-of-android-binder-c-code-and-the-rust-binder-driver-takes-over/>；vendor hook 问题见 LWN 同上（"many vendors are stuck on the C implementation"） | 二手 + 直接 | 中高 |
| **发行版已经在踩这个坑**：SteamOS 的 `linux-neptune` 自 6.18 起不再内建 binder（`ANDROID_BINDER_IPC` 是 bool，不能编成模块），binderfs 随之不可用；Arch 的 `linux` 7.2.3 是 `# CONFIG_ANDROID_BINDER_IPC is not set` + `CONFIG_ANDROID_BINDER_IPC_RUST=y` | ValveSoftware/SteamOS#2848（2026-09-28）<https://github.com/ValveSoftware/SteamOS/issues/2848>；omacom/omarchy#12149（2026-09-16）<https://github.com/omacom/omarchy/issues/12149> | 直接（issue 原文引 .config） | 高 |

**对本项目的直接后果（实测 + 推断）**：
- 本仓两套树证据不一致，需要上机定论：`wt/fastrpc-sensorspd-test/.config`（**7.3.1**）有 `CONFIG_ANDROID_BINDER_IPC=y` / `ANDROID_BINDERFS=y` / `ANDROID_BINDER_DEVICES="binder,hwbinder,vndbinder"`；而 `wt/nt36536-20261201/.config`（**7.4.0-rc5**）**grep `binder` 零命中** ⇒ 若该配置上机，droidloom cell 起不来（`mount -t binder` 会 ENOENT/ENODEV）。
- 7.4 上要 binder 就必须 `CONFIG_RUST=y` + rustc 工具链（本仓两套 7.4 配置都已 `CONFIG_RUSTC_VERSION=109901`）。这条**是新引入的构建前置**，旧报告里"内核 binder 已开、无内核动作"（`archive/20261219-reports-old/android-compat-route-decision-20261128.md` J-表 #19 邻域）在 7.4 上不再自动成立。
- **旧口径需要更正**（记录在案，不擅自改）：`archive/20261219-reports-old/droidloom-feasibility-plan-20261030.md` §2.3 写「`CONFIG_ANDROID_BINDERFS=y`」作为现状——该读数来自 7.3 或更早的 `.config`，在 7.4 上**该符号不存在**。

### A.2 ashmem：`CONFIG_ASHMEM` 在 mainline 的实际状态

| 事实 | 证据 | 类型 | 置信 |
|---|---|---|---|
| **ashmem 在 5.18 被删**，提交 `721412ed3d81`（2022-03-15），提交信息明写 *"The mainline replacement for ashmem is memfd, so remove the legacy code from drivers/staging/"* | <https://github.com/torvalds/linux/commit/721412ed3d819e767cac2b06646bf03aa158aaec>；连带反应见 waydroid/waydroid#406（2022-06-12）<https://github.com/waydroid/waydroid/issues/406>、anbox/anbox#2057（2022-06-09）<https://github.com/anbox/anbox/issues/2057> | 直接（commit） | 高 |
| **mainline 里已无 `drivers/staging/android/` 目录，也无任何 `ASHMEM` 符号** | 本仓 7.4-rc3 树：`ls drivers/staging/android` → No such file；`grep -rn ASHMEM --include=Kconfig*` → 零命中 | 直接 | 高 |
| **Android 侧的迁移是 memfd，且保留了 ashmem ioctl 兼容层给老 App** | LPC 2025 讲题《Transitioning Android from ashmem to memfd》PDF（"Support for ashmem ioctl commands is supported for older applications"；memfd_class sepolicy capability）<https://lpc.events/event/19/contributions/2117/attachments/1727/3782/LPC%202025_%20Transitioning%20Android%20from%20ashmem%20to%20memfd.pdf> | 直接（厂商讲稿） | 中高 |
| **Waydroid 官方要求是「binder + ashmem *或* memfd」**，即 ashmem 可缺 | docs.waydro.id 全文（`llms-full.txt`，2026-12-02 取）第 1147 行：*"make sure your kernel supports binder and either ashmem or memfd"*，附 `grep -i -e android -e memfd -e ashmem /boot/config-$(uname -r)` | 直接（官方文档） | 高 |
| **redroid 仍在 modprobe ashmem，且自备 out-of-tree 模块**（`redroid-modules` 用 DKMS 装 `ashmem`/`binder`） | redroid-doc README（master）<https://github.com/remote-android/redroid-doc>；redroid-modules <https://github.com/remote-android/redroid-modules> | 直接 | 高 |

**判定**：`CONFIG_ASHMEM` 在 mainline **不存在**（5.18 起），不是"没开"而是"没有"。任何需要 ashmem 的 Android 镜像在主线内核上只能靠 out-of-tree 模块（redroid 的做法）或 memfd 路径（Waydroid/droidloom 的做法）。→ **阶段 1 的 ashmem 需求可以直接删除**。

### A.3 dma-buf / dma-heap / ION：mainline 现状

| 事实 | 证据 | 类型 | 置信 |
|---|---|---|---|
| **dma-buf heaps 是 ION 的主线替代，5.6 合入** | kernelnewbies Linux_5.6："This release adds dma-buf heaps … Each heap is given its own device node" <https://kernelnewbies.org/Linux_5.6>；UAPI 文档 <https://docs.kernel.org/userspace-api/dma-buf-heaps.html> | 直接 | 高 |
| **Android 12 / GKI 2.0 正式弃 ION**；ACK `android12-5.10` 于 **2021-03-01 关闭 `CONFIG_ION`**；理由三条：sepolicy 可按堆授权、IOCTL ABI 稳定、UAPI 标准化 | AOSP《Transition from ION to DMA-BUF heaps》（页面 Last updated **2026-10-09**）<https://source.android.com/docs/core/architecture/kernel/dma-buf-heaps> | 直接（官方） | 高 |
| **GKI 里 `CONFIG_DMABUF_HEAPS_SYSTEM` 被关掉，system heap 作 vendor 模块**（VTS 只保证 `/dev/dma_heap/system` 存在且可 mmap） | 同上 AOSP 文档「Heaps based on system heap with SoC-specific performance optimizations」节 | 直接 | 高 |
| 本仓 7.4-rc3 的 heap 现状 | `wt/*/.config`：`CONFIG_DMABUF_HEAPS=y`、`DMABUF_HEAPS_SYSTEM=m`、`DMABUF_HEAPS_CMA=m`；树内 `drivers/dma-buf/heaps/{system_heap.c,cma_heap.c}` | 直接 | 高 |

**判定**：dma-buf/dma-heap **主线齐备，本项目也已开**（system_heap 是 `=m`，需 `modprobe system_heap` 才有 `/dev/dma_heap/system`——与既有 `PITFALLS #189` 一致）。ION 在主线从未成为稳定 ABI；**ION 从 mainline 移除的具体 commit/版本我未核实**（见末节）。→ 阶段 1 的 ION 需求删除，dma-heap 需求 = 现状。

### A.4 SELinux permissive 的必要性与常见失败模式

| 事实 | 证据 | 类型 | 置信 |
|---|---|---|---|
| **7.4 主线没有 SELinux namespace**（`SECURITY_SELINUX_NS` 不存在）；只有一个全局 policy | 本仓 7.4-rc3 `security/selinux/Kconfig` 只列 `SECURITY_SELINUX` / `_BOOTPARAM` / `_DEVELOP` / `_AVC_STATS` / `_SIDTAB_HASH_BITS` / `_SID2STR_CACHE_SIZE` / `_AVC_HASH_BITS` / `_DEBUG` | 直接 | 高 |
| 上游确实在做，但**只是 v4 patch（2025-06-10），未合入** | LWN 转载 Stephen Smalley `[PATCH v4 00/42] SELinux namespace support`（2025-06-10）："enabling the container to load and enforce its own policy while still remaining bound by the host OS policy" <https://lwn.net/Articles/1024979/> | 直接（邮件原文） | 高 |
| **droidloom 上游把这写成结论**：Android SELinux 无法把私有 policy 装进常规共享宿主内核；连带 `Play Integrity` 明确"not supported claims" | `docs/threat-model-v2.md` L117-118（main 分支，2026-12-02 取）：*"Android SELinux cannot install a private policy into a conventional shared host kernel. Protected media, hardware attestation, and Play Integrity are not supported claims."* <https://github.com/denialwm/droidloom/blob/main/docs/threat-model-v2.md> | 直接（一手源码文档） | 高 |
| **商业方案 Anbox Cloud 直接把 SELinux 关掉**，用 AppArmor 兜 | Canonical Anbox Cloud《Compatibility considerations》：*"SELinux is disabled: SELinux is not enforced inside the Android container. Anbox Cloud relies on AppArmor (via LXD) for security, with no native support for SELinux. Applications that check whether SELinux is enforcing will detect this and may refuse to run."* <https://canonical.com/anbox-cloud/docs/reference/compatibility-considerations/> | 直接（厂商文档） | 高 |
| **Waydroid 至今没有 SELinux**（issue 开放 3 年），社区做法是"宿主开 SELinux + 给容器写策略"，实际等于 permissive | waydroid/waydroid#1179（创建 2023-11-25，最后更新 2024-06-01）正文与 @ChrysoliteAzalea 回复 <https://github.com/waydroid/waydroid/issues/1179> | 直接（issue） | 中高 |
| Android 官方把 permissive 定义为"仅用于策略开发阶段"的临时态 | AOSP《Implement SELinux》：`BOARD_BOOTCONFIG := androidboot.selinux=permissive` *"This is only for initial development of policy for the device"*，2026-09-30 更新 <https://source.android.com/docs/security/features/selinux/implement> | 直接 | 高 |

**常见失败模式**（AOSP 文档 + 三套容器栈一致，**推断**归纳）：
1. **enforcing 起不来**：策略里没有 `binder`/`memfd_file` 等新 object class 的 allow，`init` 第一阶段就 `avc: denied` 死循环 → 只能 permissive 或 `selinux=0`。
2. **permissive 的死法不是崩溃而是"被检测"**：App 读 `/sys/fs/selinux/enforce` 得 0 / `getenforce` = Permissive → 反作弊/银行/VPN 类直接拒跑（Anbox Cloud 文档原文承认这点；本项目 `AppSealing Root_Detection=1` 是同一机制，`archive/20261219-reports-old/limbus-appsealing-20261126.md`）。
3. **想 enforing 就得宿主全局换 policy**：会连带约束宿主自己的进程，等于把桌面发行版变成一台 Android 机 → 不可接受。

**判定**：在主线内核上，"permissive"不是可选项而是**结构性必然**（除非 SELinux namespace 合入）。它同时是阶段 1 最省事的做法与阶段 4 身份天花板的**同一个根因**——这两件事在物理上是同一件事，不能分开承诺。

### A.5 property 系统与 liblog 的最小桩化难度

| 事实 | 证据 | 类型 | 置信 |
|---|---|---|---|
| **真实的最小实现就是两张表**：`__system_property_get()` 只特判 `ro.build.version.sdk` 返回 `21`，其余一律返回空串；`bionic___system_property_find()` 返回的 `prop_info` 结构体只有一个 `const char *name`；`bionic___system_property_read()` 除 `ro.build.fingerprint` 外全部 `printf("not handled yet")` + 空串 | `bionic_translation` master `libc/libc.c:64-73`、`libc/libc-misc.c:12-47`（2026-12-02 取，tar 快照）<https://gitlab.com/android_translation_layer/bionic_translation/-/blob/master/libc/libc.c> | 直接（源码） | 高 |
| **liblog 连 .so 都没有**：ATL 用 `dlsym(RTLD_DEFAULT, "__android_log_vprint")`，找不到就退回自己的 `fallback_verbose_log` | ATL master `src/api-impl-jni/util.c:71-99` <https://gitlab.com/android_translation_layer/android_translation_layer> | 直接（源码） | 高 |
| **property_service 在容器路线里是真的**（Waydroid/redroid/droidloom 跑真 `init` + 真 `property_service`），所以"桩化"只发生在 ATL 这类"无 init"路线 | 反证：droidloom README 明写 *"Droidloom runs Android's own userspace—ART, Binder, Zygote and system_server—on your Linux kernel, in its own namespaces"* <https://github.com/denialwm/droidloom> | 直接（文档）→ 我的归纳为推断 | 中高 |

**判定**：**liblog 与 property 的"最小桩"工程难度≈0**（一个文件、几十行，已有人做完并开源）；**但桩化的代价是语义丢失**——`ro.build.fingerprint`、`ro.product.*`、`ro.debuggable`、`ro.secure` 全部为空/假值，任何做设备指纹、GMS 注册、DRM 等级判断的 App 立刻走到与 permissive SELinux 相同的结局。**"桩能编译通过"与"App 认这个设备"是两件完全不同的事**，这是阶段 2 最容易被低估的地方。

---

## B) 真实存在的「不依赖 AOSP 宿主」路线盘点

> 统一说明：**"不依赖 Android 宿主" 不等于 "不含 AOSP 代码"**。除 ATL 外，所有可用路线都**运行一份 Android 用户空间**（来自 AOSP/LineageOS 的预编译镜像），只是不需要 Android 厂商内核与 Android 作为宿主系统。这个区别决定了后面 C 段的判定。

### B.1 droidloom（denialwm）— 本仓 G2 主线

| 维度 | 事实 | 出处/日期 |
|---|---|---|
| 维护状态 | `pushed_at` **2026-11-30T00:53Z**；最新提交 "Package release 56"（2026-11-30T00:53:07Z）；**645 ★ / 40 open issues**；仓库创建 2026-09-06 | `gh api repos/denialwm/droidloom`，2026-12-02 实测 |
| 发版形态 | 单 tag `packages`，176 个资产；`0.1.0-56` 的 aarch64 包实测存在：image **68,281,034 B**、runtime **11,348,618 B** | `gh api releases/tags/packages --jq '.assets[]'`，2026-12-02 实测 |
| 许可 | **GPL-3.0-or-later**（`LICENSE`：*"Droidloom's original code … under the terms of the GNU General Public License … version 3 … or any later version"*；GitHub 元数据 `NOASSERTION` 是其探测器未识别，不构成冲突） | 仓库 `LICENSE`，2026-12-02 取 |
| 成熟度 | 上游自述 **early preview**；文档面向 x86_64 Arch 与 **aarch64 Arch Linux ARM**；Android **17** 用户空间；自述启动 ~1 s（桌面）/ ~5 s（移动） | README，2026-12-02 取 <https://github.com/denialwm/droidloom> |
| "有人在专职 Linux 上跑通" | **有**：上游作者在 OnePlus Pad 4（ARM64）与 x86_64 桌面跑通；本机也已跑（cell `Android is ready`、adb `10.177.0.2:5555`、小红书上屏） | 上游 README/KNOWN_ISSUES + 本仓 `TASKS/G2.md:51`（既有实测） |
| 与本项目内核匹配度 | **高但不自动**：需要 binder（7.4 起 = Rust binder）+ `/dev/dma_heap/system` + `linux-dmabuf` v4 + `linux-drm-syncobj`（后者已由 phoc 补丁解决）；`graphics_backend=drm` 走原生 freedreno | `docs/architecture.md`（本仓 `build/droidloom-54-src`）+ `TASKS/ANDROID-COMPAT.md` §6 R3 行 |
| 关键结构事实 | **私有 binderfs 实例**（mount 自己的 `/dev/binderfs`，`BINDER_CTL_ADD` 3 个设备，不 bind 宿主 `/dev/binder*`）；**自带 Composer + 改 AOSP SurfaceFlinger**；图像分配用 **minigbm 线性 dma-heap**；`unshare` 命名空间 + 每 task 一个 Wayland 顶层 | `docs/contracts/binderfs-v1.md`、`docs/architecture.md`（`build/droidloom-54-src`） |

### B.2 Waydroid（本仓冷备）

| 维度 | 事实 | 出处/日期 |
|---|---|---|
| 维护状态 | `pushed_at` **2026-11-15T23:09Z**；最近发版 **1.6.3 / 2026-05-28**（上一版 1.6.2 / 2026-02-22）⇒ **约 6 个月一版**；**12,625 ★ / 998 open issues** | `gh api`，2026-12-02 实测 |
| 许可 | **GPL-3.0** | `gh api repos/waydroid/waydroid` |
| 成熟度 | 高（5 年产品、官方 OTA 镜像、AOSP 系 LineageOS 镜像 + GAPPS/FOSS/VANILLA 三种 system type） | docs.waydro.id 全文（2026-12-02 取） |
| 是否有人跑通 | **大量**（本项目自己就跑到过 GMS 登录 + 相机/音频/传感器三项本机实证） | `TASKS/ANDROID-COMPAT.md` §5 U8、§3 |
| 与本项目内核匹配度 | **高**：只需 binder + memfd（ashmem 可选）；本机已开；GPU 用宿主 Mesa/freedreno | docs.waydro.id「binder and either ashmem or memfd」+ 本仓 §0 R1 行 |
| 内核侧实现 | 用 **binderfs + `BINDER_CTL_ADD`** 动态分配三个节点（`tools/helpers/drivers.py:allocBinderNodes`）；`set_permissions` 里仍会 chmod `/dev/ashmem`、`/dev/ion`（**存在则改权限，不存在则跳过**） | 克隆 `waydroid/waydroid` master，`tools/helpers/drivers.py`、`tools/actions/container_manager.py:70-95`，2026-12-02 |

### B.3 redroid（remote-android）

| 维度 | 事实 | 出处/日期 |
|---|---|---|
| 维护状态 | `redroid-doc` `pushed_at` **2026-05-17**；最后一次实质提交 "add Android 16"（2025-06-29）；7,244 ★ | `gh api repos/remote-android/redroid-doc`，2026-12-02 实测 |
| 许可 | 文档仓无 license 字段；镜像为预编译产物（**取不到明确许可声明**） | 同上；README 无 License 章节正文 |
| 成熟度 | 高（Android 8.1 → **16** 全版本 arm64/amd64 镜像，Docker/podman/k8s 一行启动，多实例） | README（master）<https://github.com/remote-android/redroid-doc> |
| 是否有人跑通 | 大量（云游戏/AIC 场景的标准件） | 同上 |
| 与本项目内核匹配度 | **中**：quickstart 要求 `modprobe binder_linux` + **`modprobe ashmem_linux`**；主线内核没 ashmem ⇒ 必须装 `redroid-modules`（DKMS out-of-tree）或依赖镜像走 memfd | 同上 + redroid-modules <https://github.com/remote-android/redroid-modules> |
| 特殊前提 | 容器要 `--privileged` | README 示例 |

### B.4 Anbox / Anbox Cloud

| 维度 | 事实 | 出处/日期 |
|---|---|---|
| 维护状态（开源 Anbox） | **已归档**：`anbox/anbox` `archived=true`，最后 push **2024-02-06**（9,016 ★）；`anbox/anbox-modules` 亦归档（2024-05-26） | `gh api orgs/anbox/repos`，2026-12-02 实测 |
| 维护状态（Anbox Cloud） | 商业产品线在跑：**1.30.0 / 2026-06-17** 起支持「虚拟化 Android（Cuttlefish VM）」以补强隔离；文档 2026-10-13 更新 | Canonical 博客 2026-06-17 <https://canonical.com/blog/2026/06/17/virtualized-android-comes-to-anbox-cloud/> |
| 许可 | **闭源商业**（Canonical 产品；文档站与博客均无源码仓） | 同上；`anbox/anbox-cloud` 仓库 404（2026-12-02 实测） |
| 成熟度 | 高（面向云游戏/托管，LXD 容器 + Cuttlefish VM 双形态） | 同上 |
| 是否有人跑通 | 有（商业客户场景），但**不是桌面形态**（面向无头/串流） | 同上 |
| 与本项目内核匹配度 | **低**：容器形态需 LXD + AppArmor + 自家镜像；VM 形态需 **KVM**，而本机无 KVM（消费者机） | `TASKS/ANDROID-COMPAT.md` §0 R2 行（既有结论） |
| 有价值的"负证据" | 官方承认：SELinux 关闭、无 GMS、完整性检测会误判 → **容器路线的天花板被厂商自己写下来了** | <https://canonical.com/anbox-cloud/docs/reference/compatibility-considerations/> |

### B.5 libhybris（含 glibc 侧 usr-libs）

| 维度 | 事实 | 出处/日期 |
|---|---|---|
| 维护状态 | `pushed_at` **2026-06-24**；866 ★ / 108 open issues | `gh api repos/libhybris/libhybris`，2026-12-02 实测 |
| 许可 | 仓库 `COPYING`（GitHub 元数据 `NOASSERTION`；实际为 GPL 系，**具体版本未核实**） | 同上 |
| 成熟度 | 高（Sailfish OS / Halium / Droidian / Ubuntu Touch 的底座，十余年） | README |
| **它到底做什么** | *"a way to load drivers compiled for Android from 'regular linux processes' … allows us to load drivers that link against the bionic c library inside processes whose native c library is e.g. glibc, musl"*；并且明确说需要 **"a stripped down Android system … launched as a systemd service or container … to provide hardware adaptation services"** | README，2026-12-02 取 <https://github.com/libhybris/libhybris> |
| 是否有人跑通 | 有，但**跑的是驱动不是 App**：App 仍是原生 Linux App，Android App 要靠 Waydroid 另叠 | README + Halium 文档链接 |
| 与本项目内核匹配度 | **不适用**：libhybris 消费的是**厂商 blob**（本机走 freedreno 主线驱动，没有 Android HAL blob 可 hybris 化） | 推断（依据：本项目 GPU 走 Mesa/freedreno，`TASKS/ANDROID-COMPAT.md` §6-C） |

**判定**：libhybris 常被误列为"跑 Android 应用的方案"，实际是 **HAL 适配层**（把 Android 驱动 .so 塞进 glibc 进程），与"运行 APK"正交。真正的 glibc 侧 bionic 兼容今天由 **`bionic_translation`**（B.7）承接。

### B.6 android_translation_layer（ATL）— 最接近"用户四阶段中阶段 2"的现成实现

| 维度 | 事实 | 出处/日期 |
|---|---|---|
| 维护状态 | GitLab `last_activity_at` **2026-12-01T08:19Z**；最近提交 2026-11-24（`android.preference` 框架实现系列）；**347 ★ / 193 forks** | GitLab API，2026-12-02 实测 |
| 许可 | **GPL-3.0**（`LICENSE.txt` = GNU GPL v3） | 仓库文件 |
| 成熟度 | 中：能跑完整游戏（README 截图：Angry Birds 3.2.0 / Worms 2 / Gravity Defied 三开、BeatSaber Quest 版跑在 aarch64 笔记本）；但**无 GMS、无 PMS 安装流程、无多窗口语义**；自述 *"chances are that we are missing implementations for some stuff that it needs"* | README，2026-12-02 取 <https://gitlab.com/android_translation_layer/android_translation_layer> |
| **已发行打包** | **Alpine edge/testing 有 `android-translation-layer 0_git20261019-r1`，x86_64 与 aarch64 都有**（构建日 2026-10-24，维护者 Bart Ribbers） | <https://pkgs.alpinelinux.org/packages?name=android-translation-layer&branch=edge&arch=aarch64>，2026-12-02 实测 |
| 架构（关键） | **切点在「App ↔ Android Java API」之间**：*"the place where we chose to make the cut is directly between the Apps and the Java APIs provided by the android frameworks"*；没有 `init`、没有 `system_server`、没有 SurfaceFlinger、**不需要 binder**；窗口是 GTK4 顶层 | `doc/Architecture.md`，2026-12-02 取 |
| 代码规模（实测，含 AOSP 派生文件） | `src/api-impl` **858 个 .java / 337,155 行**；`src/api-impl-jni` **13,786 行 C**；`libandroid` **2,976 行 C** | tar 快照 `wc -l`，2026-12-02 |
| 依赖 | `bionic_translation`（bionic .so → glibc/musl 加载器）+ `art_standalone`（非 Android 根 fs 的 ART）+ 可选 `libopensles-standalone`；宿主 GTK4/alsa/EGL/openxr/webkit2gtk-6.0 | `doc/Build.md`，2026-12-02 取 |
| 是否有人跑通 | 有（Alpine 打包即证据；上游截图在 aarch64 笔记本） | 同上 |
| 与本项目内核匹配度 | **最高（零内核需求）**：不用 binder/ashmem/dma-heap/SELinux；只要宿主 GLES/EGL + Wayland/X11 | 推断（依据：Architecture/Build 文档） |

### B.7 `art_standalone` + `bionic_translation` — 「只剩 bionic+ART 的最小栈」实验，已存在

| 维度 | 事实 | 出处/日期 |
|---|---|---|
| `art_standalone` | 自述：*"art + dependencies (pulled from AOSP) with changes to make it work more sanely on Linux"* + *"changes to art to make it load JNI libraries from specific directories using the translation linker"*；`last_activity_at` **2026-12-01T22:31Z**，最近提交 2026-11-25（TimeZone 从 ICU 取） | GitLab API，2026-12-02 实测 |
| `bionic_translation` | 自述：*"a set of libraries for loading bionic-linked .so files on musl/glibc"*；linker 来自 `Cloudef/android2gnulinux`（= libhybris 路线的直系后继）；最近提交 2026-09-27，`last_activity_at` 2026-11-19 | GitLab API + README |
| 已知硬限制 | 非 4 KiB 页（Apple Silicon）下 AOT 代码不可用，只能 `-Xnoimage-dex2oat -Xusejit:false` 走解释器 | ATL README「Potential issues」 |

**判定**：任务里设想的「只剩 bionic+ART+最小 system 的 chroot」**已经被这两个仓实现，且是 ATL 的正式依赖**——只不过它不叫 chroot，而是"宿主进程里起 ART + 翻译层"。

### B.8 独立 ART 构建 / Dalvik 及其它 DEX 运行时

| 维度 | 事实 | 出处/日期 |
|---|---|---|
| **Dalvik 已死**：Android 5.0 起运行时是 ART，`dalvikvm` 只是 ART 的 shell 入口 | AOSP 常识；本任务的独立实现里 `art_standalone` 提供的正是 `dalvikvm` 兼容入口 | 推断（依据 ATL/art_standalone 文档用词） |
| 除 `art_standalone` 外**未找到在维护的独立 ART-for-Linux 构建**（搜索到的都是它的 fork / AI 辅助 fork，如 `mortelil/android_translation_layer`、`killerdevildog/...`） | 2026-12-02 搜索；fork 页面自述 "Unofficial; partial Android compatibility" | 二手 |
| 相邻但不适用：`SGNight/Arm-NativeBridge`（★202，2026-11-22，Android-x86 上的 ARM 翻译层）、`reveny/Android-Compatibility-Layer`（★75，2026-11-21，自述 "A translation layer for Android on Linux"） | `gh api search/repositories`，2026-12-02 实测 | 直接（元数据）；**未验证其能力** |

### B.9 ChromeOS ARCVM 类（VM 形态）

| 维度 | 事实 | 出处/日期 |
|---|---|---|
| 形态 | ARC++（2016）是 **LXC 容器 + 命名空间**；**ARCVM（2021，Android 11 起）改为 KVM 虚拟机**，VMM = crosvm | chromeos.dev 2022-03-28 <https://chromeos.dev/en/posts/making-android-runtime-on-chromeos-more-secure-and-easier-to-upgrade-with-arcvm> |
| 为什么不用容器（对本文很关键） | 官方原话：*"after careful evaluation, we decided that containers do not meet our strict security standards"* | 同上 |
| guest 内核 | 统一 guest kernel，基于 **ACK**，带 Virtio（含 Wayland passthrough）集成补丁 | 同上 |
| crosvm 现状 | 活跃；支持的 hypervisor 包括 **KVM / Gunyah(Qualcomm) / GenieZone / Halla**，明确写 "Originally developed for ChromeOS to run Linux (Crostini) and Android guests (ARCVM)" | crosvm README（HEAD）<https://chromium.googlesource.com/chromiumos/platform/crosvm/+/HEAD/README.md> |
| 对本项目 | **不适用为"路线"，但可作为 VM 形态的参考实现**：本机无 KVM，Gunyah backend 仍是 WIP（本仓既有结论 C8） | `TASKS/ANDROID-COMPAT.md` §0 R2 行 |

### B.10 在 Linux 上装 GApps / Play 的容器方案

| 维度 | 事实 | 出处/日期 |
|---|---|---|
| Waydroid 官方路径 | system type `GAPPS/FOSS/VANILLA`；首次启动提示"未认证"，可自助注册：`https://www.google.com/android/uncertified` | docs.waydro.id 全文 495-506 行，2026-12-02 取 |
| 社区工具 | `casualsnek/waydroid_script`：**GPL-3.0，pushed 2026-11-14，3,926 ★ / 154 open issues**（装 OpenGApps / Magisk / libndk 翻译库） | `gh api`，2026-12-02 实测 |
| redroid 路径 | OpenGApps / MicroG / **MindTheGapps**（官方 README「GMS Support」节） | redroid-doc README |
| droidloom 路径 | 有 GApps add-on 包（aarch64）；上游 KNOWN_ISSUES 记 "On the Moto cell, Play reports an **uncertified device**" | 本仓 `archive/20261219-reports-old/droidloom-feasibility-plan-20261030.md` §1.5（引上游 commit `0af7b9b` 快照） |
| 身份结果（三家一致） | Anbox Cloud 官方：无 GMS、完整性检测会失败；droidloom 上游：PI "not supported claims"；Waydroid 本机实测：`deviceRecognitionVerdict = []` | 三处出处见 A.4 与 `archive/20261219-reports-old/c3-spic-verdict-20261115.md`（本仓实测） |

### B.11 路线横向对照（一张总表）

| 路线 | 形态 | 需 binder | 需 ashmem | 需 SELinux | 需 KVM | 多窗口/桌面集成 | 身份（PI/Widevine） | 本仓定位 |
|---|---|---|---|---|---|---|---|---|
| droidloom | 共享内核 + 私有 ns + 真 Android 用户空间 | ✅（私有 binderfs） | ❌ | ❌（permissive） | ❌ | ✅ 每 task 一 Wayland 窗口 | ❌（上游明文免责） | **G2 主线** |
| Waydroid | LXC 容器 + 真 Android | ✅ | ❌（memfd 即可） | ❌ | ❌ | ❌ 单全屏窗口 | ❌（实测 []） | 冷备 |
| redroid | Docker 容器 + 真 Android | ✅ | ⚠️ 官方仍要（可用 DKMS 模块） | ❌ | ❌ | ❌ | ❌ | 备胎（已降级） |
| Anbox（开源） | LXC | ✅ | ⚠️ | ❌ | ❌ | ❌ | ❌ | 已归档，不用 |
| Anbox Cloud | LXD / Cuttlefish VM | ✅ | — | ❌ | VM 形态要 | ❌（串流） | ❌ | 不适用 |
| ATL + bionic_translation + art_standalone | Java API 重实现 + 宿主 ART | ❌ | ❌ | ❌ | ❌ | ⚠️ 每 App 一 GTK 窗口（无 Android 任务模型） | ❌（GMS 只有 stub） | **未评估的第四形态** |
| libhybris / Halium | HAL 适配（非 App 运行时） | ✅（HAL 侧） | — | — | ❌ | — | — | 不适用（无 blob） |
| ARCVM / Cuttlefish | KVM VM | ✅（guest 内） | 镜像自带 | guest 内可 enforcing | ✅ | ❌ | 取决于 guest 镜像 | 不适用（无 KVM） |

---

## C) 与用户四阶段方案的对齐判定

| 阶段 | 现实里是否已有现成实现 | 公认硬骨头 | 必须上机才能定论 |
|---|---|---|---|
| **① 内核对齐 Android 契约** | **有，且比预想的小**：binder/binderfs（主线自带，7.4 起需 Rust）、memfd（内核标配，无需配置）、dma-heap（`DMABUF_HEAPS_SYSTEM`，本项目已 `=m`）。ashmem **不需要**（5.18 已删，Android 侧已迁 memfd）。SELinux **不能对齐**（无 namespace，一内核一 policy） | SELinux 是**结构性不可解**，不是工程量问题；binder 在 7.4 上的 Rust 前置是**新引入的构建门槛** | ✅ `mount -t binder` 在本机 7.4 核上能不能成、`BINDER_CTL_ADD` 三个设备能否建出 |
| **② 最小用户空间（bionic/property/liblog/SELinux 语义）** | **有两条现成实现，且互为反面**：(a) 容器路线**不写兼容层**——直接跑真 Android 用户空间（property_service/init/logd 都是真的）；(b) ATL 路线把 property/liblog 桩到"一个文件几十行"（`bionic_translation`），但语义丢失 | 真难点是**语义而非 API**：`ro.*` 全空 ⇒ 指纹类/GMS 类判断直接失败；permissive 被检测 | ⚠️ 桩化后的 property 表要覆盖哪些 key 才能让目标 App 起得来（只能拿目标 App 试） |
| **③ 图形与系统服务契约（gralloc/SF/HWC + PMS）** | **最贵的一段，且已有付费证明**：droidloom 的答案是"**自己写 Composer + 改 AOSP SurfaceFlinger + minigbm 线性 dma-heap 后端 + 私有 frame-timeline/binderfs/text-input 契约**"，这是它整个产品的核心工作量；ATL 的答案是"**根本不实现**"（GTK 窗口 + 宿主 EGL，没有 SF、没有 gralloc、没有 HWC）——代价是没有 Android 的任务/多窗口语义、SurfaceView/GL 类 App 靠 shim | ✅ **gralloc/SF/HWC 契约 = 真硬骨头**（要同时满足 HWC validation、fence/syncobj、damage、per-layer 缓冲池）；PMS 反而**不是**硬骨头：容器路线用真 PMS，ATL 用 AOSP 派生 `PackageManager`/`PackageParser` 在进程内实现（`src/api-impl/android/content/pm/`） | ⚠️ ATL 的 GTK 渲染路径在 Adreno/freedreno 上的实际可用性（未测）；droidloom 的 per-task 多窗口在本机的帧率/发热（本仓仍"未取证"） |
| **④ 应用运行与身份（ART/GMS/PI/Widevine）** | ART **有**（`art_standalone` 在维护，2026-12-01 仍有提交）；GMS **有容器方案**（Waydroid GAPPS + 自助注册 / redroid + MindTheGapps / droidloom GApps add-on）；PI/Widevine **三家都做不到**，且是**同一个根因**（无 TEE + 无 verified boot + 无 SELinux enforcing） | ✅ **身份是终局硬骨头**：需要硬件密钥证明链，容器/翻译层形态里不存在 | ⚠️ 只有"某一档 PI 是否偶然通过"这类取证问题需上机（本仓已实测 `[]`，不需重测） |

**结论（推断，但由上面事实直接推出）**：
- 用户设想里**最容易被高估的是阶段 ①**（以为要对齐一大堆 Android 契约，实际只剩 binder 一件，且主线已给），**最容易被低估的是阶段 ②**（API 桩一天能写完，语义桩要按 App 逐个试）。
- **阶段 ③ 无法自研绕开，也不必自研**：droidloom 已经把它做完了并开源（GPL-3.0），自研 = 重走它 3 个月的路。
- **阶段 ④ 的"身份"部分不该进入任何 plan 的承诺项**——三份独立来源（上游 threat-model、Canonical 文档、本仓 PI 实测）指向同一结论。

---

## D) 三条可执行的 spike

> 三条都**只读/可回滚**，都不动 a 槽，都能在一台单元上做完。工作量是**我的估计**（标"推断"），判据是**可复现命令**。

### S1（推荐先做）内核契约体检：7.4 上的 binder 到底在不在

- **目的**：把 A.1 的"7.4 符号改名 + 本仓两份 .config 不一致"变成一条实测结论；这是 droidloom 主线的前置门。
- **动作**：在 `wt/nt36536-20261201` 的 7.4 树上 `scripts/build-kernel.sh` 用**显式 fragment** 设 `CONFIG_ANDROID_BINDER_IPC_RUST=y`（旧名 `CONFIG_ANDROID_BINDER_IPC` 在 7.4 会被 `olddefconfig` 静默丢弃——这本身就是判据之一），起 QEMU 对照（`scripts/qemu-full-chain-smoke.sh`，~35 s/轮），再上机一次。
- **判据**（逐条真/假）：
  1. `grep -c ANDROID_BINDER_IPC_RUST /boot/config-$(uname -r)` ≥ 1 且 `CONFIG_ANDROID_BINDER_IPC` 不存在；
  2. `mount -t binder binder /tmp/bfs` 成功，`/tmp/bfs/binder-control` 存在；
  3. 用 `BINDER_CTL_ADD` 建 `binder/hwbinder/vndbinder` 三个节点成功（`ls /tmp/bfs`）；
  4. `/dev/dma_heap/system` 存在（`modprobe system_heap` 后）；
  5. droidloom cell 能 `droidloomctl start` 到 `Android is ready`。
- **工作量**：**半天**（推断：内核重编 ~1 次 + QEMU 2 轮 + 上机 30 min）。
- **与主线关系**：**补充**（不是替代）。它把 §6 里"内核 binder 已开"的旧读数变成 7.4 的实测读数，同时消掉一个静默失败点（旧符号被丢弃）。

### S2 把 ATL 当"第四形态"实测一次（零内核契约）

- **目的**：验证 B.6/B.7 的断言——「不碰 binder/ashmem/SELinux 也能跑一批真实 APK」。如果成立，它给项目提供一个**不受内核契约与 SELinux 天花板影响**的窄用途备胎（单 App、无 GMS、无多窗口）。
- **动作**：在设备 rootfs（Debian 13 aarch64）上编 `bionic_translation` + `art_standalone` + ATL（或直接在容器里跑 Alpine edge 的 `android-translation-layer` 包先做可行性预判）；跑 3 个 APK：1 个纯 Java（如 Gravity Defied 测试包）、1 个带 native .so 的 GLES 样例（`gles3jni.apk`）、1 个目标日常 App。
- **判据**：
  1. `ls /dev/binder* /dev/ashmem 2>&1` 全 ENOENT 的前提下，3 个 APK **≥2 个**能起到首帧；
  2. GLES 样例出帧（`WAYLAND_DEBUG` 或 `grim` 截图非空）；
  3. 单 App 常驻 10 min 不崩；
  4. 记录**失败模式清单**（缺哪个类/符号），作为"这条路对我们值不值"的证据。
- **工作量**：**1–2 天**（推断：`art_standalone` 的 aarch64 构建是主要不确定项；Alpine 包可先做 30 min 预判）。
- **与主线关系**：**补充（窄场景备胎）**，**不是替代**——它没有 Android 任务模型、没有通知/多窗口/输入法链路，与 G2「Android 应用进 Phosh 桌面」的目标只部分重叠。

### S3 阶段 ① 断言取证：Waydroid 冷备在"纯 memfd + 无 ashmem + 无 SELinux"下是否真的能起

- **目的**：把 A.2/A.4 的"ashmem 不需要、SELinux permissive 足够"从文档结论变成**本机实测**；这条同时给冷备路线的恢复判据补一条硬门槛（对应既有 F8 推翻条件）。
- **动作**：恢复 Waydroid 冷备（既有 A7 流程，60–90 min），**显式确认内核无 ashmem**（`lsmod | grep -c ashmem` = 0），`waydroid init -f` 生成 memfd 配置，起会话。
- **判据**：
  1. `waydroid status` = RUNNING；`dmesg | grep -ci ashmem` = 0 且容器内 `getprop ro.build.version.sdk` 有值；
  2. 容器内 `getenforce` 的实际输出（记录，不作承诺）；
  3. 一个 App 能装能起（`waydroid app install` + 启动）；
  4. 恢复总耗时实测（喂给 F8 的"< 30 min 即改判热备"判据）。
- **工作量**：**2–3 h 设备窗**（推断）。
- **与主线关系**：**补充**（服务冷备转正判据 F8），与 droidloom 主线无冲突；如果 S1 失败（7.4 binder 起不来），S3 就是**临时替代**的唯一可运行形态。

---

## 矛盾 / 缺失证据（不擅自调和）

1. **符号名 vs 新闻口径**：hwbusters（2026-09-19）称删除补丁 *"rewires the standard Binder config symbol to depend on Rust being enabled"*，暗示 `CONFIG_ANDROID_BINDER_IPC` 仍在、只是加了 Rust 依赖；但 **7.4-rc3 与 master 的实际 Kconfig 里该符号不存在，只有 `ANDROID_BINDER_IPC_RUST`**。以源码为准，新闻口径视为不准确（记录在案）。
2. **本仓两份 .config 互相矛盾**：`7.3.1` 有 `CONFIG_ANDROID_BINDER_IPC=y`，`7.4.0-rc5` 一个 binder 符号都没有。二者不可能同时对同一台设备成立 ⇒ **必须 S1 上机定论**；本文不替你选。
3. **旧报告口径待更正**：`archive/20261219-reports-old/droidloom-feasibility-plan-20261030.md` §2.3 把 `CONFIG_ANDROID_BINDERFS=y` 当现状；在 7.4 上该符号已并入 binder 驱动，**符号不存在**（挂载行为不变）。本文只指出，不改该文件。
4. **`art_standalone`/`bionic_translation` 的许可未核实**（两个仓都无 LICENSE 元数据读数）。ATL 本体是 GPL-3.0；下游两件若许可不同，会影响"能不能直接链接进我们的分发"。**未核实**。
5. **`liblog.so` 由谁提供未核实**：ATL 树里没有 liblog 实现，靠 `dlsym` + fallback；带 `DT_NEEDED liblog.so` 的 native 库如何解析，我没找到证据。
6. **redroid 在 Android 13+ 是否真的仍需要 ashmem 未核实**：官方 quickstart 仍 `modprobe ashmem_linux`，但镜像是否只在老版本用，文档没写。
7. **取不到的页面**：`lore.kernel.org` 搜索页 403；`docs.waydro.id` 单页是 JS 渲染（改用官方 `llms-full.txt` 全文，等效）；`git.kernel.org` 的 `log/drivers/staging/android/ion` 页返回空壳（所以 ION 从 mainline 移除的具体 commit 未核实）；`torvalds/linux` 的 `v7.4` 正式 tag 尚不存在（只有 `v7.4-rc3`）。

---

## Sources

**Kept（按用途）**
- LWN《Removing binder.c》(2026-10-30) <https://lwn.net/Articles/1102982/> — C binder 删除与 7.4/7.3 分界的唯一一手叙述。
- `torvalds/linux` v7.3 / v7.4-rc3 / master `drivers/android/Kconfig` — 符号存在性的最终裁决（源码优先于新闻）。
- `android.googlesource.com` android-mainline `drivers/android/Kconfig` — 回答"ACK 里 C binder 是否仍在"。
- kernel.org《The Android binderfs Filesystem》 — 挂载与 `BINDER_CTL_ADD` 的官方语义。
- commit `721412ed3d81`（staging: remove ashmem, 2022-03-15） — ashmem 死刑判决书，含"replacement is memfd"。
- LPC 2025《Transitioning Android from ashmem to memfd》PDF — Android 侧迁移与 ioctl 兼容层。
- AOSP《Transition from ION to DMA-BUF heaps》(2026-10-09) — ION/DMA-BUF 的官方取舍与 GKI 事实。
- kernelnewbies Linux_5.6 + docs.kernel.org dma-buf-heaps — dma-buf heaps 的主线起点与 UAPI。
- LWN《SELinux namespace support》(2025-06-10) + 7.4 树 `security/selinux/Kconfig` — "一内核一 policy"的现状与"上游在做但没合"。
- Canonical Anbox Cloud《Compatibility considerations》 — 商业厂商自述 SELinux 关闭/无 GMS/完整性失败（最有力的负证据）。
- waydroid/waydroid#1179 — Waydroid 至今无 SELinux 的社区状态。
- `docs.waydro.id` `llms-full.txt` — binder + memfd/ashmem 要求、GAPPS、Play 自助注册。
- `bionic_translation` `libc/libc.c`、`libc/libc-misc.c` — property 桩的最小实现原文。
- ATL `doc/Architecture.md`、`doc/Build.md`、README、LICENSE — 切点哲学、依赖链、许可、已知限制。
- GitLab API（ATL / art_standalone / bionic_translation）+ Alpine 包索引 — 活跃度与"已发行"证据（aarch64 有包）。
- `gh api` 元数据（droidloom / waydroid / redroid-doc / anbox / libhybris / casualsnek）— 全部维护状态数字。
- droidloom `README.md` / `docs/threat-model-v2.md` / `docs/architecture.md` / `docs/contracts/binderfs-v1.md` — 它的形态、私有 binderfs、Composer/SF 工作量、身份免责。
- chromeos.dev ARCVM 文章(2022-03-28) + crosvm README — VM 形态的官方动机（"containers do not meet our security standards"）。
- 本仓 `TASKS/ANDROID-COMPAT.md`、`archive/20261219-reports-old/android-compat-route-decision-20261128.md`、`build/elden-tree`（7.4-rc3）、`wt/*/.config` — 本地现状与反差证据。

**Rejected**
- 各类 SEO 汇总/论坛转述（shattered.io、codersera、medium、xda、emteria）— 只作线索，未用于任何结论。
- windowsforum / freenode / fosslinux 关于 binder 的三篇 — 与源码冲突且互为转述，只保留作为"二手口径"注记。
- hwbusters — 因其"rewires the standard symbol"表述与实际 Kconfig 冲突，仅作背景引用并明确标注冲突。
- 各类 `*_translation_layer` fork（mortelil / killerdevildog / dasmatus / external-mirrors）— 未验证能力，只作"存在"证据。

---

## 下一步（只列真正值得的）

1. **先做 S1**（半天），因为它是唯一可能"让主路线直接不通"的未知项。
2. 若 S1 绿：把 §6 的"内核 binder 已开"表述按 7.4 符号改写（这是文档债，不是新结论）。
3. 若 S2 判据 ①/② 通过：把 ATL 记成"窄场景备胎（无 GMS/无多窗口/无输入法集成）"，并在 `TASKS/ANDROID-COMPAT.md` 的路线表里加一行**第四形态**（当前表里没有它）。
4. 不再调研的方向：ashmem 兼容（已死）、ION（已死）、"自研 SurfaceFlinger 替代"（droidloom 已做完，GPL-3.0 可直接消费）。

---

## 本文未核实项（不得当结论用）

1. **ION 从 mainline 移除的具体 commit/版本号**（只证实：ACK `android12-5.10` 于 2021-03-01 关 `CONFIG_ION`；本仓 7.4 树无 ION）。
2. **`art_standalone` 与 `bionic_translation` 的许可证**（GitHub/GitLab 元数据均无 license 字段；未读其 COPYING）。
3. **`liblog.so` 在 ATL 形态下的提供者**（树内无实现，靠 `dlsym`；native 库 `DT_NEEDED` 如何满足未验证）。
4. **redroid 新版镜像（A13+）是否仍实际使用 ashmem**。
5. **droidloom `base` 包的最新版本号与大小**（我只逐项枚举了 `image`/`runtime` 的 aarch64 资产；`base` 仍按本仓旧读数 0.1.0-49）。
6. **Waydroid 镜像内部的实际 SELinux 模式**（未解开镜像看 `init`/`bootconfig`；只有 issue 与文档的间接证据）。
7. **ATL 在 Adreno/freedreno 上的渲染质量与性能**（无任何实测）。
8. **`reveny/Android-Compatibility-Layer`、`SGNight/Arm-NativeBridge` 的真实能力**（只看过元数据与描述）。
9. **`torvalds/linux` v7.4 正式 tag 的 Kconfig**（该 tag 在镜像上尚不存在，只有 `v7.4-rc3`；结论基于 rc3 + master，二者一致）。

---

```acceptance-report
{
  "criteriaSatisfied": [
    {
      "id": "criterion-1",
      "status": "satisfied",
      "evidence": "报告含 A/B/C/D 四段：A 段 5 项逐条事实判定（binder/ashmem/dma-buf/ION/SELinux/property+liblog，每项带表格与出处日期）；B 段 10 条路线各一张表 + 一张横向总表；C 段四阶段对齐判定表（现成/硬骨头/需上机）；D 段 3 条 spike 各带可复现判据与工作量；结尾列 9 项「本文未核实项」。所有数字均带 URL 或本机命令出处。"
    }
  ],
  "changedFiles": [
    ".pi/sessions/subagent-artifacts/outputs/aea5905c-c473-4539-938c-bb0d95e70a21/research.md"
  ],
  "testsAddedOrUpdated": [],
  "commandsRun": [
    {
      "command": "gh api repos/{denialwm/droidloom,waydroid/waydroid,remote-android/redroid-doc,anbox/anbox,libhybris/libhybris,casualsnek/waydroid_script}",
      "result": "passed",
      "summary": "取维护状态/许可/star/issue 数，全部带 2026-12-02 时间戳"
    },
    {
      "command": "curl raw.githubusercontent.com/torvalds/linux/{v7.3,master}/drivers/android/Kconfig + android.googlesource.com android-mainline Kconfig",
      "result": "passed",
      "summary": "确认 7.3 有 4 个 binder 符号、master 只剩 _RUST、ACK 仍保留 C binder"
    },
    {
      "command": "grep in build/elden-tree (7.4-rc3): drivers/android/Kconfig, security/selinux/Kconfig, drivers/staging, drivers/dma-buf/heaps",
      "result": "passed",
      "summary": "本机树确认：无 ANDROID_BINDERFS 符号、无 SELINUX_NS、无 drivers/staging/android、有 dma-buf heaps"
    },
    {
      "command": "curl gitlab API (ATL, art_standalone, bionic_translation) + tar 快照 wc -l + pkgs.alpinelinux.org aarch64 查询",
      "result": "passed",
      "summary": "ATL 活跃至 2026-12-01、GPL-3.0、858 java/337k 行、Alpine edge aarch64 已打包"
    }
  ],
  "validationOutput": [
    "A 段核心事实：7.4-rc3 与 master 的 drivers/android/Kconfig 只有 ANDROID_BINDER_IPC_RUST（无 ANDROID_BINDER_IPC / ANDROID_BINDERFS）；ACK android-mainline 仍两者都有。",
    "B 段核心事实：droidloom pushed 2026-11-30、release 56、aarch64 image 68,281,034 B；Waydroid 1.6.3 (2026-05-28)；redroid-doc 最后实质提交 2025-06-29；Anbox 归档 2024-02-06；ATL 活跃至 2026-12-01 且 Alpine aarch64 有包。",
    "C 段核心判定：阶段①只剩 binder 一件且主线已给（ashmem 已删、SELinux 无 namespace）；阶段③ gralloc/SF/HWC 是真硬骨头且 droidloom 已付过代价；阶段④身份三家一致不可达。"
  ],
  "residualRisks": [
    "ION 从 mainline 移除的具体 commit 未核实（lore.kernel.org 403、git.kernel.org log 页空壳）；本文只据 AOSP 文档 + 本机 7.4 树无 ION。",
    "art_standalone / bionic_translation 的许可证未读到 COPYING，若与 ATL 的 GPL-3.0 不同会影响分发判断。",
    "本仓两份 .config（7.3.1 有 binder、7.4.0-rc5 无 binder）互相矛盾，本文只记录不裁决，需 S1 上机定论。",
    "Waydroid 镜像内部 SELinux 实际模式仅有间接证据（issue #1179 + 文档），未解镜像核实。"
  ],
  "noStagedFiles": true,
  "diffSummary": "新增一份调研报告（无代码改动、无仓内文件修改）。",
  "reviewFindings": [
    "no blockers"
  ],
  "manualNotes": "任务说明里的产出路径是 archive/20261219-reports-old/android-compat-no-aosp-research-20261202.md，但本次运行的权威输出路径被指定为 subagent-artifacts 下的 research.md，故按后者落盘；父级如需入仓请复制到 archive/20261219-reports-old/android-compat-no-aosp-research-20261202.md。另外两点需要父级注意：(1) 发现 7.4 已把 binder config 符号改名为 CONFIG_ANDROID_BINDER_IPC_RUST 且删掉 CONFIG_ANDROID_BINDERFS，本仓 7.4 配置里 binder 完全缺失（grep 零命中），这与旧报告'内核 binder 已开'的口径冲突，属可能让主路线直接不通的未知项，建议优先做 S1；(2) 发现第四条未列入路线表的形态：ATL + bionic_translation + art_standalone（零内核契约，Alpine aarch64 已打包），建议评估是否作为窄场景备胎登记。"
}
```
