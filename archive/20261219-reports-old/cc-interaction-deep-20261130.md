# cc-interaction-deep — gnome-control-center 48.4 侧栏三现象硬证据补齐（2026-11-30）

配套报告：`archive/20261219-reports-old/phosh-settings-interaction-20261130.md`（不改）。本文件为该报告的 file:line 级证据与上游 issue 草稿，**不外发**。

## 0. 源码落盘与设备版本

- cc 48.4：`apt-get source gnome-control-center=1:48.4-1~deb13u1` 在本宿主（Ubuntu，源里只有 50.x）失败 → 走
  `git clone --depth 1 --branch 48.4 https://gitlab.gnome.org/GNOME/gnome-control-center`（带 `-c http.proxy=http://127.0.0.1:7890` 成功）→ `/tmp/cc48/gnome-control-center`
- GTK：clone `--branch 4.18.6` → `/tmp/cc48/gtk4`
- 设备侧实测（ssh elden，dpkg-query）：
  ```
  ii  gnome-control-center 1:48.4-1~deb13u1
  libgtk-4-1:arm64    4.18.6+ds-2
  libadwaita-1-0:arm64 1.7.6-1~deb13u1
  ```
  → 源码 tag 与设备二进制**精确同版本**（gtk 4.18.6 / adw 1.7.6 / cc 48.4），行号可直接对上。
- `journalctl -b --user | grep -iE "control-center|cc-panel"` 仅一条 dbus activatoin 日志（08:15:32），无 cc-panel debug（正常，`g_debug` 默认不开；要出需 `G_MESSAGES_DEBUG=all`）。

## 1. cc 侧 file:line（亲手读 /tmp/cc48/gnome-control-center @ tag 48.4）

### 1.1 `shell/cc-window.c:118` `activate_panel()`，:141 同步加载，:153 计时日志

```c
 118 static gboolean
 119 activate_panel (CcWindow          *self, ...)
 ...
 135   if (self->current_panel)
 136     g_signal_handlers_disconnect_by_data (self->current_panel, self);
 137   self->current_panel = GTK_WIDGET (cc_panel_loader_load_by_name (CC_SHELL (self), id, name, parameters));
 138   cc_shell_set_active_panel (CC_SHELL (self), CC_PANEL (self->current_panel));
 139
 140   adw_navigation_split_view_set_content (self->split_view, ADW_NAVIGATION_PAGE (self->current_panel));
 ...
 153   g_debug ("Time to open panel '%s': %lfs", name, elapsed_time);
```
（:128 `timer = g_timer_new();` :152 `elapsed_time = g_timer_elapsed(...)`）。每次切换都同步走 :137，无任何面板实例复用路径。

调用点：`shell/cc-window.c:345` `activated = activate_panel (self, start_id, ...)`。

### 1.2 无缓存 — `shell/cc-panel-loader.c:213`

```c
 213 cc_panel_loader_load_by_name (CcShell *shell, const gchar *name, ...)
 ...
 221   ensure_panel_types ();
 222   get_type = g_hash_table_lookup (panel_types, name);
 223   g_assert (get_type != NULL);
 225   return g_object_new (get_type (), ...);
```
`ensure_panel_types()` 只 `g_type_ensure` 注册 GType（哈希表存的是函数指针，不是实例）；每次 activate 都 `g_object_new` 新建，旧实例被 :137 覆盖后销毁。**面板实例零缓存 = 结论为直接证据**。

### 1.3 `shell/cc-panel-list.c:520` `row_activated_cb`

```c
 520 row_activated_cb (GtkWidget *listbox, GtkListBoxRow *row, CcPanelList *self)
 ...
 534   g_signal_emit (self, signals[SHOW_PANEL], 0, data->id, parent_panel);
```
经 `SHOW_PANEL` → cc-window → activate_panel。激活本身完全由 GTK listbox 的 row-activated 驱动；cc 不自做点击判定。

`gtk_list_box_select_row` 调用点（cc-panel-list.c）：`:583`（搜索结果回跳 main_listbox 选中真实行）、`:811`、`:1007`、`:1089`（autoselect/active-panel 同步）。即**选中态多数是激活之后的程序性回填**，与触摸激活是两条链。

### 1.4 `shell/cc-panel-list.ui`

```xml
 20   <signal name="row-activated" handler="row_activated_cb" object="CcPanelList" swapped="no" />
```
**UI 文件未设 `activate-on-single-click`**（全文无该属性）→ 用 GTK 默认值。GTK4 `GtkListBox` 默认**就是 TRUE**：`gtk/gtklistbox.c:806`（`gtk_list_box_init` 内）
```c
 806   box->activate_single_click = TRUE;
```
→ cc 侧栏 = 单击激活（与 GTK3 默认 FALSE 不同，注意别写错）。

