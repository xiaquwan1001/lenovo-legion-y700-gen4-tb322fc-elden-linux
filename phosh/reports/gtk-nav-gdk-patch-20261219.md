# GTK GDK wp_navigation_intent_v1 挂点最小 patch（2026-12-19，r134 lane A，未外发）

- 目标树：`/home/xuqianhui/src/gtk10010`（GTK 4.25.2，HEAD `856140ec`，本地 fork 非上游树）。
- 依据：规范稿 `patches/upstream/wayland-navigation-intent-20261129/xdg-nav-v2.xml`；挂点分析 `reports/gtk-nav-hook-surface-20261219.md`（选项 B）。
- 产物：`patches-userland/wayland-nav-gdk-20261219/0001-gdk-wayland-add-wp-navigation-intent-v1.patch`、同目录 `README.md`；
  构建日志与证据 `out/wayland-nav-gdk-20261219/`、`reports/artifacts/r134/A/`。

## 1. 改动文件与行数

补丁 = unified diff，10 文件，+347 / -0；其中代码面 9 文件 +161 行（满足 ≤300 行目标），vendored XML 186 行。

| 文件 | 行数 | 内容 |
|---|---|---|
| `gdk/gdkenums.h` | +29 | 公开 enum `GdkNavigationDirection`（back/forward）、`GdkNavigationAvailability`（unavailable/available），Since 4.26 |
| `gdk/gdksurface.c` | +61 | `NAVIGATION_INTENT` signal 槽 + `g_signal_new("navigation-intent", …, GDK_TYPE_NAVIGATION_DIRECTION)`；内部 `gdk_surface_emit_navigation_intent()`；公开 `gdk_surface_set_navigation_availability()`（调 `GdkSurfaceClass` vfunc，非 Wayland 后端 no-op） |
| `gdk/gdksurface.h` | +5 | 公开声明 `GDK_AVAILABLE_IN_4_26 gdk_surface_set_navigation_availability()` |
| `gdk/gdksurfaceprivate.h` | +6 | `GdkSurfaceClass` 增可选 vfunc `set_navigation_availability`；内部 emit 函数声明 |
| `gdk/wayland/gdkdisplay-wayland.c` | +9 | `NAVIGATION_INTENT_VERSION 1`；registry 分支绑 `wp_navigation_intent_manager_v1`；dispose `g_clear_pointer` 销毁 |
| `gdk/wayland/gdkdisplay-wayland.h` | +2 | 包含 `navigation-intent-v1-client-protocol.h`；`GdkWaylandDisplay` 存 manager 指针 |
| `gdk/wayland/gdksurface-wayland-private.h` | +1 | `display_server.navigation_intent` per-surface 指针 |
| `gdk/wayland/gdksurface-wayland.c` | +43 | `navigation_intent_intent` listener + add_listener（拿 `wp_navigation_intent_v1`，照 fractional_scale 形状）；创建；销毁按序（先于 `wl_surface_destroy`）；`set_navigation_availability` vfunc 调 `wp_navigation_intent_v1_set_availability` |
| `gdk/wayland/meson.build` | +5 | `proto_sources` 加 `navigation-intent`（stability=private, version=1） |
| `gdk/wayland/protocol/navigation-intent-v1.xml` | +186（新文件） | 规范稿副本（vendored private XML） |

公开面口径：
- 信号面：`GdkSurface::navigation-intent(direction)`（`g_signal_new`，参数类型 `GDK_TYPE_NAVIGATION_DIRECTION`），Wayland 后端收到 `wp_navigation_intent_v1.intent` 事件后经 `gdk_surface_emit_navigation_intent()` 发射。
- 反向 API：`gdk_surface_set_navigation_availability(surface, direction, availability)` → Wayland 后端 `wp_navigation_intent_v1_set_availability`；manager 不在时 no-op（不崩溃）。

## 2. 编译实测（宿主机 x86_64，零网络）

环境：`meson 1.10.1`、`ninja 1.13.2`、`gcc`、`wayland-scanner 1.24.0`。全部在 `--wrap-mode=nodownload` 下完成（本地 subprojects / packagecache）。

1. 协议 XML 严格扫描：
   ```
   wayland-scanner --strict client-header gdk/wayland/protocol/navigation-intent-v1.xml /tmp/nav-check.h
   ```
   → rc=0（`SCAN_OK`；该次输出未单独留档，主验见 `out/wayland-nav-gdk-20261219/` 最终编译日志与 `reports/artifacts/r134/A/`），生成 `wp_navigation_intent_manager_v1_get_navigation_intent` / `wp_navigation_intent_v1_set_availability` / `intent` listener 原型。

