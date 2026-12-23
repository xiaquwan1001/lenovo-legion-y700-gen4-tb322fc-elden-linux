#!/usr/bin/env python3
# msg-style-check.py — 内核补丁 commit message 风格门（2026-12-03，判据 = Konrad Dybcio 原话，
# 规则书 = .pi/skills/upstream-kernel-style/SKILL.md）。
#
# 用法:
#   scripts/msg-style-check.py <file.patch> [file2.patch ...]
#   scripts/msg-style-check.py <series-dir>/     # 目录下所有 *.patch（含 0000-cover-letter）
#   scripts/msg-style-check.py --selftest
#
# 退出码: 0 = 绿; 1 = 有判红项; 2 = 仅判 warn（无红）。环境错误（无文件等）也用 2。
#
# 只读每个补丁 `---` 分隔行（单独成行）之前的 commit message；不改动任何补丁文件。
# 产品/平台名只在补丁（或整系列）改的路径属于 drivers/** 且不含 bindings/Documentation 时判红；
# board DTS / binding 里出现板名是合理的。
import os
import re
import sys

# 可改名单：产品/平台/机型/SoC 代号（大小写不敏感，按词边界匹配）。
PRODUCT_NAMES = [
    "Redmi", "Xiaomi", "Redmi K90", "annibale", "RPi", "Raspberry Pi",
    "Lenovo", "Y700", "TB322FC", "elden", "OnePlus", "OnePlus Pad",
    "CMF", "Nothing Phone",
]

# 判红空话/AI 腔词（按词边界、大小写不敏感）。
RED_PHRASES = [
    r"aims?\s+to", r"it\s+is\s+worth\s+noting", r"comprehensive", r"robust",
    r"seamless(ly)?", r"we\s+are\s+excited", r"leverage", r"delve",
    r"[Ii]n\s+order\s+to", r"[Nn]ote\s+that", r"[Tt]his\s+(patch|commit)\s+(adds|implements|introduces)",
    r"utilize", r"enhance(ment)?\s+of", r"various", r"cutting[- ]edge", r"state[- ]of[- ]the[- ]art",
]

# 判 warn：无数字形容词断言（连续出现才有意义，由调用处聚合计数）。
WARN_ADJ = [
    r"significant(ly)?", r"greatly", r"improve[sd]?", r"optimi[sz]e[sd]?",
    r"\bbetter\b", r"moderni[sz]e", r"clean\s+up", r"streamline",
]

# r58 新增 warn 级规则（reports/konrad-style-feedback-r55-20261208.md §3；R1/R3/R5）。
# 一律 warn：不进 BLOCK 判定；rc 语义不变（0 绿 / 1 红 / 2 仅 warn）。
# R1 阈值：.dts/.dtsi 连续块注释 ≥4 行、.c ≥5 行；≥7 行标 HIGH。
R1_THRESHOLDS = {".dts": 4, ".dtsi": 4, ".c": 5}
R1_HIGH = 7
# R1 例外：注释里含数字寄存器/偏移引用则不判。
R1_EXEMPT_RE = re.compile(r"0x[0-9a-fA-F]+|\bbit\s+\d+\b|\bREG_", re.I)
# R3 测试叙述句（失败才值得写）。
R3_RE = re.compile(
    r"(dt_binding_check|checkpatch|dtbs_check|build(ing)? (the )?kernel)\b"
    r".{0,40}(\bpass(es|ed)?\b|\bis clean\b|\bcleanly\b)", re.I)
# R5 「无影响」安抚句。
R5_RE = re.compile(
    r"unaffected|no (functional )?change(s)? for|unchanged for", re.I)

# r61 新增 warn 级规则（同规则书 §3；R2/R4/R6）。同样只 warn：不进 BLOCK 判定。
# R2 注释-commit 复述：commit message 词袋对新增注释词袋的覆盖率 > R2_OVERLAP 判 warn；
#    分母 = 注释侧去 stopword 后的词数（「注释有多少是在复述 message」），
#    注释词数 < R2_MIN_TOKENS 不判（太短的注释覆盖率无意义）。
R2_OVERLAP = 0.6
R2_MIN_TOKENS = 12
R2_MIN_LINES = 2      # 单行注释覆盖率无意义（r61 噪声统计：29 条命中里 9 条是 <=10 词单行）
R2_STOPWORDS = frozenset(
    "a an and are as at be because been before but by can could did do does "
    "for from had has have he her his if in into is it its may must no not of "
    "on only or our shall she should so than that the their them then there "
    "these they this those to up was we were what when which while who why "
    "will with would you your via per also all any each more most some such"
    .split())
# R4 跨文件实现复述：binding/DT 补丁正文里的 drivers/ 侧符号（文件名 .c/.h、drivers/ 路径、
#    foo() 形式的函数名）。只在该补丁不往 drivers/** 落代码时判（写驱动的补丁说自己的文件正常）。
R4_SYM_RE = re.compile(
    r"\b[\w./-]+\.(?:c|h)\b|\bdrivers/[\w./-]+|\b[a-z_][a-z0-9_]{3,}\(\)")
# R6 重复注释块：归一化后长度 ≥ R6_MIN_LEN、出现 ≥2 次判 warn（不判 `{ }` 之类短注释）。
R6_MIN_REPEAT = 2
R6_MIN_LEN = 40       # 20 时误报：27 字符小节标签 / 81 字符 SPDX 头（r61 噪声统计）

