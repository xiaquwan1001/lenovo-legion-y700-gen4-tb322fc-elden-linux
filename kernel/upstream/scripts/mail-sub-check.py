#!/usr/bin/env python3
"""mail-sub-check.py — 内核子系统邮件列表的**订阅状态机判**（PITFALLS #815 的机制化）。

为什么有这个（2026-12-01 事故）：
  `aw88461` v1/v2/v3 共 **9 封**投到 `alsa-devel@alsa-project.org` 全被 Mailman 3 以
  `The message is being held because: The sender is in the nonmember hold list` 静默扣审 ——
  SMTP 照样回 250、patchwork 也没有、只有自己邮箱里的 hold 通知。根因不是「订阅没生效」，
  而是**订阅请求从未发出**（`device/archive/20261219-reports-old/mail-channel-hardening-20261201.md` §1）⇒ 补办后
  `13:42:47Z` 收到 Welcome 才成立。本脚本把「这个列表到底订上没有」变成可机器判的一件事。

判据口径（硬线，别放宽）：
  * 确认**只能**来自两类正面证据：① 列表自己发的 `Welcome to the "<list>" mailing list` 回执
    （箱/UID/时间可复现）；② 投递后**本人**在归档里命中（lore 本人地址 / HyperKitty 本人署名）。
    `Confirmation email sent` / `Confirmed` 只证明命令被处理，**不算**（#815 判据②）。
  * 网络不可达 ⇒ **unknown**，`--verify` 回 rc=5；绝不在探测失败时写 confirmed。
  * 黑名单（`kernel/upstream/versions/mail-rcpt-blacklist.tsv`）命中 ⇒ 该地址无论表里写什么状态都按 REJECTED。
  * 表里 `confirmed` 行必须带可复现证据串，缺证据 = 表本身非法（rc=2），不静默降级。

用法：
  kernel/upstream/scripts/mail-sub-check.py --list <addr>            # 该列表的类别、状态、证据、确认路径与动作
  kernel/upstream/scripts/mail-sub-check.py --all                    # 全表 + 每个非 confirmed 行的下一步
  kernel/upstream/scripts/mail-sub-check.py --verify <addr>          # 只读探测（lore 检索本人 / HyperKitty 只读搜索）
  kernel/upstream/scripts/mail-sub-check.py --preflight <系列目录>    # 读该目录 SEND.sh 收件人，列表订阅未确认 ⇒ rc=1
  kernel/upstream/scripts/mail-sub-check.py --selftest               # 离线：stub 注入 + 阴性对照

退出码：
  0 = 全绿（--all/--list：该范围内全部 confirmed|not-needed；--verify：拿到正面证据）
  1 = 有列表非 confirmed / not-needed（--verify：探测完成但无正面证据）
  2 = 用法或表本身有问题（列数/status 非法/confirmed 缺证据/读不到表/找不到 SEND.sh）
  5 = --verify 网络不可达（状态按 unknown 处理，不写成 confirmed）

禁止：本脚本**不发任何邮件、不登录任何站点**；`--verify` 只做匿名 GET。
"""

import argparse
import os
import re
import sys
import tempfile
import urllib.error
import urllib.parse
import urllib.request

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SUBS_PATH = os.path.join(REPO, "versions", "mail-subscriptions.tsv")
BLACKLIST_PATH = os.path.join(REPO, "versions", "mail-rcpt-blacklist.tsv")
OWN_ADDR = "xiaqinghuan@mail.ustc.edu.cn"
OWN_NAME = "Qianhui Xu"

KINDS = ("lore", "hyperkitty", "other")
STATUSES = ("confirmed", "unconfirmed", "unknown", "not-needed")
OK_STATUSES = ("confirmed", "not-needed")
COLS = ("list", "kind", "status", "since", "evidence", "note")

ADDR_RE = re.compile(r"[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}")
# 只认「列表地址」：域在白名单里，且 local part 不是 -request/-join/-leave/-owner/-bounces 这类命令别名。
LIST_DOMAIN_RE = re.compile(
    r"@(vger\.kernel\.org|lists\.linux\.dev|lists\.infradead\.org|lists\.freedesktop\.org|"
    r"lists\.linaro\.org|alsa-project\.org|lists\.osdl\.org|lists\.sourceforge\.net)$", re.I)
