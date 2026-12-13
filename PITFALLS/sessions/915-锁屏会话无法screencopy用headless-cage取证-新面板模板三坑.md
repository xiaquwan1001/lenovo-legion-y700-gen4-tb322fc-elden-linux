## #915 锁屏的真机会话无法 screencopy ⇒ 用 headless cage 给 GTK4 app 取证；新面板在模板里的三个必踩点

**症状（2026-12-13 T133 实测）**

- 真机上 `org.gnome.ScreenSaver.GetActive` → `(true,)`、`/sys/class/backlight/*/bl_power` = **4**（FB_BLANK_POWERDOWN）时：
  `org.gnome.Shell.Screenshot.Screenshot` 返回 `(false, path)`，`journalctl -t phosh` 写 `Failed to copy output 'DSI-1'`；
  `grim` 直接挂住（`timeout` 后 rc=124）。**不要此时判「截图功能坏了」**（与 PITFALLS #892 的「返回 false 先查文件」同一条链）。
- 给 phosh-mobile-settings 加新面板时连踩三坑（都表现为「窗口看不见 / 启动崩 / 点不动」）：
  1. 模板里 `<object class="XxxPanel">` 的 GType 必须在 `ms_init_types()` 里 `g_type_ensure ()`；
     漏了 ⇒ `gtk_widget_init_template` 静默失败、窗口子件全 NULL，`ms_panel_switcher_set_active_panel_name` 断言 abort
     （看起来像「gresource 没注册」，实际是 GType 没注册）。
  2. 模板回调 `swapped="yes"` 时 GTK 先传 user_data、再传**全部**信号参数 —— 所以**参数个数由信号本身决定，不要照抄 GTK3 记忆**。
     **GTK4 的 `GtkListBox::row-activated` 只有 1 个参数**（`GtkListBoxRow *row`），handler 必须写
     `(Panel *self, GtkListBoxRow *row)`；按 GTK3 写成 `(self, box, row)` 会把垃圾当 row ⇒ `g_assert (GTK_IS_LIST_BOX_ROW (row))`
     自杀（症状 = 点行整个 app `Bail out!`，journal 里是该断言）。**2026-12-13 实测纠正本条旧说法**（T133 崩溃根因）。
  3. `g_autoptr (GList)` 的清理器只 `g_list_free`（放节点）⇒ 再手工 `g_list_free_full (…, g_object_unref)` 就是
     `double free or corruption (!prev)`；要么全手工，要么 `g_autolist` 只放节点、元素自己 unref。

**判据（30 秒内认出）**

- `bl_power` 非 0 / `ScreenSaver.GetActive=true` ⇒ 截图类判据一律先当「会话锁着」，不要怀疑被测代码。
- `ninja` 编过但进程一起就崩、日志里全是 `Gtk-CRITICAL … assertion 'GTK_IS_…' failed` ⇒ 先查模板里新对象的 `g_type_ensure`。

**处置（本轮实际用的取证路径）**

```sh
# 1) 独立 XDG_RUNTIME_DIR（否则 cage 抢不到 wayland-0 socket）
RD=/tmp/app-rt; mkdir -p $RD && chown <uid>:<gid> $RD
# 2) 先杀掉该 app 的既有实例（GtkApplication 单实例会转发后自杀 ⇒ cage 立刻退出）
pkill -x phosh-mobile-se
# 3) headless cage + grim
XDG_RUNTIME_DIR=$RD DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/<uid>/bus \
WLR_BACKENDS=headless WLR_HEADLESS_OUTPUTS=1 WLR_RENDERER=pixman \
  setsid cage -- /usr/bin/<app> <arg> >/tmp/cage.log 2>&1 &
WAYLAND_DISPLAY=wayland-0 grim out.png     # 成功
wtype -k Tab                               # 键盘可用（wlroots 虚拟键盘）
```

**边界**：headless cage 只有 headless 后端（**无 libinput seat ⇒ 没有指针**），GTK4 的 `GtkListBox` 又**不响应 Enter 激活行**
（GNOME Discourse 2024 已确认）⇒ 「点到某一行/点开关」这类判据在 cage 里做不了，必须真机解锁后由人点。

**预防**

- 任何「我要给一个 GTK app 的新面板/新子页出证据」的任务，先把 `bl_power`/`ScreenSaver.GetActive` 读出来写进报告；
  锁屏 ⇒ 先走 headless cage，剩下确实需要指针的判据在报告里单列「需真手指」，不要拿「能起进程」冒充「能用」。
