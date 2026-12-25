# Research: 不编译 AOSP，在本机（SM8750P / mainline Linux + Phosh）跑安卓软件

- **取数窗口**：2026-12-02T14:00–14:55Z（在线读取逐条标日期）；本机只读（`tar tf`/`grep`/`gh api`，零下载 >200 MB、零 clone、零设备动作）。
- **口径三类**（本报告的核心分类器，后文每条路线都按它打标）：
  - **(a) 零自建**：只用上游预编译发布件（droidloom 的 pacman 包、Waydroid 的 OTA 镜像、redroid 的 docker 镜像、Cuttlefish 的 ci.android.com 预建镜像、distro 里的 ATL 包）。
  - **(b) 少量自建但不碰 AOSP**：宿主 Rust 件、内核模块、合成器补丁、distro 打包。
  - **(c) 一改 Android 侧就回 AOSP**：只要动 `system`/`system_ext`/`vendor` 分区内容或 Soong-only 模块，就必须 `repo`+Soong 构建。
- **与既有结论的关系**：建立在 `TASKS/ANDROID-COMPAT.md §6`、`archive/20261219-reports-old/android-compat-route-decision-20261128.md`、`archive/20261219-reports-old/droidloom-fork-survey-20261128.md`、`TASKS/dim/D24.md`、`TASKS/next/T73.md`、`archive/20261219-reports-old/android-compat-no-aosp-research-20261202.md`（同日另一条 lane，本文不重复其内核契约部分，只在其上补"是否需 AOSP"这一轴）之上；冲突处显式标注。

---

## Summary

「运行安卓应用」在 2026 年**已经可以在不编译 AOSP 的前提下成立**：droidloom、Waydroid、redroid、ATL 四条路线的**消费侧**都是纯预编译件（a 类），本机现在跑的 droidloom 就是证据——自 `0.1.0-49` 起上游 `base` 包（903 MB，含未改动的 Android 基础分区）**八个版本没动过**，每次升级只下 `image`（68 MB）+`runtime`（11 MB）。
但"改 Android 侧"这条线**没有便宜的出口**：droidloom 的 `image` 包里装的全是 Soong 产物（`surfaceflinger`、`composer3-service.droidloom`、`SystemUI.apk`、`DroidloomIME.apk`、`vendor.raw.img`），改其中任何一个都要回到 AOSP（`Android.bp:593` 明写 composer 是 Soong-only，T73 已经撞上）；上游为此要 120 GiB + 数小时，我们只是**把这份成本外包给了上游发包**。
在六条必查路线里，**GSI 直跑与 Cuttlefish 在本机判死**（前者缺 Treble vendor 实现，后者缺 KVM），**Waydroid/redroid/ATL 成立但形态与身份等级各有明确上限**。

---

## Findings

### 0. 先把"完全不编译 AOSP"量化：droidloom 是本机唯一带结构证据的样本

| 事实 | 数字/原文 | 出处 | 类型 |
|---|---|---|---|
| 上游把 Android 拆成「不动的 base + 重建的 image」 | *"The build reuses pinned Android base partitions and rebuilds modified components."* | `docs/architecture.md:37`（本机 `~/dl-droidloom-51/src/droidloom`，源 0.1.0-51） | 直接（源码文档） |
| `base` 是**唯一**且**不变**的资产 | `droidloom-base-0.1.0-49-aarch64` = 903,293,629 B；`image` 有 50/51/52/53/54/55/56 七个版本，`base` 只有 49 一个 | `gh api repos/denialwm/droidloom/releases/tags/packages`，2026-12-02 实测 | 直接（API） |
| 单次升级的真实体量 | image `0.1.0-56-aarch64` = 68,281,034 B；runtime = 11,348,618 B；官方安装文档：*"about 975 MiB to download and 2.5 GiB installed … Most of that is `droidloom-base`, which an update downloads again only when Android's base partitions change."* | 同上 + `docs/INSTALL.md:22-24` | 直接 |
| `image` 包里到底是**谁编的** | 302 个条目，含 `usr/lib/droidloom/images/images/vendor.raw.img`、`runtime/bin/surfaceflinger`、`runtime/bin/android.hardware.graphics.composer3-service.droidloom`、`runtime/ime/DroidloomIME.apk`、`runtime/ime/DroidloomHome.apk`、`runtime/systemui/SystemUI.apk`、`runtime/lib64/libdroidloom_composer_aidl.dylib.so` | 本机 `tar tf ~/dl-droidloom-51/droidloom-image-0.1.0-51-aarch64.pkg.tar.zst`，2026-12-02 | 直接（一手实测） |
| 上游为编这些东西付的代价 | *"Allow **120 GiB free** for a fresh build, including sources, toolchains, compiler outputs, downloads and temporary package staging."* | `docs/BUILDING.md:334` | 直接 |
| 我方缺陷台账里"AOSP 相关"的占比 | 29 条：**(a) 纯宿主用户态可修 13**、**(b) 需重编 Android 镜像 4**（其中 2 条已被上游 release 52 修掉）、(c) 需上游改架构 4、(d) 环境 7、未取证 1 | `archive/20261219-reports-old/android-compat-route-decision-20261128.md §1.3`（本仓既有台账） | 直接（本仓，可复算） |

