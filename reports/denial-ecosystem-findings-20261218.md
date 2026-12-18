# Denial 生态调研与对本项目价值评估（2026-12-18）

> 范围：只读调研 `denialwm` 组织下仓库（`denial`、`phonewave`、`denial-apps`、`linux-perpetua`、`droidloom`、`website`）及其官方手册/镜像文档；**未构建、未上机、未外发**。本地旧评估 `RESOURCES/sessions/2026-10-26-denial-droidloom深度评估.md` 已过时（当时写「无 ARM64 发布包/Oct 状态」），本报告以 2026-12-18 现查为准。

## 0. 结论（先看数字）

- **Denial 桌面/移动合成器** `denialwm/denial`：**1828★ / 73 forks / 54 open issues**，最新 tag **v0.7.4（2026-12-17T16:17Z）**，`main` 最新 commit `d9b16ff7`（2026-12-17T13:33Z），最近 push **2026-12-18T01:26Z**（日更中）。
- **官方发行**：`docs/INSTALL.md` 明确 **Debian 13 (trixie) / Ubuntu 24.04 有签名的第一方 APT 仓库，ARM64 与 x86-64 同仓库**；release key fingerprint `AE4108FA5E91E26BE0EE331E0F5B3AD16E023091`；包 `denial` + `denial-flutter-engine`（可选 `denial-plugin-manager`）。
- **移动能力**：`DENIAL_SHELL_PROFILE=mobile`（旧名 `DENIA_SHELL_PROFILE` 兼容）；内置 home/recents/通知+快捷设置/锁屏/多布局 OSK/旋转锁；旋转传感器走 `steinerd`，缺失时回退 **`iio-sensor-proxy`**。**不捆绑中文输入法**，需外挂 Fcitx5 走 `zwp_input_method_v2`。
- **Denial Mobile 整机镜像**（`phonewave/image/`）：一份共用 **Arch Linux ARM** `userdata.img` + 一份共用 `init_boot.img`（早期用户空间/rescue fastboot）+ 每设备 `boot.img`（内核+模块+设备 tail）；官方设备表 **11 款，无 TB322FC/elden**；最接近的同型平板是 OnePlus Pad 4 `iceland`（1904×3040、NT36536、Novatek 触控、sensors=adsp、rtc-offset）。
- **PR 政策**：`denial` **明文不接受 PR**（`CONTRIBUTING.md`）；`droidloom` PR 通道关闭（API 404）；**`phonewave`（系统服务/设备/整机镜像）、`denial-apps`、`linux-perpetua` 接受外部 PR**（有近期外部合并记录）。
- **对本项目判断**：**值得做低风险并行试用**（在恢复的 Debian 13 + vk212 根上装官方 Denial ARM64 包、保留 Phosh 回退），**不值得直接刷 Arch 整机镜像或放弃现有 Debian/Phosh 资产**；整机镜像作为“设备适配模板 + 可搬服务/补丁库”价值高（4/5），直接整机使用 1/5。

## 1. 仓库与 PR 政策（2026-12-18 现查）

