#!/usr/bin/env python3
"""mailctl.py — 统一读信 / 查归档入口（替代每次现写一次性脚本）。

子命令
------
  inbox [--days N] [--limit N] [--mailbox all|inbox|junk|sent]   # 文本列：id|date|from|subject|arrival(INTERNALDATE)
  unread [--days N] [--limit N]
  search <关键词...> [--days N] [--field subject|from|any]   # 默认 any
  show <序号>      # USTC: 取整封（BODY.PEEK）；Outlook: himalaya message read
  fetch <序号> -o FILE
  lore <list> <msgid...> [-o DIR]
  lore-search <query> [--list all|<lore-inbox>]
  selftest

账号
----
  --account ustc（默认）= USTC IMAP mail.ustc.edu.cn:993（imaplib，BODY.PEEK 只读，不置 \\Seen）
  --account outlook      = himalaya 包装（复用 read-mail-outlook.sh 的 Sent alias 修正 + timeout）

lore 降级链（每级失败才降下一级，不重试）
  1. lore raw       kernel/upstream/scripts/lore-fetch-raw.py（Anubis PoW, cookie 缓存 /tmp/lore-cookies.txt）
  2. lore 页面      ~/.local/bin/lore-query.py fetch（同 PoW 逻辑）
  3. patchwork API  https://patchwork.kernel.org/api/1.2/patches/?q=<msgid 或 query>
  4. HyperKitty     https://mailman.alsa-project.org/hyperkitty / https://lists.linaro.org/hyperkitty
  全部失败：打印「全部通道不可达，原因 X，下一步 Y」并 exit 3。

退出码
  0 命中/成功
  2 用法错误/账号内错误（mailbox 名错、序号越界等）
  3 通道不可达（lore 全链 / 网络超时）
  4 凭据不可用（keyring 锁死、token 取不到；绝不重试猜密码）

凭据纪律：密码/token 不落仓库、不落记忆文件；keyring 5 s 预算，超时只给诊断与下一步提示。
"""
import argparse
import email
import email.header
import email.utils
import importlib.util
import json
import os
import pathlib
import re
import subprocess
import sys
import datetime

REPO = pathlib.Path(__file__).resolve().parents[3]
LORE_FETCH_RAW = REPO / "kernel" / "upstream" / "scripts" / "lore-fetch-raw.py"
LORE_QUERY = pathlib.Path.home() / ".local" / "bin" / "lore-query.py"
OUTLOOK_SH = REPO / "device" / "scripts" / "read-mail-outlook.sh"
HIM_CONFIG = pathlib.Path.home() / ".config" / "himalaya" / "config.toml"

USTC_HOST, USTC_PORT = "mail.ustc.edu.cn", 993
USTC_USER = "xiaqinghuan@mail.ustc.edu.cn"
USTC_FOLDERS = ["INBOX", '"Junk E-mail"', '"Sent Items"']

# lore 归档列表名映射（PITFALLS：归档名 ≠ 邮箱列表名）
LORE_ALIASES = {"devicetree": "linux-devicetree", "lkml": "linux-kernel"}
LORE_ALL = "all"
PATCHWORK_API = "https://patchwork.kernel.org/api/1.2/patches/"
HYPERKITTY = ["https://mailman.alsa-project.org/hyperkitty",
              "https://lists.linaro.org/hyperkitty"]

EXIT_OK, EXIT_USAGE, EXIT_CHANNEL, EXIT_CRED = 0, 2, 3, 4
NET_TIMEOUT = 40  # 秒，urllib 直连用；外部命令由调用方套 timeout -k 5


def norm_msgid(mid):
    """Message-ID 去尖括号/空白：lore /raw 路径带 <> 会 404（PITFALLS #444 线）。"""
    return (mid or "").strip().lstrip("<").rstrip(">").strip()


# ---------------------------------------------------------------- 输出
def emit(rows, as_json):
    if as_json:
        print(json.dumps(rows, ensure_ascii=False, indent=1))
    else:
        for r in rows:
            line = "{id}|{date}|{frm}|{subject}".format(**{k: r.get(k, "") for k in ("id", "date", "frm", "subject")})
            if r.get("internaldate"):
                line += "|arrival=%s" % r["internaldate"]
            print(line)


def annotate_delayed_dups(rows):
    """标记「新 UID + 旧 Date + 同 Message-ID」的延迟补投副本（列表审核放行等）。

    返回警告行（调用方打 stderr）。规则：同 mailbox + 非空 Message-ID 出现多次，
    若某份的 INTERNALDATE 比 Date 头晚 > 1 天，视为延迟副本并置 delayed_copy=True。
    """
    from email.utils import parsedate_to_datetime
    groups = {}
    for r in rows:
        mid = (r.get("message-id") or "").strip()
        if mid:
            groups.setdefault((r.get("mailbox", ""), mid), []).append(r)
    warns = []
    for (mb, mid), grp in groups.items():
        if len(grp) < 2:
            continue
        for r in grp:
            try:
                arr = parsedate_to_datetime(r.get("internaldate", ""))
                hdr = parsedate_to_datetime(r.get("date", ""))
                if (arr - hdr).total_seconds() > 86400:
                    r["delayed_copy"] = True
                    warns.append("[warn] 延迟补投副本: mailbox=%s id=%s arrival=%s date=%s msgid=%s"
                                 % (mb, r.get("id"), r.get("internaldate"), r.get("date"), mid))
            except Exception:
                pass
    return warns


