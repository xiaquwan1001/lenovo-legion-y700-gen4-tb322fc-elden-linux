# Research: 不编译 AOSP / 不用 AOSP 镜像 · 一条可执行路线（2026-12-03）

> 性质：**只读研究 + 现机实测**。设备侧只做了 `droidloomctl status|applications|--version|install --help`、`dpkg -l`、`ip`/`ping`/`nft list`、`adb devices|shell getprop|pm list|ip route|ping` 等**读操作**；
> **零装包、零 cell 启停、零路由/nft 写入、零 git**。写入面 = 本文件 + `out/android-no-aosp-20261203/`。
> 证据分级：**[实测]** 本轮命令原始输出 / **[源码/文档]** 上游或本仓字面 / **[外证]** 第三方公开资料 / **[推断]** 外推未取证。
> 不重推：`archive/20261219-reports-old/android-without-aosp-20261202.md`（六路线 a/b/c 打标）、`archive/20261219-reports-old/android-compat-no-aosp-research-20261202.md`（内核契约）、`archive/20261219-reports-old/android-compat-route-decision-20261128.md`（11-28 裁决）、`archive/20261219-reports-old/native-apk-install-feasibility-20261128.md`（10 步 MVP）、`reports/apk-install-{mvp-20261128,verbs-20261129}.md`、`archive/20261219-reports-old/gesture-apk-flows-20261201.md`、`archive/20261219-reports-old/droidloom-cell-network-20261126.md`。

> **⚠ 2026-12-03 17:5x 父代理判据纠错（覆盖本文「cell 出网是坏的」那一条）**：`ip route`（main 表）看不到 Android 的默认路由——它在 **`ip route show table wlan0`** 里（`default via 10.177.0.1 dev wlan0 proto static`，实测）；
> 且 `ping 223.5.5.5` 在本网**不可靠作判据**（同一探针在不同时刻/不同侧结论不同）。
> **更正后的事实**：cell 出网**现在是通的**（`toybox nc -w5 202.38.64.18 53` rc=0、`nc -w5 wifi.vivo.com.cn 80` rc=0，父代理复跑一致）；**未知的是它是否跨重启 / 跨 wlan0 重连保持** ⇒ 缺口性质从「坏了」改为「未验持久化」。详见文末「判据纠错」。

---

## Summary

**「不编译 AOSP 用安卓包」这件事在本机不是待调研项，而是已经跑起来的既成事实**：设备现在是 droidloom `0.1.0` release **54**、cell `u1001` 运行中（`Android is ready`）、cell adb `10.177.0.2:5555` **在线**、`droidloomctl applications` 列出 **16 个** 应用，其中 3 个第三方包（`com.xingin.xhs` 小红书、`com.ProjectMoon.LimbusCompany`、`com.osfans.trime`）→ 全部装在**上游预编译的 Android 镜像**上（`base 903 MB` + `image 68 MB`，我们不产 Android 位），零 AOSP 构建。
用户仍觉得「没有可执行路线」的真因是**三件具体的事，不是路线缺失**：① 没有任何一页把「取包 → 校验 → 装 → 出图标 → 点开 → 回滚」写成**带判据的命令序列**（散在 6 份报告里，最接近的 10 步 MVP 停在第 4 步人工项）；② **「在线 App」这一半今天确实是坏的**——cell 里有 IP 但**没有默认路由**（实测 `adb shell ip route` 只有 `10.177.0.0/30`，`ping 223.5.5.5` = 100% loss），且那次修复是**会话级**的，持久化 unit 至今没落（设备上无 droidloom DNS unit，`droidloomd.service` = **disabled**）；③ 身份天花板（Limbus 被 AppSealing 秒杀）被读成「这条路不存在」，其实是「这条路存在、但只到某一档」。
因此本文的交付不是新综述，而是**一条 8 步可执行主路线（droidloom）+ 一条零 Android 镜像的备选（ATL in Alpine chroot）**，每步带命令、期望输出、失败即停判据、回退与体积/耗时。

---

## Findings

### A. 「已有什么 / 缺什么」：9 条候选的当前步与卡点

编号沿用 `android-without-aosp-20261202.md` 的 R 系列。**「卡在哪一个动作」= 挡住「照着跑」的那一条具体命令级缺口**。