| 仓库 | 定位 | 最近 push / 版本 | PR 政策与证据 |
|---|---|---|---|
| `denialwm/denial` | Wayland 合成器（Rust/Smithay + Flutter/GPUI 壳），桌面 + Mobile shell | pushed 2026-12-18T01:26Z；v0.7.4（12-17） | **不接受 PR**：`CONTRIBUTING.md` 原文 “Denial does not accept pull requests. Pull requests are closed without review.” 贡献 = issue（bug/feature/兼容性测量/自己 fork 分支链接）；近期 merged 全是 `doctorlogix` 内部 `dev→main` |
| `denialwm/phonewave` | 设备服务 + 每设备配置 + 整机镜像 builder（`image/`） | pushed 2026-12-18T01:34Z；9★ | **接受 PR**：最近 100 个 closed PR **21 个已合并**（外部作者 `Gibbz` #36/#42、`TheNoswad` #30-35、`gabrielformiga` #26、`amenyxia` #24/#39/#41 等）；`image/` 类 PR 有 #2（Simayon，已合并 2026-11-26）与 #64/#65（维护者评论 “Merged as …” 后关闭）；维护者可能 rebase/cherry-pick 改写 |
| `denialwm/denial-apps` | 原生 GPUI 应用：Settings/Welcome、Packages、Sensors、Camera、Messages/Calls/Contacts | pushed 2026-12-18T01:04Z；3★ | **接受（按实践）**：未找到禁止声明；外部 PR #5/#6（TheNoswad）2026-12-07 已合并；#1 open |
| `denialwm/linux-perpetua` | 移动设备内核树（`perpetua/v7.3` 分支） | pushed 2026-12-17T11:12Z；83★ | **接受 device PR**：`.github/CONTRIBUTING.md` 明文接受，规则严格（目标 `perpetua/v<version>`；每个逻辑改动一个 commit 按顺序；checkpatch；`devices/config`/`devices/check`/`devices/handoff/test`；功能清单 + AI 模型披露；禁 vendor stacks/out-of-tree modules/`of_machine_is_compatible()`/textual includes/模块参数开硬件）；不直接 merge 而是重排进 series，保留作者；近期 100 closed 中 30 merged |
| `denialwm/droidloom` | Linux 上跑 Android 应用（G2 主线） | pushed 2026-12-17T09:51Z；902★ | **不接受 PR**：`has_pull_requests=false`，`/pulls` API 404；只能 issue |
| `denialwm/website` | 官网/手册 | pushed 2026-12-17T11:21Z | PR 通道开，近期仅内部合并；非重点 |

## 2. Denial 桌面/移动 shell 的技术事实

### 2.1 安装与运行面

- 官方签名仓库支持 **Arch/CachyOS/Omarchy、Debian 13 trixie、Ubuntu 24.04 noble、Fedora 44/45**；Alpine 3.24 为直接 APK 下载；NixOS 26.05 有 flake；Void 从源码；openSUSE 为本地源码 RPM。
- 安装入口：`curl -fsSL https://install.denialwm.org | sh`（校验 release key 后才加仓库），然后 Debian/Ubuntu `apt install denial`（自动依赖 engine 包）。
- 会话入口：`/usr/bin/denial-session`；启动会选 DRM device、校验 outputs、启动 Flutter bundle + `deniald`，发布 Wayland/D-Bus/systemd user 环境并拉起 `denial-session.target`；支持 Xwayland（默认 fractional scale，可 `DENIAL_XWAYLAND_SCALE_MODE=integer`）；**不替代 NetworkManager/BlueZ/PipeWire/logind**。
- PC 包默认 desktop profile；mobile profile 通过配置 `DENIAL_SHELL_PROFILE=mobile`（`packaging/arch/session.conf` 注释示例）。

### 2.2 移动能力与硬件链路

- **mobile 壳**：home、recents、通知/快捷设置单sheet、锁屏、多布局内置 OSK、Back 手势、截图组合键、旋转锁（原生持有，存 `settings.json`）。

- **旋转传感器**：`compositor/src/bin/deniald/system_sensor.rs` 先试 `org.steinerd`（`org.steinerd.Sensors1`），无则回退 `net.hadess.SensorProxy`（`iio-sensor-proxy`）；`orientation_sensor.rs` 用 `ClaimAccelerometer`/`AccelerometerOrientation`。⇒ 我们的 SSC 传感器 + `iio-sensor-proxy 3.9-3elden` 可直接支撑旋转；steinerd 是可选升级。
- **电话/平板专属**：FOD 指纹、移动数据/SIM、AOD、触觉、旁路充电等在设备提供服务时自动出现；我们 WiFi-only 平板大多不需要/需另验。
- **输入/中文**：内置 OSK 只对启用 `zwp_text_input_v3` 的原生 Wayland 客户端可提交任意 Unicode；Xwayland/无 text-input 客户端只有 US keymap 回退；**不捆绑中文引擎**，可外挂 Fcitx5 走 `zwp_input_method_v2`（同客户端虚拟键盘伴生）。我们 daily-baseline 有 fcitx5-rime，但现有 stevia 分栏键盘/RIME 桥不适用。
- **已知硬限制**（`docs/KNOWN_ISSUES.md`，当前 main）：
  - GPU reset 会结束整个合成器会话（无 reset-aware 上下文重建；AMDGPU 案例，移动 SoC 同理需自评）；
  - 运行时 live display-scale 改动可能 `GL_FRAMEBUFFER_INCOMPLETE_ATTACHMENT (36054)` 并结束会话，需停机改 `outputs.conf`；
  - 混合 GPU 无跨卡呈现回退（Y700 单 GPU 无关）；
  - Impeller 动画层约 36 B/px（1080p ~75 MB、4K ~300 MB；3K 平板需按内存预算）；
  - X11 需保留 Denial 服务端装饰；复杂文本需 text-input 客户端。
