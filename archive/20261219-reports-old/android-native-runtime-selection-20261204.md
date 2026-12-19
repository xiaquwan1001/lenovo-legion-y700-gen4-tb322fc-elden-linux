# 选型研究：不依赖 AOSP 镜像、APK「原生进程」运行 —— 自研补充下的长期选择（2026-12-04）

> 性质：**只读研究 + 在线取证**。本轮零 clone、零编译、零设备写；设备侧只做了 `droidloomctl status|applications`、
> `cat /etc/droidloom/package-state.json`、`ls /usr/lib/droidloom/images/images/`、`ps`、`adb shell dumpsys meminfo` 等读操作。
> 证据分级：**[实测]** 本轮命令原始输出 / **[源码/文档]** 上游或本仓字面 / **[API]** 平台 API 当次取数 / **[推断]** 外推未取证。
> 用户给定的三条判据（本报告的评分轴，逐条引用不改写）：
> ①**我们自己能编译部署**；②**长期技术选型合理，不能做到一半才发现结构性缺陷无法解决**；
> ③**最终达到单个 App 自洽（单个 APK 总能安装并运行）**，跨 App 联动唤醒与 split 包暂不要求。
>
> 不重推：`archive/20261219-reports-old/android-without-aosp-20261202.md`（六路线 a/b/c 打标）、`archive/20261219-reports-old/android-compat-no-aosp-research-20261202.md`（内核契约）、
> `archive/20261219-reports-old/android-no-aosp-executable-route-20261203.md`（droidloom 8 步可执行流程）、`archive/20261219-reports-old/android-compat-route-decision-20261128.md`（11-28 裁决）。
> 本文只回答一件新事：**在「我们自己能写代码补」的前提下，ATL 这一类项目里选哪个、为什么、先干什么。**

---

## Summary

**结论：运行时选 ATL（android_translation_layer，自 fork + 自编自部署），部署/沙箱层借 apk-starter 的 Flatpak 模式；ACL、Winedroid、Lunaria/Stubuika 全部出列。**

判据式的三句话：

1. **只有 ATL 的切点把两个无界问题外包出去了**：它切在「App ↔ `android.*` Java API」，VM 用 AOSP 的 ART（`art_standalone` 仓内自带 `art/ libcore/ bionic/ external/ prebuilts/`，**自编不需要 repo sync AOSP**），
   ABI 用 `bionic_translation`（并自带 `LINKER_DIE_AT_RUNTIME` / `LINKER_PRINT_MISSING_SYMBOLS_AND_DIE`，缺符号可点名）。
   Winedroid/Lunaria 切在 **dex 执行**（=重写 ART），ACL 切在 **原生 ABI 翻译**（且明写 x86-64 only）—— 前两者是"永远做不完"，后者在我们的 aarch64 宿主上不成立。
2. **单 App 自洽本来就是 ATL 的原生模型**：每个 APK 一个数据目录（同时充当 `/data/data/<pkg>` 与 `/sdcard`）、一个进程、一个 `GtkApplication` 窗口、`--install` 经 xdg portal 落 `.desktop`；跨 App 走可选的 D-Bus intent 通道（`doc/DBusIntentApi.md`），**不阻塞单 App**，正好对上判据③的"先不管"。
3. **必须先拍板的不是"选谁"，是 8 条结构性决策**（§5），其中 **32 位 APK 支持范围** 与 **Vulkan WSI 是否要做** 两条如果留到中途才想，就会直接违反判据②。

---

## 1. 候选与三类切点（为什么"切在哪"决定长期成本）

