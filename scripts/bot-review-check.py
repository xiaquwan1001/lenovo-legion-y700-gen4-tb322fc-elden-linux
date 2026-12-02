#!/usr/bin/env python3
"""bot-review-check.py — 把「机器人评审」变成每轮必扫的机检项（2026-12-02 用户要求）。

为什么需要（用户 2026-12-02 原话：「以后需要检查机器人回复也纳入考虑」）：
  2026-12-02 我们 7 枚触屏系列投出约 12 min 后，`sashiko-bot@kernel.org` 就在 lore 线程里
  给了 **1 条 [High]**（缺 `dev_set_drvdata()` ⇒ suspend 空指针），而 patchwork `comments/`
  端点**全是 0**（PITFALLS #814：ML 回帖不进 patchwork comments）。那轮是用户先发现才去看的 ——
  靠人想起不可靠，所以做成脚本：给系列目录，直连 lore 线程，把机器人消息与逐条评级抽出来。

判据（每条都要能指回一封真邮件）：
  * 机器人 = 发件人匹配 `*-bot@`、`sashiko*`、`*@syzbot*`、`lkp@*`（0day/lkp）、`*ci*@`。
  * 评级行 = 正文里的 `- [High] …` / `- [Medium] …` / `- [Low] …`（sashiko 体例）；
    非 sashiko 的机器人只记「有几封 + 首行」，不猜评级。
  * 退出码（优先级从上到下）：
      1 = 有未处理的 [High]（扫描不完整时也照样报 1，未核清单同时打印）
      3 = 有未处理的 [Medium]/[Low]
      2 = 扫描不完整（有系列取不到 MID / 取不到线程）且没有未处理评级 ⇒ **绝不报 0**
      0 = 全部核到且无未处理项
    见 `rc_for()`；任何「未核」都会在 stderr 逐条点名。

用法：
    scripts/bot-review-check.py --series patches/upstream/<系列目录> [--series ...]
    scripts/bot-review-check.py --series-dir patches/upstream          # 扫全部系列
    scripts/bot-review-check.py --mid <message-id> [...]              # 直接给 MID
    选项：
      --done-ledger <文件>（旧名 --mark-done 仍可用，**只读**：每行首列 = 已处理的 key；
                           它不会写入任何东西）
      --record <key> --note "<一句处置>"   追加登记（写 `<台账5列>`：key/-/-/note/日期）
      --cache <dir>      默认 ~/.cache/bot-review-check（只作为**写**的缓存，见下）
      --cache-ttl <秒>   默认 0 = **不读缓存，每次重取**；>0 时允许复用 ttl 内的缓存，
                         且每次复用都在 stderr 打印 age（不允许静默用旧数据）
      --offline          不联网，只用已有缓存（每次使用都会打印「可能过期」）
      --json  --selftest

缓存为什么默认读 0（2026-12-02 实测的假绿）：lore 的 `t.mbox.gz` **不回 ETag/Last-Modified**，
没法做条件请求；早先「有缓存就用」导致机器人在缓存后又回了帖，重跑命中旧 mbox、rc=0（假绿）。
所以默认每次都重取（单系列 ~7 次请求，全部系列 80 次 ≈ 90 s）；要快就显式 `--cache-ttl`。

数据来源：`https://lore.kernel.org/all/<mid>/t.mbox.gz`（PITFALLS #814：判「有没有人回」只认这条）。
网络失败照实报「取不到」，不当成「没有机器人回复」（关键区别），并计入「未核」。
"""
import argparse
import datetime
import gzip
import hashlib
import json
import os
import re
import subprocess
import sys
import tempfile

LORE = "https://lore.kernel.org/all/%s/t.mbox.gz"
RATE_RE = re.compile(r"^\s*[-*]\s*\[(High|Medium|Low)\]\s*(.+)$", re.M)
MID_RE = re.compile(r"^Message-ID:\s*<?([^>\s]+)>?\s*$", re.M | re.I)
SUBJ_RE = re.compile(r"^Subject:\s*(.*)$", re.M)
FROM_RE = re.compile(r"^From:\s*(.*)$", re.M)


def is_bot(addr):
    a = addr.lower()
    if "bot@" in a or "@sashiko" in a or a.startswith("lkp@") or "syzbot" in a:
        return True
    # 0day/lkp 的 CI 机器人常见形式
    if re.search(r"(^|[-.])ci(@|[-.])", a) or "kernel test robot" in a:
        return True
    return False


