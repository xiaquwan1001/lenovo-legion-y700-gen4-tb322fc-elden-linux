# phosh 本地补丁（**候选，语义待裁定**）：docked 只有在带上硬件键盘时才关掉屏幕键盘

> 基线 = `out/phosh-t120-r73/src`（`rel-0.59.0` + T115/T120 本地补丁；设备在役 `/usr/libexec/phosh` = `573e57e1…`）。
> 定因与读数 = `reports/ux-osk-swipe-r77-20261211.md` §3。
> **本补丁未编、未部署**；它改的是 docked 的产品语义，需要用户先裁定（见 §4）。

## 1 问题链（每步 file:line）

1. 本机 chassis = `tablet`（设备 `hostnamectl` 实测 `Icon name: computer-tablet / Chassis: tablet`）⇒
   `mode-manager.c:133-135` ⇒ `device_type = TABLET`。
2. `mode-manager.h:56`：`PHOSH_MODE_DOCKED_TABLET_MASK = PHOSH_MODE_HW_POINTER`（**只**要指针）⇒
   只要 seat 有 pointer 能力，`mimicry = DESKTOP`（`mode-manager.c:153-156`）。
   设备实测 `wayland-info`：`wl_seat capabilities: pointer keyboard touch` ⇒ 恒成立。
3. `docked-manager.c:130-140`（`mode_changed_cb`）：mimicry ∈ {DESKTOP} ⇒ `can_dock = TRUE` ⇒
   **自动** `phosh_docked_manager_set_enabled(self, TRUE)`。即 docked 在 `PhoshDockedManager` 被构造的那一刻就自己开了
   （构造是惰性的：`shell.c:2155`，首次 `phosh_shell_get_docked_manager()` 调用）。
4. `docked-manager.c:306-311` 一次写四个 setting；本机 `org.gtk.Settings.Purism` / `org.gtk.gtk4.Settings.Purism`
   **schema 不存在**（设备 `gsettings get org.gtk.Settings.Purism is-phone` → `没有"org.gtk.Settings.Purism"这个架构`），
   所以 `:158-166` 的两个分支是死路，真正生效的只有 `sm.puri.phoc auto-maximize` 与
   `org.gnome.desktop.a11y.applications screen-keyboard-enabled`。
5. `screen-keyboard-enabled = FALSE` 有两个后果：
   - phosh 侧：`osk-manager.c:189-191` 的 `available = has_name_owner && enabled` 变 FALSE ⇒
     电源条 OSK 切换直接走失败分支（`home.c:390-396`：`on_powerbar_action_failed()` 后 `return`）⇒
     **docked 开着时没有任何 phosh UI 能把键盘再叫回来**；
   - stevia 侧：`pos-app.c:172-186` 的 `input_surface_can_show()` 变 FALSE ⇒
     `pos-app.c:190-207`（`im:active` → `surface-visible` 的 transform）恒写 FALSE，
     `pos-app.c:210-233`（`activate` 重现）直接 return。

## 2 改动

`phosh_docked_manager_set_enabled()` 里，把 `A11Y_KEY_OSK` 的写法从「docked ⇒ 关」改成
「**docked 且 dock 自带键盘** ⇒ 关」，判据用同一个 mode-manager 的 `hw-flags`
（`phosh_mode_manager` 的 `"hw-flags"` 属性，`mode-manager.c:406-410`；`PHOSH_MODE_HW_KEYBOARD` 只在
laptop/desktop chassis 上置位，`mode-manager.c:125-130`）：

```c
  g_object_get (self->mode_manager, "hw-flags", &hw_flags, NULL);
  g_settings_set_boolean (self->a11y_settings, A11Y_KEY_OSK,
                          !enable || !(hw_flags & PHOSH_MODE_HW_KEYBOARD));
```

其余（`auto-maximize` / 窗口按钮 / 主屏切换）**不动**。

## 3 门（本轮实跑）

| 门 | 命令 | 读数 |
|---|---|---|
| G1 可打 | `git -C out/phosh-t120-r73/src apply --check -p1 <本补丁>` | rc=0；**阴性对照**（改坏上下文）rc=1 |
| G2 编译 | 未做（`out/phosh-t120-r73/src` 下无 `compile_commands.json`，本轮写权也不含该树的构建目录） | 未核 |
| G3 部署 | — | 未编、未部署 |

## 4 需要用户裁定的语义

- **A（本补丁）**：docked 语义 = 「外接键盘+鼠标」。只有真的接上键盘才撤掉屏幕键盘。
  代价：在 docked 下用鼠标点输入框不会再自动出键盘（本来也不该出），但电源条/快速设置里的 OSK 开关
  仍然可用（`available` 保持 TRUE）。
- **B（不改 phosh，改 stevia）**：让 stevia 的 `can_show` 只用 `screen-keyboard-enabled` 判断「焦点自动弹出」，
  不再否决 D-Bus/phosh 的显式 `SetVisible`。改动落 `pos-app.c:172-186` / `:210-233`，风险是给 stevia 引入「谁优先」的
  新语义（上游会更难接受）。
- **不做**：改 `PHOSH_MODE_DOCKED_TABLET_MASK`（`mode-manager.h:56`）去掉 POINTER —— 那会牵动 phon 的全套 mimicry，
  属上游设计问题（且 upstream 自己在 `mode-manager.h:54` 留了 `TODO: Use phoc-device-state for keyboard detection`）。