**推论（我的判断，非来源原话）**：对本项目而言，"不编译 AOSP"这件事**不是一种技术选择，而是一个上游合同**——`a` 类能力我们全额享受（97% 的升级流量是宿主件与小镜像），`c` 类代价被上游承担；**合同唯一的破裂点在 (b) 类，即"我们想自己改 Android 侧的那 4/29 条"**。

---

### 1. droidloom（现主路线）：发布件形态 = a 类消费 + c 类边界

| 项 | 结论 | 证据 | 类型 |
|---|---|---|---|
| **是否需 AOSP 构建** | **消费侧不需要**（装 3 个 pacman 包）；**自改 Android 侧必须**（见下条） | `docs/INSTALL.md:10-60`；`gh api` 资产清单 | 直接 |
| 发布件是否 prebuilt runtime/framework | **是**。`runtime`（11 MB，9 个 Rust 宿主程序 + 契约库）与 `image`（68 MB，重建过的 Android 件 + `vendor.raw.img`）都是成品 `.pkg.tar.zst`，`source-0.1.0-56.tar.gz`（4,218,660 B）只是可选源码快照 | `gh api` 资产；本机 `tar tf` | 直接 |
| 什么改动会逼你进 AOSP（**T73 那一类**） | composer 一侧是 **Soong-only 边界**：`Android.bp:593-596` 原文 *"Soong-only boundary between frozen Composer V5 Binder types and the safe platform-independent state machine. Keeping this as a vendor module forces Soong to select the vendor AIDL variant used by the eventual HAL service."*，模块 = `rust_library { name: "libdroidloom_composer_aidl", vendor: true, … }`；同文件 `:622` 的 `rust_test` 也注明 *"Exercises the Soong-only Composer boundary against the exact frozen Android AIDL types."* | 本机源 `0.1.0-51`，2026-12-02 实读（行号对 51 版） | 直接（一手源码） |
| 与 T73 的一致性 | **完全一致，且现在能给出机制解释**：T73 说"composer-aidl 是 Soong-only（`Android.bp:597`），本机无 AOSP 树 ⇒ 补丁无法自己编"，我读到的是 `:593-596` 注释 + `:596` 起的 `rust_library`（T73 记的 597 是同一块的行号漂移）⇒ 结论不变，**只是行号需按版本核对** | T73 vs 本轮实读 | 直接 |
| GApps 变体 | 上游自 release 56 起把 `droidloom-gapps` 变成**正式发布件**：`droidloom-gapps-4.9.20260513-49-aarch64` = **497,259,045 B**（上传 2026-11-28T20:56:57Z），`pkgrel=49` 绑定的正是唯一 `base 0.1.0-49` ⇒ **零编译**可上；代价 = 要求"Android 从未首启"，即换数据目录（数据清零） | `gh api` 资产实测；本仓 `archive/20261219-reports-old/triage-20261202.md:29`、`TASKS/sessions/2026-12-02-用户清单六项排查.md:8` | 直接 |
| 本机可行性 | **已在跑**（设备 54；上游 56）。但 56 有 open **#80**（*"droidloom-wayland exits when the idle composition-target release races an in-flight buffer (cell restarts)"*，2026-11-30T11:47:41Z，0 评论）⇒ 现口径"55 可上、56 等修" | `gh api repos/denialwm/droidloom/issues/80`，2026-12-02 实测；本仓 triage 同结论 | 直接 |
| 上游健康度（2026-12-02） | `pushed_at` 2026-11-30T00:53:24Z、649 ★、40 open issues、建仓 2026-09-06；`main` tip `d955ce2 "Package release 56"` | `gh api repos/denialwm/droidloom` + `/commits?per_page=5` | 直接 |
| 工作量 | 日常：每次升级 15 min + 冒烟 15 min；**要自改 Android 侧：一次 120 GiB + 数小时 + 镜像回归**（推断，依 `BUILDING.md:334` 与 D24 §3 的 120 GiB 口径） | — | 推断 |
| 风控/完整性 | 上游明文免责 PI；无 SELinux LSM ⇒ permissive；Widevine 无。本机实测层面：cell `Android is ready`、adb 在线（既有结论） | `archive/20261219-reports-old/android-compat-route-decision-20261128.md §3` | 直接（本仓实测） |

---

### 2. Waydroid（冷备）：教科书式的 a 类，零编译到"连内核模块都不用编"