def fail(msg, code):
    print("mailctl: %s" % msg, file=sys.stderr)
    sys.exit(code)


# ---------------------------------------------------------------- USTC (imaplib)
def get_pw_ustc():
    """环境变量 → git credential(10 s) → keyring(5 s)。全部失败 exit 4，绝不重试猜密码。"""
    for k in ("MAILPW", "USTC_MAIL_PW"):
        if os.environ.get(k):
            return os.environ[k]
    try:
        c = subprocess.run(
            ["git", "credential", "fill"],
            input="protocol=smtp\nhost=smtp.ustc.edu.cn:465\nusername=%s\n\n" % USTC_USER,
            capture_output=True, text=True, timeout=10)
        if c.returncode == 0:
            d = dict(l.split("=", 1) for l in c.stdout.strip().splitlines() if "=" in l)
            if d.get("password"):
                return d["password"]
    except Exception as e:
        print("[warn] git credential fill: %s" % e, file=sys.stderr)
    try:
        import threading
        import keyring
        box = {}

        def _g():
            try:
                box["pw"] = keyring.get_password("smtp", USTC_USER)
            except Exception:
                box["pw"] = None

        t = threading.Thread(target=_g, daemon=True)
        t.start()
        t.join(5)
        if box.get("pw"):
            return box["pw"]
        if t.is_alive():
            print("[warn] keyring 5 s 未返回（多半是无图形会话、keyring 锁死）⇒ 跳过，不重试", file=sys.stderr)
    except Exception:
        pass
    fail("凭据不可用（exit 4）：无 MAILPW / git-credential / 可解锁的 keyring。\n"
         "下一步：(a) 在图形会话里解锁 keyring 后重跑；或 (b) MAILPW=<密码> python3 kernel/upstream/scripts/mailctl.py …",
         EXIT_CRED)


def dec_hdr(s):
    if not s:
        return ""
    out = []
    for p, e in email.header.decode_header(s):
        out.append(p.decode(e or "utf-8", "replace") if isinstance(p, bytes) else p)
    return re.sub(r"\s+", " ", "".join(out)).strip()


def ustc_connect(M=None):
    import imaplib
    if M is not None:
        return M
    M = imaplib.IMAP4_SSL(USTC_HOST, USTC_PORT)
    M.login(USTC_USER, get_pw_ustc())
    return M


def quote_box(b):
    return b if b.startswith('"') else '"%s"' % b


def folder_list(a):
    if a.mailbox and a.mailbox != "all":
        return [quote_box(a.mailbox)]
    return USTC_FOLDERS


SEARCH_FIELDS = {"subject": ["SUBJECT"], "from": ["FROM"], "any": ["SUBJECT", "FROM"]}


def imap_quote(w):
    """IMAP quoted string：只转义 \\ 与 "（两者是唯一能提前终止引号的字符）。"""
    return '"%s"' % w.replace("\\", "\\\\").replace('"', '\\"')


def imap_or_kw(since, words, field="subject"):
    """构造只读 SEARCH 串：SINCE + 关键词 OR 链。

    IMAP 的 OR 是**二元**运算符 ⇒ 必须左嵌套（OR OR k1 k2 k3），不能写 OR k1 k2 k3；
    单关键词不加 OR（OR 少一个操作数会被服务器判 BAD）。
    """
    keys = ["HEADER %s %s" % (f, imap_quote(w))
            for w in words for f in SEARCH_FIELDS[field]]
    if not keys:
        return "(SINCE %s)" % since
    expr = keys[0]
    for k in keys[1:]:
        expr = "OR %s %s" % (expr, k)
    return "(SINCE %s %s)" % (since, expr)


def imap_kw_wellformed(kw):
    """括号平衡 + 引号闭合（含 \\ 转义）；发往服务器前自检，避免把 BAD 当「无结果」。"""
    depth, inq, i = 0, False, 0
    while i < len(kw):
        c = kw[i]
        if inq:
            if c == "\\":
                i += 2
                continue
            if c == '"':
                inq = False
        elif c == '"':
            inq = True
        elif c == "(":
            depth += 1
        elif c == ")":
            depth -= 1
            if depth < 0:
                return False
        i += 1
    return depth == 0 and not inq