LIST_ALIAS_RE = re.compile(
    r"^.*-(request|join|leave|owner|bounces|subscribe|unsubscribe|help)$|"
    r"^(majordomo|listserv)$", re.I)
EMPTY_EVIDENCE_RE = re.compile(r"^[\s\-—]*(n/?a|none|unknown|tbd|\?*)?[\s\-—]*$", re.I)

# lore 的 inbox 路径**不能按列表名猜**（技能 upstream-mail-ustc 坑1）。
LORE_PATH = {
    "devicetree@vger.kernel.org": "linux-devicetree",
    "linux-kernel@vger.kernel.org": "lkml",
}
# HyperKitty 站点根（匿名搜索页都在 <base>/search）。
HK_BASE = {
    "alsa-project.org": "https://mailman.alsa-project.org/hyperkitty",
    # linaro 的 HyperKitty 挂在 /archives/（/mailman3/hyperkitty 是 404，2026-12-01 实测）
    "lists.linaro.org": "https://lists.linaro.org/archives",
    "lists.freedesktop.org": "https://lists.freedesktop.org/hyperkitty",
}
# 有些 Mailman 列表同时被 public-inbox 镜像（list@domain 已迁/双写）：
# HyperKitty 搜索拿不到证据时用它做第二探针；没有镜像的写不了，如实留 unknown。
MIRROR_INBOX = {
    "dri-devel@lists.freedesktop.org": "https://lore.kernel.org/dri-devel",
    "wayland-devel@lists.freedesktop.org": "https://lore.freedesktop.org/wayland-devel",
}


class TableError(Exception):
    """表本身非法（列数/枚举/缺证据/重复行）——调用方一律 rc=2。"""


class NetError(Exception):
    """探测不可达（超时/DNS/TLS/HTTP 5xx）——一律降级 unknown，`--verify` rc=5。"""


class PathError(Exception):
    """探测路径不存在（HTTP 404）——站点没这个列表/归档已迁走；**不是**「未订阅」的证据，rc=1。"""


# ---------------------------------------------------------------- 解析

def parse_subs(text):
    """TSV → [dict]；严格：6 列、枚举合法、confirmed 必须带证据、不许重复。"""
    rows, seen = [], {}
    for lineno, raw in enumerate(text.splitlines(), 1):
        line = raw.rstrip("\r")
        if not line.strip() or line.lstrip().startswith("#"):
            continue
        f = line.split("\t")
        if len(f) != len(COLS):
            raise TableError("第 %d 行有 %d 列，应为 6 列（list/kind/status/since/evidence/note）"
                             % (lineno, len(f)))
        row = {k: (v.strip() if k != "note" else v.strip()) for k, v in zip(COLS, f)}
        addr = row["list"].lower()
        if not ADDR_RE.fullmatch(row["list"]):
            raise TableError("第 %d 行 list 不是合法地址: %r" % (lineno, row["list"]))
        if row["kind"] not in KINDS:
            raise TableError("第 %d 行 kind=%r 非法（只允许 %s）" % (lineno, row["kind"], "|".join(KINDS)))
        if row["status"] not in STATUSES:
            raise TableError("第 %d 行 status=%r 非法（只允许 %s）"
                             % (lineno, row["status"], "|".join(STATUSES)))
        if row["status"] == "confirmed" and (len(row["evidence"]) < 12 or EMPTY_EVIDENCE_RE.match(row["evidence"])):
            raise TableError("第 %d 行 %s 标 confirmed 但证据串不可复现: %r"
                             % (lineno, row["list"], row["evidence"]))
        if addr in seen:
            raise TableError("第 %d 行 %s 与第 %d 行重复" % (lineno, row["list"], seen[addr]))
        seen[addr] = lineno
        row["list"] = addr
        rows.append(row)
    return rows