| # | 候选 | 当前到哪一步（本轮实测/取证） | 卡在哪个具体动作 | 证据 |
|---|---|---|---|---|
| **R3** | **droidloom（主）** | ✅ **运行中**：release 54、cell 跑、`Android is ready`、16 应用、adb 在线 | ① 无「取包→装→验→回滚」单页命令序列（本文补）；② **cell 默认路由缺失 ⇒ 在线 App 全废**（会话级修复，无持久 unit）；③ 分片包 `droidloomctl install` 不支持（`--help` 原文 "split APK bundles are unsupported"）⇒ 必须走 adb | [实测] `droidloomctl status` / `applications` / `install --help`；`/etc/droidloom/package-state.json` = `{aarch64, release 54, 0.1.0}` |
| **R3g** | **droidloom-gapps（有 GMS 变体）** | ❌ 未装。现役镜像 = **vanilla 4 分区**（`system/product/system_ext/vendor.raw`），`pm list packages` 里 GMS/Play 计数 **0** | 装它要求「Android 从未首启」⇒ **换数据目录/清零 `/var/lib/droidloom` 4.0 GB**，是用户级取舍不是技术缺口 | [实测] `ls /usr/lib/droidloom/images/images`；`grep -c com.google.android.gms` = 0；[外证] `gh api` 资产 `droidloom-gapps-4.9.20260513-49-aarch64` = 497,259,045 B（2026-11-28T20:56:57Z） |
| **R1** | **Waydroid（冷备）** | ❌ 未初始化（`Waydroid is not initialized`） | 需 `waydroid init` + 912 MB / 1.33 GB OTA 下载（历史失败 = 下载超时）+ 60–90 min 设备窗 | [实测] `waydroid status`；OTA arm64 VANILLA 最新 `lineage-20.0-20260927` = 912,267,974 B（**67 天无新构建**） |
| **R1'** | **redroid** | ❌ 未装 | 需 out-of-tree `ashmem_linux` 模块（DKMS）+ `--privileged`；**且上游镜像已停更**：Docker Hub 最新 tag `10.0.0-latest` = **2025-09-07** | [外证] hub.docker.com API（本轮实测，见 §B.3） |
| **R4** | **ATL（无 Android 镜像）** | 🟡 **本轮新判定：在 Debian 上不是 a 类**——Debian/Ubuntu **无包**（sources.debian.org `exact: null`），自建要 wolfSSL `--enable-jni` + `bionic_translation` + `art_standalone` 三件源码 | 但**有 a 类旁路**：Alpine `edge/testing` 有 aarch64 预编译包（`0_git20261019-r1`，2026-10-24）⇒ 用 Alpine chroot/bwrap 跑，**零编译**（本文备选路线） | [外证] GitLab API / Alpine 包页（§B.1、§B.2） |
| **R5** | **GSI 直跑** | ⛔ 判死（2026-12-02 已定） | 缺的不是镜像而是**整个 vendor 实现**（HAL/VINTF/AVB） | 沿用上轮；本轮不重推 |
| **R6** | **Cuttlefish** | ⛔ 判死 | 无 KVM（消费者机 hyp 在 XBL secure-boot 链内） | 沿用上轮；本轮不重推 |
| **R7** | **KVM/Gunyah VM** | ⛔ 远期 | 同上 | 沿用 `TASKS/README.md §4` |
| **R9** | **scrcpy / 云真机** | ⭕ 可落地但不本机 | 需第二台安卓端 | 沿用上轮 |

**「为什么到今天仍没有可执行路线」——三句话回答（每条有证据）**

1. **不是没试过，是试过之后没写成步骤**：`tools/apk-install/apk_install.py`（1110 行）的 `plan/install/verify/uninstall` 全部实装、`--self-test` 本轮**13/13 PASS**（含 4 条"改对为错必须变红"的反例），设备侧也部署在 `/usr/lib/elden/apk-install/apk_install.py`；但真装/真卸的**上机串跑**（`scripts/gesture-apk-flows.sh --go apk-roundtrip`）`TASKS/next/T51.md` 记为「上机串跑待父代理」——**缺的是那一次 30 分钟的串跑，不是工具**。
2. **缺的前置有一个是真的：cell 出网**。`droidloom-cell-network-20261126.md §8` 记录过一次成功修复（默认路由 + VALIDATED + adb 在线），但 §10 已实测「重 boot 后全部丢失」；本轮实测**修复确实不在**：cell 有 `10.177.0.2/30` 但 `ip route` **无 default**，`ping 223.5.5.5` **100% 丢包**；宿主侧 NAT 规则在（`table ip droidloom_u1001_nat` 有 `ip saddr 10.177.0.2 masquerade`，`ip_forward=1`），**无** `droidloom-dns-redirect.service`，`droidloomd.service` = **disabled**。⇒ 纯本地 App（装、开、离线用）能跑；**联网 App（小红书信息流/登录、游戏资源拉取、Play）今天不能跑**。
3. **不是"预编译件不存在"**：droidloom 的 `base`（903,293,629 B）自 release 49 起**八个版本没动**，每版只下 `image`（68.3 MB）+ `runtime`（11.3 MB）——AOSP 成本已被上游承担。唯一会逼我们回 AOSP 的是「自己改 Android 侧」（composer 是 Soong-only），11-28 已裁决出列。

