# phosh T115 二阶：键盘展开概览时焦点落「窗口切换面」而不是搜索框

补丁 = `0001-home-focus-app-switcher-not-app-search.patch`（3 文件 / +41−6）。
源树 = `~/elden-cache/build/sync-phosh-20261129`（phosh 0.59.0，`rel-0.59.0` @ `d587ead`）。
产物 / 部署 / 回滚 / 人肉验收 = `reports/phosh-alt-tab-r72-20261210.md`、`out/phosh-T115-alt-tab-r72/`。

## 为什么

T115 第一阶把 Alt+Tab 从 phoc 的 `switch-applications` 挪到 phosh 的
`org.gnome.shell.keybindings toggle-application-view` 之后，抽屉能展开了，但
`src/home.c` 的 `toggle_application_view_action()` 展开时会置 `focus_app_search = TRUE`，
`on_drag_state_changed()` 在 `PHOSH_DRAG_SURFACE_STATE_UNFOLDED` 里据此
`phosh_overview_focus_app_search()` ⇒ 焦点进「搜索应用程序」入口 ⇒ OSK 弹出 ⇒ 切换被打断。

## 改法（保守，不动触发路）

`focus_app_search` 这个「待落焦点」标志**只**由键位动作置位（手势/点击走 drag surface，
从不置位），所以「键盘路 vs 手势路」本来就已分开，不需要新增 GAction、不需要新 keybinding、
也不需要改 dconf。只改「键盘路展开后把焦点放哪」：

1. `src/overview.c` 新增 `phosh_overview_focus_active_activity()`：把焦点给
   `priv->activity`（= 当前被激活 toplevel 的 `PhoshActivity`，即概览里那张窗口页）；
   焦点一到，`on_activity_has_focus_changed()` 会顺手把 carousel 滚到该页。
   没有活动 toplevel 时返回 `FALSE`。
2. `src/home.c`：字段 `focus_app_search` → `focus_app_switcher`；展开时先
   `phosh_overview_focus_active_activity()`，**仅当没有可切换的窗口时**才回落到
   `phosh_overview_focus_app_search()`（空桌面「展开即打字搜索」的便利保住）。

## 为什么不用「新增 keybinding」那条路

- `org.gnome.shell.keybindings` 属于 gsettings-desktop-schemas，**无法新增 key**
  （同一 schema id 出现在两个文件里 `glib-compile-schemas` 直接报重复定义）；
  该 schema 现有 34 个 key 里没有语义对应「应用切换器」的空位
  （`switch-to-application-N` / `open-new-window-application-N` / `toggle-quick-settings` 都被别的用途占着）。
- 加 key 到 phosh 自己的 `mobi.phosh.shell` 可行，但要把 `phosh-common`（schemas）
  一起进部署面并 bump 版号，对「只换一个二进制」的严闸部署是净增风险。
- 走 GAction parameter 也不成立：phosh 的键位机制里**action 名就是 accelerator 字符串**
  （`phosh_util_build_keybinding()`：`entry.name = _bindings[i]`），
  `g_action_map_add_action_entries()` 注册时没有参数类型。

⇒ 结论：这条路对「只改键盘展开后的落点」是多余机制；见报告 §「下一步」里的循环切换方案。
