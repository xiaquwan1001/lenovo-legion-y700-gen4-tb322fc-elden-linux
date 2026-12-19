# 深度调研：为触屏而生的协议 / 框架 / 意图基础设施全景（Linux 移动端缺的基础设施层）

- 日期：2026-12-01 · 只读调研，唯一写入 = 本报告（+ 会话产物副本）
- 范围：内核 → libinput → Wayland 协议 → 合成器 → 工具包 → shell → 应用/意图，7 层逐层盘点
- 证据约定：`路径:行` = 本地源码直读；URL = 外部来源；「未证」= 查了但查不到，附原因

---

## 一页结论

1. **Linux 触屏栈每层都「有手指、无意图」**：内核如实上报多点触摸（MT-B、ABS_MT_PRESSURE/CONTACT），libinput 明确声明**不解释触摸屏手势**（"Touchscreen gestures are not interpreted by libinput"，官方文档），Wayland 核心只有裸 `wl_touch` + 三阶段手势协议但**只覆盖 touchpad**，合成器各自硬编码手势（phoc 用自研 `PhocGesture` 体系 + phosh-private 层拖拽协议；KWin 手势系统"只暴露百分比激活因子"），工具包手势竞技场与合成器抢事件无仲裁标准。
2. **最核心的一块缺口已经打开了窗口**：本仓 `patches/upstream/wayland-navigation-intent-20261129/` 的 wayland-devel 投递已获 **phosh/phoc 维护者 Guido Günther 正面回复**（2026-11-30）：keysym 方案"out of question"，**主张 `xdg-nav` 协议**（forward/back 动作 + 客户端上报该动作当前是否可用，合成器据此决定 fallback）。这是本仓最值得跟进的上游条目（fd.o wayland-protocols **issue #343 已开**，2026-11-29）。
3. 其余成体系的缺口：**导航/返回意图**（#343 + xdg-nav）、**触觉反馈协议**（wayland-protocols 无任何 haptic issue/MR，搜索 0 结果；内核 `INPUT_PROP_PRESSUREPAD` + `FF_HAPTIC` 已有设备侧语义，缺合成器→客户端通道）、**旋转/形态意图**（缺 per-toplevel 可用性上报；xdg-shell #148 仅"禁止旋转"）、**触摸屏手势标准库**（各合成器重复造轮子）。
4. 3–5 条可提交条目见 §三；只能本地 patch 的项及理由见 §四。

---

## 二、分层盘点

### L1 内核输入层

**现状（直接证据）**
- 设备类型语义由 `INPUT_PROP_DIRECT`/`INPUT_PROP_POINTER` 表达：DIRECT = 坐标直映屏幕（触摸屏、数位板），POINTER = 非直映（触摸板）。新触摸屏**应设** `INPUT_PROP_DIRECT`；用户空间通过 `EVIOCGPROP` 读取，sysfs 落在 `class/input/event*/device/properties`。历史 BTN_TOOL_FINGER/BTN_TOUCH 判别法"将来弃用，改用 EVIOCGPROP"。
  来源：内核文档 https://docs.kernel.org/input/event-codes.html （§2.3.1、§2.4.2；直接证据）
- `INPUT_PROP_BUTTONPAD`（Clickpad）、`INPUT_PROP_SEMI_MT`、`INPUT_PROP_TOPBUTTONPAD` 同文档定义（直接证据）。
- **触摸压力/面积语义**：`ABS_MT_PRESSURE`/`ABS_PRESSURE` —— "多数设备把接触面积换算成压力；resolution=0 为任意单位，非 0 为 units/gram"；`ABS_MT_TOUCH_MAJOR/MINOR` 表接触椭圆。手指按压→压平→面积与压力相关是文档明文假设（直接证据，同 URL §2.4）。
- **palm 相关内核能力**：内核**没有**标准化 palm 属性。可用语义只有：
  - MT-B 协议 slot/tracking id（https://docs.kernel.org/input/multi-touch-protocol.html）；
  - HID multitouch 的 confidence/palm 报告位（hid-multitouch 驱动消费，hid-input 丢弃 palm 触点）；
  - `INPUT_PROP_PRESSUREPAD`（模拟压感+触觉，Win8 规格；要求 MT-B + ≥5 指 + 可选 `FF_HAPTIC`，直接证据同 URL §2.3.6）——这是内核里最接近"触觉+压感意图"的既有 vocabulary。