| 切点 | 谁这么做 | 我们必须自己实现的 | 结构后果 |
|---|---|---|---|
| 切在 **dex 执行** | Winedroid、Lunaria/Stubuika | 解释器/JIT、GC、线程模型、JNI 语义、dex 兼容性 | 等于重写 ART；性能天花板永远低于真 ART |
| 切在 **原生 ABI** | ACL（arm64 `.so` LLVM AOT → x86_64） | 任意 `.so` 的指令翻译/重定位正确性 | 正确性跑步机；**且 aarch64 宿主上这条设计天然不适用** |
| **切在 App ↔ `android.*` Java API** | **ATL**、apk-starter（ATL 壳） | 框架 API 子集 + 系统库 shim | 两个无界问题都借 AOSP 现成实现 ⇒ 债是"按 App 计量"的 |
| 不切（跑真 Android 用户态） | droidloom / Waydroid / redroid | 无需实现，但也改不动 Android 侧 | 不属本类；留作兼容兜底（§7） |

---

## 2. 按用户三条判据打分

| 候选 | ①自编自部署 | ②结构可收敛 | ③单 App 自洽 | 判定 |
|---|---|---|---|---|
| **ATL** | ✅ 3 仓闭合、无 AOSP manifest 同步；Alpine 有 aarch64 包 + 三个 `-dev` 包作参考配方 | ✅ 见 §3 | ✅ 设计即此 | **主选** |
| **apk-starter**（ATL 的 Flatpak 壳） | ✅（不是运行时） | ✅ | ✅（Flatpak 源同时服务 x86_64/aarch64） | **部署层复用** |
| ACL（reveny） | ❌ `x86-64 Linux only`（README 原文） | ❌ AOT 翻译设计 | 未验 | 出列 |
| Winedroid（sohzm） | 🟡 源码可编、无 release | ❌ 自写 DEX 执行器 + Cranelift JIT + 自写框架 | AppDB 仅 6 个玩具应用 | 出列 |
| Lunaria / Stubuika | 🟡 有 `linux-aarch64` 发布件 | ❌ 自写 Dalvik 解释器 + dynarmic | 宣称远大于可复现证据 | 出列（可作探针） |
| apklayer（cakroni1580） | ❓ | ❌ JVM + Robolectric shadows（测试影子，非运行时） | 0★ / 4 天 | 出列 |
| Shashlik（2014–15） | ❌ 死项目、x86 APK only | — | — | 只作沿革 |
| libhybris | — | — | — | 不同层（HAL 加载器，非 App 运行时） |
| droidloom / Waydroid / redroid / GSI / Cuttlefish | ✅ | ✅ | ✅ | 不属本类，见 §7 |

---

## 3. ATL 的结构性论证（判据②的核心）

### 3.1 自编链闭合，不碰 AOSP 构建（判据①）

`doc/Build.md` 的三段链，全部来自 GitLab 单仓，**无需 `repo sync`**：

| 步 | 仓 | 关键事实 |
|---|---|---|
| 1 | `wolfssl` `v5.8.2-stable` | 唯一需要特殊编译的依赖：`--enable-jni`（Debian 包未开）；完整 configure 行在 Build.md |
| 2 | `bionic_translation`（meson） | 让 bionic 链接的 `.so` 在 glibc/musl 上加载；自带缺符号诊断开关 |
| 3 | `art_standalone`（make） | **仓内直接含** `art/ libcore/ bionic/ external/ prebuilts/ libandroidfw/`（`git ls-tree` 实测）⇒ 不需要 AOSP 树；`aarch64` 构建输出同在 `out/host/linux-x86/`（README 原文） |
| 4 | `android_translation_layer`（meson） | 依赖清单 = 覆盖面清单（见 3.3） |

参考配方（不是理论）：Alpine `edge/testing` 提供 `android-translation-layer 0_git20261019-r1`（2026-10-24，aarch64）与其 `-dev` 包
（`bionic_translation-dev`、`art_standalone-dev`、`libandroidfw-dev`）⇒ **"aarch64 上能编出来"已有第三方在先证据**。

### 3.2 缺符号/缺类是"可计量的工程债"，不是黑箱

- `bionic_translation` 的环境变量：`LINKER_DIE_AT_RUNTIME`（缺函数 ⇒ 打名字再 abort）、`LINKER_PRINT_MISSING_SYMBOLS_AND_DIE`（缺非函数符号 ⇒ 列全再 abort）、`BIONIC_LD_LIBRARY_PATH`。
- 因此每个 App 的失败可以落到**六类**：缺 Java 类 / 缺原生符号 / GL 路径 / Vulkan 路径 / WebView / 系统服务语义。这是可派单、可回归的粒度。