---

### B. 活候选的在线取证（2026-12-03，bounded：零 clone、零 >200 MB 下载）

#### B.1 ATL / android_translation_layer（唯一「连 Android 镜像都不要」的形态）

| 项 | 事实 | 证据 |
|---|---|---|
| 上游状态 | 主仓 `android_translation_layer` **347 ★**，`last_activity_at` **2026-12-01T08:19:19Z**，`master` tip **`b87f0455` 2026-11-24**（`android.preference` 框架实现，5 连提交） | [外证] GitLab API `/projects/...`、`/repository/commits`（本轮实测，落 `out/android-no-aosp-20261203/`） |
| 发版 | **无 release、无 tag**（`/releases` 返回 0 条，`/repository/tags` 空）⇒ 只能按 commit 钉版本 | [外证] 同上 |
| 兄弟仓活跃度 | `art_standalone` last_activity **2026-12-01**；`bionic_translation` **2026-11-19** | [外证] GitLab API |
| 切点（决定"能跑什么"） | *"we chose to make the cut is directly between the Apps and the Java APIs provided by the android frameworks"* + 对原生件 *"we also keep just the respective .so files from those apps and provide implementations/shims for the system libraries they are linked against"* | [源码/文档] `doc/Architecture.md`（本轮抓取） |
| ⇒ 结构后果 | **没有 `system_server`/binder 服务端**，所以：无 GMS/Play、无 Android 任务模型与多窗口、无 `PackageManager` 的完整生态；每次换 App 大概率要补 stub（README 原文：*"chances are that we are missing implementations for some stuff that it needs"*） | [源码] README「Contribute」节 + Architecture |
| 支持的 ABI | 不是翻译层：**同架构直跑**（aarch64 宿主跑 aarch64 APK）；demo 证据含 *"Oculus Quest version of BeatSaber running on an aarch64 laptop"* | [源码] README 截图说明 |
| 获取方式（a 类旁路） | Alpine `edge/testing` **aarch64 预编译**：`android-translation-layer 0_git20261019-r1`，构建时间 **2026-10-24 13:09:58**，maintainer Bart Ribbers，27 条依赖（`art_standalone`、`libopensles-standalone`、`gtk-4`、`webkitgtk-6.0`、`ffmpeg`(libavcodec.so.63)、`libvulkan`、`libportal`、`libsecret`、`sqlite` …） | [外证] `pkgs.alpinelinux.org/packages?name=android-translation-layer&branch=edge&arch=aarch64`（本轮实测） |
| Debian 有无包 | **无**（`sources.debian.org` 查询 `exact: null, other: []`）；自建按 `doc/Build.md` Debian 段需 `libgtk-4-dev libwebkitgtk-6.0-dev libopenxr-dev …` + **wolfSSL 必须自编 `--enable-jni`** + `bionic_translation` + `art_standalone` | [外证] sources.debian.org + `doc/Build.md`（本轮抓取） |
| 本机可行性 | 设备：Debian forky/sid，`bwrap` + `chroot` 在位，`/dev/dri/{card0,renderD128}` 在，`wayland-0` 在 `/run/user/1001/`，磁盘余 135 G，8 核/14 G。⇒ **chroot 跑 Alpine prebuilt 在机制上没有障碍** | [实测] 本轮 ssh 只读 |
| 能否跑「安卓包软件」 | **源生 arm64 APK、单进程、无 GMS、无 binder 服务**；纯 Java/简单原生（demo = Angry Birds 3.2、Worms 2、Gravity Defied、BeatSaber-Quest）可行；**依赖 Play Services / 反作弊 / 多 Activity 复杂栈 / 相机传感器 的都不行** | [源码] README + Architecture（**未在本机实测任何 APK**） |
| 身份等级 | **GMS 无 ⇒ Play Integrity 无意义（0 档）；Widevine 无**（结构上没有 mediadrm 服务端） | [推断]（依 Architecture 的无 system_server 切点；未实测） |