# r62 新增 warn 级规则（reports/konrad-lkml-style-r61-20261208.md §3；R7/R8/R9/R10）。
# 只对**回复邮件**生效（`--reply` 模式）：commit message 与 reply 是两种文体。
# 阈值全部来自 10,000 封 LKML（2026-12-04 04:55 .. 2026-12-08 03:33 UTC）人类消息分布：
#   own-lines p50=7 / p75=12 / p90=22；greeting 开场 15%；meta 套话 4.6%；top-post 1.7%。
REPLY_OWN_LINES_WARN = 12
REPLY_OWN_LINES_HIGH = 22
R8_GREET_RE = re.compile(
    r"(?i)^\s*(hi|hello|hey|dear|greetings|good (morning|afternoon|evening))\b")
# r63（reports/mail-style-audit-20261208.md §3）：R9 的两处实测漏判 --
#   ① 回信是 75 列硬折行，`feel free` 被折成 `feel\nfree`，逐行匹配漏掉 ⇒ 匹配前先归一空白；
#   ② 我们真实写过的纯客套句（"Sorry for the late reply"、"Sorry about that"、
#      "thanks for reading it"）不在词表里 ⇒ 补进 R9，并新增 R9b 整行客套判据。
# 全部改成非捕获组：`findall` 现在返回命中串本身（原来返回元组，报到报文里只剩第一组）。
R9_META_RE = re.compile(
    r"(?i)(?:hope (?:this|that|it) (?:helps|is)|let me know|feel free|"
    r"happy to (?:help|answer|clarify|do)|would you prefer|any (?:thoughts|feedback)|"
    r"please (?:let me know|advise|confirm)|don'?t hesitate|just a (?:quick|gentle) (?:note|ping)|"
    r"sorry for the (?:late reply|late response|delay|noise|churn)|sorry about that|"
    r"apologies for the (?:late reply|late response|delay|noise|churn)|"
    r"thanks for (?:reading|reviewing|looking at (?:it|this))|"
    r"if you (?:want|prefer)|would you like|tell me how)")
R9_META_LIMIT = 1     # 行内命中 >1 处才 warn（单词级巧合不判）
# R9b：整行只有客套话（"Thanks for the review." / "Sorry about that."）-- 单条也判。
# 这是 Konrad 点名的那类填充句；原来被 R9_META_LIMIT=1 放过。
R9_ACK_RE = re.compile(
    r"(?i)^\s*(?:thanks|thank you|cheers|much appreciated|sorry|apologies)\b"
    r"[^.>\n]{0,40}[.!]?\s*$")
# 回信尾部：git 签名分隔 + 我们强制的 AI 披露块 + "Regards, / Qianhui" 落款。
# 这一段是政策/工具生成的样板，不是作者正文；原来只认 `-- `（两短横），我方一律写 `---`，
# 于是每封回信被多算 4-5 行，把 10 行的回信顶过 R7=12 的界。
REPLY_SIGNOFF_RE = re.compile(r"(?i)^(?:regards|best regards|thanks|thank you|cheers|sincerely)\b[,.!]?$")
REPLY_NAME_RE = re.compile(r"^[A-Z][\w'.-]+(?: [A-Z][\w'.-]+)?$")
# 强制披露段（≤5 行）也不计入作者正文：它是工具/政策样板，每封固定出现，
# 不区分长短就会把一封 10 行回信顶过 R7=12。
REPLY_DISCLOSURE_RE = re.compile(
    r"(?i)(ai[- ]assist|prepared with (?:the help of )?(?:an )?(?:ai|llm)|"
    r"llm coding assistant|ai assistance|help of an llm)")
REPLY_DISCLOSURE_MAX_LINES = 5

SUBJECT_MAX = 75
BODY_MAX_LINES = 20
# cover letter 与单补丁 message 是两类东西，不能共用一套行数预算（2026-12-08 裁定，
# 依据 = reports/mail-style-audit-20261208.md §3.4 U2 + LKML 10,000 封同类分位：
#   人类 cover 中位 31 / p75 53 / p86 78；人类单补丁 中位 13 / p86 30。
# 旧值 30 = 单补丁 p86 被套到 cover 上 ⇒ 把「在人类常态内」的 cover 判红（漏掉真越界的反面：过度严）。
# 现：cover 超 53 行 WARN、超 78（人类 p86）RED；单补丁仍走 BODY_MAX_LINES。
COVER_MAX_LINES = 78      # 人类 cover p86
COVER_WARN_LINES = 53     # 人类 cover p75
LINE_MAX = 75
MAX_PARAS = 3

HEADING4_RE = re.compile(r"^####\s")
TABLE_RE = re.compile(r"^\s*\|.+\|\s*$")
EMOJI_RE = re.compile(
    "[\U0001F300-\U0001FAFF\U00002700-\U000027BF\U0001F600-\U0001F64F\U00002600-\U000026FF]"
)


def split_message(text):
    """Return (subject, body_lines) of the commit message (before the '---' cut line)."""
    lines = text.splitlines()
    subject = ""
    start = 0
    for i, ln in enumerate(lines):
        m = re.match(r"^Subject:\s*(.*)$", ln)
        if m:
            subject = re.sub(r"\[PATCH[^\]]*\]\s*", "", m.group(1)).strip()
            start = i + 1
            break
    body = []
    for ln in lines[start:]:
        if ln == "---":  # git format-patch 分隔行（单独成行）；diff 里的 '--- a/..' 不匹配
            break
        # cover letter 没有 `---` 分隔行（git format-patch 就是这么生成的），短log 与 diffstat
        # 直接跟在正文后面 —— 那是 git 自动生成的内容，不是作者写的散文，不能拿去判「冗长」
        # （2026-12-02 实测：cover 因此把 8 行 shortlog + diffstat 当成正文 ⇒ 假 RED）。
        if re.match(r"^[^ \t].*\(\d+\):$", ln) or ln == "-- ":
            break
        body.append(ln)
    return subject, body, start