### 3.3 关键子系统都有既定落点（不是空白）

ATL 的 Debian 依赖清单本身就是覆盖面声明：`libvulkan`（Vulkan）、`libwebkitgtk-6.0`（WebView）、`libavcodec`（MediaCodec 软解）、
`libportal`（xdg portal / 安装）、`libsecret`（Keystore 面）、`libgudev`、`openxr`（VR）、`speech-dispatcher`、`libasound2`。
代码结构：`src/api-impl/`（Java 侧框架实现，≈109 个路径）、`src/api-impl-jni/`、`src/libandroid/`（`libandroid.so` 的 C 实现）、`src/main-executable/`、`res/framework-res/`（从 AOSP 裁剪）。

### 3.4 单 App 自洽是原生模型（判据③）

- 数据目录：`~/.local/share/android_translation_layer/<apk-name>_/` 同时充当 `/data/data/<pkg>` 与 `/storage/emulated/0`（OBB 落在 `Android/obb/<pkg>/`）。
- 安装：`--install` 复制 APK 到 `_installed_apks_` 并经 xdg portal 写 `.desktop` ⇒ 与我们的桌面/app 网格模型直接兼容。
- 生命周期：`main.c` → `GtkApplication` → `Context.createApplication` → `ContentProvider.createContentProviders` → `application.onCreate` → `Activity.createMainActivity` → `activity_start` ⇒ **一进程一 Activity 栈**，没有 system_server。
- 跨 App：`doc/DBusIntentApi.md` 是可选通道 ⇒ 正好落在"先不管"。

---

## 4. 出列理由（逐条可复核）

| 项目 | 出列理由 | 证据 |
|---|---|---|
| ACL | README 明写 `Supported: x86-64 Linux with only Wayland support for now`；其"更快"来自把 arm64 `.so` **AOT 翻译成 x86_64**，在 aarch64 宿主上无意义 | [源码/文档] `reveny/Android-Compatibility-Layer` README「Supported」「What is different here?」 |
| Winedroid | 自写 DEX 执行器 + Cranelift JIT + 自写框架 + Skia 渲染 = 重写运行时；无 release，只能源码编；AppDB 只有 6 个玩具应用（Weather/Candle/Open Notes/…） | [API] 483★/2026-11-20 建/`releases` 空；[源码] README |
| Lunaria / Stubuika | 自写 Dalvik 解释器 + dynarmic（ARM→x86 JIT）+ 自写框架桥；发布件含 `linux-aarch64`，但宣称（Genshin/MapleStory）缺少第三方复现 | [API] 66★/28★、MPL-2.0、`2026.11.24` 资产清单；[源码] README「Project status」自认 research software |
| apklayer | JVM 上跑 AOSP `android-all` + Robolectric shadows（单元测试影子），不是可运行栈 | [源码/文档] 仓库描述 + 0★ |
| Shashlik | 只支持带 x86 变体的 APK，2015 年后停更 | [外证] 项目页/Phoronix 讨论 |
| libhybris | 让 glibc 进程加载 bionic 编译的 HAL 驱动，属硬件适配层；Sailfish AppSupport 用它跑整个 Android ⇒ 仍属"有 Android" | [源码/文档] libhybris README |
| Liwinux / open-sober / Arm-NativeBridge | 分别是 Waydroid 上层、单一 App 复刻、Android 内部 ARM 翻译 ⇒ 都依赖 Android 或镜像 | [API] 各仓描述 |

---

## 5. 必须先拍板的 8 条（判据②的兑现方式：把不可逆的事前置）

