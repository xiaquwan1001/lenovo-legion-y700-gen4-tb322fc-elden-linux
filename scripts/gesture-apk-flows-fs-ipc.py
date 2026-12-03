#!/usr/bin/env python3
"""gesture-apk-flows-fs-ipc.py — 设备侧 mpv JSON IPC 客户端（T36b 主来源的取值口）。

用法：python3 gesture-apk-flows-fs-ipc.py <socket> [超时秒]
stdout = 一行**原样**的 mpv 应答，例如 {"data":true,"error":"success"}
非 0 退出 = 拿不到应答；stderr 一行原因（socket 不存在 / 连不上 / 超时 / 应答不是 JSON）。

为什么要单独一只客户端而不在宿主侧直连：socket 在平板上（`/tmp/elden-gaf-<id>/ipc.sock`），
宿主只经 device-ctl ssh 过去执行；平板上没有 socat/nc（2026-12-03 实测），但有 python3。

宿主侧只用 `mpv_fs_state` 解析这一行：error≠success 或 data 非布尔 ⇒ absent（判据失效）。
所以这里**不做任何解释**，也不把失败伪造成 data=false —— 读不到就是读不到。
"""
import json
import socket
import sys
import time

REQUEST = {"command": ["get_property", "fullscreen"]}


def main(argv):
    if len(argv) < 2:
        sys.stderr.write("用法: gesture-apk-flows-fs-ipc.py <socket> [超时秒]\n")
        return 2
    path = argv[1]
    try:
        timeout = float(argv[2]) if len(argv) > 2 else 8.0
    except ValueError:
        sys.stderr.write("超时参数不是数字: %r\n" % (argv[2],))
        return 2
    if not path.startswith("/"):
        sys.stderr.write("socket 路径必须是绝对路径: %r\n" % (path,))
        return 2
    sock = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    sock.settimeout(timeout)
    try:
        sock.connect(path)
    except OSError as exc:
        sys.stderr.write("connect %s 失败: %s\n" % (path, exc))
        return 4
    try:
        sock.sendall(json.dumps(REQUEST).encode("utf-8") + b"\n")
    except OSError as exc:
        sys.stderr.write("send 失败: %s\n" % (exc,))
        return 5
    buf = b""
    deadline = time.time() + timeout
    while time.time() < deadline:
        try:
            chunk = sock.recv(4096)
        except OSError as exc:
            sys.stderr.write("recv 失败: %s\n" % (exc,))
            return 6
        if not chunk:
            break
        buf += chunk
        if b"\n" in buf:
            line = buf.split(b"\n", 1)[0]
            try:
                json.loads(line.decode("utf-8", "replace"))
            except ValueError:
                sys.stderr.write("应答不是 JSON: %r\n" % (line[:200],))
                return 7
            sys.stdout.write(line.decode("utf-8", "replace") + "\n")
            return 0
    sys.stderr.write("超时/无应答（%s）\n" % (path,))
    return 3


if __name__ == "__main__":
    sys.exit(main(sys.argv))