2. 配置：
   ```
   meson setup out/wayland-nav-gdk-20261219/build-host --wrap-mode=nodownload --force-fallback-for=fontconfig \
     -Dwayland-backend=true -Dx11-backend=false -Dbroadway-backend=false \
     -Dmedia-gstreamer=disabled -Dprint-cups=disabled -Dvulkan=disabled -Dintrospection=disabled \
     -Dbuild-tests=false -Dbuild-testsuite=false -Dbuild-demos=false -Dbuild-examples=false \
     -Ddocumentation=false -Dman-pages=false -Dscreenshots=false \
     -Dpango:build-testsuite=false -Dfontconfig:tests=disabled
   ```
   → rc=0；摘要：`wayland-backend=true`, `x11-backend=false`, `introspection=false`, `Testsuite=false`, subprojects glib/pango/wayland-protocols 启用。

3. 编译 + 链接：
   ```
   ninja -C out/wayland-nav-gdk-20261219/build-host -j8 gtk/libgtk-4.so.1.2502.0
   ```
   → rc=0，末行原始输出：
   ```
   [1673/1673] Linking target gtk/libgtk-4.so.1.2502.0
   ```
   以及前两轮分目标编译（同树；次要从读，未单独留档，主验为下方 1673/1673 全量链接日志）：`ninja -j8 gdk/wayland/libgdk-wayland.a` → rc=0（184/184）；`ninja -j8 gdk/libgdk.a` → rc=0（479/479）。`gdkenumtypes.h` 生成：
   ```
   #define GDK_TYPE_NAVIGATION_DIRECTION (gdk_navigation_direction_get_type())
   #define GDK_TYPE_NAVIGATION_AVAILABILITY (gdk_navigation_availability_get_type())
   ```
   改动文件无 compiler warning（日志中 warning 均为 subprojects/glib 与 wayland-protocols 既有）。

4. 符号导出验证（`nm -D`）：
   ```
   00000000004fe0e0 T gdk_navigation_availability_get_type
   00000000004fe060 T gdk_navigation_direction_get_type
   0000000000576bd0 T gdk_surface_set_navigation_availability
   ```

5. 阴性对照：
   - 系统 GTK 4.22.4（`/usr/lib/x86_64-linux-gnu/libgtk-4.so.1`）`nm -D` 无 `gdk_surface_set_navigation_availability`（ABSENT），对照新树导出该符号，确认符号来自本补丁而非环境。
   - 证据文件：`reports/artifacts/r134/A/negative-control.txt`。

完整日志：`out/wayland-nav-gdk-20261219/meson-setup.log`、`out/wayland-nav-gdk-20261219/ninja-gtk.log`；
`reports/artifacts/r134/A/{meson-setup.log,ninja-gtk.log,diffstat.txt,nm-navigation.txt,negative-control.txt,git-status.txt}`。

### 诚实边界 / SKIP 说明

- 初始配置遇两处**与本次改动无关**的环境问题，记录如下：
  1) 首次 `meson setup` 在 pango subproject 失败：`No host machine compiler for 'subprojects/pango/tests/cxx-test.cpp'`（顶层 `-Dbuild-testsuite=false` 时未 `add_languages('cpp')`，而 pango 自身 testsuite 默认开）→ 用 `-Dpango:build-testsuite=false` 解决。
  2) 第二次全量编译在 pango 1.59.1 编译期失败：`implicit declaration of function 'FcSortedFontSetMatch'`（系统 fontconfig 2.17 缺 2.19 API，pango `fontconfig_req='>= 2.17.0'` 未触发 fallback）→ 加 `--force-fallback-for=fontconfig` 用树内 subprojects/fontconfig 2.19 解决，之后 1673/1673 全绿。
- **未做运行时往返**：本 lane 只做编译/链接验证；未与实现了 `wp_navigation_intent_v1` 的合成器（phoc 原型）对跑，未验证 `intent` 事件真实收包与 `set_availability` 线上顺序。
- **未做**：arm64 交叉构建、gtk-doc/GIR 文档构建、单测（`build-tests=false`）；未对非 Wayland 后端（x11/broadway 被禁）做编译验证，但新增 vfunc 为可选、默认 no-op。
- 协议绑定对 version 用固定 `NAVIGATION_INTENT_VERSION 1`（规范稿 manager version=1）；未来上游升 version 需按先例改 `MIN(version, ...)`。

## 3. 零外发声明

本轮**未外发**：不评论 issue、不发信、不 push、不开 MR、不碰设备（无 ssh/adb），未改 `TASKS/**`、`INDEX.md`、`PITFALLS/**`、`versions/**`、`AGENTS.md`；网络仅本地构建（`--wrap-mode=nodownload`，无下载）。所有改动仅在本地 fork `~/src/gtk10010` 与本地报告/补丁目录。