| # | 风险 | 性质 | 现在就要定的决策 | 违反后果 |
|---|---|---|---|---|
| 1 | **ART 是 frankenstein 下游**：`android-6.0.1_r46` 骨架 + 较新 `art/libcore`，README 自述"downstream of a random subset of AOSP repositories" | 长期维护债第一 | pin 一个 commit + 每年评估一次升级；接受新 API 特性滞后 | 中途想升 ART ⇒ 工作量无上限 |
| 2 | **32 位 APK**（仅 `armeabi-v7a` 的包） | 需第二套 armv7 构建（ART + bionic_translation）+ 内核 AArch32 EL0 | **二选一先定**：只支持 `arm64-v8a`（含纯 dex 包），或排双构建 | 中途发现大量目标 App 是 32 位 ⇒ 推翻验收口径 |
| 3 | **Vulkan / Android WSI**（`VK_ANDROID_native_buffer`、AHardwareBuffer→dma-buf/wl_surface） | 依赖里已有 `libvulkan`，但 WSI 映射状态未取证 | 先做 spike（一个 Vulkan demo APK 出首帧）；不成则把"游戏"目标降为 GLES-only | 把游戏当验收目标 ⇒ 半途重做图形层 |
| 4 | **MediaCodec 无硬件解码** | 软件解码（ffmpeg）⇒ 高码率视频吃 CPU | 接受"能播但不流畅"，或后续接 V4L2 stateless | 用视频 App 当验收 ⇒ 误判为"路线失败" |
| 5 | **WebView** | 已接 WebKitGTK-6.0，登录/OAuth 覆盖待测 | P1 阶段单列一类判据（登录页能否出） | 登录类 App 全灭而不自知 |
| 6 | **App 内多进程**（`:remote` service、跨进程 ContentProvider） | 不属于"跨 App"豁免 | 明确"不支持"并归入六类归因 | 把它误当跨 App 而误判可解 |
| 7 | **安全模型**：无 SELinux、无 per-app uid，App 以桌面用户身份运行 | 装不可信 APK = 用户级沦陷 | **从一开始就上 bwrap/Flatpak 沙箱** | 后补沙箱 ⇒ 与数据目录/portal 集成重做 |
| 8 | **许可**：ATL / art_standalone = GPL-3.0 | 我们的补丁与分发义务 | 以独立进程/打包方式分发；对 ATL 的改动回流上游 | 分发形态被动改设计 |

---

## 6. 落地路线（每阶段一条 gate，不许跳）

| 阶段 | 内容 | Gate（机判） | 量级 **[推断]** |
|---|---|---|---|
| **P0 自编链** | wolfSSL(`--enable-jni`) → bionic_translation → art_standalone → ATL，出 aarch64 tar + 复现脚本（`scripts/`，产物 `out/`） | `dalvikvm --help` 有输出；`android-translation-layer --help`；`atl_test_apks` 中 1 个 demo APK **出窗** | 1–2 周；磁盘 ~10 GB；首次编译数小时 |
| **P1 per-app 夹具** | `atl-run` 封装（独立数据目录 + 日志 + `LINKER_DIE_AT_RUNTIME` 开关）；六类归因 | 5 个目标 APK，各记录"到哪一阶段"（装→起窗→联网→登录） | 2–3 周 |
| **P2 部署与回收** | per-apk 数据目录 + `.desktop` + 卸载残留 0；bwrap 或 Flatpak 沙箱（借 apk-starter 模式） | 装→起→卸，残留 0（与 `apk-roundtrip` 判据同构） | ~1 周 |
| **P3 按需** | Vulkan WSI / 32 位 / MediaCodec —— 仅当 P1 数据显示它是某目标 App 的唯一阻塞 | 对应 spike 出首帧 / 出解码 | 各 1–2 周起 |

一句话判据：**P0 结束回答"成不成"，P1 结束才回答"值不值得投 P3"**；P0 之前不讨论 Vulkan 与 32 位。

---

## 7. 与 droidloom 的关系：互补，不替代