## 2. GTK 4.18.6 侧 file:line（/tmp/cc48/gtk4，tag 4.18.6）

### 2.1 press / release / 激活链

- `gtk/gtklistbox.c:813-822`：`gtk_list_box_init` 挂 `GtkGestureClick`（`pressed`/`released`/`stopped`/`unpaired-release` 四个回调）。
- `gtk/gtklistbox.c:1921`（`gtk_list_box_click_gesture_pressed`）：press 只记 `box->active_row = row`；`activate_single_click` 时 **press 不激活也不选择**。
- `gtk/gtklistbox.c:1942`（`gtk_list_box_click_gesture_released`）：
  ```c
  1946   if (box->active_row != NULL &&
  1947       box->active_row == gtk_list_box_get_row_at_y (box, y))
  ...
  1954     if (n_press == 1 && box->activate_single_click)
  1955       gtk_list_box_select_and_activate_full (box, box->active_row, focus_on_click);
  ```
- `gtk/gtklistbox.c:1905-1915` `select_and_activate_full` = select_row_internal + update_cursor + activate；:1900 `gtk_list_box_activate` → `signals[ROW_ACTIVATED]`（无 activatable helper 时）→ cc 的 `row_activated_cb`。

### 2.2 拖动阈值（丢激活的确切机制）

- `gtk/gtkgestureclick.c:152-175` `_gtk_gesture_click_check_within_threshold()`：比对 `initial_press_x/y` 与当前点，读任意阈值 setting。
- `gtk/gtkgestureclick.c:248-254`（`gtk_gesture_click_update`，即每次 touch move）：
  ```c
  253   if (!_gtk_gesture_click_check_within_threshold (click, "gtk-dnd-drag-threshold", x, y))
  254     _gtk_gesture_click_stop (click);
  ```
- 阈值默认值：`gtk/gtksettings.c:425` `("gtk-dnd-drag-threshold", NULL, NULL, 1, G_MAXINT, 8, ...)` → **8 px**。
- gesture 被 stop 后：listbox 的 `gtk_list_box_click_gesture_stopped`（gtklistbox.c:2013-2021）清 `active_row`；随后的 TOUCH_END 变成 unpaired release（gtkgestureclick.c:313-330），而 `accept_unpaired_release` 默认 FALSE（init 未置位；仅 GtkFlowBox 属性暴露），`gtk_list_box_click_unpaired_release`（gtklistbox.c:1949-1951）直接 return → **无激活、无 row-activated**。
- 第三方旁证：kitty #10947「GTK cancels a click once the finger moves past gtk-dnd-drag-threshold, which defaults to 8 logical pixels」。

### 2.3 `activate-on-single-click=true` 精确时序（推断，但逐行有据）

touch-begin → pressed（记 active_row，无选中/激活）→ touch-update 每次比对 8px 阈值；未超阈值时 touch-end → released（release 点仍在同一行）→ select+activate 同步发生（选中与激活同刻）；**超 8px → gesture stop → 全部丢弃**。即触摸场景激活窗口是「按下点为圆心 8px 内抬手」，press 与 release 之间没有任何滚动容差补偿。

「只高光不切换」的高光来源（推断）：press 期间 widget 处于 `GTK_STATE_FLAG_ACTIVE`（`gtk_widget_set_active_state`，gtkwidget.c:13377，由事件传播置位），视觉上像选中，gesture stop 后高光消失但用户已看到闪烁；parent 实测的 hover 残留 `(61,61,64)` 是另一条 `:hover` 链（见原报告）。

## 3. 上游检索结果（未发现直接重复）

| # | 链接 | 状态 | 相关度 |
|---|---|---|---|
| 1 | GTK #3345 "Touch Scrolling In Listview Activates Rows"（gitlab.gnome.org/GNOME/gtk/-/work_items/3345） | 已关闭（针对 GtkListView，反向问题：滚动误激活） | 邻近但不同：我们要的是「轻移丢激活」 |
| 2 | GTK #552 activate-on-single-click 与 selection-mode MULTIPLE 交互 | 旧（GTK3 期） | 弱相关 |
| 3 | cc !979（custom sidebar widget 修复 MR）+ cc #402（sidebar inconsistent behaviour, 3.31 期） | merged / 旧 | 主题词撞车，均非 hover 残留或切换延迟 |
| 4 | kitty #10947（跨项目，引用 gtk-dnd-drag-threshold=8px 行为） | open（kitty 侧） | 机制旁证，非 GTK 上游 issue |

