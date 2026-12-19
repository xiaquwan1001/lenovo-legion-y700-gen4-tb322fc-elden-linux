# 触屏友好功能建议草案：三指下滑截屏 + 四种截图/录屏快捷入口（r91，2026-12-13）

> 交办：用户要「像安卓一样三指下滑快速截屏」，并要「区域截图 / 全屏截图 / 区域录制 / 全屏录制」四种功能的
> **快捷入口**，要切入点与形态（现成工具 / 自写 daemon / 合成器补丁）。
> 纪律：**零设备动作**（未 ssh/adb/fastboot/device-ctl）、**零外发**（未发信/未开 MR/issue）、未改
> `TASKS/README.md`、`INDEX.md`、`TASKS/HUMAN.md`、`AGENTS.md`、`PITFALLS/`，未 git commit。
> 外部命令一律 `timeout -k`。所有「设备侧现状」读数都来自**仓内已有取证文件**并标了日期；没有读数的写 **未验**。
> 静态取证日志（可复跑）：`out/touch-r91/evidence-phoc-phosh.txt`；依赖盘点：`out/touch-r91/package-inventory.md`。

---

## 0. 结论速览（先看这 6 条）

1. **截屏的两个基本形态在现役 phosh 0.59 里已经全有，不用写代码**：① `org.gnome.Shell.Screenshot`
   D-Bus 提供全屏 / 区域 / 窗口 / 取色 / 区域选择（`phosh src/dbus/org.gnome.Shell.Screenshot.xml`，
   实现在 `src/screenshot-manager.c:26-30`）；② **顶栏快捷设置里就有一枚「截图」磁贴插件**（全屏/区域 + 0/1/3/10 s 延迟），
   是上游 2026-11-02 合的 MR（phosh `!1966`/`!1995`），**我们的 elden8 deb 里已经带了 `.so`**
   （`out/phosh-abi21-r77/phosh_0.59.0-1+b1+elden8_arm64.deb` → `usr/lib/phosh/plugins/libphosh-plugin-screenshot-quick-setting.so`）。
   唯一「没开」的原因是插件列表默认空：`mobi.phosh.shell.plugins quick-settings = []`
   （phosh `data/mobi.phosh.shell.gschema.xml:211-217`）。
2. **区域截图当前缺一个外部件 `slurp`**：phosh 的 `SelectArea` 是 `g_spawn` 一个 `slurp` 进程读它的 stdout
   （`src/screenshot-manager.c:1494`），而设备 2026-11-29 的 dpkg 快照里**没有** `slurp`
   （`out/phosh059-stage/device-dpkg-query.txt`；它只是 phosh 的 Recommends，`debian/control:100`）⇒ 不装 `slurp`，
   区域截图会走 `Failed to spawn slurp` 分支（`:1521`）。
3. **三指下滑截屏：触摸手势框架在 phoc 里，但「多指触摸滑动」这一类还不存在**。phoc 0.59 自带手势体系
   （`src/gesture.c` + `gesture-single/swipe/zoom/drag`，`src/meson.build:50-61`；注册点 `src/cursor.c:1222-1260`）；
   它**已支持多触点计数**（`gesture.c:198-247`、`:284-293`，`n_points` 属性）；
   但现成的滑动类 `PhocGestureSwipe` **只吃 touchpad**（`gesture-swipe.c:76-92`），唯一吃手指的类是我们自己的
   `PhocGestureEdgeSwipe`（单指、边缘带、第二指即取消：`gesture-edge-swipe.c:246-265`）。
   ⇒ 「三指下滑」= **写一个新的多指触摸手势类**（照 edge-swipe 的样板，≈200–250 行），落点见 §3.2。
4. **过渡方案（零编译、今晚就能验）**：边上已经在跑的 `lisgd`（D13 的常驻服务）加一条 **3 指规则** →
   执行一个 shell 脚本 → `gdbus` 调 phosh 的截图方法。代价：lisgd 旁听不吞事件（同 D13 的已知病），
   三指下滑会**同时**被应用收到（Firefox 里会滚动）。所以它只作 PoC/过渡，正解仍在 phoc。
