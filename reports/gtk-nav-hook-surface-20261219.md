# GTK 侧 wp_navigation_intent_v1 挂点实证（2026-12-19，本地，未外发）

- 目的：回答 agx 2026-12-03 要的「toolkit 维护者会在哪挂」中的 GTK 一半（`reports/wayland-343-reconcile-toolkit-plan-20261219.md` §2.2）。
- 读取面：本机 GTK 树 `~/src/gtk10010/gtk`（`meson.build:2` = **4.25.2**，HEAD `856140ec`）；系统装 GTK **4.22.4**（`pkg-config --modversion gtk4`，toy 编译用）；
  `wayland-scanner 1.24.0`；规范稿 `patches/upstream/wayland-navigation-intent-20261129/xdg-nav-v2.xml`。
- 本章所有行号 = 本次实测锚点；未改上游树。

## 1. 既有机制（行号锚点）

| 层 | 文件:行 | 事实 |
|---|---|---|
| global 绑定 | `gdk/wayland/gdkdisplay-wayland.c:512` `gdk_registry_handle_global()`；同型分支 `wp_fractional_scale_manager_v1_interface` 在 :700–706，`wp_viewporter` :708–712 | 新协议只需加一个 `else if (match_global(...))` 分支 + 在 `GdkWaylandDisplay` 结构体存指针（`gdk/wayland/gdkdisplay-wayland.h:82` 结构、`:105` `wl_registry`、`:130` `fractional_scale` 先例） |
| per-surface 对象 | `gdk/wayland/gdksurface-wayland.c:1088` `gdk_wayland_surface_create_wl_surface()`：`wl_surface` 建好后，`:1101–1106` 若 `display_wayland->fractional_scale` 则 `get_fractional_scale(wl_surface)` + add_listener；`:1117` color surface 同法 | `wp_navigation_intent_v1` 的 per-surface 对象形状与 fractional-scale 一致：create 时 `manager_get_navigation_intent(wl_surface)` + listener |
| 销毁 | `gdk/wayland/gdksurface-wayland.c:1152–1162` `gdk_wayland_surface_destroy_wl_surface()`（按序 `g_clear_pointer` 销毁各 add-on，最后 `wl_surface_destroy`） | add-on 销毁点就在这 |
| 状态存放 | `gdk/wayland/gdksurface-wayland-private.h:27–40`（`struct _GdkWaylandSurface` 的 `display_server` 匿名 struct，现有 `fractional_scale`/`viewport`/`background_effect`/`color`） | 加 `struct wp_navigation_intent_v1 *navigation_intent;` + 可用性缓存 |
| 公开访问器 | `gdk/wayland/gdkwaylanddisplay.h:48,50` `gdk_wayland_display_get_wl_display/get_wl_compositor`；`gdk/wayland/gdkwaylandsurface.h:44` `gdk_wayland_surface_get_wl_surface` | toy client 已用这两条在**不改 GDK** 的前提下绑到同一 `wl_display`/`wl_surface` |
| 协议注册 | `gdk/wayland/meson.build` `proto_sources` 表（`gtk-shell` private、`pointer-gestures` unstable v1、`xdg-shell` unstable v6…） | 新协议未进系统 wayland-protocols 时只有 `private`（vendored XML，如 gtk-shell）或等上游；原型期 vendored 最省事 |
| 导航语义现状 | 全树 `KEY_Back` 仅 `gtk/gtkaccelgroup.c:1536`；无 back/forward 导航栈 API | GTK 核心只提供「消息原语」，历史栈在 libadwaita `AdwNavigationView` / app（WebKitGTK/Epiphany） |

## 2. 三个可选挂法（要问 GTK 维护者的就是这一个选择）

| 选项 | 位置 | 优点 | 代价 |
|---|---|---|---|
| **A. GDK 新事件** | `gdk/gdkevents.h` 增 `GdkEvent` 子类（现有 12 个：`:104–115`；`GDK_TOUCH_CANCEL` 先例 `:203`），投到 `GdkSurface` | 与既有事件分发（`gtk_main_do_event`）一致，`GtkWindow` 自动收 | 新 public event type 是 ABI 承诺，GTK4 中加枚举需小心；GDK 4.x 公开新事件类型前例少 |
| **B. `GdkSurface`/`GdkToplevel` 信号** | `gdk/wayland/gdksurface-wayland.c` 发 `g_signal_emit(surface, SIGNAL(navigation_intent), 0, direction)`；公开 API = `gdk_surface_set_navigation_availability(surface, dir, avail)`（或放 `GdkToplevel`） | 不扩 `GdkEventType`；公开面最小；能直接表达「客户端→合成器 availability」这个反向消息 | 需要定义 public enum（direction/availability）并写 gi 文档；`GdkSurface` 对 wayland 之外后端也要有合理 no-op |
| **C. 只留私有通道，上移至 GTK/libadwaita** | GDK 不做公开 API；由 `GtkWindow` signal（`navigation-intent`）或 `GtkStack`/libadwaita 自己设 availability | 对 GTK 核心侵入最小 | 其它 GTK 应用拿不到；WebKitGTK / libadwaita 各自重做 |

**本地倾向（不是替维护者拍板）**：**B**。理由：协议的反向消息（`set_availability`）需要公开 API 落脚点，A 只解决一方向；C 会让每个 app 重造。对象挂 `wl_surface`（`GdkSurface`），语义由上层决定 = 与规范稿 per-surface 口径一致（跨多 surface 的视图由上层广播同一状态）。

## 3. Toy client 实证（已编译 + headless 冒烟，无需改 GDK）

- 源码：`patches-userland/wayland-nav-toy-gtk-20261219/{main.c,build.sh,README.md}`；
- 构建：`sh patches-userland/wayland-nav-toy-gtk-20261219/build.sh` ⇒ `out/wayland-nav-toy-gtk-20261219/nav-toy-gtk`（`wayland-scanner` 从规范稿生成 `nav-client.h/nav-code.c`，`cc -std=c11 -Wall -Wextra` 0 warning）；
- 3 页状态机：page 0 back=unavailable / page 1 两者 available / page 2 forward=unavailable，切页即发 `set_availability`；收到 `intent` 改页并 `g_message`；
- 冒烟（`vscreen exec lob-render --transient`，headless sway，`WAYLAND_DISPLAY=wayland-0`）：
  `Wayland display, binding registry listener` → 1.5 s 后
  `post-start check: manager=absent nav_object=unbound` → 进程稳定存活到 timeout（rc=124 为 timeout，非崩溃）。
- **未做**：与实现了该协议的合成器对跑（需要 phoc 原型，见下）；输出「manager=present / nav_object=bound / 收到 intent」。

## 4. 下一步（GTK 侧，按序）

1. 在本地 fork（`~/src/gtk10010`）按选项 B 做最小 patch（目标 ≤300 行）：`gdkdisplay-wayland.c` 绑 global、`gdksurface-wayland.c` 建/销对象、`GdkSurface` 发信号 + `gdk_surface_set_navigation_availability()`、两个 enum、`meson.build` vendored XML 表项。
2. 用 phoc 原型/`!829` 侧发 `intent` 做真往返（先本地，不投递）；若本地起不了 phoc 全量，则接真机窗口（`ssh 192.168.7.1`）验证，仍需 vscreen。
3. 外发问询草稿（写文件、**不发**，等用户批）：GNOME GitLab issue 正文，三问 = ① A/B/C 选哪层；② availability 挂 surface 还是 window；③ 核心 GTK 还是 libadwaita；带 toy 链接/证据。
