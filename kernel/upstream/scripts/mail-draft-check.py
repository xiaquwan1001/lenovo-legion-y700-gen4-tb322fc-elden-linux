#!/usr/bin/env python3
"""mail-draft-check.py — 投递前静态核对 `send-mail-ustc.py` 草稿（离线，零网络）。

为什么要有它（2026-11-17 实测发现）：`~/.local/bin/send-mail-ustc.py` 的 parse() 会把
`To:`/`Cc:` 当单行读，**不认 RFC 822 的折行续行**。所以草稿里写成

    Cc: devicetree@vger.kernel.org, linux-kernel@vger.kernel.org,
     Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>,

时，续行上的收件人**会被静默丢掉**（dry-run 只报「收件人合计: 4 个」而不报错）。
`device/archive/20261219-reports-old/upstream-status-20261113.md` 里「dry-run 已过」只核了行数与 ASCII，没核收件人集合。

本工具不做发送，只比对三种视角：
  A. RFC 合规解析（`email.message_from_bytes`，认折行）——「本该发给谁」；
  B. 发送器模型（复刻 `send-mail-ustc.py` 的 parse()：compat32 + get_all + 折行拼回 + 逗号切）
     ——「真会发给谁」；
  C. 硬性门禁：缺 `To:`/`Subject:`、非 ASCII 正文、折行首部。
A ≠ B ⇒ **FAIL**（会被静默漏发）。

★ 2026-12-06（第二十九轮 lane a）修掉「空绿」：
  本仓 `device/out/mail-*/ping-*.txt` 这类草稿把 `STATUS:`/`系列 =`/链接放在最前面，真首部夹在两条
  `======` 分隔线之间。旧的 check() 在这种件上 RFC 解析得到 0 收件人 ⇒ 走「缺 To:」分支打 SKIP，
  退出码 0 —— 4 封 ping 草稿的绿是**空绿**。现在：RFC 解析拿不到 To/Cc 时退「首部块扫描」
  （`header_block()`），并且**缺 To 的草稿一律 FAIL 而不是 SKIP**；只有「首部块里连 To/Cc/
  In-Reply-To 都没有」的件（正文片段、补丁文件、收来的原始邮件）才 SKIP。
  顺带：正文按草稿的真实边界取（首部块后的第一条分隔线 → 下一条分隔线），所以草稿尾部的
  `§FACTS`/`§GATES` 中文注记不会被当成正文非 ASCII 误红。

用法：
    kernel/upstream/scripts/mail-draft-check.py <draft.txt> [...]      # 退出码 0 = 全绿；1 = 有 FAIL
    kernel/upstream/scripts/mail-draft-check.py --quiet ...            # 只打 FAIL/WARN 行
    kernel/upstream/scripts/mail-draft-check.py --self-test            # 自检（含「缺 To 必红」「折行 Cc 必被看见」NEG）
"""
import argparse
import email
import email.parser
import email.policy
import email.utils
import re
import sys
import tempfile
from pathlib import Path

# `To`/`Cc` 之外的首部也参与首部块识别：草稿的块是连续的一段，块内不该有正文。
HEADER_LINE = re.compile(r"^(To|Cc|Subject|In-Reply-To|References|Date|From):")
# 草稿用 ≥10 个 `=` 的分隔线把「前置说明 / 信头 / 正文 / 尾部注记」隔开。
SEP_LINE = re.compile(r"^={10,}\s*$")
DRAFT_HEADERS = ("To", "Cc", "In-Reply-To", "References")


def header_block(text):
    """抽出被前置说明挡住的草稿首部块（首部行 + 折行续行；遇到空行即收尾）。"""
    keep, in_blk = [], False
    for line in text.splitlines():
        if HEADER_LINE.match(line):
            in_blk = True
            keep.append(line)
        elif in_blk and line[:1] in (" ", "\t") and line.strip():
            keep.append(line)
        elif in_blk and not line.strip():
            break
        else:
            in_blk = False
    return "\n".join(keep)