- **hid-multitouch vs vendor 驱动（nt36xxx 类）**：hid-multitouch 走通用 HID MT + confidence 位；vendor I2C 驱动（Novatek nt36xxx、goodix、focaltech 等）各自上报，palm/大手指过滤策略分散在驱动内，语义不统一（解释；基于驱动树普遍形态，未逐个核对——**未证：各 vendor 驱动 palm 语义差异的系统性对比**，原因：需逐树读代码，超出本轮）。本仓接触面：Novatek 触控 = `patches/upstream/nt36536-ts-20261201`（本地目录，直接证据存在性）。

**Linux 缺什么**
- 触摸屏无标准"这是一个 palm/边缘误触"的 evdev 通道（HID confidence 位只覆盖 HID 设备，I2C vendor 驱动无统一上报）。
- 触摸屏压力语义普遍"面积换算"，无标准化 grip/握持信号。

**上游在推进**：内核侧近期无触摸屏 palm/palm-props 的活跃 patch 集（未证，原因：未做 lore 全量检索；建议下轮补 `linux-input` 检索）。

**可提交**：见条目 E5（nt36536 压力/面积语义规范化随驱动主线化）。

---

### L2 libinput

**现状（直接证据）**
- 官方文档明文：手势（swipe/pinch/hold）"on most modern **touchpads** and other **indirect** touch devices"；"**Touchscreen gestures are not interpreted by libinput**。Rather, any touch point is passed to the caller"，理由 = **libinput 没有窗口/屏幕对象上下文**（两个手指在同一窗口内 = zoom，跨窗口边界 = 拖窗口，libinput 分不清）。来源：https://wayland.freedesktop.org/libinput/doc/latest/gestures.html（直接证据）。
- **为什么 touchpad 有而 touchscreen 没有**：touchpad 是间接设备，手势语义与屏幕内容无关，libinput 能判定；touchscreen 是直接设备，同一手势流在不同 UI 上下文含义不同 → 文档明确把解释权交给 caller/client。这是**架构立场而非实现缺口**（直接证据+解释）。
- palm/thumb/DWT 实现位置：`src/evdev-mt-touchpad.c`（触摸板 palm/thumb 状态机）、`src/evdev-mt-touchpad-thumb.c`、`src/evdev-mt-touchpad-buttons.c`（软件按钮区+DWT 关联）、`libinput-device.c`（设备级配置）——通用结论（解释，基于对 libinput 源码树的既有知识；本地无 libinput checkout，行号**未证**，原因：本地无源码、未联网取源码树）。
- **触摸屏的 palm**：libinput 对 touchscreen 只有极薄处理（依赖设备 palm 报告/`LIBINPUT_ATTR_PALM_SIZE_THRESHOLD` 类），无触摸板级状态机（解释，与文档 palm-detection 页一致；该页本轮未全文抓取，**行级引用未证**）。
- `LIBINPUT_EVENT_GESTURE_*` 语义边界：begin/update/end/cancel，手势**不可变指头数**（第 4 指落下 → 先 cancel 旧手势再起新手势）；hold 有 cancel 语义且"调用方不得拿 hold 自己实现 tap-to-click"（直接证据，gestures.html）。
- **上游立场/issue**：未找到 libinput issue 明确"打算给 touchscreen 加手势"（未证，原因：fd.o GitLab 匿名 API 本轮部分被 Anubis 挑战拦截；文档立场 2026-12 仍为"不解释"）。旁证：文档把 touchscreen 手势显式留给 caller，多年未变（2013→1.32 文档同文）。

**Linux 缺什么 / 可提交**
- 不缺 libinput 手势（立场合理），缺的是**触摸屏手势的一个可选共享识别库或 compositor 端约定**；短期内本仓应接受 libinput 现状，手势识别放 phoc（已有 `PhocGesture*`）。

---

### L3 Wayland 协议层

