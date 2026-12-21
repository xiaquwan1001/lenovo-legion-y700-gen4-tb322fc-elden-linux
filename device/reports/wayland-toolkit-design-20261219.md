# Wayland 协议 / GTK / Qt 进一步设计路线与任务分拣（2026-12-19，r141 lane B）

- 性质：只读分析 + 只写本地文件。**零外发**（未评论 issue/MR、未发信、未开 MR、未 push、未 fork）、**零设备动作**；
  外发相关只做只读 HTTP GET（2026-12-19 20:1x CST，GitLab 匿名/PAT GET、Qt Jira 匿名 GET）。
- 承接（不复述其结论，只在其上推进）：`reports/wayland-343-reconcile-toolkit-plan-20261219.md`（口径收口 + 三选一）、
  `reports/wayland-343-draft-mr-prep-20261219.md`（Draft MR 备料包 9 文件）、`reports/gtk-nav-hook-surface-20261219.md`、
  `reports/qt-nav-hook-surface-20261219.md`、`reports/gtk-qt-outreach-targets-20261219.md`、
  `reports/gtk-nav-gdk-patch-20261219.md`、`reports/round-134-summary-20261219.md`。
- 证据目录：`out/wayland-toolkit-design-20261219/`（只读 GET 原始 JSON 与本地检查输出）。
- 写面（仅）：本报告 + 上述 out 目录（+ 子代理产物路径副本）。未改 `TASKS/**`、`INDEX.md`、`patches/**` 与任何源码树。

---

## §0 一页结论表

| 面 | 现态（2026-12-19 现查） | 进一步设计 / 下一步 | 归属 |
|---|---|---|---|
| **wayland-protocols #343**（navigation intent） | 在轨；issue `opened`，`user_notes_count=20`（`/notes` 21 条含 1 system），末条 Quackdoc `2026-12-18T21:00:47.587Z`；规范稿 `xdg-nav-v2.xml` sha256 `be305b06…80ef60b`，scanner 五模式 10/10 rc=0；**描述仍写 per-toplevel**；Draft MR 备料包 9 文件未发 | 外发两步（改描述 + Path A `experimental/xx_` Draft MR）已在本地备好，等用户批；**真正缺口 = v2 协议还没有任何服务端实现**（现有 phoc 原型仍是旧 `xdg_nav_v1`） | 协议稿本地完成；外发 = 用户决策（B1/B2） |
| **相邻协议/设计** | 在轨：`!229` wm-gestures（opened，非 draft，49 notes）、`!526` ext_input_trigger（opened，2 notes）、`!28` ext-layer-shell（Draft，230 notes）、`!552` xdg-overlay-surface（Draft，33 notes）、input-method 实验系列（`!407` 已合、`!517`/`!521`/`!540` opened）。**仅为想法/缺口**：触摸屏手势进度/实时反馈、`wl_touch.cancel` 原因、触觉协议（搜索 0 issue/0 MR） | 不并入 #343（协议刻意不含手势/phase/进度）；记录为后续独立议题，等 #343 有结果再议；IME popup 缺的是 phoc 实现（#77 open）不是新协议 | agent 可记档；是否立项 = 用户决策（B9） |
| **GTK 侧** | 本地 fork `~/src/gtk10010`（toplevel；GTK 4.25.2，HEAD `856140ec`，分支 `rebase10010`＝guidog `origin/mr10010` + 本地测试提交）；选项 B 补丁 10 文件 +347 行已编过（1673/1673、`nm -D` 三符号）；toy GTK 已编 + headless 冒烟。**未与任何合成器真往返** | 补丁与 `GdkCustomSurface`（gtk!10010，Draft，CI failed 2026-12-18）正交：不必等它，也不该叠在它分支上；需 v2 合成器 + 用 GDK 新 API 的客户端（现有 toy 自己建协议对象，与补丁的 GDK 对象冲突：`navigation_intent_exists`） | agent 可做（A1/A3/A4/A5）；是否投 GTK = 用户决策（B3/B4） |
| **Qt 侧** | 本地源码在：`~/src/qt/qtbase`（6.10，HEAD `509d587f`，410M）、`~/src/qt/qtwayland`（6.10，HEAD `1c64bda`，6.7M）；Wayland 客户端插件在 **qtbase** `src/plugins/platforms/wayland/`；挂点行号已证（r134）；**toy Qt 未做**；本机无 Qt 开发头/`pkg-config Qt6Core`（运行时 `qt6-wayland 6.10.2` 有） | 可写 toy Qt 客户端（2C 名额）；设计倾向 `QWindow` signal + setter（选项 B），但公开 API 形状待 Qt 维护者定；`QNativeInterface::Private::QWaylandWindow`/`QPlatformNativeInterface` 是私有头 → 需 `qt6-base-private-dev` | agent 可做（A2，依赖装 dev 包 = C2）；外发 = 用户决策 + 需 Qt 账号（C1） |

**一句话推荐**：先做「v2 phoc 服务端原型 + 现有 GTK toy 真往返」（A1，零用户介入、补上 1S 空白）→ 再做 Qt toy（A2，凑 2C+1S）→
最后做 GTK 新 API 客户端往返 + 补丁上游化整理（A3/A4），再把外发包交用户批（B1–B4）。

---

## §1 Wayland 协议层盘点（在轨 vs 仅为想法）

### 1.1 #343 本体现查（只读）

- 读法：`GET /api/v4/projects/wayland%2Fwayland-protocols/issues/343`（匿名 200）与 `/notes?per_page=100&sort=desc`（PAT 200；
  原始数据 `out/wayland-toolkit-design-20261219/{issue343…}`，本次把 notes 存为 `issue343-notes.json`）。
- 读数：`state=opened`、`user_notes_count=20`、`updated_at=2026-12-18T21:00:47.603Z`；`/notes` 共 21 条（含 1 条 system
  「changed the description」）。最新三条：Quackdoc `2026-12-18T21:00:47.587Z`、xuqianhui `2026-12-09T13:18:47Z`、agx `2026-12-09T09:08:34Z`。
  ⇒ 与 r134 读数**完全一致，无新发言**。
- 描述现文仍是 3 段，第 2 段仍写 **per-toplevel**（"delivered to the toplevel that owns the input, plus per-toplevel availability"）；
  本地裁定（r134 reconcile I1）与 XML 都是 **per-surface**，修正文本在 `draft-20261219/issue-343-description-amendment.md`（4 段版，1329 字符）。
