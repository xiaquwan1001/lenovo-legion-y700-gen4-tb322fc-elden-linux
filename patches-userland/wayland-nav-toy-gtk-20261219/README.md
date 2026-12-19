# nav-toy-gtk — wp_navigation_intent_v1 GTK4 toy client（本地，未外发）

用途：规范稿 `patches/upstream/wayland-navigation-intent-20261129/xdg-nav-v2.xml` 的最小 GTK4 客户端验证件
（协议实现名额的 1C）。**不改 GTK/GDK**：直接在 GDK 的 `wl_display` 连接上加 registry listener，
用 `gdk_wayland_surface_get_wl_surface()` 取窗口的 `wl_surface` 建 per-surface 对象。

## 内容
- `main.c`：3 页状态机（page 0 back=unavailable；page 1 back+forward=available；page 2 forward=unavailable），
  切页发 `set_availability(direction, availability)`；收 `intent(direction)` 改页并打日志。
- `build.sh`：`wayland-scanner` 从规范稿生成 `nav-client.h`/`nav-code.c`，`pkg-config gtk4 wayland-client` 编译到
  `out/wayland-nav-toy-gtk-20261219/nav-toy-gtk`。

## 运行
```sh
sh patches-userland/wayland-nav-toy-gtk-20261219/build.sh
WAYLAND_DISPLAY=wayland-0 out/wayland-nav-toy-gtk-20261219/nav-toy-gtk
```
无可识别合成器时 1.5 s 后日志 `manager=absent nav_object=unbound`（正常，不崩溃）；
有实现该协议的合成器时应看到 `compositor offers wp_navigation_intent_manager_v1` 与 `bound ...`。

## 已知未做
- 未与实现了 `wp_navigation_intent_v1` 的合成器对跑（需要 phoc 原型分支）。
- 未加 GTK/GDK 公开 API（那是选项 B 的 patch 工作，见 `reports/gtk-nav-hook-surface-20261219.md`）。
