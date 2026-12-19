# stevia-127-repro — 最小 GTK4 客户端（stevia#127 复现用）

上游 issue：<https://gitlab.gnome.org/World/Phosh/stevia/-/work_items/127>
（keypad ⌫ 在 IM 活跃时出现字面 `KEY_BACKSPACE`）。本目录只放**最小客户端**；
本轮结论见 `archive/20261219-reports-old/stevia-127-trace-20261201.md`。

## 依赖

- GTK 4（`Gtk.Entry` 会走 `zwp_text_input_v3`），Python 3 + PyGObject：
  ```sh
  python3 -c 'import gi; gi.require_version("Gtk","4.0"); from gi.repository import Gtk; print(Gtk.get_major_version(), Gtk.get_minor_version())'
  # 本机设备读数：4 18
  ```
- 运行环境：Wayland 会话（phoc）。设备上需要 `XDG_RUNTIME_DIR=/run/user/1001`、
  `WAYLAND_DISPLAY=wayland-0`、`DISPLAY=:0`、`DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus`，
  并以会话属主 `xuqianhui1001` 运行（不要用 root 起）。

## 跑法

```sh
# 整文件 scp 到设备（不要用 `ssh 'cat >'`）
scp entry-127.py elden-root:/tmp/entry-127.py
ssh elden-root 'chown xuqianhui1001: /tmp/entry-127.py'
# 设备侧启动（建议写成 /tmp/run127.sh，POSIX sh）
ssh elden 'setsid /tmp/run127d.sh --purpose digits --text 12 --cursor end --fullscreen \
           >/tmp/entry-127.log 2>/tmp/wl-client.log </dev/null &'
```

参数：

| 参数 | 作用 |
|---|---|
| `--purpose digits\|number\|free` | 设 `Gtk.Entry` 的 input purpose；`digits`/`number` 会让 stevia 弹数字键盘（`zwp_text_input_v3.set_content_type(0, 2)`） |
| `--text INITIAL` | 预置文本 |
| `--cursor end\|start` | 获焦后把光标放尾部/行首，并清掉 GTK 自动全选（否则一次 ⌫ 会删整段，读数会误导） |
| `--fullscreen` | 全屏（phoc 下窗口坐标 == 屏幕坐标，便于 `uinput-touch` 定位） |

## 预期输出（stdout，逐行，带 monotonic 时间戳）

```
READY 96362.271 purpose=GTK_INPUT_PURPOSE_DIGITS
FOCUS 96362.308 False
TEXT 96369.163 '1'          # 例：Enter 里 "12" 按一次 OSK ⌫ 后
CLICK 95968.869 946.4 83.2 n_press=1   # 窗口内点击（坐标标定用）
```

- `TEXT` 行是判据：正常删除 ⇒ 少一个字符；若出现字面 `KEY_BACKSPACE`（例如
  `'1KEY_BACKSPACE'`），即复现 issue。
- `CLICK` 行用于标定触摸注入坐标（`uinput-touch` 在无方向信息的虚拟屏上不是恒等映射，
  本机实测 `x_logical = 1013 − py/3`、`y_logical = px/3`）。
- 协议取证：运行时加 `WAYLAND_DEBUG=1` 并把 stderr 另存（`2>/tmp/wl-client.log`），
  过滤 `zwp_text_input_v3` / `wl_keyboard` 即可看到 ⌫ 是**键事件**还是 `commit_string("KEY_BACKSPACE")`。
