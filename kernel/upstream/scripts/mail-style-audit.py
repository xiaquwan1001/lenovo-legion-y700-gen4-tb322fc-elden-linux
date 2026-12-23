#!/usr/bin/env python3
"""mail-style-audit.py — 回信「像不像人写的」审计（2026-12-10，判据 = Marco Giunta 投诉原文）

为什么要有它（不是又一个长度门）：
    2026-12-10 Marco 的第三封投诉逐条点名了一种**比啰唆更严重**的失败——回信读起来像
    「chatbot 在附和用户」，不是「人在回评审」。原话：「you clearly replied to me by
    copy-pasting your agent's output: I can't help but notice my *exact* wording parroted
    back, and the classic LLM "you're right" multiple times. Your replies read like a
    chatbot validating its user」；「I spent hours of my free time on this review ... Please
    don't treat me like Sashiko」；以及「how you, in your own words, "reviewed every line and
    checked every claim"」。
    现有的 `msg-style-check.py --reply`（R7–R10：自有正文行数 / 开场问候 / meta 套话 /
    顶部回复）**把这三封判成 GREEN**（见 `out/mail-r73/aw88461-replies/logs/gates-r73.txt`）
    —— 它们确实短、没问候、没「hope this helps」、没顶回。被投诉的是**另一组形态**，所以
    需要另一组判据。长度门管「多长」，本门管「像谁写的」。

判据表（逐条接到 Marco 的原话；级别与阈值见下表后的常量）：
    M1 复述对方原词        回信自有正文里出现 reviewer 原信的 ≥5 词连续片段 → 判红
                           （「my *exact* wording parroted back」）
    M2 附和辞反复          `you are right` / `you are correct` 一族：出现即判红；同一线程
                           合计 ≥2 另出一条批级判红（「the classic LLM "you're right"
                           multiple times」）；`fair point`/`good catch` 一族只 warn
    M3 感谢/客套堆叠        thank*/sorry 计数：2 → warn，≥3 → 判红（「不感谢三遍」）
    M4 自我认证无背书      `reviewed every line`/`checked every claim` 这类**全称保证**：
                           warn；若整封没有任何可核对指针 → 判红
    M5 只表态不动东西      改动类动词 ≥2 且 0 锚点（commit/路径/宏/URL/文件:行）→ 判红；
                           有实测数字（弱锚点）时降 warn
    M6 无逐条对应          需要 `--thread`：reviewer 有 ≥2 条待答项（`*`/`1.`/问句），
                           回信既无编号也无引用 → warn（「不给具体回答」）
    M7 过程承诺/表态句      `understood`/`i'll keep it brief`/`from now on`/`thanks for
                           your patience` 一族：1 → warn，≥2 → 判红
                           （「validating its user」的典型形态：只承诺改进流程，不谈代码）
    M8 本地树/机器日志     引用 `commit <sha>`（本地提交 reviewer 无法复核）或贴带时间戳的
                           原始日志行 → 判红（Thinh 2026-12-18：I can't review commits in
                           your local tree / Responding to review with agent output wastes
                           reviewers' time）

判据来源全部可核：Marco Giunta 2026-12-10 17:57 UTC+8 那封（INBOX seq 12364 的引用块，
解码后的 `> ` 段就是逐字原文）。

为什么 M6/M4/M5 里有一半是「人工清单」：
    「有没有具体回答他的问题」不可机器判定。`--checklist` 把 reviewer 的待答项抽成表，
    人填完才算过；机器只判「连一条对应项都没有」这种硬形态。

用法：
    scripts/mail-style-audit.py <reply.txt|dir/> [...]                  # 单封/整目录
    scripts/mail-style-audit.py --thread <reviewer.eml> <reply.txt>     # 开 M1/M6
    scripts/mail-style-audit.py --thread <reviewer.eml> --checklist     # 人工清单（不判分）
    scripts/mail-style-audit.py --selftest                              # 变异对照自测

`--thread` 收 reviewer 的原信（RFC 822 原文、lore 的 t.mbox 单封、或只剩 `> ` 引用块的片段）；
它自己的 `> ` 行是他在引用我们的补丁，不算他的措辞，会被剥掉。

退出码：0 = 绿；1 = 有判红项；2 = 仅 warn（含环境降级，如未给 --thread 而 M1/M6 跳过）。
本脚本只读文件，不发信、不改草稿。
"""
import argparse
import importlib.util
import json
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))


