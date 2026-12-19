# GTK GDK: wp_navigation_intent_v1 最小挂点（选项 B，本地 fork，未外发）

- 目标树：`~/src/gtk10010`（GTK 4.25.2，HEAD `856140ec`）。
- 补丁：`0001-gdk-wayland-add-wp-navigation-intent-v1.patch`。**r142 lane B 已整理为 `git format-patch` 形态**
  （`From:`/`Date:`/`Subject:`/`Signed-off-by:`，无 `Assisted-by:`；基于干净 `origin/main` `b1bd0fe6`），
  10 文件 / +347 行（9 个 C/头/meson 文件 +161 行 + vendored XML 186 行）。
  仅 `gdk/wayland/meson.build` 的 hunk 由 r134 fork 基线的 `@@ -126,6` 校正为 origin/main 的 `@@ -124,6`；
  其余 diff 字节不变。r134 原 unified diff 保留在 `preformat/`。
  `git apply --check` 对干净 `origin/main` worktree rc=0。
- 依据：`patches/upstream/wayland-navigation-intent-20261129/xdg-nav-v2.xml`（协议规范稿，接口 `wp_navigation_intent_manager_v1` / `wp_navigation_intent_v1`）；挂点分析 = `reports/gtk-nav-hook-surface-20261219.md`。

## 改动摘要

1. `gdk/wayland/protocol/navigation-intent-v1.xml`：vendored 规范稿副本（private proto，`gdk/wayland/meson.build` `proto_sources` 加 `navigation-intent` v1）。
2. `gdk/wayland/gdkdisplay-wayland.c/.h`：registry 回调绑 `wp_navigation_intent_manager_v1`（照 `wp_fractional_scale_manager_v1` 先例），display 结构存指针，dispose 销毁。
3. `gdk/wayland/gdksurface-wayland.c` + `gdksurface-wayland-private.h`：wl_surface 创建时建 per-surface `wp_navigation_intent_v1` 并 `add_listener`；销毁时先于 `wl_surface` 清理；`intent` 事件转成 `GdkSurface::navigation-intent` 信号；实现 `set_navigation_availability` vfunc。
4. `gdk/gdkenums.h`：公开 enum `GdkNavigationDirection` / `GdkNavigationAvailability`（Since 4.26）。
5. `gdk/gdksurface.h/.c` + `gdksurfaceprivate.h`：
   - 公开信号 `GdkSurface::navigation-intent(direction)`（`g_signal_new`）；
   - 公开函数 `gdk_surface_set_navigation_availability(surface, direction, availability)`（非 Wayland 后端 no-op vfunc）；
   - 内部 `gdk_surface_emit_navigation_intent()` 供 Wayland 后端发信号。

## 验证

见 `reports/gtk-nav-gdk-patch-20261219.md`。宿主机 meson + ninja 全量链接 `gtk/libgtk-4.so.1.2502.0` 通过（1673/1673）；`nm -D` 确认新符号导出。

## 零外发

未评论 issue、未发信、未 push、未开 MR、未碰设备；网络仅 `--wrap-mode=nodownload` 本地构建。