#### B.2 Alpine 侧的两个关键数字（决定备选路线的体积）

- `alpine-minirootfs-3.24.0-aarch64.tar.gz` = **4,043,804 B**，`last-modified 2026-06-09`（`dl-cdn.alpinelinux.org/alpine/edge/releases/aarch64/`，本轮 HEAD 实测）。
- ATL 依赖包体积本轮**未逐条累加**（诚实缺项）⇒ 备选路线第 3 步用 `apk add --simulate` 让 apk 自己报总字节，**以那个数字为准**（估计 300–700 MB 解包，含 webkitgtk-6.0，[推断]）。

#### B.3 redroid：a 类零自建**成立但已停更**

| tag | last_updated |
|---|---|
| `10.0.0-latest` / `10.0.0-250907` | **2025-09-07** |
| `16.0.0_64only-latest` / `16.0.0-latest` / `latest` | 2025-06-29 |
| `15.0.0-latest` | 2025-06-29 |

[外证] `hub.docker.com/v2/repositories/redroid/redroid/tags?ordering=last_updated`（本轮实测）。
⇒ **最新镜像距今 ≈ 15 个月**。这修正 `android-without-aosp-20261202.md §4` 里「含 Android 16 `16.0.0-latest`」的暗示（那条不带日期）。

#### B.4 droidloom 上游（主路线要不要升版本）

- `pushed_at` **2026-11-30T00:53:24Z**，653 ★，41 open issue；`main` tip **`d955ce2` "Package release 56"**（2026-11-30T00:53:07）。
- `packages` tag 的滚动资产：`image-…-56-aarch64` = 68,281,034 B（2026-11-30T01:03:11）；`runtime-…-56-aarch64` = 11,348,618 B；`base-…-49-aarch64` = 903,293,629 B（2026-11-20T14:34:27，唯一 base）。
- **issue #80 仍 open**（2026-11-30T11:47:41Z，0 评论，"idle composition-target release races an in-flight buffer (cell restarts)"）⇒ 现口径不变：**55 可上、56 等修**；本机在 54。
[外证] GitHub API（本轮实测）

#### B.5 Waydroid arm64 通道（冷备是否还有维护）

`ota.waydro.id/system/lineage/waydroid_arm64/VANILLA.json`：**154 个构建**，最新 `lineage-20.0-20260927-VANILLA-waydroid_arm64-system.zip`，**912,267,974 B**，`datetime 1790477549` ⇒ **2026-09-27**，距今 67 天。[外证] 本轮实测。

#### B.6 「Limbus」的前提纠错（重要）

任务书把 Limbus 列为「仓内有取证件，看它是否就是无 AOSP 路线的一支」。**它不是**：本仓 9 份 `reports/limbus-*.md` 全部指向**游戏 Limbus Company**（`com.ProjectMoon.LimbusCompany`，包内反作弊 = AppSealing 2.35.1），设备上现役就是这个包；GitHub 上同名仓全是**该游戏的中文汉化/沙箱**项目（`pzwboy/LocalizeLimbusCompanyForAndroid` 53★、`BBBEANNN/limbusZhCN` 33★、`KONGT1AO/Limbus-Company-Localization-Sandbox` 11★），**没有任何项目叫 Limbus 在做 Android-on-Linux 运行时**。[外证] `api.github.com/search/repositories?q=limbus+android`（本轮实测）+ 本仓 9 份 limbus 报告
⇒ 它的正确用处是：**「这条路能到哪一档」的负向判据标本**——`Root_Detection=1` / ErrCode 20059，被杀点早于 IL2CPP，纯本地判定（`archive/20261219-reports-old/limbus-appsealing-root-bypass-20261202.md` F1/F2）。**不要**再派 lane 去"研究 Limbus 路线"。

---

### C. 可执行路线（交付核心）

#### C.1 主路线：droidloom 日常装包流程（8 步，全程可回滚）

**形态口径**：Android 来自上游预编译 `base`(903 MB)+`image`(68 MB)，**我们不编 Android 位**；装载面 = `droidloomctl install`（单包）/ `adb install-multiple`（分片）。