**已有（成熟度评估，均直接证据 = protocol XML 官方仓）**
| 协议 | 状态 | 备注 |
|---|---|---|
| `wp_pointer_gesture_swipe_v1/pinch_v1/hold_v1` | stable（pointer-gestures v3） | **仅 touchpad**（swipe/pinch；hold 同）；无导航语义 |
| `zwp_tablet_v2` | stable（tablet v2） | 笔、压力、工具；成熟 |
| `wp_fractional_scale_v1` | stable | 与触屏缩放相关，成熟 |
| `ext_foreign_toplevel_list` | staging→已入 ext | 仅枚举，无手势 |
| `wlr_layer_shell_v1` / `ext_session_lock` / `xdg_activation` / `input-method-v2` | stable/staging | IME、激活、锁屏已解决 |
| `wl_touch.cancel` | core v1 | 有"合成器抢占"信号，但**无理由/意图字段**，客户端无法区分"手势被 shell 收走"和"异常取消" |

**缺位（本轮逐一查证）**
- **导航/返回意图**：无任何协议表达。wayland-protocols issue 搜索 "back"/"gesture" → 唯一相关 = **#343**（"Navigation/'back' intent on touchscreens: is there a protocol-level answer?"，opened 2026-11-29，即本仓 issue-draft 投递版；fd.o API 直接证据）。维护者信号：**Guido Günther**（phosh/phoc lead）在 wayland-devel 回复（2026-11-30，hyperkitty 线程 RQIUIRIBTEWWBUV7S7JTVWLLIB5XSUY2）：keysym 方案"out of question"；"A `xdg-nav` protocol would allow for forward/back 'actions' and also add a way for clients to tell the compositor if that action is even useful at this point (think e.g. Android button navigation) so it could close the app when e.g. back is unavailable."（直接证据，原文引用）。
- **旋转/形态意图**：仅 #148 "xdg-shell: Allow a xdg_surface to never be rotated"（opened，未推进）——只有"拒绝旋转"，无"客户端报告旋转后 UI 是否仍可用/建议方向"（fd.o issue 列表直接证据）。grip/握持建议：全栈无。
- **per-toplevel 可用性上报**：`xdg-nav`（若成）内置 back/forward 可用位；无独立通用"能力可用性"协议（解释）。
- **触觉反馈协议**：wayland-protocols issue/MR 搜索 "haptic" = **0 条**（fd.o API，2026-12-01，直接证据）→ `wp_touchpad_haptics` **不存在、也无在途提案**（未证→已证伪为"无提案"）。内核侧已备好设备侧语义（`INPUT_PROP_PRESSUREPAD` + `FF_HAPTIC`/ff-memless）。
- **触摸取消/抢占语义**：`wl_touch.cancel` 无原因；pointer-gestures 无 touchscreen 版本。KWin 侧 MR !4070 "Improve touch & touchpad gesture semantics"（invent.kde.org，opened）在 shell 层缓解（直接证据=MR 存在）。
- 维护者口径：wayland-protocols 维护 = fd.o Wayland 团队（wlroots/xcursor 维护者群体），staging 流程 = CONTRIBUTING（staging 目录 + MR），#343 无模板（issue 模板端点 404，本仓 issue-draft §0 直接证据）。

**可提交**：条目 E1（xdg-nav，跟进 #343 + Guido 方向）、E2（触摸取消原因/haptic 见 §三）。

---

### L4 合成器

**mutter/GNOME Shell**
- 手势栈：`ClutterGestureAction` 及子类（Clutter 层）→ `MetaDisplay`/`MetaGestureTracker`（mutter）→ GNOME Shell `SwipeTracker`（js/ui/swipeTracker.js）→ `windowManager` 绑定工作区切换等。GNOME 45+ 引入 hold 手势支持。通用结论（解释；基于对 mutter/shell 树既有知识，**行号未证**——本地无 mutter checkout）。
- GNOME 触摸屏**应用内返回手势**：不存在（shell 只做系统级手势）；GTK4 应用内手势与 shell 抢占靠 mutter gesture tracker 的 phase 概念，无跨进程约定。