def _load_msg_style():
    """Import the sibling gate `msg-style-check.py` (hyphen in the name ⇒ importlib).

    Reused for two things only: `reply_parts()` (the one definition of "作者正文") and
    `reply_findings()` (the R7-R10 base layer).  Re-implementing either here would give
    two readings of the same mail that drift apart.
    """
    spec = importlib.util.spec_from_file_location(
        "msg_style_check", os.path.join(HERE, "msg-style-check.py"))
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


MSG = _load_msg_style()

# ---------------------------------------------------------------- 判据（阈值集中在这里）
# M1：5 词连续片段 = 逐字复述；4 词片段只在 ≥2 处不重复时才算（单处常是技术术语撞车，
# 例如 `GENMASK 9 0 of`，2026-12-10 实测 r73 三封各命中 ≤1 条）。
PARROT_N_RED = 5
PARROT_N_WARN = 4
PARROT_WARN_MIN = 2
# M2：判红族 = 「你说的对」式附和；warn 族 = 让步语（人类也常用，单次不该判红）。
AFFIRM_RED_RE = re.compile(
    r"(?i)\byou(?:'re|\s+are)\s+(?:absolutely\s+|quite\s+|completely\s+|totally\s+)?"
    r"(?:right|correct)\b"
    r"|\byou(?:'re|\s+are)\s+not\s+wrong\b"
    r"|\b(?:my|our)\s+mistake\b|\bi\s+was\s+wrong\b")
AFFIRM_WARN_RE = re.compile(
    r"(?i)\b(?:fair|good|valid|excellent)\s+point\b|\bgood\s+catch\b"
    r"|\bmakes\s+sense\b|\bi\s+agree\b|\bwell\s+spotted\b|\bnice\s+catch\b")
# 单次即判红：这一族（`you are right` / `you are correct`）在评审往复里零信息 ——
# 它说的是「我承认你说得对」而不是「我改了什么」，删掉不损失任何内容，留着就是把
# reviewer 当认同对象。Marco 的原话是 "multiple times"，但单次也是同一个机制，
# 而我们实测在 3 封里出了 2 次；对这类零成本可删的句式，宁严不宽。
AFFIRM_RED_PER_MAIL = 1
AFFIRM_RED_PER_THREAD = 2    # 同一线程（一批文件）合计 ≥2 次判红

# M3：感谢/道歉计数。
THANKS_RE = re.compile(
    r"(?i)\bthanks?\b|\bthank\s+you\b|\bapolog(?:y|ies|ise|ize)\b|\bsorry\b"
    r"|\bmuch\s+appreciated\b")
THANKS_WARN = 2
THANKS_RED = 3

# M4：全称自我认证（Marco 逐字引用的那句就在我们的披露模板里）。
SELF_CERT_RE = re.compile(
    r"(?i)reviewed\s+every\s+line|checked\s+every\s+claim|checked\s+each\s+claim"
    r"|verified\s+every(?:thing)?|(?:double|triple)[- ]checked|read\s+every\s+line"
    r"|went\s+through\s+every\s+line|i\s+checked\s+everything")

# M5：改动类动词 vs 锚点。
CLAIM_RE = re.compile(
    r"(?i)\bfixed\b|\bdropped\b|\bremoved\b|\bdeleted\b|\bconfirmed\b|\brewrote\b"
    r"|\breworked\b|\breplaced\b|\bswitched\s+to\b|\bchanged\b|\bnow\s+uses\b"
    r"|\badd(?:ed|s)\b|\bdone\s+in\b|\bapplied\b|\bsimplified\b")
CLAIM_RED_MIN = 2
# 强锚点：可以在树里/邮件存档里核到的东西。
ANCHOR_STRONG_RE = re.compile(
    r"https?://"
    r"|<[^<>@\s]+@[^<>\s]+>"                                  # Message-ID
    r"|\b(?=[0-9a-f]*[a-f])[0-9a-f]{7,40}\b"                  # commit sha（至少一个十六进制字母）
    r"|\b[\w./-]+\.(?:c|h|yaml|dts|dtsi|py|sh|rst|txt)\b"     # 源文件/脚本名
    r"|\b[\w./-]+\.\w+:\d+\b"                                 # file.c:123
    r"|\b[A-Z][A-Z0-9_]{4,}\b"                                # 宏 REG_MASK 之类
    r"|\bPATCH\s+\d+/\d+\b")