| 项 | 结论 | 证据 | 类型 |
|---|---|---|---|
| 镜像来源 | 官方 OTA 通道，`waydroid init` 只下载 zip：System `<https://ota.waydro.id/system>`、Vendor `<https://ota.waydro.id/vendor>` | `docs.waydro.id/usage/install-on-desktops`（2026-12-02 取） | 直接（官方文档） |
| arm64 镜像实际状态（本轮新实测） | 通道 `ota.waydro.id/system/lineage/waydroid_arm64/VANILLA.json`：**154 个构建**，版本只有 `17.1/18.1/20.0`；**最新 `lineage-20.0-20260927-VANILLA-waydroid_arm64-system.zip` = 912,267,974 B**；GAPPS 通道同一版 = **1,326,476,767 B** | `curl` OTA 索引 JSON，2026-12-02 | 直接（一手实测） |
| 是否零编译 | **是**：包来自 distro 仓（Debian 13 在 backports），镜像是上游 zip，内核只要 `binder` + `ashmem 或 memfd` | 同上 + `docs.waydro.id` 全文（既有 lane 引："make sure your kernel supports binder and either ashmem or memfd"） | 直接 |
| 主线内核需要什么 | binderfs（本机已实测 `binder on /dev/binderfs`，`CONFIG_ANDROID_BINDER_IPC=y / BINDERFS=y` 见 7.3 树）、memfd（标配）；**ashmem 不需要**（5.18 删除）；LXC + `--privileged` 级命名空间 | 本仓 `archive/20261219-reports-old/android-compat-20261026.md:282-296`（实测）；`archive/20261219-reports-old/android-compat-no-aosp-research-20261202.md §A.2` | 直接（本仓实测） |
| 本机历史缺口 | **未初始化**（`waydroid status` → not initialized，2026-11-27 实测）；恢复 = A7 流程 **60–90 min**（重装 + `waydroid init` + 回刷 vendor.img + 三套自编 HAL 部署 = b 类自建件） | `archive/20261219-reports-old/android-compat-route-decision-20261128.md §0 J3/§4.1` | 直接 |
| 工作量 | 恢复 60–90 min 设备窗；日常 0（冷备不追版本） | 同上 | 直接 |
| 风控/完整性 | 本机实测 `deviceRecognitionVerdict = []`（PI 三档全不满足）、Widevine **只有 ClearKey**；GMS 登录本机实测通过 | `archive/20261219-reports-old/c3-spic-verdict-20261115.md`、`§3` | 直接（本仓实测） |

> **与本仓旧口径的对照**：`TASKS/ANDROID-COMPAT.md §6-A` 判"LOS 23.2 无 ARM64 镜像、维持 LOS 20 不追新"——本轮实测**支持**该裁决，并补一条日期：arm64 通道最新构建是 **2026-09-27**（不是"停更"，是"仍在 LOS 20 上滚"）。

---

### 3. GSI 直跑：本机**不成立**，缺的不是镜像而是 vendor 实现

| 项 | 结论 | 证据 | 类型 |
|---|---|---|---|
| GSI 是什么 | *"a system image with adjusted configurations … considered a pure Android implementation … that any Android device running Android 9 or higher can run successfully"* | `source.android.com/docs/core/tests/vts/gsi`（Last updated 2026-10-09；2026-12-02 取） | 直接（官方） |
| 为什么它"能跑任何设备" | 因为 Android 被切成两半：*"Mainline achieves this by splitting Android into two distinct parts: **the hardware-specific vendor implementation** and the generic Android OS framework … A versioned interface, called the vendor interface (VINTF), is enforced between them."* | `source.android.com/docs/core/architecture/partitions/shared-system-image`（2026-12-02 取） | 直接（官方） |
| 前提条件 | *"Fully Treble-compliant. Launched with Android 9 (API level 28) or higher"*；*"Attempting to flash a GSI to a non-compliant device could result in your device becoming non-bootable"*；刷法需 fastboot/fastbootd + `--disable-verification flash vbmeta` + `fastboot -w` | `developer.android.com/topic/generic-system-image`、`source.android.com/docs/core/tests/vts/gsi`「Requirements for flashing GSIs」 | 直接（官方） |
| 本机的实际缺口 | 我们**没有任何 vendor 实现**：a 槽原厂 vendor 已弃（"a 槽可弃"裁决），主线内核上不存在 Android HAL 的 `.so` 实现；GSI 期望的 `vendor`/`odm` 分区与 `vendor_boot`、`vbmeta`、HAL 清单（gralloc/composer/audio/camera/sensors…）一个都没有 | 本仓 `TASKS/ANDROID-COMPAT.md §3`（a 槽可弃）+ 上条官方定义 | 推断（由官方契约 + 本仓现状推出） |
| 若真要做 | 等于自己写整个 vendor 分区：gralloc/composer/audio/camera/sensors HAL + vendor SELinux policy + VINTF manifest + AVB 签名链 ⇒ **这正好是 droidloom 与 Waydroid 已经分别做完的事**（droidloom = `vendor.raw.img`；Waydroid = MAINLINE vendor img） | 见 Finding 1/2 的包内容 | 推断 |
| 结论 | **GSI 不是一条"独立路线"，只是别人 vendor 实现的上半身**；在本机它把工作量放大到 ≥ 整个 vendor 适配，且要触碰 vbmeta/AVB（风控等级最高）。**判死（不作为路线）** | — | 推断 |

