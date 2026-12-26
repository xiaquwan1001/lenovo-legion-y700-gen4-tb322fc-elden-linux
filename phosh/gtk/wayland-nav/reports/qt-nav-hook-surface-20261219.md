# Qt 侧 wp_navigation_intent_v1 挂点实证（2026-12-19，本地，未外发）

- 目的：回答 agx 2026-12-03 要的「toolkit 维护者会在哪挂」中的 Qt 一半（`reports/wayland-343-reconcile-toolkit-plan-20261219.md` §3）。
- 本机源码（本轮由 `bg-mxtuejr9-bf53` 拉到）：`~/src/qt/qtbase`（branch 6.10，HEAD `509d587f`，410M）、
  `~/src/qt/qtwayland`（branch 6.10，HEAD `1c64bda`，6.7M）。
- **关键事实（与预期不同）**：Qt 6.10 的 Wayland **客户端**平台插件在 `qtbase/src/plugins/platforms/wayland/`（不是 qtwayland 仓库；qtwayland 仓现在只有 compositor/测试/示例侧内容，`src/client` 只有 `CMakeLists.txt`/`configure.cmake`）。
- 本章行号 = 本地源码实测锚点；未改任何 Qt 文件。

## 1. 既有机制（行号锚点）

| 层 | 文件:行 | 事实 |
|---|---|---|
| global 绑定 | `qtbase/src/plugins/platforms/wayland/qwaylanddisplay.cpp:632` `QWaylandDisplay::registry_global(...)`；同型分支 `wp_fractional_scale_manager_v1` 在 :770–774，`wp_viewporter` :775–779，`wp_cursor_shape_manager_v1` :780–784；末尾 :810 把每个 global 追加到 `mRegistryGlobals` 并回调监听者 | 新协议只需加一个 `else if (interface == QLatin1String(QtWayland::wp_navigation_intent_manager_v1::interface()->name))` 分支 + `mGlobals` 里存一个 `WithDestructor<...>` 指针（`QWaylandDisplay` globals 结构在 `qwaylanddisplay_p.h`） |
| per-surface 对象 | `qwaylandwindow.cpp:220` `QWaylandWindow::initializeWlSurface()`：先建 `QWaylandSurface`（:226），:237–241 若 `fractionalScaleManager()` 则 `new QWaylandFractionalScale(manager->get_fractional_scale(mSurface->object()))` 并 connect | `wp_navigation_intent_v1` 形状同此：`get_navigation_intent(mSurface->object())` + connect/监听 |
| 销毁 | `qwaylandwindow.cpp:320` `QWaylandWindow::reset()`：`mFractionalScale.reset()`、`mViewport.reset()`、`mColorManagementSurface.reset()` 同块 | add-on 指针在这里 reset |
| 公开原生接口（不改 Qt 也能拿到） | `qtbase/src/gui/kernel/qplatformwindow_p.h:122` `struct Q_GUI_EXPORT QWaylandWindow : public QObject`（`QT_DECLARE_NATIVE_INTERFACE(QWaylandWindow, 1, QWindow)`），`:129` `virtual wl_surface *surface() const = 0`，signals `surfaceCreated()` / `surfaceDestroyed()`；`qwaylandnativeinterface.cpp:128–141` `nativeResourceForWindow("display"/"surface")`；`QWaylandNativeInterface::display()` 在 `qwaylandnativeinterface.cpp:73` | toy Qt client 可 get `QNativeInterface::QWaylandApplication::display()`（`qwaylandnativeinterface_p.h:57`）拿 `wl_display`、get `QNativeInterface::QWaylandWindow::surface()` 拿 `wl_surface`，与 GTK toy 同法，**无需改 Qt** |
| 触摸取消 | `qwaylandinputdevice.cpp:1464` `Touch::touch_cancel()` → `QWindowSystemInterface::handleTouchCancelEvent(nullptr, ...)` | 现有 `wl_touch.cancel` 消费面（合成器认领触摸流后客户端看到的就是这个 cancel；本协议补的是 cancel 之后没有的「去哪」） |
| 事件注入面 | `qwaylandinputdevice.cpp` 多处 `QWindowSystemInterface::handle*Event`（鼠标 :1179、键盘 :1312、触摸 :1558）；`qtbase/src/gui/kernel/qwindowsysteminterface.h:70,146` 有 handleKeyEvent/handleExposeEvent 等 | 若 Qt 选择「事件」形式，可用 `QWindowSystemInterface` 投自定义/键事件；若选「信号」形式则 `QWindow` 或 `QPlatformWindow` 虚函数 |
| 导航栈消费方 | 本地未克隆 qtdeclarative；已知 Qt Quick Controls `StackView`（push/pop 栈）、QtWebEngine（back/forward 历史）、Qt Android/TV 的返回键（Quackdoc 12-18 用例） | 本地结论标「待源码核实」，下轮可补 `qtdeclarative` 克隆 |
| Qt 侧现状（back 语义） | 本地 `qtbase` 全树未发现名 `back`/`forward` 的 Wayland 导航意图协议消费；Qt 的 `Qt::Key_Back`/Android 返回键是另一套（未逐行取证） | 需要问 Qt 维护者：他们更倾向在哪一层接（`QWindow` signal / `QPlatformWindow` 虚函数 / `QWindowSystemInterface` 事件） |