def parse_rfc(raw):
    """RFC 合规解析；拿不到 To/Cc 时退「首部块扫描」（`kind` 标出用的是哪条路）。"""
    text = raw.decode("utf-8", "replace")
    kind = "rfc822"
    msg = email.message_from_bytes(raw)
    if not msg.get("To") and not msg.get("Cc"):
        blk = header_block(text)
        if blk:
            msg = email.message_from_string(blk)
            kind = "header-block"
    def addrs(h):
        return [a for _, a in email.utils.getaddresses([h]) if a] if h else []
    return {
        "to": addrs(msg.get("To")),
        "cc": addrs(msg.get("Cc")),
        "subject": (msg.get("Subject") or "").strip(),
        "irt": (msg.get("In-Reply-To") or "").strip(),
        "folded": [h for h in ("To", "Cc", "Subject", "In-Reply-To", "References")
                   if msg.get(h) and _is_folded(_source_text(raw, kind), h)],
        "kind": kind,
        "block": header_block(text) if kind == "header-block" else "",
    }


def _source_text(raw, kind):
    """解析用的那段文本（首部块或整封的首部区）。"""
    text = raw.decode("utf-8", "replace")
    return header_block(text) if kind == "header-block" else text.split("\n\n", 1)[0]


def _is_folded(src, header):
    """该首部在原文里是否跨行（续行 = 以空格/Tab 开头）。"""
    lines = src.splitlines()
    for i, line in enumerate(lines):
        if line.lower().startswith(header.lower() + ":"):
            nxt = lines[i + 1] if i + 1 < len(lines) else ""
            return bool(nxt[:1] in (" ", "\t"))
    return False


def parse_sender(src):
    """复刻 `send-mail-ustc.py` 的 parse()：compat32 + `get_all` + 折行拼回 + 按逗号切。"""
    hdrs = email.parser.Parser(policy=email.policy.compat32).parsestr(src)

    def val(name):
        return " ".join(" ".join(v.splitlines()) for v in (hdrs.get_all(name) or [])).strip()

    def addrs(name):
        return [a.strip() for a in val(name).split(",") if a.strip()]

    return {"to": addrs("To"), "cc": addrs("Cc"), "subject": val("Subject"),
            "irt": val("In-Reply-To")}


def body_region(text):
    """草稿正文：普通草稿 = 首个空行之后；带前置说明的草稿 = 首部块后第一条分隔线到下一条。"""
    if "\n\n" not in text:
        return ""
    lines = text.splitlines()
    start = end = None
    in_block = False
    for i, line in enumerate(lines):
        if in_block:
            if HEADER_LINE.match(line) or (line[:1] in (" ", "\t") and line.strip()):
                end = i
                continue
            break                      # 首部块是连续的一段，遇到正文行即收尾
        if HEADER_LINE.match(line):
            start = end = i
            in_block = True
    if start is None:
        return text.split("\n\n", 1)[1]
    if not any(SEP_LINE.match(l) for l in lines[:start]):
        # 无前置说明 ⇒ 老口径：首个空行之后全是正文
        return text.split("\n\n", 1)[1]
    tail = lines[end + 1:]
    for k, line in enumerate(tail):
        if SEP_LINE.match(line):
            out = []
            for l in tail[k + 1:]:
                if SEP_LINE.match(l):
                    break
                out.append(l)
            return "\n".join(out)
    return ""


def addr_of(entry):
    """`Name <a@b>` → `a@b`（比较集合用）。"""
    _, a = email.utils.parseaddr(entry)
    return (a or entry).lower()