---

### 4. 容器 / 虚拟机预建镜像

| 子路线 | 是否需 AOSP | 需哪些自建件 | 本机可行性 | 证据 | 类型 |
|---|---|---|---|---|---|
| **redroid** | **否**（docker 镜像含完整 Android，含 Android 16 `16.0.0-latest`） | **b 类一样：`ashmem_linux` 内核模块**（mainline 无 ashmem，官方 quickstart 仍 `modprobe ashmem_linux`；`redroid-modules` 用 DKMS 供 out-of-tree 模块）；容器需 `--privileged` | **中**：binder 我们有，ashmem 要编外挂模块（不碰 AOSP）；形态 = 单窗口/无桌面集成；本机未装 | Docker Hub `redroid/redroid`（2026-12-02 取）；`github.com/remote-android/redroid-doc` README；`archive/20261219-reports-old/android-compat-no-aosp-research-20261202.md §B.3` | 直接（文档）+ 推断（本机未验） |
| **Cuttlefish** | **否**（镜像与 host 包都是 ci.android.com 预建：`aosp_cf_arm64_only_phone-userdebug` + `cvd-host_package.tar.gz`） | 无（`bin/launch_cvd` 即起；需 `cuttlefish-base/user` deb + `kvm` 组） | **否**：官方第一句 *"Cuttlefish is a virtual device and is dependent on virtualization being available on the host machine … make sure that … KVM is available … `find /dev -name kvm`"*；本机（平板）无 KVM（消费者机 hyp 由 XBL 在 secure-boot 链内加载，mainline EL1 拿不到） | `source.android.com/docs/devices/cuttlefish/get-started`（2026-12-02 取）；本仓 `TASKS/ANDROID-COMPAT.md §0 R2` | 直接（官方）+ 直接（本仓结论） |
| **crosvm / QEMU + GSI** | 镜像可预建（GSI 本身在 ci.android.com） | **要写 vendor 实现**（同 Finding 3） | **否**：crosvm 依赖 KVM（本机无）；QEMU **TCG** 可无 KVM 但 Android 用户态在 TCG 下不可用（本仓既有判词"可用但慢，Android 不可接受"） | 本仓 `§0 R2`；`docs/devices/cuttlefish/get-started`（KVM 前提同样适用于 crosvm 起 guest） | 直接 + 推断 |
| （附）Anbox Cloud 的 Cuttlefish 模式 | 镜像预建 | 需 KVM | 否（同上），且**闭源商业** | `canonical.com/blog/2026/06/17/virtualized-android-comes-to-anbox-cloud`（既有 lane 引） | 直接（二手官方博客） |

> **注意一处易混淆**：本报告所在**构建机**（x86_64，`7.0.0-44-generic`）**有** `/dev/kvm`（`crw-rw----+ root kvm`）。那是编内核的宿主，不是 Y700。Cuttlefish 在这台 x86 机器上能跑 x86_64 镜像，但**与"在平板上跑"无关**。

---

### 5. 老 / 旁支