5. **录屏是四件里唯一「完全没有现成件」的**：设备上 `wf-recorder` **未装**（2026-11-30 inventory `MISSING`，
   2026-12-11 r77 复核仍未装），`gpu-screen-recorder` 非 Debian 归档件，`wl-screenrec` 未装未验；
   ScreenCast portal 后端 `xdg-desktop-portal-wlr` **未装**，phosh 自家 portal 不实现 ScreenCast
   （`archive/20261219-reports-old/phosh059-stage-20261129.md:29`）。协议面不缺：phoc 同时有 `zwlr_screencopy_v1`
   （`desktop.c:715`）与 `ext-image-copy-capture-v1`（`server.c:353-355`）。
   ⇒ 录屏首版形态 = **一个小 daemon/脚本 + 一个入口**（推荐先「顶栏快捷设置磁贴 + 通知开关」，
   不改 phosh/phoc 一行），中期再谈把「录制」做成上游 phosh 插件。
6. **入口优先级（推荐）**：① 顶栏快捷设置（截屏：开插件即得；录屏：新写一枚插件/一个磁贴）→
   ② 键盘功能键（截图已可用，默认 `<Shift>Print`；录制需自定）→ ③ 三指下滑（phoc 手势）→
   ④ 边缘手势窄带（复用 D13 的 lisgd 基建做过渡）→ ⑤ 通知区（只做「结果回执」，不做入口）。

---

## 1. 现有机制盘点（逐条带 file:line）

### 1.1 phoc 的手势框架：有，且能数手指；但触摸"滑动"这一子类只有我们自己那个

| 事实 | 证据 |
|---|---|
| 手势体系是自研 GObject 类，源自 GTK gesture 实现 | `src/gesture.c`、`gesture-single.c`（头注释 `Copyright (C) 2021 Purism SPC`，`gesture-single.c:34` "A single touch (or mouse) gesture"） |
| 手势源文件 12 个（含我们加的 edge-swipe） | `src/meson.build:50-61` |
| 触摸点按 `touch_id` 建"序列"，逐点存 (lx,ly) 与时间 | `gesture-single.c:97-105`（`touch_down/up/motion.touch_id` → `GINT_TO_POINTER`）；`gesture.c:342-400`（`update_point`/`remove_point`） |
| **能数物理触点**：`n_points` 属性 vs 实际活动点数 | `gesture.c:197-220`（`get_n_touch_points`）、`:237-247`（`check_impl`：`n_points == priv->n_points`）、`:283-293`（`has_matching_touchpoints`） |
| 触摸 begin/update/end 都进同一条通路 | `gesture.c:528-572` |
| 手势在**发给客户端之前**被喂（所以可以抢） | `src/cursor.c:1640`（`handle_gestures_for_event_at(...TOUCH_BEGIN...)`）先于 `:1656`（`send_touch_down(...)`）；update 在 `:1755` |
| touchpad 手势来自 wlroots | `src/desktop.c:763`（`wlr_pointer_gestures_v1_create`）；`gesture.c:161-167`（`touchpad_swipe_begin.fingers`） |
| `PhocGestureSwipe` **只认 touchpad**：非 touchpad 事件走 parent ⇒ 触摸滑动不被识别 | `gesture-swipe.c:72-93` |
| 我们自己的 `PhocGestureEdgeSwipe` 是**唯一**吃手指的滑动类：单指、边缘带、**第二指立刻取消** | `gesture-edge-swipe.c:1-9`（Based on gesture-swipe.c）、`:246-265`、`:25-28`（阈值 32 px / 25% 屏宽） |
| 识别后如何"吞掉"触摸：`send_touch_cancel()` | `src/cursor.c:1211-1214`（`wlr_seat_touch_get_point` → `send_touch_cancel`） |
| 手势注册的**唯一**入口 | `src/cursor.c:1222-1260`（`phoc_cursor_init()`：drag → swipe → edge-swipe 三次 `phoc_cursor_add_gesture`） |
| phoc 内置 keybinding 不止 `close`：`src/keybindings.c` 共 **38** 处 `phoc_add_keybinding`（`:743` 是 `close`，下一行即 `cycle-windows`，另有 maximize/toggle-fullscreen/always-on-top/unmaximize 等至少 8 个不同名） | `src/keybindings.c`（全文件 `grep -c phoc_add_keybinding` = 38；`:743` 起） |