def check(path):
    raw = open(path, "rb").read()
    text = raw.decode("utf-8", "replace")
    first_head = text.split("\n\n", 1)[0]
    if any(h + ":" in first_head for h in
           ("Received", "Authentication-Results", "ARC-Seal", "Return-Path")):
        # 收来的原始邮件（inbound dump），不是我们的草稿
        return {"path": path, "fails": [], "warns": [], "kind": "inbound",
                "skips": ["首部有 Received:/ARC-* ⇒ 收来的原始邮件，跳过"],
                "n_rfc": 0, "n_line": 0, "n_body_lines": 0, "rfc_addrs": set()}
    if text.startswith("#") or "RCPT TO:<" in text:
        # 两种人体注记/取证件，不是待投草稿：① 首行是 `#` 注记块（lore 回取件、原件摘录）；
        # ② `git send-email` 的输出日志（已投/已 dry-run，含 RCPT TO: 行）。
        return {"path": path, "fails": [], "warns": [], "kind": "annotated",
                "skips": ["首行 `#` 注记块或含 `RCPT TO:` ⇒ 取证/日志件，不是待投草稿，跳过"],
                "n_rfc": 0, "n_line": 0, "n_body_lines": 0, "rfc_addrs": set()}
    a = parse_rfc(raw)
    src = a["block"] if a["kind"] == "header-block" else first_head
    b = parse_sender(src)
    if not any(h + ":" in src for h in DRAFT_HEADERS):
        # 首部块里连 To/Cc/In-Reply-To 都没有 ⇒ 正文片段 / 补丁文件，不是草稿
        return {"path": path, "fails": [], "warns": [], "kind": a["kind"],
                "skips": ["首部块无 To/Cc/In-Reply-To ⇒ 不是 `send-mail-ustc.py` 草稿（正文片段/补丁/原始 dump），跳过"],
                "n_rfc": 0, "n_line": 0, "n_body_lines": 0, "rfc_addrs": set()}

    fails, warns = [], []
    a_all = {addr_of(x) for x in a["to"] + a["cc"]}
    b_all = {addr_of(x) for x in b["to"] + b["cc"]}
    dropped = sorted(a_all - b_all)
    extra = sorted(b_all - a_all)
    if not a["to"]:
        fails.append("缺 To:：草稿必须有收件人（`send-mail-ustc.py` 的 parse() 缺 To 直接 sys.exit）")
    if not a["subject"]:
        fails.append("缺 Subject:：草稿必须有主题")
    if dropped:
        fails.append("收件人集合 A(RFC) ≠ B(发送器模型)：%d 个地址只有 RFC 解析看得见（投出去会被漏发）：%s"
                     % (len(dropped), ", ".join(dropped)))
    if extra:
        fails.append("收件人集合 B(发送器模型) 多出 %d 个条目（该地址/显示名会被拆错，检查首部）：%s"
                     % (len(extra), ", ".join(extra)))
    if a["folded"]:
        warns.append("折行首部：%s（收件人没丢，但折行是漏发事故的温床，建议压成单行再投）"
                     % ", ".join(a["folded"]))
    body = body_region(text)
    na = sorted({c for c in body if ord(c) > 127})
    if na:
        fails.append("正文含非 ASCII 字符：%s" % " ".join(na[:10]))
    if a["subject"].lower().startswith("re:") and not a["irt"]:
        warns.append("Subject 是 `Re:` 但没有 In-Reply-To（回复会脱离原线程）")
    return {"path": path, "fails": fails, "warns": warns, "skips": [], "kind": a["kind"],
            "n_rfc": len(a_all), "n_line": len(b_all),
            "n_body_lines": body.count("\n") + 1 if body else 0, "rfc_addrs": a_all}


def rc_of(r):
    return 1 if r["fails"] else 0