| 路线 | 状态 | 是否需 AOSP | 对本机 | 证据 | 类型 |
|---|---|---|---|---|---|
| **Anbox（开源）** | **已死**：`anbox/anbox` archived，最后 push 2024-02-06；`anbox-modules` 2024-05-26 归档 | 否（当年也靠 distro 包 + 镜像） | 不用（且 ashmem 依赖在新内核上更糟） | `gh api orgs/anbox/repos`（既有 lane，2026-12-02） | 直接（元数据） |
| **libhybris** | 活跃（2026-06-24 push），但**它是 HAL 适配层不是 App 运行时**：*"a way to load drivers compiled for Android from 'regular linux processes'"*，且要一个 *"stripped down Android system … launched as a systemd service or container"* | 否 | **不适用**：它消费**厂商 blob**，我们 GPU 走 freedreno/Turnip，没有可 hybris 化的 Android HAL blob | `github.com/libhybris/libhybris` README（既有 lane 引） | 直接 |
| **Halium（libhybris 的发行形态）** | 维护中但停滞（文档 2023-02-15）；要求 *"a device with a Linux kernel version ≥ 3.10.0"* + systemd + 一批内核 config + 从**已有 Android 设备**取的 vendor 实现 | **否**（用现成 Android vendor 树） | 不适用（同上：无 vendor blob 可搬）；它解决的是"手机上跑 Ubuntu"，不是"Linux 平板跑 APK" | `docs.halium.org`（PDF/epub，2026-12-02 取） | 直接 |
| **ATL（android_translation_layer）+ `bionic_translation` + `art_standalone`**（"Android Runtime for Linux"类） | GitLab 活跃（2026-12-01 仍有提交）；**切点在 App ↔ Java API 之间**：无 `init`/`system_server`/SurfaceFlinger，**不需要 binder** | **否**，而且**连内核契约都不要** | **可行（窄）**：Alpine `edge/testing` **有 aarch64 预编译包** `android-translation-layer`（2026-12-02 实测页面存在）⇒ a 类；代价 = 无 GMS、无 Android 任务模型/多窗口、原生 `.so` 靠 `bionic_translation` 逐符号试 | `pkgs.alpinelinux.org`（aarch64, edge/testing，2026-12-02 实测）；ATL `doc/Architecture.md`；`archive/20261219-reports-old/android-compat-no-aosp-research-20261202.md §B.6/§B.7` | 直接（页面存在）+ 直接（上游文档） |
| **Bliss / Zorin / PrimeOS / Android-x86 等 x86 系** | 活跃 | 否（预建 ISO） | **不适用（架构层面）**：这些是 x86/x86_64 的 Android 发行版（GRUB+内核+KMS 驱动栈全是 PC 假设）。Y700 是 **aarch64 + Adreno 830 + 高通平台**，既无 x86 指令也无 PC 固件；唯一"用上"的方式是在 Box64/QEMU 里跑 x86 Android，那等于把 TCG/翻译开销叠在 Android 上（本仓既有判词：Android 不可接受） | 通用事实 + 本仓 `§0 R2` | 推断（依据架构，无单一来源） |

> 附带一条**不成立但常被误列**的：`EvilBorsch`/`FFT-infra` 等 droidloom 分叉里的 `.deb`/RPM/Nix 打包——它们仍是 a 类（重打包上游件 + 自编宿主 Rust），**不产生新的"AOSP 是否必需"结论**，只影响发行形态（`archive/20261219-reports-old/droidloom-fork-survey-20261128.md §4`）。

---

### 6. 不跑在本机（对照项，适用边界必须写死）

| 方案 | 它到底做什么 | 适用边界（本机） | 证据 | 类型 |
|---|---|---|---|---|
| **scrcpy 串流真机** | *"mirrors Android devices (video and audio) connected via USB or TCP/IP and allows control using the computer's keyboard and mouse"*；需要**一台真 Android 设备**（API 21+，开 USB 调试）；v5.0.1 | 可行但**没有安卓端**：a 槽已弃 ⇒ 只剩①另一台手机/U2 的 stock 分区②云真机。它解决"用大屏操作手机"，不解决"平板本地跑 APK"；对触屏/传感器/相机的**本地**集成零贡献 | `github.com/Genymobile/scrcpy` README（2026-12-02 取） | 直接（官方 README） |
| **云真机**（AWS Device Farm / 各家云手机） | 远端真 SoC 跑 Android，客户端只收流 | 身份/完整性最好（真机），但依赖网络与付费；不能离线；与"设备等价、离线可用"的项目前提冲突 | 通用事实（无单一官方来源，本报告不作数字断言） | 推断 |
| **Box64 / Wine 直接跑 APK 里的原生 `.so`** | Box64 = *"Linux Userspace x86-64 Emulator"*，跑的是 **x86_64 Linux 程序**，且 *"leverages native system libraries (libc, libm, SDL, OpenGL)"*；Wine 跑 **PE/COFF（Windows）** 可执行 | **不成立**，三重错配：①APK 是 zip+dex，入口是 ART/JVM，不是 ELF 可执行；②APK 里的 aarch64 `.so` 链的是 **bionic libc** 与 Android 专有符号，不是 glibc（Box64 只管 x86_64→ARM64 指令翻译，对 aarch64 Android `.so` 完全无用）；③即使换成 x86_64 Android `.so`，仍缺 ART/Java 侧。要"直接跑 `.so`"必须同时有 ART + bionic 兼容层 ⇒ 那就是 ATL/`bionic_translation`，不是 Box64 | `github.com/ptitSeb/box64` README（2026-12-02 取）；ATL `bionic_translation` 自述（既有 lane 引） | 直接（README）+ 推断（错配分析） |
| **（本仓已交付）Box64 + Wine 跑 Steam 游戏** | 跑的是 **Windows x86_64 游戏**，不是 APK | 与 G2 无关，属 G3；不要与"跑 APK"混谈 | `TASKS/ANDROID-COMPAT.md §6-B`（PoC 已成功、0 编译） | 直接（本仓） |

---

## ① 路线 × 是否需 AOSP × 本机可行性 × 风控等级 × 工作量

风控等级口径：**低** = 全在用户态、删了即净；**中** = 需 privileged 容器或 out-of-tree 内核模块；**高** = 需改分区/刷机/动 vbmeta；**极高** = 触 AVB/安全启动链。