- 规范稿 = `patches/upstream/wayland-navigation-intent-20261129/xdg-nav-v2.xml`（8834 B，sha256 `be305b06…80ef60b`；
  `draft-20261219/navigation-intent-v1.xml` 字节级相同；`xx-navigation-intent-v1.xml` 仅 7 行 `wp_`→`xx_` 改名）。
  本次复跑 `wayland-scanner --strict client-header` rc=0；r134 五模式 10/10 rc=0 仍成立。
- 讨论里的诉求（原文，带 note id）：
  - **agx 12-03（note 3828435）** 把问题拆成两件：①「`nav-forward`/`nav-back` 风格事件（Android 式按键导航）」需要合成器参与；
    ②「表达同一意图的手势」大概率可完全在 toolkit 侧做；若①暴露足够信息，合成器就能做「back 不可用时 edge swipe 关 app」。
  - **agx 12-09（note 3842962）** 对「实时反馈/手势进度」的反问：若 app 能手势中途动画，为何不自己跟踪手势？
    （非移动场景下用户从屏幕边缘滑，app 可能在别处。）
  - **FredFunk（KDE/KWin）12-08（note 3841524）** 想要手势进行中的实时反馈，愿在 kwin 做示例实现（kwin MR 10590）。
  - **Quackdoc 12-18（note 3867715）**：不认为应绑触摸/特定控制方式；他在做手机式与 TV 两套生态，硬件/软件按钮都要发
    「universal back」；需要协议。
  - **RAOF 12-01/12-03**：提到 `!526`；质疑触摸屏边缘手势是全局手势、客户端本可自己解释。
  ⇒ 我们的 XML 已按 agx 的 ①/② 拆分落成「intent + availability，不含手势/phase/进度」；Quackdoc 的按钮用例被 XML 的
  "trigger 是合成器策略（硬件返回键、鼠标侧键、快捷键、无障碍设备都行）"覆盖；FredFunk 的实时反馈**明确不在 v1**（agx 已质疑）。

### 1.2 相关协议/设计议题盘点（带状态与判据）

| 议题 | 件 / 状态（2026-12-19 只读现查） | 与本议题关系 | 分类 |
|---|---|---|---|
| **navigation/back intent** | **#343** opened（末条 12-18）；本地 v2 XML + Draft MR 备料包未发 | 本议题本体 | **在轨** |
| WM gestures | **wp !229** `staging/wm-gestures` author carlosg，opened、非 Draft，updated `2026-12-03T12:29Z`，49 notes；MR 描述列实现 mutter !3558 / gtk !8745 / kwin !4234，Review/ACK 未勾 | 单向 C→S（客户端先认出装饰区点击再 action），无 S→C、无 availability、绑 `xdg_toplevel`；r134 前报告判「同层不同轴，互补不替代」 | **在轨**（长期停滞，2023-07 起）；不并入 |
| 全局 action/trigger | **wp !526** `ext_input_trigger_registration_v1` + `ext_input_trigger_action_v1`，author rancell，opened，updated `2026-09-11`，2 notes；description 明说 trigger 可扩展到 pointer/touch/future gestures | 订阅的是「全局动作名」，与焦点/窗口无关，装不下「哪个窗口的导航栈」「现在能不能退」；RAOF 12-01 提到它，但我们已回（note 3821089）二者不同轴 | **在轨**（低频） |
| layer-shell 标准化 | **wp !28** `Draft: ext-layer-shell: new protocol`，author emersion，Draft/opened，230 notes，updated `2026-02-17` | 长期 RFC；手机 shell/桌面组件的可移植层；GTK 侧对应 `GdkCustomSurface`（gtk!10010）。导航意图挂任意 `wl_surface`，对 layer surface 同样适用 | **在轨**（长期 Draft） |
| overlay surface | **wp !552** `Draft: staging: add xdg-overlay-surface protocol`，author swick，Draft/opened，33 notes，updated `2026-12-16` | 给别的客户端 toplevel 加 overlay 的新 surface role；与导航无关，但是「新 surface 角色」在轨动向；说明协议层仍在扩 surface 角色 | **在轨**（新，2026-12） |
| IME popup / input-method | 协议侧：`xx-input-method-v2` popup 定义已合（**!407** merged 2025-08），**!434** merged；实验改动 **!517**（frozen/单 IM client）、**!521**（text-input-v3.2）、**!540**（popup `start_of_preedit` position mode）opened。实现侧：**phoc #77** `Support input-popup` opened；本仓 P2 补丁 `patches-userland/phoc-ime-popup-20261129/`（3 补丁）未投 | 本仓 IME popup 缺口是 **phoc 实现**（T28），不是新协议；协议侧实验改动在轨，关注即可 | **在轨**（协议侧）；实现缺口未上游化 |
| 触摸屏手势（touchscreen gestures） | 无 touchscreen 手势协议；`pointer-gestures` 只覆盖 touchpad（r134 前报告与 libinput 文档）；`!229` 不是它 | 若将来要「手势进度/实时反馈」，须另立或扩展，但 agx 质疑、v1 明确排除；**不要塞进 #343** | **仅为想法/缺口** |
| `wl_touch.cancel` 原因 | core `wayland.xml` 只有 cancel 无 reason；Qt 侧活 bug **QTBUG-152998**「Touch cancellation should only cancel points for the given window」（updated 2026-12-18） | 合成器抢触摸序列后客户端只看到 cancel；本协议补「去哪」，没补「为什么被取消」 | **仅为想法/缺口** |
| 触觉反馈（haptics） | wayland-protocols 搜 `haptic`：issues **0**、MRs **0**（本次只读现查） | 完全无提案；内核有 `FF_HAPTIC`/`INPUT_PROP_PRESSUREPAD` 语义（T85 E2/E3） | **仅为想法/缺口** |
| 旋转/形态 | `xdg-shell #148`「Allow a xdg_surface to never be rotated」opened（**继承自 12-01 归档报告，本轮未重查**） | 只有拒绝旋转，无「旋转后是否可用」上报；与本协议无关 | 旧想法（未重查） |
| GTK `GdkCustomSurface` | **gtk!10010** `Draft: Add GdkCustomSurface interface`，author guidog，Draft/opened，updated `2026-12-18T10:22Z`，22 notes，head `4718cff0`，head pipeline **failed**（2026-12-18）；依赖 **gtk!9851** Draft（2026-09-18）；跟踪 issue GTK#2132 / phosh#65 | 工具箱侧（不是 Wayland 协议）：给 GTK 自定义 surface（layer-surface 类）用。与导航意图正交；导航意图挂 `GdkSurface` 的 Wayland add-on，不依赖它 | **在轨**（GTK Draft） |

**设计判断（interpretation）**：
1. #343 的 v1 形状已经稳定在「intent + availability，不含手势/进度/阈值」，与相邻在轨件（!229、!526、!28、!552）都不冲突；
   MR 描述只需在 related work 点出 !229 / !526 一句，不需要改 XML。