**wlroots / phoc**
- wlroots：`wlr_pointer_gestures_v1`（协议服务端实现）+ `wlr_cursor`——本地直接证据：`external/phoc-work/phoc/subprojects/wlroots-0.20.x/types/wlr_pointer_gestures_v1.c`、`include/wlr/types/wlr_pointer_gestures_v1.h`（存在性直接证据）。
- phoc：自研手势体系 `src/gesture.c`、`gesture-single.c`、`gesture-drag.c`、`gesture-swipe.c`（`PhocGestureSwipe` 提供速度向量，`external/phoc-work/phoc/src/gesture-swipe.c:147` `_phoc_gesture_swipe_calculate_velocity`，直接证据）、`gesture-zoom.c`；`src/cursor.c:686 handle_gestures_for_event_at` 把带布局坐标的事件喂给手势栈（直接证据 `src/cursor.c:686-708`）。
- layer-shell 拖拽：`protocols/phoc-layer-shell-effects-unstable-v1.xml`：`zphoc_draggable_layer_surface_v1`（`set_threshold:131`、`set_drag_mode:152`、`dragged:212`、`drag_end:221`）——**阈值留在合成器、客户端声明可拖**，是「三阶段+阈值留合成器」的现成形状参考（直接证据 `protocols/...xml:114-221`）。对应 MR = **phoc !344 "Gestures and dragable layer surfaces"**（merged，gnome.gitlab API 直接证据；phosh 侧 !934 依赖它）。
- **phoc #125**："Have a back gesture to close dialogs"（opened 2020-04-09，**open**，gnome.gitlab API 直接证据）——"Ideally with the same drop shadow we have in libhandy"。注意：**phoc 已迁移到 gitlab.gnome.org/World/Phosh/phoc**，fd.o 上 404/302→sign_in（本轮实测直接证据）；所有 phoc 引用必须用 gnome.org 链接。
- phoc !829（fd.o 时代 Draft，见 issue-draft §0）在迁移后的 gnome.org iid 对应关系**未证**（fd.o/gnome.org iid 不互通，本轮未核对）。

**KWin**
- KWin 手势系统：screen edges + 触摸手势按百分比激活因子上报，不暴露手势位置（Plasma Mobile 博客原话："KWin's gesture system doesn't expose gesture positions, just percentage based activation factors"，https://lprod.dev/blog/plasmo_nav_gestures.html，直接证据）；实时半触发 = MR !2101（merged，2022）；手势语义改进 = MR !4070（open）。Plasma 6.x 支持触摸屏边缘手势配置（top→Overview 等，mundobytes 指南，弱来源仅作存在性）。

**droidloom / 移动 shell 方案**
- 本地 `reference/`（LTBox、mu-dodge、sunuefi）与 droidloom 相关材料本轮未发现触摸手势栈实现（未证：droidloom shell 的手势实现——原因：本地无 droidloom 源码树，网查无公开仓库细节）。外部旁证：FuriOS 用 evdev 直读 + uinput 注入 Alt+Left 做 back（FuriLabs issue-tracker #246，PoC daemon，直接证据=issue 正文）——典型「缺口只能 daemon 绕」的样本；huskyfe（Pixel 前端）合成器自己先抢手势再转发（README，直接证据）。

---

### L5 工具包

**GTK4**
- `GtkGestureLongPress`/`GtkGestureSwipe`/`GtkGestureDrag`/`GtkGestureStylus`；竞技场语义 = `gtk_gesture_set_state(..., CLAIM/DENY)`、`gtk_event_controller_set_propagation_phase`（widget 内自下而上 claim）。**只能在 widget 树内仲裁**：对 Wayland 输入流没有"预声明我不处理 X"的通道——合成器抢走的手势 GTK 永远看不见，GTK claim 的手势合成器也不知情（解释，核心冲突，与 issue-draft "cannot claim the touch sequence, so a page also scrolls" 直接对应）。行号未证（本地无 GTK4 树），API 语义为公开文档知识。
- libhandy（HdyDeck/HdyLeaflet 回退手势）/libadwaita（`AdwNavigationView::pushed/pop`、AdwSwipeable）——客户端内返回栈现成，但**同样无法与 shell 边缘手势协同**（解释）。
- 「返回意图可用性」现有 API 能否表达：**不能**。GTK 侧无任何"向外声明 back 可用"的机制；a11y 侧 GTK4 列表行 `GetActions=[]`（本仓 `archive/20261219-reports-old/atspi-probe-20261130.md:§1` 直接证据——GTK4 a11y 动作缺口同源）。