# ---------------------------------------------------------------- 自检
def selftest():
    fails = passes = 0

    def want(cond, what):
        nonlocal fails, passes
        if cond:
            passes += 1
            print("  PASS  " + what)
        else:
            fails += 1
            print("  FAIL  " + what)

    d = Path(tempfile.mkdtemp(prefix="draft-check-st-"))

    def w(name, text):
        p = d / name
        p.write_text(text, encoding="utf-8")
        return str(p)

    SEP = "=" * 78

    clean = w("clean.txt", "To: linux-pm@vger.kernel.org\n"
                           "Cc: Sebastian Reichel <sre@kernel.org>,\n"
                           "    linux-kernel@vger.kernel.org\n"
                           "Subject: Re: [PATCH v3] x\n"
                           "In-Reply-To: <1@example.org>\n\nbody\n")
    r = check(clean)
    want(rc_of(r) == 0 and r["n_rfc"] == 3 and r["kind"] == "rfc822",
         "普通草稿（折行 Cc、带 In-Reply-To）⇒ rc=0，RFC 3 个地址")

    # 2026-12-06 回归：前置说明挡住首部 ⇒ 旧版 SKIP 空绿，现在必须真判且绿
    pre = w("pre.txt", "STATUS: DRAFT（未投）—— 计划 2026-12-09\n"
                       "系列 = patches/upstream/x/\n" + SEP + "\n"
                       "To: linux-pm@vger.kernel.org\n"
                       "Cc: sre@kernel.org,\n    linux-arm-msm@vger.kernel.org\n"
                       "Subject: Re: [PATCH] x\n"
                       "In-Reply-To: <2@example.org>\n" + SEP + "\n\n"
                       "Body text.\n\nThanks,\nQianhui\n\n" + SEP + "\n§GATES（注记：中文不算正文）\n")
    r = check(pre)
    want(rc_of(r) == 0 and r["kind"] == "header-block" and r["n_rfc"] == 3 and not r["skips"],
         "前置说明后的首部块被真判（kind=header-block，3 个地址，不是 SKIP 空绿）")
    want(rc_of(r) == 0, "首部块之后的 §注记区里的非 ASCII 不算正文 ⇒ 仍 rc=0")

    # NEG①：缺 To 的草稿必须红（旧版这里是 SKIP ⇒ rc=0）
    noto = w("noto.txt", "STATUS: DRAFT（未投）\n" + SEP + "\n"
                         "Cc: sre@kernel.org,\n    linux-kernel@vger.kernel.org\n"
                         "Subject: Re: [PATCH] x\n"
                         "In-Reply-To: <3@example.org>\n" + SEP + "\n\nbody\n")
    r = check(noto)
    want(rc_of(r) == 1 and any("缺 To" in f for f in r["fails"]),
         "NEG①：缺 To 的草稿 ⇒ 必须 rc=1（旧版 SKIP 空绿）")

    # NEG②：折行续行上的地址必须被看见（逐行解析会静默丢）
    folded = w("folded.txt", "To: linux-pm@vger.kernel.org\n"
                             "Cc: Sebastian Reichel <sre@kernel.org>,\n"
                             "    Konrad Dybcio <konradybcio@kernel.org>,\n"
                             "    linux-kernel@vger.kernel.org\nSubject: x\n\nbody\n")
    r = check(folded)
    want("konradybcio@kernel.org" in r["rfc_addrs"] and r["n_line"] == 4,
         "NEG②：折行 Cc 续行上的地址必须被看见（RFC 与发送器模型都 4 个）")
    want(rc_of(r) == 0 and any("折行首部" in x for x in r["warns"]),
         "NEG②：折行本身只记 WARN（收件人没丢 ⇒ 不假红）")

    # NEG③：A≠B 的真形态 —— 显示名里带逗号，发送器模型会切成两半
    comma = w("comma.txt", 'To: "Doe, John" <jd@example.org>\nSubject: x\n\nbody\n')
    r = check(comma)
    want(rc_of(r) == 1 and r["n_line"] > r["n_rfc"],
         "NEG③：显示名里的逗号被发送器模型拆错 ⇒ rc=1（A≠B 仍有牙）")

    # NEG④：正文非 ASCII 必须红；缺 Subject 必须红
    na = w("na.txt", "To: a@example.org\nSubject: x\n\nbody 中文\n")
    want(rc_of(check(na)) == 1, "NEG④：正文非 ASCII ⇒ rc=1")
    nosubj = w("nosubj.txt", "To: a@example.org\nCc: b@kernel.org\n\nbody\n")
    r = check(nosubj)
    want(rc_of(r) == 1 and any("缺 Subject" in f for f in r["fails"]),
         "NEG⑤：缺 Subject ⇒ rc=1")

    # NEG⑥：Re: 无 In-Reply-To ⇒ WARN（不红）；inbound dump（Received:）⇒ SKIP（不红）
    noirt = w("noirt.txt", "To: a@example.org\nSubject: Re: x\n\nbody\n")
    r = check(noirt)
    want(rc_of(r) == 0 and any("In-Reply-To" in x for x in r["warns"]),
         "NEG⑥：`Re:` 无 In-Reply-To ⇒ WARN 且 rc=0")
    inbound = w("inbound.txt", "Received: from x by y; Mon, 07 Dec 2026 10:00:00 +0000\n"
                               "To: a@example.org\nSubject: x\n\nbody\n")
    r = check(inbound)
    want(rc_of(r) == 0 and r["skips"], "NEG⑦：inbound dump（Received:）⇒ SKIP，不参与判定")

    print("PASS=%d FAIL=%d" % (passes, fails))
    return 0 if fails == 0 else 1


