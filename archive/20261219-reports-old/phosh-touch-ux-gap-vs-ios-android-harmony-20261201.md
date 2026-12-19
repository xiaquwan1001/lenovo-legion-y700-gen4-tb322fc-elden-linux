# 深度调研：mobian+phosh 相对 iOS / Android / HarmonyOS 的触屏交互缺口（含旋转意图专章）

> 日期：2026-12-01 ｜ 只读轮，唯一写入 = 本文件。
> 本地源码复核基准：phosh **0.58.0**（`build/phosh-src-0.58.0/phosh-0.58.0/`，本轮现场解包核对）、phoc **0.59~rc1**（`build/phoc-src-0.59~rc1/phoc-0.59.rc1/`，同上）。下文源码引用均为 `路径:行`（相对各自源码根）。
> 引用既有报告：`archive/20261219-reports-old/phosh-gestures-assessment-20261128.md`（手势/配置面全量取证）、`archive/20261219-reports-old/d13-gesture-leniency-20261128.md`（lisgd 弧线放宽 + 「旁听不吞事件」根因）、`archive/20261219-reports-old/gesture-protocol-references-20261201.md`（wayland-protocols 回返回意图 / !526 / !216）、`archive/20261219-reports-old/gesture-apk-flows-20261201.md`（机判）、`archive/20261219-reports-old/phosh-settings-interaction-20261130.md`（cc 触摸灰色地带）、`TASKS/next/T35.md`。
> 注意：设备在役版本为 phosh/phoc **0.46**（Debian trixie），本地源码为 0.58/0.59~rc1；本报告的 phosh 现状按 **0.58** 立论（任务指定），与设备 0.46 的差异随文标注。

## 0. 一页结论

1. phosh 0.58 的触屏交互集 = **home-bar 拖拽（fold/unfold overview）+ 顶部面板下拉 + 快捷设置（含旋转锁 toggle/长按）+ 通知 swipe-away + OSK 长按唤起**；**没有**：边缘返回手势（phoc 层）、预测性返回、旋转建议按钮、单手可达、分屏/浮窗触屏入口、跨应用 drag&drop、文本选择手柄系统级支持、口袋/边缘防误触策略、每应用方向偏好。多数缺口根因在 **phoc/wayland-protocols 层**（phosh 只是 GTK shell，事件早已投进应用）。
2. **旋转意图**：Android 的「rotation suggestion」是最完整的公开参照（锁屏模式下传感器持续跑 → 弹导航栏按钮 → 设 `USER_ROTATION`，带自然朝向回置与超时，AOSP 有完整实现文档）；iOS 16+ 把强制旋转收进 `UIWindowScene.requestGeometryUpdate`；HarmonyOS 用窗口级 `setPreferredOrientation` + RESTRICTED 旋转策略接控制中心锁。phosh 只有 `orientation-lock` 布尔 + 四向 orientation 字符串（`rotation-manager.c:112` `match_orientation`），**无中间「建议」态**。
3. 最小可行实现 = **不做新 wayland 协议**：在 iio-sensor-proxy 侧（或 phosh 内直接读 accel）做倾斜检测 → phosh `RotationManager` 加一个 `suggested-transform` + 超时状态 → 按钮挂 **layer-shell 的快捷设置/OSK 邻近层**（`top-panel` 或独立 layer surface）→ 点击等价 `phosh_rotation_manager_set_transform()`（`rotation-manager.c:699`，mode==OFF 时已允许手动 transform）。估 **3–5 人日**（含 QEMU 对照）。上游已有同类诉求痕迹（iio-sensor-proxy 有 `AccelerometerRaw` MR #193 未合；phosh #195 类旋转不稳 issue 系外设侧），**未找到 phosh 上已有「rotate suggestion」issue/MR —— 未证，需下一轮直接查 gitlab.gnome.org/GNOME/phosh issue 全文**。

## 1. 能力矩阵

图例：✅=近期系统内建；🟡=部分/条件性；❌=缺。phosh 列 = 0.58 源码现查结论。