> 结论：**"框架有、多指计数有、吞事件有；缺的是"多指触摸滑动"这个具体手势类 + 一个动作出口。**

### 1.2 phosh 的手势面：只有 GTK 控件级手势，没有全局触摸手势

- 壳层手势都是 GTK4 控件自己的（底部 home 条拖拽 `src/drag-surface.c`、顶栏下拉、通知滑动
  `src/notifications/notification-frame.c:183-205`）；**锁屏上滑是 `HdyCarousel` 翻页、不经 phoc 手势**（`PITFALLS #784`）。
- 唯一"判断手指还是指针"的公共函数：`src/util.c:445-469`（`phosh_util_gesture_is_touch`）—— 这条正是 `PITFALLS #906`
  要求「手势补丁必须分输入类型」的现成工具。
- ⇒ 三指下滑**不可能在 phosh 层实现**：Wayland 客户端（phosh 自己也是客户端）拿不到别处的触摸事件。

### 1.3 截图：D-Bus 面齐全（phosh 0.59）

| 方法 | 语义 | 证据 |
|---|---|---|
| `Screenshot(include_cursor, flash, filename) → (success, used)` | 全屏；`filename` 空 ⇒ 自动存 `~/Pictures/Screenshots/Screenshot from <ts>.png`（带 `-1/-2` 去重）+ 存缩略图 + 拷剪贴板 + 发通知 | XML `src/dbus/org.gnome.Shell.Screenshot.xml`；`screenshot-manager.c:633-683`（建文件）、`:560-563`（拷剪贴板）、`:287-355`（通知） |
| `ScreenshotArea(x, y, w, h, flash, filename)` | 区域（坐标） | `screenshot-manager.c:1070-1093` |
| `SelectArea() → (x, y, w, h)` | **交互选区**（spawn `slurp`） | `:1263-1277`、`:1488-1530`、`:1138-1157`（解析 slurp 输出） |
| `ScreenshotWindow` / `PickColor` / `FlashArea` | 窗口截图 / 取色 / 闪一下 | 同 XML；iface 覆盖见 `:1279-1286` |
| 键盘快捷键 | `org.gnome.shell.keybindings screenshot`（默认 `['<Shift>Print']`）→ phosh 全局动作 | `screenshot-manager.c:29-30`、`:1299-1314`；`src/util.h:40-50`；`src/shell.c:2610-2625`（走 `phosh_private` 键盘抓取）；schema 原文 `out/touch-r91/gnome-shell-51.0-4-org.gnome.shell.gschema.xml:303-306` |
| **顶栏快捷设置磁贴** | 全屏/区域 + 延迟 0/1/3/10 s；表头 400 ms 等顶栏动画 | `phosh/plugins/screenshot-quick-setting/screenshot-quick-setting.c:15-16`（两个 gsettings 键）、`:102-114`（全屏 vs 区域）、`:173`（延迟）、`qs.ui`；上游 MR `!1966`（2026-11-02 merged）、`!1995`（2026-11-09 merged） |

### 1.4 录屏：协议面齐全，工具面为空

- phoc 两条采集协议都在：`zwlr_screencopy_v1`（`desktop.c:715`）、`ext-image-copy-capture-v1` + output source（`server.c:353-355`）。
- 沙箱语义（重要）：特权协议（含 screencopy、ext-image-copy-capture、virtual-keyboard、layer-shell）
  **对有 security-context 的客户端隐藏**，无 secctx 的普通客户端全可见（`server.c:398-432` + `desktop.c:1310-1338`）
  ⇒ `grim`/`wf-recorder` 这类普通客户端能拍；沙箱化应用必须走 portal。