- 当前 README 宣称已实现 **Direct scanout**（不透明全屏游戏/视频直送主平面，overlay 走硬件叠加）与 **Stagecraft direct Vulkan renderer**；这与 2026-10 本地评估「direct scanout 未实现」不同，按当前 main 文档记为新状态，仍需上机实测。

## 3. Denial Mobile 整机镜像（`phonewave/image/`）

### 3.1 构成与安装模型（`phonewave/image/README.md`）

| 件 | 构建范围 | 内容 |
|---|---|---|
| `boot.img` | 每设备 | 该设备 `linux-perpetua` 内核 + 模块；内核后可跟设备 tail（固件、DT、音频拓扑、`phone.conf` 等） |
| `init_boot.img` | 所有设备共用 | 早期用户空间（`image/init-boot`）+ rescue fastboot；无 `init_boot` 的旧机打包成 `ramdisk.lz4` 进 boot |
| `userdata.img` | 每次选择 distro 的一份 | 根文件系统 = **Arch Linux ARM** + Denial + phonewave 服务 + denial-apps + 可选 Droidloom |

- **只写当前活动槽的 `boot`、`init_boot`，以及 `userdata` 或 `denial` 分区**；明确“never partition table, never `_a`, never slot command”，不 `set_active`、不 `erase`、不 `EDL`。
- 早期用户空间找 `denial`/`userdata` 上带 `/usr/lib/phonewave-system/root` 的根；全新 Android 无根则停 rescue，屏显 `fastboot flash userdata userdata.img` 等提示；rescue 提供 fastboot（可 `fastboot flash package <pkg.tar.zst>`、`fastboot flash ssh-key <pub>`），SSH 在 `10.77.71.2`。
- 根装在 `denial` 分区时优先于 `userdata`（保留 Android data）。`image/README.md` 记录的 OnePlus Pad 4 `iceland`：从 `userdata` 缩出 **80 GiB `denial` 分区**（`e2fsck -f`+`resize2fs` 后改 GPT），只写 `boot_b`/`init_boot_b`/`denial`。
- 升级：`[denial]`（Denial releases）与 `[denial-phone]`（phonewave recipes）两个签名仓库；所有文件来自包，`pacman -Syu` 升级；设备差异只放 `devices/<codename>/boot/tail/...`，内核模块在 boot tail 里。

### 3.2 已支持设备（官方手册）

RedMagic 11 Pro (`nx809j`)、OnePlus Pad 4 (`iceland`)、OnePlus 12R (`aston`)、Motorola Edge 70 (`roadstr`)、OnePlus Nord CE 2 5G (`ivan`)、Redmi Note 11 Pro+ 5G (`pissarro`)、Xiaomi 11T Pro (`vili`)、Lenovo Idea Tab Pro (`tb373fu`)、OnePlus Pad 3 (`erhai`)、Google Pixel 6 (`oriole`)、Motorola Edge 40 Pro (`rtwo`)。
**无 TB322FC/elden**；`phonewave/devices/` 7 个 codename（aston/roadstr/iceland/infiniti/barbet/pong/rtwo）。

### 3.3 最有价值的参照：`devices/iceland/`（OnePlus Pad 4）

- `device.toml`：`chassis="tablet"`、`resolution=[1904,3040]`、`panel="oneplus,iceland-nt36536"`、`touch="novatek,NVT-ts-spi"`。**与我们 Y700 同分辨率 1904×3040、同为 NT36536 面板控制器/Novatek 触控族**。
- `boot/tail/phone.conf`：`sensors=adsp`、`rtc-offset=on`、`stylus-link=on`；tail 带 modules、GPU/video/touch/WiFi/BT 固件、音频拓扑；`stock-firmware.conf` 从本机 `modem` 分区取 ADSP 固件与 DT。→ 正对应我们 SSC 传感器、RTC 归零、ADSP 固件/音频拓扑问题。
- `README.md`：NT36536 为双 DSI + DSC 1.2 的 video-mode 面板，内核接管 bootloader 已亮 framebuffer/DSI 流水线的做法；从 `userdata` 缩 `denial` 分区；只写 `boot_b`/`init_boot_b`/`denial`。这段可作为未来给 phonewave 加 `devices/elden` 的模板。