def _diff_new_lines(text):
    """Yield (path, lineno_in_patch, added_body) for each '^+' line in the diff."""
    path = None
    for i, ln in enumerate(text.splitlines(), 1):
        m = re.match(r"^\+\+\+ b/(\S+)", ln)
        if m:
            path = m.group(1)
            continue
        if ln.startswith("+") and not ln.startswith("+++"):
            yield path, i, ln[1:]


def check_r1(name, text):
    """R1：按文件聚合 '^+' 新增行里的连续块注释行数（r55 §3 命中 #1/#5）。

    含寄存器/偏移引用（0x… / bit N / REG_）的注释豁免；≥7 行标 HIGH。
    """
    f = []
    in_comment = False          # 跨行的 /* … */ 状态
    run_path, run_start = None, 0
    run_len, run_text = 0, ""

    def flush():
        if not run_len or run_path is None:
            return
        thresh = R1_THRESHOLDS.get(os.path.splitext(run_path)[1])
        if not thresh or run_len < thresh or R1_EXEMPT_RE.search(run_text):
            return
        high = " HIGH（≥%d 行，Konrad r55 #1 量级）" % R1_HIGH \
            if run_len >= R1_HIGH else ""
        f.append(("WARN", "R1 diff 块注释连续 %d 行 ≥ 阈值 %d%s: %s:%d"
                  % (run_len, thresh, high, run_path, run_start)))

    for path, lineno, body in _diff_new_lines(text):
        opens = body.count("/*")
        closes = body.count("*/")
        starts_here = opens > 0 and not in_comment
        is_comment = in_comment or opens > 0
        if is_comment and path == run_path:
            run_len += 1
            run_text += body + "\n"
        elif is_comment:
            flush()
            run_path, run_start, run_len, run_text = path, lineno, 1, body + "\n"
        else:
            flush()
            run_path, run_start, run_len, run_text = None, 0, 0, ""
        prev_in = in_comment
        in_comment = (in_comment or opens > 0) and closes < opens \
            + (1 if prev_in and opens == 0 else 0)
    flush()
    return f


def _strip_comment_marks(text):
    """去掉注释定界符与行首 '*'，供 R2/R6 做纯文本比较。

    行尾注释（`code; /* … */`）只留注释部分 —— R6 比的是注释文本，不是同一行代码。
    """
    m = re.search(r"/\*|//", text)
    if m:
        text = text[m.start():]
    text = re.sub(r"/\*+|\*+/|//", " ", text)
    return re.sub(r"(?m)^\s*\*+(?!/)", " ", text)


def _added_comments(text):
    """Yield (path, lineno, comment_text) for every comment block in '^+' lines.

    `/* … */`（含跨行）与连续的 `//` 行各算一块；diff 上下文行不打断块状态
    （与 check_r1 同口径）。
    """
    path = None
    in_block = False
    buf, start_path, start_line = [], None, 0

    def emit():
        return (start_path, start_line, "\n".join(buf)) if buf and start_path else None

    for i, ln in enumerate(text.splitlines(), 1):
        m = re.match(r"^\+\+\+ b/(\S+)", ln)
        if m:
            path = m.group(1)
            continue
        if not ln.startswith("+") or ln.startswith("+++"):
            continue
        body = ln[1:]
        if in_block:
            buf.append(body)
            if "*/" in body:
                in_block = False
                out = emit()
                buf = []
                if out:
                    yield out
            continue
        opens = body.count("/*")
        if opens and "*/" in body[body.index("/*"):]:   # 单行块注释
            yield path, i, body
            continue
        if opens:
            in_block = True
            buf, start_path, start_line = [body], path, i
            continue
        stripped = body.lstrip()
        if stripped.startswith("//"):
            if not buf:
                buf, start_path, start_line = [], path, i
            buf.append(body)
            continue
        out = emit()
        buf = []
        if out:
            yield out
    out = emit()
    if out:
        yield out


def _word_bag(text):
    """Lower-case word/identifier bag of text, stopwords removed."""
    return {w for w in re.findall(r"[a-z_][a-z0-9_]{1,}", text.lower())
            if w not in R2_STOPWORDS}


def check_r2(name, text, body):
    """R2：commit message 与新增注释的词袋覆盖率（注释侧为分母）。"""
    comments = [c for c in _added_comments(text)
                if len([ln for ln in c[2].splitlines() if ln.strip()]) >= R2_MIN_LINES]
    if not comments:
        return []
    c_bag = _word_bag("\n".join(c[2] for c in comments))
    if len(c_bag) < R2_MIN_TOKENS:
        return []
    m_bag = _word_bag("\n".join(body))
    ratio = len(c_bag & m_bag) / len(c_bag)
    if ratio <= R2_OVERLAP:
        return []
    path, lineno, _ = comments[0]
    return [("WARN", "R2 注释复述 message %.2f > %.2f（注释词 %d 个）: %s:%d"
             % (ratio, R2_OVERLAP, len(c_bag), path, lineno))]