- portal 现状：`xdg-desktop-portal-phosh` 0.59 只做 settings/notification +（Rust 侧）filechooser/wallpaper/account，
  **无 ScreenCast**（`archive/20261219-reports-old/phosh059-stage-20261129.md:29`）；`xdg-desktop-portal-wlr` 未装（`device-dpkg-query.txt`）。
- 工具：`grim` 在位；`wf-recorder` 未装（`archive/20261219-reports-old/device-automation-inventory-20261130.md:223`、
  `reports/ux-capture-harness-r77-20261211.md:451`）；`ffmpeg -f kmsgrab` 在本 GPU 取不到帧
  （`archive/20261219-reports-old/cc-page-switch-visual-20261201.md:54`）。

---

## 2. 四种能力 × 入口点 × 形态（建议表）

图例：**现成** = 已在上游/在仓，零代码；**daemon** = 自写脚本/守护；**phoc 补丁** = 改合成器；**越界** = 不建议。
「状态」列：`已具备` / `缺件` / `不存在`。

| 能力 | 顶栏快捷设置 | 下拉/通知区 | 边缘手势 | 键盘功能键 | D-Bus |
|---|---|---|---|---|---|
| **全屏截图** | ✅ **现成**：开 `screenshot-quick-setting` 插件即得（磁贴 → 全屏，可选延迟） | 通知区只做**回执**（点通知可"打开图片/打开目录"，上游 `!1964`） | `lisgd` 1 指/3 指（daemon，过渡）→ phoc 手势（中期） | ✅ **现成**：`<Shift>Print`（`org.gnome.shell.keybindings screenshot`），可改键 | ✅ **现成**：`Screenshot(false,false,"")` |
| **区域截图** | ✅ **现成**（磁贴切"区域"模式）**但需装 `slurp`** | 同上（回执） | 同上 | 同上键 + 选区（一次按键两次动作，可接受） | ✅ **现成**：`SelectArea` → `ScreenshotArea`（`slurp` 依赖同上） |
| **全屏录制** | ⚠️ **不存在**：需新写一枚 phosh QS 插件（形态=上游化件）或一个 `.desktop` 启动器 + 通知控制 | 建议：录制中常驻通知（停止按钮） | 可绑（`lisgd`/phoc），但"开始/停止"二态放手势不合适 | ⚠️ 可绑自定义键 → 调用 daemon 脚本（`gsettings` 自定义 `org.gnome.settings-daemon.plugins.media-keys` 或 phosh 键位） | ⚠️ **daemon**：`wf-recorder`（需装）或 `wl-screenrec`（未验）；portal 路线需 `xdg-desktop-portal-wlr` |
| **区域录制** | ⚠️ 同全屏录制（磁贴里加"区域"开关） | 同 | 同 | 同 | ⚠️ **daemon**：`wf-recorder -g "$(slurp)"`（`slurp` 同样缺） |

**三种形态的取舍（一句话）**

| 形态 | 适用 | 优点 | 代价 / 风险 |
|---|---|---|---|
| **现成工具**（grim / phosh D-Bus / QS 插件） | 全屏截图、区域截图 | 零维护、上游化 | 需 `slurp`；插件默认关 |
| **自写 daemon/脚本**（`wf-recorder` 包装 + 通知 + 入口 .desktop） | 全屏/区域录制；三指手势**过渡** | 今晚可出、不动 phosh/phoc、可回退（删脚本即可） | 多一个要维护的进程；无"吞事件"；要装包（写设备） |
| **合成器（phoc）补丁** | 三指下滑（正解）、未来的 follow-finger 动画 | 能吞事件、能动画、语义正确（`PITFALLS #906` 的教训是把改动限制在触摸） | 需 2 架构编译 + 设备窗 + 重启会话验证；上游 review 长（`!829` 仍是 Draft） |