# 弱锚点：实测数字（有量纲才算，纯序号不算）。
ANCHOR_WEAK_RE = re.compile(
    r"(?i)\b\d+(?:\.\d+)?\s*(?:ms|us|µs|ns|s|%|lines?|chars?|bytes?|k?hz|bits?|db|mv|ma|"
    r"words?|percentile|p\d\d|tries|retries)\b|\bbit\s+\d+\b")

# M6：待答项形态。
ITEM_RE = re.compile(r"^\s*(?:[*+-]|\d+[.)])\s+\S")
# 清单里要滤掉的两类：落款行（"Best regards," + 名字）与引用归属行（"… 寫道：" / "… wrote:"）。
SIGNOFF_LINE_RE = re.compile(
    r"(?i)^\s*(?:best\s+|kind\s+)?regards\b|^\s*(?:cheers|thanks|thank\s+you|sincerely)\b")
ATTRIB_RE = re.compile(r"(?i)(?:wrote|writes|寫道|写道)\s*[:：]\s*$")

# M7：过程承诺/表态（对代码零信息）。
PROCESS_RE = re.compile(
    r"(?i)^\s*(?:understood|noted|acknowledged|will\s+do|point\s+taken|note\s+taken)\b"
    r"|\bi(?:'ll|\s+will)\s+(?:be\s+|keep\s+|make\s+|check\s+|do\s+|try\s+|stick\s+|"
    r"double|review|wait)"
    r"|\bfrom\s+now\s+on\b|\bgoing\s+forward\b|\blesson\s+learned\b"
    r"|thanks?\s+(?:again\s+)?for\s+your\s+(?:patience|engagement|understanding|time)"
    r"|\bi\s+appreciate\b|\bkeep\s+it\s+brief\b|\bi'?ll\s+keep\s+this\s+short\b")
PROCESS_RED = 2

# M8：本地树 commit / 原始机器日志行（Thinh 2026-12-18）。
# 判红：本地 commit hash 不是 reviewer 树里的东西；带时间戳的 dump 是 agent 输出形态。
LOCAL_COMMIT_RE = re.compile(r"(?i)\bcommits?\b[^\n]{0,40}\b[0-9a-f]{7,40}\b")
RAW_LOG_LINE_RE = re.compile(
    r"\b\d{1,2}:\d{2}:\d{2}\b.*(?:=|\bout\s+(?:low|high)\b)"
    r"|\bgpio\d+\b.*\b(?:out|in)\s+(?:low|high)\b")

WORD_RE = re.compile(r"[a-z0-9][a-z0-9'_.-]*")


# ---------------------------------------------------------------- 文本抽取
def norm(text):
    return text.replace("\r\n", "\n").replace("\r", "\n")


def read_text(path):
    with open(path, encoding="utf-8", errors="replace") as fh:
        return norm(fh.read())


def thread_own_lines(path):
    """Reviewer 的措辞：丢掉信头、`> ` 引用（那是他在引我们的补丁）、签名。"""
    text = read_text(path)
    lines = text.splitlines()
    # 信头段：第一个空行之前全丢（.eml / raw-*.txt / mbox 单封都是这个形状）
    head = [ln for ln in lines[:40] if ln.strip()]
    looks_like_mail = bool(head) and bool(re.match(r"^[A-Za-z][A-Za-z-]*:\s", head[0]))
    if looks_like_mail:
        for i, ln in enumerate(lines):
            if not ln.strip():
                lines = lines[i + 1:]
                break
    out = []
    for ln in lines:
        s = ln.strip()
        if s == "-- ":            # 签名分隔
            break
        if ln.startswith(">"):    # 他引我们的补丁/回信
            continue
        out.append(ln)
    return out


def reply_non_quote_lines(path):
    """含披露段的全量自有行（M3/M4/M7 要看披露段——那句自我认证就在里面）。"""
    text = read_text(path)
    lines = text.splitlines()
    for i, ln in enumerate(lines):
        if not ln.strip():
            lines = lines[i + 1:]
            break
    return [ln for ln in lines if ln.strip() and not ln.startswith(">")]