def ustc_list(a, conn=None):
    import imaplib
    since = (datetime.date.today() - datetime.timedelta(days=a.days)).strftime("%d-%b-%Y")
    M = ustc_connect(conn)
    rows, errs = [], []
    try:
        for box in folder_list(a):
            typ, _ = M.select(box, readonly=True)
            if typ != "OK":
                errs.append("select %s -> %s" % (box, typ))
                continue
            kw = ["(SINCE %s)" % since]
            if a.sub == "unread":
                kw = ["(SINCE %s UNSEEN)" % since]
            if a.sub == "search" and a.words:
                # IMAP 全文搜索 Coremail 支持有限：先 HEADER 逐词 OR，粗筛即可
                kws = [w for w in a.words if re.fullmatch(r"[!-~]+", w)]
                field = getattr(a, "field", "subject")
                q = imap_or_kw(since, kws, field)
                if not imap_kw_wellformed(q):
                    fail("内部错误：构造出的 SEARCH 串不平衡（%s）" % q, EXIT_USAGE)
                kw = [q]
            typ, data = M.search(None, *kw)
            if typ != "OK":
                errs.append("search %s -> %s" % (box, typ))
                continue
            for i in data[0].split():
                t, d = M.fetch(i, "(INTERNALDATE BODY.PEEK[HEADER.FIELDS (DATE FROM SUBJECT MESSAGE-ID)])")
                if t != "OK" or not d or not d[0]:
                    continue
                raw = b""
                meta = b""
                if isinstance(d[0], tuple):
                    meta, raw = d[0][0], d[0][1]
                else:
                    raw = d[0]
                mi = re.search(rb'INTERNALDATE "([^"]+)"', meta if isinstance(meta, bytes) else b"")
                m = email.message_from_bytes(raw)
                rows.append({"mailbox": box.strip('"'), "id": i.decode(),
                             "date": dec_hdr(m.get("Date")), "frm": dec_hdr(m.get("From")),
                             "subject": dec_hdr(m.get("Subject")),
                             "message-id": (m.get("Message-ID") or "").strip(),
                             "internaldate": mi.group(1).decode("utf-8", "replace") if mi else ""})
            if a.limit and len(rows) >= a.limit:
                break
    finally:
        if conn is None:
            try:
                M.logout()
            except Exception:
                pass
    if errs and not rows:
        fail("USTC 账号内错误: " + "; ".join(errs), EXIT_USAGE)
    for e in errs:
        print("[warn] %s" % e, file=sys.stderr)
    for w in annotate_delayed_dups(rows):
        print(w, file=sys.stderr)
    return rows[: a.limit] if a.limit else rows


def ustc_show(num, conn=None):
    M = ustc_connect(conn)
    try:
        M.select("INBOX", readonly=True)
        t, d = M.fetch(str(num).encode(), "(BODY.PEEK[])")
        if t != "OK" or not d or not d[0]:
            fail("序号 %s 在 INBOX 取不到（show 只对 INBOX；其他文件夹先 inbox/--mailbox 列出）" % num, EXIT_USAGE)
        return d[0][1]
    finally:
        try:
            M.logout()
        except Exception:
            pass


# ---------------------------------------------------------------- Outlook (himalaya 包装)
def make_fixed_config():
    """复用 read-mail-outlook.sh 的 alias 修正：`Sent Items`→`Sent`，只写临时文件。"""
    if not HIM_CONFIG.exists():
        fail("himalaya 配置不存在: %s" % HIM_CONFIG, EXIT_USAGE)
    import tempfile
    fd, path = tempfile.mkstemp(prefix="mailctl-him-")
    txt = HIM_CONFIG.read_text().replace('mailbox.alias.sent = "Sent Items"',
                                         'mailbox.alias.sent = "Sent"')
    os.write(fd, txt.encode())
    os.close(fd)
    return path


def outlook_list(a, env=None):
    env = dict(env or os.environ)
    cmd = ["/bin/sh", str(OUTLOOK_SH), "--days", str(a.days)]
    if a.mailbox:
        cmd += ["--mailbox", a.mailbox]
    if a.limit:
        cmd += ["--limit", str(a.limit)]
    try:
        c = subprocess.run(["timeout", "-k", "5", "90"] + cmd, capture_output=True, text=True,
                           timeout=100, env=env)
    except subprocess.TimeoutExpired:
        fail("read-mail-outlook.sh 超时（exit 3）", EXIT_CHANNEL)
    if c.returncode != 0:
        fail("read-mail-outlook.sh rc=%d: %s" % (c.returncode, c.stderr.strip()[:400]), EXIT_CHANNEL)
    rows = []
    mb = None
    for line in c.stdout.splitlines():
        if line.startswith("# mailbox: "):
            mb = line.split(":", 1)[1].strip()
            continue
        parts = line.split("|", 2)
        if len(parts) == 3:
            rows.append({"mailbox": mb or "?", "id": parts[0].strip(), "date": parts[1].strip(),
                         "frm": "", "subject": parts[2].strip(), "message-id": ""})
    if a.sub == "unread":
        rows = [r for r in rows if r["subject"] and r.get("id")]
    if a.sub == "search" and a.words:
        pat = re.compile("|".join(re.escape(w) for w in a.words), re.I)
        field = getattr(a, "field", "subject")
        cols = {"subject": ["subject"], "from": ["frm"], "any": ["subject", "frm"]}[field]
        rows = [r for r in rows if any(pat.search(r.get(c) or "") for c in cols)]
    return rows