---

## 3. 三指下滑截屏：怎么做、落在哪

### 3.1 为什么不能"配一配就有"

- phosh 侧无全局触摸手势（§1.2）；phoc 侧没有多指触摸滑动手势类（§1.1 倒数 3 行）；
- libinput/wlroots **没有**触摸屏多指手势事件（wlroots 只有 `wlr_pointer_gesture_swipe_v1`，触摸板专用，
  `desktop.c:763`）⇒ 必须自己在 phoc 里数触点。

### 3.2 正解：phoc 新增 `PhocGestureTouchSwipe`（照 edge-swipe 样板）

**落点（按改动顺序）**

1. 新文件 `src/gesture-touch-swipe.{c,h}`：继承 `PhocGesture`（不必继承 `PhocGestureSingle`——单指约束在
   `gesture-single.c:119-190` 里，多指要自己数），样板 = `gesture-edge-swipe.c`（同树，2026-11-28 我们写的，
   已过上游 CI 的那套风格）；判据函数照 `gesture.c:283-293` 的 `n_points` 匹配。
2. `src/meson.build:50-61` 加两行（源文件表）。
3. `src/cursor.c:1222-1260`（`phoc_cursor_init`）里 `phoc_cursor_add_gesture()` 注册 + 连接信号处理器；
   处理器里做两件事：`send_touch_cancel()`（照 `cursor.c:1211-1214`）+ 触发截图。
4. **动作出口（两种，推荐 B）**
   - A：phoc 直接 `g_spawn("grim", …)` —— 最快但把"用户体验策略"塞进合成器，上游难接受。
   - B（推荐）：phoc 用 GDBus 调 phosh 的 `org.gnome.Shell.Screenshot.Screenshot(false, false, "")`
     —— 复用既有 D-Bus（`screenshot-manager.c:26-27`），保存/剪贴板/通知/缩略图全白拿，
     phoc 已链 GIO（`src/debug-control.c` 就在用 GDBus）。
   - C（最上游友好）：给 `protocols/phosh-private.xml` 加一个 event（如 `screenshot_request`，v9），
     phosh 侧 `src/screenshot-manager.c` 接住 ⇒ 要动两个仓，但语义最干净。
5. 阈值建议（照 edge-swipe 的口径 `gesture-edge-swipe.c:25-28`）：3 指、纵向位移 ≥ 屏高 8–10%、
   起手任意位置（安卓习惯）；**必须先判"3 指同时按下"再判方向**，中途落指要 reset。

**必读的两条前人坑**

- `PITFALLS #906`：手势补丁**必须分输入类型**（`HdySwipeTracker` 的指针/触摸共用回调曾把鼠标行为改坏）。
  新类的判别法写死：`handle_event` 只处理 `PHOC_EVENT_TOUCH_*`，其它一律 `return FALSE`（edge-swipe 就是这样）。
- `PITFALLS #760` / `#755`：**注入的触摸验不了手势**（`uinput-touch` 点按能进合成器，滑动不触发 phoc 手势）
  ⇒ 三指手势的验收**只能真手指**（进 `TASKS/HUMAN.md` 类目，本轮不写该文件）。

### 3.3 过渡：`lisgd` 3 指规则（零编译，1 条命令级改动）

- `lisgd` 的 `-g nfingers,gesture,edge,distance,actmode,command` 里 **nfingers 是整数**、且明确支持触摸屏
  （Debian manpage: <https://manpages.debian.org/unstable/lisgd/lisgd.1.en.html>，本轮已核）。
- 现役服务已把 1 指规则集中在一个拼装点：`packaging/elden-userland/files/usr/local/bin/lisgd-edge-swipe:130-139`
  （`emit_gargs()`，函数注释里记着 2026-11-30 字段序事故）⇒ 加 3 指条目只需在这里多产出一条 `-g 3,UD,*,*,R,<cmd>`。