## 4. phonewave 可搬服务 / 补丁 / 应用

### 4.1 服务（`phonewave/services/`、README）

- **通用/直接相关**：`haptics/hapticd`（evdev force-feedback + sysfs vibrators，标注 any → 我们 AW86937 `/dev/input/event2/3`）；`clock/rtc-offset`（RTC 不可写时跨重启保时间 → 我们 1970/RTC 问题）；`memory/zram-swap`；`power/battery-stats`（任何有电池）；`screen/screen-record`（任意 Denial，GPU 缩放录 H.264）；`sensors/steinerd`（ADSP 传感器，可选替代 iio-sensor-proxy）；`push/phonewave-pushd`；`wallpaper/wallpaper-depth`（任意 Vulkan）。
- **无关/低相关**：`modem/dmail`/`qmi-tools`、`fingerprint/jiiov`/`uff`（我们 WiFi-only 无 modem/FOD）；`audio/callaudio`/`voicegen`（通话音）。

### 4.2 镜像 recipes / 补丁（`phonewave/image/recipes/`）

- 可映射到 G1 用户态/视频/无线缺口：`fastrpc`、`ffmpeg-denial`（V4L2 m2m DRM prime AV1、v4l2-m2m-enc-padded-source、av_stream_get_first_dts for Chromium）、`bluez-denial`（HOG report maps >512 修复）、`networkmanager-denial`（keep-wowlan-connected-on-wake）、`alsa-ucm-phonewave`、`hexagonrpcd`、`mesa-denial`（多为 Adreno 722/Panfrost，对 830 参考有限）、`cs35l41-protection`、`lpi-gate`、`neard`、`slot-success`。
- 均为 Arch PKGBUILD + 补丁；补丁可按 SPDX 移植到 Debian，但包配方本身不能直接用。

### 4.3 denial-apps

- 跨发行版随 Denial 发的：**Settings/Welcome**（GPUI，带移动材料/GPU/触摸修复）、**Polkit agent**；手机应用：Messages/Calls/Contacts（依赖 dmail/modem，与我们无关）、**Camera**（需 phonewave `braun` raw pipeline，若我们后续要触屏相机 UI 可参考）、**Packages**（基于 pacman，不适用 Debian）、**Sensors**（读 steinerd，当前我们有 iio-sensor-proxy，需时再看）。

### 4.4 Droidloom / GApps 集成参考

- 整机镜像用 `fastboot flash package droidloom-gapps-<ver>-aarch64.pkg.tar.zst` 注入 GApps 包；rescue 存到 `/var/lib/phonewave-system/flashed/`，下次开机在 Denial 前安装；Droidloom 首次 setup 检测到 GApps 会自动启用（已有 Android 数据时只装不启用）。
- Denial 与 Droidloom 原生共享 `denial-insets-v1`（v2 加键盘 inset）、text-input/OSK、通知；Droidloom 要求 `xdg-shell` + `linux-dmabuf` v4 feedback + `linux-drm-syncobj`，Denial 原生支持；我们目前跑 Phoc 需本地 syncobj 补丁。GApps/PI/Widevine 上限不变（上游明示不保证）。

## 5. 对我们（Y700/elden）的价值判断