def parse_blacklist(text):
    """死地址黑名单 → {小写地址: reason}；`#` 注释与空行跳过（判定先于任何订阅状态）。"""
    bl = {}
    for line in text.splitlines():
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        f = line.split("\t")
        if f[0].strip():
            bl[f[0].strip().lower()] = (f[1].strip() if len(f) > 1 else "")
    return bl


def read_text(path):
    with open(path, encoding="utf-8") as f:
        return f.read()


def find_send_sh(series):
    """--preflight 的入参既可以是系列目录，也可以是 SEND.sh 本身。"""
    if os.path.isfile(series):
        return series
    cand = os.path.join(series, "SEND.sh")
    return cand if os.path.isfile(cand) else None


def list_addrs_from_text(text):
    """从 SEND.sh 文本里挑「列表地址」（去重保序）；个人收件人/命令别名不算。"""
    out = []
    for m in ADDR_RE.findall(text):
        a = m.lower()
        if not LIST_DOMAIN_RE.search(a):
            continue
        if LIST_ALIAS_RE.match(a.split("@", 1)[0]):
            continue
        if a not in out:
            out.append(a)
    return out


def row_by_addr(rows, addr):
    for r in rows:
        if r["list"] == addr.lower():
            return r
    return None


def guess_kind(addr):
    """表里没有的地址也要能给出探测路径（未登记的列表 = preflight 直接红）。"""
    addr = addr.lower()
    if LIST_DOMAIN_RE.search(addr):
        dom = addr.rsplit("@", 1)[1]
        return "hyperkitty" if dom in HK_BASE else "lore"
    return "other"


def lore_path(addr):
    a = addr.lower()
    if a in LORE_PATH:
        return LORE_PATH[a]
    return a.split("@", 1)[0]


def hk_base(addr):
    return HK_BASE.get(addr.lower().rsplit("@", 1)[1])


# ---------------------------------------------------------------- 只读探测

def http_get(url, timeout=20.0):
    req = urllib.request.Request(url, headers={"User-Agent": "mail-sub-check/1.0"})
    try:
        with urllib.request.urlopen(req, timeout=timeout) as r:
            return r.read().decode("utf-8", "replace")
    except urllib.error.HTTPError as e:
        if e.code == 404:
            raise PathError("HTTP 404（该站点无此列表/归档路径）")
        raise NetError("HTTP %d" % e.code)
    except (urllib.error.URLError, OSError, ValueError) as e:
        raise NetError("%s: %s" % (type(e).__name__, e))


def verify(addr, rows, fetch=None, timeout=20.0):
    """只读探测一个列表：返回 {kind, status, code, url, detail}。

    code: 0 = 拿到正面证据（本人归档命中）；1 = 探测完成但无正面证据；5 = 网络不可达。
    **不写表**——证据串由人复制进 kernel/upstream/versions/mail-subscriptions.tsv。
    """
    addr = addr.lower()
    fetch = fetch or (lambda url: http_get(url, timeout))
    row = row_by_addr(rows, addr)
    kind = row["kind"] if row else guess_kind(addr)
    res = {"addr": addr, "kind": kind, "status": "unknown", "code": 5, "url": "", "detail": ""}

    if kind == "other":
        res.update(status="not-needed", code=0, detail="非列表通道，无订阅概念")
        return res

    if kind == "lore":
        return probe_lore(addr, "https://lore.kernel.org/%s" % lore_path(addr), res, fetch)

    # hyperkitty / Mailman3：匿名只读搜索页，不登录
    base = hk_base(addr)
    if not base:
        res.update(code=1, detail="无 HyperKitty 站点根映射，无法探测（补 HK_BASE 或人工核）")
        return res
    url = "%s/search?mlist=%s&q=%s" % (base, urllib.parse.quote(addr, safe=""),
                                       urllib.parse.quote(OWN_ADDR, safe=""))
    res["url"] = url
    mirror = MIRROR_INBOX.get(addr)
    try:
        page = fetch(url)
    except NetError as e:
        res["detail"] = "网络不可达（降级 unknown）: %s" % e
        return res
    except PathError as e:
        if mirror:
            return probe_lore(addr, mirror, res, fetch, prefix="HyperKitty 搜索页 404，改查镜像：")
        res.update(code=1, detail="HyperKitty %s ⇒ 该列表归档路径不可用（不是「未订阅」的证据）" % e)
        return res
    hits = len(re.findall(r"/message/[A-Z0-9]{16,}/", page))
    if hits == 0 and mirror:
        return probe_lore(addr, mirror, res, fetch, prefix="HyperKitty 搜索 0 条，改查镜像：")
    if hits == 0:
        res.update(code=1, detail="HyperKitty 搜索 0 条消息 ⇒ 无判据（不是「未订阅」的证明）")
        return res
    if OWN_ADDR.lower() not in page.lower() and OWN_NAME.lower() not in page.lower():
        res.update(code=1, detail="命中 %d 条但页面无本人署名 ⇒ 不算确认" % hits)
        return res
    res.update(status="confirmed", code=0, detail="HyperKitty 命中 %d 条且含本人署名" % hits)
    return res