**结论：GTK「touch tap 超过 8px dnd 阈值即丢 row-activated」与 cc「面板实例无缓存、每次同步重建」在 GNOME/gtk 与 GNOME/gnome-control-center 均未检索到现存 issue → 值得提**（GTK 侧价值更高；cc 侧属性能/架构讨论，需附实测耗时数据才有说服力）。

## 4. 不外发草稿

### 4a. GTK 侧草稿（gtk/gtk → gitlab.gnome.org/GNOME/gtk，不发送）

> **Title**: GtkListBox: small touch movement past gtk-dnd-drag-threshold silently drops row activation
>
> On touch devices, a tap on a `GtkListBox` row (default `activate-on-single-click=TRUE`) is **silently discarded** if the finger moves more than `gtk-dnd-drag-threshold` (default 8 px) between press and release, with no fallback activation and no scroll intent assumed.
>
> Mechanism (GTK 4.18.6):
> - `GtkListBox` connects a `GtkGestureClick` (gtk/gtklistbox.c:813-822); press only stores `active_row` (:1921); activation happens on release only if the release point maps to the same row (:1946-1955).
> - `GtkGestureClick` stops itself on any update past the threshold (gtk/gtkgestureclick.c:253-254, `_gtk_gesture_click_check_within_threshold(..., "gtk-dnd-drag-threshold", ...)`; default 8, gtk/gtksettings.c:425).
> - After the gesture stops, the subsequent TOUCH_END arrives as an unpaired release and `accept_unpaired_release` is FALSE by default, so `gtk_list_box_click_unpaired_release` returns early (gtk/gtklistbox.c:1949-1951).
>
> Repro: touchscreen, tap a sidebar row while registering ≥8 px of finger drift (common on 7-8" tablets and with gloves); result: row flashes `:active` but `row-activated` is never emitted — selection and activation both lost. 8 logical px is tight on hi-DPI touch panels.
>
> Suggested directions: honor activation if the touch is released quickly and inside the same row's bounds (e.g. time-boxed slop), or expose per-box slop control.

### 4b. cc 侧草稿（gitlab.gnome.org/GNOME/gnome-control-center，不发送；需先补实测数据）

> **Title**: Panels are re-instantiated on every sidebar activation; no instance cache
>
> Every sidebar row activation goes through `activate_panel()` (shell/cc-window.c:118) which synchronously calls `cc_panel_loader_load_by_name()` (shell/cc-panel-loader.c:213→225, `g_object_new` each time); the previous instance is dropped (:137). There is no cache, so each switch pays full panel construction (template, `GSettings`, D-Bus probes) again.
>
> There is an existing timing hook: `g_debug ("Time to open panel '%s': %lfs", name, elapsed_time)` (shell/cc-window.c:153). Repro data should be collected with `G_MESSAGES_DEBUG=cc-window gnome-control-center` (log format: `cc-window: DEBUG: Time to open panel 'Network': 0.123456s`; precedent: Debian #1065641 shows `Time to open panel 'Sharing': 0.283450s`). **未在本机采集数值 — 提交前需在 elden 上跑一轮并附每面板耗时表；若首开 vs 复开差异小，则此 issue 价值有限，建议降级不提。**

## 5. 证据等级小结

- 直接证据（亲手读到行号）：§1.1–1.4、§2.1–2.2 全部 file:line。
- 推断（有逐行依据但未实测）：§2.3 时序与「:active 高光」归因；kitty issue 为旁证非 GTK 官方确认。
- 实测：设备包版本（dpkg-query）、journalctl 现状。**未采集**：`Time to open panel` 实际数值、触摸丢激活的复现录像。

## Sources
- /tmp/cc48/gnome-control-center（tag 48.4）、/tmp/cc48/gtk4（tag 4.18.6）— 本地源码，行号一手
- https://gitlab.gnome.org/GNOME/gtk/-/work_items/3345 — 最接近的 GTK 触摸激活 issue（反向）
- https://gitlab.gnome.org/GNOME/gnome-control-center/-/issues/402 — 最接近的 cc 侧栏行为 issue（旧）
- https://bugs.debian.org/cgi-bin/bugreport.cgi?bug=1065641 — `Time to open panel` 日志格式先例
- https://github.com/kovidgoyal/kitty/issues/10947 — 8px 阈值行为的第三方旁证
- Rejected: gnome-shell #5239（面板 hover 是 gnome-shell 顶栏，非 GTK app 内）、rtv/PR（无关项目）