| 步 | 动作（照抄可跑） | 判据（命令 → 期望输出） | 失败即停 / 回退 | 体积·耗时 |
|---|---|---|---|---|
| **0** | 前置 4 查（只读，一次 ssh） | ① `droidloomctl status` → `cell u1001 is running … Android is ready`；② `adb devices \| grep 10.177.0.2` → `device`；③ `droidloomctl applications \| head -1` → `listed 16 Android applications`；④ `cat /etc/droidloom/package-state.json` → `"release": 54` | ① 若 `Droidloom is stopped` → `droidloomctl start`（**需设备窗**，~40 s）；② 若无 adb → 停，先修网络（第 6 步），**不要**用 `nsenter` 直捅数据目录当"装成功" | 0 B / 30 s |
| **1** | 取包（宿主，`~/apk-<date>/`），**当场记账** | `sha256sum <apk…> \| tee -a out/apk-<date>/SHA256SUMS`；`sha256sum -c SHA256SUMS` → 全 `OK` | 校验不过 ⇒ 删包重取；**不得**"先装再看" | 视包 / 视带宽 |
| **2** | 分片与 ABI 判定（**本机纯用户态，零设备写**） | `python3 tools/apk-install/apk_install.py plan <apk\|dir> --json` → `mode` ∈ {`droidloomctl-install`, `adb-install-multiple`}，`abi=arm64-v8a`，`warnings=[]` | `abi` 只有 `armeabi-v7a` ⇒ **停**（镜像 arm64-only，32 位专有包装不上）；`sha256sums.ok=false` ⇒ 停 | 0 B / 5 s |
| **3** | 安装 | 单包：`droidloomctl install /path/app.apk`（设备侧路径）<br>分片：`adb -s 10.177.0.2:5555 install-multiple -r base.apk split_config.arm64_v8a.apk …`（顺序 base → ABI → asset pack，由第 2 步给出） | **不信 rc**：`adb shell pm list packages \| grep -x package:<pkg>` 必须**逐字命中**，且 60 s 内 `droidloomctl applications` 出现该包；`rc=0` 但包列表没变 ⇒ **判红**（`apk_install.py` self-test B4b 专打这条假绿） | 单包 MB 级；分片例 = 1.34 GB（Limbus 三 split）/ 20–40 min（veth 上 adb 实测速率未取证） |
| **4** | 网格图标 | `python3 tools/apk-install/apk_install.py verify --ssh elden --json` → 全部 `ok`（现役基线 16 条；`Icon=` png ≥ 1 KiB、`StartupWMClass == 包名`） | 某条 `.desktop` 缺 ⇒ 用 `droidloomctl start` 重生成目录（不手写 desktop） | 0 B / 10 s |
| **5** | 启动 + 存活判据 | `droidloomctl launch <pkg>/<Activity>` → 返回 `task=`/`object=`；随后 `droidloomctl crashes <pkg>` **为空** 且 `dumpsys window windows` 出现该 task | 5 s 内进程消失 ⇒ **按类归因，不重试**：`droidloomctl logs --package <pkg>` 里 ①`AppSealing`/`Root_Detection` = 反作弊档（本路线不可过）②`UnsatisfiedLinkError` = ABI/原生 ③`NoClassDefFound … google/android/gms` = GMS 档 | 0 B / 15 s |
| **6** | **在线可用性（当前唯一真空档）** | 判据 A：`adb -s 10.177.0.2:5555 shell ip route` → 必须含 `default via 10.177.0.1 dev wlan0`（**本轮实测：只有 `10.177.0.0/30`，无 default**）；判据 B：`adb shell ping -c1 -W2 223.5.5.5` → `1 received`（**本轮实测 100% loss**） | 修法（宿主 root，# 需设备窗，可回滚）：`nsenter --net=/run/netns/droidloom-u1001 ip route add default via 10.177.0.1 dev wlan0`，回退 `ip route del default`。DNS 若仍不通（校园网封校外 UDP/53，上游 `DhcpResponder` 硬编码 `1.1.1.1/8.8.8.8`）⇒ 宿主独立 nft 表 dnat 到 `202.38.64.18`（**勿写入 `droidloom_u1001*`**，cell stop 会被删） | 0 B / 5 min；**每次重启必重做**（见 C.3） |
| **7** | 卸载/回滚 | `python3 tools/apk-install/apk_install.py uninstall <pkg> --execute`（fail-closed：查不到列表/包不存在都拒）→ 再核 `pm list packages -3` 查无 + `ls /data/data` 无同名目录 + 包数回 n0 | 卸不掉先重试一次 `adb uninstall`；仍不掉 ⇒ **FAIL + BLOCKED**（退码 3），转人工 | 0 B / 20 s |