2. 真正值得推进的**不是再加协议语义**，而是把「1 个 v2 服务端 + 2 个客户端」做出来——治理准入（`wp_` 要 3 实现：2C+1S 或 1C+2S）
   与评审说服力都系于此；现在 **v2 的 server 实现为 0**（现有 phoc 原型是旧 `xdg_nav_v1`，见 §2.3）。
3. FredFunk 的 live feedback、Quackdoc 的 universal back（更多动作）、触觉、cancel 原因都属「后续候选」，
   不应反向扩 v1；等 #343 有维护者结论后再决定是否立项（用户决策 B9）。

---

## §2 GTK 侧

### 2.1 已有本地产物（r134 已完成，不重复做）

- 目标树：`/home/xuqianhui/src/gtk10010`（toplevel；`meson.build:2` = **4.25.2**；HEAD `856140ec`，分支 `rebase10010`，
  上游跟踪 `origin/mr10010`（guidog 的 custom-surface 分支，领先 455 / 落后 12）；`origin/main` 也在）。
- 选项 B 补丁：`patches-userland/wayland-nav-gdk-20261219/0001-gdk-wayland-add-wp-navigation-intent-v1.patch`
  （10 文件 +347/-0：9 个 C/头/meson 文件 +161 行 + vendored XML 186 行），fork 工作树已带同样的 9 文件改动
  （`git diff --stat` 9 files +161；XML 为未跟踪文件）。公开面：`GdkSurface::navigation-intent(direction)` signal、
  `gdk_surface_set_navigation_availability(surface, direction, availability)`、`GdkNavigationDirection`/`GdkNavigationAvailability`
  （Since 4.26）；Wayland 后端在 `gdk_wayland_surface_create_wl_surface()` 里建 per-surface 对象，销毁先于 `wl_surface_destroy`。
- 编译实证（r134 A）：scanner `--strict` rc=0；`ninja -j8 gtk/libgtk-4.so.1.2502.0` **1673/1673**，改动文件 0 warning；
  `nm -D` 三符号导出；系统 GTK 4.22.4 阴控 0（`out/wayland-nav-gdk-20261219/`、`reports/artifacts/r134/A/`）。
  **未做运行时往返**（无合成器真发包）。
- toy GTK：`patches-userland/wayland-nav-toy-gtk-20261219/{main.c,build.sh,README.md}`，产物 `out/.../nav-toy-gtk`；
  **不改 GDK**，自己绑定 manager 并在 GDK 窗口的 `wl_surface` 上建对象；3 页状态机；headless 冒烟仅证明
  `manager=absent nav_object=unbound` 不崩溃（无协议合成器）。

### 2.2 下一步设计核查（逐项）

1. **B 方案 public API 是否站得住**（r134 三选一倾向 B）：signal + `set_navigation_availability()` 是唯一同时表达
   协议两个方向（S→C intent、C→S availability）且不扩 `GdkEventType` 的方案；当前补丁就是 B。待维护者定的点：
   ① 放 `GdkSurface` 还是 `GdkToplevel`（协议对象在 `wl_surface`；但「这个视图能不能返回」是窗口/视图级语义，跨多 surface 视图
   要广播同一 availability）；② 公开 enum 命名与 `Since: 4.26`；③ 非 Wayland 后端 no-op 是否可接受（目前 vfunc 可选）；
   ④ 是否需要 getter。**这些正是 `gtk-qt-outreach-targets-20261219.md` 三问的 GTK 版，未发。**
2. **availability per-surface 的落法**：当前 GDK 对每个 `GdkSurface` 的 `wl_surface` 建一个 `wp_navigation_intent_v1`
   （`display_server.navigation_intent`），app 需自己对每个 surface 调 setter；协议 XML 说跨多 surface 的视图应对所有对象报
   同一 availability，合成器对不一致行为未指定。⇒ GTK 层有两种做法：只暴露 per-surface（现状，最贴协议）或
   在 `GdkToplevel` 上聚合广播（更省 app 样板）。**不改协议，纯 GTK API 选择，等维护者意见。**
3. **与 gtk!10010 / `GdkCustomSurface` 的关系**：正交，且**不能叠在它上面提交**。本地 fork 恰好在 guidog 的 custom-surface
   分支上（`gdkcustomsurface-wayland.c` 的 `GdkWaylandCustomSurface` 继承 `GdkWaylandSurface`，`:44`；因此走同一
   `gdk_wayland_surface_create_wl_surface()` 路径，**推断**：等 gtk!10010 合入后自定义 surface 也会自动获得导航对象）。
   上游 MR 必须基于干净 `origin/main`（补丁已在干净 HEAD 上 `patch -p1 --dry-run` rc=0，r134 复核），并注明不依赖 !10010。
   gtk!10010 目前 Draft 且 head pipeline failed（2026-12-18），**不要以它为前提等接口收敛**；导航意图不依赖它。
4. **能否与 phoc 原型对跑**：**现状不能**。`patches/upstream/wayland-navigation-intent-20261129/0001-phoc-xdg-nav-v1-server-prototype.patch`
   实现的是旧 `xdg_nav_v1`（`protocol name="xdg_nav_v1"`、`xdg_navigation_v1`、`phase` 枚举、事件 `navigation_intent`），
   与 v2 规范稿（`wp_navigation_intent_manager_v1`/`wp_navigation_intent_v1`、`intent(direction)`、无 phase）**接口名与签名都不兼容**。
   另外现有 `nav-toy-gtk` 自己在 GDK 的 `wl_surface` 上调 `get_navigation_intent()`（main.c:117-122）；若运行在打了 GDK 补丁的
   `libgtk-4` 上，GDK 已为同一 surface 建过对象，按 XML（`get_navigation_intent` 描述 + `error.navigation_intent_exists`）
   会触发协议错误（通常断连）⇒ 两个测试件不能混用：**未补丁 GDK + nav-toy-gtk** 对 v2 合成器；**补丁 GDK + 新 GDK-API 客户端**
   对 v2 合成器。
5. **阻塞**：无维护者反馈（GTK 三问未发）；无 v2 合成器；无运行时往返；构建禁了 introspection/GIR、只编 x86_64；
   补丁是裸 unified diff（无 `From:`/`Subject:`，r134 P2 A-2）；GTK 的 AI 政策与现行披露模板冲突（见 §5 B4）。

---

## §3 Qt 侧

### 3.1 本地源码确认（还在）

- `~/src/qt/qtbase`：branch `6.10`，HEAD `509d587f`（2026-10-01），410M；`~/src/qt/qtwayland`：branch `6.10`，HEAD `1c64bda`（2026-08-25），6.7M。
  两者都是 grafted/shallow 单提交（`git log` 显示 `grafted`）。