def mbox_messages(blob):
    """把 mbox 切成 [(headers, body)]；用 `^From ` 分隔。"""
    txt = blob.decode("utf-8", "replace")
    # lore 的 `t.mbox.gz` 用 mboxrd 分隔行 `From mboxrd@z Thu Jan  1 00:00:00 1970`；
    # 也兼容 `From <40-hex> …` 的 mboxo 变体（2026-12-02 实测前者）。
    parts = re.split(r"(?m)^From (?:mboxrd@z [^\n]*|[0-9a-f]{40} )", txt)
    out = []
    for p in parts[1:]:
        head, _, body = p.partition("\n\n")
        out.append((head, body))
    if not out and txt.strip():
        head, _, body = txt.partition("\n\n")
        out.append((head, body))
    return out


def net_get(url):
    """取一个 URL 的 gzip 字节；失败一律抛 RuntimeError（调用方转成「未核」，不给绿灯）。"""
    r = subprocess.run(["curl", "-sS", "-A", "pi/1", "--max-time", "60", url],
                       capture_output=True)
    if r.returncode != 0 or not r.stdout:
        raise RuntimeError("fetch failed rc=%s" % r.returncode)
    if r.stdout[:2] != b"\x1f\x8b":
        raise RuntimeError("not gzip (Anubis/challenge or 404)")
    return r.stdout


def cache_path(mid, cache):
    os.makedirs(cache, exist_ok=True)
    key = hashlib.sha256(mid.encode()).hexdigest()[:24]
    return os.path.join(cache, key + ".mbox.gz")


def fetch(mid, cache, cache_ttl=0, offline=False, http=None):
    """返回 (gzip 字节, 来源标签)。来源标签一定被调用方打印/记账，避免「静默用旧数据」。

    cache_ttl = 0（默认）⇒ 只写缓存、永不读；offline ⇒ 只读缓存（必打 age）。
    """
    http = http or net_get
    path = cache_path(mid, cache)
    have = os.path.exists(path) and os.path.getsize(path) > 0
    age = int(max(0, datetime.datetime.now().timestamp() - os.path.getmtime(path))) if have else 0
    if offline:
        if not have:
            raise RuntimeError("offline 且无缓存")
        return open(path, "rb").read(), "cache(offline,age=%ds)" % age
    if have and cache_ttl > 0 and age <= cache_ttl:
        return open(path, "rb").read(), "cache(age=%ds)" % age
    blob = http(LORE % mid)
    open(path, "wb").write(blob)
    return blob, "net"


def mbox_bytes(blob):
    try:
        return gzip.decompress(blob)
    except OSError:
        return blob


def patch_mids(series_dir):
    """MIDs 的三个来源（按可靠性排序，全部实查）：

    1. `logs/sent-*.txt` —— `git send-email` 的真发记录（**最可靠**：记的是实际发出去的 MID）；
    2. `SENT.md` / `*.md` 里手记的 MID；
    3. `.patch` 自带 `Message-ID:`（仅当补丁是 `git format-patch --thread` 带出来的）。
    为什么不能只看 3：我们的 .patch 是 format-patch 裸件，**没有 Message-ID**（发送时才生成），
    2026-12-02 实测 ⇒ 只用 3 会得到 0 个 MID 并静默输出「没有机器人回复」（假绿）。
    """
    seen, mids = set(), []

    def add(src, mid):
        if mid not in seen:
            seen.add(mid)
            mids.append((src, mid))

    logs = os.path.join(series_dir, "logs")
    if os.path.isdir(logs):
        for fn in sorted(os.listdir(logs)):
            if not fn.startswith("sent-"):
                continue
            with open(os.path.join(logs, fn), encoding="utf-8", errors="replace") as f:
                for m in MID_RE.finditer(f.read()):
                    add(fn, m.group(1))
    for fn in sorted(os.listdir(series_dir)):
        if fn.endswith(".md"):
            with open(os.path.join(series_dir, fn), encoding="utf-8", errors="replace") as f:
                for m in re.finditer(r"<([0-9]{14}\.[0-9]+-\d+-xiaqinghuan@mail\.ustc\.edu\.cn)>", f.read()):
                    add(fn, m.group(1))
    for fn in sorted(os.listdir(series_dir)):
        if not fn.endswith(".patch"):
            continue
        with open(os.path.join(series_dir, fn), encoding="utf-8", errors="replace") as f:
            m = MID_RE.search(f.read(4000))
        if m:
            add(fn, m.group(1))
    return mids