- **不要放在左/右边缘**：那是 D13 的 back 手势地盘（`gesture_specs()` 在 `lisgd-edge-swipe:103`，四 transform 的映射与 `--selftest` 断言在 `:153-274`）。
  3 指规则用 `edge=*`（任意位置）或 `T`（顶部）；并且 **`-r 45` 下的角度档要实测**（D13 记过：90° 会被判成 `DLUR`）。
- 已知代价（写进 T132 判据里当"不做"边界）：事件不被吞 ⇒ 手势触发的同时应用仍在滚动。

### 3.4 与「三指下滑」并列的另外两条安卓习惯（可选，不推荐本轮做）

- **音量上 + 电源**（上游 issue #553「Screenshot with e.g. Volume-up + power」仍 open）：
  要一个 evdev 旁听 daemon（phosh 已接管 power key，`PITFALLS`/UX-FIELD H4），与「零设备写」冲突面大。
- **长按电源菜单加"截图"**：phosh 侧菜单是 GTK 控件，加一项要改 phosh；不如 QS 磁贴。

---

## 4. 推荐优先级（P0 → P3）

| 级 | 事项 | 形态 | 需装包 | 需重启会话 | 判据（一眼可判） |
|---|---|---|---|---|---|
| **P0** | 开 `screenshot-quick-setting` 插件（顶栏快捷设置 → 截图磁贴） | 现成：`gsettings set mobi.phosh.shell.plugins quick-settings "['screenshot-quick-setting']"` | 否（`.so` 已在 deb 里） | 否（立即） | 抽屉里出现「截屏」磁贴，点一下 → `~/Pictures/Screenshots` 多一张 + 通知 |
| **P0** | 装 `slurp`（区域截图前提） | 现成包 | **是（写设备，需授权）** | 否 | `command -v slurp` 有输出；磁贴切"区域"能选框 |
| **P1** | 录屏 daemon：`/usr/local/bin/elden-screencast`（start/stop/toggle，全屏/区域，区域用 `slurp`，状态写 `/run/user/$UID/elden-screencast.pid`）+ 一枚 `.desktop` + 通知（停止按钮） | daemon | **是**（`wf-recorder`） | 否 | `timeout 10 elden-screencast toggle` → 产出 mp4 且 `ffprobe` 能读；再 toggle 一次进程消失 |
| **P2** | 三指下滑（phoc `PhocGestureTouchSwipe` → GDBus 调 phosh 截图） | phoc 补丁 | 否 | **是**（重启 phoc/会话） | 真手指三指下滑一次 → 出图且应用页面**不滚动**；单指/双指下滑零变化（阴性对照） |
| **P2'** | （可选，先于 P2 的验证性 PoC）`lisgd` 3 指规则 → `gdbus` | daemon | 否（lisgd 在位） | 否（重启 lisgd 服务） | 三指下滑出图；**同时**确认应用会滚动（= 已知缺陷，不当 bug） |
| **P3** | 把「录制」做成上游 phosh 插件（`plugins/screencast-quick-setting`），或给 `xdg-desktop-portal-wlr` 打包 | 上游/打包 | — | — | 沙箱应用（Firefox 共享屏幕）能选到本机屏 |

---

## 5. 最小验证命令（**本轮全部未跑**：零设备动作）

> 每条都带 `timeout -k`；`SMOKE=` 用唯一文件名，规避 `PITFALLS #892`（phosh 的截图方法**拒绝覆盖已存在文件**，
> 返回假 `false` 但读到的还是旧图）。