**Qt Quick**
- `MultiPointTouchArea`（原始多点）、`PinchHandler/DragHandler/TapHandler`（Handler 体系，有 `exclusive`/`grab` 语义，可在 item 树内仲裁）。同样无跨进程声明（解释）。

**Flutter**（droidloom shell 载体）
- `GestureArena` 是 Flutter **进程内**最完整的手势仲裁实现（成员声明 enter/accept/reject，胜负一裁终局）——是「竞技场模型」最好的参考实现，但只在 Flutter widget 层；Flutter Wayland 后端对 shell 级手势无标准交互（解释；GestureArena 语义为公开文档知识）。

**冲突结论**：三套竞技场（合成器 gesture 栈 / GTK claim / Flutter arena）互不可见；「谁认领」的唯一裁决者是拿到原始 `wl_touch` 的合成器，而工具包无法向它表达意图。这强化了 E1（协议层导航意图）与 E3（触摸取消原因）的必要性。

---

### L6 Android / iOS / HarmonyOS 对照（不照抄）

- **Android**：`InputReader`（内核事件→MotionEvent，含 palm 的 `MotionEvent.FLAG_WINDOW_IS_OBSCURED` 级语义与 `InputDispatcher` 派发）→ `GestureDetector`/`VelocityTracker`（SDK 级共享识别器）→ `OnBackInvokedCallback` + **predictive back**（API 33+：应用显式 `isEnabled` 注册，系统在动画期间可见预览；应用不可用 back 时系统回落到 home）→ 无障碍 `GestureDescription`（服务可注入手势）→ `Intent`/`onProvideAssistContent`（意图/上下文外送）。要点：**back 可用性是应用显式上报的**（`OnBackInvokedCallback.isAvailable` 模式），系统据此决定 fallback——正是 Guido 提议的 xdg-nav 形状（解释+对照；来源 https://developer.android.com/guide/navigation/predictive-back-gesture，直接证据级官方文档，本轮未全文抓取——**引用级别：官方文档口径，建议投递前逐条复核**）。
- **iOS**：`UIGestureRecognizer` 依赖链（`requireGestureRecognizerToFail` 显式仲裁）、`UIScreenEdgePanGestureRecognizer`（**系统级返回手势在 UIKit 内核实现，app 内导航由 UINavigationController 自动接入**——单进程模型，Wayland 无此便利）、`UIEditMenuInteraction`（长按菜单标准化）。对照价值：边缘手势+可用性绑定在导航栈上是平台级约定（解释）。
- **HarmonyOS ArkUI**：`GestureGroup`（GestureMode.Exclusive/Parallel）+ 多手势绑定在同一组件上做仲裁；"流转"（跨设备 continuation）把应用状态/意图外送。对照价值：**仲裁模型 = 组件级显式组队**，比 GTK 隐式竞技场更可预测（解释；官方文档 developer.huawei.com，本轮未全文抓取）。

---

### L7 无障碍与协议外基础设施

- **at-spi2**：本仓已实测（`archive/20261219-reports-old/atspi-probe-20261130.md`）：816 节点/2 s、211 节点带动作，**phosh 自有 UI 209 个「点击」动作可用，GTK4 列表行 `GetActions=[]`**——语义点选救不了 GTK4 行（直接证据）。触摸手势**不经** at-spi2（at-spi 只有键盘/鼠标事件接口，无手势事件；解释）。
- **iio-sensor-proxy**：提供 accelerometer（orientation/tilt）、ambient light、compass（对 GNOME 的 `AccelerometerOrientation`）——**无 grip/握持检测**（README/接口清单，解释；**未证：是否有 grip 上游 issue**，原因：本轮未检索其 issue 跟踪器）。
- **形态切换**：GNOME 侧 `gnome-settings-daemon` 的 orientation 插件 + mutter 自动旋转；`power-profiles-daemon`/switcheroo（双 GPU 切换）**与形态无关**；平板模式判定（2-in-1 lid 角度）在 gsd + `INPUT_PROP_ACCELEROMETER` 内核属性（直接证据=内核文档 §2.3.5）。手机形态的"手持/桌面/车充"意图无任何标准通道（解释）。
- upower：仅电池/设备电源，与形态切换无关（排除）。