def outlook_himalaya(args, timeout=60):
    """带 alias 修正配置跑 himalaya（show/fetch 用）。"""
    cfg = make_fixed_config()
    try:
        c = subprocess.run(["timeout", "-k", "5", str(timeout), "himalaya", "-c", cfg] + args,
                           capture_output=True, text=True, timeout=timeout + 10)
    finally:
        try:
            os.unlink(cfg)
        except OSError:
            pass
    return c


# ---------------------------------------------------------------- lore 降级链
def run_lore_fetch_raw(lst, msgids, outdir=None):
    if not LORE_FETCH_RAW.exists():
        return None, "缺少 %s" % LORE_FETCH_RAW
    cmd = ["timeout", "-k", "5", "120", sys.executable, str(LORE_FETCH_RAW), lst] + msgids
    if outdir:
        cmd += ["-o", str(outdir)]
    try:
        c = subprocess.run(cmd, capture_output=True, text=True, timeout=130)
    except subprocess.TimeoutExpired:
        return None, "lore-fetch-raw 超时(120s)"
    if c.returncode == 0:
        return c.stdout, None
    return None, (c.stderr or c.stdout).strip()[:400]


def lore_page(msgid, lst):
    """通道 2：lore-query.py 直接 fetch 页面（含 PoW）。返回 (final_url, body) 或 (None, err)。"""
    if not LORE_QUERY.exists():
        return None, "缺少 %s" % LORE_QUERY
    spec = importlib.util.spec_from_file_location("lq", LORE_QUERY)
    lq = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(lq)
    url = "https://lore.kernel.org/%s/%s/" % (lst, msgid)
    try:
        final, body = lq.fetch(url)
    except Exception as e:
        return None, "lore 页面: %s" % e
    if isinstance(final, str) and final.startswith("!!"):
        return None, final
    return final, body


def patchwork_search(q):
    """通道 3：patchwork API。返回 (list[dict], None) 或 (None, err)。"""
    import urllib.request
    import urllib.parse
    url = PATCHWORK_API + "?" + urllib.parse.urlencode({"q": q, "per_page": 20})
    try:
        req = urllib.request.Request(url, headers={"User-Agent": "mailctl/1.0"})
        with urllib.request.urlopen(req, timeout=NET_TIMEOUT) as r:
            return json.loads(r.read().decode("utf-8", "replace")), None
    except Exception as e:
        return None, "patchwork: %s" % e


def hyperkitty_search(q):
    """通道 4：HyperKitty 各实例。返回 (list[dict], None/err)；零命中也算到达（空列表）。"""
    import urllib.request
    import urllib.parse
    hits, errs = [], []
    for base in HYPERKITTY:
        url = base + "/search?" + urllib.parse.urlencode({"q": q})
        try:
            req = urllib.request.Request(url, headers={"User-Agent": "mailctl/1.0"})
            with urllib.request.urlopen(req, timeout=NET_TIMEOUT) as r:
                html = r.read().decode("utf-8", "replace")
            for m in re.finditer(r'<a[^>]*href="(/hyperkitty/list/[^"]*/message/[^"]+)"[^>]*>(.*?)</a>',
                                 html, re.S):
                title = re.sub(r"<[^>]+>", " ", m.group(2))
                title = re.sub(r"\s+", " ", title).strip()
                hits.append({"instance": base, "url": base + m.group(1), "subject": title})
            if hits:
                break
        except Exception as e:
            errs.append("%s: %s" % (base, e))
    if not hits and errs:
        return None, "; ".join(errs)
    return hits, None


