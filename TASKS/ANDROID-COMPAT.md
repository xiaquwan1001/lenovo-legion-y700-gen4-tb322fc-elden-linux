## 6. G2 安卓兼容方案（ANDROID-COMPAT）

### 0. 结论先行

**★2026-11-28 用户裁决：Waydroid（R1）路线收益低，不再当主力考虑 ⇒ 主路线改为 R3 droidloom，Waydroid 降「冷备」（资产留仓、不常驻、不追版本）；备选 = 虚拟机（R2，低优先），R1' redroid 随 R1 一起降级。三条都不依赖 a 槽常驻。**

> 裁决依据（数字与推翻条件）= `../archive/20261219-reports-old/android-compat-route-decision-20261128.md`：我方 droidloom 层 **6 patch / +366 −121 行** vs Waydroid 层 **~2 700 行 C/AIDL + ~1 070 行 shell + 11 项固化配置**；
> 上游 `0.1.0-52` 的 `b30e8d8`（2026-11-27T11:25Z）已修掉我方 `#763` 的 image 侧缺陷 ⇒「要重编 AOSP」不是持续成本；两条路线的身份天花板相同（PI 三档全不满足、Widevine 只有 ClearKey）；
> 设备上 Waydroid 实测**未初始化**（`waydroid status`）。下表「定位」列保留拆分前的原文，加 ⬇ 标注现行定位。

| 路线 | 形态 | 与"无安卓"前提 | 本地现成度 | 定位 |
|---|---|---|---|---|
| **R1 容器** | **Waydroid**（LXC + AIDL/HAL + 我们的 freedreno） | ✅ 完全符合 | ✅ Mesa 26.1.8 解 A830 chip-id、GAPPS 镜像在手、内核 binder/XFRM/netfilter 已开、代理通路已通 | ~~主力，先做（C1–C6）~~ ⬇ **2026-11-28 起 = 冷备**（资产留仓，不常驻、不追上游版本；触发转正条件见裁决报告 F5/F6） |
| **R1' 容器备胎** | **redroid**（Docker/podman/k8s，arm64 官方支持，GMS 经 OpenGApps/MicroG/MindTheGapps） | ✅ 符合 | ⬜ 未装；与我们内核的 binder 配置兼容 | ~~备胎~~ ⬇ **随 R1 一起降级**：仅在「必须跑容器形态」且 R1 修复成本 > redroid 时才验证 |
| **R2 虚拟机** | Android/Debian guest；本机 **无 KVM**（消费者机：XBL 在 secure-boot 链内加载 hyp，主线 `-el2.dtb` overlay 模式只适用 Qualcomm dev kit）⇒ ① KVM-in-EL1+Gunyah backend（RFC 00/34，Linaro，2025-04，配 `qemu-for-gunyah`，需数周 port，WIP）或 ② QEMU TCG（可用但慢，Android 不可接受） | ✅ 不需要 Android 宿主（方案①） | ⚠️ AVF/DroidVM 是 Android 侧用法（与新前提冲突）；Gunyah ABI 兼容性待上机探测（`dmesg \| grep gunyah`） | **调研，不承诺**（C8 书面结论已出，维持低优先） |
| **R3 原生** | droidloom（Wayland 直出窗口，shared-kernel；Denial 合成器同栈） | ✅ 形态最优雅 | 🟡 aarch64 产品已一等（OnePlus Pad 4 真机跑通）且**2026-11-08 起有 aarch64 发布包**（修订 27–30，`0.1.0-30`）；**新增硬门槛：宿主合成器需 `linux-dmabuf` v4 feedback + `linux-drm-syncobj`**（Phosh 不满足）；更早的阻碍是 R1 本身未受阻 | **⬇ 2026-11-28 起 = G2 主路线**（跟上游 `main` 发版 + 我方 `patches/local/` 6 条上限；`linux-dmabuf` v4 + `linux-drm-syncobj` 前置**已由 phoc 补丁解决**） |
| （相邻）| Win-x86 转译 Box64+Wine | ✅ | ✅ **PoC 已成功** | 已交付，与 R1 共用 chroot/防护范式 |