def shingle_spans(reply_tokens, thread_tokens, n):
    """Maximal runs of reply tokens that also occur verbatim in the reviewer's text.

    返回 [(start, length)]，按长度降序。逐 n-gram 报会把一句话拆成十几个 5 词窗口
    （2026-12-10 实测一封一句话回信出 16 条），所以这里把相邻命中的窗口合并成一个跨度，
    报的是「复述了多长的一段」，不是「命中几个窗口」。
    """
    if len(reply_tokens) < n or len(thread_tokens) < n:
        return []
    want = {tuple(thread_tokens[i:i + n]) for i in range(len(thread_tokens) - n + 1)}
    hits = [i for i in range(len(reply_tokens) - n + 1)
            if tuple(reply_tokens[i:i + n]) in want]
    hit_set, spans = set(hits), []
    for i in hits:
        if i - 1 in hit_set:
            continue                      # 不是跨度起点
        j = i
        while j + 1 in hit_set:
            j += 1
        spans.append((i, (j + n) - i))
    return sorted(spans, key=lambda x: -x[1])


def tokens(text):
    return WORD_RE.findall(text.lower())


def flatten(lines):
    return re.sub(r"\s+", " ", " ".join(lines))


# ---------------------------------------------------------------- 单封规则
def audit_reply(path, thread_path=None):
    """Return dict: metrics + findings[(level, rule, msg)]."""
    own = MSG.reply_parts(path)[2]
    raw_own = reply_non_quote_lines(path)
    spoken = flatten(own)                 # 交给 M1/M2/M3/M5/M6/M7
    findings = []
    m = {}

    strong = ANCHOR_STRONG_RE.findall(flatten(raw_own))
    weak = ANCHOR_WEAK_RE.findall(flatten(raw_own))
    m["own_lines"] = len(own)
    m["anchors_strong"] = len(strong)
    m["anchors_weak"] = len(weak)

    # ---- M1 复述对方原词
    if thread_path:
        r_tok, t_tok = tokens(spoken), tokens(flatten(thread_own_lines(thread_path)))
        spans5 = shingle_spans(r_tok, t_tok, PARROT_N_RED)
        spans4 = shingle_spans(r_tok, t_tok, PARROT_N_WARN)
        m["parrot_spans"] = [" ".join(r_tok[i:i + ln]) for i, ln in spans5[:3]]
        m["parrot_max"] = max([x[1] for x in spans5] + [0])
        for i, ln in spans5[:3]:
            findings.append(("RED", "M1", "逐字复述 reviewer 原话 %d 词 %r"
                             % (ln, " ".join(r_tok[i:i + ln]))))
        if len(spans5) > 3:
            findings.append(("RED", "M1", "另有 %d 段 ≥%d 词复述（只报最长三段）"
                             % (len(spans5) - 3, PARROT_N_RED)))
        elif not spans5 and len(spans4) >= PARROT_WARN_MIN:
            findings.append(("WARN", "M1", "%d 段 4 词片段与 reviewer 原信重合（可能是术语撞车，人工看）: %s"
                             % (len(spans4), "; ".join(" ".join(r_tok[i:i + ln])
                                                       for i, ln in spans4[:3]))))
    else:
        m["parrot_spans"], m["parrot_max"] = [], 0
        findings.append(("SKIP", "M1", "未给 --thread，无法比对 reviewer 措辞"))

    # ---- M2 附和辞
    red_hits = [x if isinstance(x, str) else " ".join(x)
                for x in AFFIRM_RED_RE.findall(spoken)]
    warn_hits = [x if isinstance(x, str) else " ".join(x)
                 for x in AFFIRM_WARN_RE.findall(spoken)]
    m["affirm_red"], m["affirm_warn"] = red_hits, warn_hits
    if len(red_hits) >= AFFIRM_RED_PER_MAIL:
        findings.append(("RED", "M2", "附和辞 %d 处（%s）——它说的是「我承认你说得对」，"
                         "不是「我改了什么」，删掉不损失信息" % (len(red_hits), ", ".join(red_hits))))
    elif red_hits:
        findings.append(("WARN", "M2", "附和辞 %r（单次可接受，别叠加）" % red_hits[0]))
    if len(warn_hits) >= 2:
        findings.append(("WARN", "M2", "让步语 %d 处（%s）" % (len(warn_hits), ", ".join(warn_hits))))

    # ---- M3 感谢/客套堆叠
    th_hits = [x if isinstance(x, str) else " ".join(x) for x in THANKS_RE.findall(spoken)]
    m["thanks"] = th_hits
    if len(th_hits) >= THANKS_RED:
        findings.append(("RED", "M3", "感谢/客套 %d 处（%s）——一封里说一次足够"
                         % (len(th_hits), ", ".join(th_hits))))
    elif len(th_hits) >= THANKS_WARN:
        findings.append(("WARN", "M3", "感谢/客套 %d 处" % len(th_hits)))

    # ---- M4 自我认证无背书
    cert = SELF_CERT_RE.findall(flatten(raw_own))
    m["self_cert"] = cert
    if cert:
        if not strong:
            findings.append(("RED", "M4",
                             "自我认证「%s」且整封无一处可核对指针（无 commit/路径/宏/URL）"
                             % cert[0]))
        else:
            findings.append(("WARN", "M4",
                             "全称保证「%s」——改成「查了什么」（文件名/寄存器/命令），保证本身无人能核"
                             % cert[0]))

    # ---- M5 只表态不动东西
    claims = [x if isinstance(x, str) else " ".join(x) for x in CLAIM_RE.findall(spoken)]
    m["claims"] = claims
    if len(claims) >= CLAIM_RED_MIN and not strong:
        lvl = "WARN" if weak else "RED"
        findings.append((lvl, "M5",
                         "改动断言 %d 处（%s）但 0 个可核对指针%s"
                         % (len(claims), ", ".join(claims[:6]),
                            "（只有数字，没有指向哪一行代码）" if weak else "")))

    # ---- M6 无逐条对应
    if thread_path:
        th = thread_own_lines(thread_path)
        items = [ln for ln in th if ITEM_RE.match(ln.strip())]
        questions = [ln for ln in th if ln.strip().endswith("?")]
        mapped = len([ln for ln in own if ITEM_RE.match(ln.strip())])
        quoted = len([ln for ln in read_text(path).splitlines() if ln.startswith(">")])
        m["thread_items"], m["thread_questions"] = len(items), len(questions)
        m["reply_items"], m["reply_quotes"] = mapped, quoted
        pending = max(len(items), len(questions))
        if pending >= 2 and mapped == 0 and quoted == 0:
            findings.append(("WARN", "M6",
                             "reviewer 有 %d 条待答项（%d 条列表 + %d 个问句），回信 0 条编号、"
                             "0 行引用 ⇒ 无逐条对应" % (pending, len(items), len(questions))))
    else:
        findings.append(("SKIP", "M6", "未给 --thread，无法抽 reviewer 待答项"))

    # ---- M7 过程承诺/表态
    proc = [x if isinstance(x, str) else " ".join(x) for x in PROCESS_RE.findall(spoken)]
    proc = [p.strip() for p in proc if p.strip()]
    m["process"] = proc
    if len(proc) >= PROCESS_RED:
        findings.append(("RED", "M7", "过程表态/承诺 %d 处（%s）——对代码零信息"
                         % (len(proc), ", ".join(proc))))
    elif proc:
        findings.append(("WARN", "M7", "过程表态 %r" % proc[0]))

    # ---- M8 本地树 commit / 机器日志 dump
    local_commits, log_lines = [], []
    for ln in raw_own:
        for mm in LOCAL_COMMIT_RE.finditer(ln):
            local_commits.append(mm.group(0).strip())
        if RAW_LOG_LINE_RE.search(ln):
            log_lines.append(ln.strip()[:100])
    m["local_commits"], m["raw_log_lines"] = local_commits, log_lines
    if local_commits:
        findings.append(("RED", "M8",
                         "引用本地树 commit（%s）——reviewer 看不到你的本地提交；"
                         "改成投到列表的补丁号/MID 或公开 URL"
                         % ", ".join(local_commits[:3])))
    if log_lines:
        findings.append(("RED", "M8",
                         "贴原始机器日志行 %d 条（%s）——回信写结论与 1-2 行证据指针，"
                         "不贴时间戳 dump"
                         % (len(log_lines), log_lines[0])))

    # ---- 基座层：msg-style-check 的 R7-R10（同一封，quiet 版）
    base = MSG.reply_findings(path, quiet=True)
    m["base"] = base

    return {"path": path, "thread": thread_path, "metrics": m, "findings": findings}


