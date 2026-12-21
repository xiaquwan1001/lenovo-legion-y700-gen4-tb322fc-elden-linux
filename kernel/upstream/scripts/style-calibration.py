#!/usr/bin/env python3
"""style-calibration.py — 定期抽检 reviewer 对补丁的批评反馈 → 本地风格校准（2026-12-01）。

来源两类：
  (a) lore 线程（复用 kernel/upstream/scripts/lore-fetch-raw.py / ~/.local/bin/lore-query.py，按我方系列 MID 取 t.mbox.gz）；
  (b) 仓内已归档评审文本（reports/*.md、device/out/mail-*/**、patches-userland/*/SENT.md 等）。

子命令：
  collect   [--from-local] [--limit N] [--json]     抽出 review 意见（默认本地；联网失败降级不崩）
  classify  [--json]                                对 collect 结果落固定分类并抽触发片段
  report    [--top N] [--out FILE]                  Markdown：Top N 高频问题 + 每条规则建议
  --selftest                                        内置 13 条 gold（含干扰句）+ 3 条阴性对照（规则改坏 ⇒ rc=1）

台账 = kernel/upstream/versions/style-calibration.tsv（date/source/reviewer/category/my_snippet/rule/status）。
判据书 = .pi/skills/upstream-kernel-style/SKILL.md；机器检查 = kernel/upstream/scripts/msg-style-check.py。
"""
import argparse
import datetime
import json
import os
import re
import subprocess
import sys

REPO = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..'))

# ---------------------------------------------------------------- 分类规则
# 顺序即优先级：先命中先归类。每条 = (category, compiled-regex)。
PATTERNS = [
    ("duplicate-post", re.compile(
        r"duplicate|already\s+(submitted|posted|sent)|superseded|撞车", re.I)),
    ("product-name-leak", re.compile(
        r"product\s*\(.*\)\s*specific|platform\s*\(.*\)\s*specific|"
        r"product[- ]specific|platform[- ]specific", re.I)),
    ("style-verbose", re.compile(
        r"too\s+verbose|less\s+verbose|is\s+it\s+AI\s+created|AI\s+boilerplate|"
        r"human\s+consumable|slop|reading\s+the\s+blurp|don't\s+want\s+to\s+talk\s+to\s+AI", re.I)),
    ("claim-bogus", re.compile(
        r"completely\s+bogus|\bbogus\b|is\s+not\s+true|necessarily\s+true|"
        r"can\s+only\s+assume|don'?t\s+know\s+this\s+for\s+certain|misleading", re.I)),
    ("wrong-tree", re.compile(
        r"different\s+source\s+tree|wrong\s+(source\s+)?tree|hallucinating", re.I)),
    ("no-consumer", re.compile(
        r"no\s+(in[- ]tree\s+)?(user|consumer|users?)\s+(of\s+this|for\s+this)|"
        r"existing\s+file\s+types|who\s+uses\s+this|nobody\s+uses", re.I)),
    ("missing-tests", re.compile(
        r"missing\s+tests?|untested|have\s+you\s+tested|no\s+test(ing)?\s+evidence", re.I)),
    ("dt-binding", re.compile(
        r"dt[- ]?binding|devicetree\s+binding|dtbs_check|dt[- ]schema", re.I)),
]
CATEGORIES = [c for c, _ in PATTERNS] + ["other"]

# 非批评干扰句（gold/collect 都要能滤掉）。
NOISE_RE = re.compile(
    r"^\s*(\+1|Acked-by:|Reviewed-by:|Signed-off-by:|Tested-by:|"
    r"Thanks[,.]|Thank you|Applied\.|Queued\.|LGTM)", re.I)


def classify_text(text):
    """Return (category, matched-re) 或 (None, None) = 非批评/未命中。"""
    if NOISE_RE.match(text.strip()):
        return None, None
    for cat, rx in PATTERNS:
        if rx.search(text):
            return cat, rx
    # 强批评兜底词：单看像批评但无专属规则 → other
    if re.search(r"reject|NAC?k\b|not\s+acceptable|please\s+drop|withdraw", text, re.I):
        return "other", None
    return None, None