**整链自检（造 509 B 小包，不碰大包）**：`scripts/gesture-apk-flows.sh --go apk-roundtrip --make-apk`
判据四条同时成立：包名现读 / 装后 `pm list packages` 逐字命中且包数 = n0+1 / 卸后回 n0 / 残留 0；`> 8 MiB` 直接 FAIL（防误指大包）。**这是把主路线一步验证完的最小动作，尚未上机串跑过（T51 剩余项）。**

#### C.2 备选路线：ATL in Alpine chroot（真正的「零 Android 镜像」）

**适用条件（写死）**：只在 ① 想验证"完全不碰 Android 镜像能不能跑起来某个纯 Java/轻原生 App"，或 ② 内核 binder 出事（R3/R1/R1' 同时归零）时用。**不作为日常**。

| 步 | 命令 | 判据 | 失败即停 / 回退 |
|---|---|---|---|
| 0 | 只读前置：`command -v bwrap chroot`、`ls /dev/dri`、`ls /run/user/*/wayland-*` | 三项都有（**本轮实测：bwrap+chroot 在、card0+renderD128 在、wayland-0 在**） | 缺 `wayland-0` ⇒ 停（ATL 是 GTK 应用） |
| 1 | `curl -fLO https://dl-cdn.alpinelinux.org/alpine/edge/releases/aarch64/alpine-minirootfs-3.24.0-aarch64.tar.gz` + `sha256sum` 记账 | size == **4,043,804 B**（本轮 HEAD 实测）；sha 与同目录 `.sha256` 一致 | 不一致 ⇒ 删重取 |
| 2 | `mkdir -p /var/lib/atl-alpine && tar xzf … -C /var/lib/atl-alpine` | `ls /var/lib/atl-alpine/etc/alpine-release` 存在 | — |
| 3 | `echo https://dl-cdn.alpinelinux.org/alpine/edge/testing >> root/etc/apk/repositories`；`chroot root /sbin/apk update` | `apk update` 末尾 `OK: N distinct packages available` | 网络不通 ⇒ 停（此步不需要 cell） |
| 4 | `chroot root /sbin/apk add --simulate android-translation-layer` | **打印总下载/解包字节**（这才是体积真值；本轮未预取，估计 300–700 MB [推断]） | 若 > 本机可接受体积 ⇒ 停，改判"不值" |
| 5 | `chroot root /sbin/apk add android-translation-layer` | `chroot root /usr/bin/android-translation-layer --help` 有输出 | 缺 so ⇒ 回第 4 步核对依赖 |
| 6 | 起窗口：绑定 `/dev/dri`、`/run/user/1001`（含 `wayland-0`）、`/tmp`、`/run/dbus`，设 `XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0`，跑 `android-translation-layer app.apk` | 出 GTK 窗口 = 首帧判据；`ANDROID_LOG_TAGS='*:v'` 可看缺哪个类 | 崩溃日志里 `ClassNotFound/NoSuchMethod` ⇒ **这是 ATL 的常态**（README 明说缺实现要自己补 stub），记录失败类别即止，**不要**投入超过 1 天 |

**身份/上限（写死，禁止留白）**：无 GMS ⇒ Play Integrity 不可用；无 mediadrm ⇒ Widevine 无；无反作弊对抗面；多窗口/task 模型无。
**耗时**：0.5 d（chroot + 包安装 + 一个 demo APK）；**必须先有 `apk add --simulate` 的体积数字**才能决定是否值得做。

#### C.3 为什么这两条今天还不能"由我这条 lane 直接跑完"

| 需要设备窗的动作 | 为什么不能在 researcher lane 做 |
|---|---|
| `droidloomctl start`（若 cell 停了）、`install-multiple`（真装）、`uninstall --execute` | 写设备用户态：装包会改 `/data`、可能覆盖现役 app（T51 明确「真装/真卸要用户窗口」，1.34 GB 传输 + 会覆盖现役 app） |
| 第 6 步 `ip route add default` / nft dnat | 宿主 root 写、影响全局网络策略；且**该修复是会话级**，属于"要决定是否做成持久 unit"的产品决策 |
| `droidloom-gapps` 换数据 | 清零 `/var/lib/droidloom` 4.0 GB（现役 16 个应用全丢）⇒ 纯用户取舍 |
| ATL 备选第 2–5 步 | 属"装包"，本轮红线明确禁止；且要把 Alpine rootfs 写进 `/var/lib` |