def check_reply_conf(path, name, emit=False, blacklist=None):
    """Validate the reply envelope; never evaluate SEND.conf as a shell script."""
    path = Path(path)
    conf = {}
    for line in path.with_name('SEND.conf').read_text().splitlines():
        if not line.strip() or line.lstrip().startswith('#'):
            continue
        match = re.fullmatch(r'(TO|CC|SERIES_NAME|PATCH_GLOB)="([^"$`\\]*)"', line)
        if not match or match[1] in conf:
            return 'invalid reply SEND.conf'
        conf[match[1]] = match[2]
    if (not re.fullmatch(r'reply-[a-zA-Z0-9._-]+', name) or
            conf.get('SERIES_NAME') != name or conf.get('PATCH_GLOB') != 'reply.txt'):
        return 'invalid reply series or glob'
    msg = email.message_from_bytes(path.read_bytes())
    if msg.defects or msg.is_multipart() or msg.get_all('Attach') or msg.get_all('Bcc'):
        return 'invalid reply envelope or attachment'

    def addresses(fields):
        return sorted(a.lower() for _, a in email.utils.getaddresses(fields) if a)

    seen = set()
    for key in ('To', 'Cc'):
        fields = msg.get_all(key, [])
        actual = addresses(fields)
        if len(fields) > 1 or len(set(actual)) != len(actual) or seen.intersection(actual):
            return f'duplicate {key} header or recipient'
        if actual != addresses([conf.get(key.upper(), '')]):
            return f'{key} mismatch with SEND.conf'
        seen.update(actual)
    if blacklist:
        blocked = {line.split('\t', 1)[0].strip().lower()
                   for line in Path(blacklist).read_text().splitlines()}
        if seen & blocked:
            return 'blacklisted recipient: ' + ', '.join(sorted(seen & blocked))
    if emit:
        print(conf.get('TO', ''))
        print(conf.get('CC', ''))
    return None


def main():
    ap = argparse.ArgumentParser(add_help=True, description=__doc__.splitlines()[0])
    ap.add_argument("files", nargs="*")
    ap.add_argument("--quiet", action="store_true")
    ap.add_argument("--reply-name", help="要求完整回信并比对同目录 SEND.conf")
    ap.add_argument("--blacklist", help="回信预检：所有 To/Cc（含个人地址）比对黑名单 TSV")
    ap.add_argument("--print-reply-spec", action="store_true", help="供审批脚本读取回信 TO/CC")
    ap.add_argument("--self-test", action="store_true")
    a = ap.parse_args()
    if a.self_test:
        return selftest()
    if not a.files:
        ap.print_help()
        return 2
    if a.blacklist and not a.reply_name:
        ap.error('--blacklist 需要 --reply-name')
    if a.print_reply_spec and (not a.reply_name or len(a.files) != 1):
        ap.error('--print-reply-spec 需要 --reply-name 和唯一回信文件')
    bad = 0
    for p in a.files:
        r = check(p)
        if a.reply_name:
            try:
                error = check_reply_conf(p, a.reply_name, a.print_reply_spec, a.blacklist)
            except (OSError, UnicodeError) as exc:
                error = f'invalid reply input: {exc}'
            if error or r["skips"] or r["kind"] != "rfc822":
                r["fails"].append(error or "不是完整 RFC 回信")
        status = "FAIL" if r["fails"] else ("SKIP" if r["skips"] else ("WARN" if r["warns"] else "OK"))
        if r["fails"]:
            bad += 1
        if a.print_reply_spec:
            if r["fails"]:
                print('; '.join(r["fails"]), file=sys.stderr)
            return rc_of(r)
        if not a.quiet or status != "OK":
            print("%-6s %s  (%s；RFC %d 收件人 / 发送器模型 %d / 正文 %d 行)" % (
                status, r["path"], r["kind"], r["n_rfc"], r["n_line"], r["n_body_lines"]))
            for f in r["fails"]:
                print("   ✗", f)
            for w in r["warns"]:
                print("   !", w)
            for k in r["skips"]:
                print("   -", k)
    print("\n合计 %d 份：FAIL %d 份" % (len(a.files), bad))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
