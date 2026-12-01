#!/usr/bin/env python3
"""mail-rcpt-check.py — 发信前逐收件人做 SMTP RCPT 预检（空发件人 + 不投数据）。

为什么有这个（2026-12-01 事故）：
  `aw88461 v1/v2/v3` 三次投递每次各带 **3 封退信**，真因只有一个 —— Cc 里的
  `wangweidong.a@awinic.com` 是从**下游树 MAINTAINERS** 抄来的厂商地址，
  上游 `MAINTAINERS` 里根本没有这条（`AW88395` 0 命中），`awinic.com` 的 MX 直接
  `554 RCPT (...) dosn't exist`。列表侧全部 250、patchwork 正常归档 ⇒ **每一封
  都是「其余收件人成功 + 单个死地址被拒」**，噪声全落在自己邮箱里，不修就一直攒。

判据口径（三态，不混）：
  OK        RCPT 返回 2xx          ⇒ 该地址这台 MX 接受
  REJECTED  5xx **且回执点名该收件人**（doesn't exist / user unknown / recipient rejected）
                                   ⇒ 地址本身不成立，**不该写进 Cc**
  UNKNOWN   * 5xx 但回执说的是**探测源**被挡（`Client host [x] blocked using zen.spamhaus.org`
              `Service unavailable`、本机 smtp 的 503 等）—— 那是探针出口的问题，不是地址死活
            * 4xx / 连接失败 / 无 MX / greylisting
            ⇒ **一律不构成判据**，别据此改名单
  退码：0 = 无 REJECTED；1 = 有 REJECTED；2 = 用法错。
  ⇒ 也就是说：OK 才有正面证据，UNKNOWN 不能当「地址活着」用（技能 `upstream-mail-ustc` 同口径）。

用法：
  scripts/mail-rcpt-check.py someone@example.com [more...]
  scripts/mail-rcpt-check.py --from-send-sh patches/upstream/<系列>/SEND.sh
  scripts/mail-rcpt-check.py --from-send-sh <path> --json      # 机读
  scripts/mail-rcpt-check.py --selftest                        # 离线：只验解析与分类逻辑

注意：
  * 探针只做 `EHLO` / `MAIL FROM:<我方地址>` / `RCPT TO:` / `QUIT`，**不发正文**。
    `MAIL FROM:<>` 不能用作探针：空发件人是 bounce 语义，列表会直接 5xx 拒（实测
    `linux-sound@vger.kernel.org` 回「Auto-replies and bounces…」）⇒ 假 REJECTED。
  * 本机出网必须走默认代理 env 时，SMTP(25) 通常不能穿 HTTP 代理 ⇒ 需要直连可达；
    探针失败就记 UNKNOWN，不要据此判定地址死活（与 PITFALLS「代理结论先实证」同一条纪律）。
  * 单地址超时默认 12 s；`--timeout N` 可调。
"""

import argparse
import json
import re
import smtplib
import socket
import subprocess
import sys

ADDR_RE = re.compile(r"[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}")


def parse_recipients(text):
    """从 SEND.sh 风格的文本里挑出邮箱地址（去重、保序）。"""
    out, seen = [], set()
    for m in ADDR_RE.findall(text):
        key = m.lower()
        if key not in seen:
            seen.add(key)
            out.append(m)
    return out


def mx_hosts(domain):
    """返回 MX 主机列表（按优先级）；没有 MX 就退化成域名本身（RFC 5321 隐式 MX）。"""
    try:
        p = subprocess.run(["dig", "+short", "MX", domain], capture_output=True,
                           text=True, timeout=12)
        rows = []
        for line in p.stdout.splitlines():
            f = line.split()
            if len(f) == 2 and f[1].endswith("."):
                rows.append((int(f[0]), f[1].rstrip(".")))
        if rows:
            return [h for _, h in sorted(rows)]
    except Exception:
        pass
    try:
        socket.getaddrinfo(domain, 25)
        return [domain]
    except Exception:
        return []


def check(addr, timeout, sender="xiaqinghuan@mail.ustc.edu.cn"):
    domain = addr.rsplit("@", 1)[1]
    hosts = mx_hosts(domain)
    if not hosts:
        return {"addr": addr, "mx": None, "class": "UNKNOWN",
                "code": None, "detail": "无 MX 且域名不可解析"}
    host = hosts[0]
    try:
        s = smtplib.SMTP(host, 25, timeout=timeout)
        try:
            s.ehlo_or_helo_if_needed()
            s.mail(sender)   # 空发件人 = bounce 语义，列表会 5xx 拒（实测 linux-sound@）
            code, msg = s.rcpt(addr)
        finally:
            try:
                s.quit()
            except Exception:
                pass
    except Exception as e:
        return {"addr": addr, "mx": host, "class": "UNKNOWN", "code": None,
                "detail": "%s: %s" % (type(e).__name__, e)}
    detail = msg.decode("utf-8", "replace") if isinstance(msg, bytes) else str(msg)
    detail = detail.strip()
    return {"addr": addr, "mx": host, "class": classify(code, detail, addr),
            "code": code, "detail": detail}


SRC_BLOCK_PAT = re.compile(
    r"client host|spamhaus|service unavailable|blocked using|bad sequence|too many|"
    r"rate limit|try again later|access denied", re.I)