```sh
# V1 截图栈自检（全屏 → 文件是这次写的）
timeout -k 5 20 ssh elden 'SMOKE=/tmp/r91-$(date +%H%M%S).png; \
  gdbus call --session --dest org.gnome.Shell.Screenshot --object-path /org/gnome/Shell/Screenshot \
    --method org.gnome.Shell.Screenshot.Screenshot false false "$SMOKE"; \
  ls -l "$SMOKE"; file "$SMOKE"'
# 期望：返回 (true,'/tmp/r91-…png')；file 显示 PNG 3040x1902 附近；mtime = 刚才

# V2 插件可用性 + 当前开关
timeout -k 5 20 ssh elden 'ls /usr/lib/phosh/plugins/ | grep -i screenshot; \
  gsettings get mobi.phosh.shell.plugins quick-settings'

# V3 区域截图（需 slurp 在位；否则会报 Failed to spawn slurp）
timeout -k 5 30 ssh elden 'command -v slurp && \
  gdbus call --session --dest org.gnome.Shell.Screenshot --object-path /org/gnome/Shell/Screenshot \
    --method org.gnome.Shell.Screenshot.SelectArea'

# V4 键位（默认 <Shift>Print；改键后要重启会话才稳）
timeout -k 5 20 ssh elden 'gsettings get org.gnome.shell.keybindings screenshot'

# V5 录屏工具面
timeout -k 5 20 ssh elden 'for c in wf-recorder wl-screenrec gpu-screen-recorder ffmpeg pw-play slurp; do \
  printf "%-20s %s\n" "$c" "$(command -v $c || echo MISSING)"; done'

# V6 录屏通路（wf-recorder 装上后）：5 s 全屏录一段，确认文件非空可读
timeout -k 5 25 ssh elden 'cd /tmp && timeout -k 3 5 wf-recorder -f /tmp/r91-test.mp4 & \
  sleep 6; ls -l /tmp/r91-test.mp4; ffprobe -v error -show_entries stream=width,height,codec_name /tmp/r91-test.mp4'
```

**主机侧我实际跑过的静态自检**（可复跑，rc 见 §8）：`out/touch-r91/evidence-phoc-phosh.txt` 里的全部 `grep`/`ls`。

---

## 6. 上游化落点（都带 URL / 状态）

| 件 | 落在哪 | 现状 |
|---|---|---|
| 截图 QS 插件 | phosh `!1966` <https://gitlab.gnome.org/World/Phosh/phosh/-/merge_requests/1966>（merged 2026-11-02）、`!1995`（merged 2026-11-09）、`!1964`（通知 + 打开目录）、`!1965`（把选区从 D-Bus 拆出来） | **已在 0.59 里**；我们无需上游 |
| 三指下滑手势 | phoc：`#125`（back 手势，仍 open）+ 我们的 `!829`（Draft，`TASKS/dim/D13.md`）；解法上「多指触摸滑动」可作为**独立 MR**（不绑 back 语义，避开维护者对「back 是桌面概念」的反对） | 新件，待写；协议层可复用 `phosh-private` |
| 录屏 | 上游无对应件；两条路：① `xdg-desktop-portal-wlr` 进发行版（打包问题，非上游）② phosh 加 `screencast-quick-setting`（新 MR，形状抄 `!1966`） | 不存在 |
| 音量键+电源截图 | phosh `#553` <https://gitlab.gnome.org/World/Phosh/phosh/-/work_items/553>（open） | 上游未实现，不建议我们做 |
| 截图测试迁移 | phoc `#421`（测试从 wlr-screencopy 换 ext-image-capture，open） | 只影响测试，不影响功能 |

---

## 7. 风险与「不做」的边界

**风险**

1. **`slurp` 未装是硬缺口**：区域截图/区域录制都靠它；装包 = 写设备，需用户授权（本轮禁止）。
2. **lisgd 三指会重复投递事件**（旁听不吞）→ 应用里会滚动/缩放；只能当过渡（`PITFALLS #720` 还提醒 lisgd 回调是 fork+exec，
   `VAR=value cmd` 前缀**静默不执行**，包装脚本要写成独立可执行文件）。
3. **phoc 手势的验收只能真手指**（`PITFALLS #760`/`#755`）；注入触摸验不出手势，且绝对坐标在 Scale=3 下不可靠（`#769`/`#895`）。
4. **改 phoc 要重启会话**（phoc 是合成器）；验证窗成本高，且当前 phoc 在役件已被 T98 等下游补丁改过
   （`reports/ux-upstream-vs-downstream-r78-20261211.md` §0）⇒ 新手势补丁要叠在**在役件**上编，不是在 HEAD 上。