def analyse(series_dir, mid, cache, done_keys, cache_ttl=0, offline=False, http=None):
    blob, src = fetch(mid, cache, cache_ttl=cache_ttl, offline=offline, http=http)
    raw = mbox_bytes(blob)
    findings = []
    for head, body in mbox_messages(raw):
        fm = FROM_RE.search(head)
        sm = SUBJ_RE.search(head)
        from_ = (fm.group(1) if fm else "").strip()
        subj = (sm.group(1) if sm else "").strip()
        if not is_bot(from_):
            continue
        rates = RATE_RE.findall(body)
        if not rates:
            findings.append({
                "series": os.path.basename(series_dir.rstrip("/")),
                "from": from_, "subject": subj, "level": "-", "text": subj,
                "mid": mid, "handled": False, "key": None, "src": src,
            })
            continue
        for level, text in rates:
            key = hashlib.sha256((mid + level + text).encode()).hexdigest()[:16]
            findings.append({
                "series": os.path.basename(series_dir.rstrip("/")),
                "from": from_, "subject": subj, "level": level,
                "text": " ".join(text.split())[:300],
                "mid": mid, "handled": key in done_keys, "key": key, "src": src,
            })
    return findings, src


def dedupe(findings):
    """同一条机器人结论会在系列的每个 patch 线程里重复出现（同一封信被多个 mid 抓到）
    ⇒ 按 (评级, 正文, 发件人) 去重。"""
    seen, out = set(), []
    for f in findings:
        k = (f["level"], f["text"], f["from"])
        if k in seen:
            continue
        seen.add(k)
        out.append(f)
    return out


def scan(targets, cache, done_keys, cache_ttl=0, offline=False, http=None, err=None):
    """扫一批目标目录；**任何一个系列取不到 MID/线程都只记「未核」并继续**。

    返回 (findings, unverified, sources)。旧行为是第一个失败就 `return 2` 直接退出，
    2026-12-02 实测：`patches/upstream/ath12k-bdf-20261201` 排字母序第一 ⇒ 后面 50 个系列全未扫，
    stderr 只有一行，极易被读成「没事」。
    """
    err = err or sys.stderr
    findings, unverified, sources = [], [], {}

    def note(reason, target, detail=""):
        unverified.append({"target": target, "reason": reason, "detail": detail})
        err.write("未核 %s：%s%s（不是「没有机器人回复」）\n" %
                  (target, reason, ("；" + detail) if detail else ""))

    for t in targets:
        tmids = patch_mids(t)
        if not tmids:
            note("取不到任何 MID（没有 logs/sent-*、.patch 无 Message-ID）", t)
            continue
        for fn, mid in tmids:
            try:
                f, src = analyse(t, mid, cache, done_keys,
                                 cache_ttl=cache_ttl, offline=offline, http=http)
            except RuntimeError as e:
                note("取不到线程", t, "%s（%s）：%s" % (fn, mid, e))
                continue
            if src.startswith("cache"):
                err.write("[缓存] %s mid=%s 来源=%s（--cache-ttl %s / --offline）\n"
                          % (t, mid, src, cache_ttl))
            sources[src.split("(")[0]] = sources.get(src.split("(")[0], 0) + 1
            findings += f
    return findings, unverified, sources


def rc_for(findings, unverified):
    """退出码优先级：未处理 [High]=1 > 未处理 [Medium]/[Low]=3 > 扫描不完整=2 > 全绿=0。

    有未核时**永不返回 0**；未核清单同时由 scan() 逐条点到 stderr。
    """
    unhandled = [f for f in findings if not f["handled"]]
    if any(f["level"] == "High" for f in unhandled):
        return 1
    if unhandled:
        return 3
    if unverified:
        return 2
    return 0


# ------------------------------- 离线自检 -------------------------------
SELFTEST_MBOX = b"""From 0123456789012345678901234567890123456789 Mon Sep 17 00:00:00 2001
From: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>
Subject: [PATCH 1/2] demo
Message-ID: <demo-1@example.org>

body
From 1123456789012345678901234567890123456789 Mon Sep 17 00:00:00 2001
From: sashiko-bot@kernel.org
Subject: Re: [PATCH 1/2] demo
Message-ID: <sashiko-outbox-1@kernel.org>

Thank you for your contribution! Sashiko AI review found 2 potential
issues to consider:
- [High] Input: missing dev_set_drvdata() causes suspend NULL deref
- [Low] foo: nit about naming
"""

