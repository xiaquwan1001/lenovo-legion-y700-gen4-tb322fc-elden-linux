## #916 常驻的 `ydotoold` 虚拟鼠标让平板被判成 docked ⇒ `app-filter-mode=adaptive` 完全不生效

**症状（2026-12-13 T133 取证时实测）**

- 设备 `gsettings get mobi.phosh.shell app-filter-mode` = `['adaptive']`，但 app grid 里**所有** app 都在
  （包括桌面文件没写 `X-Purism-FormFactor=mobile` 的 `nm-connection-editor.desktop`），底部按钮是
  「Show All Apps」；把某个 app 加进 `force-adaptive` 看不出任何变化 ⇒ 会误判成「补丁/设置没生效」。

**根因（源码链，不是猜测）**

- **①** `phosh/src/app-grid.c`：`filter_adaptive()` 先看 `app-filter-mode` 的 ADAPTIVE 位，再看 `priv->filter_adaptive`
   （`GtkListBox` 的过滤只有它为 TRUE 才动手）。
- **②** `phosh/src/shell.c`：`filter_adaptive` 绑在 `docked_manager:enabled` 的**反**值上
   （`G_BINDING_INVERT_BOOLEAN`）。
- **③** `phosh/src/docked-manager.c`：mimicry 为 PHONE/TABLET/UNKNOWN 之外才 `can_dock`
   （`phosh/src/mode-manager.c`）—— 而 tablet 只有在
   `hw & PHOSH_MODE_DOCKED_TABLET_MASK` 全中时 mimicry 才变 DESKTOP，这个 mask 含 **POINTER**。
- **④** 本机 `ydotoold` 常驻（用户会话 `ydotool.service`，`/dev/input` 里叫 `ydotoold virtual device`，`mouse1`）
   ⇒ seat 有 POINTER 能力 ⇒ tablet 被当 desktop mimicry ⇒ docked ⇒ `filter_adaptive=FALSE` ⇒ 过滤不生效。

**判据（30 秒认出）**

```sh
cat /proc/bus/input/devices | grep -B2 -A2 ydotoold   # mouse1 在 ⇒ 就是它
gsettings get mobi.phosh.shell app-filter-mode        # ['adaptive'] 却没过滤 ⇒ 先怀疑 docked
systemctl --user is-active ydotool.service
```

**处置 / 取证口径**

- 要验「adaptive 过滤」相关的东西：先 `systemctl --user stop ydotool.service`（虚拟设备随之消失），
  等 1–2 s 让 phoc 重算 seat 能力；此时 app grid 会立刻收缩到只含自适应 app（本轮 9 个，标记后 10 个）。
- 取证完**复位**：`systemctl --user start ydotool.service`，并核对 `ps -eo comm | grep -cx ydotoold` = 1。
- **不要把「过滤没生效」写成被测件的结论**——本轮的 `force-adaptive` 写入本身是对的（`gsettings get` 已变），
  变的只是 grid 里看不看得见。

**边界**：这是 phosh 现有语义（有指针 ⇒ 当桌面），不是本仓补丁引入的 bug；要给上游报先单独开 issue，
不要塞进「标记为自适应」的 MR 里。