> **为什么容器当初优先**（2026-11-28 前的口径，保留作沿革）：它是唯一"不重启、不离开 Linux、能用我们自己的 GPU 驱动栈、可单独卸载"的形态；
> 且社区在**纯 Linux 宿主**上把 GMS/Widevine 做进容器的先例最多（`../RESOURCES/README.md` §1.3）。
> **2026-11-28 改判的核心理由**：容器的 4 项优势（相机/音频/传感器/GMS 登录）来自**我们自编的 ~3.8 k 行**（属于继续背债，不是白拿），
> 而它的形态是「一个全屏 Android 窗口」，与「Android 应用进 Phosh 桌面」的项目目标相反；droidloom 这一侧的缺陷集中在宿主用户态可修层，且上游活跃（2 天一版）。
> **保留 Waydroid 资产的唯一理由**：相机/音频/传感器三项只有它有本机实证，需求转向「用平板发布照片/视频/直播」时可 60–90 min 恢复。

---

### 1. 兼容度评估（5 维，**分数随实测更新**，当前为初始估计）

| 维度 | R1 Waydroid | R1' redroid | R2 VM | R3 原生 |
|---|---|---|---|---|
| C1 功能兼容（App 能装能跑，含厂商 App/游戏） | 4 | 4 | 4 | 3 |
| C2 身份兼容（GMS 登录、Play Integrity、Widevine） | **2**（GMS 登录+连通 ✅；PI ≤ BASIC/DEVICE 且**需伪装、不可承诺**；DRM **无**）→ `archive/20261219-reports-old/c3-pi-tiers-closeout-20261110.md` | **★2026-12-09 第六十九轮（droidloom cell 只读现查）**：GMS 包 **0/139**（`com.google.android.gms` 不存在）、`dumpsys media.drm` 服务不存在、DRM HAL 仅 `android.hardware.drm.IDrmFactory/clearkey` ⇒ 在本形态下 PI 的「可测」这一档**直接判否**、Widevine 判否定（不是 L3 的问题）；取证面与命令 = `reports/limbus-g2-integrity-r69-20261209.md`（§4b 回填）、设备读数 = `out/dl-rot-r69/06-integrity-readings.txt` **★2026-12-09 第六十九轮 lane g（用户授权装 GApps，已回滚）**：GApps **装得上**（LiteGapps arm64 17.0 official v5.1 → `droidloom-gapps` add-on，哈希绑定通过、GMS 26.15.32 / Phonesky 50.7.34 在 cell 内），PI 从「不可测」推进到「**请求已入 Finsky IntegrityService**」，回包 −17 的两个硬阻断 = **无 TEE 证明锚（key attestation ProviderException）** + **cell→Google 无通路（DroidGuard 60 s 超时，本网 GFW、cell 无代理）**；`deviceRecognitionVerdict` 仍无读数；Widevine 仍 ClearKey-only（`media.drm` 服务不存在）⇒ 详见 `reports/droidloom-gapps-r69b-20261209.md`、决策项 = `TASKS/next/T113.md` **★2026-12-09 第七十轮 T113 收口（真读数）**：阻断②已打掉 —— cell→`droidguard.googleapis.com:443` 通（TLS 1.3 实测），SPIC 回 **`deviceRecognitionVerdict: []`**（`MEETS_*`=0、`NO_INTEGRITY`；logcat `requestIntegrityToken() finished`），即 **有读数、但 Google 对本环境判空**，与阻断①（无 TEE 证明锚）一致；Widevine 仍 ClearKey-only。⇒ C2 的 PI 一档由「无读数」升为「**有真实读数 = `[]`**」，等级不变（仍不可承诺 DEVICE/BASIC）；报告 `reports/t113-egress-r70-20261209.md` | 同 R1（同栈，净增益 0） | 0（无 TEE 给 guest） | 0（上游明确免责） |
| C3 性能（GPU/帧率/内存） | 4（freedreno 直驱） | 3–4（GSI + binder GPU HAL） | 2–4（图形最不确定） | 4 |
| C4 系统集成（窗口/输入/**传感器**/音频/相机/文件） | 3（传感器、相机是短板） | 3 | 2 | 4 |
| C5 可逆与风险（可卸载、不触信任根） | 5（删容器即净） | 5 | 4 | 5 |

**分数口径**：1=不可用 3=可用有坑 4=日常够用 5=等同真机。**C2 一律先填"待调查"，实测后回填**（C3/C4 允许边测边改）。

---

### 2. 兼容层设计（`elden-droid`）：容器优先的四件事