def probe_lore(addr, inbox_url, res, fetch, prefix=""):
    """public-inbox Atom 检索：只认**作者就是本人**的 entry。"""
    url = "%s/?q=f%%3A%s&x=A" % (inbox_url, urllib.parse.quote(OWN_ADDR, safe=""))
    res["url"] = url
    try:
        page = fetch(url)
    except (NetError, PathError) as e:
        res["detail"] = "%s%s ⇒ 降级 unknown" % (
            "网络不可达: " if isinstance(e, NetError) else "", e)
        res["code"] = 5 if isinstance(e, NetError) else 1
        return res
    emails = [e.lower() for e in re.findall(r"<email>([^<]+)</email>", page)]
    mine = [e for e in emails if e == OWN_ADDR.lower()]
    if not emails:
        res.update(code=1, detail="%sAtom 里 0 条 entry ⇒ 无判据" % prefix)
        return res
    if not mine:
        res.update(code=1, detail="%s命中 %d 条 entry 但作者都不是本人（%s）⇒ 不算确认"
                   % (prefix, len(emails), emails[0]))
        return res
    res.update(status="confirmed", code=0,
               detail="%s本人归档命中 %d 条（%s 于 %s）" % (prefix, len(mine), OWN_ADDR,
                                                        inbox_url.rstrip("/").rsplit("/", 1)[-1]))
    return res


# ---------------------------------------------------------------- 确认路径

def confirm_actions(addr, kind):
    """每个列表「怎么订 + 要什么回执」的动作清单（本脚本只输出，不发信）。"""
    a = addr.lower()
    if kind == "other":
        return ["非列表通道（MR/GitHub 评论），无订阅动作。"]
    common = ["拿到 `Welcome to the \"<list>\" mailing list` 后，把箱/UID/时间写进 "
              "kernel/upstream/versions/mail-subscriptions.tsv 的 evidence 列（status=confirmed）。"]
    if kind == "lore":
        dom = a.rsplit("@", 1)[1]
        local = a.split("@", 1)[0]
        act = []
        if dom == "vger.kernel.org":
            act.append("入口（技能 §3 实测）：发信 To: %s+subscribe@vger.kernel.org，Subject/正文 `subscribe`；"
                       "回 confirm 信后收 Welcome。" % local)
        elif dom == "lists.infradead.org":
            act.append("入口：https://lists.infradead.org/mailman/listinfo/%s 网页订阅（需回确认信）→ Welcome。"
                       % local)
        else:
            act.append("入口：从该列表自己发出的信头取 `List-Subscribe:`（#815 判据①）；没有信头就"
                       "查 https://subspace.kernel.org/%s.html。" % dom)
        act.append("备用确认：投一版到该列表后用 `--verify %s` 查**本人**归档命中（lore 的 "
                   "/%s/）。" % (a, lore_path(a)))
        return act + common
    base = hk_base(a)
    return [
        "入口：%s/ 列表页先登录（Postorius 登录态），或按 #815 从信头取 `List-Subscribe: <mailto:%s-join@%s>`；"
        "Mailman3 命令入口 = %s-request@%s 正文 `join`。" % (base or "HyperKitty", a.split("@")[0],
                                                          a.rsplit("@", 1)[1], a.split("@")[0],
                                                          a.rsplit("@", 1)[1]),
        "Mailman 坑（kernel/interconnect/archive/20261219-reports-old/coresight-list-subscribe-20261127.md §0）：回 confirm 可能被当成**站点注册** "
        "token ⇒ 报 `No confirmation token found` 时不要连发，直接走网页登录态。",
        "只读复核：`--verify %s`（匿名搜 HyperKitty，不登录不发信）。" % a,
    ] + common


