# phosh !1563（GTK4 移植）重基 + 交叉编译 + 设备实测（2026-12-17）

## 数字结论

- 源：phosh main `006f8d0c`；MR !1563 head `666e85bb`（2024-10-30 开、最后更新 2026-05-09）；merge-base `5c7f725e`。
- MR 相对 base：**116 commits / 246 文件**；main 相对 base：**753 commits / 408 文件**；重叠 **88 文件**。
- 真 rebase 尝试：`git rebase --onto origin/main 5c7f725e` 在第 1 个 MR commit（`42d9ce12`）即于 `meson.build` 冲突；改为 **单次 merge（`--no-ff`）解冲突**，冲突 **28 文件 / 59 hunks**，全部解决，产出 merge commit `f8c0f997`（253 文件，+3414/-5385，未 push）。
- arm64 交叉编译：**PASS rc=0**（539 targets；`libexec/phosh` arm64 ELF，sha256 `9af151db…`；构建日志 `out/phosh-gtk4-1563-20261217/logs/ninja3.log`）。
- 设备实测（TB322FC，nested phoc headless，device-lock，只写 `/tmp`）：
  - **as-port（MR patch 原样）**：phosh 启动到 `Phosh ready after 0.36s`，随后协议错误退出：
    `wl_display.error(zwlr_layer_surface_v1, 1, "width 0 requested without setting left and right anchors")`
    （`set_size(0,0)` 发生在 `set_anchor` 之前；`run1` 截图空白）。退出码 1。
  - **本地 workaround（gtk4-layer-shell default size 0→200）**：运行满 12 s（timeout 终止 rc=137），`Phosh ready after 0.32s`，**无协议错误/Gtk-CRITICAL**，26 个 layer configure；`grim` 截图 720×1440 显示 GTK4 app grid（搜索栏 + 文本编辑器/文档查看器/文件/语音输入图标，215 KiB）。
- 外发：**未发送**；草稿 `out/phosh-gtk4-1563-20261217/DRAFT-phosh1563-comment.md`。

## 1. 重基与冲突

- 取源：`World/Phosh/phosh` main `006f8d0c` + `refs/merge-requests/1563/head` `666e85bb`，clone 在 `/home/xuqianhui/src/phosh1563`。未动上游/未 push。
- 冲突清单（28 文件 / 59 hunks）：
  - 核心：`src/activity.c(4) home.c(4) lockscreen.c(4) overview.c(5) main.c(1) layersurface.c(1) lockscreen-bg.c(1) quick-settings.c(1) settings.c(1) style-manager.c(1) swipe-away-bin.c(2) polkit-auth-prompt.c(2) top-panel.c(2) settings/channel-bar.c(5)`
  - UI/构建/测试：`src/ui/settings.ui(3) src/ui/channel-bar.ui(1) meson.build(1) debian/control(1) tests/test-activity.c(1) tests/test-overview.c(1)`
  - tools：`app-buttons(3) app-scroll(3) app-grid-standalone(2) custom-quick-settings-standalone(2) notify-blocks(2) notify-server-standalone(2) quick-settings-box-standalone(2) widget-box-standalone(1)`
- 裁决口径：端口相关取 MR（GTK4/libadwaita，如 `gtk_widget_compute_point`、`adw_carousel_*`、`gtk_css_provider_load_from_string`、`GtkGestureClick` 签名、`GtkRevealer`/`GtkStackPage` property child）；main 新增语义保留并适配 GTK4（如 `toplevel_to_activity` 的 existing activity/thumbnail 分支、1% 亮度步进、`audio-settings` 的 `PhoshChannelBar` 新命名；git 重命名 `gvc-channel-bar.*→channel-bar.*` 按 main 路径落盘）。

## 2. main 新增 GTK3 代码的 GTK4 适配（merge 后编译驱动）

编译首轮 `ninja1.log` 8 个失败目标，修复后全绿：
- `src/overview.c`：残留 `HdyCarousel`/`gtk_container_get_children`/`hdy_carousel_*`/`gtk_container_add`/`gtk_widget_destroy`/`gtk_widget_translate_coordinates` 旧签名 → `AdwCarousel` + GTK4 指针参数、`gtk_widget_unparent`。
- `src/status-icons-box.{c,h}`（main 新增）：原 GTK3 自定义 `GtkContainer` → 重写为 `GtkBox` 子类（保留 revealer 包装、按 priority 排序、spacing/align/append/remove API；**舍弃原按宽度裁剪分配逻辑**，是移植简化项）。
- `src/quick-setting-selection-row.{c,h}` + `src/ui/quick-setting-selection-row.ui`（main 新增）：`HdyActionRow`→`AdwActionRow`，`gtk_image_set_from_icon_name` 两参，`atk_*`→`GtkAccessible`。
- `src/thumbnail-overlay.c`：去掉 GTK4 不存在的 `gtk_widget_set_app_paintable`。
- `src/polkit-auth-prompt.c` + `src/ui/polkit-auth-prompt.ui`：main 的 `HdyAvatar` 分支迁到 `AdwAvatar`；`hdy_avatar_set_loadable_icon` 改为 `gdk_pixbuf_new_from_file` + `gdk_texture_new_for_pixbuf` + `adw_avatar_set_custom_image`。
- `src/lockscreen.c` + `src/ui/lockscreen.ui`：保留 main 的 `GtkGestureSwipe` 亮度手势（含 1% 步进、GTK4 width），移除被 main 删除的 zoom gesture 残留（否则绑空回调）；补 MR 的 `key_press_event_cb`、`AdwNavigationView` get-next-page。
- `src/ui/settings.ui`：按 main 新嵌套（外层 `box`→内层 `box_settings` + 独立 `box_bottom_half`）重建，同时保留 MR 的 GTK4 控件（`AdwClamp`、`GtkStackPage`、revealer child）。