def check_r4(name, text, body, body_start, paths):
    """R4：binding/DT 补丁正文点名 drivers/ 侧实现符号（r55 §3 命中 #4）。"""
    if not paths:
        return []
    docs_only = all(p.startswith("Documentation/devicetree/bindings/")
                    or re.match(r"^arch/[^/]+/boot/dts/", p) for p in paths)
    if not docs_only:
        return []
    for j, ln in enumerate(body):
        m = R4_SYM_RE.search(ln)
        if m:
            return [("WARN", "R4 binding/DT 正文提 drivers/ 符号 %r: %s:%d"
                     % (m.group(0), name, body_start + j))]
    return []


def check_r6(name, text):
    """R6：同一补丁内归一化后重复出现的注释块（r55 §3 命中 #8）。"""
    seen = {}
    for path, lineno, raw in _added_comments(text):
        norm = re.sub(r"\s+", " ", _strip_comment_marks(raw)).strip().lower()
        if len(norm) < R6_MIN_LEN:
            continue
        if norm.startswith("spdx-") or "copyright" in norm or "license" in norm:
            continue          # 头部法律样板，重复是正常的
        seen.setdefault(norm, []).append((path, lineno))
    f = []
    for norm, hits in seen.items():
        if len(hits) < R6_MIN_REPEAT:
            continue
        path, lineno = hits[0]
        f.append(("WARN", "R6 注释块重复 %d 次（归一化 %d 字符）: %s:%d"
                  % (len(hits), len(norm), path, lineno)))
    return f


def _body_rule_warn(name, body, body_start, rule, regex, label):
    """R3/R5：commit 正文逐行匹配，首个命中给 warn（带 补丁:行号）。"""
    for j, ln in enumerate(body):
        if regex.search(ln):
            return [("WARN", "%s %s: %s:%d" % (rule, label, name, body_start + j))]
    return []


def patch_paths(text):
    return re.findall(r"^\+\+\+ b/(\S+)", text, re.M)


def is_generic_driver(paths):
    """drivers/** 且不含 bindings/Documentation ⇒ 适用产品名禁令。"""
    hit = False
    for p in paths:
        if p.startswith("drivers/"):
            if "bindings" in p or "Documentation" in p:
                continue
            hit = True
    return hit


TRAILER_RE = re.compile(
    r"^(Signed-off-by|Reviewed-by|Acked-by|Tested-by|Reported-by|Suggested-by|"
    r"Co-developed-by|Cc|Fixes|Link|Assisted-by):\s")


def strip_trailers(body):
    """去掉结尾的 trailer 块（Signed-off-by 等），不算冗余长度；返回 (core, n_trailers)。"""
    end = len(body)
    while end > 0 and (not body[end - 1].strip() or TRAILER_RE.match(body[end - 1])):
        end -= 1
    return body[:end], len(body) - end


def count_paragraphs(body):
    paras, prev_blank = 0, True
    for ln in body:
        if ln.strip():
            if prev_blank:
                paras += 1
            prev_blank = False
        else:
            prev_blank = True
    return paras


def check_message(name, subject, body, generic_driver, body_start=1):
    """Return findings = list of (level, msg).  body_start 供子规则报行号用。"""
    f = []

    def red(m):
        f.append(("RED", m))

    def warn(m):
        f.append(("WARN", m))

    core, n_trailers = strip_trailers(body)
    # 长度
    if len(subject) > SUBJECT_MAX:
        red("subject %d > %d 字符" % (len(subject), SUBJECT_MAX))
    content = [ln for ln in core if ln.strip() and not ln.strip().startswith(">")]
    is_cover = bool(re.search(r"cover[- ]letter|0/0*", os.path.basename(name)))
    limit = COVER_MAX_LINES if is_cover else BODY_MAX_LINES
    if len(content) > limit:
        red("正文非空行 %d > %d" % (len(content), limit))
    elif is_cover and len(content) > COVER_WARN_LINES:
        warn("cover 正文非空行 %d > %d（人类 cover p75；p86=%d 才判红）"
             % (len(content), COVER_WARN_LINES, COVER_MAX_LINES))
    # 只量正文：trailer（含 Fixes: <12hex> ("<上游 subject>")）在上游惯例里就是单行、
    # 常常 >75 列，checkpatch --strict 也不报；量它们等于把合规写法判红。
    long_lines = [ln for ln in core if len(ln) > LINE_MAX]
    if long_lines:
        red("%d 行超过 %d 列（最长 %d）" % (len(long_lines), LINE_MAX,
                                       max(len(l) for l in long_lines)))
    paras = count_paragraphs(core)
    if paras > MAX_PARAS:
        red("段落 %d > %d" % (paras, MAX_PARAS))

    # 空话词 / AI 腔
    joined = "\n".join([subject] + body)
    low = joined.lower()
    for pat in RED_PHRASES:
        for m in re.finditer(pat, joined, re.I):
            ctx = joined[max(0, m.start() - 25):m.end() + 25].replace("\n", " ")
            red("空话/AI 腔 %r: …%s…" % (pat, ctx))
            break

    # 结构噪声
    for ln in body:
        if HEADING4_RE.match(ln):
            red("四级标题: %s" % ln.strip())
        if TABLE_RE.match(ln):
            red("markdown 表格行: %s" % ln.strip())
            break
        if EMOJI_RE.search(ln):
            red("emoji 出现")
            break

    # 无数字形容词段
    n_adj = sum(1 for pat in WARN_ADJ if re.search(pat, joined, re.I))
    has_digits = any(re.search(r"\d", ln) for ln in content)
    if n_adj >= 2 and not has_digits:
        warn("形容词断言 %d 处且全文无实测数字" % n_adj)
    if n_adj == 1 and not has_digits:
        warn("形容词断言无数字佐证")

    # 产品/平台名（只扫正文，不含 trailer；Tested-by: … # 设备名 是上游惯例，不判）
    core_text = "\n".join(core)
    is_cover = bool(re.search(r"cover[- ]letter|0/\d+\]",
                              os.path.basename(name)))
    if generic_driver:
        for pname in PRODUCT_NAMES:
            m2 = re.search(r"(?<![\w])" + re.escape(pname) + r"(?![\w])", core_text, re.I)
            if not m2:
                continue
            line = core_text[max(0, core_text.rfind("\n", 0, m2.start()) + 1):]
            if line.startswith(("Tested on", "Tested:", "Verified on")):
                warn("『%s」实测硬件行含产品名 %r（灰区：仅作证据陈述）"
                     % (line[:40], pname))
            elif is_cover:
                # cover letter 提「在什么硬件上测的」是上游惯例 → warn；
                # 正文 prose 里出现 → red。
                warn("cover 提产品/平台名 %r" % pname)
            else:
                red("通用驱动出现产品/平台名 %r" % pname)
    return f