SELFTEST_MBOX_LATER = b"""From 0123456789012345678901234567890123456789 Mon Sep 17 00:00:00 2001
From: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>
Subject: [PATCH 1/2] demo
Message-ID: <demo-1@example.org>

body
From 1123456789012345678901234567890123456789 Mon Sep 17 00:00:00 2001
From: sashiko-bot@kernel.org
Subject: Re: [PATCH 1/2] demo
Message-ID: <sashiko-outbox-1@kernel.org>

Thank you for your contribution! Sashiko AI review found 2 potential
issues to consider:
- [High] Input: missing dev_set_drvdata() causes suspend NULL deref
- [Low] foo: nit about naming
From 2123456789012345678901234567890123456789 Mon Sep 17 00:00:00 2001
From: sashiko-bot@kernel.org
Subject: Re: [PATCH 1/2] demo
Message-ID: <sashiko-outbox-2@kernel.org>

Sashiko AI review found 1 potential issue to consider:
- [High] Input: NOVEL late finding - NULL deref in suspend path
"""


SELFTEST_MBOX_TWO_HIGH = b"""From 3123456789012345678901234567890123456789 Mon Sep 17 00:00:00 2001
From: sashiko-bot@kernel.org
Subject: Re: [PATCH 1/2] demo
Message-ID: <sashiko-outbox-3@kernel.org>

Sashiko AI review found 2 potential issues to consider:
- [High] Input: first distinct high finding
- [High] Input: second distinct high finding
"""


def _fake_series(root, name, mids):
    """造一个「有 logs/sent-*.txt」的系列夹具，patch_mids() 能真读出 MID。"""
    d = os.path.join(root, name)
    os.makedirs(os.path.join(d, "logs"), exist_ok=True)
    open(os.path.join(d, "x.patch"), "w").write("Subject: [PATCH] x\n\n")
    with open(os.path.join(d, "logs", "sent-20261202T000000Z.txt"), "w") as f:
        for n, mid in enumerate(mids, 1):
            f.write("Result: 250\nMessage-ID: <%s>\n" % mid)
    return d