| # | 路线 | 类别 | 需 AOSP 构建？ | 需哪些自建件 | 本机可行性 | 风控 | 工作量（推断） | 身份上限（PI / Widevine） |
|---|---|---|---|---|---|---|---|---|
| R3 | **droidloom**（主） | a 消费 / c 边界 | **消费否；改 image 侧是**（composer Soong-only） | 宿主 Rust 件（可选，已有 6 patch）；**内核 binder + dma_heap + nftables** | ✅ 在跑（54；56 有 #80） | 低（共享内核 + 私有 ns，不触分区） | 升级 30 min/次；自改 Android 侧 120 GiB+数小时 | 上游免责 / 无 |
| R1 | **Waydroid**（冷备） | a | **否**（distro 包 + OTA zip） | LXC；可选三套自编 HAL（相机/传感器/马达） | 🟡 未初始化，60–90 min 可恢复 | 低（删容器即净） | 恢复 60–90 min | `[]` / ClearKey |
| R1' | **redroid** | a + b（内核模块） | **否** | 需 `ashmem_linux` out-of-tree 模块（DKMS）；`--privileged` | ⚠️ 未装；理论可行 | 中 | 半天（装模块 + 起容器） | 同 R1 / 无 |
| R4 | **ATL（Alpine 包）** | a | **否** | 无（连 binder 都不要） | ✅ 包存在（aarch64 edge/testing） | 低 | 半天（预判）～1–2 天（自建） | 无 GMS / 无 |
| R5 | **GSI 直跑** | c | **是（等价于重写 vendor）** | gralloc/HWC/audio/camera/sensors HAL + vendor sepolicy + VINTF + AVB | ❌ | 高（刷分区 + vbmeta） | ≥ 数月（= 重走 droidloom 的路） | 取决于自建 vendor |
| R6 | **Cuttlefish** | a | **否**（预建镜像） | 无 | ❌ 无 KVM | 低 | 0（不可用） | 取决于镜像 / 无 |
| R7 | **crosvm/QEMU + GSI** | a + c | 镜像预建，但 vendor 要自建 | vendor 实现 + VMM | ❌（无 KVM；TCG 不可用） | 中 | — | — |
| R2 | **Anbox / libhybris / Halium** | a（旧） | 否 | 需厂商 blob | ❌/不适用 | 中 | — | — |
| R8 | **Bliss/x86 系** | a | 否 | 无 | ❌ 架构不符 | — | — | — |
| R9 | **scrcpy / 云真机** | a（外置） | 否 | 无 | ✅ 但需外部安卓端 | 低 | 15 min | **真机级**（唯一能到 DEVICE/STRONG 与 L1 的形态，但不在本机） |

---

## ② 推荐排序 + 推翻条件

**排序（现口径下的净收益/成本）**

1. **R3 droidloom = 主路线，维持**（2026-11-28 用户裁决不动）。"不编译 AOSP"在本路线成立的方式是**把 AOSP 成本外包给上游发版**：base 不动、image 68 MB。**唯一要守的纪律 = 不接 image 侧需求**（T73 那类）。
2. **R1 Waydroid = 冷备，维持**；它是"零编译"最彻底的一条（连内核模块都不用编），只在"相机/音频/传感器/GMS 登录"变成日常需求时转正（`F5`）。
3. **R4 ATL = 新增窄备胎，建议登记**（本轮唯一"应该新增"的路线）：唯一**不要求 binder** 的形态，能覆盖"内核 binder 在 7.4 上出问题"的极端场景（同日另一条 lane 的 S1 spike 就是在查这个）。
4. **R1' redroid = 只在"必须容器形态且 Waydroid 修不动"时验证**（与 §6 现口径一致，本轮不改变）。
5. **R5/R6/R7 = 判死**（GSI 缺 vendor；VM 缺 KVM）。**R2/R8/R9 = 不适用/外置**。

**推翻条件（可复现判据）**

| # | 出现即改写排序 | 判据 |
|---|---|---|
| O1 | droidloom 的 (b) 类需求变成日常阻塞（如必须自己改 SurfaceFlinger/IME/window-policy） | 30 天内出现 ≥2 条"只能靠改 image 侧解决"的日常 App 缺陷，且上游无对应 issue/发版 ⇒ 回 `F1` 流程（Waydroid 转正候选）；同时这是**唯一**会重启"我们必须编 AOSP"的路径（120 GiB 口径不变） |
| O2 | 上游停更或质量回退 | `gh api repos/denialwm/droidloom --jq .pushed_at` > 30 天；或连续 2 个包版本引入我方 patch 邻域冲突且冒烟 FAIL（既有 `F2`） |
| O3 | release 56 的 #80 长期不修且影响使用 | #80 状态仍 open 且 `droidloomctl logs` 出现 cell 自重启 ⇒ 钉在 55 或回退；若 55 也不稳 ⇒ 升 O1 |
| O4 | arm64 出现带 Widevine L3 的镜像（Waydroid 或 droidloom） | `vendor/lib64/mediadrm/` 出现 ClearKey 以外的插件（既有 `F6`） |
| O5 | 内核 binder 在 7.4 上不可用 | `mount -t binder binder /tmp/bfs` 失败（同日 lane 的 S1）⇒ R3/R1/R1' 三条同时归零，只剩 R4（ATL） |
| O6 | 出现"aarch64 GSI + 通用 vendor 实现"的上游项目 | 存在一个可下载的、非特定机型的 aarch64 vendor 实现（含 HAL 清单）⇒ R5 复活，重估 |
| O7 | 本机获得 KVM（EL1） | 设备上 `find /dev -name kvm` 有结果 ⇒ R6/R7 复活（Cuttlefish 变成"预建镜像即跑"的最优解） |