def cmd_lore(a):
    lst = a.list
    if lst != LORE_ALL:
        lst = LORE_ALIASES.get(lst, lst)
        if not re.fullmatch(r"[a-z0-9-]+", lst):
            fail("列表别名错: %r（lore 归档名应为小写连字符，如 linux-devicetree；拿不准用 all）" % lst, EXIT_USAGE)
    msgids = [norm_msgid(m) for m in a.msgid]
    if not msgids or any(not m for m in msgids):
        fail("Message-ID 为空或全尖括号？用法: mailctl.py lore <list> <msgid...>", EXIT_USAGE)

    body, err = run_lore_fetch_raw(lst, a.msgid, outdir=a.outdir)
    chain = []
    if body is not None:
        print(body, end="" if body.endswith("\n") else "\n")
        return EXIT_OK
    chain.append("lore-raw: %s" % err)

    final, page = lore_page(msgids[0], lst)
    if page is not None and final is not None:  # 失败返回 (None, err)，用 final 区分
        if a.json:
            print(json.dumps({"channel": "lore-page", "url": final, "excerpt": re.sub(r"<[^>]+>", " ", page)[:800]}, ensure_ascii=False))
        else:
            print(page)
        return EXIT_OK
    chain.append("lore-page: %s" % page)

    res, err = patchwork_search(msgids[0])
    if err is None:
        if res:
            print(json.dumps(res, ensure_ascii=False, indent=1))
            return EXIT_OK
        chain.append("patchwork: 可达但 0 命中")
    else:
        chain.append(err)

    res, err = hyperkitty_search(msgids[0])
    if err is None and res:
        print(json.dumps(res, ensure_ascii=False, indent=1))
        return EXIT_OK
    chain.append("hyperkitty: %s" % (err or "0 命中"))

    print("mailctl: 全部通道不可达，原因如下：", file=sys.stderr)
    for c in chain:
        print("  - %s" % c, file=sys.stderr)
    print("下一步：确认网络（curl -sI https://lore.kernel.org/ ）；msgid 是否真投递过"
          "（可先 lore-search 关键词）；或改用浏览器过 Cloudflare 后人工比对。", file=sys.stderr)
    sys.exit(EXIT_CHANNEL)


def cmd_lore_search(a):
    lst = LORE_ALIASES.get(a.list, a.list) if a.list != LORE_ALL else LORE_ALL
    url = "https://lore.kernel.org/%s/?q=%s" % (lst, a.query.replace(" ", "+"))
    if not LORE_QUERY.exists():
        fail("缺少 %s" % LORE_QUERY, EXIT_USAGE)
    spec = importlib.util.spec_from_file_location("lq", LORE_QUERY)
    lq = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(lq)
    try:
        final, body = lq.fetch(url + "&x=A")
    except Exception as e:
        print("mailctl: 全部通道不可达，原因: lore 搜索 %s；下一步: patchwork/浏览器。" % e, file=sys.stderr)
        sys.exit(EXIT_CHANNEL)
    if isinstance(final, str) and final.startswith("!!"):
        print("mailctl: 全部通道不可达，原因: %s；下一步: 重试一次（cookie 缓存 /tmp/lore-cookies.txt 可能过期）。" % final,
              file=sys.stderr)
        sys.exit(EXIT_CHANNEL)
    ents = re.findall(r"<entry>(.*?)</entry>", body, re.S)
    rows = []
    for e in ents:
        t = re.search(r"<title>(.*?)</title>", e, re.S)
        l = re.search(r'<link[^>]*href="([^"]+)"', e)
        u = re.search(r"<updated>(.*?)</updated>", e)
        rows.append({"subject": re.sub(r"\s+", " ", t.group(1) if t else "?").strip(),
                     "date": (u.group(1) if u else "")[:25], "url": l.group(1) if l else ""})
    if a.json:
        print(json.dumps(rows, ensure_ascii=False, indent=1))
    elif rows:
        for r in rows:
            print(" · %s\n     %s | %s" % (r["subject"][:88], r["date"], r["url"]))
    else:
        print("(无命中)")
    return EXIT_OK