def evidence_line(lines, phrase):
    """把命中的片段标回原文行（片段可能跨折行，按首词定位）。"""
    first = phrase.split()[0]
    for i, ln in enumerate(lines, 1):
        if first in ln.lower():
            return "L%d %r" % (i, ln.strip()[:88])
    return "(跨折行)"


# ---------------------------------------------------------------- 批级规则
def batch_findings(results):
    """同一线程多封合计才看得出的形态（Marco 说的 'multiple times' 是跨封的）。"""
    out = []
    red_total = sum(len(r["metrics"]["affirm_red"]) for r in results)
    if len(results) > 1 and red_total >= AFFIRM_RED_PER_THREAD:
        where = ", ".join("%s:%d" % (os.path.basename(r["path"]),
                                     len(r["metrics"]["affirm_red"]))
                          for r in results if r["metrics"]["affirm_red"])
        out.append(("RED", "M2",
                    "同一线程 %d 封里「你说的对」合计 %d 处（%s）⇒ 'multiple times'"
                    % (len(results), red_total, where)))
    proc_total = sum(len(r["metrics"].get("process", [])) for r in results)
    if len(results) > 1 and proc_total >= PROCESS_RED:
        out.append(("WARN", "M7", "同一线程过程表态合计 %d 处" % proc_total))
    return out