---

## ③ 可直接立项的任务清单（每项 ≤ 半天粒度，带判据；**未改 `TASKS/`**）

> 全部只读或可回滚；标"需设备"的仅一项。工作量均为**推断**。

| ID | 任务 | 判据（逐条真/假） | ≤ 工作量 | 需设备 |
|---|---|---|---|---|
| **NA1** | **把"image 包 = Soong 产物"写成硬判据并入库**：对当前在机 image 包 `tar tf` 出 302 条目，与 `Android.bp` 的 `rust_library/rust_test`（composer 边界）对表，产出「哪些文件属 c 类」的一页清单 | ①清单里每个 Android 侧二进制都能指到 `Android.bp` 或 `android/framework/` 源；②清单未列出的文件数 = 0 | 0.5 d | 否 |
| **NA2** | **核对 droidloom-gapps 与本机 base 的绑定**：不下载 497 MB，只用（a）上游 `docs/INSTALL.md` 的 pkgrel 规则（b）`/var/lib/droidloom` 与 `pacman -Q droidloom-base` 的版本号（c）gapps 包名 `-49` 与本机 base 版本比对 | ①`pacman -Q droidloom-base` = `0.1.0-49`；②gapps 包名 pkgrel = 49；③结论落成"能装/不能装"二值，不含"大概" | 0.3 d | 是（只读 `pacman -Q`） |
| **NA3** | **Waydroid「零编译」复核**：按官方 install 文档逐条标注每一步是否需要编译器（包安装 / `waydroid init` 下 zip / `waydroid session start`），产出「0 次编译、2 次下载（912 MB + 1.33 GB）」的判据表 | ①步骤表里"编译"列全 N；②下载总量与 OTA JSON 的 `size` 逐字节对得上 | 0.3 d | 否 |
| **NA4** | **ATL 预判（a 类是否真零编译）**：在无 binder 的容器里装 Alpine `android-translation-layer`（aarch64），跑 1 个纯 Java APK | ①`ls /dev/binder*` 全 ENOENT 下能出首帧；②记录失败模式（缺哪个类）；③若 aarch64 包在本机跑不动，结论 = "需自建（1–2 d）"而不是"不可用" | 0.5 d | 否 |
| **NA5** | **redroid 的 ashmem 真实需求取证**：只读核对镜像 manifest/README 是否需要 ashmem（而非"官方文档说要"），并确认 `redroid-modules` 是否仍维护 | ①给出"镜像 A13+ 是否实际 open /dev/ashmem"的二值（`strings`/解包 docker layer 头部，不拉满镜像）；②模块仓最近提交日期 | 0.5 d | 否 |
| **NA6** | **R5/R6 封杀判据写死**：把"无 Treble vendor ⇒ GSI 不成立""无 KVM ⇒ Cuttlefish 不成立"写成两条可复现命令 + 期望输出 | ①设备上 `find /dev -name kvm` 空；②`ls /dev/block/by-name | grep -c vendor` = 0 或指向原厂分区（记录实际）；③两条写进报告/台账待办（不改 TASKS） | 0.3 d | 是 |
| **NA7** | **Box64/Wine 边界的一句话判据**：把"APK 不是 ELF 可执行 + aarch64 Android `.so` 链 bionic"写成一条可验证实验（对任一 APK 的 `lib/arm64-v8a/*.so` 跑 `readelf -d` 看 `NEEDED libc.so` 是否 bionic 形态） | ①`readelf -d` 输出 `NEEDED libc.so`（无版本符号）与 `liblog.so`；②在 glibc 宿主 `ldd` 该 `.so` 报 unresolved ⇒ 证明"直接跑 .so"不成立 | 0.3 d | 否 |

---

## Contradictions / Missing evidence