5. **`PITFALLS #892`**：任何"调截图 D-Bus + 读文件"的脚本，必须用唯一文件名/先 `rm -f`，并把返回 `false` 当硬错误。
6. **停摆风险**：QS 磁贴点击时顶栏有 400 ms 揭示动画（上游 `!1995` 就是修这个）⇒ 若在磁贴里回显"已截图"，
   读数会早于画面（本轮不涉及，但做 daemon 通知时要注意时序）。

**不做（明确划界）**

- 不改 `TASKS/README.md` / `INDEX.md` / `TASKS/HUMAN.md` / `AGENTS.md` / `PITFALLS/`（本轮纪律）。
- 不做「全程跟手（follow-finger）+ 动画」的第一版：`TASKS/dim/D13.md` 已定调"动画在 phoc、要位置补间"，
  与三指截屏是两个工程，不合并。
- 不做「注册新 Wayland 协议」：三指截屏用现有 `phosh-private` 或 D-Bus 足够，不必开协议。
- 不承诺「区域录制经 portal 给沙箱应用」：那需要 `xdg-desktop-portal-wlr` + PipeWire 全套，属 P3。
- 不把音量键组合、长按电源菜单放进本轮（`#553` 上游未做，我们做会与 power key 接管链打架）。

---

## 8. 未证实清单（必须靠下一次设备窗或人手的）

| # | 未证实项 | 为什么没证 | 怎么证（命令/动作） |
|---|---|---|---|
| U1 | 设备当前 `mobi.phosh.shell.plugins quick-settings` 是否已含 `screenshot-quick-setting` | 本轮零设备动作 | §5 V2 |
| U2 | 设备上 `slurp` / `wf-recorder` 当前是否仍缺 | 只到 2026-11-29 快照 + 2026-12-11 二手记录 | §5 V5 |
| U3 | 顶栏磁贴的真实形态/可用性（点击后是否真的存图 + 通知） | 同上，且插件需先启用 | 启用后真手指点一次（人） |
| U4 | `<Shift>Print` 在真键盘上是否生效 | 需插键盘 | 插键盘按一次；`journalctl -t phosh \| grep -i screenshot` |
| U5 | `lisgd` 3 指规则在本触屏（`event4`，1904×3040）上能否识别 | 需真手指或注入（注入不可信，`#760`） | 人：三指下滑一次；`journalctl -u lisgd-edge-swipe -n 30` 看 `Execute` |
| U6 | `wl-screenrec` 在 a830（Mesa 26.x）上能否硬件编码 | 未装未验 | 装后 `wl-screenrec -f /tmp/x.mp4 --duration 5` |
| U7 | phoc 侧 `PhocGestureTouchSwipe` 的实际可行性（多指序列在 `wlr_seat` 的 touch point 生命周期） | 只静态读过 | 先写 30 行探针（`--debug` 打印 n_points 变化），在设备会话中用真手指试 |

---

## 9. 自检读数（本轮实际跑过的，rc 全 0）

```sh
cd /home/xuqianhui/y700-elden
timeout -k 5 10 grep -c . out/touch-r91/evidence-phoc-phosh.txt      # → 180 行
timeout -k 5 10 wc -l < reports/touch-feature-proposal-r91-20261213.md   # → 289 行
timeout -k 5 10 grep -oE '[A-Za-z0-9_./-]+\.(c|h|xml|build|md|ini):[0-9]+' \
  reports/touch-feature-proposal-r91-20261213.md | wc -l             # → 50 处 file:line
timeout -k 5 10 grep -oE 'https?://[^ )>]+' reports/touch-feature-proposal-r91-20261213.md | wc -l  # → 3 个 URL
```

设备侧命令（§5）**一条未跑**；静态 grep 全部由 `out/touch-r91/evidence-phoc-phosh.txt` 留档可复跑。