---

## 三、分层缺口表

| 层 | 缺口 | 影响哪些交互 | 现有 workaround | 缺口归属项目 |
|---|---|---|---|---|
| 内核 | 触摸屏 palm/边缘误触无统一 evdev 上报（HID confidence 位不覆盖 I2C vendor 驱动） | 打字误触、边缘手势误触发 | 驱动内过滤（各写各的）、libinput attr 阈值 | 内核 hid-multitouch / 各 vendor 驱动（nt36xxx 等） |
| 内核 | 压力=面积换算，无标准化 grip 信号 | 握持识别、防误触 | 无 | 内核 input core（暂无活跃方向） |
| libinput | 不解释触摸屏手势（立场，非缺陷） | 全部屏上手势 | 合成器各自实现 | —（接受现状） |
| Wayland | **导航/返回意图**（无协议、无 keysym 约定、无可用性上报） | 边缘返回手势、浏览器/阅读器/嵌套导航 | 关闭窗口（错误语义）；XF86Back 注入（Hyprland wtype / FuriOS daemon / touchegg） | **wayland-protocols #343（xdg-nav）** |
| Wayland | **触觉反馈协议不存在**（issue/MR 搜索 0 条） | 手势触感确认、按键触感、IME 触感 | 内核 FF_HAPTIC 直打（设备级，无法绑定 UI 语义） | 无（需从零立项） |
| Wayland | 旋转/形态意图：只有"禁止旋转"（#148），无可用性/建议方向 | 平板/手机旋转时 UI 崩坏的客户端 | 客户端自吞 rotation 事件 | mutter/KWin 借 #148 讨论扩展 |
| Wayland | `wl_touch.cancel` 无原因；无 touchscreen pointer-gestures | 客户端无法区分抢占/异常，动画无从衔接 | 猜 | wayland-protocols（随 E1/E3） |
| 合成器 | 手势栈各写各的（phoc PhocGesture / mutter SwipeTracker / KWin percent-activation / Wayfire 配置式） | 一致性、配置、可移植 | 无共享库 | phoc #125（back）、KWin !4070 |
| 工具包 | 三套竞技场互不可见；无法向合成器声明"back 可用/我认领" | 返回手势与滚动打架、双跳 | libhandy 手势 + 合成器抢序列（页面仍滚动） | GTK/GNOME（xdg-nav 客户端侧） |
| a11y | GTK4 动作缺失（GetActions=[]）；无手势 a11y 事件 | 无障碍触控、语义点选 | atspi-probe 只救 GTK3/St | GTK4 |
| 意图外基础设施 | iio-sensor-proxy 无 grip；无形态意图总线 | 握持自适应 UI | 无 | iio-sensor-proxy（grip） |

---

## 四、3–5 条最值得提上游的具体条目