- **客户端 QPA 插件在 qtbase**：`~/src/qt/qtbase/src/plugins/platforms/wayland/`；`qtwayland/src/client/` 只有
  `CMakeLists.txt` + `configure.cmake`。挂点行号（r134 已证 + 本次抽核）：
  - registry/global：`qwaylanddisplay.cpp:632` `registry_global`；同型 `wp_fractional_scale_manager_v1` :770-774、`wp_viewporter` :775-779、
    `wp_cursor_shape_manager_v1` :780-784；globals 存入 `qwaylanddisplay_p.h`。
  - per-surface：`qwaylandwindow.cpp:220` `initializeWlSurface()`；`:237-241` 若 `fractionalScaleManager()` 则建 `QWaylandFractionalScale`；
    `:320` `reset()` 里 `mFractionalScale.reset()`/`mViewport.reset()`。
  - 公开原生接口：`src/gui/kernel/qguiapplication_platform.h:66` `QNativeInterface::QWaylandApplication`（公开，含 `display()`）；
    `src/gui/kernel/qplatformwindow_p.h:122` `QNativeInterface::Private::QWaylandWindow`（**私有头**，含 `surface()`、signals
    `surfaceCreated`/`surfaceDestroyed`）；`qwaylandnativeinterface.cpp:128-141` `nativeResourceForWindow("display"/"surface")`（私有 QPA 接口）。
  - 触摸取消：`qwaylandinputdevice.cpp` 的 `Touch::touch_cancel()` → `QWindowSystemInterface::handleTouchCancelEvent(nullptr, ...)`
    （r134 行号 :1464，本次未逐行重读）。
  - 手势/事件面：`qwaylandpointergestures.cpp`（`zwp_pointer_gesture_swipe_v1_begin/update/end` → `handleSwipeGesture`，
    最终 `QWindowSystemInterface::handleGestureEvent`，`qwaylandwindow.cpp:1295-1410`）；`qnamespace.h:1678-1687`
    `Qt::NativeGestureType` 只有 Begin/End/Pan/Zoom/SmartZoom/Rotate/Swipe，**无 back/forward 语义**；`qwindow.h:297+` 无导航 signal。

### 3.2 toy Qt 状态：**未做**

- 本地检索 `patches-userland` / `out` 无 toy Qt 文件（仅有 `reports/qt-nav-hook-surface-20261219.md` 方案）。
- 本机环境：运行时库在（`libQt6Core.so.6.10.2`、`dpkg -l qt6-wayland 6.10.2-4`），但 **无开发头**（`/usr/include/x86_64-linux-gnu/qt6`
  不存在；`pkg-config Qt6Core/Qt6Gui/Qt6WaylandClient` 全部 not found；`qt6-base-dev` 未安装，apt 候选
  `6.10.2+dfsg-7ubuntu0.1~esm3`）。`cmake`/`ninja`/`wayland-scanner 1.24.0` 在位。
- **私有头依赖**：取 `wl_surface` 需 `QNativeInterface::Private::QWaylandWindow::surface()` 或
  `QPlatformNativeInterface::nativeResourceForWindow("surface", w)`，二者都在私有头（`qplatformwindow_p.h`、`qpa/qplatformnativeinterface.h`）
  ⇒ 需 `qt6-base-private-dev`（以及 `qt6-base-dev`；可能还要 `qt6-wayland-dev` 的头/CMake 包）。

### 3.3 下一步可做项与阻塞

- **toy Qt client（2C 名额，不需改 Qt）**：两页 `QWindow`（或 QWidget/QQuickView）；用公开
  `QGuiApplication::nativeInterface<QNativeInterface::QWaylandApplication>()->display()` 取 `wl_display`，加 registry listener 绑
  manager；用私有 `QPlatformNativeInterface::nativeResourceForWindow("surface", window)` 或
  `window->nativeInterface<QNativeInterface::Private::QWaylandWindow>()->surface()` 取 `wl_surface`（配 `surfaceCreated`/`surfaceDestroyed`）；
  切页发 `set_availability`，收 `intent` 改页并 `qDebug`。验收同 GTK toy：无协议合成器 `manager=absent` 不崩；接 A1 合成器见 bound + intent 往返。
- **QWindow/QPlatformWindow 方案（本地倾向 B）**：`QWindow` 新 signal（如 `navigationIntent(direction)`）+ `QWindow`
  public setter（`setNavigationAvailability`），Wayland 插件在 `QWaylandWindow::initializeWlSurface()` 建 per-surface 对象、
  发 signal、实现 setter；非 Wayland QPA 默认 no-op。备选 A：`QWindowSystemInterface` 投新 `QEvent` 类型（与输入事件体系一致，
  但 `Qt::NativeGestureType` 语义不合，需新 public event type）；备选 C：只改插件内部、由 Qt Quick/WebEngine 各自接（侵入小但每个 app 重造）。
  需要 Qt 维护者拍板（`QPA: Wayland` David Edmundson、`GUI: Basic Input System` Shawn Rutledge）。
- **消费方**：`qtdeclarative`/`qtwebengine` 未克隆（本地无源码）；已知识别面 `StackView`、QtWebEngine 历史、Android/TV 返回键；
  本轮不克隆、不投入（非阻塞）。
- **上游查重（只读 Jira，2026-12-19）**：按文本检索到的同题/邻近件（现查 key）：
  - **QTBUG-153353**「Add internal QEvent::TouchQuery to let windows decide up front whether they want a touch sequence」—
    **In Progress**，created 2026-12-11，updated 2026-12-19T09:49:32；概念最近（窗口预声明要不要触摸序列 ≈ availability 同族）。
  - **QTBUG-113404**「Wayland: Gestures are not delivered to correct top level widget」— Open，updated 2026-04-09。
  - **QTBUG-143971**「Back swipe gestures are not handled correctly」— Reported，updated 2026-05-11。
  - **QTBUG-143558**「Add support for the predictive back gesture」— Closed，2026-05-19。
  - **矛盾记录**：r134 报告 `gtk-qt-outreach-targets-20261219.md` §2.1 把前四件写作 QTBUG-902045 / 715377 / 863144 / 858434；
    本次现查同名件对应 key 是 153353 / 113404 / 143971 / 143558（`key=` 查旧 key 返回空）。以本次现查 key 为准，旧 key 可能来自旧快照/迁移；
    未登录读不到评论，**不能判断 Closed 的 143558 是 Done 还是 Won't fix**。