**[实测] 2026-12-04 设备现态**：droidloom `0.1.0 / release 54`、`cell u1001 is running … Android is ready`、`droidloomctl applications` = **16 个应用**（三方包 6 个）、`adb 10.177.0.2:5555 device`；
`dumpsys meminfo` = **Used PSS 800,720 K ≈ 782 MiB**（`system_server` RSS 519 MB、`surfaceflinger` 42 MB）。

- **droidloom 保留**：需要真 Android 的 App（GMS 登录、反作弊、多进程服务、复杂 task 栈）——它是兜底，不是被替代对象。
- **ATL 用于"要进桌面的单 App"**：原生窗口、一进程一 App、兼容债可按 App 计量。
- 组合的效果：单侧失败不会全盘归零，且两条路线共享同一套"装→起→卸→残留 0"验收语法。

---

## 8. 诚实缺口（本轮未取证）

1. **本机未编译过 ATL 链**：P0 的真实耗时、`libwebkitgtk-6.0-dev` 在 Debian forky 的可用性、`art_standalone` 在 aarch64 的编译坑，全部未知。
2. **ATL 的 Vulkan 现状未读代码**：只知道依赖里有 `libvulkan`，不知道 `AHardwareBuffer`/Android WSI 映射实现到什么程度。
3. **未跑过任何 APK**：本机零实测；demo 覆盖来自上游截图（Angry Birds 3.2 / Worms 2 / Gravity Defied / BeatSaber-Quest）。
4. **apk-starter 的 aarch64 Flatpak** 只在 README 自述"签名源同时服务 x86_64 与 aarch64"，未在本机 `flatpak install` 验证。
5. **32 位支持**：我们内核 AArch32 EL0 现态未查（`CONFIG_COMPAT`/硬件能力），决定②前需补一次 `zcat /proc/config.gz | grep COMPAT` 类取证。
6. **成本数字全部是推断**：上游没有任何构建时长/磁盘的真值公布（`art_standalone` 只有 `make` 与"首次数小时"级别的常识）。

---

## 9. Sources（本轮实测/取数）

**一手**
- `gitlab.com/api/v4/projects/android_translation_layer%2F{android_translation_layer,art_standalone,bionic_translation}`：star/forks/last_activity、`repository/tree`（art_standalone 含 `art/ libcore/ bionic/ external/ prebuilts/`）、`doc/Build.md`/`doc/Architecture.md`/`doc/Semantics.md`/`README.md` 原文。
- `pkgs.alpinelinux.org`：`android-translation-layer 0_git20261019-r1`（2026-10-24，aarch64）+ 三件 `-dev`。
- `api.github.com`：`reveny/Android-Compatibility-Layer`(77★,MIT,2026-10-20)、`sohzm/winedroid`(483★,2026-11-20,无 release)、`yui0/lunaria`(66★,MPL-2.0,资产含 `linux-aarch64`)、`flessan/stubuika`(28★)、`Jimbambuli/apk-starter`(22★,GPL-3.0,Flatpak 源 x86_64+aarch64)、`cakroni1580/apklayer`(0★)、`pkgforge-dev/android_translation_layer-AppImage`(21★)。
- 设备实读（2026-12-04）：`/etc/droidloom/package-state.json`、`droidloomctl status|applications`、`ls /usr/lib/droidloom/images/images/`、`ps -eo uid,rss,comm`、`adb shell dumpsys meminfo`。

**Rejected**
- 各 SEO 站"Linux 跑 Android 应用"榜单：无日期、无 aarch64 口径。
- `Winedroid` 站点文案（与仓库 README 同源，不单独采信）。
- `Lunaria` 截图与兼容表：属自述，未独立复现。

---

## 指针

- 立项待办 = `TASKS/next/T105.md`（P0 自编链 + 8 条先决决策）
- 前置研究 = `archive/20261219-reports-old/android-without-aosp-20261202.md`、`archive/20261219-reports-old/android-compat-no-aosp-research-20261202.md`、`archive/20261219-reports-old/android-no-aosp-executable-route-20261203.md`
- 现行主路线账 = `TASKS/ANDROID-COMPAT.md` §6、`archive/20261219-reports-old/android-compat-route-decision-20261128.md`