# ---------------------------------------------------------------- 门禁

def preflight(series, rows, blacklist):
    """读系列 SEND.sh 的列表收件人，逐条判订阅状态。返回 (rc, lines)。"""
    send_sh = find_send_sh(series)
    if not send_sh:
        return 2, ["[ERR]  %s 下没有 SEND.sh ⇒ 无法读收件人（先备 SEND.sh）" % series]
    try:
        addrs = list_addrs_from_text(read_text(send_sh))
    except OSError as e:
        return 2, ["[ERR]  读不到 %s: %s" % (send_sh, e)]
    lines = ["== 系列 %s：SEND.sh = %s" % (os.path.basename(os.path.dirname(send_sh) or send_sh),
                                        os.path.relpath(send_sh, REPO))]
    if not addrs:
        lines.append("== 0 个列表收件人（只发给个人维护者）⇒ 无订阅要求")
        return 0, lines

    lines.append("== 列表收件人 %d 个：%s" % (len(addrs), ", ".join(addrs)))
    bad = []
    for a in addrs:
        if a in blacklist:
            lines.append("[FAIL] %-42s blacklist 命中（%s）：列表地址本身已判死，先修黑名单" %
                         (a, blacklist[a] or "-"))
            bad.append(a)
            continue
        row = row_by_addr(rows, a)
        if row is None:
            lines.append("[FAIL] %-42s 未登记在 kernel/upstream/versions/mail-subscriptions.tsv（先订阅 + 拿 Welcome 回执）" % a)
            bad.append(a)
            continue
        if row["status"] in OK_STATUSES:
            lines.append("[ok]   %-42s %-11s %-10s since %s" %
                         (a, row["kind"], row["status"], row["since"] or "-"))
        else:
            lines.append("[FAIL] %-42s %-11s %-10s since %s | %s" %
                         (a, row["kind"], row["status"], row["since"] or "-", row["note"][:70]))
            bad.append(a)
    if bad:
        lines.append("== 结论：%d/%d 个列表未确认订阅 ⇒ 拒发（先订阅 + 拿 Welcome 回执）"
                     % (len(bad), len(addrs)))
        for a in bad:
            lines.append("   --list %s   # 看确认路径与本轮该拿什么回执" % a)
        return 1, lines
    lines.append("== 结论：%d/%d 个列表 confirmed/not-needed" % (len(addrs), len(addrs)))
    return 0, lines


# ---------------------------------------------------------------- 自测