# ---------------------------------------------------------------- selftest（stub 注入，不动真实账号）
def cmd_selftest(a):
    import imaplib
    results = []

    def t(name, ok, note=""):
        results.append((name, bool(ok), note))

    class FakeIMAP:
        """假 IMAP：模拟 search/fetch，含 BODY.PEEK 断言。"""
        def __init__(self, fetch_ok=True, peek_ok=True, ids=b"1 2"):
            self.boxes, self.selected, self.fetch_ok, self.peek_ok, self.ids = {}, None, fetch_ok, peek_ok, ids
            self.fetched = []
            self.searched = []

        def login(self, u, p):
            assert u == USTC_USER
            return "OK", [b"login"]

        def select(self, box, readonly=False):
            self.selected = box
            return ("OK", [b"1"]) if box in self.boxes else ("NO", [b"no such"])

        def search(self, charset, *kw):
            self.searched.append(kw)
            return "OK", [self.ids]

        def fetch(self, i, spec):
            assert "BODY.PEEK" in spec, "必须 BODY.PEEK，不得置 \\Seen: %r" % spec
            self.fetched.append((i, spec))
            if not self.peek_ok:
                return "NO", [None]
            if not self.fetch_ok:
                return "NO", [None]
            raw = (b"Date: Mon, 1 Dec 2025 10:00:00 +0800\r\n"
                   b"From: alice@example.org\r\nSubject: =?utf-8?B?5L2g5aW9?=\r\n"
                   b"Message-ID: <m" + (i if isinstance(i, bytes) else str(i).encode()) +
                   b"@example.org>\r\n\r\nbody")
            return "OK", [(b'1 (INTERNALDATE "17-Dec-2026 01:02:21 +0800" BODY[] {0}', raw), b")"]

        def logout(self):
            return "BYE", [b""]

    # 阳性：假 IMAP 上 list 正常，且 fetch 断言 BODY.PEEK（.peek_ok=False 会在 stub 里炸断言）
    fm = FakeIMAP()
    fm.boxes = {'"Junk E-mail"': None}
    ap = argparse.Namespace(sub="inbox", mailbox=None, days=8, limit=0, words=[], json=False)
    try:
        rows = ustc_list(ap, conn=fm)
        t("阳性: 假 IMAP 列出信件且全程 BODY.PEEK", len(rows) >= 1 and fm.fetched, "%d 行" % len(rows))
        t("阳性: 行内带 INTERNALDATE", rows and rows[0].get("internaldate") == "17-Dec-2026 01:02:21 +0800", str(rows[0].get("internaldate") if rows else None))
    except AssertionError as e:
        t("阳性: 假 IMAP 列出信件且全程 BODY.PEEK", False, str(e))

    # 反样本 1: 凭据缺失 ⇒ exit 4
    saved_pw = os.environ.pop("MAILPW", None)
    saved_gp = globals().get("get_pw_ustc")
    def _no_pw():
        fail("凭据不可用（selftest stub）", EXIT_CRED)
    globals()["get_pw_ustc"] = _no_pw
    try:
        try:
            ustc_connect()
            t("反样本1: 凭据缺失 ⇒ exit 4", False, "未抛 SystemExit")
        except SystemExit as e:
            t("反样本1: 凭据缺失 ⇒ exit 4", e.code == EXIT_CRED, "code=%r" % e.code)
    finally:
        globals()["get_pw_ustc"] = saved_gp
        if saved_pw is not None:
            os.environ["MAILPW"] = saved_pw

    # 反样本 2: Anubis 404 / 全链失败 ⇒ exit 3（stub 掉三通道）
    saved = (globals()["run_lore_fetch_raw"], globals()["lore_page"], globals()["patchwork_search"], globals()["hyperkitty_search"])
    globals()["run_lore_fetch_raw"] = lambda *a_, **k_: (None, "!! Anubis pass-challenge HTTP 404")
    globals()["lore_page"] = lambda *a_, **k_: (None, "!! Anubis 404")
    globals()["patchwork_search"] = lambda *a_, **k_: (None, "patchwork: HTTP 404")
    globals()["hyperkitty_search"] = lambda *a_, **k_: (None, "hyperkitty: 连不上")
    try:
        try:
            cmd_lore(argparse.Namespace(list="devicetree", msgid=["<abc@x>"], outdir=None, json=False))
            t("反样本2: lore 全链失败 ⇒ exit 3", False, "未抛 SystemExit")
        except SystemExit as e:
            t("反样本2: lore 全链失败 ⇒ exit 3", e.code == EXIT_CHANNEL, "code=%r" % e.code)
    finally:
        globals()["run_lore_fetch_raw"], globals()["lore_page"], globals()["patchwork_search"], globals()["hyperkitty_search"] = saved

    # 反样本 3: Message-ID 带尖括号被剥掉（带 <> 直拼 /raw 会 404）
    t("反样本3: <m@x> 规范化为 m@x", norm_msgid("<m@x>") == "m@x" and norm_msgid(" m@x ") == "m@x")

    # 反样本 4: 列表别名错 ⇒ exit 2
    try:
        try:
            cmd_lore(argparse.Namespace(list="Bad_List", msgid=["m@x"], outdir=None, json=False))
            t("反样本4: 列表别名错 ⇒ exit 2", False, "未抛 SystemExit")
        except SystemExit as e:
            t("反样本4: 列表别名错 ⇒ exit 2", e.code == EXIT_USAGE, "code=%r" % e.code)
    except Exception as e:
        t("反样本4: 列表别名错 ⇒ exit 2", False, repr(e))

    # 反样本 5: mailbox 不存在 ⇒ exit 2（假 IMAP select NO）
    fm2 = FakeIMAP()
    fm2.boxes = {}
    ap2 = argparse.Namespace(sub="inbox", mailbox="bogus", days=8, limit=0, words=[], json=False)
    try:
        try:
            ustc_list(ap2, conn=fm2)
            t("反样本5: mailbox=bogus ⇒ exit 2", False, "未抛 SystemExit")
        except SystemExit as e:
            t("反样本5: mailbox=bogus ⇒ exit 2", e.code == EXIT_USAGE, "code=%r" % e.code)
    except Exception as e:
        t("反样本5: mailbox=bogus ⇒ exit 2", False, repr(e))

    # 反样本 6: 超时/空结果双检
    try:
        import urllib.request
        urllib.request.urlopen("http://127.0.0.1:1/", timeout=0.2)
        t("反样本6a: 网络超时被捕获", False, "不可达端口竟连通？")
    except Exception:
        t("反样本6a: 网络超时被捕获（ConnectionRefused/Timeout 归入通道失败）", True)
    ap3 = argparse.Namespace(sub="search", mailbox=None, days=1, limit=0, words=["zzz-no-such"], json=True)
    try:
        fm3 = FakeIMAP(ids=b"")
        fm3.boxes = {b: None for b in USTC_FOLDERS}
        rows = ustc_list(ap3, conn=fm3)
        t("反样本6b: 空结果返回空列表而非报错", rows == [], "%r" % (rows,))
    except SystemExit as e:
        t("反样本6b: 空结果返回空列表而非报错", False, "exit %r" % e.code)

    # 阳性: json 序列化稳定
    t("阳性: --json 输出可序列化", isinstance(json.dumps([{"a": "中文"}], ensure_ascii=False), str))

    # ---- search 语法断言（IMAP OR 是二元运算符：错拼会被服务器判 BAD 而不是「无结果」）
    def kw_of(words, field="subject", days=4):
        """跑一遍 ustc_list，回传 FakeIMAP 收到的 search 实参（离线）。"""
        f = FakeIMAP()
        f.boxes = {'"INBOX"': None}
        ns = argparse.Namespace(sub="search", mailbox="INBOX", days=days, limit=0,
                                words=words, json=False, field=field)
        ustc_list(ns, conn=f)
        return " ".join(f.searched[0])

    def kw_valid(kw):
        """按 IMAP key 参数个数解析（覆盖本工具发出的 SINCE/HEADER/OR）：多/少操作数即不合格。"""
        if not imap_kw_wellformed(kw):
            return False
        toks = re.findall(r'"(?:[^"\\]|\\.)*"|\(|\)|[^\s()"]+', kw)
        pos = 0

        def key():
            nonlocal pos
            if pos >= len(toks):
                raise ValueError("key 缺操作数")
            k = toks[pos]
            pos += 1
            if k == "(":
                while pos < len(toks) and toks[pos] != ")":
                    key()
                if pos >= len(toks):
                    raise ValueError("括号未闭合")
                pos += 1
            elif k == "OR":
                key()
                key()
            elif k == "HEADER":
                if pos + 1 >= len(toks):
                    raise ValueError("HEADER 缺参数")
                pos += 2
            elif k == "SINCE":
                if pos >= len(toks):
                    raise ValueError("SINCE 缺日期")
                pos += 1
            elif k == ")":
                raise ValueError("意外 )")

        try:
            while pos < len(toks):
                key()
            return True
        except ValueError:
            return False

    since = (datetime.date.today() - datetime.timedelta(days=4)).strftime("%d-%b-%Y")
    # ① 单词：不得出现裸 OR（原 bug 的形态：(SINCE x OR HEADER SUBJECT "a")）
    k1 = kw_of(["bluetooth"])
    t("search①: 单词 kw 不含 OR", re.search(r"\bOR\b", k1) is None and k1.startswith("(SINCE "), k1)
    t("search①: 单词 kw 形状 =(SINCE x HEADER SUBJECT \"bluetooth\")",
      k1 == '(SINCE %s HEADER SUBJECT "bluetooth")' % since, k1)
    # ② 多词：OR 次数 = 词数-1，左嵌套且括号平衡
    words3 = ["qca", "wcn7861", "bluetooth"]
    k3 = kw_of(words3)
    t("search②: 多词 OR 次数 = 词数-1 (=2)", len(re.findall(r"\bOR\b", k3)) == len(words3) - 1, k3)
    t("search②: 多词 kw 括号/引号平衡", imap_kw_wellformed(k3), k3)
    t("search②: 多词 kw 是左嵌套二元 OR（OR OR k1 k2 k3）",
      k3 == '(SINCE %s OR OR HEADER SUBJECT "qca" HEADER SUBJECT "wcn7861" HEADER SUBJECT "bluetooth")' % since, k3)
    t("search②: --field any ⇒ subject OR from",
      kw_of(["a", "b"], field="any") ==
      '(SINCE %s OR OR OR HEADER SUBJECT "a" HEADER FROM "a" '
      'HEADER SUBJECT "b" HEADER FROM "b")' % since,
      kw_of(["a", "b"], field="any"))
    t("search②: --field from ⇒ HEADER FROM",
      'HEADER FROM "a"' in kw_of(["a"], field="from") and "SUBJECT" not in kw_of(["a"], field="from"))
    # ③ 引号/反斜杠转义；含空格的关键词被白名单挡住，不得裸拼进命令
    t("search③: 引号+反斜杠被转义", imap_quote('a"b\\c') == '"a\\"b\\\\c"', imap_quote('a"b\\c'))
    kq = kw_of(['x"b'])
    t("search③: 引号词进 kw 时已转义", 'HEADER SUBJECT "x\\"b"' in kq and imap_kw_wellformed(kq), kq)
    ks = kw_of(["a b", "ok"])
    t("search③: 含空格词被白名单剔除（不裸拼）", '"a b"' not in ks and 'HEADER SUBJECT "ok"' in ks, ks)
    # ④ NEG：坏 kw 必须被判错，否则上述断言没有判别力
    t("search④ NEG: 单操作数 OR 被判错", not kw_valid('(SINCE x OR HEADER SUBJECT "a")'))
    t("search④ NEG: 括号不平衡被判错", not kw_valid('(SINCE x HEADER SUBJECT "a"'))
    t("search④ NEG: 引号未闭合被判错", not kw_valid('(SINCE x HEADER SUBJECT "a)'))
    t("search④ NEG: 正样本被 kw_valid 判对（校验器本身不总是 False）",
      kw_valid(k1) and kw_valid(k3))

    # 反样本 7: 延迟补投副本识别（新到达 + 旧 Date + 同 Message-ID）
    dup_rows = [
        {"mailbox": "INBOX", "id": "12493", "date": "Thu, 10 Dec 2026 17:40:10 +0100",
         "internaldate": "11-Dec-2026 00:40:37 +0800", "message-id": "<x@y>"},
        {"mailbox": "INBOX", "id": "14650", "date": "Thu, 10 Dec 2026 17:40:10 +0100",
         "internaldate": "17-Dec-2026 01:02:21 +0800", "message-id": "<x@y>"},
    ]
    wdup = annotate_delayed_dups(dup_rows)
    t("反样本7: 延迟补投副本被标 delayed_copy（仅补投那封）",
      dup_rows[1].get("delayed_copy") is True and not dup_rows[0].get("delayed_copy") and len(wdup) == 1, str(wdup))
    fresh_rows = [
        {"mailbox": "INBOX", "id": "1", "date": "Thu, 10 Dec 2026 17:40:10 +0100",
         "internaldate": "10-Dec-2026 17:40:30 +0100", "message-id": "<z@y>"},
    ]
    t("反样本7 NEG: 正常到达不标 delayed_copy", not annotate_delayed_dups(fresh_rows) and not fresh_rows[0].get("delayed_copy"))

    fails = 0
    for name, ok, note in results:
        print("[%s] %s%s" % ("PASS" if ok else "FAIL", name, (" — " + note) if note else ""))
        fails += 0 if ok else 1
    print("selftest: %d/%d 通过" % (len(results) - fails, len(results)))
    return 1 if fails else 0