- **阻塞**：无 Qt 账号/CLA（外发唯一硬前置，C1）；无 dev 包（C2）；Qt 无书面 AI 政策（缺证）；Gerrit 匿名不可枚举（无法彻底查重）；
  Qt 侧无任何 runtime 往返。

---

## §4 A. agent 可做清单（不需用户介入 / 不需外发；写本地 fork/补丁允许，不 push）

> 以下全部只在本地树/本地补丁/本地报告里动作；**不写上游源码树、不 push、不评论**。

| # | 具体动作 | 产物 / 路径 | 验收命令 / 可测数字 | 工作量 / 依赖 | 会不会写上游源码？ |
|---|---|---|---|---|---|
| **A1** | **phoc v2 服务端原型**：把旧 `xdg_nav_v1` prototype（含 `phase`、`xdg_navigation_v1`、事件 `navigation_intent`）移植到规范稿 v2：`wp_navigation_intent_manager_v1` / `wp_navigation_intent_v1` / `intent(direction)` / `set_availability`；保留 `PhocGestureSwipe` 边缘手势触发，手势结束发一次 intent | `patches/phoc-nav-v2-20261219/`（补丁 + README）、本地 phoc worktree；证据 `out/wayland-toolkit-design-20261219/phoc-v2*/` | ① `wayland-scanner --strict server-header patches/upstream/wayland-navigation-intent-20261129/xdg-nav-v2.xml /tmp/s.h` rc=0；② `ninja -C build/phoc-mr-20261128/build-host src/phoc` rc=0；③ 起 phoc 后跑 `out/wayland-nav-toy-gtk-20261219/nav-toy-gtk`，日志出现 `compositor offers wp_navigation_intent_manager_v1`、`bound`、收到 `intent` 改页；④ `grep -c "xdg_nav_v1\|phase" 新补丁` = 0 | M（1 lane-day 级）；依赖本地现有 phoc 源（`build/phoc-mr-20261128`、`build/sync-phoc-20261129`）与 wlroots 环境 | 写**本地 phoc 补丁**（本地 fork/备料），不改上游 GitLab |
| **A2** | **toy Qt client**：两页 `QWindow`，用 `QNativeInterface::QWaylandApplication::display()` + 私有 `QWaylandWindow::surface()`（或 `QPlatformNativeInterface`）绑 manager、建 per-surface 对象、切页发 `set_availability`、收 `intent` 改页 | `patches-userland/wayland-nav-toy-qt-20261219/{main.cpp,CMakeLists.txt,build.sh,README.md}`、`out/wayland-nav-toy-qt-20261219/` | ① `cmake --build` rc=0、0 error；② 在无协议 headless 合成器上运行 ≥1.5 s 不崩且打印 `manager=absent`；③ 接 A1 后输出 `bound` + `intent`；④ `ldd` 只依赖 Qt6/Wayland 客户端库 | M；**依赖 C2（qt6-base-dev + qt6-base-private-dev）**；无 Qt 源码改动 | 否（只写 toy） |
| **A3** | **GTK 补丁 GDK 的运行时客户端**：写最小 GTK4 app（两页）用 `GdkSurface::navigation-intent` signal + `gdk_surface_set_navigation_availability()`，链接 `out/wayland-nav-gdk-20261219/build-host` 的 `libgtk-4`；**不要**用旧 toy 的写法（`navigation_intent_exists` 冲突） | `patches-userland/wayland-nav-gdk-client-20261219/{main.c,build.sh,README.md}`、`out/wayland-nav-gdk-client-20261219/` | ① 编译 rc=0；② 对 A1 合成器：切页后 compositor `WAYLAND_DEBUG=1` 看到 `set_availability` 序列；收到 `intent` 切页并打日志；③ 对照：同一二进制在无协议合成器上 no-op 不崩；④ 改动仅在测试客户端，不在 GDK 再改 | S–M；依赖 A1（v2 合成器）+ 已编好的 GTK host 构建 | 否（测试客户端） |
| **A4** | **GTK 补丁上游化整理**：补 `git format-patch` 头（`From:`/`Subject:`/`SoB`，无 `Assisted-by:` trailer 按 GTK 政策）；基于干净 `origin/main` 生成单提交；检查 `gdk/wayland/meson.build` 的 private XML 表项与 GIR/API 注释 | `patches-userland/wayland-nav-gdk-20261219/0001-gdk-wayland-add-wp-navigation-intent-v1.patch`（新格式版）+ README 更新 | ① `git apply --check` 对干净 `origin/main` worktree rc=0；② `git format-patch -1 --stdout` 含 `Subject:`、`Signed-off-by:`；③ 改动仍 10 文件 +347/-0（或说明变化）；④ 重跑 `ninja` 目标通过 | S；依赖本地 git 树（`origin/main` 在） | 只改**本地补丁/本地 fork**，不 push |
| **A5** | **外发草稿（只写不发）**：① GNOME/gtk issue 草稿（三问：A/B/C 挂点层、availability 挂 surface 还是 window、核心 GTK 还是 libadwaita；带 `file:line`、本地补丁/toy、查重记录、AI 披露写在正文）；② Qt QTBUG Suggestion 草稿（组件 `QPA: Wayland` + `GUI: Basic Input System`，交叉引用现查 key，说明与 153353 的边界） | `patches-userland/upstream-outreach-20261219/{gtk-issue.md,qtbug-suggestion.md}` | ① GTK issue 字符 ≤1600 / 行 ≤40（脚本量）；② 两份都含「未发送/待批准」声明与 `file:line` 锚点；③ 查重证据在 `out/...` 可指；④ 无 `Assisted-by:` 出现在 GTK commit/MR 文本（正文披露） | S；依赖 r134 已有落点/查重报告；不依赖 A1/A2 | 否（草稿） |
| **A6** | **MR 描述 related-work 补一句**（只改本地备料）：在 `draft-20261219/mr-description.md` 的移出范围/related work 里点出 `!229`（C→S 装饰手势，无 availability）与 `!526`（全局 action/trigger，无窗口可用性）各一句 | `patches/upstream/wayland-navigation-intent-20261129/draft-20261219/mr-description.md` | ① 新文本仍 ≤1200 字符 / ≤30 行；② 不写产品/机型名；③ 与 r134 §4 文本 diff 可读；④ 不发 | XS | 否（本地文档） |
| **A7** | **整理本轮只读证据与补查命令清单**：把 #343、!229、!526、!28、!552、gtk!10010、phoc #437/!829、Jira 现查读数落 `out/…/README.md`，附 curl 命令（不含 token 值） | `out/wayland-toolkit-design-20261219/README.md` | ① 文件列全；② 命令用 `$GITLAB_TOKEN_FREEDESKTOP`/`$GITLAB_TOKEN_GNOME` 环境变量占位、无明文；③ `grep -c glpat-` = 0 | XS | 否 |

