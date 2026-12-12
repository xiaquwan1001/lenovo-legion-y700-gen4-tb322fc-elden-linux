#!/usr/bin/env python3
"""smtp-sink.py — 本地 SMTP sink（scripts/send/selftest.sh 用；零外发）。

为什么需要它（而不是 `--smtp-server=<脚本路径>`）：
  git send-email 把 **脚本路径** 当 sendmail 程序跑（sendmail 模式），该模式每封只打印
  `Result: OK`；只有走 Net::SMTP（`--smtp-server=<host> --smtp-server-port=<port>`）才会打印
  `Result: 250 ...` —— 而契约要求「每封 Result: 250 断言」（PLAN.md §3.3）。所以自测用一个
  只监听 127.0.0.1 的最小 SMTP 服务端：不连外网、不投递，把收到的每封邮件写进临时目录。

用法: smtp-sink.py <port-file> <mail-outdir>
  启动后把实际端口写进 <port-file>（端口 0 = 内核分配，避免并发自测撞端口），
  每收到一封邮件就写 <mail-outdir>/msg-<NNNN>.eml 并回 `250 2.0.0 Ok: queued`。
"""
import os
import socket
import sys


def main(argv):
    if len(argv) != 3:
        print("usage: smtp-sink.py <port-file> <mail-outdir>", file=sys.stderr)
        return 2
    port_file, outdir = argv[1], argv[2]
    os.makedirs(outdir, exist_ok=True)
    srv = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    srv.bind(("127.0.0.1", 0))
    srv.listen(8)
    with open(port_file, "w", encoding="ascii") as fh:
        fh.write("%d\n" % srv.getsockname()[1])

    n_mail = 0
    while True:
        conn, _ = srv.accept()
        conn.settimeout(15)
        w = conn.makefile("rwb", buffering=0)
        body = []
        in_data = False
        try:
            w.write(b"220 sink ESMTP\r\n")
            while True:
                line = w.readline()
                if not line:
                    break
                text = line.rstrip(b"\r\n")
                if in_data:
                    if text == b".":
                        in_data = False
                        n_mail += 1
                        with open(os.path.join(outdir, "msg-%04d.eml" % n_mail), "wb") as fh:
                            fh.write(b"\n".join(body) + b"\n")
                        body = []
                        w.write(b"250 2.0.0 Ok: queued as SINK%04d\r\n" % n_mail)
                    else:
                        body.append(text)
                    continue
                up = text.upper()
                if up.startswith(b"EHLO") or up.startswith(b"HELO"):
                    w.write(b"250-sink\r\n250-8BITMIME\r\n250 OK\r\n")
                elif up.startswith((b"MAIL FROM", b"RCPT TO", b"RSET", b"NOOP")):
                    w.write(b"250 2.1.0 Ok\r\n")
                elif up.startswith(b"DATA"):
                    in_data = True
                    body = []
                    w.write(b"354 End data with <CR><LF>.<CR><LF>\r\n")
                elif up.startswith(b"QUIT"):
                    w.write(b"221 Bye\r\n")
                    break
                else:
                    w.write(b"250 Ok\r\n")
        except OSError:
            pass
        finally:
            conn.close()


if __name__ == "__main__":
    sys.exit(main(sys.argv))