## 3. 依赖与构建

- sysroot `/opt/elden/arm64-sid` 缺 `gcr-4`、`gnome-desktop-4`/`gnome-bg-4` 的 dev/runtime；从 Debian sid arm64 取 deb 解到 `/opt/elden/arm64-sid/tmp/phosh1563-prefix`（不改 sysroot 系统目录）：gcr-4/gck-2 4.4.1-3、gnome-desktop-4/gnome-bg-4 51.0-1。
- `gtk4-layer-shell`：按 MR wrap（`revision=main` + 4 文件 patch）由 meson subproject 构建；`libcall-ui v0.2.1`、`gvc 0a4eda0` 由 wrap 源码构建。
- 配置开关：`-Dtests=false -Dtools=false -Dlockscreen-plugins=false -Dquick-setting-plugins=false`（禁用依赖 papers/libecal 的 ticket-box 与 GTK3 残留插件；**插件未编译未实测**）。
- 完整配方：`out/phosh-gtk4-1563-20261217/README.md`；交叉文件 `arm64-cross.ini`；脱敏 diff `phosh1563-merge-vs-main.patch`。
- 已知未清项：共享 CSS 仍有 GTK3 属性 `-gtk-icon-effect`（4 条 Gtk-WARNING，不阻塞）；`phosh-polkit-auth-agent`/传感器等 WARNING 来自嵌套私有 dbus 无私有权，非端口崩溃。

## 4. 设备实测

环境：TB322FC 在线 Linux `7.4.0-rc6-debug-vk189`；uid 1001；device-lock 全程持有；nested **phoc headless**（`WLR_BACKENDS=headless WLR_RENDERER=pixman`，`XDG_RUNTIME_DIR=/tmp/phosh1563-run/xdg`）+ 私有 `dbus-run-session`；phosh 以 `-Dprefix=/tmp/phosh1563-run` 构建，bundle 自带 patched `libgtk4-layer-shell.so.0`（设备原库为未打 patch 的 1.3.0，同 soname 会被 LD_LIBRARY_PATH 覆盖）。

| run | layer-shell | 结果 | 证据 |
|---|---|---|---|
| run1 | MR patch（default size 0） | `Phosh ready 0.36s` → `width 0 requested without setting left and right anchors` → exit 1 | `out/.../device-logs-run1/logs/`（`phosh-wayland.log`, `phoc.log`） |
| run2 | 本地 workaround default 200 | 跑满 12 s（timeout rc=137），ready 0.32s，无协议错误/Gtk-CRITICAL，26 configure，截图 720×1440 app grid | `out/.../device-logs-run2/logs/`（`screen.png` 215 KiB） |

- run1 证实：**MR 对 gtk4-layer-shell 的「default size 200→0」改动在 phosh map 序列里先发 `set_size(0,0)` 再发 `set_anchor(...)`，被 phoc 判协议错误**（与 gtk!10010 note 2968855 记录的 width=0 问题是同族）。
- run2 证实：主界面（GTK4 app grid/搜索/图标）能在真实 phoc 上出图；**未验证**顶栏/锁屏/输入/交互/插件（本轮仅 headless 嵌套 + 截图）。
- 收尾：设备 `/tmp/phosh1563*` 已清；现役 phoc(143037)/phosh(143142) 仍在；device-lock 释放；`device-ctl who` 在线。

## 5. 外发评估（未发）

- 建议：在 phosh!1563 留一条简短 comment，给可复现结果（merge head `f8c0f997`、arm64 构建 PASS、设备 run1 的 width0 协议错误 + run2 workaround 出图）+ 交叉引用 GNOME/gtk!10010 note 2968855；内容不得宣称已完成全部端口（插件/顶栏/输入未验）。
- 草稿已备：`out/phosh-gtk4-1563-20261217/DRAFT-phosh1563-comment.md`；待用户确认后再发，发后按惯例写 `SENT.md` 并报备。

## 6. 下一步建议

1. 若继续本地推进：修 `PhoshLayerSurface` 在 map 中先设 anchors 再设 size（或重排 gtk4-layer-shell 发请求顺序），去掉 default 200 workaround；再验顶栏/锁屏/插件（补 papers/libecal 依赖后开 `lockscreen-plugins`）。
2. 再将 merge 拆成按例会审的 patch series（当前仅单 merge commit）；`status-icons-box` 的裁剪分配、CSS `-gtk-icon-effect`、插件均为剩余移植债。