（可选 A8：把 A1–A3 的往返日志做成 `reports/` 一小节，便于后续投递引用；不必须。）

---

## §5 B/C. 需用户决策 / 需用户物理或外部动作

### B. 需用户决策（选项 / 利弊 / 推荐）

| # | 决策点 | 选项与利弊 | 推荐 |
|---|---|---|---|
| **B1** | **#343 描述改不改**（现文 per-toplevel 与 XML/我方裁定 per-surface 矛盾；修正段已备 4 段 1329 字符） | A) 改描述（消除自相矛盾，评审读到的是 per-surface；需外发，fd.o API 过去 400 spam ⇒ 可能要浏览器登录态手贴）；B) 不改，只在 Draft MR 描述里说明（少一次外发；但 issue 现文会持续误导新读者） | **A**；与 B2 同一批审批、分开动作。若不改，B2 的 MR 描述里必须明确写「per-surface 为 v1 形状」 |
| **B2** | **是否现在开 `Draft:` MR，走 Path A 还是 Path B** | A) `experimental/xx-navigation-intent`（`xx_`，7 行机械改名版已备；GOVERNANCE §2.3.1 两周评审、无 3 实现/3 ACK/赞助门槛；风险=实验目录三个月无活动会被移除）；B) `staging/` + `wp_`（需 3 成员 ACK + 3 实现 + 1 成员 sponsor，非成员拿 ACK 是结构性风险；且免责段要改 staging 措辞） | **Path A**（先用 experimental 换评审与实现，再升 staging）；B 只作维护者定 `wp_` 后的后续路径 |
| **B3** | **是否投 GNOME/gtk issue、QTBUG Suggestion（外发）** | 先投 GTK issue（账号现成、0 前置，能换 toolkit 反馈 = 当前瓶颈），Qt 等账号；或等 A1/A3 有真往返再投（证据更硬，但晚）；或都不投只留本地（最安全但拿不到维护者意见）。投前必须过 `upstream-gate check` 出 receipt（4h TTL，见 `gtk-qt-outreach-targets-20261219.md` §3） | **先投 GTK issue（建议在 A1/A3 往返之后，证据更硬）；Qt 待 C1 后投**；两次分开，不与 #343 修正混在一条消息里 |
| **B4** | **GTK 披露口径冲突**（GTK CONTRIBUTING：允许 LLM 辅助但必须在 issue/MR 正文披露、**禁止** commit 里 `Assisted-by:`/`Co-authored-by:`、**不得**把评审反馈喂给 LLM；libadwaita 全面禁止 LLM 内容含 issue；Qt 无书面政策） | A) 接受 GTK 政策（改模板：GTK 正文披露、commit 不加 trailer、评审回复人工手写；其余项目仍按各自口径）；B) 不接受 ⇒ GTK 侧不外发，只留本地实证 | **A**（仅对 GTK 用 GTK 模板；libadwaita 不投；Qt 保守写正文披露、不加 trailer） |
| **B5** | **是否投入 GTK/Qt 消费方代码**（GTK 核心 API 已在补丁；libadwaita 不可投；Qt `StackView`/WebEngine 未克隆） | A) 只投「协议原语」层（GDK/QWindow），具体 app/库各自接；B) 自写 libadwaita/StackView 消费代码（工作量大、libadwaita 被 AI 禁令挡）；C) 停在 toy 不等维护者 | **A**（先原语 + toy；消费方等维护者/上游 app 自行接） |
| **B6** | **是否等 GTK 接口收敛（gtk!10010 / `GdkCustomSurface`）** | A) 等它合入再作导航意图（拖延，且 gtk!10010 Draft/CI failed，依赖 gtk!9851）；B) 独立推进（导航意图不依赖 custom surface，仅共享 GDK Wayland add-on 机制） | **B**（不等；MR 里注明与 !10010 正交；本地 fork 仍可保留在 `rebase10010` 上做测试，但上游补丁基于干净 main） |
| **B7** | **是否需要设备窗与 phoc 原型对跑** | A) 先主机 headless 往返（A1/A3，零设备），有需要再上机真手指验证（需用户物理操作，C4）；B) 直接上机（依赖设备解锁、phoc bundle 等，慢且易受设备状态影响） | **A**；真实手指边缘滑与 GTK 实际窗口只在需要 upstream 证据时上机（C4） |
| **B8** | **是否/何时找 member sponsor（staging 才需要）** | A) 现在不发，experimental 期先拿反馈；B) 现在按 GOVERNANCE §2.5 向 `-owner`/候选（`@pq`/`@emersion`）请求 sponsor | **A**（仅当要走 staging 时再启动 B） |
| **B9** | **是否另立后续协议议题**（触摸手势进度/实时反馈、`wl_touch.cancel` 原因、触觉、更多动作如 home/menu） | A) 等 #343 有 reviewer 结论后再决定；B) 现在就并行立项（分散精力，且 agx 已质疑 live feedback 必要性；触觉搜索 0 提案） | **A**（本轮只记档，不开新议题） |
| **B10** | **是否把 3 个实现名额/证据路径写进 MR 描述**（例如 phoc v2 原型、GTK toy、Qt toy 完成后是否实名链接） | A) 待 A1–A3 完成后补真实链接（更有说服力，但需外发链接/仓库可见性确认）；B) 保持泛称「one compositor prototype exists」 | **A**（完成后补；先确认链接可公开、不含本地/私仓信息） |

### C. 需用户物理 / 外部动作

| # | 动作 | 为什么必须用户 | 具体怎么给 |
|---|---|---|---|
| **C1** | **注册 Qt 账号 + 接受 Qt CLA + 加 Gerrit SSH key**（`contribute.qt-project.org` 一个账号通 Jira/Gerrit/Wiki） | 需邮箱验证、CLA 法律同意、SSH key；本机无任何 Qt 凭据（r134 现查 grep 0 命中） | 用户建号后把账号名告知；投 QTBUG 前还需按 `upstream-gate` 出 receipt |
| **C2** | **装 Qt 开发包**（`qt6-base-dev`、`qt6-base-private-dev`，必要时 `qt6-wayland-dev`；候选 `6.10.2+dfsg-7ubuntu0.1~esm3`） | `sudo apt install` 是主机提权动作（本机现在只有运行时 `qt6-wayland 6.10.2-4`，无头文件/`Qt6Core.pc`）；或用户自己装 | 装完 `pkg-config --modversion Qt6Core` 应输出 6.10.x；再跑 A2 |
| **C3** | **fd.o 网页登录态手贴**（若改 #343 描述/评论再次遇 API 400 spam） | 浏览器登录会话（`remember_user_token`/cookie）不在本机可自动化通道；T74 已记录 API POST 400 spam、Web UI 成功 | 用户打开 #343 页面粘贴 `draft-20261219/issue-343-description-amendment.md` 的 4 段版，或按 B1 决定不做 |
| **C4** | **设备上真手指验证**（可选，最后一步）：phoc v2 原型 bundle + 打补丁 GDK 的 GTK 窗口，在平板上做边缘左/右滑 | 真触摸手势不能 ydotool 注入（PITFALLS #760）；需用户解锁/目视/滑屏；且设备当前状态需 `scripts/device-ctl who` 现查 | 只在 A1/A3 headless 通过后做；bundle 需 `dpkg-divert`/`apt-mark hold` 纪律（PITFALLS #654） |
| **C5** | **批准外发**（每类一次：B1 改描述、B2 Draft MR、B3 GTK issue、B3 Qt QTBUG；按项目默认允许也需发完报备与 gate receipt） | 外发纪律/审批；本报告不做任何外发 | 逐项给 yes/no；agent 出 `upstream-gate check …` receipt（4h 内有效）后再投 |