ADDR_BAD_PAT = re.compile(
    r"doesn'?t exist|does not exist|no such (?:user|mailbox)|user unknown|"
    r"unknown (?:user|recipient)|recipient address rejected|mailbox unavailable|"
    r"address rejected|invalid recipient", re.I)


def classify(code, detail, addr):
    """三态分类：只看「回执说的是谁的问题」，不看到码就下结论。"""
    if detail is None:
        return "UNKNOWN"
    if 200 <= code < 300:
        return "OK"
    if 400 <= code < 500:
        return "UNKNOWN"
    if 500 <= code < 600:
        # 先排除「探测源被挡 / 服务不可用」这类与地址无关的 5xx
        if SRC_BLOCK_PAT.search(detail) and not ADDR_BAD_PAT.search(detail):
            return "UNKNOWN"
        # 再要求回执点名了收件人（wl.com 那种 "RCPT (a@b) dosn't exist"）
        if ADDR_BAD_PAT.search(detail) or addr.lower() in detail.lower():
            return "REJECTED"
        return "UNKNOWN"
    return "UNKNOWN"


def selftest():
    ok = True

    def want(cond, what):
        nonlocal ok
        print(("  [ok]   " if cond else "  [FAIL] ") + what)
        ok = ok and cond

    want(parse_recipients('TO="a@x.org b@y.org"\nCC="b@y.org,c@z.io"') ==
         ["a@x.org", "b@y.org", "c@z.io"], "解析去重且保序")
    want(parse_recipients("no addresses here") == [], "空输入 ⇒ 空列表")
    want(parse_recipients("xa@b.c-d.org") == ["xa@b.c-d.org"], "连字符域名不误切")
    # 分类：用真实回执样本（含阴性对照），离线可跑
    want(classify(250, "2.1.5 OK", "a@b.org") == "OK", "2xx ⇒ OK")
    want(classify(554, "RCPT (wangweidong.a@awinic.com) dosn't exist",
                  "wangweidong.a@awinic.com") == "REJECTED",
         "5xx 点名收件人不存在 ⇒ REJECTED（2026-12-01 真样本）")
    want(classify(554, "5.7.1 Service unavailable; Client host [36.59.148.173] "
                       "blocked using zen.spamhaus.org", "linux-kernel@vger.kernel.org") == "UNKNOWN",
         "阴性对照：探测源被封 ⇒ **不许**判 REJECTED")
    want(classify(503, "bad sequence of commands", "me@mail.ustc.edu.cn") == "UNKNOWN",
         "阴性对照：本机 smtp 503 ⇒ UNKNOWN")
    want(classify(451, "4.7.1 greylisted", "a@b.org") == "UNKNOWN", "4xx ⇒ UNKNOWN")
    want(classify(554, "recipient address rejected", "a@b.org") == "REJECTED",
         "5xx + recipient address rejected ⇒ REJECTED")
    print("selftest: " + ("PASS" if ok else "FAIL"))
    return 0 if ok else 1


def main():
    ap = argparse.ArgumentParser(add_help=True)
    ap.add_argument("addrs", nargs="*")
    ap.add_argument("--from-send-sh", metavar="PATH")
    ap.add_argument("--timeout", type=int, default=12)
    ap.add_argument("--mail-from", default="xiaqinghuan@mail.ustc.edu.cn",
                    help="探针的 MAIL FROM（必须是非空真地址，空发件人是 bounce 语义会被列表拒）")
    ap.add_argument("--json", action="store_true")
    ap.add_argument("--selftest", action="store_true")
    a = ap.parse_args()

    if a.selftest:
        return selftest()

    addrs = list(a.addrs)
    if a.from_send_sh:
        try:
            addrs += parse_recipients(open(a.from_send_sh, encoding="utf-8").read())
        except OSError as e:
            print("mail-rcpt-check: 读不到 %s: %s" % (a.from_send_sh, e), file=sys.stderr)
            return 2
    if not addrs:
        print("mail-rcpt-check: 没有收件人（给地址或 --from-send-sh）", file=sys.stderr)
        return 2

    rows = [check(x, a.timeout, a.mail_from) for x in dict.fromkeys(addrs)]
    if a.json:
        print(json.dumps(rows, ensure_ascii=False, indent=1))
    else:
        for r in rows:
            print("%-9s %-45s %-4s %s" % (r["class"], r["addr"], r["code"] or "-",
                                          (r["mx"] or "-") + " | " + r["detail"][:90]))
        bad = [r for r in rows if r["class"] == "REJECTED"]
        unk = [r for r in rows if r["class"] == "UNKNOWN"]
        print("== %d 个收件人：OK=%d REJECTED=%d UNKNOWN=%d ==" %
              (len(rows), len(rows) - len(bad) - len(unk), len(bad), len(unk)))
        if bad:
            print("   硬拒地址（发信前删掉或换成上游 MAINTAINERS 里的现址）：" +
                  ", ".join(r["addr"] for r in bad))
        if unk:
            print("   注意：UNKNOWN 不是判据（可能 greylist/网络/代理），别据此改名单。")
    return 1 if any(r["class"] == "REJECTED" for r in rows) else 0


if __name__ == "__main__":
    sys.exit(main())