def check_patch_file(path, generic_driver):
    with open(path, encoding="utf-8", errors="replace") as fh:
        text = fh.read()
    subject, body, body_start = split_message(text)
    findings = check_message(path, subject, body, generic_driver, body_start)
    findings += check_r1(path, text)
    findings += _body_rule_warn(path, body, body_start, "R3", R3_RE, "测试叙述句")
    findings += _body_rule_warn(path, body, body_start, "R5", R5_RE, "「无影响」安抚句")
    findings += check_r2(path, text, body)
    findings += check_r4(path, text, body, body_start, patch_paths(text))
    findings += check_r6(path, text)
    return subject, body, findings


# ---------------------------------------------------------------- reply 模式（r62）
def _drop_disclosure_paragraphs(own):
    """Drop forced AI-disclosure paragraphs; they are policy boilerplate, not prose."""
    out, para = [], []
    for ln in own + [""]:
        if ln.strip():
            para.append(ln)
            continue
        if para:
            head = "\n".join(para[:2])
            if not (REPLY_DISCLOSURE_RE.search(head)
                    and len(para) <= REPLY_DISCLOSURE_MAX_LINES):
                out += para
            para = []
    return out


def reply_parts(path):
    """Return (lines, quote, own) of a reply file.

    `own` = the author's own prose with every non-prose layer removed: headers before the
    first blank line, quoted `>` lines, the `--`/`---` signature+disclosure block, the
    closing "Regards, / Name", and the forced AI-disclosure paragraph.  Exposed as a
    function because `mail-style-audit.py` must judge exactly the same span this gate
    counts as 作者正文 -- a second extraction path would drift and make the two readings
    incomparable.
    """
    with open(path, encoding="utf-8", errors="replace") as fh:
        text = fh.read()
    lines = text.splitlines()
    # 去掉 header 段（第一个空行之前）
    for i, ln in enumerate(lines):
        if not ln.strip():
            lines = lines[i + 1:]
            break
    quote = [ln for ln in lines if ln.startswith(">")]
    own = [ln for ln in lines if ln.strip() and not ln.startswith(">")]
    # 去掉签名/披露样板段（`--` / `---` 之后）。
    # `---` 只有在尾部（剩余 ≤6 行且含披露或落款）才算分隔线；否则它是正文里的
    # 水平线/围栏（.md 草稿），当分隔会静默截掉后文。
    for i, ln in enumerate(own):
        s = ln.strip()
        if s == "--":
            own = own[:i]
            break
        if s == "---":
            tail = own[i + 1:]
            if len([x for x in tail if x.strip()]) <= 6 and (
                    REPLY_DISCLOSURE_RE.search("\n".join(tail))
                    or any(REPLY_SIGNOFF_RE.match(x.strip()) for x in tail)):
                own = own[:i]
            break
    # 再去尾部落款（"Regards," 一行 + 可选姓名一行），最多剥两轮
    for _ in range(2):
        while own and not own[-1].strip():
            own.pop()
        if own and REPLY_NAME_RE.match(own[-1].strip()):
            own.pop()
            while own and not own[-1].strip():
                own.pop()
        if own and REPLY_SIGNOFF_RE.match(own[-1].strip()):
            own.pop()
            continue
        break
    own = _drop_disclosure_paragraphs(own)
    return lines, quote, own