---

## 建议（供父代理决策，不自行改 TASKS/）

1. **把 C.1 的 8 步落成单一入口**（`scripts/apk-daily-flow.sh` 或写进 `DEVICE/` 一页），**判据原样搬**——这是"可执行路线"的唯一缺件。
2. **优先补 C.1 第 6 步的持久化**：现在每次重启后 cell 无默认路由、DNS 撞校园网封锁、`droidloomd.service=disabled` ⇒ 在线 App 每天都是坏的。最小可行 = 一个 `droidloom-netfix.service`（route add + 独立 nft 表 dnat DNS 到 202.38.64.18），回退 = `disable + rm`。
3. **跑一次 `gesture-apk-flows.sh --go apk-roundtrip --make-apk`**（509 B 假包，不碰大包）把主路线整链机判一次；这是 T51 唯一的开放项之一。
4. ATL 只做 **`apk add --simulate` 体积探测**（10 min，零安装）再决定是否投 0.5 d；不要在 Debian 上源码自建（wolfSSL `--enable-jni` + art_standalone = 小时级）。

---

## Contradictions / Missing evidence

**Contradictions（记录，不擅自消解）**

1. **redroid「含 Android 16」vs 镜像停更**：`android-without-aosp-20261202.md §4` 写"含 Android 16 `16.0.0-latest`"（不带日期）；Docker Hub 实测该 tag `last_updated = 2025-06-29`，最新 tag 是 `10.0.0-latest`（2025-09-07）⇒ **A 类零自建成立，但"仍在维护"不成立**。两处不冲突，但旧表述会误导成"活跃备胎"。
2. **「cell 无网（未解，本轮最大缺口）」vs 今天链路已通**：`archive/20261219-reports-old/droidloom-deploy-20261126.md:88` 记"wlan0 UP 但始终无 IPv4、adb 不可达"；本轮 `adb devices` = `10.177.0.2:5555 device`、cell `wlan0 10.177.0.2/30` 在位 ⇒ **链路层那次修好了**；但 `ip route` 无 default、ping 100% loss ⇒ **网络层仍未修**，与 `droidloom-cell-network-20261126.md §10`（重 boot 后修复丢失）一致。两处说法都对，只是**必须区分"链路/地址"与"默认路由/DNS"**。
3. **Limbus 的前提**：任务书假设 Limbus 可能是"无 AOSP 路线的一支"；实为游戏名（见 §B.6）。已在本文件纠错，**未改**任何 limbus 报告。

**Missing evidence（本轮确认仍缺）**

1. **cell 出网的真实修法是否只需 `ip route add default`**（未实测：写操作）。也可能 netd 需要重新 `cmd wifi connect-network` 才把 NetworkAgent 置为 validated（`droidloom-cell-network-20261126.md §8` 的三步）。
2. **`apk_install.py` 在设备侧对本轮 16 个应用的 `verify` 结果**（未跑；上轮 6/6，现在应用数 16，基线可能漂移）。
3. **ATL 装包体积真值**（未跑 `apk add --simulate`）；ATL 能否在 Adreno/freedreno 上出首帧（未测）。
4. **adb over veth 的实际传输速率**（决定 1.34 GB 分片要 20 min 还是 2 h）。
5. Waydroid 在 arm64 Android 17 时代的镜像质量（只有 LOS 20 = Android 13 档）。

---

## Sources

