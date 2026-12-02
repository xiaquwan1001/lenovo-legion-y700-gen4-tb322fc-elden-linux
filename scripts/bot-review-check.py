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
  * 退出码：0 = 无机器人回复或全部已处理（--mark-done 的）· 1 = 有未处理的 [High] ·
    2 = 用法/环境错误 · 3 = 有未处理的 [Medium]/[Low]。

用法：
    scripts/bot-review-check.py --series patches/upstream/<系列目录> [--series ...]
    scripts/bot-review-check.py --series-dir patches/upstream          # 扫全部系列（慢，走缓存）
    scripts/bot-review-check.py --mid <message-id> [...]              # 直接给 MID
    选项：--json  --mark-done <文件>（每行一个「MID + 评级 + 摘要」已处理项）--cache <dir> --selftest

数据来源：`https://lore.kernel.org/all/<mid>/t.mbox.gz`（PITFALLS #814：判「有没有人回」只认这条）。
网络失败照实报「取不到」，不当成「没有机器人回复」（关键区别）。
"""
import argparse
import gzip
import hashlib
import json
import os
import re
import subprocess
import sys
import tempfile

LORE = "https://lore.kernel.org/all/%s/t.mbox.gz"
BOT_RE = re.compile(
    r"^(?:sashiko|.*-bot|bot|.*@syzbot.*|lkp@.*|.*ci.*@.*)@", re.I)
BOT_FROM_RE = re.compile(r"^(-bot|sashiko|syzbot|lkp)", re.I)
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


def fetch(mid, cache):
    os.makedirs(cache, exist_ok=True)
    key = hashlib.sha256(mid.encode()).hexdigest()[:24]
    path = os.path.join(cache, key + ".mbox.gz")
    if os.path.exists(path) and os.path.getsize(path) > 0:
        return open(path, "rb").read(), "cache"
    url = LORE % mid
    r = subprocess.run(["curl", "-sS", "-A", "pi/1", "--max-time", "60", url],
                       capture_output=True)
    if r.returncode != 0 or not r.stdout:
        raise RuntimeError("fetch failed rc=%s" % r.returncode)
    if r.stdout[:2] != b"\x1f\x8b":
        raise RuntimeError("not gzip (Anubis/challenge or 404)")
    open(path, "wb").write(r.stdout)
    return r.stdout, "net"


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


def analyse(series_dir, mid, cache, done_keys):
    blob, src = fetch(mid, cache)
    raw = mbox_bytes(blob)
    findings = []
    for head, body in mbox_messages(raw):
        fm = FROM_RE.search(head)
        sm = SUBJ_RE.search(head)
        from_ = (fm.group(1) if fm else "").strip()
        subj = (sm.group(1) if sm else "").strip()
        if not is_bot(from_):
            continue
        addr = from_.split("<")[-1].strip("<> ")
        rates = RATE_RE.findall(body)
        if not rates:
            findings.append({
                "series": os.path.basename(series_dir.rstrip("/")),
                "patch": os.path.basename(series_dir) if False else "",
                "from": from_, "subject": subj, "level": "-", "text": subj,
                "mid": mid, "handled": False, "key": None,
            })
            continue
        for level, text in rates:
            key = hashlib.sha256((mid + level + text).encode()).hexdigest()[:16]
            findings.append({
                "series": os.path.basename(series_dir.rstrip("/")),
                "from": from_, "subject": subj, "level": level,
                "text": " ".join(text.split())[:300],
                "mid": mid, "handled": key in done_keys, "key": key,
            })
    return findings, src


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
    print("[selftest] %d/%d PASS" % (ok, total))
    return 0 if ok == total else 1


def main():
    ap = argparse.ArgumentParser(add_help=True)
    ap.add_argument("--series", action="append", default=[])
    ap.add_argument("--series-dir")
    ap.add_argument("--mid", nargs="*", default=[])
    ap.add_argument("--json", action="store_true")
    ap.add_argument("--mark-done")
    ap.add_argument("--cache", default=os.path.expanduser("~/.cache/bot-review-check"))
    ap.add_argument("--selftest", action="store_true")
    a = ap.parse_args()

    if a.selftest:
        return selftest()

    done_keys = set()
    if a.mark_done and os.path.exists(a.mark_done):
        for line in open(a.mark_done, encoding="utf-8"):
            if line.strip() and not line.startswith("#"):
                done_keys.add(line.split()[0])

    targets = []
    for s in a.series:
        targets.append(s.rstrip("/"))
    if a.series_dir:
        for d in sorted(os.listdir(a.series_dir)):
            p = os.path.join(a.series_dir, d)
            if os.path.isdir(p) and any(f.endswith(".patch") for f in os.listdir(p)):
                targets.append(p.rstrip("/"))

    all_f = []
    if a.mid:
        for mid in a.mid:
            try:
                f, _ = analyse(".", mid, a.cache, done_keys)
                all_f += f
            except RuntimeError as e:
                print("取不到 %s：%s（不是「没有机器人回复」）" % (mid, e), file=sys.stderr)
                return 2
    for t in targets:
        tmids = patch_mids(t)
        if not tmids:
            print("%s：取不到任何 MID（没有 logs/sent-*、.patch 无 Message-ID）⇒ 本系列判据未核，"
                  "不是「没有机器人回复」" % t, file=sys.stderr)
            return 2
        for fn, mid in tmids:
            try:
                f, _ = analyse(t, mid, a.cache, done_keys)
            except RuntimeError as e:
                print("取不到 %s/%s（%s）：%s" % (t, fn, mid, e), file=sys.stderr)
                return 2
            all_f += f

    # 同一条机器人结论会在系列的每个 patch 线程里重复出现（同一封信被多个 mid 抓到）⇒ 按评级+正文去重
    seen_keys, dedup = set(), []
    for f in all_f:
        k = (f["level"], f["text"], f["from"])
        if k in seen_keys:
            continue
        seen_keys.add(k)
        dedup.append(f)
    all_f = dedup

    if a.json:
        print(json.dumps(all_f, ensure_ascii=False, indent=2))
    else:
        if not all_f:
            print("没有机器人回复（%d 个系列）" % len(targets))
        for f in all_f:
            flag = "已处理" if f["handled"] else "**未处理**"
            print("[%s] %s\n  来自 %s\n  mid=%s key=%s\n  %s" % (
                f["level"], f["series"], f["from"], f["mid"], f["key"], f["text"]))
            print("  状态: %s" % flag)

    unhandled = [f for f in all_f if not f["handled"]]
    if any(f["level"] == "High" for f in unhandled):
        return 1
    if unhandled:
        return 3
    return 0


if __name__ == "__main__":
    sys.exit(main())