```
   Phosh/Wayland ── eldroid-cli (统一入口: start/stop/status/reset)
        │
        ├── R1 waydroid session ──┐
        ├── R1' redroid container ┤（二选一，切换验证用）
        │                         ▼
        │        ┌────────────────────────────────────────┐
        │        │ eldroid-bridge（我们要写的适配层）      │
        │        │  ① 传感器注入  uinput + UDP sensord     │  ← C4，补 SLPI 7 颗缺失
        │        │  ② 相机共享    v4l2loopback + sampler   │  ← C5（待 G1-5 相机出流）
        │        │  ③ 音频通路    PipeWire → AudioReach    │  ← C6（待 G1-4 听声）
        │        │  ④ 身份/商店   GApps 注入 + 未认证注册  │  ← C3（先复现社区做法，不预设结果）
        │        │  ⑤ 网络/代理   已通（netd+默认路由+http_proxy）
        │        └────────────────────────────────────────┘
        └── 回退保险：stock Android 镜像包 + EDL 全量包（可整机复原，但非常驻）
```

| # | 缺口 | 我们的补法 | 不做什么 |
|---|---|---|---|
| ① | SLPI 7 颗传感器（IMU/磁力/气压/温湿度/SAR/霍尔/光感）主线不可用 | **UDP HAL 真实现**（原 uinput 方案作废——waydroid sensors HAL 是 stub，不读 evdev，见 `archive/topics/SENSORS-WAYDROID-STUB-2026-10-03.md`）：waydroid-build 树 `hardware/waydroid/sensors/Sensors.cpp` 实现为「UDP 收值 → 喂 framework」（已编译成功）；入口 prop = `waydroid.sensors.enabled`（**勿用** `waydroid.stub_sensors_hal`，会触发 framework 锁旋转）。真值来源：① `scripts/eldroid-sensord.c` 编译出的 `eldroid-sensord --send 容器IP --fake`（兜底纯软件轨迹；**二进制不入仓**，源码在 `scripts/`）；② 同型号另一单元 a 槽 Android 经 Termux:API 转发（`env-pass/scripts/` 下的 `sensor-send-termux.sh`，设备等价的直接红利；2026-11-27 核实在盘）；③ 其他安卓设备 | 不移植 QMI-SNS/不救 SLPI 固件；不动 Qt5/sensorfw（droidian 路线，Alpine 不现实） |
| ② | 容器无相机（厂商 camera-provider 不可用） | mainline camss 出流后 `v4l2loopback` 转发进容器 | 不写厂商 camera HAL |
| ③ | 容器音频路径未接（AudioReach 刚通） | PipeWire 桥接；先打通播放，再测录音 | 不追求低延迟游戏音频（先量化） |
| ④ | GMS/商店/DRM 身份 | **按社区既有做法逐条复现并记录**：GApps 包（OpenGApps/MindTheGapps/MicroG 三选 + **WayDroid-ATV arm64 GAPPS 镜像** 2026-01 SourceForge）、未认证设备注册流程、Widevine L3 注入（**x86-64 有现成库；arm64 仅 Android 11 有、A13 无**——2026-10-07 `waydroid_script` 源码核实）；每次只变一个变量 | **不预设"不可能"**；不做密钥伪造/绕过安全启动 |
| ⑤ | 传感器之外的输入/窗口 | 触屏/键盘/鼠标由主线输入子系统透传；窗口用 phoc freeform；**马达已透传（✅ C10，2026-10-13：容器 `vibrator` HIDL HAL 写的 `leds` 节点由宿主桥目录 bind 覆盖 + `elden-hapticd` 转 `aw86927` FF_RUMBLE；`PITFALLS #232–#238`）** | — |

---

### 3. 「a 槽可弃」带来的风险与对冲（必须如实记账）

| 风险 | 影响 | 对冲 |
|---|---|---|
| 放弃 Android = 失去"100% 兼容兜底"，兼容度完全取决于 R1/R1' | 强检测 App / 银行类 / L1 DRM 场景可能整体不可用 | 保留 `backup/stock-259/` + EDL 全量包 + `restore-259/` 流程；**恢复只需一次 EDL**（不是不可逆） |
| 一旦 a 槽被覆盖，无法再"用真 Android 校准" | 无法对照真机行为 | **已对冲（2026-10-11 采自 U2 a 槽）**；产物与剩余项指针 = §5 Q5 |
| 手术回收 Android 分区（`super_a/b` 等）扩大 Linux 空间 | 更彻底不可逆 | 只在 G1 稳定后做，做前 EDL 备份 + 读回校验；分区表脚本化 |
| 无 Android ⇒ AVF 路线（需 Android 宿主）自动失效 | VM 路线只剩高成本方案 | 所以 VM 定为"调研不承诺"（C8）；若将来需要，任一台单元刷回 stock Android 即可（等价原则保证可换机） |

---

### 4. 待你拍板（1 条，都是取舍不是参数）