## 2. 三个可选挂法（Qt 版）

| 选项 | 位置 | 优点 | 代价 |
|---|---|---|---|
| A. `QWindow` 事件 | `QWindowSystemInterface::handle...` + 新 `QEvent::Type` | 与 Qt 输入事件体系一致、`event()`/事件过滤器可用 | 需新增 public QEvent type（Qt 对 ABI/事件类型有约束）；availability 仍需另找 API |
| **B. `QWindow`/`QPlatformWindow` 信号 + API** | `QWaylandWindow` 发 signal；公开面 `QWindow` 上 `navigationIntent(direction)` 信号 + `setNavigationAvailability(direction, available)`（或 `QPlatformWindow` 虚函数，Wayland 插件实现） | 与 `QNativeInterface::QWaylandWindow::surfaceCreated()` 风格一致；双向消息都有落点；不污染 `QEvent` | 需要 Qt 维护者同意 public API 形状 |
| C. 只做平台插件私有 + Qt Quick/WebEngine 各自接 | 只改 `QWaylandWindow`/`qtwayland` 内部，不暴露给所有 `QWindow` | 侵入小 | 每个 app 重造；与工具包「通用原语」目标不符 |

**本地倾向**：**B**（与 GTK 侧倾向 B 对称：对象挂 `wl_surface`/`QWindow`，状态由上层决定）。但最终由 Qt 维护者定。

## 3. Toy Qt client 的做法（下一步可做，无需改 Qt）

- 用 Qt 6 公共原生接口：`window->nativeInterface<QNativeInterface::QWaylandWindow>()->surface()` 取 `wl_surface`，
  `QGuiApplication::nativeInterface<QNativeInterface::QWaylandApplication>()->display()` 取 `wl_display`；
- 自己加 registry listener 绑定 `wp_navigation_intent_manager_v1`，窗口 `surfaceCreated()` 时建对象、`surfaceDestroyed()` 时销毁；
- 两页 `QWindow`（或 `QQuickView` + `StackView`），切页发 `set_availability`，收到 `intent` 改页并 `qDebug`；
- 验证判据同 GTK toy：在无该协议的合成器上能起来且不崩溃（输出 manager absent）；接 phoc 原型后能看到 manager present + bound + intent 往返。

## 4. 下一步（Qt 侧）

1. 写 toy Qt client（用 `QNativeInterface` 公共接口，不改 Qt），与 GTK toy 并列作为 2C；
2. 补 `qtdeclarative`/`qtwebengine` 的消费方核实（可选，非阻塞）；
3. 外发问询草稿（写文件、**不发**，等用户批，落点/形式见 `reports/gtk-qt-outreach-targets-20261219.md`）。