# ---------------------------------------------------------------- 人工清单
def checklist(thread_path):
    """把 reviewer 的待答项抽成表：机器判不了「答得对不对」，但能保证不漏项。"""
    lines = thread_own_lines(thread_path)
    items, buf = [], ""

    def flush():
        nonlocal buf
        if buf.strip():
            items.append(re.sub(r"\s+", " ", buf).strip())
        buf = ""

    skip_name = False
    for ln in lines:
        s = ln.strip()
        if not s:
            flush()
            continue
        if SIGNOFF_LINE_RE.match(s) and len(s) <= 40 or ATTRIB_RE.search(s):
            flush()
            skip_name = SIGNOFF_LINE_RE.match(s) is not None
            continue
        if skip_name and len(s.split()) <= 3:
            skip_name = False
            continue
        skip_name = False
        if ITEM_RE.match(s):
            flush()
            buf = s
            continue
        if buf:
            buf += " " + s
        else:
            buf = s
        if s.endswith((":", ".", "?")) and not buf.rstrip().endswith(","):
            flush()
    flush()
    out = ["| # | reviewer 原句（节选） | 我方回答（人填：具体答了什么/在哪条补丁） |",
           "|---|---|---|"]
    for i, it in enumerate(items, 1):
        out.append("| %d | %s | |" % (i, it[:110].replace("|", "/")))
    if not items:
        out.append("| - | (未抽到待答项) | |")
    return "\n".join(out)


# ---------------------------------------------------------------- 输出/驱动
def print_result(r, verbose=True, hide_skip=False):
    m = r["metrics"]
    print("== %s" % r["path"])
    if verbose:
        print("   自有正文 %d 行 / 锚点 强%d 弱%d / 附和辞 %d / 感谢 %d / 过程表态 %d"
              % (m["own_lines"], m["anchors_strong"], m["anchors_weak"],
                 len(m["affirm_red"]), len(m["thanks"]), len(m.get("process", []))))
    if not r["findings"]:
        print("   OK")
    for lvl, rule, msg in r["findings"]:
        if hide_skip and lvl == "SKIP":
            continue
        print("   %s %s: %s" % (lvl, rule, msg))


def rc_of(results, batch):
    levels = [f[0] for r in results for f in r["findings"]] + [f[0] for f in batch]
    if "RED" in levels:
        return 1
    # SKIP 也算「没判全」⇒ 落在 2（与环境错误同义的保守侧），但要与纯 warn 区分标注
    if "WARN" in levels:
        return 2
    if "SKIP" in levels:
        return 2
    return 0


def collect(paths):
    files = []
    for p in paths:
        if os.path.isdir(p):
            files += [os.path.join(p, n) for n in sorted(os.listdir(p))
                      if n.endswith((".txt", ".md", ".eml"))]
        elif os.path.isfile(p):
            files.append(p)
    return files


def run(args):
    files = collect(args.files)
    if not files:
        print("no reply files found", file=sys.stderr)
        return 2
    results = [audit_reply(f, args.thread) for f in files]
    batch = batch_findings(results)
    if args.json:
        print(json.dumps({"results": results, "batch": batch}, ensure_ascii=False, indent=1))
        return rc_of(results, batch)
    for r in results:
        print_result(r, hide_skip=len(results) > 1)
    if len(results) > 1 and not args.thread:
        print("== note: M1/M6 需要 --thread，逐封跑才判（批跑这里只做跨封合计）")
    if batch and len(results) > 1:
        print("== batch (%d files)" % len(results))
        for lvl, rule, msg in batch:
            print("   %s %s: %s" % (lvl, rule, msg))
    codes = sorted({f[1] for r in results for f in r["findings"] if f[0] in ("RED", "WARN")}
                   | {f[1] for f in batch if f[0] in ("RED", "WARN")})
    rc = rc_of(results, batch)
    print("VERDICT: %s%s" % ({0: "GREEN", 1: "RED", 2: "WARN"}[rc],
                             (" (%s)" % ",".join(codes)) if codes else ""))
    return rc