def reply_findings(path, quiet=False):
    """回复邮件的 warn 检查（R7 长度 / R8 问候 / R9 meta 套话 / R10 顶部回复）。"""
    lines, quote, own = reply_parts(path)
    findings = []
    n = len(own)
    if n > REPLY_OWN_LINES_WARN:
        lvl = "WARN(HIGH)" if n > REPLY_OWN_LINES_HIGH else "WARN"
        findings.append((lvl, "R7 自有正文 %d 行 > %d（LKML 人类回复 p75=12 / p90=22）"
                         % (n, REPLY_OWN_LINES_WARN)))
    head = "\n".join(own[:2])
    if R8_GREET_RE.search(head):
        findings.append(("WARN", "R8 开头问候语（LKML 人类回复仅 15% 以问候开场）"))
    # 引号内出现套话 = 在举例/引用它，不算自己写；先剥掉 "..." 与 `...`。
    # 再归一空白：回信是 75 列折行，跨行的套话（`feel\nfree`）逐行匹配必漏。
    spoken = re.sub(r'"[^"\n]*"|`[^`\n]*`', " ", " ".join(own))
    spoken = re.sub(r"\s+", " ", spoken)
    hits = R9_META_RE.findall(spoken)
    if len(hits) > R9_META_LIMIT:
        findings.append(("WARN", "R9 meta/客套套话 %d 处（人类回复 4.6%%）：%s"
                         % (len(hits), ", ".join(sorted(set(hits))))))
    ack = [ln.strip() for ln in own if R9_ACK_RE.match(ln.strip())]
    if ack:
        findings.append(("WARN", "R9b 整行只有客套话（人类回复 4.6%% 带 meta 套话）：%s"
                         % " | ".join(a[:48] for a in ack[:3])))
    # R10 顶部回复：全部自有正文都在第一段引用之前，且引用块在后面
    first_q = next((i for i, ln in enumerate(lines) if ln.startswith(">")), None)
    if quote and first_q is not None:
        after = [ln for ln in lines[first_q:] if ln.strip() and not ln.startswith(">")]
        if not after:
            findings.append(("WARN", "R10 顶部回复（全文在引用之前；人类回复仅 1.7% 这样写，"
                                     "应逐段交错引用）"))
    if not quiet:
        print("== %s" % path)
        print("   自有正文 %d 行 / 引用 %d 行" % (n, len(quote)))
        if not findings:
            print("   OK")
        for lvl, msg in findings:
            print("   %s: %s" % (lvl, msg))
    return findings


def run_reply(paths):
    files = []
    for p in paths:
        if os.path.isdir(p):
            files += [os.path.join(p, n) for n in sorted(os.listdir(p))
                      if n.endswith((".txt", ".md", ".eml"))]
        elif os.path.isfile(p):
            files.append(p)
    if not files:
        print("no reply files found", file=sys.stderr)
        return 2
    any_warn = False
    for p in files:
        if reply_findings(p):
            any_warn = True
    print("VERDICT: %s" % ("WARN" if any_warn else "GREEN"))
    return 2 if any_warn else 0


def run(paths):
    any_red = any_warn = False
    patch_files = []
    dirs = [p for p in paths if os.path.isdir(p)]
    files = [p for p in paths if os.path.isfile(p)]
    for d in dirs:
        patch_files += [os.path.join(d, n) for n in sorted(os.listdir(d))
                        if n.endswith(".patch")]
    patch_files += files
    if not patch_files:
        print("no patch files found", file=sys.stderr)
        return 2

    # 产品名禁令作用域：逐补丁用自己的路径；cover letter（无路径）用系列并集。
    series_paths = set()
    per_paths = {}
    for p in patch_files:
        pp = patch_paths(open(p, encoding="utf-8", errors="replace").read())
        per_paths[p] = pp
        series_paths.update(pp)
    series_generic = is_generic_driver(sorted(series_paths))

    for p in patch_files:
        generic = series_generic if not per_paths[p] \
            else is_generic_driver(per_paths[p])
        subject, body, findings = check_patch_file(p, generic)
        print("== %s" % p)
        print("   subject: %s" % subject)
        core, n_tr = strip_trailers(body)
        print("   长度: 正文 %d 行(不含 %d 行 trailer) / 最长行 %d 列 / %d 段"
              % (sum(1 for l in core if l.strip()), n_tr,
                 max((len(l) for l in body), default=0),
                 count_paragraphs(core)))
        if not findings:
            print("   OK")
        for lvl, msg in findings:
            print("   %s: %s" % (lvl, msg))
            if lvl == "RED":
                any_red = True
            else:
                any_warn = True
    if any_red:
        print("VERDICT: RED")
        return 1
    if any_warn:
        print("VERDICT: WARN")
        return 2
    print("VERDICT: GREEN")
    return 0


# ---------------------------------------------------------------- selftest
def _mk(subject, body, path="drivers/foo.c"):
    return ("From 0000000000000000000000000000000000000000 Mon Sep 17 00:00:00 2001\n"
            "Subject: [PATCH] %s\n\n%s\n---\n--- a/%s\n+++ b/%s\n"
            % (subject, body, path, path))


