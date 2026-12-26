#!/usr/bin/env python3
"""qmp-send.py — 最小 QMP 客户端（python3 标准库 unix socket；JSON 一行一条；写 transcript）。

用途：主机侧 QEMU 夹具（uefi/grub-esp/drafts/fixture-draft-20261226.md §2/§5.2 P0-1）与
HIL 编排复用；无三方依赖。

用法：
  qmp-send.py --sock PATH [--transcript FILE] [--wait-ready [SEC]] [--cmd JSON]...
  qmp-send.py --selftest

  --sock PATH         QEMU QMP unix socket（如 /tmp/qfc/qmp.sock）
  --transcript FILE   落全部 greeting/回复（一行一 JSON；缺省 /dev/null）
  --wait-ready [SEC]  等 socket 可连（缺省 10 s；不给该旗标 = 只试一次，连不上立刻失败）
  --cmd JSON          QMP 命令（可重复，按序执行）；缺省只做 greeting + qmp_capabilities 握手
  --selftest          起假 QMP server 跑握手 + query-status（纯标准库，无需 qemu）

退出码：0 成功；非 0 = 连不上 / 对端关闭 / greeting 非 QMP / QMP error。
"""
import argparse
import json
import os
import socket
import sys
import tempfile
import threading
import time

SOCK_TIMEOUT = 30.0


def connect(path, wait_ready=0.0):
    """连接 unix socket 并读 QMP greeting；wait_ready>0 时在秒数内轮询重试。"""
    deadline = time.time() + max(0.0, wait_ready)
    last_err = None
    while True:
        s = None
        try:
            s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
            s.settimeout(SOCK_TIMEOUT)
            s.connect(path)
            f = s.makefile("rw", encoding="utf-8", newline="\n")
            line = f.readline()
            if not line:
                raise OSError("对端在 greeting 前关闭")
            greeting = json.loads(line)
            return s, f, greeting
        except (OSError, ValueError) as e:
            last_err = e
            if s is not None:
                try:
                    s.close()
                except OSError:
                    pass
            if time.time() >= deadline:
                raise SystemExit(f"qmp: 连不上 {path}（{last_err}）")
            time.sleep(0.1)


def call(f, obj, tr):
    """发一条 JSON 命令并返回对应回复（跳过异步 event 行，但 event 也写 transcript）。"""
    f.write(json.dumps(obj) + "\n")
    f.flush()
    while True:
        line = f.readline()
        if not line:
            raise SystemExit("qmp: 对端关闭连接")
        if not line.endswith("\n"):
            line += "\n"
        tr.write(line)
        tr.flush()
        msg = json.loads(line)
        if "event" in msg and "return" not in msg and "error" not in msg:
            continue
        return msg


def run(sock, transcript="/dev/null", wait_ready=0.0, cmds=()):
    """握手 + 按序执行 cmds；返回 (greeting, [responses])；出错 raise SystemExit。"""
    s, f, greeting = connect(sock, wait_ready)
    try:
        with open(transcript, "w", encoding="utf-8") as tr:
            tr.write(json.dumps(greeting) + "\n")
            tr.flush()
            if "QMP" not in greeting:
                raise SystemExit(f"qmp: greeting 不是 QMP：{greeting}")
            r = call(f, {"execute": "qmp_capabilities"}, tr)
            if r.get("error"):
                raise SystemExit(f"qmp capabilities error: {r}")
            out = []
            for raw in cmds:
                if isinstance(raw, str):
                    try:
                        obj = json.loads(raw)
                    except json.JSONDecodeError as e:
                        raise SystemExit(f"qmp: --cmd 不是合法 JSON：{e}")
                else:
                    obj = raw
                r = call(f, obj, tr)
                if r.get("error"):
                    raise SystemExit(f"qmp error: {r}")
                out.append(r)
            return greeting, out
    finally:
        try:
            f.close()
        except OSError:
            pass
        try:
            s.close()
        except OSError:
            pass


def selftest():
    """纯标准库自测：假 QMP server（延迟 bind 覆盖 --wait-ready）+ 握手 + query-status。"""
    with tempfile.TemporaryDirectory(prefix="qmp-selftest-") as d:
        sock_path = os.path.join(d, "qmp.sock")
        tr_path = os.path.join(d, "transcript.jsonl")
        seen = []
        greeting_obj = {
            "QMP": {
                "version": {"qemu": {"major": 0, "minor": 0, "micro": 0}, "package": "qmp-send-selftest"},
                "capabilities": [],
            }
        }
        status_obj = {"return": {"status": "running", "singlestep": False, "running": True}}

        def serve():
            time.sleep(0.3)  # 故意延迟 bind：覆盖 --wait-ready 轮询
            srv = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
            srv.bind(sock_path)
            srv.listen(1)
            conn, _ = srv.accept()
            f = conn.makefile("rw", encoding="utf-8", newline="\n")
            f.write(json.dumps(greeting_obj) + "\n")
            f.flush()
            for _ in range(2):
                line = f.readline()
                if not line:
                    break
                obj = json.loads(line)
                seen.append(obj.get("execute"))
                f.write(json.dumps(status_obj if obj.get("execute") == "query-status" else {"return": {}}) + "\n")
                f.flush()
            f.close()
            conn.close()
            srv.close()

        t = threading.Thread(target=serve, daemon=True)
        t.start()
        try:
            greeting, out = run(sock_path, tr_path, wait_ready=5.0, cmds=['{"execute": "query-status"}'])
        except SystemExit as e:
            print(f"FAIL: {e}", file=sys.stderr)
            return 1
        t.join(timeout=5)
        lines = open(tr_path, encoding="utf-8").read().splitlines()
        checks = [
            ("greeting 含 QMP", "QMP" in greeting),
            ("握手+命令序列", seen == ["qmp_capabilities", "query-status"]),
            ("query-status 返回", out == [status_obj]),
            ("transcript 3 行", len(lines) == 3),
        ]
        ok = True
        for name, cond in checks:
            print(f"{'PASS' if cond else 'FAIL'}: selftest {name}")
            ok = ok and cond
        if ok:
            print("qmp-send selftest PASS")
            return 0
        return 1


def main(argv=None):
    ap = argparse.ArgumentParser(description="最小 QMP 客户端（unix socket；stdin/stdout JSON 一行一条）")
    ap.add_argument("--sock", help="QEMU QMP unix socket 路径")
    ap.add_argument("--transcript", default="/dev/null", help="transcript 输出文件（缺省 /dev/null）")
    ap.add_argument("--wait-ready", nargs="?", type=float, const=10.0, default=0.0, metavar="SEC",
                    help="等 socket 可连的秒数（旗标可省略值 = 10 s；不给 = 只试一次）")
    ap.add_argument("--cmd", action="append", default=[], metavar="JSON",
                    help="QMP 命令 JSON（可重复；缺省只握手）")
    ap.add_argument("--selftest", action="store_true", help="纯标准库自测（假 QMP server）")
    a = ap.parse_args(argv)
    if a.selftest:
        return selftest()
    if not a.sock:
        ap.error("--sock 必填（或 --selftest）")
    _, out = run(a.sock, a.transcript, a.wait_ready, a.cmd)
    for r in out:
        print(json.dumps(r))
    return 0


if __name__ == "__main__":
    sys.exit(main())