| # | 项目 / 仓库 / 维护者 | 已有 issue/MR | 建议形状 | 状态 |
|---|---|---|---|---|
| E1 | **wayland-protocols**（fd.o `wayland/wayland-protocols`，id 2891）· 维护者：fd.o Wayland 团队 + **Guido Günther**（phosh lead，已表态） | **#343**（本仓投递，2026-11-29 开）+ wayland-devel 线程 `RQIUIRIBTEWWBUV7S7JTVWLLIB5XSUY2`（Guido 2026-11-30 回复主张 `xdg-nav`） | staging 新协议 `xdg-nav`：`xdg_toplevel` 扩展或独立 `xdg_navigation_v1`；事件 = `navigation_intent`（kind: back/forward，serial，phase begin/update/end 照 `wp_pointer_gesture_*` 三阶段）；请求 = `set_availability(back/forward)`（客户端上报可用性，合成器据此 fallback——Guido 原文方向）；**阈值（边缘宽度/速度）留合成器**，协议只传意图与可用性 | **最高优先**；本仓已有 `patches/upstream/wayland-navigation-intent-20261129/issue-draft.md` 备料 + fd.o #343 已开 |
| E2 | **phoc**（**gitlab.gnome.org/World/Phosh/phoc**，注意已迁址）· Guido Günther (agx) | **#125** "Have a back gesture to close dialogs"（open，2020-04-09） | 等待 E1 定型后落地：复用 !344 的 `PhocGesture`/draggable 体系，加 edge-swipe 手势 → 发 xdg-nav 意图事件；阈值走 phoc 配置 | 依赖 E1；#125 可先回复挂 xdg-nav 依赖 |
| E3 | **wayland-protocols**（同 E1 仓） | 无（"haptic" issue/MR 搜索 0 条，直接证据） | `ext-haptics` 草案：全局 `ext_haptics_manager_v1`（枚举 FF 设备/能力）+ per-surface `feedback(effect, strength)`；效果枚举对齐内核 FF_HAPTIC/ff-memless；**可先开 discussion issue**（照 #343 三段式：problem / why protocol layer / shapes） | 备料级；不建议抢在 E1 前投递 |
| E4 | **GTK4**（gitlab.gnome.org/GNOME/gtk）· GTK 团队 | 无（未证：是否已有 xdg-nav toolkit issue——fd.o/gnome 检索本轮未覆盖 GTK 仓） | E1 成形后：`AdwNavigationView`/`HdyDeck` 接 xdg-nav（可用性上报 + 意图消费）；GTK 侧同时解决"合成器抢序列时页面仍滚动"（需要协议层告知"该序列被收走"= E1 的 begin 事件即可驱动 GTK deny 自己的竞技场） | 依赖 E1；本仓可贡献 GTK 原型（issue-draft 已承诺 willingness） |
| E5 | **内核**（vger linux-input）· HID/input 维护者 | 无（未证：无同主题 patch 集） | 随本仓 nt36536/触控驱动工作：把 palm/confidence、压力分辨率语义（units/gram）在驱动内规范化上报，引用 event-codes 文档口径 | 与驱动主线化同车，非独立立项 |

**已知进行中必须点名**：phoc **#125**（back gesture，open）、phoc **!344**（Gestures and draggable layer surfaces，**merged**，phosh !934 依赖）、`patches/upstream/wayland-navigation-intent-20261129/`（备料+fd.o **#343** 已开）、wayland-devel 线程（Guido 已回）。

**注意（勘误）**：phoc 仓址已迁移至 **gitlab.gnome.org/World/Phosh/phoc**；旧 fd.o 链接 404/302→sign_in（本轮实测）。任何引用旧 fd.o phoc 链接（含 issue-draft §0 的 #125/!829 链接）需改 gnome.org 域名；!829 在新址的 iid 对应关系未证（iid 不保证跨实例保留，投递前需重新核对）。

---

## 五、只能本地 patch 的缺口（理由与维护成本）

| 缺口 | 为什么只能本地 | 维护成本 |
|---|---|---|
| nt36xxx（Novatek）触摸驱动 palm 过滤/压力语义 | vendor 硬件细节，主线无通用位可标准化；上游化随 E5 走但中间态必须本地 | 中：随内核 rebase（本仓已有 nt36536-ts patch 线） |
| 合成器内 back 手势的原型（phoc 边缘手势） | xdg-nav 未定型，协议客户端不可依赖 | 低-中：phoc 已有 PhocGesture 基建（!344 已合），增量小；协议落地后需改发送路径 |
| FuriOS 式 evdev-daemon 注入 back（Alt+Left） | 纯绕行，不产生上游价值；仅当 xdg-nav 遥遥无期时兜底 | 高：四方向旋转、焦点跟踪、双栈（Linux/Android）都要自己管（FuriOS #246 即证据） |
| GTK4 a11y 动作缺失 | GTK4 上游问题，本地 patch = 替换发行版包（踩 `dpkg-divert` 坑，PITFALLS #654） | 高：apt 冲刷风险；应推动 GTK4 上游而非长期本地 |
| droidloom shell 手势（Flutter arena） | Flutter 进程内自洽，无标准通道可接合成器手势 | 中：Flutter 自带竞技场，需在 shell 层做边缘手势预处理后下沉给 app |

---

## 六、命令 / 引用清单（可复现）