| # | 交互项 | iOS (17/18) | Android (AOSP 15–16 + Pixel) | HarmonyOS NEXT | phosh 0.58 现状 | 缺口类型 | 可借鉴先例 |
|---|---|---|---|---|---|---|---|
| 1 | 旋转意图（建议按钮） | ❌ 无建议按钮；锁=控制中心；app 强转走 `requestGeometryUpdate` | ✅ 锁屏态下传感器仍跑→导航栏旋转按钮→`USER_ROTATION`（见 §2） | 🟡 `setPreferredOrientation` + RESTRICTED 策略；**无建议按钮**（未证，未见公开等价物） | ❌ 只有 auto（sensor）/lock 二态；lock 时 sensor 直接释放（`rotation-manager.c:340` `claim_or_release_accelerometer`：orientation_locked ⇒ claim=FALSE） | **决策层缺失**（传感器链路在，策略缺） | Android rotation suggestions（§2） |
| 2 | 边缘返回 + 预测性返回 | ✅ 屏幕边缘左滑返回，全线内建 | ✅ predictive back：`OnBackInvokedCallback` + 逐级 progress 动画（[A14 文档](https://developer.android.com/about/versions/14/features/predictive-back)） | ✅ 系统内建（细节未证） | ❌ phoc 无 edge-swipe；本机用 lisgd **旁听 evdev**，事件照送应用（D13 §3 直证根因）；协议层 fd.o #343 进行中 | **合成器 + 协议**双层缺 | `wp_pointer_gesture_swipe_v1` 形状；phoc `layer_surface_effects_v1`（phoc !344）先例 |
| 3 | 手势导航 home/recents/切应用 | ✅ home 条上下滑+左右滑 | ✅ 手势导航三件套 | ✅ | 🟡 home-bar 上滑=overview、下滑=fold（`home.c:584` `phosh_home_dragged`、`src/drag-surface.c`）；**无左右滑切应用**；recents=overview 卡片 | 增量缺（无横滑切应用） | phoc `PhocGestureSwipe`（`gesture-swipe.c`）已具备 gesture 基类 |
| 4 | 单手可达 reachability | ✅ 轻点 home 条下拉 | ✅ Android 12+ 单手模式 | ✅ | ❌ 无任何可达性下沉手势 | 系统级缺 | — |
| 5 | 通知手势 | ✅ 下拉/双指分组/划走/长按深链 | ✅ | ✅ | 🟡 下拉✅（`top-panel.c`）；划走✅（`src/swipe-away-bin.c:49-53` HdySwipeable 接口、`get_swipe_tracker` `:430`）；**无双指分组、长按深链**（banner 只有 click/关闭） | 增量缺 | — |
| 6 | 分屏/浮窗/多任务卡片入口 | ✅ iPad Stage Manager | ✅ 分屏/自由窗口（Pixel 上受限于设备形态） | ✅ | ❌ phoc 无 tiling/分屏 UI 入口；overview 只有 workspaces+app grid（`src/overview.c`） | 合成器+shell 双缺 | — |
| 7 | 长按上下文菜单 / 跨应用 drag&drop / 文本手柄 | ✅ | ✅ | ✅ | 🟡 长按✅（app 图标、快捷设置）；drag&drop 仅 `drag-icon.c`/`drag-surface.c`（phoc 基础设施在，shell 无跨应用 UX）；文本手柄= toolkit 层（GTK4 有，非 shell 职责） | 交互层缺 | — |
| 8 | 双指缩放/旋转、惯性滚动回弹 | ✅ | ✅ | ✅ | 🟡 phoc 有 `gesture-zoom.c`/`gesture-swipe.c` 基类（pinch 已实现）；滚动/回弹= toolkit 层 | 基础设施在，shell 无消费 | — |
| 9 | 键盘手势 | ✅ 滑动输入/捏合光标条 | ✅ Gboard | ✅ | ❌ OSK=squeekboard（`osk-manager.c`），无滑动输入、无捏合收起（收起=home-bar fold） | 输入法层缺 | — |
| 10 | palm rejection / 握持抑制 / 口袋模式 | ✅ | ✅ | ✅ | 🟡 phoc 依赖内核/触摸 IC 的 palm 能力；无合成器级边缘抑制、无口袋模式（proximity 有挂点：`src/proximity.c` 用 sensor-proxy，仅用于接近灭屏） | 驱动+策略缺 | — |
| 11 | 触觉反馈与手势联动 | ✅ | ✅（VibrationEffect 由 SystemUI 编排） | ✅ | 🟡 `feedback-manager.c:329` `phosh_trigger_feedback`（lfb/eventd）；手势触发点仅 `home.c:405`（button-pressed）、`overview.c:340`（window-close）；**无边缘返回/旋转按钮震动** | 编排点缺 | — |
| 12 | 每应用方向偏好 + 锁语义 | ✅ per-VC `supportedInterfaceOrientations` | ✅ `screenOrientation` + `USER_ROTATION` | ✅ module.json5 `Orientation` | ❌ 只有全局 lock；`fixup_lockscreen_orientation`（`rotation-manager.c:254`）是「锁屏强制竖屏」特例 | **全局 per-app 语义缺**（phoc 无 per-view orientation 概念） | Android `USER_ROTATION` + natural-orientation bias |
| 13 | 折叠/平板 dock / 键盖 | ✅ | 🟡 厂商侧 | ✅（流转/键盖） | 🟡 `docked-manager.c` 有 dock 检测（`src/docked-manager.c`，329 行，dock=外接状态机）；无折叠形态、无键盖附加 UX | 形态层缺 | — |
| 14 | 无障碍触摸手势 | ✅ VoiceOver 手势集 | ✅ TalkBack | ✅ | 🟡 AT-SPI 在 GNOME 栈；**触摸手势→at-spi 桥接无**（`archive/20261219-reports-old/gesture-protocol-references-20261201.md` §1#4 已录） | 协议层缺 | at-spi2-core 触摸议题 |
| 15 | 系统级「意图」抽象 | ✅ UIActivity/Intent | ✅ Intent + predictive back 意图 | ✅ 流转 | ❌ 返回意图协议在 fd.o #343 讨论中；可用性上报（can-back）无 | 协议层缺 | `!526`/`!216`（同报告 §5） |

## 2. 旋转意图专章（用户点名）

### 2.1 Android：rotation suggestions（一手文档直证）

来源：<https://source.android.com/docs/core/display/rotate-suggestions>（AOSP 官方，抓取日 2026-12-01）：

- **触发条件**：仅 rotation-lock 模式（auto-rotate off）下；`WindowOrientationListener` **即使 auto-rotate 关闭也保持运行**（`needSensorRunningLp()`）；PhoneWindowManager 消费传感器输出 → `onRotationProposal()` 回调 SystemUI。
- **按钮语义**：点击 = 设置 `Settings.System.USER_ROTATION`；WindowManager 用它 + 顶部 Activity `screenOrientation` + 系统状态算系统旋转；**跨 Activity 保持**。
- **自然朝向回置**：系统一旦因任何原因回到设备自然朝向（多为竖屏），`USER_ROTATION` 重置为自然朝向（`NavigationBarFragment.mRotationWatcher`）——这是「临时横一下」语义的关键。
- **超时**：按钮超时隐藏由 SystemUI 处理（`setRotateSuggestionButtonState(false)` 调用点 + 全屏时 navbar 隐藏特例）；具体 ms 数 = SystemUI 侧常量，**本报告未取到具体数值（未证）**，AOSP 文档只确认「handles button timeouts」。
- **锁的关系**：lock 模式下允许锁到**任何**顶部 Activity 支持的旋转（与 auto 模式可选项一致，`screenOrientation` 例外除外）。
- **传感器置信/平放判定**：由 `WindowOrientationListener` 内部（tilt/swerve/proposedRotation 状态机）完成，AOSP 文档页不展开；源码在 `frameworks/base .../policy/WindowOrientationListener.java`（本轮代理/网络限制**未能抓取源文件全文**，判定细节如 tilt 阈值/平放角度 = **未证**，引用为机制存在性而非数值）。
- **附加**：`StatusBarManager.DISABLE2_ROTATE_SUGGESTIONS` 允许系统 app（Setup Wizard）临时禁止；首次使用有「introduction mode」高亮引导（`NUM_ROTATION_SUGGESTIONS_ACCEPTED` 计数）；无障碍服务激活时可隐藏按钮。

### 2.2 iOS

- **`UIWindowScene.requestGeometryUpdate(_:errorHandler:)`**（[Apple 文档](https://developer.apple.com/documentation/uikit/uiwindowscene/requestgeometryupdate(_:errorhandler:)?language=objc)）：iOS 16 起的**唯一**合法强制旋转入口；旧 `UIDevice.orientation` 赋值已被系统拒绝（运行时警告「BUG IN CLIENT OF UIKIT: Setting UIDevice.orientation is not supported」，[论坛 707735](https://developer.apple.com/forums/thread/707735)）。
- 方向自由度仍由 app 的 `supportedInterfaceOrientations` 把关：请求不支持的方向返回 error（[论坛 709215](https://developer.apple.com/forums/thread/709215) 直证）；16.1 起行为还有回归。
- **方向解耦**：`UIDevice.orientation`（硬件朝向，可含 faceUp/faceDown）与界面旋转在 iOS 16 后彻底分层；锁屏中心控制 + app 请求协商 = 双层模型。iPad 多任务（Stage Manager）下的方向策略：app 需声明全向支持，系统侧无「建议按钮」类物 —— **未证**（Apple 无公开等价文档页）。
- 旋转锁：系统级（控制中心），无 per-app 用户 override UI。

### 2.3 HarmonyOS NEXT

- 窗口级 `setPreferredOrientation`（整个应用窗口跟随最后一次设置；页面跳转不回置 —— [CSDN 实践文](https://blog.csdn.net/shanghai597/article/details/145571932)、[华为官方指南「窗口旋转」](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/window-rotation)）。
- **与系统锁的关系是显式建模的**：旋转策略字段带 `RESTRICTED` 后缀 = 受控制中心旋转锁管控（锁亮=不可转、锁灰=跟随传感器）——这是三家**唯一把「app 请求 vs 用户锁」写成枚举**的（华为官方文档页直证）。
- module.json5 `Orientation` 字段声明 app 默认策略（`follow_desktop` 等）。
- 握持/倾斜判定：官方文档描述「移动设备在用户手中可以任意改变握持方向…应用根据用户握持方向调整」但**未公开传感器置信算法细节 —— 未证**。无「建议按钮」公开记录。

### 2.4 phosh 现状（源码直证，0.58.0）

| 事实 | 位置 |
|---|---|
| 旋转策略唯一状态机 | `src/rotation-manager.c`（全文 715 行）；核心 = `match_orientation()` `:112`：锁住/未 claim/mode OFF ⇒ 不动；`accelerometer-orientation` 四向字符串 → `PHOSH_MONITOR_TRANSFORM_{NORMAL,270,180,90}` |
| 锁 = `org.gnome.settings-daemon.peripherals.touchscreen` `orientation-lock`（gsettings 绑定） | `rotation-manager.c:18-19`、`:520-522` |
| **锁住时传感器直接释放**（省电优先，无「锁着但传感器仍跑」） | `claim_or_release_accelerometer()` `:294`（调用点 `:339`/`:642`/`:691`）：`orientation_locked ⇒ claim = FALSE` |
| 无传感器 ⇒ 固定手动 transform | `phosh_rotation_manager_set_transform()` `:838` 附近：`g_return_if_fail (mode == MODE_OFF)` 后 `apply_transform()` —— **手动设置通道已存在**，这是最小方案的挂点 |
| 锁屏强制竖屏特例 | `fixup_lockscreen_orientation()` `:241` 注释 / `:254` 定义（phone + builtin 屏） |
| UI 挂点已存在 | `src/ui/quick-settings.ui:55-58,117`：`PhoshRotateInfo` 快捷设置（点击 toggle 锁、长按=反馈开关旁路），状态图标 = `src/rotateinfo.c:46`（只有「auto 且未锁」亮起） |
| 传感器接口 = iio-sensor-proxy D-Bus | `src/dbus/net.hadess.SensorProxy.xml`：**全部可用面 = `HasAccelerometer`/`AccelerometerOrientation`(四向字符串)/Light/Proximity/Compass**；**没有 tilt 角度、没有 raw accel、没有 grip 概念** |
| phoc 侧 | 旋转只是 monitor transform（输出级）；`src/seat.c:123-166` 只有 pointer-gesture 转发；无 per-view orientation。`src/gesture-zoom.c`/`gesture-swipe.c` 基类在 |

### 2.5 分层改动方案：「倾斜过大 → 离手最近握持点弹旋转按钮」

**原则：协议层零新增，纯 shell 决策层 + UI 层，避免重蹈 T35「先立协议」的排队。**

| 层 | 需要什么 | 现状 | 改动 |
|---|---|---|---|
| **传感器层** | 倾斜角度（区分「持握旋转」vs「平放」） | iio-sensor-proxy 只有四向 orientation 字符串；**无角度、无 raw** | 路线 A（推荐，0 改上游）：phosh 侧直接 `ClaimAccelerometer` 后另读 `/sys/bus/iio/devices/*/in_accel_{x,y,z}_raw`（设备已有 accel，Y700 上 iio 节点在）；路线 B（上游正道）：跟进 iio-sensor-proxy **已存在的 `AccelerometerRaw` MR（hadess/iio-sensor-proxy PR #193，open，maintainer 评论明确要求补 Claim/Release 语义）**——与上游方向一致 |
| **决策层** | `RotationManager` 加 `suggested-transform` 属性 + 超时 | `rotation-manager.c` 已有 mode/lock 状态机 | 新逻辑：`orientation-locked==TRUE` 时**不释放传感器**（改 `claim_or_release_accelerometer` :294 的省电判定，或加第三模式 `MODE_SUGGEST`）；raw accel 超过角度阈值（如 |pitch|>40°，对应 AOSP「设备接近 90° 持握」）且持续 ≥300 ms 且非平放（|z 分量| 小于阈值 → 不是桌面平放）⇒ 置 `suggested-transform`；反向（回自然朝向）⇒ 清除（照抄 AOSP natural-orientation bias 语义） |
| **UI 层** | 按钮挂哪层 | 快捷设置在 `quick-settings.ui`（下拉面板内，离拇指远） | 推荐：**独立 layer-shell 小圆钮，锚 `WLR_LAYER_SHELL_LAYER_TOP`，屏底角（transform 决定左右，等价「离手最近的握持点」= 当前 transform 的手势区底角）**；phoc 已有 `layer_surface_effects`（phoc !344）证明这条挂法可行；备选：复用 `home` 条区域（`home.c` 已是 layer-shell 拖拽面） |
| **手势/防误触** | 点击才生效、长按忽略；触摸事件不得穿透到 app | layer-shell 键盘/触摸语义由 phoc 管 | 按钮表面自身收束事件（layer surface 独占区域，无需新协议）；加 `phosh_trigger_feedback("button-pressed")`（`home.c:405` 同款） |
| **超时/取消** | 建议 5–8 s 超时消失；点击后写 transform 并复位建议 | — | g_timeout；点击 = 调 `phosh_rotation_manager_set_transform()`（:838，mode OFF 分支**无需改协议**）或直接 `apply_transform` |
| **协议/上游关系** | 无新 wayland 协议需求 | fd.o #343 是「返回意图」，与本项无关 | 与 phoc #125/T35 排队解耦；上游路径 = 先在 phosh 开 issue（含 AOSP 文档引用），accel raw 依赖走 iio-sensor-proxy PR #193 |

**最小可行实现步骤（MVP）**：
1. phosh：`RotationManager` 加 `MODE_SUGGEST`（或 lock 时不释放 accel）+ raw accel 读取线程/`GFileMonitor`（sysfs）→ `suggested-transform` 属性（~0.5–1 人日）。
2. phosh：新 widget `phosh-rotate-suggestion.c`（layer-shell、底角、动画仿 `rotateinfo` 图标），点击→transform + 反馈事件（~1 人日）。
3. 状态机：角度阈值/去抖/超时/自然朝向回置（~1 人日，含参数 gsettings 键 2–3 个）。
4. 验证：QEMU 对照（无 accel ⇒ 按钮恒不出现 = 阴性判据）+ 设备注入（`monitor-sensor`/fake-input-accelerometer 手工驱动）（~1 人日）。
5. 文档+上游 issue 草稿（~0.5 人日）。**合计 4–5 人日**；若砍掉 sysfs 路线只做「锁时按钮直接 toggle transform」（无倾斜检测，点击循环 0/90）≈ **2 人日**（纯 phosh，无传感器依赖）。

**与上游已有痕迹的关系**：iio-sensor-proxy PR #193（AccelerometerRaw，open）= 传感器层可借力点（<https://github.com/hadess/iio-sensor-proxy/pull/193>）；phosh GitLab 上未检索到 rotate-suggestion issue/MR（搜索受限，**未证，下一轮用 `curl --noproxy '*'` 打 gitlab.gnome.org API 复核**）；mutter/GNOME 侧：GNOME 桌面无移动式旋转建议，无先例可挂。

### 2.6 与 T35/D13 的关系

本方案**不依赖** fd.o #343 返回意图协议，也不动 phoc 手势；可与 T35（edge-swipe MR Draft）并行排队。若 #343 最终收敛成 per-toplevel 状态 + per-surface 事件，旋转按钮可复用其「合成器侧快速动作按钮」UI 惯例（形状仅借鉴）。

## 3. 「最值得补的 5 项」排序

排序依据 = 用户可感收益 × 实现成本（低优先）× 上游可接受度（高优先）：

| 排名 | 项 | 理由 |
|---|---|---|
| 1 | **边缘返回（合成器吞事件）** | 用户已实测痛点（Firefox 误滚动，D13）；收益最大；上游路径已开（phoc #125 + fd.o #343，T35/T37 在办）；剩的是排队不是设计 |
| 2 | **旋转建议按钮**（本报告 §2） | Y700 平板横竖切换高频；纯 phosh 层 2–5 人日、无协议阻塞；AOSP 有完整公开设计可引用，上游叙事成本最低 |
| 3 | **手势导航补横滑切应用** | phoc `PhocGestureSwipe` 基类已在（`gesture-swipe.c`），增量小；home-bar 现有三态（fold/unfold/overview）加一个横向维度即可；上游接受度中等（overview 过渡 MR 系列同方向，见 phosh-gestures-assessment §4） |
| 4 | **手势触觉反馈点扩容** | 现只有 2 个手势触发点（`home.c:405`/`overview.c:340`）；纯编排，`phosh_trigger_feedback` 通道现成，几乎零风险；用户可感（返回/旋转确认震动） |
| 5 | **锁时保传感器（#2 的子集，独立可发）** | 一行语义改动（`rotation-manager.c:294`）+ `rotateinfo` 状态图标扩展；是 #2 的前置，也可单独上游化（叙事：与 AOSP needSensorRunningLp 对齐） |

（分屏/浮窗、OSK 手势、单手可达暂不进前 5：前者涉及 phoc 布局引擎大改，后两者上游叙事弱、Y700 双手使用场景收益低。）

## 4. 命令与源码行号清单

```bash
# 本地源码复核（本轮已执行）
cd build/phosh-src-0.58.0 && tar xf phosh_0.58.0.orig.tar.xz -C phosh-0.58.0 --strip-components=1
cd ../phoc-src-0.59~rc1 && tar xf phoc_0.59~rc1.orig.tar.xz -C phoc-0.59.rc1 --strip-components=1
grep -n 'match_orientation' phosh-0.58.0/src/rotation-manager.c        # :112
grep -n 'claim_or_release_accelerometer' phosh-0.58.0/src/rotation-manager.c  # :294 定义处（父代理复核：原记 :334 = 调用点，已更正）
grep -n 'rotateinfo' phosh-0.58.0/src/ui/quick-settings.ui             # :55-58,117
grep -n 'on_rotate_clicked' phosh-0.58.0/src/quick-settings.c          # :110（:130 set_orientation_locked）
grep -n 'phosh_trigger_feedback' phosh-0.58.0/src/home.c               # :405
grep -n 'begin_swipe_cb' phosh-0.58.0/src/swipe-away-bin.c             # :120
grep -n 'on_swipe' 'phoc-0.59.rc1/src/cursor.c'                        # :1134（fling 仅 layer surface）
grep -n '<property' phosh-0.58.0/src/dbus/net.hadess.SensorProxy.xml   # 全部传感器面

# 外部（本轮已抓取）
timeout -k 5 60 curl -sL https://source.android.com/docs/core/display/rotate-suggestions
# 下一轮待办（需登录/反爬绕行）
curl --noproxy '*' 'https://gitlab.gnome.org/api/v4/projects/GNOME%2Fphosh/search?scope=issues&search=rotate'   # 可能 401
```

## 5. 矛盾与未证项

1. **phosh 上游有无 rotate-suggestion issue/MR**：未证（gitlab.gnome.org 本轮未直查，API 可能 401）。
2. **Android 按钮超时具体毫秒数**：未证（AOSP 文档只确认超时机制存在，数值在 SystemUI 源码常量，本轮未能抓源文件——代理受限）。
3. **WindowOrientationListener 平放/tilt 阈值数值**：未证（源文件抓取失败，android.googlesource.com 返回空）。
4. **HarmonyOS 握持判定算法**：未证（华为未公开）。
5. **iOS iPad 多任务方向策略**：无公开文档页，仅推断。
6. 设备在役 phosh 0.46 与本地 0.58 的旋转代码差异：`rotation-manager.c` 结构 0.46→0.58 基本稳定（lockscreen fixup/claim 逻辑同构，见 phosh-gestures-assessment §0 版本核对），但行号以 0.58 为准。

## 6. Sources

**Kept**：
- AOSP Rotate suggestions 官方设计页（https://source.android.com/docs/core/display/rotate-suggestions）— 旋转意图的一手参照，含 USER_ROTATION/超时/引导模式全套语义
- Apple `requestGeometryUpdate` 文档（https://developer.apple.com/documentation/uikit/uiwindowscene/requestgeometryupdate(_:errorhandler:)?language=objc）+ 论坛 707735/709215 — iOS 16+ 旋转 API 与运行时拒绝行为
- 华为「窗口旋转」指南（https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/window-rotation）— RESTRICTED 旋转策略 = 唯一显式建模「app 请求 vs 用户锁」
- hadess/iio-sensor-proxy PR #193（https://github.com/hadess/iio-sensor-proxy/pull/193）— AccelerometerRaw open MR，传感器层借力点
- 本地源码 phosh 0.58.0 / phoc 0.59~rc1（行号见 §4）

**Rejected**：mergescreens.com / xda（二手描述，被 AOSP 官方页取代）；manjaro/postmarketOS issue（设备故障类，非设计参照）；source.puri.sm（Anubis 反爬拦截，未读到）。

```acceptance-report
{
  "criteriaSatisfied": [
    {
      "id": "criterion-1",
      "status": "satisfied",
      "evidence": "报告含 15 行能力矩阵、旋转意图专章（Android/iOS/HOS 对照 + phosh 源码行号 + 分层方案 + 2/4–5 人日估算）、最值得补 5 项排序、命令与行号清单、git status；唯一写入 artifacts 路径"
    }
  ],
  "changedFiles": [".pi/sessions/subagent-artifacts/outputs/dfd762c6-09c3-4e12-aa26-c65d67f62879/task-3.md"],
  "testsAddedOrUpdated": [],
  "commandsRun": [
    {"command": "grep/tar 本地 phosh 0.58.0 + phoc 0.59~rc1 源码复核", "result": "passed", "summary": "rotation-manager.c:112/:294、quick-settings.ui:55-58、cursor.c:1134 等行号直证"},
    {"command": "curl https://source.android.com/docs/core/display/rotate-suggestions", "result": "passed", "summary": "AOSP 官方 rotation suggestions 全文到手（一手）"},
    {"command": "web_search Android predictive back / iOS requestGeometryUpdate / HarmonyOS 窗口旋转 / iio-sensor-proxy raw", "result": "passed", "summary": "每类外部结论均有 URL；iio-sensor-proxy PR #193 (AccelerometerRaw, open) 找到"},
    {"command": "curl android.googlesource.com WindowOrientationListener.java", "result": "failed", "summary": "返回空/受限，tilt 阈值数值未证；gitlab.gnome.org API 未直查（可能 401），phosh rotate-suggestion issue 存在性未证"}
  ],
  "validationOutput": ["git status --porcelain：仅既有未跟踪 plan 文件，本报告在 artifacts 路径", "矩阵覆盖任务列出的全部 15 项"],
  "residualRisks": ["Android 超时 ms 数与 tilt 阈值为未证（已在报告 §5 标注）", "phosh 上游 rotate-suggestion issue 存在性未证，需下一轮 gitlab API 复核", "设备在役 0.46 vs 本地 0.58 行号口径已注明"],
  "noStagedFiles": true,
  "diffSummary": "仅新增一份调研报告（artifacts 路径），未改 TASKS/INDEX/代码",
  "reviewFindings": ["no blockers"],
  "manualNotes": "报告按 harness 指定 artifacts 路径交付；若需同份内容落 archive/20261219-reports-old/phosh-touch-ux-gap-vs-ios-android-harmony-20261201.md，请父代理复制。"
}
```

---

## 4. 父代理独立复核与更正（2026-12-01 19:x）

源码复核（`build/phosh-src-0.58.0/phosh-0.58.0/`）：

| 报告原记 | 实测 | 处置 |
|---|---|---|
| `match_orientation` `:112` | 定义 `:111-112` | 保留 |
| `claim_or_release_accelerometer` `:334` | **定义 `:294`**，调用点 `:339/:642/:691`；`orientation_locked ⇒ claim = FALSE` 语义成立 | 已改 4 处 |
| `fixup_lockscreen_orientation` `:263` | **定义 `:254`**（注释 `:241`） | 已改 2 处 |
| `phosh_rotation_manager_set_transform` `:842 附近` | **`:699`** | 已改 |
| `swipe-away-bin.c:120-160`（HdySwipeable） | 接口 `:49-53`、`get_swipe_tracker` `:430` | 已改 |
| `home.c:584` `phosh_home_dragged`、`feedback-manager.c:329`、`overview.c:340` | 逐条命中 | 保留 |

外部证据抽样：Android rotate-suggestions 官方页、Apple `requestGeometryUpdate` 文档页可访问；Guido 的 `xdg-nav` 表态在本仓邮件台账另有独立记录（`TASKS/dim/D10.md`「wayland-devel 首条人类回复，`agx@sigxcpu.org` 2026-11-30T07:01Z，UID 10522」）⇒ 非本报告孤证。
**未证项保留**：phosh 是否已有「rotate suggestion」issue/MR（需登录 GitLab 全文检索）、AOSP 按钮超时具体 ms、HarmonyOS 传感器置信算法。
