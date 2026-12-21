#!/usr/bin/env python3
"""ime-bind-version-probe.py — GTK3 客户端（3 s 窗口），用来在 `WAYLAND_DEBUG=1` 下观察
`zwp_text_input_manager_v3` 的 **bind 版本**与 `zwp_text_input_v3` 请求序列。

为什么需要它（G-E3a，2026-12-08）：判断「OSK 不弹 / 点一下才弹」归谁时，必须先知道样本客户端
在协议层**绑了几版**——phoc 的 `handle_text_input_enable()` 有「客户端版本 ≥ 2 ⇒ 直接 return」
的门（`src/input-method-relay.c`，上游 `832125ad` 引入），v1 客户端走 enable→activate，v2 客户端
只认 `show_input_panel`（GTK 系从来不发）。而 `zenity` 4.x 起是 **GTK4**，拿它当 GTK3 样本会把
「v2 客户端」误记成 GTK3 行为（`device/reports/g-e3a-gtk3-text-input-upstream-20261208.md` §5.1 的矛盾 A）。

设备侧用法（窗口会真的出现在会话里 3 s；不要放进用户桌面会话时先确认）：

    scp ime/scripts/tools/ime-bind-version-probe.py root@192.168.7.1:/tmp/
    ssh root@192.168.7.1 '
      E="XDG_RUNTIME_DIR=/run/user/1001 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus"
      WD=$(ls /run/user/1001 | grep -m1 "^wayland-[0-9]*$")
      sudo -u xuqianhui1001 env $E WAYLAND_DISPLAY=$WD WAYLAND_DEBUG=1 \
        timeout 8 python3 /tmp/ime-bind-version-probe.py > /tmp/ti3.log 2>&1'
    grep -e "zwp_text_input_manager_v3\"" /tmp/ti3.log   # 看 bind(28, "…", <1|2>, …)

判据：GTK3 3.24 绑 **1**（`-> wl_registry#N.bind(28, "zwp_text_input_manager_v3", 1, …)`），
GTK4（zenity 4.x）绑 **2**。OSK 可见性另取 `sm.puri.OSK0` 的 `Visible` 属性（stevia 暴露），
也能用 `SetVisible b false` 先把键盘收起来做 A/B。

2026-12-08 实测（设备 TB322FC，phoc = T98 件 `82c0c595…`，stevia 在跑）：
GTK3 → bind 1、`enable` 后 OSK `Visible=true`；GTK4 → bind 2、`enable` 后 `Visible=false`
（除 `commit` 外无 `done` 回包），点一下输入框才 `true`。
"""
import gi

gi.require_version("Gtk", "3.0")
from gi.repository import Gtk, GLib  # noqa: E402

SECONDS = 3


def main():
    win = Gtk.Window(title="ime-bind-version-probe")
    entry = Gtk.Entry()
    win.add(entry)
    win.set_default_size(240, 60)
    win.show_all()
    entry.grab_focus()
    print("gtk3 probe: window shown, gtk=%d.%d" % (Gtk.get_major_version(), Gtk.get_minor_version()), flush=True)
    GLib.timeout_add(SECONDS * 1000, Gtk.main_quit)
    Gtk.main()
    print("gtk3 probe: done", flush=True)


if __name__ == "__main__":
    main()