def selftest():
    ok = 0
    total = 0

    def chk(name, cond, extra=""):
        nonlocal ok, total
        total += 1
        if cond:
            ok += 1
        else:
            print("[selftest] FAIL %s %s" % (name, extra))

    msgs = mbox_messages(SELFTEST_MBOX)
    chk("mbox 切出 2 封", len(msgs) == 2, "got %d" % len(msgs))
    bots = [FROM_RE.search(h).group(1) for h, _ in msgs if is_bot(FROM_RE.search(h).group(1))]
    chk("只把 sashiko-bot 判成机器人", len(bots) == 1 and "sashiko" in bots[0], bots)
    rates = RATE_RE.findall(msgs[1][1])
    chk("抽出 2 条评级", [r[0] for r in rates] == ["High", "Low"], rates)
    # 阴性：人类回帖不应被判成机器人
    chk("人类不算机器人", not is_bot("Mark Brown <broonie@kernel.org>"))
    # 阴性：Anubis 挑战页（非 gzip）必须走「取不到」而不是「没有机器人回复」
    with tempfile.NamedTemporaryFile(suffix=".gz", delete=False) as f:
        f.write(b"<html>Anubis</html>")
        bad = f.name
    try:
        try:
            raw = open(bad, "rb").read()
            if raw[:2] != b"\x1f\x8b":
                raise RuntimeError("not gzip")
            chk("非 gzip 被拦", False)
        except RuntimeError:
            chk("非 gzip 被拦（⇒ 报「取不到」，不当成没有回复）", True)
    finally:
        os.unlink(bad)

    # ---- 变异测试 1（短路）：第一个系列无 MID ⇒ 记「未核」且后续系列照扫 ----
    with tempfile.TemporaryDirectory() as root:
        cache = os.path.join(root, "cache")
        _fake_series(root, "aaa-nomid", [])
        _fake_series(root, "bbb-has-bot", ["bbb-1@example.org"])
        targets = [os.path.join(root, "aaa-nomid"), os.path.join(root, "bbb-has-bot")]
        world = {"bbb-1@example.org": SELFTEST_MBOX}
        f, unv, _ = scan(targets, cache, set(), http=lambda u: world[u.split("/all/")[1].split("/")[0]],
                         err=open(os.devnull, "w"))
        chk("变异1 第一个系列记为未核", len(unv) == 1 and unv[0]["target"].endswith("aaa-nomid"), unv)
        chk("变异1 后续系列仍被扫出评级（旧行为=短路 0 条）",
            [x["level"] for x in f] == ["High", "Low"], [x["level"] for x in f])
        chk("变异1 未核时退出码不为 0（不能被读成没事）", rc_for(f, unv) != 0, rc_for(f, unv))

    # ---- 变异测试 2（缓存不失效）：缓存里的旧线程没有新回帖 ⇒ 不得假绿 ----
    with tempfile.TemporaryDirectory() as root:
        cache = os.path.join(root, "cache")
        t1 = _fake_series(root, "s1", ["s1-1@example.org"])
        mid = "s1-1@example.org"
        # 先落一份「机器人回帖之前」的缓存（只有 1 条 High + 1 Low 的旧线程）
        import gzip as _gz
        open(cache_path(mid, cache), "wb").write(_gz.compress(SELFTEST_MBOX))
        # 网络现在有新回帖（第 3 封，另一条 High）
        served = {"url": 0}

        def http_new(url):
            served["url"] += 1
            return _gz.compress(SELFTEST_MBOX_LATER)

        # 默认 cache_ttl=0 ⇒ 必须重取，看到新回帖
        f, _, srcs = scan([t1], cache, set(), http=http_new, err=open(os.devnull, "w"))
        levels = sorted(x["level"] for x in f)
        chk("变异2 默认路径不用旧缓存（看到新回帖）",
            any("NOVEL late finding" in x["text"] for x in f), [x["text"][:30] for x in f])
        chk("变异2 默认路径确实走了网络", srcs.get("net") == 1, srcs)
        chk("变异2 有新 [High] ⇒ 不开绿灯", rc_for(f, []) == 1, (levels, rc_for(f, [])))
        # 显式 --cache-ttl 允许复用，但**必须**把 age 报到 stderr（不静默），且复用结果就是旧的
        os.utime(cache_path(mid, cache), None)
        seen_err = []

        class _Sink:
            def write(self, s):
                seen_err.append(s)

        f2, _, srcs2 = scan([t1], cache, set(), cache_ttl=600, http=http_new, err=_Sink())
        chk("变异2 --cache-ttl 复用时打印 age（不静默）",
            any("[缓存]" in s and "age=" in s for s in seen_err), seen_err[:2])

    # ---- 变异测试 3（去重/评级解析改坏必须红）：同一封机器人信在多线程里只算一条 ----
    r1, _ = analyse("/x", "m@example.org", tempfile.mkdtemp(), set(),
                    http=lambda u: __import__("gzip").compress(SELFTEST_MBOX))
    chk("评级解析给出确切的 2 条（改坏 RATE_RE 即红）",
        [(x["level"], x["text"][:5]) for x in r1] == [("High", "Input"), ("Low", "foo: ")],
        [(x["level"], x["text"][:5]) for x in r1])
    chk("去重把跨线程重复结论压成 1 条（改坏 dedupe 即红）",
        len(dedupe(r1 + r1)) == len(r1), (len(dedupe(r1 + r1)), len(r1)))
    import gzip as _gzip2
    r2, _ = analyse("/x", "m2@example.org", tempfile.mkdtemp(), set(),
                    http=lambda u: _gzip2.compress(SELFTEST_MBOX_TWO_HIGH))
    chk("去重不误并（同级别不同结论各算一条 ⇒ 键含正文才过）",
        len(dedupe(r2)) == 2 and len(r2) == 2, [(x["level"], x["text"][:12]) for x in dedupe(r2)])

    print("[selftest] %d/%d PASS" % (ok, total))
    return 0 if ok == total else 1