---

## §6 推荐顺序（下一步 1–3 项，带命令与验收）

### 1) A1：phoc v2 服务端原型 + 现有 GTK toy 真往返（最高优先，零用户介入）

- 为什么：协议稿已定稿但 **v2 的 server 实现为 0**（旧原型是 `xdg_nav_v1` 含 phase，接口名都不同），没有它 GTK/Qt 都只能空跑；
  做出来即凑齐 1S（治理 3 实现所需）并给 #343 MR 一个真实实现链接。
- 动作：在本地 phoc worktree（`build/phoc-mr-20261128` 或 `build/sync-phoc-20261129`）新分支，按 `xdg-nav-v2.xml` 重写服务端
  对象/事件/请求（照 `0001-phoc-xdg-nav-v1-server-prototype.patch` 的挂接点，去掉 `phase`、改 `intent(direction)` +
  `set_availability`）；产物落 `patches/phoc-nav-v2-20261219/`。
- 命令（示意，路径以实际 worktree 为准）：
  ```sh
  cd /home/xuqianhui/y700-elden
  wayland-scanner --strict server-header patches/upstream/wayland-navigation-intent-20261129/xdg-nav-v2.xml /tmp/r141-s.h  # rc=0
  ninja -C build/phoc-mr-20261128/build-host src/phoc   # rc=0
  # 起 headless/可用的 phoc 后：
  timeout -k 5 10 env WAYLAND_DISPLAY=<phoc-socket> out/wayland-nav-toy-gtk-20261219/nav-toy-gtk
  ```
- 验收：构建 rc=0；toy 日志含 manager present / `bound` / 收到 `intent` 后页号变化；服务端侧 `WAYLAND_DEBUG=1` 或日志看到
  `set_availability` 请求与 `intent` 发送；补丁内 `grep -c 'phase\|xdg_nav_v1'` = 0。

### 2) A2：toy Qt client（凑 2C；需先 C2 装 dev 包）

- 为什么：治理要 2C+1S（或 1C+2S）；GTK toy 已有 1C、A1 给 1S，Qt toy 就是第 2 个 C；且它是 Qt 挂点问询的证据。
- 动作：写 `patches-userland/wayland-nav-toy-qt-20261219/`，两页 QWindow，使用 `QNativeInterface::QWaylandApplication` +
  `QPlatformNativeInterface::nativeResourceForWindow("surface")`；切页 `set_availability`，`intent` 切页。**不改 Qt 源码。**
- 命令/验收：
  ```sh
  pkg-config --modversion Qt6Core   # 需先 C2：应输出 6.10.x
  cmake -S patches-userland/wayland-nav-toy-qt-20261219 -B out/wayland-nav-toy-qt-20261219/build && cmake --build out/wayland-nav-toy-qt-20261219/build
  timeout -k 5 5 env WAYLAND_DISPLAY=<无协议合成器> out/wayland-nav-toy-qt-20261219/build/nav-toy-qt  # 应打印 manager=absent 且不崩
  # 接 A1 的 v2 合成器：应打印 bound + intent 往返
  ```
- 验收数字：编译 0 error；无协议下存活至 timeout 不崩溃；接 A1 后 `bound` 与 `intent` 各 ≥1 行。

### 3) A3+A4：GTK 新 API 客户端往返 + 补丁上游化整理（验证选项 B、准备 B3 材料）

- 为什么：现有 `nav-toy-gtk` 自己建对象，在打补丁 GDK 上会 `navigation_intent_exists`；必须用 `GdkSurface::navigation-intent`
  + `gdk_surface_set_navigation_availability()` 的客户端才能验证 GTK 补丁；同时把补丁整成可投递形态，供 B3 问询引用。
- 动作：写 `patches-userland/wayland-nav-gdk-client-20261219/`（编译时链接 `out/wayland-nav-gdk-20261219/build-host` 的库与头）；
  A4 基于干净 `origin/main` 生成 `git format-patch` 版本；跑 `git apply --check`。
- 验收：与 A1 合成器往返成功（日志 `intent` 触发切页 + compositor 收到 `set_availability`）；干净 main `git apply --check` rc=0；
  补丁无 `Assisted-by:` trailer（GTK 政策）；`git format-patch` 文件存在。

> 上述三步全为本地动作，**零外发**。之后把 B1–B4 交用户批：先 GTK issue（B3，配 B4 披露口径）→ #343 描述修正 + Path A Draft MR
> （B1/B2）→ Qt 账号后 QTBUG（C1→B3）。

---

## §7 证据 / 复现命令 + 诚实边界

### 7.1 本次只读现查（全部 HTTP GET，无写请求；原始 JSON 在 `out/wayland-toolkit-design-20261219/`）

