#!/usr/bin/env python3
"""gesture-apk-flows-mpv-ipc-target.py — T36b 的「全屏靶子」，带 mpv JSON IPC 子集。

为什么需要它：T36b 的判据必须是**靶子自己**说得出的事实（全屏 = 是/否），不能用宿主侧猜。
mpv 的 `--input-ipc-server=<sock>` + `{"command":["get_property","fullscreen"]}` 就是这条事实通道；
真 mpv 不在本机（2026-12-03 实测设备无 mpv），原来那只 `/usr/local/bin/uinput-mpv` 是 GTK 桩、
不实现 IPC ⇒ 这里补一只**协议口径与 mpv 一致**的最小靶子：装上去之后
`--input-ipc-server` 走的就是真 mpv 那条路径，将来换成真 mpv 不用改判据脚本。

接受的参数（mpv 风格；不认识的参数按 mpv 习惯忽略）：
  --fullscreen                 启动即全屏（mpv 同名字符串）
  --title=<标题>               窗口标题（判据靠标题里的 gaf-<ts>-<pid> 唯一 id 定位靶子）
  --input-ipc-server=<路径>    UNIX socket，按 mpv JSON IPC 协议答 get_property fullscreen
它只做「一个 toplevel + 一条全屏事实通道」，不解码、不播放、不读媒体文件。

IPC 契约（与 mpv 对齐，失败一律给 error、绝不猜）：
  请求：每行一个 JSON 对象，例如 {"command":["get_property","fullscreen"]}
  应答：{"data":true|false,"error":"success"}（请求里带 request_id 就回填）
  读不出（命令/属性不认识、JSON 不合法）：{"data":null,"error":"property unavailable"|"invalid parameter"}
  宿主侧把 error≠success 或 data 非布尔读成 absent（判据失效）⇒ 不会把「读不到」当成「没全屏」。

用法：gesture-apk-flows-mpv-ipc-target.py --fullscreen --title=gaf-123-456 \
          --input-ipc-server=/tmp/elden-gaf-gaf-123-456/ipc.sock
"""
import atexit
import json
import os
import signal
import socket
import sys

import gi

gi.require_version("Gtk", "3.0")
gi.require_version("Gdk", "3.0")
gi.require_version("GLibUnix", "2.0")
from gi.repository import Gdk, GLib, GLibUnix, Gtk  # noqa: E402

title = "gaf-target"
want_fullscreen = False
ipc_path = None
for arg in sys.argv[1:]:
    if arg.startswith("--title="):
        title = arg.split("=", 1)[1]
    elif arg == "--fullscreen":
        want_fullscreen = True
    elif arg.startswith("--input-ipc-server="):
        ipc_path = arg.split("=", 1)[1]

win = Gtk.Window(title=title)
win.set_default_size(1904, 3040)
state_fullscreen = want_fullscreen


def on_window_state(_window, event):
    global state_fullscreen
    state_fullscreen = bool(event.new_window_state & Gdk.WindowState.FULLSCREEN)
    return False


win.connect("window-state-event", on_window_state)


def is_fullscreen():
    """全屏态取自 GdkWindow 的真实状态；还没 map 时才回落到请求值。"""
    gdk_window = win.get_window()
    if gdk_window is not None:
        return bool(gdk_window.get_state() & Gdk.WindowState.FULLSCREEN)
    return state_fullscreen


def answer(req):
    out = {"data": None, "error": "success"}
    if isinstance(req.get("request_id"), int):
        out["request_id"] = req["request_id"]
    cmd = req.get("command")
    if not isinstance(cmd, list) or not cmd or not isinstance(cmd[0], str):
        out["error"] = "invalid parameter"
        return out
    if cmd[0] != "get_property":
        out["error"] = "invalid parameter"
        return out
    if len(cmd) < 2 or not isinstance(cmd[1], str):
        out["error"] = "invalid parameter"
        return out
    if cmd[1] != "fullscreen":
        out["error"] = "property unavailable"
        return out
    out["data"] = is_fullscreen()
    return out


class IpcServer:
    """最小的 mpv JSON IPC：每个连接一行一请求、一行一应答，NUL 不当分隔符用。

    为什么用 GLibUnix.fd_add_full + 裸 os.read/socket，而不用 GLib.IOChannel：
    2026-12-03 宿主实测 IOChannel 路径 accept 后永远读不到请求（IN 事件时 read 回 b''，
    客户端收不到应答直接超时）；换成 fd 监视后同一客户端立即拿到
    {"data": true, "error": "success"}。靶子的全屏事实全靠这条通道，不能用“看着应该行”的写法。
    """

    def __init__(self, path):
        self.path = path
        # 每个客户端三个引用都要留着：GLib 只持有回调，socket 一旦被 GC 就会 close(fd)
        # （实测症状 = 客户端 accept 成功后立刻 ECONNRESET）。
        self.buffers = {}
        self.sources = {}
        self.conns = {}
        if os.path.exists(path):
            os.unlink(path)
        parent = os.path.dirname(path)
        if parent:
            os.makedirs(parent, exist_ok=True)
        self.sock = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        self.sock.bind(path)
        self.sock.listen(4)
        os.chmod(path, 0o600)
        self.listen_source = self._watch(
            self.sock.fileno(), GLib.IOCondition.IN, self.on_accept)

    @staticmethod
    def _watch(fd, condition, callback):
        return GLibUnix.fd_add_full(
            GLib.PRIORITY_DEFAULT, fd, condition, callback, None)

    def on_accept(self, _fd, _condition, _user_data=None):
        try:
            conn, _addr = self.sock.accept()
        except OSError:
            return True
        conn.setblocking(False)
        fd = conn.fileno()
        self.conns[fd] = conn
        self.buffers[fd] = b""
        self.sources[fd] = self._watch(
            fd, GLib.IOCondition.IN | GLib.IOCondition.HUP, self.on_read)
        return True

    def drop(self, fd):
        source = self.sources.pop(fd, None)
        if source is not None:
            GLib.source_remove(source)
        self.buffers.pop(fd, None)
        conn = self.conns.pop(fd, None)
        if conn is not None:
            try:
                conn.close()
            except OSError:
                pass
        return False

    def on_read(self, fd, _condition, _user_data=None):
        try:
            chunk = os.read(fd, 4096)
        except BlockingIOError:
            return True
        except OSError:
            return self.drop(fd)
        if not chunk:
            return self.drop(fd)
        buf = self.buffers.get(fd, b"") + chunk
        while b"\n" in buf:
            line, buf = buf.split(b"\n", 1)
            if line.strip():
                self.reply(fd, line)
        self.buffers[fd] = buf
        return True

    def reply(self, fd, line):
        try:
            req = json.loads(line.decode("utf-8", "replace"))
        except ValueError:
            req = None
        out = answer(req) if isinstance(req, dict) else {
            "data": None, "error": "invalid parameter"}
        conn = self.conns.get(fd)
        if conn is None:
            return
        try:
            conn.sendall((json.dumps(out) + "\n").encode("utf-8"))
        except OSError:
            pass


def cleanup():
    if ipc_path and os.path.exists(ipc_path):
        try:
            os.unlink(ipc_path)
        except OSError:
            pass


win.connect("destroy", Gtk.main_quit)
win.show_all()
if want_fullscreen:
    win.fullscreen()

if ipc_path:
    server = IpcServer(ipc_path)
    atexit.register(cleanup)
    signal.signal(signal.SIGTERM, lambda *_a: (cleanup(), sys.exit(0)))

Gtk.main()
cleanup()