# ---------------------------------------------------------------- selftest
# 语料：reviewer 原信（Marco 2026-12-10 那封的实质段）+ 一份人类式回信 + 逐条变异。
# 判据：每加一条病 → 必须变红且命中对应规则号；把该规则关掉 → 必须不再变红
#      （规则被删/被改坏一定被抓到，这叫变异对照）。
REVIEWER_MAIL = """From: Marco Giunta <marco_giunta@outlook.it>
Subject: Re: [PATCH v3 2/2] ASoC: codecs: aw88461: driver
Date: Thu, 10 Dec 2026 17:57:56 +0100

Hi Qianhui, good to know we agree. A few remarks.

1. You mentioned using devm_regulator_get_enable_optional() for dvdd.
Use devm_regulator_get_enable() instead, as aw88261 does. DVDD is always
present on this chip; the optional variant is for boards where it may be
absent.

2. If you make reset-gpios optional in the binding, switch to
devm_gpiod_get_optional() for amp->reset for consistency, similarly to
aw88399. Then you can e.g. skip the reset toggle and its sleep delays when
the reset GPIO is absent, as aw88399 does.

3. Finally, another comment about AI usage. I'm not an anti-AI person.

> quoted line of our patch, not the reviewer's own wording
> AW88461_I2SEN is defined as BIT(3)

Best regards,
Marco
"""

# 人类的回信：编号对答、给指针、无附和、无承诺、无感谢。
GOOD_REPLY = """To: Marco Giunta <marco_giunta@outlook.it>
Subject: Re: [PATCH v3 2/2] ASoC: codecs: aw88461: driver
In-Reply-To: <x@y>

1. Done in 0011: probe uses devm_regulator_get_enable() and the disable
path keeps the same unwind order as aw88261.c:412.
2. Done in 0012: amp->reset comes from devm_gpiod_get_optional(); the
toggle and both sleeps are under `if (amp->reset)`. dt_binding_check rc=0.
3. The whitelist is deleted in 0007. It came from a review suggestion and
one ACF image, not from the datasheet; regmap max_register=0x7f already
stops out-of-range writes.
"""

MUTATIONS = [
    # (description, mutated reply, expected rule id, level)
    ("M2 塞一句 you're right",
     GOOD_REPLY + "\nYou are right, that is a good catch.\n", "M2", "RED"),
    ("M2 连说两次 you're right",
     GOOD_REPLY + "\nYou are right about dvdd.  You are right about reset.\n", "M2", "RED"),
    ("M1 复述 reviewer 原句",
     GOOD_REPLY + "\nDVDD is always present on this chip; the optional variant is for\n"
                  "boards where it may be absent.\n", "M1", "RED"),
    ("M3 感谢三遍",
     GOOD_REPLY + "\nThanks for the review.  Thank you for the datasheet pointers.\n"
                  "Sorry for the noise.\n", "M3", "RED"),
    ("M4 自我认证且无指针",
     "To: Marco Giunta <marco_giunta@outlook.it>\nSubject: Re: x\n\n"
     "You are right on both counts and I reviewed every line and checked every claim.\n"
     "I fixed both and dropped the whitelist.\n", "M4", "RED"),
    ("M5 只表态不动东西",
     "To: Marco Giunta <marco_giunta@outlook.it>\nSubject: Re: x\n\n"
     "Both items are fixed and the whitelist is removed.\n", "M5", "RED"),
    ("M7 过程承诺两句",
     GOOD_REPLY + "\nUnderstood.  I'll keep it brief from now on.\n", "M7", "RED"),
    ("M8 引用本地树 commit",
     GOOD_REPLY + "\nThe new driver is in commit 4eeda2fc9.\n", "M8", "RED"),
    ("M8 贴机器日志时间戳",
     GOOD_REPLY + "\n18:06:28 gpio29 out high, udc configured, high-speed.\n", "M8", "RED"),
]