```sh
cd /home/xuqianhui/y700-elden
# 匿名读（fd.o）
env -u https_proxy curl -sS 'https://gitlab.freedesktop.org/api/v4/projects/wayland%2Fwayland-protocols/issues/343'
# PAT 读 notes（token 不落盘、不回显）：键名在 ~/.config/pi-auto/tokens.env
set -a; . ~/.config/pi-auto/tokens.env; set +a
env -u https_proxy curl -sS -H "PRIVATE-TOKEN: $GITLAB_TOKEN_FREEDESKTOP" \
  'https://gitlab.freedesktop.org/api/v4/projects/wayland%2Fwayland-protocols/issues/343/notes?per_page=100&sort=desc' \
  -o out/wayland-toolkit-design-20261219/issue343-notes.json
# 相邻件
for i in 229 526 28 552; do env -u https_proxy curl -sS \
  "https://gitlab.freedesktop.org/api/v4/projects/wayland%2Fwayland-protocols/merge_requests/$i" -o ...; done
# GNOME（PAT：GITLAB_TOKEN_GNOME）
env -u https_proxy curl -sS -H "PRIVATE-TOKEN: $GITLAB_TOKEN_GNOME" \
  'https://gitlab.gnome.org/api/v4/projects/GNOME%2Fgtk/merge_requests/10010'
env -u https_proxy curl -sS -H "PRIVATE-TOKEN: $GITLAB_TOKEN_GNOME" \
  'https://gitlab.gnome.org/api/v4/projects/World%2FPhosh%2Fphoc/issues/437/notes?per_page=50'
# Qt Jira（匿名可读 search 字段）
env -u https_proxy curl -sS --get --data-urlencode 'jql=project = QTBUG AND text ~ "TouchQuery"' \
  --data-urlencode 'fields=summary,status,created,updated' 'https://qt-project.atlassian.net/rest/api/3/search/jql'
```

| 读数 | 结果 | 证据文件 |
|---|---|---|
| #343 issue | 200；opened；`user_notes_count=20`；updated `2026-12-18T21:00:47.603Z` | `issue343-notes.json`（本次另存；issue 本体未存文件，读数见本报告） |
| /notes | 200；21 条（含 1 system）；末条 Quackdoc `2026-12-18T21:00:47.587Z` | `issue343-notes.json` |
| wp !229 / !526 / !28 / !552 | 200；opened；49 / 2 / 230 / 33 notes；updated `2026-12-03` / `2026-09-11` / `2026-02-17` / `2026-12-16` | `wp-mr{229,526,28,552}.json` |
| wp 搜索 | `haptic`：issues 0 / MRs 0；`gesture`：MRs 含 229/526/482/470/371/332/252；`layer-shell`：MR 28/552；`navigation`：issue 仅 #343、MR 仅 433（input-method 合入） | `wp-issues-*.json`、`wp-merge_requests-*.json`、`wp-mrs-search-navigation.json` |
| gtk!10010 | 200；opened+draft；author guidog；updated `2026-12-18T10:22:10Z`；22 notes；head `4718cff0`；head pipeline **failed** | `gtk-mr10010.json` |
| GNOME/gtk issue 搜索（4 组） | 200；无同题（标题逐条看过，均无关） | `gtk-issues-*.json` |
| phoc #437 / notes | 200；opened；0 人类 note（仅 1 条 system「mentioned in merge request !829」） | `phoc-issue437.json`、`phoc-issue437-notes.json` |
| phoc !829 | 200；opened+draft；updated `2026-12-15T14:48:46Z`；10 notes | `phoc-mr829.json` |
| phoc 搜索 | `popup` 6 条含 **#77** open；`input-method` 1 条（#153）；`navigation` 仅 #437；`layer` 16 条（含 #437/#439 等） | `phoc-issues-*.json` |
| Qt Jira | `text ~ "TouchQuery"` → **QTBUG-153353** In Progress created 2026-12-11 updated 2026-12-19T09:49:32；`Gestures are not delivered…` → **QTBUG-113404** Open updated 2026-04-09；`Back swipe…` → **QTBUG-143971** Reported updated 2026-05-11；`predictive back gesture` → **QTBUG-143558** Closed 2026-05-19 | `qtbug-search.json`、`qtbug-902045.json` |

### 7.2 本地复现命令

```sh
cd /home/xuqianhui/y700-elden
# 协议规范稿与备料包
sha256sum patches/upstream/wayland-navigation-intent-20261129/xdg-nav-v2.xml \
  patches/upstream/wayland-navigation-intent-20261129/draft-20261219/navigation-intent-v1.xml \
  patches/upstream/wayland-navigation-intent-20261129/draft-20261219/xx-navigation-intent-v1.xml
timeout -k 5 20 wayland-scanner --strict client-header \
  patches/upstream/wayland-navigation-intent-20261129/xdg-nav-v2.xml /tmp/r141-nav-check.h; echo rc=$?
# GTK 树/补丁
git -C /home/xuqianhui/src/gtk10010 log -1 --format='%h %D %ci'   # 856140ec rebase10010
git -C /home/xuqianhui/src/gtk10010 diff --stat                    # 9 files +161
grep -c '^+++' patches-userland/wayland-nav-gdk-20261219/0001-gdk-wayland-add-wp-navigation-intent-v1.patch  # 10
# Qt 源码
git -C ~/src/qt/qtbase log -1 --format='%h %D %ci'   # 509d587f 6.10
git -C ~/src/qt/qtwayland log -1 --format='%h %D %ci' # 1c64bda 6.10
ls ~/src/qt/qtwayland/src/client                      # 仅 CMakeLists.txt configure.cmake
pkg-config --modversion Qt6Core 2>&1                  # not found（缺 dev 包）
# 自检门
bash .pi/plans/2026-12-19-r141*（扁平：md + gate.sh）legs/B1-wayland-design.sh
```

### 7.3 诚实边界（没做什么 / 不能声称什么）

- **零外发/零设备**：未评论任何 issue/MR、未改线上 #343 描述、未 fork/push、未发邮件、未碰设备（无 ssh/adb）；只写了本报告、
  `out/wayland-toolkit-design-20261219/**` 与子代理产物副本。未改 `TASKS/**`、`INDEX.md`、`patches/**`、源码树。
- **未做任何新构建/运行往返**：本次是只读调研；A1/A2/A3 是建议的下一步，尚未执行。GTK 编译/符号数字引自 r134 报告与
  `out/wayland-nav-gdk-20261219/`；Qt toy 尚未写；phoc v2 原型尚未写。
- **phoc 原型是旧 `xdg_nav_v1`**（含 `phase`、接口名 `xdg_nav_v1`/`xdg_navigation_v1`），**不是** v2 规范稿实现；本次未改它。
- **未登录读不到 Qt Jira 评论/关闭原因**；Gerrit 匿名不可枚举（r134 报告 404/403，本轮未重试）⇒ 不能声称 Qt 侧「无在飞 change」。
- **QTBUG key 矛盾**已如实记录：r134 报告旧 key 与本次现查 key 不一致；本报告以现查 key 为准，不静默抹平。
- **部分旧报告事实未重查**（`xdg-shell #148`、r134 的 GTK/Qt 查重全量清单、phoc 原型补丁能否直接应用到当前 phoc
  worktree 的兼容性）；凡沿用处已注明「继承自 12-01/12-19 报告」。
- 外部状态是 2026-12-19 20:1x CST 时点读数，之后可能变化；`phoc #437` 目前无人类回复、#343 无维护者新裁决。
