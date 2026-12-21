#!/usr/bin/env python3
"""mail-rcpt-dedup.py — 投递前**收件人集合防重**静态核对（离线、零网络、零发送）。

为什么要有它（2026-12-05 事故的另一面）：
  `kernel/upstream/scripts/send/rate.py`（旧名 `send-rate.py`）管「同一天给同一域/同一列表/同一系列发第几版」，但它只看**已发生过**的投递；
  草稿如果自己就把某人同时写进 To 与 Cc（或同一地址换个大小写/显示名写两遍），频率门永远看不见
  ——同一个地址会在一次投递里收到两封，收件人侧表现与「一天两版」同类。
  另外 `send-mail-ustc.py` 的首部解析**逐行**、不认 RFC 822 折行续行（`mail-draft-check.py` 的教训），
  折行里的地址一旦被漏读，静态集合就会假绿 ⇒ 本工具必须用 RFC 解析、并把折行样本做成 NEG 断言。

四条判据（`--check`）
  ① To ∩ Cc = ∅（同一地址不得既在 To 又在 Cc）。
  ② 归一化后不得重复：地址小写化、显示名丢弃、空白削掉；同一条首部内重复、跨 To/Cc 重复都算红。
  ③ 同一收件人域**同日**重复：跨被检文件按出现日分组，同一「频率键」（个人地址取域、列表地址取整址）
     在同一天出现在 ≥2 份里即红。日 = `--date` > `Date:` 首部 > `X-Send-Date:` 首部；都没有 ⇒ 该文件 SKIP 这条。
  ④ 列表地址与个人域分开计：列表域（`vger.kernel.org` / `lists.*` 等）按整址计，其余按域计；
     输出里两个计数分开给，③ 的键也按同一口径分桶。

输入
  草稿（RFC 822 首部：`To:` / `Cc:`，认折行）或 `SEND.sh`（`TO="…"` / `CC="…"` 变量；无 To/Cc 变量则整文件地址合为一桶，① 记 SKIP）。

用法 / 退出码
  kernel/upstream/scripts/mail-rcpt-dedup.py --check <文件…> [--date YYYY-MM-DD] [--tsv]
  kernel/upstream/scripts/mail-rcpt-dedup.py --self-test
  0 = 绿（无红项；SKIP 不影响结论）；1 = 红（有 ①②③ 之一）；2 = 用法/环境错（没文件、读不到、解析不出收件人）。

口径边界：只判「集合是否重复」，**不判**内容、不判地址是否真实存在（那是 mail-rcpt-check.py 的 RCPT 面）、
不联网；要判「今天还能不能发第 N 版」请接着跑 `kernel/upstream/scripts/send/rate.py --check`。
"""
import argparse
import email
import email.utils
import importlib.util
import re
import sys
import tempfile
from pathlib import Path

LIST_DOMAINS = {
    "vger.kernel.org", "lists.linux.dev", "lists.infradead.org", "lists.freedesktop.org",
    "lists.osuosl.org", "lists.denx.de", "lists.openwrt.org", "lists.01.org",
    "lists.sourceforge.net", "lore.kernel.org",
}
SEND_DATE_HEADERS = ("X-Send-Date", "Send-Date")


def _parser():
    """复用 mail-rcpt-check.py 的地址正则（单一真源；失败退内置）。"""
    p = Path(__file__).resolve().parent / "mail-rcpt-check.py"
    try:
        spec = importlib.util.spec_from_file_location("mail_rcpt_check", p)
        mod = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(mod)
        return mod.ADDR_RE
    except Exception:
        return re.compile(r"[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}")


ADDR_RE = _parser()


def norm(addr):
    return (addr or "").strip().strip("<>").lower()


def parse_message(path):
    """→ dict(to, cc, date, subject, kind)；`to`/`cc` = 归一化后的地址表（保留重复，供 ② 判重）。"""
    raw = Path(path).read_bytes()
    text = raw.decode("utf-8", "replace")
    if path.endswith(".sh") or re.search(r'^\s*(TO|CC)=["\']', text, re.M):
        to, cc = parse_send_sh(text)
        kind = "send.sh"
        date = None
        m = re.search(r'^\s*(?:SEND_?DATE|DATE)=["\']?(\d{4}-\d{2}-\d{2})', text, re.M)
        if m:
            date = m.group(1)
        subject = None
    else:
        msg = email.message_from_bytes(raw)
        kind = "rfc822"

        def addrs(h):
            return [norm(a) for _, a in email.utils.getaddresses([str(h)]) if a] if h else []

        to, cc = addrs(msg.get("To")), addrs(msg.get("Cc"))
        date = rfc822_date(msg)
        subject = (msg.get("Subject") or "").strip() or None
        if not to and not cc:
            # 本仓 `device/out/mail-*/ping-*.txt` 这类草稿把 `STATUS:`/`系列 =`/链接放在最前面，真首部在分隔线之后；
            # RFC 解析会因为“首个非首部行”提前收尾而看不见收件人（mail-draft-check.py 因此在 4 封草稿上 SKIP）。
            blk = header_block(raw)
            if blk:
                msg2 = email.message_from_string(blk)
                to, cc = addrs(msg2.get("To")), addrs(msg2.get("Cc"))
                date = rfc822_date(msg2) or date
                subject = (msg2.get("Subject") or "").strip() or subject
                kind = "header-block"
    return dict(path=str(path), kind=kind, to=to, cc=cc, date=date, subject=subject)


