#!/usr/bin/env python3
"""phosh-2018-fixture-app.py — phosh !2018 夹具用 GTK4 测试窗口。

用法: python3 phosh-2018-fixture-app.py --mode fullscreen|maximize
  fullscreen: application_id=io.elden.P1FullscreenTest，独占全屏（F5a/F5c/F6）
  maximize:   application_id=io.elden.P1MaximizeTest，最大化而非全屏（F5b）
窗口 300 s 后自动退出；夹具由设备进程管理（nohup），结束用 pkill -f '[p]hosh-2018-fixture-app.py' 清理。
"""
import sys

import gi

gi.require_version("Gtk", "4.0")
from gi.repository import GLib, Gtk


def _arg_mode():
    for i, a in enumerate(sys.argv):
        if a == "--mode" and i + 1 < len(sys.argv):
            return sys.argv[i + 1]
    return "fullscreen"


MODE = _arg_mode()
APP_ID = "io.elden.P1MaximizeTest" if MODE == "maximize" else "io.elden.P1FullscreenTest"


class FixtureApp(Gtk.Application):
    def __init__(self):
        super().__init__(application_id=APP_ID)
        self._win = None

    def do_activate(self):
        win = Gtk.ApplicationWindow(application=self)
        win.set_title("P1 fixture app (%s)" % MODE)
        win.set_default_size(900, 600)
        if MODE == "maximize":
            win.maximize()
        else:
            win.fullscreen()
        win.present()
        self._win = win
        GLib.timeout_add_seconds(300, self.quit)


if __name__ == "__main__":
    sys.exit(FixtureApp().run([]))