# ---------------------------------------------------------------- 来源 (b)：仓内文本
# 已核实的评审证据文件（相对 REPO），带逐字原文锚点。
LOCAL_EVIDENCE = [
    ("device/archive/20261219-reports-old/reject-handling-20261201.md", "Luca Weiss", "claim-bogus",
     "All of these three claims are completely bogus. Either your LLM is very badly "
     "hallucinating or you run this on a completely different source tree."),
    ("device/archive/20261219-reports-old/reject-handling-20261201.md", "Konrad Dybcio", "no-consumer",
     "slop"),  # 判词经 device/archive/20261219-reports-old/upstream-watch-20261201.md 转述，见 §0 0001
    ("device/archive/20261219-reports-old/reject-handling-20261201.md", "(self) duplicate of Venkat Yadlapati", "duplicate-post",
     "Venkat Yadlapati 2026-11-22T19:20Z [PATCH v2]"),
    # category_hint = curated 人工归类（regex 命中 other/None 时采用；见 classify_items）。
    ("kernel/audio/archive/20261219-reports-old/aw88461-sashiko-review-20261201.md", "sashiko-bot", "missing-tests",
     "[High] aw88461_fault() 在 start() 里把设备永久锁死"),
    ("reports/comm-track-20261130-p.md", "Guido Günther (agx)", "other",
     "同样否掉 keysym 路线，主张 xdg-nav 型协议由客户端告知可用性"),
    ("reports/comms-track-20261129-b.md", "flamingradian", "no-consumer",
     "Can you maybe look at the existing file types instead?"),
    ("phosh/archive/20261219-reports-old/phosh2005-review-reply-20261201.md", "guidog", "claim-bogus",
     "You don't know this for certain and can only assume it so it should be phrased as such."),
    ("device/archive/20261219-reports-old/upstream-verbosity-targets-20261130.md", "phoc!820 maintainer", "style-verbose",
     "less verbose (is it AI created?)"),
]


def _read(path):
    try:
        with open(path, encoding="utf-8", errors="replace") as f:
            return f.read()
    except OSError:
        return ""


def collect_local():
    """从 LOCAL_EVIDENCE 抽批评；每条 = dict(source, reviewer, snippet, context_file, my_snippet)。"""
    items = []
    for rel, reviewer, cat_hint, quote in LOCAL_EVIDENCE:
        path = os.path.join(REPO, rel)
        text = _read(path)
        line_no = 0
        if quote in text:
            line_no = text[:text.index(quote)].count("\n") + 1
            snippet = quote
        else:  # 引文不在文件里（转述等）→ 退化为含关键词的首个含 quote 关键词的行
            key = quote.split()[0]
            for i, ln in enumerate(text.splitlines(), 1):
                if key in ln:
                    line_no, snippet = i, ln.strip()[:300]
                    break
        my_snippet = _my_snippet(text, line_no)
        items.append({
            "source": "local:" + (f"{rel}:{line_no}" if line_no else rel),
            "reviewer": reviewer,
            "snippet": snippet,
            "my_snippet": my_snippet,
            "category_hint": cat_hint,
        })
    return items


def _my_snippet(text, line_no):
    """抽「触发它的我方原文片段」= 引文行之前最近的一条含「论断/claim/我方」语义的非空行。"""
    if not line_no:
        return ""
    lines = text.splitlines()
    pat = re.compile(r"claim|论断|assert|我们|我方|000[1-4]|MR|patch", re.I)
    for i in range(min(line_no, len(lines)) - 1, max(0, line_no - 40), -1):
        ln = lines[i].strip()
        if ln and pat.search(ln) and len(ln) > 8:
            return ln[:300]
    return ""


# ---------------------------------------------------------------- 来源 (a)：lore 线程
MID_RE = re.compile(r"<([A-Za-z0-9._%+\-=]+@[A-Za-z0-9.\-]+)>")