HEADER_LINE = re.compile(r"^(To|Cc|Subject|In-Reply-To|References|Date|From):")


def header_block(raw):
    """从被前置说明挡住的草稿里抽出首部块（只留首部行及其折行续行）。"""
    keep, in_blk = [], False
    for line in raw.decode("utf-8", "replace").splitlines():
        if HEADER_LINE.match(line):
            in_blk = True
            keep.append(line)
        elif in_blk and line[:1] in (" ", "\t"):
            keep.append(line)
        elif in_blk and not line.strip():
            keep.append("")
        else:
            in_blk = False
    return "\n".join(keep) if keep else ""


def rfc822_date(msg):
    """`Date:` 优先；其次 `X-Send-Date:`/`Send-Date:`（后者只接受 YYYY-MM-DD 前缀）。"""
    d = msg.get("Date")
    if d:
        try:
            return email.utils.parsedate_to_datetime(str(d)).date().isoformat()
        except Exception:
            pass
    for h in SEND_DATE_HEADERS:
        v = msg.get(h)
        if v:
            m = re.match(r"\s*(\d{4}-\d{2}-\d{2})", str(v))
            if m:
                return m.group(1)
    return None


def parse_send_sh(text):
    """SEND.sh 的 `TO=` / `CC=` 变量（去掉注释行，避免把说明文字里的地址当收件人）。"""
    body = "\n".join(l for l in text.splitlines() if not l.lstrip().startswith("#"))
    out = {}
    for var, alt in (("TO", "To"), ("CC", "Cc")):
        pat = r"^\s*(?:%s|%s)=[\"']([^\"']*)[\"']" % (var, alt)
        m = re.search(pat, body, re.M)
        out[var] = [norm(a) for a in ADDR_RE.findall(m.group(1))] if m else []
    if not out["TO"] and not out["CC"]:
        return [norm(a) for a in ADDR_RE.findall(body)], []
    return out["TO"], out["CC"]


def key_of(addr):
    """频率键：列表域按整址，个人地址按域。"""
    dom = addr.rsplit("@", 1)[-1]
    return ("list:" + addr) if dom in LIST_DOMAINS else ("dom:" + dom)


def is_list(addr):
    return addr.rsplit("@", 1)[-1] in LIST_DOMAINS


def check_files(paths, override_date=None):
    """→ (rc, rows)；rows = 每文件一条 dict（含红项说明）。"""
    msgs = []
    for p in paths:
        if not Path(p).is_file():
            print("mail-rcpt-dedup: 读不到 %s" % p, file=sys.stderr)
            return 2, []
        m = parse_message(p)
        if override_date:
            m["date"] = override_date
        if not m["to"] and not m["cc"]:
            print("mail-rcpt-dedup: %s 解析不出任何收件人（To/Cc 都没有）" % p, file=sys.stderr)
            return 2, []
        msgs.append(m)

    rows = []
    day_index = {}  # (date, key) -> [file,…]
    for m in msgs:
        reds = []
        to_set, cc_set = set(m["to"]), set(m["cc"])
        # ① To ∩ Cc
        inter = sorted(to_set & cc_set)
        if inter:
            reds.append("① To∩Cc 交集：" + ", ".join(inter))
        # ② 归一化后重复（同一条首部内，或跨 To/Cc）
        dup = []
        for name, lst in (("To", m["to"]), ("Cc", m["cc"])):
            seen = {}
            for a in lst:
                if a in seen:
                    dup.append("%s 内重复 %s" % (name, a))
                seen[a] = 1
        for a in sorted(to_set & cc_set):
            dup.append("To/Cc 各现一次 %s" % a)
        if dup:
            reds.append("② 归一化重复：" + "; ".join(sorted(set(dup))))
        # ③ 同日同键（跨文件）
        keys = {key_of(a) for a in to_set | cc_set}
        if m["date"]:
            for k in sorted(keys):
                day_index.setdefault((m["date"], k), []).append(m["path"])
        # ④ 分桶计数
        lists = sorted({a for a in to_set | cc_set if is_list(a)})
        persons = sorted({a for a in to_set | cc_set if not is_list(a)})
        rows.append(dict(path=m["path"], kind=m["kind"], date=m["date"], to=len(m["to"]),
                         cc=len(m["cc"]), to_set=len(to_set), cc_set=len(cc_set),
                         lists=lists, persons=persons, reds=reds, keys=keys,
                         subject=m["subject"]))

    for (day, k), files in sorted(day_index.items()):
        if len(files) < 2:
            continue
        for r in rows:
            if r["path"] in files and r["date"] == day and k in r["keys"]:
                r["reds"].append("③ 同日（%s）同键 %s 出现在 %d 份文件：%s"
                                 % (day, k, len(files), ", ".join(sorted(set(files)))))
    rc = 1 if any(r["reds"] for r in rows) else 0
    return rc, rows


