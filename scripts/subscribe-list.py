#!/usr/bin/env python3
"""subscribe-list.py — 给 Mailman3 列表发 join 订阅请求（一次性运维件，2026-12-01）。

用法: python3 scripts/subscribe-list.py <list-join@host> [<list-join@host> ...]
判据: 每封 Result: 250 = 已受理；真正的订阅成立 = 随后回 confirm 并收到 Welcome（#815）。
"""
import email.utils
import json
import keyring
import smtplib
import ssl
import sys

HOST = "smtp.ustc.edu.cn"
PORT = 465
USER = "xiaqinghuan@mail.ustc.edu.cn"

pw = keyring.get_password("smtp", USER)
if not pw:
    sys.exit("keyring 取不到 SMTP 密码（#803）⇒ 需图形会话重试")

results = []
for rcpt in sys.argv[1:]:
    mid = email.utils.make_msgid(domain="mail.ustc.edu.cn")
    msg = (
        f"From: Qianhui Xu <{USER}>\n"
        f"To: {rcpt}\n"
        f"Subject: subscribe\n"
        f"Date: {email.utils.formatdate(localtime=False)}\n"
        f"Message-ID: {mid}\n"
        "\n"
        "subscribe\n"
    )
    ctx = ssl.create_default_context()
    with smtplib.SMTP_SSL(HOST, PORT, context=ctx, timeout=60) as s:
        s.login(USER, pw)
        refused = s.sendmail(USER, [rcpt], msg)
    ok = not refused
    results.append({"to": rcpt, "ok": ok, "mid": mid, "refused": refused})
    print(f"{rcpt}: {'250 ok' if ok else 'REFUSED ' + str(refused)}  MID {mid}")

with open("out/mail-20261203/subscribe-mids.json", "w") as f:
    json.dump(results, f, indent=1, ensure_ascii=False)
sys.exit(0 if all(r["ok"] for r in results) else 1)