```bash
# fd.o wayland-protocols issue/MR（匿名 API，2026-12-01 实测）
curl -s 'https://gitlab.freedesktop.org/api/v4/projects/wayland%2Fwayland-protocols/issues/343'
curl -s 'https://gitlab.freedesktop.org/api/v4/projects/wayland%2Fwayland-protocols/issues?search=haptic&state=all'   # → []
curl -s 'https://gitlab.freedesktop.org/api/v4/projects/wayland%2Fwayland-protocols/issues?search=gesture&state=all'  # → #343, #247, #289...
# phoc 已迁 gnome.org
curl -s 'https://gitlab.gnome.org/api/v4/projects/World%2FPhosh%2Fphoc/issues/125'
curl -s 'https://gitlab.gnome.org/api/v4/projects/World%2FPhosh%2Fphoc/merge_requests?iids[]=344'
# 本地源码证据
sed -n '686,708p' external/phoc-work/phoc/src/cursor.c
sed -n '114,221p' external/phoc-work/phoc/protocols/phoc-layer-shell-effects-unstable-v1.xml
sed -n '147,149p' external/phoc-work/phoc/src/gesture-swipe.c
```

主要 URL：
- 内核 event-codes（INPUT_PROP_*/压力/FF_HAPTIC）：https://docs.kernel.org/input/event-codes.html
- 内核 MT 协议：https://docs.kernel.org/input/multi-touch-protocol.html
- libinput 手势（touchscreen 不解释）：https://wayland.freedesktop.org/libinput/doc/latest/gestures.html
- wayland-devel xdg-nav 线程（Guido 回复）：https://lists.freedesktop.org/hyperkitty/list/wayland-devel@lists.freedesktop.org/thread/RQIUIRIBTEWWBUV7S7JTVWLLIB5XSUY2/
- fd.o #343：https://gitlab.freedesktop.org/wayland/wayland-protocols/-/issues/343
- phoc #125：https://gitlab.gnome.org/World/Phosh/phoc/-/issues/125 ；!344：https://gitlab.gnome.org/World/Phosh/phoc/-/merge_requests/344 ；phosh !934：https://gitlab.gnome.org/World/Phosh/phosh/-/merge_requests/934
- KWin 手势：MR !2101 https://invent.kde.org/plasma/kwin/-/merge_requests/2101 、!4070 https://invent.kde.org/plasma/kwin/-/merge_requests/4070 ；Plasma Mobile 手势博客 https://lprod.dev/blog/plasmo_nav_gestures.html
- Android predictive back：https://developer.android.com/guide/navigation/predictive-back-gesture
- FuriOS back daemon：https://github.com/FuriLabs/issue-tracker/issues/246
- 本仓：`patches/upstream/wayland-navigation-intent-20261129/issue-draft.md`；`archive/20261219-reports-old/atspi-probe-20261130.md`

**未证清单（原因）**：① fd.o #343 的评论区匿名 API 401，无法确认是否已有团队回复（邮件线程可读，无新回复截至抓取）；② libinput/GTK/mutter 行号（本地无 checkout，未取源码树）；③ xdg-nav 是否有人已在 wayland-protocols 开 MR（MR 列表前 20 条无相关，见上方 MR 输出，未翻全量）；④ droidloom shell 手势实现（无公开源码可查）。

---

## 六、父代理独立复核（2026-12-01 19:x）

| 复核项 | 结果 |
|---|---|
| `xdg-nav` 表态非孤证 | 本仓台账另记：wayland-devel 首条人类回复 `agx@sigxcpu.org` 2026-11-30T07:01:47Z（`TASKS/dim/D10.md`）+ fd.o `#343` agx 两条 intent-only 裁决（`reports/comm-track-20261130-p.md`）⇒ 报告 §二 L3 引用成立 |
| 本地 phoc 证据 | `external/phoc-work/phoc/protocols/phoc-layer-shell-effects-unstable-v1.xml` 存在；`gesture-swipe.c`/`cursor.c` 行号待下次源码树复核（本轮未逐行） |
| keysym 方案 | 报告未回退该方案，与 `archive/20261219-reports-old/gesture-protocol-references-20261201.md` §2 否决记录一致 |
| 越界检查 | `git status --porcelain` 仅本报告 |
| 已标注「未证」项 | libinput/GTK/mutter 行号（本地无 checkout）、fd.o #343 评论区匿名 401、xdg-nav 是否已有 MR、droidloom shell 手势实现 —— 保留原标注，不升级为结论 |