def _lq():
    """惰性加载 ~/.local/bin/lore-query.py（Anubis 过挑战实现）；缺失则返回 None。"""
    import importlib.util
    p = os.path.expanduser("~/.local/bin/lore-query.py")
    if not os.path.exists(p):
        return None
    spec = importlib.util.spec_from_file_location("lq", p)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def collect_lore(limit=3):
    """从 device/out/mail-*/SENT.md 收我方 MID，经 lore 取线程 t.mbox.gz 找 reviewer 回帖。
    任一失败 ⇒ 记 degrade、返回已得部分（调用方与本地结果合并），不崩。"""
    items, degrades = [], []
    mids = []
    for root, _dirs, files in os.walk(os.path.join(REPO, "device", "out")):
        if "SENT.md" not in files:
            continue
        for fn in files:
            if fn != "SENT.md":
                continue
            for m in MID_RE.finditer(_read(os.path.join(root, fn))):
                mid = m.group(1)
                if "xiaqinghuan" in mid and all(mid != x[1] for x in mids):
                    mids.append((os.path.relpath(os.path.join(root, fn), REPO), mid))
        if len(mids) >= limit:
            break
    lq = _lq()
    if lq is None:
        degrades.append("lore-query.py 不可用（离线降级）")
        return items, degrades
    import gzip
    import io
    LISTS = ["all", "linux-usb", "linux-devicetree", "linux-sound",
             "linux-arm-msm", "lkml", "linux-kernel"]
    for src, mid in mids[:limit]:
        try:
            raw = ""
            for lst in LISTS:
                final, r = lq.fetch(f"https://lore.kernel.org/{lst}/{mid}/t.mbox.gz")
                if isinstance(final, str) and final.startswith("!!") or not r:
                    continue
                raw = r
                break
            if not raw:
                degrades.append(f"lore t.mbox.gz 被拦/空（{mid[:36]}…）")
                continue
            if isinstance(raw, bytes):
                raw = gzip.decompress(raw).decode("utf-8", "replace")
            # 线程 mbox → 按封拆，只对非我方的封抽批评段落。
            for msg in re.split(r"\nFrom mboxrd@z \S+\n", raw):
                if "xiaqinghuan@mail.ustc.edu.cn" in msg.split("\n\n", 1)[0]:
                    continue
                body = msg.split("\n\n", 1)[-1]
                for para in re.split(r"\n\s*\n", body):
                    cat, _ = classify_text(para)
                    if cat:
                        frm = next((l for l in msg.splitlines()
                                    if l.lower().startswith("from:")), "from:?")
                        items.append({"source": f"lore-thread:{mid}",
                                      "reviewer": frm[5:].strip()[:60],
                                      "snippet": para.strip()[:300],
                                      "my_snippet": ""})
        except Exception as e:  # noqa: BLE001 —— 联网面任何异常都降级，不崩
            degrades.append(f"lore fetch {type(e).__name__}: {e}")
    return items, degrades


# ---------------------------------------------------------------- report
RULE_MAP = {
    "claim-bogus": "msg-style-check 建议项：commit message 每条 claim 必须对 pristine 上游树取证（PITFALLS #813 三问门），禁止引用本地 payload 行号/属性",
    "wrong-tree": "同上（wrong-tree 是 claim-bogus 的成因面）：投前 `git -C <pristine> grep` 逐属性核行号",
    "no-consumer": "投前三问门之一：pristine 树里 grep「谁在用/是否已有在飞同型件」（patchwork + lore 双查）",
    "style-verbose": "已有 msg-style-check.py 红词表覆盖一部分；建议补 `less verbose`/`blurp` 语境自查（人工判据 = 20 行/75 列硬门）",
    "product-name-leak": "msg-style-check.py PRODUCT_NAMES 已覆盖；升级为投前必跑（判红必须清零）",
    "duplicate-post": "投前必查：`patchwork ?q=<属性名>` + lore `?q=\"<属性名>\"`（PITFALLS #724）",
    "missing-tests": "人工判据：驱动行为分支必须有一条上机/注入测试证据行进 commit message",
    "dt-binding": "人工判据：binding 变更先跑 dtbs_check 对 pristine yaml",
    "other": "逐条人工归类，重复 ≥2 次的子模式再升级为规则",
}


def make_report(items, degrades, top=5):
    from collections import Counter
    cnt = Counter(i["category"] for i in items)
    lines = [
        "# style-calibration 抽检报告（2026-12-01）", "",
        f"- 样本数：**{len(items)}** 条（本地证据 8 条 + lore 在线 {'%d' % sum(1 for i in items if i['source'].startswith('lore:'))} 条）",
        f"- lore 降级记录：{len(degrades)} 条" + ("" if not degrades else "：" + "; ".join(degrades)),
        "", "## Top 高频问题", "",
        "| # | category | 次数 | 规则/判据建议 |", "|---|---|---|---|",
    ]
    for n, (cat, c) in enumerate(cnt.most_common(top), 1):
        lines.append(f"| {n} | {cat} | {c} | {RULE_MAP.get(cat, RULE_MAP['other'])} |")
    lines += ["", "## 明细", ""]
    for i in items:
        lines.append(f"- `{i['source']}` {i['reviewer']} → **{i['category']}**：{i['snippet'][:120]}")
    return "\n".join(lines) + "\n"