def print_human(rows, rc):
    for r in rows:
        tag = "RED " if r["reds"] else "OK  "
        day = r["date"] or "SKIP(无日期)"
        print("%s%s  [%s]  To=%d(%d 唯一)  Cc=%d(%d 唯一)  列表=%d  个人=%d  日=%s"
              % (tag, r["path"], r["kind"], r["to"], r["to_set"], r["cc"], r["cc_set"],
                 len(r["lists"]), len(r["persons"]), day))
        if r["lists"]:
            print("      列表键：" + ", ".join(r["lists"]))
        for red in r["reds"]:
            print("      ❌ " + red)
    print("== %d 份文件，%s ==" % (len(rows), "RED" if rc else "GREEN"))
    return rc


def print_tsv(rows):
    print("file\tkind\tdate\tto\tto_unique\tcc\tcc_unique\tlists\tpersons\tverdict\tdetail")
    for r in rows:
        print("\t".join([r["path"], r["kind"], r["date"] or "-", str(r["to"]), str(r["to_set"]),
                         str(r["cc"]), str(r["cc_set"]), str(len(r["lists"])), str(len(r["persons"])),
                         "RED" if r["reds"] else "OK",
                         ("; ".join(r["reds"]) or "-").replace("\t", " ")]))
    return 0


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

    d = Path(tempfile.mkdtemp(prefix="rcpt-dedup-st-"))

    def w(name, text):
        p = d / name
        p.write_text(text, encoding="utf-8")
        return str(p)

    clean = w("clean.txt", "To: a@example.org\nCc: b@kernel.org,\n\tdevicetree@vger.kernel.org\n"
                             "Subject: x\nDate: Mon, 07 Dec 2026 10:00:00 +0000\n\nbody\n")
    ok_rc, ok_rows = check_files([clean], "2026-12-09")
    want(ok_rc == 0, "干净件（折行 Cc、两个域）⇒ 绿")

    # 前置说明挡住首部（本仓 ping-*.txt 的形态）：RFC 解析看不见收件人时退「头块扫描」
    pre = w("pre.txt", "STATUS: DRAFT（未投）—— 计划 2026-12-09\n系列 = patches/upstream/x/\n"
                       "================\nTo: linux-pm@vger.kernel.org\n"
                       "Cc: sre@kernel.org,\n    linux-arm-msm@vger.kernel.org\nSubject: x\n=====\n\nbody\n")
    pre_rc, pre_rows = check_files([pre], None)
    want(pre_rc == 0 and pre_rows[0]["kind"] == "header-block" and pre_rows[0]["cc"] == 2,
         "前置说明后的首部块也能解析（kind=header-block，Cc=2）")

    # NEG 1：To∩Cc 必须红
    inter = w("inter.txt", "To: a@example.org, b@kernel.org\nCc: b@kernel.org\n"
                             "Subject: x\nDate: Mon, 07 Dec 2026 10:00:00 +0000\n\nbody\n")
    inter_rc, inter_rows = check_files([inter], "2026-12-09")
    want(inter_rc == 1 and any("①" in r for r in inter_rows[0]["reds"]),
         "NEG①：同一地址既在 To 又在 Cc ⇒ 必须红")

    # NEG 2：折行里的地址必须被看见（逐行解析会丢）
    folded = w("folded.txt", "To: linux-pm@vger.kernel.org\n"
                             "Cc: Sebastian Reichel <sre@kernel.org>,\n"
                             "    Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>,\n"
                             "    linux-kernel@vger.kernel.org\nSubject: x\n\nbody\n")
    fold_rc, fold_rows = check_files([folded], None)
    want("konrad.dybcio@oss.qualcomm.com" in fold_rows[0]["lists"] + fold_rows[0]["persons"],
         "NEG②：折行续行上的地址必须出现在集合里（逐行解析会静默丢）")
    want(fold_rows[0]["cc"] == 3, "NEG②：Cc 折行三段被数成 3 个（不是 1 个）")

    # NEG 3：大小写归一后同址重复必须红
    case = w("case.txt", "To: Thinh.Nguyen@synopsys.com, thinh.nguyen@synopsys.com\nSubject: x\n\nbody\n")
    case_rc, case_rows = check_files([case], None)
    want(case_rc == 1 and any("②" in r for r in case_rows[0]["reds"]),
         "NEG③：同址大小写归一后重复 ⇒ 必须红")

    # NEG 4：同日同域跨文件必须红；不同日必须绿
    a1 = w("day1a.txt", "To: someone@kernel.org\nDate: Wed, 09 Dec 2026 01:00:00 +0000\n\nbody\n")
    a2 = w("day1b.txt", "To: another@kernel.org\nDate: Wed, 09 Dec 2026 09:00:00 +0000\n\nbody\n")
    same_rc, same_rows = check_files([a1, a2], None)
    want(same_rc == 1 and any("③" in r for r in same_rows[0]["reds"]),
         "NEG④：同一 UTC 日两个文件都打 kernel.org ⇒ 必须红")
    b2 = w("day2b.txt", "To: another@kernel.org\nDate: Thu, 10 Dec 2026 09:00:00 +0000\n\nbody\n")
    diff_rc, _ = check_files([a1, b2], None)
    want(diff_rc == 0, "不同日同域 ⇒ 绿（日界有效）")

    # 列表 vs 个人分开计：同一天同一列表两个不同地址仍算同键（列表 = 整址）⇒ 红；不同列表 ⇒ 绿
    l1 = w("list1.txt", "To: linux-kernel@vger.kernel.org\nDate: Fri, 11 Dec 2026 01:00:00 +0000\n\nb\n")
    l2 = w("list2.txt", "To: linux-arm-msm@vger.kernel.org\nDate: Fri, 11 Dec 2026 02:00:00 +0000\n\nb\n")
    l_rc, l_rows = check_files([l1, l2], None)
    want(l_rc == 0 and l_rows[0]["lists"] and not l_rows[1]["lists"][0].startswith("dom"),
         "NEG⑤：同日两个**不同列表** ⇒ 绿（列表按整址计，与个人域分开）")

    # 无 Date ⇒ ③ SKIP，不因缺日期变红
    nodate = w("nodate.txt", "To: a@example.org\nCc: b@kernel.org\n\nbody\n")
    nd_rc, nd_rows = check_files([nodate], None)
    want(nd_rc == 0 and nd_rows[0]["date"] is None, "无 Date ⇒ ③ 记 SKIP，仍绿（不假红）")

    # SEND.sh 的 TO=/CC= 变量
    sh = w("SEND.sh", '#!/bin/bash\nTO="a@example.org"\nCC="b@kernel.org,devicetree@vger.kernel.org"\n')
    sh_rc, sh_rows = check_files([sh], None)
    want(sh_rc == 0 and sh_rows[0]["to"] == 1 and sh_rows[0]["cc"] == 2,
         "SEND.sh：TO=/CC= 变量被拆成 To=1 / Cc=2")

    # 用法错：没有收件人 ⇒ 2
    bad = w("bad.txt", "Subject: x\n\nbody\n")
    bad_rc, _ = check_files([bad], None)
    want(bad_rc == 2, "NEG⑥：解析不出收件人 ⇒ 退出码 2（用法/环境错，不当绿）")
    want(check_files([str(d / "nope.txt")], None)[0] == 2, "NEG⑥b：文件不存在 ⇒ 退出码 2")

    print("PASS=%d FAIL=%d" % (passes, fails))
    return 0 if fails == 0 else 1


def main():
    ap = argparse.ArgumentParser(prog="mail-rcpt-dedup.py", description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--check", nargs="+", metavar="FILE")
    ap.add_argument("--date", default=None, help="覆盖所有文件的判定日（YYYY-MM-DD）")
    ap.add_argument("--tsv", action="store_true")
    ap.add_argument("--self-test", action="store_true")
    a = ap.parse_args()
    if a.self_test:
        return selftest()
    if not a.check:
        ap.print_help()
        return 2
    rc, rows = check_files(a.check, a.date)
    if rc == 2:
        return 2
    print_tsv(rows) if a.tsv else print_human(rows, rc)
    return rc


if __name__ == "__main__":
    sys.exit(main())