def selftest():
    ok = True

    def want(cond, what):
        nonlocal ok
        print(("  [ok]   " if cond else "  [FAIL] ") + what)
        ok = ok and bool(cond)

    def raises(fn, what, exc=TableError):
        try:
            fn()
        except exc as e:
            want(True, "%s（报错: %s）" % (what, str(e)[:60]))
            return
        except Exception as e:  # 错类型也算不过
            want(False, "%s → 抛了 %s 而不是 %s" % (what, type(e).__name__, exc.__name__))
            return
        want(False, "%s → 竟然通过了" % what)

    GOOD = ("# 注释行\n"
            "\n"
            "alsa-devel@alsa-project.org\thyperkitty\tconfirmed\t2026-12-01\t"
            "Welcome INBOX[10595] 2026-12-01T13:42:47Z\t#815 事故列表\n"
            "linux-leds@vger.kernel.org\tlore\tunknown\t2026-12-01\tlore 被 Anubis 挡，patchwork 未索引\t待补核\n"
            "some-mr@example.org\tother\tnot-needed\t2026-12-01\t非列表通道\t无订阅概念\n")
    rows = parse_subs(GOOD)
    want([r["list"] for r in rows] == ["alsa-devel@alsa-project.org", "linux-leds@vger.kernel.org",
                                       "some-mr@example.org"], "解析：注释/空行跳过，6 列就位")
    want(parse_subs("a@vger.kernel.org\tlore\tconfirmed\t2026-12-01\t" + "x" * 20 + "\tn\n")[0]["status"]
         == "confirmed", "阳性对照：带证据的 confirmed 放行")

    # ---- 阴性对照（#1..#9）：每条都必须被拦住 ----
    raises(lambda: parse_subs("a@vger.kernel.org\tlore\tconfirmed\t-\n"), "阴性1 TSV 列数错（4 列，表要求 6 列）")
    raises(lambda: parse_subs("a@vger.kernel.org\tlore\tmaybe\t2026-12-01\tevidence-string-here\tn\n"),
           "阴性2 status 非法（maybe）")
    raises(lambda: parse_subs("a@vger.kernel.org\tmailman\tunknown\t2026-12-01\tevidence-string-here\tn\n"),
           "阴性3 kind 非法（mailman）")
    raises(lambda: parse_subs("a@vger.kernel.org\tlore\tconfirmed\t2026-12-01\t-\tn\n"),
           "阴性4 假 confirmed 缺 evidence")
    raises(lambda: parse_subs("not-an-address\tlore\tunknown\t2026-12-01\tevidence-string-here\tn\n"),
           "阴性5 list 不是合法地址")

    # 阴性6：lore 拿到 entry，但作者不是本人 ⇒ 不许 confirmed
    other = "<feed><entry><author><name>Someone Else</name><email>someone@example.com</email></author></entry></feed>"
    r = verify("linux-leds@vger.kernel.org", rows, fetch=lambda u: other)
    want(r["status"] != "confirmed" and r["code"] == 1,
         "阴性6 lore 命中但地址不是本人 ⇒ 不 confirmed（code=%d）" % r["code"])
    # 阴性7：HyperKitty 空结果 ⇒ 不许 confirmed
    r = verify("alsa-devel@alsa-project.org", rows, fetch=lambda u: "<html>0 messages</html>")
    want(r["status"] != "confirmed" and r["code"] == 1,
         "阴性7 HyperKitty 空结果 ⇒ 不 confirmed（code=%d）" % r["code"])
    # 阴性8：网络不可达 ⇒ unknown 且 code=5（绝不 confirmed）
    def dead(url):
        raise NetError("URLError: timed out")

    def gone(url):
        raise PathError("HTTP 404（该站点无此列表/归档路径）")
    for addr in ("alsa-devel@alsa-project.org", "linux-leds@vger.kernel.org"):
        r = verify(addr, rows, fetch=dead)
        want(r["status"] == "unknown" and r["code"] == 5,
             "阴性8 网络不可达 ⇒ unknown/rc=5（%s: %s）" % (addr, r["detail"][:40]))

    # 阴性8b：探测路径 404（归档已迁走）⇒ 不 confirmed，且不是 rc=5（那是网络不可达）
    r = verify("freedreno@lists.freedesktop.org", rows, fetch=gone)
    want(r["status"] != "confirmed" and r["code"] == 1,
         "阴性8b 探测路径 404 ⇒ 不 confirmed 且 rc=1（不是网络不可达 rc=5，code=%d）" % r["code"])

    # 阳性对照：本人归档命中 / HyperKitty 含本人署名
    mine = ("<feed><entry><author><name>%s</name><email>%s</email></author></entry></feed>"
            % (OWN_NAME, OWN_ADDR))
    r = verify("linux-leds@vger.kernel.org", rows, fetch=lambda u: mine)
    want(r["status"] == "confirmed" and r["code"] == 0, "阳性对照：lore 本人归档命中 ⇒ confirmed")
    hk = ('<a href="/hyperkitty/list/alsa-devel@alsa-project.org/message/ABCDEFGHIJKLMNOPQRST/">x</a>'
          " Qianhui Xu")
    r = verify("alsa-devel@alsa-project.org", rows, fetch=lambda u: hk)
    want(r["status"] == "confirmed" and r["code"] == 0, "阳性对照：HyperKitty 命中且含本人署名 ⇒ confirmed")

    # ---- 阴性9：preflight 三种拦法（unknown 拦 / 黑名单同命中 / 未登记）----
    tmp = tempfile.mkdtemp(prefix="mail-sub-selftest.")
    try:
        def mk(name, lists):
            d = os.path.join(tmp, name)
            os.makedirs(d)
            with open(os.path.join(d, "SEND.sh"), "w", encoding="utf-8") as f:
                f.write("#!/bin/bash\n"
                        "git send-email --to=robh@kernel.org --cc='%s' p.patch\n"
                        "git send-email --to=xiaqinghuan@mail.ustc.edu.cn --cc='alsa-devel-request@alsa-project.org'\n"
                        % ",".join(lists))
            return d

        d = mk("green", ["alsa-devel@alsa-project.org"])
        rc, out = preflight(d, rows, {})
        want(rc == 0, "阳性对照：列表全 confirmed ⇒ preflight rc=0（-request 别名不计入）")
        want(not any("alsa-devel-request@alsa-project.org" in l for l in out),
             "阴性9a 命令别名（-request@）不当列表收件人")

        d = mk("unknown", ["alsa-devel@alsa-project.org", "linux-leds@vger.kernel.org"])
        rc, out = preflight(d, rows, {})
        want(rc == 1 and any("linux-leds@vger.kernel.org" in l and l.startswith("[FAIL]") for l in out),
             "阴性9b unknown 状态 ⇒ preflight rc=1 并点名该列表")

        d = mk("unlisted", ["freedreno@lists.freedesktop.org"])
        rc, out = preflight(d, rows, {})
        want(rc == 1 and any("未登记" in l for l in out),
             "阴性9c 表里没有该列表（#815 原场景）⇒ preflight rc=1")

        d = mk("black", ["alsa-devel@alsa-project.org"])
        rc, out = preflight(d, rows, {"alsa-devel@alsa-project.org": "test-554"})
        want(rc == 1 and any("blacklist" in l for l in out),
             "阴性9d 黑名单地址同命中 ⇒ 即便表里 confirmed 也 rc=1")

        d = os.path.join(tmp, "nosendsh")
        os.makedirs(d)
        rc, out = preflight(d, rows, {})
        want(rc == 2, "阴性9e 系列缺 SEND.sh ⇒ rc=2（调用方降级 warn，不判红）")
    finally:
        for root, dirs, files in os.walk(tmp, topdown=False):
            for fn in files:
                os.unlink(os.path.join(root, fn))
            for dd in dirs:
                os.rmdir(os.path.join(root, dd))
        os.rmdir(tmp)

    # ---- 真实表自检：必须能解析（列数/枚举/证据线）----
    try:
        real = parse_subs(read_text(SUBS_PATH))
        want(len(real) > 0, "真实表 kernel/upstream/versions/mail-subscriptions.tsv 可解析（%d 行）" % len(real))
    except (TableError, OSError) as e:
        want(False, "真实表解析失败: %s" % e)

    print("selftest: " + ("PASS" if ok else "FAIL"))
    return 0 if ok else 1