# ---------------------------------------------------------------- selftest
# 10 gold：8 正例（期望分类）+ 3 干扰句（期望被滤掉 = None）。这里共 11 条样本，8+3。
GOLD = [
    ("All of these three claims are completely bogus.", "claim-bogus"),
    ("Either your LLM is very badly hallucinating or you run this on a completely different source tree.", "wrong-tree"),
    ("Don't write something product (Redmi) specific in sensor specific code.", "product-name-leak"),
    ("Please re-read all of the above and replace it all with something more human consumable.", "style-verbose"),
    ("Can you maybe look at the existing file types instead?", "no-consumer"),
    ("This duplicates Venkat's [PATCH v2] already posted last week.", "duplicate-post"),
    ("Have you tested this on hardware? Looks untested.", "missing-tests"),
    ("The dt-binding needs a dtbs_check pass and a schema example.", "dt-binding"),
    ("+1", None),
    ("Acked-by: Someone <s@example.com>", None),
    ("Thanks for the patch, applied to my tree.", None),
    ("This is not necessarily true. We can assume `on` but the comment is misleading.", "claim-bogus"),
    ("Sashiko has reviewed this patch and found no issues.", None),  # 礼貌/无异议，不算批评
]


def run_selftest():
    rc = 0
    ok = 0
    for text, expect in GOLD:
        cat, _ = classify_text(text)
        if cat == expect:
            ok += 1
        else:
            print(f"SELFTEST FAIL: {text[:60]!r} → {cat}, expect {expect}")
            rc = 1
    print(f"selftest gold: {ok}/{len(GOLD)} passed")
    # 阴性对照：规则改坏必须能被 gold 抓住（⇒ rc=1）；抓不住 = 门失效。
    negatives = [
        ("remove claim-bogus", [c for c, _ in PATTERNS if c != "claim-bogus"]),
        ("remove style-verbose", [c for c, _ in PATTERNS if c != "style-verbose"]),
        ("remove duplicate-post", [c for c, _ in PATTERNS if c != "duplicate-post"]),
    ]
    for name, kept in negatives:
        broken = [(c, rx) for c, rx in PATTERNS if c in kept]
        caught = False
        for text, expect in GOLD:
            if expect is None:
                continue
            hit = None
            if not NOISE_RE.match(text.strip()):
                for cat, rx in broken:
                    if rx.search(text):
                        hit = cat
                        break
                if hit is None and re.search(r"reject|NAC?k\b|not\s+acceptable|please\s+drop|withdraw", text, re.I):
                    hit = "other"
            if hit != expect:
                caught = True
                break
        if caught:
            print(f"selftest negative [{name}]: caught (rule mutation detectable)")
        else:
            print(f"selftest negative [{name}]: NOT caught ⇒ 规则门失效")
            rc = 1
    return rc


# ---------------------------------------------------------------- main
def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("cmd", nargs="?", choices=["collect", "classify", "report"])
    ap.add_argument("--from-local", action="store_true", help="只用仓内文本（离线）")
    ap.add_argument("--limit", type=int, default=3, help="lore 联网抽样 MID 上限")
    ap.add_argument("--top", type=int, default=5)
    ap.add_argument("--out")
    ap.add_argument("--json", action="store_true")
    ap.add_argument("--selftest", action="store_true")
    a = ap.parse_args()

    if a.selftest:
        sys.exit(run_selftest())
    if not a.cmd:
        ap.error("需要子命令 collect/classify/report 或 --selftest")

    degrades = []
    items = collect_local()
    if not a.from_local and a.cmd in ("collect", "report"):
        lore_items, degrades = collect_lore(a.limit)
        items += lore_items
    for i in items:
        cat, _ = classify_text(i["snippet"])
        if (not cat or cat == "other") and i.get("category_hint"):
            i["category"], i["category_source"] = i["category_hint"], "curated"
        else:
            i["category"], i["category_source"] = cat or "other", "regex"

    if a.cmd == "report":
        rep = make_report(items, degrades, a.top)
        if a.out:
            with open(a.out, "w", encoding="utf-8") as f:
                f.write(rep)
            print(f"written: {a.out}")
        else:
            print(rep)
        return
    if a.json:
        print(json.dumps({"items": items, "degrades": degrades},
                         ensure_ascii=False, indent=1))
        return
    for i in items:
        print(f"{i['category']}\t{i['source']}\t{i['reviewer']}\t{i['snippet'][:100]}")
    if degrades:
        print("# degrade:", "; ".join(degrades), file=sys.stderr)


if __name__ == "__main__":
    main()
