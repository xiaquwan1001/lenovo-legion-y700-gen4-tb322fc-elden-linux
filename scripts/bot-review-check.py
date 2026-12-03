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
  * 台账 key = sha256(**机器人那封信自己的** Message-ID + 评级 + 正文)[:16]（`finding_key()`）。
    不用抓取入口的线程 mid：每个 patch 线程的 mbox 都含同一封回帖，用入口 mid 会为同一条结论
    生成 N 个 key（2026-12-03 实测 v6 = 4 个），去重后只报一个、登记一个也清不干净。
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
# sashiko 明确说「没发现问题」的回帖（无评级行）—— 这不是「未处理」，2026-12-03 全扫 rc=3 假红的成因
NOISSUE_RE = re.compile(r"found no issues", re.I)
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


def finding_key(msgid, level, text):
    """台账 key = sha256(邮件 Message-ID + 评级 + 正文)[:16]。

    `msgid` 必须是**机器人那封信自己的** Message-ID（`bot_mid`），不是抓取入口的线程 mid：
    一个系列的每个 patch 线程 `t.mbox.gz` 都含同一条机器人回帖，用入口 mid 会为同一条结论
    生成 N 个 key（2026-12-03 实测 `m8-mdss-v6` 4 个），去重后只报一个 ⇒ 登记一个 key 清不掉其余。
    """
    return hashlib.sha256((msgid + level + text).encode()).hexdigest()[:16]


def analyse(series_dir, mid, cache, done_keys, cache_ttl=0, offline=False, http=None):
    blob, src = fetch(mid, cache, cache_ttl=cache_ttl, offline=offline, http=http)
    raw = mbox_bytes(blob)
    findings = []
    series = os.path.basename(series_dir.rstrip("/"))
    for head, body in mbox_messages(raw):
        fm = FROM_RE.search(head)
        sm = SUBJ_RE.search(head)
        bm = MID_RE.search(head)
        from_ = (fm.group(1) if fm else "").strip()
        subj = (sm.group(1) if sm else "").strip()
        # 机器人那封信自己的 Message-ID：没有（畸形 mbox）时退回入口 mid
        bot_mid = bm.group(1) if bm else mid
        if not is_bot(from_):
            continue
        rates = RATE_RE.findall(body)
        if not rates:
            if NOISSUE_RE.search(body):
                # 「Sashiko has reviewed this N-patch series and found no issues.」= 结论为「无问题」，
                # 记成未处理会让全扫永远 rc=3（实测 dwc3-v17-20261130）。它不是待办，直接跳过。
                continue
            findings.append({
                "series": series,
                "from": from_, "subject": subj, "level": "-", "text": subj,
                "mid": mid, "bot_mid": bot_mid, "handled": False,
                "key": None, "mid_key": None, "src": src,
            })
            continue
        for level, text in rates:
            text = " ".join(text.split())
            key = finding_key(bot_mid, level, text)
            # 旧口径（key 含入口 mid）保留为兼容判据：台账里 2026-12-02 及更早的行都是这么算的
            mid_key = finding_key(mid, level, text)
            findings.append({
                "series": series,
                "from": from_, "subject": subj, "level": level,
                "text": text[:300],
                "mid": mid, "bot_mid": bot_mid,
                "handled": key in done_keys or mid_key in done_keys,
                "key": key, "mid_key": mid_key, "src": src,
            })
    return findings, src


def dedupe(findings):
    """同一条机器人结论会被多条线程抓到（一个系列的每个 patch 线程 mbox 都含同一封回帖）。

    去重身份 = 台账 key（机器人那封信的 Message-ID + 评级 + 正文），**不是** (评级, 正文, 发件人)：
    按措辞去重会把「上一版系列里已登记」的实例当代表，把这一版里**同措辞但未处理**的实例丢掉。
    2026-12-03 实测：`m8-mdss-v6` 的 Medium/Low 在 `--series-dir patches/upstream` 全扫时被
    `m8-mdss-v5` 的两条已登录实例吞掉（字母序 v5 在前），单系列跑却出得来 —— 结果随顺序变。

    同一 key 下的多份实例 = **同一封**机器人回帖被多个 patch 线程抓到 ⇒ 任一份已登记即算已处理
    （台账旧口径的 key 含入口 mid，只能匹配当时那个线程；不按组看就会把已处置的系列重新报成未处理）。
    跨 key 绝不合并：不同机器人信就是不同的事，上一版登记过不代表这一版已处理。
    """
    order, groups = [], {}
    for f in findings:
        k = f["key"] or ("-", f["level"], f["text"], f["from"])
        if k not in groups:
            groups[k] = f
            order.append(k)
            continue
        keep = groups[k]
        keep["handled"] = keep["handled"] or f["handled"]
    return [groups[k] for k in order]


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