def selftest():
    import tempfile
    ok = True
    with tempfile.TemporaryDirectory() as td:
        th = os.path.join(td, "thread.eml")
        with open(th, "w", encoding="utf-8") as fh:
            fh.write(REVIEWER_MAIL)
        good = os.path.join(td, "good.txt")
        with open(good, "w", encoding="utf-8") as fh:
            fh.write(GOOD_REPLY)

        def rc_of_text(text, name="case.txt", thread=th):
            p = os.path.join(td, name)
            with open(p, "w", encoding="utf-8") as fh:
                fh.write(text)
            r = audit_reply(p, thread)
            return r, rc_of([r], [])

        # 1) 基准：人类式回信必须是绿（不假红）
        r, rc = rc_of_text(GOOD_REPLY, "good2.txt")
        rules = {f[1] for f in r["findings"] if f[0] in ("RED", "WARN")}
        status = "ok" if rc == 0 else "FAIL"
        if rc != 0:
            ok = False
        print("selftest: %-28s expect=0 got=%d %s [%s]"
              % ("基线人类式回信判绿", rc, sorted(rules) or "", status))

        # 2) 逐条变异：必须判红且命中指定规则
        for desc, text, rule, lvl in MUTATIONS:
            r, rc = rc_of_text(text)
            hit = [f for f in r["findings"] if f[1] == rule and f[0] == lvl]
            status = "ok" if (rc == 1 and hit) else "FAIL"
            if not (rc == 1 and hit):
                ok = False
            print("selftest: %-28s expect=1/%s got=%d %s [%s]"
                  % (desc, rule, rc, sorted({f[1] for f in r["findings"] if f[0] == "RED"}), status))

        # 3) 变异对照：把规则关掉，同一个红件必须不再被它抓住（证明规则是承重的）
        for desc, text, rule, _lvl in MUTATIONS:
            saved = {k: globals()[k] for k in
                     ("AFFIRM_RED_RE", "PARROT_N_RED", "THANKS_RED", "SELF_CERT_RE",
                      "CLAIM_RE", "PROCESS_RED", "LOCAL_COMMIT_RE", "RAW_LOG_LINE_RE")}
            disable = {
                "M1": {"PARROT_N_RED": 99},
                "M2": {"AFFIRM_RED_RE": re.compile(r"(?!)")},
                "M3": {"THANKS_RED": 99},
                "M4": {"SELF_CERT_RE": re.compile(r"(?!)")},
                "M5": {"CLAIM_RE": re.compile(r"(?!)")},
                "M7": {"PROCESS_RED": 99},
                "M8": {"LOCAL_COMMIT_RE": re.compile(r"[^\s\S]"),
                       "RAW_LOG_LINE_RE": re.compile(r"[^\s\S]")},
            }[rule]
            for k, v in disable.items():
                if k in saved:
                    globals()[k] = v
            r, rc = rc_of_text(text, "mut.txt")
            still = [f for f in r["findings"] if f[1] == rule and f[0] == "RED"]
            for k, v in saved.items():
                globals()[k] = v
            status = "ok" if not still else "FAIL"
            if still:
                ok = False
            print("selftest: %-28s expect=not-caught got=%s [%s]"
                  % ("变异对照 关掉 %s" % rule, "caught" if still else "not-caught", status))

        # 4) 未给 --thread 时必须显式 SKIP（不假绿）
        r = audit_reply(good, None)
        skips = [f for f in r["findings"] if f[0] == "SKIP"]
        status = "ok" if skips else "FAIL"
        if not skips:
            ok = False
        print("selftest: %-28s expect=skip got=%d [%s]"
              % ("无 --thread 显式跳过", len(skips), status))

    print("selftest:", "PASS" if ok else "FAIL")
    return 0 if ok else 1


def main(argv):
    ap = argparse.ArgumentParser(description="回信「像不像人写的」审计")
    ap.add_argument("files", nargs="*", help="回信草稿/已发正文（.txt/.md/.eml）或目录")
    ap.add_argument("--thread", help="reviewer 原信（开 M1 逐字复述 / M6 逐条对应）")
    ap.add_argument("--checklist", action="store_true", help="只输出人工清单（不判分）")
    ap.add_argument("--json", action="store_true")
    ap.add_argument("--selftest", "--self-test", action="store_true", dest="selftest")
    a = ap.parse_args(argv[1:])
    if a.selftest:
        return selftest()
    if a.checklist:
        if not a.thread:
            ap.error("--checklist 需要 --thread <reviewer 原信>")
        print(checklist(a.thread))
        return 0
    if not a.files:
        print(__doc__)
        return 2
    return run(a)


if __name__ == "__main__":
    sys.exit(main(sys.argv))