1. **T73 的行号 vs 本轮实读**：T73 记"composer-aidl 是 Soong-only，`Android.bp:597`"；我在 `0.1.0-51` 源里读到的是 `:593-596` 注释 + `:596` 起的 `rust_library`。**结论不变**（确为 Soong-only），但**行号随版本漂移**，引用时应写"模块名 + 注释原文"而不是行号。不修改 T73。
2. **Waydroid 的"停更"vs"仍在滚"**：本仓 `§6-A` 说"LOS 20 镜像停更是换版本触发条件之一"；实测 arm64 通道**最新构建 2026-09-27**（约 2 个月前）⇒ 目前**不满足**"停更"这条触发条件。记录差异，不改 §6。
3. **构建机 `/dev/kvm` 存在**，但**平板没有**：任何"KVM 可用性"的结论必须限定主语，否则会推出 Cuttlefish 可行的错误结论（本轮已在本报告内显式标注）。
4. **未取证**：redroid 新版镜像是否**实际**仍 open `/dev/ashmem`（只有官方 quickstart 的 `modprobe`）；ATL 的 aarch64 Alpine 包在 Adreno/freedreno 上的渲染质量；`droidloom-gapps` 与在役 base 的三张镜像 sha256 是否逐字节一致（需下 497 MB，本轮红线内不做）。
5. **无来源可引**："云真机"的服务条款/价格本轮未查（不作为论据使用）。

---

## Sources

**Kept（一手，直接支撑结论）**
- `docs/architecture.md:37`、`docs/BUILDING.md:334`、`docs/INSTALL.md:22-24`、`Android.bp:593/596/622/625`（本机 `~/dl-droidloom-51/src/droidloom`，源 0.1.0-51）—— droidloom「base 不动 / image 重建 / composer Soong-only / 120 GiB」的唯一原始依据。
- `gh api repos/denialwm/droidloom`（`pushed_at` 2026-11-30T00:53:24Z、649 ★、40 open）、`/releases/tags/packages`（base 只 49 = 903,293,629 B；image 50–56；runtime；gapps 497,259,045 B）、`/issues/80`、`/commits?per_page=5` —— 全部数字的复现源（2026-12-02）。
- `tar tf droidloom-image-0.1.0-51-aarch64.pkg.tar.zst` —— 证明 image = Soong 产物 + `vendor.raw.img`（一手实测）。
- `https://ota.waydro.id/system/lineage/waydroid_arm64/{VANILLA,GAPPS}.json` —— arm64 镜像版本/大小/日期（154 构建、LOS 20.0、2026-09-27）。
- `docs.waydro.id/usage/install-on-desktops` —— 官方 OTA URL 与"包来自 distro 仓"。
- `source.android.com/docs/core/tests/vts/gsi` + `.../architecture/partitions/shared-system-image` + `developer.android.com/topic/generic-system-image` —— GSI 定义、Treble/VINTF 分割、刷机前提、可能变砖。
- `source.android.com/docs/devices/cuttlefish/get-started`（Last updated 2026-12-01）—— KVM 前提 + 预建镜像/host 包位置。
- `github.com/ptitSeb/box64` README、`github.com/Genymobile/scrcpy` README（v5.0.1）—— 两处"边界"的原文。
- `pkgs.alpinelinux.org/.../aarch64/android-translation-layer` —— ATL 有 aarch64 预编译包（a 类证据）。
- `docs.halium.org`（PDF/epub）、`github.com/libhybris/libhybris` README —— 两条"非 App 运行时"路线的自我定义。
- 本仓：`TASKS/ANDROID-COMPAT.md §6`、`archive/20261219-reports-old/android-compat-route-decision-20261128.md`、`archive/20261219-reports-old/droidloom-fork-survey-20261128.md`、`TASKS/dim/D24.md`、`TASKS/next/T73.md`、`archive/20261219-reports-old/android-compat-no-aosp-research-20261202.md`、`archive/20261219-reports-old/triage-20261202.md`。

**Rejected（降权/不用）**
- shattered.io / thecustomrom 等 SEO 站：GSI/Waydroid 摘要与官方一致但非一手，只作线索。
- `source.android.com/docs/core/tests/treble/gsi`：**404**（正确路径是 `/docs/core/tests/vts/gsi`）。
- Docker Hub 的 tag 页面：`14.0.0_64only-latest` "Last pushed over 2 years" 与 `16.0.0-latest` 并存，页面信息不完整；只用 README 的版本列表，不当"最新版本"证据。
- 各 droidloom 分叉的打包文档（EB-BUILD 等）：只影响发行形态，不改变"AOSP 是否必需"。

---

## Next steps

1. **NA1 + NA6（各 ≤0.5 d，零/一次设备窗）**：把"c 类边界"和"R5/R6 封杀"从散文变成可复跑判据 —— 这是本报告最容易被将来误用的两处。
2. **NA4（0.5 d）**：ATL 是否值得登记为第四形态，取决于一次实测；它是唯一能绕过 binder 的形态，价值在"极端兜底"而不是日常。
3. 不建议再投入：GSI/crosvm/Cuttlefish 的进一步调研（缺的是 vendor 与 KVM，不是资料）；Anbox/libhybris/Halium 的复活评估（形态与前提都不匹配）。