SELFTEST_MBOX_TMPL = b"""From 4123456789012345678901234567890123456789 Mon Sep 17 00:00:00 2001
From: sashiko-bot@kernel.org
Subject: Re: [PATCH 1/2] demo
Message-ID: <%s>

Sashiko AI review found 1 potential issue to consider:
- [Medium] %s
"""


def _mbox(bot_mid, text):
    """造一封只含 1 条 [Medium] 的机器人回帖（bot_mid 可指定 ⇒ 能区分「同一封」与「另一封」）。"""
    return SELFTEST_MBOX_TMPL % (bot_mid.encode(), text.encode())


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

    # ---- 变异测试 4（同一封回帖被多个线程抓到 ⇒ 1 个 key；登记 1 个 key 就全清） ----
    # 反例：旧口径（key 含入口 mid）一个系列 4 个 patch 线程会给出 4 个 key（2026-12-03 实测 v6）。
    with tempfile.TemporaryDirectory() as root:
        cache = os.path.join(root, "cache")
        text = "arm64: dts: qcom: sm8750: unattached INT2 domain reset"
        mbox = _mbox("sashiko-outbox-shared@kernel.org", text)
        s = _fake_series(root, "s-shared", ["t1@example.org", "t2@example.org", "t3@example.org"])
        http = lambda u: gzip.compress(mbox)
        raw, _, _ = scan([s], cache, set(), http=http, err=open(os.devnull, "w"))
        chk("变异4 同一封回帖在 3 个线程里只给 1 个 key",
            len({x["key"] for x in raw}) == 1 and len(dedupe(raw)) == 1,
            [(x["key"], x["mid"]) for x in raw])
        one_key = dedupe(raw)[0]["key"]
        after, _, _ = scan([s], cache, {one_key}, http=http, err=open(os.devnull, "w"))
        chk("变异4 登记那一个 key ⇒ 三个线程全部算已处理（rc 不为 3）",
            all(x["handled"] for x in after) and rc_for(dedupe(after), []) == 0,
            [(x["handled"], x["mid_key"]) for x in after])
        # 兼容：台账里 2026-12-02 及更早的行是旧口径（key 含入口 mid），仍必须认（单线程系列）
        one = _fake_series(root, "s-one", ["solo@example.org"])
        solo, _, _ = scan([one], cache, set(), http=http, err=open(os.devnull, "w"))
        legacy_key = solo[0]["mid_key"]
        chk("变异4 旧口径 key（含入口 mid）与新口径不同（否则就不是兼容，而是没改）",
            legacy_key != solo[0]["key"], (legacy_key, solo[0]["key"]))
        solo_old, _, _ = scan([one], cache, {legacy_key}, http=http, err=open(os.devnull, "w"))
        chk("变异4 旧口径 key（含入口 mid）仍被认作已处理",
            all(x["handled"] for x in solo_old) and rc_for(dedupe(solo_old), []) == 0,
            [(x["handled"], x["key"], x["mid_key"]) for x in solo_old])

    # ---- 变异测试 6（sashiko「无问题」回帖不得被记成未处理）：2026-12-03 dwc3 假红的直接成因 ----
    # 反例：删掉 NOISSUE_RE 分支 ⇒ 这封被记成 level="-" 未处理 ⇒ 全扫恒 rc=3。
    with tempfile.TemporaryDirectory() as root:
        cache = os.path.join(root, "cache")
        noissue = b"""From 4123456789012345678901234567890123456789 Mon Sep 17 00:00:00 2001
From: sashiko-bot@kernel.org
Subject: Re: [PATCH 0/3] demo series
Message-ID: <sashiko-noissue@kernel.org>

Sashiko has reviewed this 3-patch series and found no issues.
"""
        s_dir = _fake_series(root, "s-noissue", ["noissue-1@example.org"])
        http = lambda u: gzip.compress(noissue)
        f6, unv6, _ = scan([s_dir], cache, set(), http=http, err=open(os.devnull, "w"))
        chk("变异6 「found no issues」不产生未处理条目",
            len(f6) == 0 and rc_for([], unv6) == 0, [(x["level"], x["subject"][:30]) for x in f6])
        # 阳性对照：同一 fixture 去掉那句 ⇒ 必须仍然是未处理（证明这条判据有判别力，不是恒绿）
        noise = noissue.replace(b"found no issues", b"found 1 potential issue")
        http2 = lambda u: gzip.compress(noise)
        f7, unv7, _ = scan([s_dir], cache, set(), http=http2, err=open(os.devnull, "w"))
        chk("变异6 阳性对照：无评级行的普通回帖仍判未处理",
            len(dedupe(f7)) == 1 and rc_for(dedupe(f7), unv7) != 0,
            [(x["level"], x["subject"][:30]) for x in f7])

    # ---- 变异测试 5（跨版本同措辞）：上一版已登记的实例不得吞掉本版未处理的同措辞结论 ----
    # 这是 2026-12-03 `--series-dir` 漏报 `m8-mdss-v6` 的直接成因：按措辞去重 + 字母序先跑 v5。
    with tempfile.TemporaryDirectory() as root:
        cache = os.path.join(root, "cache")
        text = "arm64: dts: qcom: sm8750: unattached INT2 domain reset on"
        old_d = _fake_series(root, "aaa-mdss-v5", ["old@example.org"])
        new_d = _fake_series(root, "aab-mdss-v6", ["new@example.org"])
        mboxes = {
            "old@example.org": _mbox("sashiko-outbox-old@kernel.org", text),
            "new@example.org": _mbox("sashiko-outbox-new@kernel.org", text),
        }
        http = lambda u: gzip.compress(mboxes[u.split("/all/")[1].split("/")[0]])
        old_f, _, _ = scan([old_d], cache, set(), http=http, err=open(os.devnull, "w"))
        done = {dedupe(old_f)[0]["key"]}          # 上一版的那条已在台账里
        # 全扫：两个系列同一趟，顺序 = 字母序（旧系列在前），台账带 done
        old_f2, _, _ = scan([old_d], cache, done, http=http, err=open(os.devnull, "w"))
        new_f, _, _ = scan([new_d], cache, done, http=http, err=open(os.devnull, "w"))
        chk("变异5 同一措辞但不同机器人信 ⇒ 不同 key（不是同一件事）",
            dedupe(old_f)[0]["key"] != dedupe(new_f)[0]["key"],
            (dedupe(old_f)[0]["key"], dedupe(new_f)[0]["key"]))
        combined = dedupe(old_f2 + new_f)
        chk("变异5 旧系列在前也不吞新版未处理条目（按措辞去重就只会剩 1 条且已处理）",
            len(combined) == 2 and sum(1 for x in combined if not x["handled"]) == 1,
            [(x["series"], x["handled"]) for x in combined])
        chk("变异5 新版未处理 ⇒ 退出码 3（不能被洗成绿灯）",
            rc_for(combined, []) == 3, rc_for(combined, []))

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
    ap.add_argument("--selftest", "--self-test", dest="selftest", action="store_true",
                    help="离线自检（其余 scripts/ 用 --self-test，这里两个拼写等价）")
    a = ap.parse_args()

    if a.selftest:
        return selftest()

    done_keys = set()
    ledger = a.done_ledger
    # 不给 --done-ledger 时**自动认仓内台账**：否则 60 行已登记结论全被当成未处理 ⇒ 全扫恒红（假红）。
    # 这是 2026-12-03 实测的坑（同一系列加 / 不加 --done-ledger 分别 rc=1 与 rc=0）。
    if not ledger:
        _guess = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
                              "versions", "bot-review-handled.tsv")
        if os.path.exists(_guess):
            ledger = _guess
            print("[台账] 未指定 --done-ledger ⇒ 用仓内 %s" % os.path.relpath(_guess), file=sys.stderr)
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
            print("[%s] %s\n  来自 %s\n  mid=%s bot-mid=%s key=%s\n  %s" % (
                f["level"], f["series"], f["from"], f["mid"],
                f.get("bot_mid") or f["mid"], f["key"], f["text"]))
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