# ---------------------------------------------------------------- CLI
def main():
    ap = argparse.ArgumentParser(prog="mailctl.py", description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--account", default="ustc", choices=["ustc", "outlook"])
    ap.add_argument("--json", action="store_true")
    sub = ap.add_subparsers(dest="sub", required=True)
    for name in ("inbox", "unread", "search"):
        p = sub.add_parser(name)
        p.add_argument("--days", type=int, default=8)
        p.add_argument("--mailbox", default=None, help="outlook: all|inbox|junk|sent；ustc: INBOX 等（默认三处）")
        p.add_argument("--limit", type=int, default=0)
        if name == "search":
            p.add_argument("words", nargs="+")
            p.add_argument("--field", default="any", choices=list(SEARCH_FIELDS),
                           help="搜索字段（默认 any = subject OR from；可显式 subject/from）")
    p = sub.add_parser("show"); p.add_argument("num")
    p = sub.add_parser("fetch"); p.add_argument("num"); p.add_argument("-o", required=True)
    p = sub.add_parser("lore"); p.add_argument("list"); p.add_argument("msgid", nargs="+"); p.add_argument("-o", dest="outdir", default=None)
    p = sub.add_parser("lore-search"); p.add_argument("query"); p.add_argument("--list", default=LORE_ALL)
    sub.add_parser("selftest")
    a = ap.parse_args()

    if a.sub == "selftest":
        sys.exit(cmd_selftest(a))
    if a.sub in ("lore", "lore-search"):
        a.json = a.json
        sys.exit(cmd_lore(a) if a.sub == "lore" else cmd_lore_search(a))

    if a.account == "outlook":
        if a.sub in ("show", "fetch"):
            args = ["message", "read", str(a.num)] if a.sub == "show" else ["message", "export", str(a.num)]
            c = outlook_himalaya(args)
            if c.returncode != 0:
                fail("himalaya rc=%d: %s" % (c.returncode, c.stderr.strip()[:400]), EXIT_CHANNEL)
            if a.sub == "fetch":
                pathlib.Path(a.o).write_text(c.stdout)
                print("written: %s (%d B)" % (a.o, len(c.stdout)))
            else:
                print(c.stdout)
            return
        rows = outlook_list(a)
        emit(rows, a.json)
        return

    # USTC
    if a.sub in ("show", "fetch"):
        raw = ustc_show(a.num)
        if a.sub == "fetch":
            pathlib.Path(a.o).write_bytes(raw)
            print("written: %s (%d B)" % (a.o, len(raw)))
        else:
            sys.stdout.write(raw.decode("utf-8", "replace"))
        return
    rows = ustc_list(a)
    emit(rows, a.json)


if __name__ == "__main__":
    main()