def selftest():
    import tempfile
    cases = []  # (desc, expected_rc, patch_text)

    cases.append(("真啰唆段判红", 1, _mk(
        "gpio: add support for various boards",
        "This patch aims to provide a comprehensive and robust solution that\n"
        "leverages the existing framework in order to seamlessly enhance the\n"
        "driver.  It is worth noting that this is a cutting-edge improvement.\n"
        + "lorem ipsum filler line with plenty of words to inflate the count.\n" * 12)))
    cases.append(("产品名泄漏判红", 1, _mk(
        "iio: sensor: handle inverted interrupt polarity",
        "On Redmi K90 the sensor interrupt is inverted, so flip it in the\n"
        "driver probe path for that product.\n")))
    cases.append(("合法 board DT 不判红", 0, _mk(
        "arm64: dts: qcom: add Lenovo Y700 (TB322FC) sensor node",
        "The Lenovo Y700 (TB322FC) board wires the sensor to i2c3 with an\n"
        "active-low interrupt.\n",
        "arch/arm64/boot/dts/qcom/x1e80100-lenovo-y700.dts")))
    cases.append(("简洁段判绿", 0, _mk(
        "usb: dwc3: mux: select shared HS bus with a mux control",
        "Two connectors share one HS bus; the mux direction is described by a\n"
        "graph endpoint.  Measured on hardware: switching takes 3 us and the\n"
        "enumeration succeeds on both ports.\n")))
    # cover letter 的 shortlog/diffstat 是 git 自动生成的，不算作者散文（2026-12-02 实测假 RED）
    cover = _mk(
        "drm/panel: foo: add a mode",
        "The driver exposes only one mode; this adds a second one that was\n"
        "measured on the panel.",
        "drivers/gpu/drm/panel/panel-foo.c")
    cover = cover.replace("Subject: [PATCH]", "Subject: [PATCH 0/1]")
    cover = cover.replace("\n---\n", "\n")           # cover 没有 tear line
    cover = cover.replace(
        "\n--- a/drivers/gpu/drm/panel/panel-foo.c\n+++ b/drivers/gpu/drm/panel/panel-foo.c\n",
        "\nQianhui Xu (1):\n  drm/panel: comprehensive refactor of foo\n\n"
        " drivers/gpu/drm/panel/panel-foo.c | 12 ++++++--\n"
        " 1 file changed, 10 insertions(+), 2 deletions(-)\n\n-- \n2.53.0\n")
    cases.append(("cover 的 shortlog 不计入正文（shortlog 里有判红词）", 0, cover))
    cases.append(("无数字的形容词段判 warn", 2, _mk(
        "clock: rework the rate rounding helper",
        "This significantly improves the code and greatly makes it better.\n"
        "The old approach was not optimal.\n")))

    # r58: R1/R3/R5 —— NEG = 必命中（仅 warn ⇒ rc 2），POS = 干净不误报（rc 0）。
    diff = "--- a/arch/arm64/boot/dts/qcom/foo.dts\n+++ b/arch/arm64/boot/dts/qcom/foo.dts\n"
    r1_neg = _mk("arm64: dts: qcom: add foo node",
                 "The board wires the sensor to i2c3 with an active-low\n"
                 "interrupt and a fixed 1.8 V supply.\n",
                 "arch/arm64/boot/dts/qcom/foo.dts") \
        + "@@ -0,0 +1,4 @@\n" \
        + "+/* The panel is powered from a fixed rail that stays on across\n" \
        + "+ * suspend, and the reset line must be held low for a while\n" \
        + "+ * before the host may talk to it, so describe the delays here\n" \
        + "+ * instead of open-coding them in the driver. */\n"
    cases.append(("R1 NEG: dts 4 行块注释判 warn", 2, r1_neg))
    r1_pos = r1_neg.replace("must be held low for a while",
                            "must see 0x14 on the rail")
    cases.append(("R1 POS: 含寄存器引用豁免", 0, r1_pos))
    cases.append(("R3 NEG: 测试叙述句判 warn", 2, _mk(
        "wifi: wcn7861: set the BDF variant",
        "Both dt_binding_check and checkpatch pass cleanly on the\n"
        "resulting tree.\n")))
    cases.append(("R3 POS: 只报失败不判", 0, _mk(
        "wifi: wcn7861: set the BDF variant",
        "dtbs_check reported two errors on the first spin; both are\n"
        "fixed by constraining the variant string.\n")))
    cases.append(("R5 NEG: 「无影响」安抚句判 warn", 2, _mk(
        "Input: aw86927: clamp boost voltage",
        "Older variants are unaffected by this clamp.\n")))
    cases.append(("R5 POS: 正常行为描述不判", 0, _mk(
        "Input: aw86927: clamp boost voltage",
        "Older variants keep the previous behaviour because their\n"
        "boost reference differs.\n")))

    # r61: R2/R4/R6 —— 同样 NEG（必命中，仅 warn）+ POS（不误报）。
    r2_neg = _mk("Input: aw86927: lengthen the boost settle delay",
                 "The boost converter needs a longer settle delay before\n"
                 "playback starts because the reference ramps slower than\n"
                 "the default timeout expects.\n") \
        + "@@ -39,2 +39,5 @@\n" \
        + "+/* The boost converter needs a longer settle delay before\n" \
        + "+ * playback starts because the reference ramps slower than\n" \
        + "+ * the default timeout expects. */\n"
    cases.append(("R2 NEG: 注释复述 message 判 warn", 2, r2_neg))
    cases.append(("R2 POS: 注释补新信息不判", 0, _mk(
        "Input: aw86927: lengthen the boost settle delay",
        "Bit 2 of PLAYCFG3 is BRK_BST_MD on the AW8693X parts; keep\n"
        "it clear while the RAM waveform is running.\n") \
        + "@@ -39,1 +39,1 @@\n" \
        + "+/* Reference ramp measured at 4 ms on the AW86937 EVT unit. */\n"))
    bind = "Documentation/devicetree/bindings/net/bluetooth/qcom,wcn7850-bt.yaml"
    cases.append(("R4 NEG: binding 正文提 btqca.c 判 warn", 2, _mk(
        "dt-bindings: bluetooth: qcom: add WCN7861 fallback",
        "The WCN7861 part uses hmtbtfw20.tlv instead of the WCN7850\n"
        "default images that btqca.c loads.\n", bind)))
    cases.append(("R4 POS: binding 正文不点名实现文件", 0, _mk(
        "dt-bindings: bluetooth: qcom: add WCN7861 fallback",
        "The WCN7861 part needs its own firmware file names, so the\n"
        "compatible gains a fallback to the existing binding.\n", bind)))
    r6_block = "/* Same text about the legacy combined RUP and AUP commands */"
    cases.append(("R6 NEG: 同文本注释块出现 2 次判 warn", 2, _mk(
        "Input: aw86927: describe the RAM waveform format",
        "PLAYCFG3 bit 2 selects the break mode; the RAM waveform\n"
        "header must match the 16-bit layout below.\n") \
        + "@@ -10,1 +10,1 @@\n+" + r6_block + "\n" \
        + "@@ -20,1 +20,1 @@\n+" + r6_block + "\n"))
    cases.append(("R6 POS: 措辞不同的两块注释不判", 0, _mk(
        "Input: aw86927: describe the RAM waveform format",
        "PLAYCFG3 bit 2 selects the break mode; the RAM waveform\n"
        "header must match the 16-bit layout below.\n") \
        + "@@ -10,1 +10,1 @@\n"
        + "+/* Legacy combined RUP and AUP commands on the first CSID block. */\n" \
        + "@@ -20,1 +20,1 @@\n"
        + "+/* Split AUP and RUP commands, so the second block needs two writes. */\n"))

    # ---- reply 模式（r62）：正/负对照 ----
    reply_cases = []  # (desc, expect_warn, reply_text)
    reply_cases.append(("reply POS 全命中", True,
        "Hi Konrad,\n\nFair point.\n\n" + "\n".join("filler own line %d here." % i
        for i in range(16)) + "\n\nHope this helps, let me know if you disagree.\n"
        "\n> quoted parent line\n> another quoted line\n"))
    reply_cases.append(("reply NEG 交错短回复", False,
        "On Mon, X wrote:\n> quoted line\n\nAgreed, I will drop it.\n\n> more quote\n"
        "\nDone in v3.\n"))
    reply_cases.append(("reply POS 顶部回复", True,
        "Short answer: yes.\n\n> quoted line one\n> quoted line two\n"))
    reply_cases.append(("reply NEG 引用在前作答在后", False,
        "> quoted line one\n\nYes.\n"))
    # r63 三条回归例：每条都能判死对应的修复（回退任一项，本组即 FAIL）
    reply_cases.append(("reply NEG 披露+落款不计长", False,
        "\n".join("own prose line %d stays short." % i for i in range(10)) + "\n\n"
        "Disclosure: this reply was prepared with the help of an LLM coding\n"
        "assistant; the author re-checked the facts and takes responsibility\n"
        "for the content.\n"
        "\nBest regards,\nQianhui Xu\n"))
    reply_cases.append(("reply POS 折行套话", True,
        "> quoted line\n\nAgreed, will fix.\n\n"
        "If that is just my misreading, feel\nfree to ignore, and let me\n"
        "know if you would rather have it as a v4.\n"))
    reply_cases.append(("reply POS 整行客套", True,
        "Hi,\n\nThanks for the review.\n\nAgreed, the claim is too broad; fixed in v4.\n"))

    ok = True
    with tempfile.TemporaryDirectory() as td:
        for desc, expect, text in cases:
            p = os.path.join(td, "case.patch")
            with open(p, "w", encoding="utf-8") as fh:
                fh.write(text)
            rc = run([p])
            status = "ok" if rc == expect else "FAIL"
            if rc != expect:
                ok = False
            print("selftest: %-16s expect=%d got=%d [%s]" % (desc, expect, rc, status))
        for desc, expect_warn, text in reply_cases:
            p = os.path.join(td, "reply.txt")
            with open(p, "w", encoding="utf-8") as fh:
                fh.write(text)
            got = reply_findings(p)
            got_warn = bool(got)
            status = "ok" if got_warn == expect_warn else "FAIL"
            if got_warn != expect_warn:
                ok = False
            print("selftest: %-22s expect_warn=%s got=%s [%s]"
                  % (desc, expect_warn, got_warn, status))
        # 2026-12-08（第六十三轮）：cover 类行数预算按人类 cover 同类分位标定
        # （中位 31 / p75 53 嗇 WARN / p86 78 嗇 RED），不再沿用单补丁 p86=30。
        # 两例都是「拿旧阈值必错」的判别力销：60 行在旧值下 RED（过度严）、80 行任何时候都 RED。
        for n, expect in ((60, 2), (80, 1)):
            text = ("Subject: [PATCH 0/1] drm/panel: foo: add a mode\n\n"
                    + "\n".join("Panel %d was measured at 60 Hz with the vendor timing set." % i
                                for i in range(n)) + "\n")
            p = os.path.join(td, "0000-cover-letter.patch")
            with open(p, "w", encoding="utf-8") as fh:
                fh.write(text)
            rc = run([p])
            status = "ok" if rc == expect else "FAIL"
            if rc != expect:
                ok = False
            print("selftest: %-22s expect=%d got=%d [%s]"
                  % ("cover %d 行" % n, expect, rc, status))
    print("selftest:", "PASS" if ok else "FAIL")
    return 0 if ok else 1


def main(argv):
    if "--selftest" in argv:
        return selftest()
    paths = [a for a in argv[1:] if not a.startswith("-")]
    if "--reply" in argv:
        if not paths:
            print("用法: msg-style-check.py --reply <reply.txt|dir/>")
            return 2
        return run_reply(paths)
    if not paths:
        print(__doc__)
        return 2
    return run(paths)


if __name__ == "__main__":
    sys.exit(main(sys.argv))