| 用途 | 价值 | 理由 |
|---|---:|---|
| 直接刷 Denial Mobile Arch 整机镜像到 Y700 | **1/5** | 无 elden 设备/boot image；系统底座 Arch vs 现有 Debian/Phosh/doctor/daily-baseline 资产冲突；安装器假设标准 Android GPT（active boot/init_boot + userdata/denial），我们自定义 GPT 无 denial 分区（且需保护 linux17）；内核树换成 `linux-perpetua` perf 分支（perpetua/v7.3）而非 vk212 7.4-rc6 主线 |
| 作为 Denial Mobile 设备适配模板 | **4/5** | `iceland` 同 1904×3040/NT36536/Novatek/sensors=adsp/rtc-offset，可作将来加 `devices/elden` 的样板；boot tail/stock-firmware 提取模型贴合我们 ADSP/RTC/面板问题 |
| 作为可搬服务/补丁来源 | **4/5** | hapticd、rtc-offset、zram-swap、battery-stats、screen-record、steinerd；ffmpeg/fastrpc/bluez/NM UCM 补丁；可绕过 Arch 包只移植源码/补丁 |
| 替代现有 Debian Phosh/打包/门禁体系 | **1/5** | 失去 daily-baseline、doctor 43 基线、armlinux-* 6 仓、stevia/PMS/中文输入等积累；收益主要是 UI 形态而非 G1 能力 |
| 对 G2 droidloom/GApps 集成参考 | **3/5** | 整机镜像的 GApps 注入/首次启用语义、Denial 原生 insets/keyboard 协同值得抄；但 droidloom 67 已在 Debian 跑通，增量是配置/集成参考 |

## 6. 建议动作（不刷 Arch 镜像）

1. 走 `reports/linux-rebuild-plan-20261218.md` 在 Debian 13 trixie（或当前基线）根 + vk212 上恢复 Linux。
2. 保留 Phosh 默认/回退会话；按 Denial 官方 Debian 13 ARM64 仓库（先核 key fingerprint）`apt install denial denial-flutter-engine`；greetd 增 Denial 会话，`DENIAL_SHELL_PROFILE=mobile`；第一降级档 `DENIAL_NO_VULKAN=1`；按面板写 `outputs.conf`。
3. 验收（全部要真机）：进入 mobile shell；触摸/OSK/锁屏/快捷设置；`iio-sensor-proxy` 自动旋转与锁旋转；Fcitx5+RIME 在原生 Wayland 与 Xwayland 中文输入；音频/音量、WiFi 快捷设置、休眠唤醒；droidloom cell ready、Android app 以原生窗口出现且 insets/OSK/通知正常；165 Hz 性能/发热；`systemctl --failed=0`。
4. 失败即切回 Phosh（同一 rootfs 的 greetd session，不动分区/内核）；成功再决定是否默认 Denial，并新立 Denial 验收门替代 doctor 43 的 Phosh 基线。
5. 若贡献上游：Denial 桌面本身只能提 issue（不接受 PR）；Y700 设备/服务/镜像改进走 `phonewave` PR；内核设备端口走 `linux-perpetua` device PR（规则见 `CONTRIBUTING.md`）；应用走 `denial-apps` PR；droidloom 仍只能 issue。投前按全局规则 42 过 `upstream-gate check`。

## 7. 证据指针（2026-12-18 现查）

- 仓库/版本/PR 数：`gh api repos/denialwm/{denial,phonewave,denial-apps,linux-perpetua,droidloom}`、`/pulls?state=...`、`/commits?per_page=3`、`/releases?per_page=5`。
- Denial 政策/安装/已知问题：`denial/CONTRIBUTING.md`、`denial/docs/INSTALL.md`、`denial/docs/KNOWN_ISSUES.md`、`denial/docs/SESSION_STARTUP.md`、`denial/docs/ROTATION_LOCK.md`、`denial/docs/hardware/WAKE_GESTURES.md`、`denial/README.md`。
- 传感器回退：`denial/compositor/src/bin/deniald/system_sensor.rs`、`orientation_sensor.rs`；profile：`compositor/core/src/environment.rs` / `packaging/arch/session.conf` / `denial-session`。
- 整机镜像/设备：`phonewave/image/README.md`、`phonewave/image/build`、`phonewave/devices/iceland/{README.md,device.toml,boot/tail/phone.conf}`、`phonewave/README.md`。
- 服务与应用：`phonewave/services/*`、`phonewave/image/recipes/*`、`denial-apps/README.md`。
- 设备 PR 规则：`linux-perpetua/.github/CONTRIBUTING.md`。
- 官方手机安装文档：`https://manual.denialwm.org/docs/install-on-a-phone/`（设备表、Arch 整机镜像说明）。
- 本地历史评估（已过时，仅供沿革）：`RESOURCES/sessions/2026-10-26-denial-droidloom深度评估.md`。