# ---------------------------------------------------------------- main

def load_tables(args):
    try:
        rows = parse_subs(read_text(args.subs))
    except OSError as e:
        print("mail-sub-check: 读不到订阅表 %s: %s" % (args.subs, e), file=sys.stderr)
        raise SystemExit(2)
    try:
        blacklist = parse_blacklist(read_text(args.blacklist))
    except OSError as e:
        print("mail-sub-check: 读不到黑名单 %s: %s（本轮按空表跑）" % (args.blacklist, e), file=sys.stderr)
        blacklist = {}
    return rows, blacklist


def main():
    ap = argparse.ArgumentParser(add_help=True)
    ap.add_argument("--list", metavar="ADDR")
    ap.add_argument("--all", action="store_true")
    ap.add_argument("--verify", metavar="ADDR")
    ap.add_argument("--preflight", metavar="SERIES_DIR")
    ap.add_argument("--subs", metavar="PATH", default=SUBS_PATH)
    ap.add_argument("--blacklist", metavar="PATH", default=BLACKLIST_PATH)
    ap.add_argument("--timeout", type=float, default=20.0)
    ap.add_argument("--selftest", action="store_true")
    a = ap.parse_args()

    if a.selftest:
        return selftest()
    if not any([a.list, a.all, a.verify, a.preflight]):
        ap.print_help()
        return 2

    try:
        rows, blacklist = load_tables(a)
    except TableError as e:
        print("mail-sub-check: 订阅表非法: %s" % e, file=sys.stderr)
        return 2

    if a.preflight:
        rc, lines = preflight(a.preflight, rows, blacklist)
        print("\n".join(lines))
        return rc

    if a.verify:
        addr = a.verify.lower()
        r = verify(addr, rows, timeout=a.timeout)
        print("list:   %s" % addr)
        print("kind:   %s" % r["kind"])
        print("probe:  %s" % (r["url"] or "-"))
        print("VERDICT: %s (rc=%d) | %s" % (r["status"].upper(), r["code"], r["detail"]))
        row = row_by_addr(rows, addr)
        print("table:  %s" % (("%s since %s" % (row["status"], row["since"])) if row
                              else "未登记在 kernel/upstream/versions/mail-subscriptions.tsv"))
        if r["code"] == 0:
            print("证据串（可粘进表里）：%s HTTP 200（%s 命中本人）"
                  % (r["url"], r["kind"]))
        else:
            print("注意：探测不到 ≠ 未订阅/未投递（Anubis/出口被挡/索引滞后都长这样）⇒ 状态保持 unknown。")
        return r["code"]

    if a.list:
        addr = a.list.lower()
        row = row_by_addr(rows, addr)
        if row is None:
            print("list:   %s" % addr)
            print("table:  未登记（kind 猜测 = %s）" % guess_kind(addr))
            print("verdict: UNKNOWN")
            for line in confirm_actions(addr, guess_kind(addr)):
                print("  - " + line)
            return 1
        print("list:     %s" % row["list"])
        print("kind:     %s" % row["kind"])
        print("status:   %s (since %s)" % (row["status"], row["since"] or "-"))
        print("evidence: %s" % (row["evidence"] or "-"))
        print("note:     %s" % (row["note"] or "-"))
        if addr in blacklist:
            print("verdict:  REJECTED（该地址在 kernel/upstream/versions/mail-rcpt-blacklist.tsv：%s）" % blacklist[addr])
            return 1
        print("verdict:  %s" % ("OK" if row["status"] in OK_STATUSES else "BLOCKED（投递前必须确认）"))
        print("确认路径 / 动作：")
        for line in confirm_actions(addr, row["kind"]):
            print("  - " + line)
        return 0 if row["status"] in OK_STATUSES else 1

    # --all
    bad = []
    print("%-42s %-11s %-10s %-10s %s" % ("list", "kind", "status", "since", "evidence/note"))
    for row in rows:
        print("%-42s %-11s %-10s %-10s %s" % (row["list"], row["kind"], row["status"],
                                             row["since"] or "-",
                                             (row["evidence"] or "-")[:78]))
        if row["status"] not in OK_STATUSES or row["list"] in blacklist:
            bad.append(row["list"])
    n_conf = sum(1 for r in rows if r["status"] == "confirmed")
    n_nn = sum(1 for r in rows if r["status"] == "not-needed")
    print("== %d 个列表：confirmed=%d not-needed=%d unconfirmed=%d unknown=%d（黑名单命中 %d）=="
          % (len(rows), n_conf, n_nn,
             sum(1 for r in rows if r["status"] == "unconfirmed"),
             sum(1 for r in rows if r["status"] == "unknown"),
             sum(1 for r in rows if r["list"] in blacklist)))
    if bad:
        print("下一步（逐个）：")
        for addr in bad:
            row = row_by_addr(rows, addr)
            print("  * %s [%s/%s] %s" % (addr, row["kind"], row["status"], row["note"][:90]))
            print("      动作：python3 kernel/upstream/scripts/mail-sub-check.py --list %s" % addr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