1. **是否 Phase B 回收 Android 专属分区**（`super_a/b`、`boot_a`、`recovery_a` 等，腾数十~上百 GiB 给 Linux）？
   —— 好处：一次解决容量；代价：回退只剩 EDL 全量刷。默认**暂不回收**，等 G1 全绿。

---

### 5. 验收用例集（C9/A15，2026-10-02 定稿）

> 用法：上机后逐条实测，结果填「实测」列；打分口径同 §1（1=不可用 3=可用有坑 4=日常够用 5=等同真机）。

| # | 用例 | 验收阈值 | 依赖 | 实测 |
|---|---|---|---|---|
| U1 | Play Store 登录 | 登录+同步完成 ≤ 5 min；失败模式记录 | C2 | |
| U2 | Play 安装 3 个目标 App | 成功率 3/3；≤ 3 min/App | C2 | |
| U3 | 地图旋转（传感器注入） | 方位角 <500 ms 反映到视图，无跳变 | C4 | |
| U4 | 视频通话（相机+音频） | 对端可见可闻；端到端延迟 ≤ 400 ms；5 min 不断流 | C5+C6 | |
| U5 | 流媒体（Widevine） | YouTube/Disney+ 可播；记录实际分辨率与 DRM 级别（L3 上限如实记） | C3 | |
| U6 | 游戏（GPU） | 目标游戏 30 fps @ 默认画质；帧时间抖动 <30% | — | |
| U7 | 相机出流进容器 | 预览出帧 ≤ 2 s；前后摄切换成功 | C5 | |
| U8 | 容器音频 | 播放可听；延迟 <100 ms；录音通路单独记 | C6 | ✅ **播放 2026-10-11**（闹钟出声，宿主 `pactl list sink-inputs` + 用户实听）＋ **录音通路同日语**（`TestRecord`：samples≈233k、rms≈457、peak≈1815；宿主 `source-output … s32le 2ch 16000Hz`）。延迟未量化；“app 级”录音受容器 emulated storage（`emulated;0 unmountable`）阻塞，另立 |
| U9 | 多窗口/freeform | 2 窗口并排不崩；焦点切换正常 | — | |
| U10 | 休眠唤醒 + 切槽回退 | 熄屏唤醒不丢容器会话；a/b 往返后容器数据完好 | C7 | |

### 6. 版本基线与「自编 / 预制」账（2026-10-06 裁决）

**A. 容器 Android 版本：维持 LineageOS 20（Android 13），不追新版本。**
换版本本身不是编译问题（社区有现成镜像），且**不解决 G2 的两个真瓶颈**（arm64 Widevine L3 无库、GMS/PI 认证）；
新版反而 **Play Integrity 更严、arm64 支持更差**。

| 版本 | 现成 arm64 镜像 | Widevine(arm64) | 备注 |
|---|---|---|---|
| **LOS 20 / A13（现用）** | ✅ 官方 Waydroid OTA | ❌ | Waydroid 官方主线；PI 绕过先例最多 |
| LOS 21 / 22.2（A14/15） | 社区，主要 x86_64 | ❌ | 集成有 bug（`waydroid app install` 坏，需 adb） |
| LOS 23.2（A16） | ❌ 最新 release 原文明写「ARM64 images are NOT available」 | ❌ | 越新越偏 x86_64/PC |

**触发换版本（须有证据，不预设）**：① 目标 App 出现 `minSdk > 33` 装不上；② 某个必须能力只在 ≥A14 有；
③ LOS 20 镜像停更、而新版镜像开始带 **arm64** Widevine L3。
**换法**：优先下现成镜像（~2 GB），Mesa 对新分支重编一次（~10 min）后 bind-mount，**不重编整个 Android**。
证据：`../RESOURCES/README.md` §1.3；WayDroid-ATV releases 页（20260717「LineageOS 23.2 / ARM64 not available」）。

**B. 后续各线的编译量账**

| 线 | 自编内容 | 结论 |
|---|---|---|
| **容器 R1（LOS 20）** | Mesa（已编，偶发重编）+ sensors HAL（已编）+ 可选一次 `vendorimage` | 已 2/3 完成；编译不是瓶颈 |
| **Win-on-ARM VM（DroidVM / crosvm+Gunyah）** | 主链全预制：DroidVM APK + `DroidVM-Prebuilts`（含自建 crosvm，带 SBSA UART/PmReset）+ 驱动 `gunyah-guest-drivers-windows` **dev release zip** + 微软 Win11 ARM64 ISO；**唯一可能要编 = guest UEFI 固件**（本地 `edk2-aarch64-gunyah` 1.5 G，含 Windows ramfb 分支；EDK2 构建 ~10–30 min）——若 prebuilts 已带则 **0** | **基本不用编**；真工作量在：① 映象构建需 **x64 Windows 或 Apple Silicon 主机**（本机 x86_64 Linux 缺此平台）；② `viogpu` **未移植** ⇒ 无 GPU 加速（仅 simplefb）；③ 需 a 槽 Android + root |
| **Win-x86 转译（G3）** | **0**：box64 deb / Wine（Ubuntu amd64）/ Hangover wowbox64 / DXVK / VKD3D-Proton 全为预制；PoC 已成功 | 剩配置+性能+打包；真要 FEX-Emu 也有预制 release |