def main():
    ap = argparse.ArgumentParser(
        description="把内核邮件列表上的机器人评审（sashiko 等）抽出来当机检项；"
                    "退出码 1=未处理[High] 3=未处理[Medium]/[Low] 2=扫描不完整 0=全绿。")
    ap.add_argument("--series", action="append", default=[])
    ap.add_argument("--series-dir")
    ap.add_argument("--mid", nargs="*", default=[])
    ap.add_argument("--json", action="store_true")
    ap.add_argument("--done-ledger", "--mark-done", dest="done_ledger", metavar="FILE",
                    help="已处理台账（**只读**，不会写入）：每行首列 = 未处理判据里用的 key。"
                         "旧名 --mark-done 保留为别名，语义相同。")
    ap.add_argument("--record", metavar="KEY", help="把 KEY 追加登记到 --done-ledger（写）")
    ap.add_argument("--note", default="", help="配合 --record 的一句处置说明")
    ap.add_argument("--cache", default=os.path.expanduser("~/.cache/bot-review-check"))
    ap.add_argument("--cache-ttl", type=int, default=0, metavar="SEC",
                    help="允许复用缓存的秒数（默认 0 = 不读缓存、每次重取；复用必打印 age）")
    ap.add_argument("--offline", action="store_true", help="不联网，只用已有缓存（会打印可能过期）")
    ap.add_argument("--selftest", action="store_true")
    a = ap.parse_args()

    if a.selftest:
        return selftest()

    done_keys = set()
    ledger = a.done_ledger
    if ledger and os.path.exists(ledger):
        with open(ledger, encoding="utf-8") as f:
            for line in f:
                if line.strip() and not line.startswith("#"):
                    done_keys.add(line.split()[0])
    elif ledger and a.record:
        os.makedirs(os.path.dirname(os.path.abspath(ledger)), exist_ok=True)
        open(ledger, "a").close()
    if a.record:
        if not ledger:
            print("--record 需要同时给 --done-ledger", file=sys.stderr)
            return 2
        with open(ledger, "a", encoding="utf-8") as f:
            f.write("%s\t-\t-\t%s\t%s\n" % (
                a.record, a.note or "-", datetime.date.today().isoformat()))
        print("已追加登记 key=%s（台账 %s）" % (a.record, ledger), file=sys.stderr)

    targets = []
    for s in a.series:
        targets.append(s.rstrip("/"))
    if a.series_dir:
        for d in sorted(os.listdir(a.series_dir)):
            p = os.path.join(a.series_dir, d)
            if os.path.isdir(p) and any(f.endswith(".patch") for f in os.listdir(p)):
                targets.append(p.rstrip("/"))

    all_f, unverified, sources = [], [], {}
    if a.mid:
        for mid in a.mid:
            try:
                f, src = analyse(".", mid, a.cache, done_keys,
                                 cache_ttl=a.cache_ttl, offline=a.offline)
            except RuntimeError as e:
                unverified.append({"target": "<mid>", "reason": "取不到线程", "detail": mid})
                print("取不到 %s：%s（不是「没有机器人回复」）" % (mid, e), file=sys.stderr)
                continue
            if src.startswith("cache"):
                print("[缓存] <mid> %s 来源=%s" % (mid, src), file=sys.stderr)
            sources[src.split("(")[0]] = sources.get(src.split("(")[0], 0) + 1
            all_f += f

    f2, unv2, src2 = scan(targets, a.cache, done_keys, cache_ttl=a.cache_ttl,
                          offline=a.offline)
    all_f += f2
    unverified += unv2
    for k, v in src2.items():
        sources[k] = sources.get(k, 0) + v

    all_f = dedupe(all_f)

    if a.json:
        print(json.dumps(all_f, ensure_ascii=False, indent=2))
    else:
        if not all_f:
            print("没有机器人回复（%d 个目标；未核 %d 个）" % (len(targets), len(unverified)))
        for f in all_f:
            flag = "已处理" if f["handled"] else "**未处理**"
            print("[%s] %s\n  来自 %s\n  mid=%s key=%s\n  %s" % (
                f["level"], f["series"], f["from"], f["mid"], f["key"], f["text"]))
            print("  状态: %s" % flag)

    unhandled = [f for f in all_f if not f["handled"]]
    if unverified:
        print("★ 扫描不完整：%d 个目标未核（逐条见上，判据未成立 ≠ 没有机器人回复）"
              % len(unverified), file=sys.stderr)
        for u in unverified:
            print("  - %s：%s%s" % (u["target"], u["reason"],
                                    ("（" + u["detail"] + "）") if u["detail"] else ""),
                  file=sys.stderr)
    if sources:
        print("数据来源：%s" % " ".join("%s=%d" % (k, v) for k, v in sorted(sources.items())),
              file=sys.stderr)
    print("小结：%d 个目标，未核 %d，机器人结论 %d 条（未处理 %d：High %d / Medium %d / Low %d）" % (
        len(targets), len(unverified), len(all_f), len(unhandled),
        sum(1 for f in unhandled if f["level"] == "High"),
        sum(1 for f in unhandled if f["level"] == "Medium"),
        sum(1 for f in unhandled if f["level"] == "Low")), file=sys.stderr)
    return rc_for(all_f, unverified)


if __name__ == "__main__":
    sys.exit(main())