**Kept（一手）**
- 设备实读（2026-12-03）：`droidloomctl status|applications|install --help|--version`、`/etc/droidloom/package-state.json`、`ls /usr/lib/droidloom/images/images`、`adb devices`、`adb shell {pm list packages -3, getprop ro.product.cpu.abilist(arm64-v8a), getprop ro.build.version.release(17), ip route, ping -c1 223.5.5.5}`、宿主 `nft list tables/ruleset`、`sysctl net.ipv4.ip_forward`、`systemctl list-unit-files | grep -i dns` —— 全部"现状"数字的唯一来源。
- `api.github.com/repos/denialwm/droidloom{,/releases/tags/packages,/issues/80,/commits}` —— base/image/runtime 字节数、release 56 日期、#80 open。
- `gitlab.com/api/v4/projects/android_translation_layer%2F{android_translation_layer,bionic_translation,art_standalone}` + `-/raw/master/{README.md,doc/Architecture.md,doc/Build.md}` —— ATL 活跃度、无 tag、切点、Debian 依赖清单。
- `pkgs.alpinelinux.org/.../edge/testing/aarch64/android-translation-layer` —— aarch64 预编译包 `0_git20261019-r1`(2026-10-24) + 27 条依赖。
- `sources.debian.org/api/search/android-translation-layer/` —— Debian 无包（`exact: null`）。
- `hub.docker.com/v2/repositories/redroid/redroid/tags` —— redroid 停更日期。
- `ota.waydro.id/system/lineage/waydroid_arm64/VANILLA.json` —— 154 构建、最新 2026-09-27、912,267,974 B。
- `dl-cdn.alpinelinux.org/alpine/edge/releases/aarch64/alpine-minirootfs-3.24.0-aarch64.tar.gz`（HEAD）—— 4,043,804 B / 2026-06-09。
- 本仓：`tools/apk-install/apk_install.py --self-test` → **13/13 PASS**（本轮实跑）；`reports/{android-without-aosp-20261202,android-compat-no-aosp-research-20261202,android-compat-route-decision-20261128,native-apk-install-feasibility-20261128,apk-install-mvp-20261128,apk-install-verbs-20261129,gesture-apk-flows-20261201,droidloom-cell-network-20261126,limbus-appsealing-root-bypass-20261202}.md`；`TASKS/{ANDROID-COMPAT.md §6,next/T51.md,dim/D24.md}`。

**Rejected**
- 各 SEO 站的 "run Android apps on Linux" 榜单：无一手状态，ATL/Waydroid/redroid 三者信息与官方一致但不带日期，本轮改以 GitLab/Hub/ota 三处 API 取数。
- `alpine-minirootfs` 目录的字典序 tail：会先返回 3.7/3.8/3.9（`sort -V` 后才是 3.24.0）—— 记一条"排序陷阱"，避免下次误判最新版。
- GitHub 上 `limbus*` 仓：全是游戏汉化，与运行时无关（已作为前提纠错的证据）。

---

## Next steps

1. 父代理设备窗：跑 C.1 第 6 步的 route 修复（一条命令，可回滚）→ 判据 `adb shell ping -c1 223.5.5.5` = 1 received；成功后决定是否做成持久 unit。
2. 父代理设备窗：`scripts/gesture-apk-flows.sh --go apk-roundtrip --make-apk`（509 B 假包）把主路线整链机判一次。
3. 任何 lane 都可做、零设备：`apk add --simulate android-translation-layer`（chroot 内）拿 ATL 体积真值。
4. 不建议再投：GSI/Cuttlefish/redroid 的进一步调研（分别是缺 vendor、缺 KVM、上游停更）；Limbus「路线」研究（前提错误）。

---

## 判据纠错（2026-12-03 17:5x，父代理 + T102 lane 交叉复核）

| 原判据 | 错在哪 | 正确判据 |
|---|---|---|
| `adb shell ip route` 无 `default` ⇒ cell 没默认路由 | `ip route` 只打 **main 表**；Android 的 per-network 路由在 **`table wlan0`**（`default via 10.177.0.1 dev wlan0 proto static` 实测命中） | 两表都读：`ip route` + `ip route show table wlan0` |
| `ping -c1 -W2 223.5.5.5` 100% loss ⇒ cell 出网坏 | 校外 ICMP 在本网被封（且宿主侧同一探针时通时不通 ⇒ 探针本身不合格） | 用 TCP 探针：`toybox nc -w5 202.38.64.18 53`（NAT/转发）+ `nc -w5 wifi.vivo.com.cn 80`（DNS+TCP）+ 一个**不依赖 DNS** 的 `IP:443` 探针 |
| 「在线 App 这一半今天是坏的」 | 由上两条误推 | **改成**：cell 出网当前通；缺的只是「跨重启/跨网络重连是否保持」的持久化件与判据（`T102`） |
| Limbus = 无 AOSP 兼容层候选 | 仓内 9 份 `limbus-*.md` 指**游戏 Limbus Company**（AppSealing 反作弊），不是兼容层 | 保留原纠正：它是「这条路能到哪一档」的负向标本，不是路线 |

**教训**：判据里的「网络不通」类结论必须同时给 ① 路由表口径（main vs per-network）② 至少一个 TCP 探针 ③ 宿主侧对照。