> 配套：`../RESOURCES/README.md` §2.5 P3「AOSP 工作树整树删」一栏据此**裁决保留**（Mesa 偶发重编需要它，与换不换安卓版本无关）。

**C. GPU 栈的编译量（2026-10-06 核账）**

| 层 | 组件 | 编？ |
|---|---|---|
| **宿主内核**（msm DRM + adreno a8xx） | 我们的 mainline 树 | ✅ 自编，但本就属 G1 主线；`patches/` 里**无 GPU 专属补丁**（0002/0006/0007/0008 均属显示/面板） |
| **宿主固件** gen80000 `zap/sqe/gmu/aqe` | vendor 提取 | ❌ blob |
| **宿主用户态** GL/Vulkan | Debian 13 `apt` 预制：`libgl1-mesa-dri`(freedreno) + `mesa-vulkan-drivers`(Turnip) + `libegl1`/`libgl1` + `libvulkan1`（Alpine 期为 `mesa-dri-gallium`/`mesa-vulkan-freedreno`/`mesa-egl`/`vulkan-loader`） | ❌ **预制、零编译**（PITFALLS：chip-id 补丁**不要**打，原版才对；未打过） |
| **Android 用户态** | AOSP `external/mesa`（freedreno GL + Turnip）+ minigbm/gralloc + libdrm | ✅ **自编**：`scripts/mesa-build.sh` 定向 make 11 库（已交付，~5.5 min；ccache 热后 ~10 min）；**已完成** |
| **Android 原厂 GPU blob**（libgsl/Adreno utils/KGSL） | Waydroid MAINLINE vendor 用 Mesa 替代，不用 | — |
| **VM 内图形**（virglrenderer/gfxstream） | DroidVM/AVF 预制 | ❌（Windows guest 的 `viogpu` 才是未移植缺口） |

**重编触发**：① 内核 DRM/A830 特性变化或 hang 调优（`has_fs_tex_prefetch` / 26.3 turnip 分支）→ Mesa 重编 ~10 min；
② 换 Android 版本（若触发）→ 对新分支重编一次；③ 想把 bind-mount 改成持久 `vendor.img` → `make vendorimage`（1–3h，一次）。
**结论：宿主用户态 GPU 编译量 = 0；Android 用户态 GPU = 1 组 11 库（已完）；剩下只有偶发 mesa 重编与可选 vendorimage。**


## 指针（2026-12-02）
- 不依赖 AOSP 的兼容层调研：`archive/20261219-reports-old/android-compat-no-aosp-research-20261202.md`；Limbus 的 app-sealing/root 绕过取证：`archive/20261219-reports-old/limbus-appsealing-root-bypass-20261202.md`。

## 指针（2026-12-02 晚，forky 迁移后）
- **droidloom 在 forky 上起不来**（G2 线新增观测，未定位）：`systemctl --user status droidloom` 报
  `droidloomctl: validate direct host Android storage: unsafe Android storage parent: /`，随后 `start-limit-hit`。
  已排除：mesa 版本符号（`libgallium-26.2.7-1.so not found` 已随 T89 修掉）、GPU 渲染（现为 `Adreno 830v1`）。
  未查：`/var/lib/droidloom/users/1001/data`（root:root 700）与 `/etc/droidloom/cell.json` 的 `data_dir` 校验路径；
  `/` 属主已由 1000 改为 root（`PITFALLS #819`），与本报错可能有因果，需单独取证。

- **不编译 AOSP 的可行性量化（2026-12-02，lane E）**：六条路线按「零自建 / 少量自建 / 一改就回 AOSP」三档打标，含推荐排序与推翻条件 = `archive/20261219-reports-old/android-without-aosp-20261202.md`；与 `archive/20261219-reports-old/android-compat-no-aosp-research-20261202.md`（同日另一 lane，覆盖内核契约面）互补，不重复。
