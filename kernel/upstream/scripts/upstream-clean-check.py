#!/usr/bin/env python3
"""upstream-clean-check.py — 「干净上游补丁」门（2026-12-17，r127 lane A，用户第 1 项定义）

用户定义（2026-12-17，逐字要点 → 本脚本规则）：
  干净 =
    ① prep/feat/patch 分离：每种改动各自成枚，一枚不得混 prep-only 与功能改动，
       feat 与 fix/patch 分开；系列里 fix 在前、cleanup/prep 在后。
    ② 能复用现有框架就复用（不在通用代码里塞板级私有特例）。
    ③ 交代测试环境。
    ④ 引用原代码分析问题（file:line / 符号 / 文件引用）。
    ⑤ 改了什么。
    ⑥ 测试结果如何（命令 + 数字）。
    ⑦ 回退 / 降级策略。
    ⑧ 可选：现有框架解决不了时，附带询问上游如何定义问题形状。
  要避开（判红） =
    ① 复述维护者意见（非回答语境）。
    ② 无测试数据的断言（works / passes 而没有命令/数字）。
    ③ 补丁携带本地私有改动。
    ④ 超前宣称尚未发布的补丁（「上游已含 / 将发布」而无 MID / commit 证据）。

规则表（rule id → 级别 → 判据来源；完整映射见 reports/upstream-clean-check-20261217.md）：
  RED   -- prep/feat/patch 分离
    mix-prep-feat           prep 声明 + 「新增用户可见能力」措辞（adds support for / new api）
    mix-prep-fix            prep 声明 + Fixes: 标签 / fix 主语
    mix-feat-fix            Fixes: 标签 + 新能力动词（summary 以 add/introduce/implement/enable 开头）
                            或同枚新增文件（新能力与修旧混在一枚）
    prep-diff-interface     声明「purely mechanical / no functional change」而 diff 新增了
                            对外接口面（EXPORT_SYMBOL / module_param / debugfs / sysfs / Kconfig）
  RED   -- 本地私有改动
    local-path              补丁引用/改动 patches/local、patches-userland、out/、reports/ 等本仓路径
    local-config            出现 config.elden / .config 之类本地配置名
    local-home-path         出现绝对家目录路径（/home/<user>/、/root/）
    private-product-in-diff 通用代码（非 board DTS / 非 binding）新增行里出现产品/机型串
                            （词表复用 msg-style-check.py 的 PRODUCT_NAMES，不复制）
    non-upstream-fixture    新增非内核路径或夹具文件（*.log/*.b64/*.dtb/...）⇒ RED；
                            二进制 hunk ⇒ WARN；linux-firmware 类（改动面含 WHENCE）豁免
  RED   -- 要避开的四类
    parrot-quote            commit message（非 cover）里引述维护者原话（"as … wrote" +
                            ≥5 词引文，或 `>` 引文行）；cover 只在「引文多于自有正文」或
                            「引文后无回答」时判红（回答语境不算）
    parrot-reviewer         给了 --reviewer（或系列里 REVIEWER.txt）时，message 与维护者原文
                            有 ≥PARROT_N_RED 词逐字重合（复用 mail-style-audit.py 的 M1 机器）
    unpublished-claim       「上游/主线已 merged/applied/accepted」或「will be sent/posted」而无
                            MID / commit sha / URL 证据
    assertion-no-data       works/passes/tested/verified/usable 类断言，且全篇无测试证据
                            （零实测数字 / 零运行命令；锚点词表复用 mail-style-audit.py 的
                            ANCHOR_WEAK_RE + 本脚本 MEASURE_RE/PROCEDURE_RE）
    empty-message           空 commit message（无主语或无正文）——空夹具不得绿
    not-for-upstream         主语带 [NOT-FOR-UPSTREAM] 的本地回移件：不属上游候选，只记 info 跳过
  WARN  -- 必填叙述项（默认只 warn，不拦发布；--strict-narrative 时判红）
    narr-test-env           缺测试环境（板/内核版本/defconfig/qemu/构建命令…）
    narr-origin-code        缺原代码定位（file:line / foo() / 宏 / 文件）
    narr-what-changed       缺「改了什么」（正文 ≥4 词且 summary+正文带改动/意图动词）
    narr-test-results       缺测试结果（命令 + 数字；或 rc=/N of M 实测）
    narr-rollback           缺回退/降级策略（prep-only 枚豁免）
  WARN  -- 可选/系列级
    framework-question      声明「现有框架解决不了」但没附「问上游如何定义问题形状」段
    cover-missing           多枚系列（>1 枚真补丁）缺 cover letter
    series-order            系列里 prep 枚排在 fix 枚之前（aw88461 v2 cover 口径 = fixes 先、cleanups 后）

退出码（与 msg-style-check.py / mail-style-audit.py 同口径）：
  0 = 绿; 1 = 有判红项; 2 = 仅 warn，或环境错误（无补丁/读不了文件…）。环境错误打印 `ERROR:`。

用法：
  scripts/upstream-clean-check.py --series <patches/upstream/某目录> [--reviewer <维护者来信>]
                                  [--strict-narrative]
  scripts/upstream-clean-check.py --name <名> --patch <a.patch> [--patch ...] [同上]
  scripts/upstream-clean-check.py --selftest

复用（不复制）：msg-style-check.py 的 PRODUCT_NAMES（通用代码产品串词表）；
  mail-style-audit.py 的 ANCHOR_WEAK_RE（实测数字锚点）、PARROT_N_RED / tokens / flatten /
  shingle_spans / thread_own_lines（逐字复述 M1）。风格门（R1–R6）归 preflight G5，
  本脚本不重复判。
"""
import argparse
import importlib.util
import os
import re
import shutil
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))


def _load(filename, modname):
    spec = importlib.util.spec_from_file_location(modname, os.path.join(HERE, filename))
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


MSG = _load("msg-style-check.py", "msg_style_check")
AUDIT = _load("mail-style-audit.py", "mail_style_audit")

# ---------------------------------------------------------------- 判据常量
# prep 声明（只有「明说自己在做机械/准备性改动」才算；不含 simplify/name 这类模糊词）。
PREP_DECL_RE = re.compile(
    r"(?i)\b(purely mechanical|mechanical(?:ly)?\s+(?:change|rename|refactor)"
    r"|no functional change(?:s)?(?:\s+intended)?|refactor(?:ing|ed)?|rename only"
    r"|renaming only|whitespace only|cosmetic|prepar(?:ing|ation|atory)\s+(?:for|patch|work)"
    r"|clean[- ]?ups?|cleanup)\b")
# 「明说无功能改动」的强声明（触发 message↔diff 矛盾扫描）。
NO_FUNC_DECL_RE = re.compile(
    r"(?i)\b(purely mechanical|no functional change(?:s)?(?:\s+intended)?"
    r"|mechanical(?:ly)?\s+(?:change|rename|refactor)|whitespace only)\b")
# 主语动词：新能力（FEAT_STRONG_SUBJ 只认 summary 起始动词，供 feat+fix 同枚判红；
# 「support …」单列避开「support boards without X」这类修补既有路径的修法，
# 2026-12-17 实测 aw88461 0003；「add missing X」也属修而非新能力）。
# summary = 去掉 [PATCH ...] 与子系统前缀后的那一段。
FEAT_STRONG_SUBJ_RE = re.compile(r"(?i)^(add|adds|adding|introduce|introduces|implement|implements|enable|enables)\b")
FEAT_SUBJ_RE = re.compile(
    r"(?i)^(add|adds|adding|introduce|introduces|implement|implements|enable|enables"
    r"|support|supports|describe|describes|expose|exposes|wire up)\b")
FIX_SUBJ_RE = re.compile(r"(?i)^(fix|fixes|fixed|avoid|prevent|restore|correct)\b")
# 「新增用户可见能力」措辞（prep 声明 + 这类措辞 = prep 与 feat 混在一枚）。
FEAT_MIX_RE = re.compile(
    r"(?i)(adds?\s+support\s+for|adds?\s+(?:a\s+)?new\s+(?:sysfs|debugfs|module\s+param"
    r"|user[- ]visible|api|abi|control|knob)|introduces?\s+(?:a\s+)?new\s+(?:api|abi|sysfs|control"
    r"|interface|knob)|enables?\s+support\s+for|new\s+user[- ]visible)")
# 「声明无功能改动」却新增对外接口面的 diff 信号（prep↔diff 矛盾）。
INTERFACE_ADD_RE = re.compile(
    r"\b(EXPORT_SYMBOL(?:_GPL)?|module_param(?:_named)?|MODULE_PARM_DESC|debugfs_create_\w+"
    r"|proc_create\w*|DEVICE_ATTR\w*|CLASS_ATTR\w*)\b|^config\s+[A-Z0-9_]+")
# 产品/机型串只在通用内核代码里判（board DTS / binding / 非内核树不在此列）。
KERNEL_CODE_PREFIXES = (
    "drivers/", "sound/", "net/", "fs/", "kernel/", "mm/", "io_uring/", "crypto/",
    "security/", "lib/", "include/", "block/", "rust/", "virt/", "init/", "scripts/",
    "ipc/", "usr/", "certs/",
)

# 测试环境。
TEST_ENV_RE = re.compile(
    r"(?i)(\bboard test\b|\bbooted\b|\bcold (?:boot|POR)\b|\bPORs?\b|\bdefconfig\b"
    r"|\.config\b|\bqemu\b|\blinux-next\b|\bnext-\d{8}\b|\bv[67]\.\d+(?:\.\d+)?\b"
    r"|\bdmesg\b|\bdtbs_check\b|\bdt_binding_check\b|\bcheckpatch\b"
    r"|\bmake\b[^\n]{0,40}(?:ARCH=|O=|modules|dtbs|Image)|hardware test|\btested on\b)")
# 原代码定位：file:line / foo() 符号 / 宏 / 源文件名。
ORIGIN_SYMBOL_RE = re.compile(
    r"\b[\w./-]+\.\w+:\d+\b"                                   # file.c:123
    r"|\b[a-z_][a-z0-9_]{3,}\(\)"                              # foo_bar()
    r"|\b[A-Z][A-Z0-9_]{4,}\b"                                 # 宏/寄存器名 GENMASK / I2SCTRL1
    r"|\b[\w./-]+\.(?:c|h|yaml|dts|dtsi|rst|txt)\b")           # 源/绑定/设备树文件名
# 测试结果的「命令/过程」与「数字/实测」两半。
PROCEDURE_RE = re.compile(
    r"(?i)(\bmake\b|\bdtbs_check\b|\bdt_binding_check\b|\bcheckpatch\b|\bdmesg\b"
    r"|\bqemu\b|\bamixer\b|\bevtest\b|\bi2cget\b|\bdevmem\b|\bpython3\b|\bbash\b"
    r"|\bv4l2-compliance\b|\bframemd5\b|\bmodetest\b|\bdt-validate\b"
    r"|\bscripts/|\bhw:\d+,\d+|\bcold POR|\bPORs?\b|\bplaybacks?\b|\bboots?\b"
    r"|\brc=\d+\b|\breturned\b)")
MEASURE_RE = re.compile(
    r"(?i)(\b\d+\s*(?:of|out of)\s+\d+\b|\breturned\s+\d+\b|\brc=\d+\b"
    r"|\b0x[0-9a-f]{3,}\b|\bN\s*/\s*M\b|\b\d+\s*%\b)")
# 回退/降级策略（prep-only 枚豁免）。
ROLLBACK_RE = re.compile(
    r"(?i)\b(roll ?back|rollback|revert(?:ing|s|ed)?|fall ?back|falls back|fallback"
    r"|degrad(?:e|es|ed|ation)|opt[- ]out|no[- ]op|quirk|graceful(?:ly)?"
    r"|keep(?:s)? the old behavio(?:u)?r|unchanged for)\b")
# 「改了什么」：正文至少一行非 trailer、≥4 词，且带改动/意图动词（否则只是描述状态）。
TRAILER_RE = re.compile(
    r"^[A-Z][A-Za-z-]+:\s"                                      # Signed-off-by / Fixes: / Reviewed-by:
    r"|^\s*$")
CHANGE_RE = re.compile(
    r"(?i)\b(add|adds|fix|fixes|use|uses|enable|support|describe|describes|drop|drops"
    r"|remove|removes|rename|renames|name|names|switch|convert|replace|move|keep|keeps|give"
    r"|simplify|make|turn|stop|avoid|fall ?back|change|introduce|implement|expose|wire"
    r"|guard|fold|update|mark|set|allow|report|route|share|split|merge|align|restore"
    r"|reorder|prefer|skip|handle|reset|program|unwind|factor|now|instead|resolve"
    r"|configure|attach|reject|prepare|finish|setup|select|wait|hand|leave|place|cover"
    r"|match|carry|need|require|latch|rework|rewrite)\b")
# 现有框架解决不了（可选询问条款的触发面）。
FRAMEWORK_LIMIT_RE = re.compile(
    r"(?i)(framework (?:can ?not|does ?n[o']t|could ?not|has no)"
    r"|cannot be expressed|no (?:existing )?(?:api|hook|mechanism|framework) (?:to|for)"
    r"|has no (?:api|hook|mechanism)|no way to (?:express|describe)|not expressible)")
SHAPE_QUESTION_RE = re.compile(
    r"(?i)(how (?:would|should|do) (?:you|upstream|the maintainers?) (?:like|prefer|want)"
    r"|what shape|right shape|is this the right (?:shape|approach|way)|^RFC\b|\bRFC\b"
    r"|how should (?:this|it) be (?:defined|shaped|expressed))")

# 引述维护者（非回答语境 = commit message 体裁）。
ATTRIB_RE = re.compile(
    r"(?i)\b(?:as|like)\s+(?:\w+\s+){0,4}(?:said|wrote|asked|requested|suggested|noted"
    r"|pointed out|mentioned|put it)\b")
QUOTED_SPAN_RE = re.compile(r'"([^"\n]{20,})"|“([^”\n]{20,})”')

# 超前宣称未发布补丁（无证据锚点时判红）。
UNPUBLISHED_MERGED_RE = re.compile(
    r"(?i)(?:\b(?:upstream|mainline|linux-next)\b[^.\n]{0,40}?"
    r"\b(?:already\s+|is\s+|has been\s+|was\s+)?(?:merged|applied|accepted|queued|landed|picked up)\b"
    r"|\b(?:already|has been|have been|is now|was)\s+(?:merged|applied|accepted|queued|landed)\b)")
UNPUBLISHED_FUTURE_RE = re.compile(
    r"(?i)\b(?:will be (?:sent|posted|submitted|followed up)"
    r"|is being sent|next patch will|i will post|posting this (?:series|patch))\b")
# 无测试数据的断言。「passes/passed」只在测试语境或句末才算（否则会误伤
# 「a device tree that passed the review」「the client passes V4L2_COLORSPACE_DEFAULT」这类
# 普通动词用法）；Tested-by: 这类 trailer 不在扫描面内。
ASSERT_RE = re.compile(
    r"(?i)\b(works|worked|working|all tests pass|no regressions?|is usable|usable"
    r"|solves? the (?:issue|problem|bug)|fixes the (?:issue|problem|bug)|tested|verified)\b"
    r"|(?:tests?|checks?|checkpatch|dtbs_check|dt_binding_check|build|suite|gates?"
    r"|compliance|probe)\b[^.]{0,30}\bpass(?:es|ed)?\b"
    r"|\bpass(?:es|ed)?\s*[.,;]")
# 「已合入 / 将发布」类宣称所需的证据（MID / URL / commit sha），以及断言所需的测数据证据
# （实测数字或运行过程；file:line / 宏名够不上「测试数据」）。
CLAIM_ID_RE = re.compile(r"https?://|<[^<>@\s]+@[^<>\s]+>|\b(?=[0-9a-f]*[a-f])[0-9a-f]{7,40}\b")

def _has_test_data(msg):
    # 测试证据 = 实测数字（ANCHOR_WEAK_RE / MEASURE_RE）或运行命令/过程（PROCEDURE_RE）。
    # file:line、宏名、commit sha 都算不上测试数据（只证明「引了哪里」，不证明「跑过」）。
    return bool(MEASURE_RE.search(msg) or AUDIT.ANCHOR_WEAK_RE.search(msg)
                or PROCEDURE_RE.search(msg))

# 本地私有改动。
LOCAL_PATH_RE = re.compile(
    r"(?i)(?:\bpatches/local/|\bpatches-userland/|\bpatches/upstream/\S*/logs/"
    r"|\bout/[\w.-]+/|\breports/[\w.-]+/|\bversions/[\w.-]+\.tsv|\bTASKS/|\.pi/)")
LOCAL_CONFIG_RE = re.compile(r"\bconfig\.elden\b|\bconfig\.local\b")
LOCAL_HOME_RE = re.compile(r"(?:/home/[A-Za-z0-9._-]+/|/root/[A-Za-z0-9._-]+/|/Users/[A-Za-z0-9._-]+/)")
# 非内核路径（新增文件落在这些前缀 ⇒ 本仓夹具，不是内核补丁）。
NONKERNEL_PREFIXES = (
    "out/", "reports/", "logs/", "patches/", "patches-userland/", "versions/",
    "TASKS/", "DEVICE/", "backup/", "archive/", ".pi/", "build/",
)
NONUPSTREAM_SUFFIXES = (".log", ".b64", ".dtb", ".o", ".ko", ".rej", ".orig", ".json",
                        ".tsv", ".csv", ".pyc", ".bin")
# 产品/机型串允许出现的路径（board DTS 与 binding）。
def _product_allowed_path(path):
    return path.startswith("Documentation/devicetree/bindings/") or \
        re.match(r"^arch/[^/]+/boot/dts/", path) is not None


def _quote_stats(body_lines):
    """引文/自有词数 + 「引文后无回答」。引文 = 邮件 `>` 行（body 里的引文块）。"""
    qw = ow = 0
    last_quote = -1
    for i, ln in enumerate(body_lines):
        s = ln.strip()
        if s.startswith(">"):
            qw += len(s.lstrip("> ").split())
            last_quote = i
        elif s and not TRAILER_RE.match(ln):
            ow += len(s.split())
    unanswered = False
    if last_quote >= 0:
        tail = [ln for ln in body_lines[last_quote + 1:]
                if ln.strip() and not ln.strip().startswith(">")
                and not TRAILER_RE.match(ln)]
        unanswered = not tail
    return qw, ow, unanswered


# ---------------------------------------------------------------- 补丁解析
def _norm(text):
    return text.replace("\r\n", "\n").replace("\r", "\n")


def _read(path):
    with open(path, encoding="utf-8", errors="replace") as fh:
        return _norm(fh.read())


def parse_patch(path):
    lines = _read(path).splitlines()
    subject, body_start = "", 0
    for i, ln in enumerate(lines):
        if ln.startswith("Subject:"):
            parts = [ln[len("Subject:"):].strip()]
            j = i + 1
            while j < len(lines) and lines[j][:1] in (" ", "\t"):
                parts.append(lines[j].strip())
                j += 1
            subject = " ".join(p for p in parts if p)
            body_start = j
            break
    if not subject:
        # 裸 diff / 无 Subject 头：取第一条不是 From/Date/Author 的非空行。
        for ln in lines:
            if ln.strip() and not re.match(r"^(From|Date|Author|From:)\b", ln):
                subject = ln.strip()
                break
        body_start = 0
    sep = None
    for i in range(body_start, len(lines)):
        if lines[i].rstrip() == "---":
            sep = i
            break
    body = lines[body_start:sep if sep is not None else len(lines)]
    diff_start = None
    for i, ln in enumerate(lines):
        if ln.startswith("diff --git "):
            diff_start = i
            break
    diff = "\n".join(lines[diff_start:]) if diff_start is not None else ""
    base = os.path.basename(path)
    is_cover = ("0000" in base) or ("cover" in base.lower())
    message = "\n".join([subject] + body)
    return {
        "path": path, "base": base, "subject": subject, "body": body,
        "message": message, "flat": re.sub(r"\s+", " ", message), "diff": diff,
        "is_cover": is_cover,
        "has_fixes": any(re.match(r"^Fixes:\s*\S", ln) for ln in body),
    }


def diff_facts(diff):
    files, added, removed, new_files, binary = [], [], [], [], False
    cur = None
    for ln in diff.splitlines():
        if ln.startswith("diff --git "):
            m = re.match(r"diff --git a/(\S+) b/(\S+)", ln)
            cur = m.group(2) if m else "?"
            if cur not in files:
                files.append(cur)
            continue
        if ln.startswith("new file mode"):
            new_files.append(cur)
            continue
        if ln.startswith("GIT binary patch") or ln.startswith("Binary files"):
            binary = True
            continue
        if ln.startswith("--- ") and (ln[4:] == "/dev/null" or ln[4:].startswith("a/")):
            continue
        if ln.startswith("+++ ") and (ln[4:] == "/dev/null" or ln[4:].startswith("b/")):
            continue
        if ln.startswith("+"):
            added.append((cur, ln[1:]))
        elif ln.startswith("-"):
            removed.append((cur, ln[1:]))
    return {"files": files, "added": added, "removed": removed,
            "new_files": new_files, "binary": binary}


# ---------------------------------------------------------------- 单枚检查
def summary_of(subject):
    """subsystem: [sub: ]<summary> —— 取最后一个 `: ` 或 ` - ` 之后的 summary 段。"""
    s = re.sub(r"^\s*\[[^\]]*\]\s*", "", subject or "")
    cut = max(s.rfind(": "), s.rfind(" - "))
    return (s[cut + 2:] if cut >= 0 else s).strip()


def classify(p):
    subj = p["subject"]
    msg = p["flat"]
    summary = summary_of(subj)
    prep = bool(PREP_DECL_RE.search(msg))
    fix = p["has_fixes"] or bool(FIX_SUBJ_RE.search(summary))
    feat_strong = bool(FEAT_STRONG_SUBJ_RE.search(summary))
    feat = bool(FEAT_SUBJ_RE.search(summary))
    if p["is_cover"]:
        return "COVER", prep, fix, feat
    if fix:
        cls = "FIX"
    elif feat:
        cls = "FEAT"
    elif prep:
        cls = "PREP"
    else:
        cls = "PATCH"
    return cls, prep, fix, feat


def check_patch(p, reviewer=None, strict_narrative=False, cover_evidence=None):
    """返回 (red, warn, info) 三个 [(rule, detail)] 列表。"""
    red, warn, info = [], [], []
    cls, prep, fix, feat = classify(p)
    msg = p["flat"]
    body_text = "\n".join(
        ln for ln in p["body"] if ln.strip() and not TRAILER_RE.match(ln))
    facts = diff_facts(p["diff"])
    nar_level = red if strict_narrative else warn

    # 本地回移件（[NOT-FOR-UPSTREAM]）：不属上游候选，只记 info 跳过。
    if re.search(r"NOT-FOR-UPSTREAM", p["subject"]):
        info.append(("not-for-upstream", "主语带 [NOT-FOR-UPSTREAM] ⇒ 本地回移件，不按上游干净口径判"))
        return red, warn, info

    # ---- prep/feat/patch 分离 ----
    summary = summary_of(p["subject"])
    if prep and FEAT_MIX_RE.search(msg) and not p["is_cover"]:
        red.append(("mix-prep-feat",
                    "同一枚既声明 prep/机械改动又宣称新增能力（class=%s）" % cls))
    if prep and fix and not p["is_cover"]:
        red.append(("mix-prep-fix",
                    "同一枚既声明 prep/机械改动又带 Fixes:/fix 主语（class=%s）" % cls))
    if p["has_fixes"] and not p["is_cover"]:
        if FEAT_STRONG_SUBJ_RE.search(summary) and not re.search(r"(?i)\bmissing\b", summary):
            red.append(("mix-feat-fix",
                        "同一枚既有 Fixes: 标签又以新能力动词开头（%s）" % summary[:60]))
        if facts["new_files"]:
            red.append(("mix-feat-fix",
                        "同一枚既有 Fixes: 标签又新增文件（%s）" % ", ".join(facts["new_files"][:3])))
    if NO_FUNC_DECL_RE.search(msg) and facts["added"]:
        for path, ln in facts["added"]:
            stripped = ln.strip()
            if INTERFACE_ADD_RE.search(stripped) or (
                    path.endswith("Kconfig") and stripped.startswith("config ")):
                red.append(("prep-diff-interface",
                            "声明「无功能改动」但 %s 新增对外接口面：%s" % (path, stripped[:70])))
                break

    # ---- 本地私有改动 ----
    # linux-firmware 类补丁（改 WHENCE / 新增固件 blob）：二进制与厂商路径就是载荷本身，不算夹具。
    firmware_tree = any(os.path.basename(f) == "WHENCE" for f in facts["files"])
    if firmware_tree:
        info.append(("firmware-tree", "WHENCE 在改动面内 ⇒ linux-firmware 类补丁，不按内核夹具判"))
    for path in facts["files"]:
        if path.startswith(NONKERNEL_PREFIXES):
            red.append(("local-path", "补丁改动本仓路径 %s（不是内核树路径）" % path))
    for path in facts["new_files"]:
        if path.endswith(NONUPSTREAM_SUFFIXES) and not firmware_tree:
            red.append(("non-upstream-fixture", "新增非上游夹具/二进制 %s" % path))
    for tag, hay in (("message", msg), ("diff", p["diff"])):
        m = LOCAL_PATH_RE.search(hay)
        if m:
            red.append(("local-path", "%s 引用本仓私有路径 %r" % (tag, m.group(0))))
        m = LOCAL_CONFIG_RE.search(hay)
        if m:
            red.append(("local-config", "%s 引用本地配置 %r" % (tag, m.group(0))))
        m = LOCAL_HOME_RE.search(hay)
        if m:
            red.append(("local-home-path", "%s 含绝对家目录路径 %r" % (tag, m.group(0))))
    for path, ln in facts["added"]:
        if not path.startswith(KERNEL_CODE_PREFIXES) or _product_allowed_path(path):
            continue
        if re.search(r"(?i)copyright", ln):
            continue
        for name in MSG.PRODUCT_NAMES:
            if re.search(r"\b" + re.escape(name) + r"\b", ln, re.I):
                red.append(("private-product-in-diff",
                            "%s 通用代码新增行出现产品/机型串 %r：%s" % (path, name, ln.strip()[:60])))
                break
    if facts["binary"] and not firmware_tree:
        warn.append(("non-upstream-fixture",
                     "补丁含二进制 hunk（内核邮件不收二进制）"))

    # ---- 要避开：复述维护者 / 无数据断言 / 超前宣称 ----
    # 引文是否属于「回答语境」：cover letter 是写给评审人的回信体裁；commit message 不是。
    quote_words, own_words, quote_unanswered = _quote_stats(p["body"])
    own_flat = re.sub(r"\s+", " ", p["subject"] + " " + body_text)
    attributed = []
    if ATTRIB_RE.search(msg) or re.search(r"(?i)\bwrote\b", own_flat):
        attributed = [m for m in QUOTED_SPAN_RE.finditer(own_flat)
                      if len((m.group(1) or m.group(2) or "").split()) >= AUDIT.PARROT_N_RED]
    if attributed or quote_words:
        if p["is_cover"]:
            if quote_unanswered or (quote_words > own_words):
                red.append(("parrot-quote",
                            "cover 以引文为主或无回答（引文 %d 词 / 自有 %d 词）"
                            % (quote_words, own_words)))
            else:
                info.append(("parrot-quote",
                             "cover 引了维护者原话并逐条回答（回答语境，不判红；引文 %d / 自有 %d 词）"
                             % (quote_words, own_words)))
        elif attributed:
            q = max(attributed, key=lambda m: len(m.group(0)))
            red.append(("parrot-quote",
                        "commit message 引述维护者原话（%s）" % q.group(0)[:70]))
        elif quote_words:
            red.append(("parrot-quote",
                        "commit message 含维护者引文（%d 词）而无回答语境" % quote_words))
    if reviewer:
        rt = _read(reviewer)
        rlines = AUDIT.thread_own_lines(reviewer) if reviewer.endswith((".eml", ".txt", ".mbox")) else rt.splitlines()
        r_tokens = AUDIT.tokens(AUDIT.flatten(rlines))
        m_tokens = AUDIT.tokens(body_text + "\n" + p["subject"])
        spans = AUDIT.shingle_spans(m_tokens, r_tokens, AUDIT.PARROT_N_RED)
        if spans:
            start, length = spans[0]
            frag = " ".join(m_tokens[start:start + length])
            red.append(("parrot-reviewer",
                        "message 与维护者原文逐字重合 %d 词：%r" % (length, frag[:70])))

    m = UNPUBLISHED_MERGED_RE.search(own_flat)
    if m and not CLAIM_ID_RE.search(msg):
        # 「merged in v7.3」是已发布版本的口径（可核），不是宣称未发布补丁 ⇒ 豁免。
        tail = own_flat[m.end():m.end() + 24]
        if not re.match(r"\s*(?:in|since|as of|into)\s+v?\d", tail):
            red.append(("unpublished-claim",
                        "宣称上游已合入/已应用但无 MID/commit 证据（%r）" % m.group(0)[:50]))
    m = UNPUBLISHED_FUTURE_RE.search(own_flat)
    if m and not CLAIM_ID_RE.search(msg):
        red.append(("unpublished-claim",
                    "预告尚未发布的补丁但无 MID/commit 证据（%r）" % m.group(0)[:50]))
    m = ASSERT_RE.search(own_flat)
    if m and not _has_test_data(own_flat):
        red.append(("assertion-no-data",
                    "断言「%s」但无测试数据（零实测数字/命令）" % m.group(0)))

    # ---- 空 message（不得绿） ----
    if not p["subject"].strip() or len(body_text.split()) < 4:
        red.append(("empty-message", "commit message 无主语或正文不足 4 词（空夹具不得绿）"))

    # ---- 必填叙述项 ----
    env_ok = bool(TEST_ENV_RE.search(msg))
    if not env_ok and cover_evidence and cover_evidence.get("test-env"):
        env_ok = True
    if not env_ok:
        nar_level.append(("narr-test-env", "缺测试环境（板/内核版本/defconfig/qemu/构建命令）"))
    if not ORIGIN_SYMBOL_RE.search(msg):
        nar_level.append(("narr-origin-code",
                          "缺原代码定位（file:line / foo() / 宏 / 文件引用）"))
    if len(body_text.split()) < 4:
        nar_level.append(("narr-what-changed", "正文没有说明改了什么（<4 词）"))
    elif not CHANGE_RE.search(summary_of(p["subject"]) + " " + body_text):
        nar_level.append(("narr-what-changed", "主语+正文没有改动/意图动词（看不出改了什么）"))
    res_ok = bool(MEASURE_RE.search(msg)) and bool(PROCEDURE_RE.search(msg))
    if not res_ok and cover_evidence and cover_evidence.get("test-results"):
        res_ok = True
    if not res_ok:
        miss = []
        if not MEASURE_RE.search(msg):
            miss.append("数字")
        if not PROCEDURE_RE.search(msg):
            miss.append("命令/过程")
        nar_level.append(("narr-test-results",
                          "缺测试结果（命令+数字；缺 %s）" % "+".join(miss or ["两者"])))
    if not (cls == "PREP" or ROLLBACK_RE.search(msg)):
        nar_level.append(("narr-rollback", "缺回退/降级策略"))

    # ---- 可选询问条款 ----
    m = FRAMEWORK_LIMIT_RE.search(msg)
    if m and not SHAPE_QUESTION_RE.search(msg):
        warn.append(("framework-question",
                     "声明现有框架解决不了（%r）但没问上游如何定义问题形状" % m.group(0)[:40]))
    return red, warn, info


# ---------------------------------------------------------------- 系列级
def discover(series_dir):
    root = sorted(f for f in os.listdir(series_dir)
                  if f.endswith(".patch") and os.path.isfile(os.path.join(series_dir, f)))
    if not root:
        sub = os.path.join(series_dir, "series")
        if os.path.isdir(sub):
            root = ["series/" + f for f in sorted(os.listdir(sub))
                    if f.endswith(".patch")]
    return [os.path.join(series_dir, f) for f in root]


def check_series(paths, name, reviewer=None, strict_narrative=False):
    red, warn, info, classes = [], [], [], []
    parsed = [parse_patch(p) for p in paths]
    covers = [p for p in parsed if p["is_cover"]]
    cover_ev = None
    if covers:
        c = covers[0]
        cm = c["message"]
        cover_ev = {
            "test-env": bool(TEST_ENV_RE.search(cm)),
            "test-results": bool(MEASURE_RE.search(cm)) and bool(PROCEDURE_RE.search(cm)),
        }
    real = [p for p in parsed if not p["is_cover"]]
    if cover_ev and (cover_ev["test-env"] or cover_ev["test-results"]):
        info.append((name, "cover-evidence",
                     "cover letter 提供系列级测试证据（test-env=%s test-results=%s）"
                     % (cover_ev["test-env"], cover_ev["test-results"])))
    for p in parsed:
        cls, prep, fix, feat = classify(p)
        classes.append((os.path.basename(p["path"]), cls, prep, fix, feat))
        r, w, i = check_patch(p, reviewer=reviewer,
                              strict_narrative=strict_narrative,
                              cover_evidence=None if p["is_cover"] else cover_ev)
        for rule, detail in r:
            red.append((os.path.basename(p["path"]), rule, detail))
        for rule, detail in w:
            warn.append((os.path.basename(p["path"]), rule, detail))
        for rule, detail in i:
            info.append((os.path.basename(p["path"]), rule, detail))

    # 系列级：多枚真补丁缺 cover；prep 排在 fix 之前。
    if len(real) > 1 and not covers:
        warn.append((name, "cover-missing", "系列有 %d 枚真补丁但无 cover letter（0000/cover）" % len(real)))
    fix_idx = [k for k, c in enumerate([x for x in classes if x[1] != "COVER"]) if c[1] == "FIX"]
    prep_idx = [k for k, c in enumerate([x for x in classes if x[1] != "COVER"]) if c[1] == "PREP"]
    if fix_idx and prep_idx and max(fix_idx) > min(prep_idx):
        warn.append((name, "series-order",
                     "prep/cleanup 枚（#%d）排在 fix 枚（#%d）之前：先 fixes 后 cleanups"
                     % (min(prep_idx) + 1, max(fix_idx) + 1)))
    return {"red": red, "warn": warn, "info": info, "classes": classes}


def rc_of(res):
    if res["red"]:
        return 1
    if res["warn"]:
        return 2
    return 0


def print_result(res, name):
    print("upstream-clean-check: %s" % name)
    for base, cls, prep, fix, feat in res["classes"]:
        if cls == "COVER":
            print("  patch %-62s class=COVER" % base[:62])
            continue
        print("  patch %-62s class=%-5s prep=%s fix=%s feat=%s"
              % (base[:62], cls, "yes" if prep else "no", "yes" if fix else "no",
                 "yes" if feat else "no"))
    for base, rule, detail in res["red"]:
        print("   RED: [%s] %s: %s" % (rule, base, detail))
    for base, rule, detail in res["warn"]:
        print("   WARN: [%s] %s: %s" % (rule, base, detail))
    for base, rule, detail in res["info"]:
        print("   info: [%s] %s: %s" % (rule, base, detail))
    n_red, n_warn = len(res["red"]), len(res["warn"])
    verdict = "RED" if n_red else ("WARN" if n_warn else "GREEN")
    print("counts: red=%d warn=%d" % (n_red, n_warn))
    print("VERDICT: %s" % verdict)


# ---------------------------------------------------------------- 自测
GOOD_PATCH = """From 0000000000000000000000000000000000000000 Mon Sep 17 00:00:00 2001
From: Demo Author <demo@example.org>
Date: Mon, 1 Dec 2025 00:00:00 +0000
Subject: [PATCH] drm/msm: foo: fix the bar regulator lookup

drivers/gpu/drm/msm/foo.c:123 foo_probe() requests bar-supply with
devm_regulator_get_optional(), which returns -ENODEV when the board
leaves the rail out, so probe fails on boards without it.

Use devm_regulator_get_enable() as baz_probe() does, so a board with no
supply gets the dummy regulator and a described but not ready supply
still defers the probe.

Test environment: sm8750 board, mainline v7.3.6, arm64 defconfig.
$ make ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- dtbs_check
  rc=0

Board test: booted a v7.3.6 kernel from this tree; two playbacks over
hw:0,0 returned 0 and dmesg had no probe errors.

Rollback: the change is limited to foo_probe(); reverting the commit
restores the old probe path, and boards with a rail are unchanged.

Fixes: 123456789abc ("drm/msm: foo: add the bar driver")
Signed-off-by: Demo Author <demo@example.org>
---
diff --git a/drivers/gpu/drm/msm/foo.c b/drivers/gpu/drm/msm/foo.c
index 111111111111..222222222222 100644
--- a/drivers/gpu/drm/msm/foo.c
+++ b/drivers/gpu/drm/msm/foo.c
@@ -120,7 +120,7 @@ static int foo_probe(struct platform_device *pdev)
 	struct device *dev = &pdev->dev;
-	foo->bar = devm_regulator_get_optional(dev, "bar");
+	foo->bar = devm_regulator_get_enable(dev, "bar");
 	if (IS_ERR(foo->bar))
 		return PTR_ERR(foo->bar);
"""


def _patch(subject, body, diff="", from_=None):
    head = from_ or ("From 0000000000000000000000000000000000000000 Mon Sep 17 00:00:00 2001\n"
                     "From: Demo Author <demo@example.org>\n"
                     "Date: Mon, 1 Dec 2025 00:00:00 +0000\n")
    return "%sSubject: %s\n\n%s\n---\n%s" % (head, subject, body, diff)


DIFF_DRIVER = """diff --git a/drivers/gpu/drm/msm/foo.c b/drivers/gpu/drm/msm/foo.c
--- a/drivers/gpu/drm/msm/foo.c
+++ b/drivers/gpu/drm/msm/foo.c
@@ -1,3 +1,4 @@
 int foo_probe(void)
 {
+	foo->bar = devm_regulator_get_enable(dev, "bar");
 	return 0;
 }
"""
DIFF_MECH_RENAME = """diff --git a/drivers/gpu/drm/msm/foo.c b/drivers/gpu/drm/msm/foo.c
--- a/drivers/gpu/drm/msm/foo.c
+++ b/drivers/gpu/drm/msm/foo.c
@@ -1,3 +1,3 @@
-#define FOO_BAR 0x10
+#define FOO_BAR_REG 0x10
 	foo_bar = FOO_BAR_REG;
"""
# 「声明无功能改动但 diff 新增对外接口面」的夹具（新增行有 EXPORT_SYMBOL）。
DIFF_INTERFACE_ADD = """diff --git a/drivers/gpu/drm/msm/foo.c b/drivers/gpu/drm/msm/foo.c
--- a/drivers/gpu/drm/msm/foo.c
+++ b/drivers/gpu/drm/msm/foo.c
@@ -1,3 +1,4 @@
 int foo_probe(void)
 {
+	EXPORT_SYMBOL_GPL(foo_probe);
 	return 0;
 }
"""


def selftest():
    tmp = tempfile.mkdtemp(prefix="upstream-clean-selftest.")
    ok = True

    def mk(name, text):
        d = os.path.join(tmp, name)
        os.makedirs(d, exist_ok=True)
        path = os.path.join(d, name + ".patch" if not name.endswith(".patch") else name)
        with open(path, "w", encoding="utf-8") as fh:
            fh.write(text)
        return path

    def run_case(label, text=None, expect=0, reviewer=None, strict=False, extra=None,
                 forbid=()):
        nonlocal ok
        if extra is not None:
            paths = extra
        else:
            paths = [mk("case-%s" % re.sub(r"\W+", "-", label)[:40], text)]
        res = check_series(paths, label, reviewer=reviewer, strict_narrative=strict)
        rc = rc_of(res)
        red_rules = {r for _, r, _ in res["red"]}
        bad = [r for r in forbid if r in red_rules]
        status = "ok" if (rc == expect and not bad) else "FAIL"
        if rc != expect or bad:
            ok = False
        rules = sorted({r for _, r, _ in res["red"] + res["warn"]})
        print("selftest: %-34s expect=%d got=%d [%s] rules=%s"
              % (label[:34], expect, rc, status, ",".join(rules[:4]) or "-"))
        if rc != expect or bad:
            for b, r, d in res["red"]:
                print("           RED [%s] %s" % (r, d))
            for b, r, d in res["warn"]:
                print("           WARN [%s] %s" % (r, d))
        return res

    try:
        # 正例：干净补丁（prep/feat/fix 分离 + 测试环境 + 原代码定位 + 改了什么 + 测试结果 + 回退）
        run_case("positive-clean", GOOD_PATCH, expect=0)

        # 阴性对照（坏值必红）
        run_case("neg1-prep-feat-mix", _patch(
            "[PATCH] drm/msm: foo: rename the bar macro",
            "This is a purely mechanical rename, and it also adds support for\nthe new sysfs knob bar_knob.  Tested on sm8750 board, v7.3.6,\n"
            "$ make ARCH=arm64 dtbs_check rc=0.  foo.c:12 bar_probe().\n"
            "Rollback: revert the commit.", DIFF_MECH_RENAME), expect=1)

        run_case("neg2-prep-fix-mix", _patch(
            "[PATCH] drm/msm: foo: clean up bar handling",
            "Purely mechanical cleanup of the bar handling, no functional change.\n"
            "Fixes: 123456789abc (\"drm/msm: foo: add bar\")\n", DIFF_MECH_RENAME), expect=1)

        run_case("neg3-feat-fix-mix", _patch(
            "[PATCH] drm/msm: foo: add support for the bar knob",
            "Add the bar knob for boards that need it.\n"
            "Fixes: 123456789abc (\"drm/msm: foo: add bar\")\n"
            "$ make ARCH=arm64 dtbs_check rc=0 on the sm8750 board, v7.3.6.\n"
            "foo_probe() in drivers/gpu/drm/msm/foo.c:12.  Rollback: revert.\n",
            DIFF_DRIVER), expect=1)

        run_case("neg4-prep-diff-interface", _patch(
            "[PATCH] drm/msm: foo: rename the bar macro",
            "Purely mechanical rename, no functional change.\n"
            "drivers/gpu/drm/msm/foo.c:1 FOO_BAR.  Tested on sm8750 board\n"
            "v7.3.6: $ make ARCH=arm64 dtbs_check rc=0.  Rollback: revert.\n",
            DIFF_INTERFACE_ADD), expect=1)

        run_case("neg5-local-path", _patch(
            "[PATCH] arm64: dts: qcom: sm8750: describe the bar node",
            "Describe the bar node for the board.\n"
            "Test environment: sm8750 board, v7.3.6, arm64 defconfig, "
            "$ make ARCH=arm64 dtbs_check rc=0.  sm8750.dtsi:12 bar@1000.\n"
            "Rollback: revert.\n" + "See also patches/local/elden-dts-v13-20261209.\n",
            DIFF_DRIVER), expect=1)

        run_case("neg6-local-config", _patch(
            "[PATCH] drm/msm: foo: fix the bar probe",
            "foo_probe() in drivers/gpu/drm/msm/foo.c:123 fails with the local\n"
            "config.elden enabled.  Use devm_regulator_get_enable() as baz does.\n"
            "Test environment: v7.3.6 arm64 defconfig, $ make ARCH=arm64 dtbs_check rc=0.\n"
            "Rollback: revert.\n", DIFF_DRIVER), expect=1)

        run_case("neg7-home-path", _patch(
            "[PATCH] drm/msm: foo: describe the bar reset",
            "See /home/xuqianhui/elden-cache/src/geekidos-linux for the tree.\n"
            "foo_probe() at drivers/gpu/drm/msm/foo.c:12.  Test environment: v7.3.6,\n"
            "$ make ARCH=arm64 dtbs_check rc=0.  Rollback: revert.\n",
            DIFF_DRIVER), expect=1)

        run_case("neg8-private-product-diff", _patch(
            "[PATCH] drm/msm: foo: handle the bar quirk",
            "foo_probe() in drivers/gpu/drm/msm/foo.c:12 needs a quirk.\n"
            "Test environment: v7.3.6 arm64 defconfig, $ make ARCH=arm64 dtbs_check rc=0.\n"
            "Rollback: revert.\n",
            "diff --git a/drivers/gpu/drm/msm/foo.c b/drivers/gpu/drm/msm/foo.c\n"
            "--- a/drivers/gpu/drm/msm/foo.c\n+++ b/drivers/gpu/drm/msm/foo.c\n"
            "@@ -1,2 +1,3 @@\n"
            "+	/* Redmi K90 needs this quirk */\n"
            " 	return 0;\n"), expect=1)

        run_case("neg9-non-upstream-fixture", _patch(
            "[PATCH] drm/msm: foo: describe the bar node",
            "Describe the bar node on the sm8750 board; foo.c:12 bar_probe().\n"
            "Test environment: v7.3.6 arm64 defconfig, $ make ARCH=arm64 dtbs_check rc=0.\n"
            "Rollback: revert.\n",
            "diff --git a/out/foo.log b/out/foo.log\nnew file mode 100644\n"
            "--- /dev/null\n+++ b/out/foo.log\n@@ -0,0 +1 @@\n+log line\n"), expect=1)

        run_case("neg10-parrot-quote", _patch(
            "[PATCH] drm/msm: mdss: describe the second reset",
            "As Konrad said, \"this is not how the hardware block reset group should be described\"\n"
            "so describe both resets.  foo_probe() in drivers/gpu/drm/msm/foo.c:12.\n"
            "Test environment: v7.3.6 arm64 defconfig, $ make ARCH=arm64 dtbs_check rc=0.\n"
            "Rollback: revert.\n", DIFF_DRIVER), expect=1)

        run_case("neg11-parrot-reviewer", _patch(
            "[PATCH] drm/msm: mdss: describe the second reset",
            "restrict such properties per each variants and send the fixes in one bundle\n"
            "is what we do here; foo_probe() drivers/gpu/drm/msm/foo.c:12.\n"
            "Test environment: v7.3.6 arm64 defconfig, $ make ARCH=arm64 dtbs_check rc=0.\n"
            "Rollback: revert.\n", DIFF_DRIVER), expect=1,
            reviewer=mk("reviewer.eml",
                        "From: Maint <maint@example.org>\n"
                        "Subject: Re: [PATCH] mdss\n"
                        "Message-ID: <abc@example.org>\n\n"
                        "Please restrict such properties per each variants and send the\n"
                        "fixes in one bundle next time.\n"))

        run_case("neg12-assertion-no-data", _patch(
            "[PATCH] drm/msm: foo: fix the bar lookup",
            "The regulator lookup now uses the non-optional call.  This works and\n"
            "passes all tests.  Rollback: revert the commit.\n", DIFF_DRIVER), expect=1)

        run_case("neg13-unpublished-claim", _patch(
            "[PATCH] drm/msm: foo: fix the bar lookup",
            "The regulator lookup now uses the non-optional call.  This change is\n"
            "already merged upstream.  Rollback: revert the commit.\n", DIFF_DRIVER), expect=1)

        run_case("neg14-unpublished-future", _patch(
            "[PATCH] drm/msm: foo: fix the bar lookup",
            "The regulator lookup now uses the non-optional call.  The follow up\n"
            "fix will be sent next week.  Rollback: revert the commit.\n", DIFF_DRIVER),
            expect=1)

        run_case("neg15-empty-message", _patch("[PATCH] drm/msm: foo: fix", "", DIFF_DRIVER),
                 expect=1)

        # 空夹具：无补丁不得 PASS（rc=2，不是 0）
        empty = os.path.join(tmp, "empty-series")
        os.makedirs(empty, exist_ok=True)
        p = subprocess.run([sys.executable, os.path.abspath(__file__), "--series", empty],
                           capture_output=True, text=True)
        got = p.returncode
        status = "ok" if (got == 2 and "VERDICT: GREEN" not in p.stdout) else "FAIL"
        if status == "FAIL":
            ok = False
        print("selftest: %-34s expect=2 got=%d [%s] (空夹具不得 PASS)" % ("neg16-empty-series", got, status))

        # 叙述项缺项：默认 warn（rc=2），--strict-narrative 判红（rc=1）
        thin = _patch("[PATCH] drm/msm: foo: fix the bar lookup",
                      "foo_probe() in drivers/gpu/drm/msm/foo.c:123 now uses\ndevm_regulator_get_enable().\n",
                      DIFF_DRIVER)
        run_case("neg17-narrative-missing-warn", thin, expect=2)
        run_case("neg18-narrative-missing-strict", thin, expect=1, strict=True)

        # 可选询问条款：声明框架解决不了但没问形状 ⇒ warn
        lim = _patch("[PATCH] drm/msm: foo: describe the bar node",
                     "The existing framework cannot express this board binding,\n"
                     "so add it here.  foo_probe() drivers/gpu/drm/msm/foo.c:12.\n"
                     "Test environment: v7.3.6 arm64 defconfig, $ make ARCH=arm64 dtbs_check rc=0.\n"
                     "Rollback: revert.\n", DIFF_DRIVER)
        run_case("neg19-framework-question-warn", lim, expect=2)

        # 正例（带问形状段）：应绿
        lim_q = _patch("[PATCH] drm/msm: foo: describe the bar node",
                       "The existing framework cannot express this board binding.\n"
                       "RFC: what shape should this property take upstream?\n"
                       "foo_probe() drivers/gpu/drm/msm/foo.c:12.\n"
                       "Test environment: v7.3.6 arm64 defconfig, $ make ARCH=arm64 dtbs_check rc=0.\n"
                       "Rollback: revert.\n", DIFF_DRIVER)
        run_case("positive-framework-asked", lim_q, expect=0)

        # 正例：prep 重构（新抽象 + 「no functional change for existing I2C devices」）不得假红
        run_case("positive-prep-refactor", _patch(
            "[PATCH] drm/msm: foo: add transport ops abstraction",
            "Move the register read into a transport ops structure selected by\n"
            "the bus probe, keeping the existing I2C path in foo_i2c_read().\n"
            "No functional change for existing I2C devices.\n"
            "Test environment: sm8750 board, v7.3.6 arm64 defconfig,\n"
            "$ make ARCH=arm64 dtbs_check rc=0.  drivers/gpu/drm/msm/foo.c:12.\n"
            "Rollback: revert the commit.\n",
            "diff --git a/drivers/gpu/drm/msm/foo.c b/drivers/gpu/drm/msm/foo.c\n"
            "--- a/drivers/gpu/drm/msm/foo.c\n+++ b/drivers/gpu/drm/msm/foo.c\n"
            "@@ -1,3 +1,8 @@\n+struct foo_ops { int (*read)(void); };\n"
            "+static int foo_i2c_read(void)\n+{\n+\tif (foo_busy())\n+\t\treturn -EBUSY;\n+\treturn 0;\n+}\n"
            " int foo_probe(void)\n {\n "
         ), expect=0, forbid=("mix-prep-feat",))

        # 正例：「add missing X」+ Fixes: 是修不是新能力（不得 mix-feat-fix）
        run_case("positive-fixes-missing", _patch(
            "[PATCH] coresight: ctcu: add missing MODULE_DEVICE_TABLE",
            "The driver can be built as a module but carries no MODULE_DEVICE_TABLE,\n"
            "so ctcu_match_table is never used to build the module alias list.\n"
            "Add the missing table next to ctcu_match_table.\n"
            "Test environment: v7.3.6 arm64 defconfig, $ make ARCH=arm64 modules rc=0.\n"
            "Rollback: revert.\n"
            "Fixes: 123456789abc (\"coresight: ctcu: add clock controller support\")\n",
            DIFF_DRIVER), expect=0, forbid=("mix-feat-fix",))

        # 多枚系列：fix 在前 cleanup 在后 + cover 继承测试证据 ⇒ 绿
        fixp = mk("series-0002.patch", GOOD_PATCH)
        prepp = mk("series-0003.patch", _patch(
            "[PATCH] drm/msm: foo: rename the bar macro",
            "Purely mechanical rename of FOO_BAR to FOO_BAR_REG;\n"
            "drivers/gpu/drm/msm/foo.c:1 FOO_BAR.\n", DIFF_MECH_RENAME))
        covp = mk("series-0000-cover-letter.patch", _patch(
            "[PATCH 0/2] drm/msm: foo: bar lookup fix",
            "Test environment: sm8750 board, v7.3.6, arm64 defconfig.\n"
            "$ make ARCH=arm64 dtbs_check rc=0; two playbacks returned 0.\n"
            "Rollback: revert the two commits.", ""))
        run_case("positive-series-cover", expect=0, extra=[covp, fixp, prepp])
        run_case("neg20-series-order", expect=2, extra=[covp, prepp, fixp])

        # 正例：cover 里引维护者原话并回答（回答语境）不得判 parrot
        anscov = mk("answercov-0000-cover-letter.patch", _patch(
            "[PATCH v2 0/1] drm/msm: foo: fix the bar lookup",
            "Rob wrote on 2026-12-10:\n"
            "> the regulator lookup should use the non-optional call on boards\n"
            "> that leave the rail out of the device tree\n"
            "The rail is now requested with devm_regulator_get_enable(), so a\n"
            "board without it gets the dummy regulator.\n"
            "Test environment: sm8750 board, v7.3.6, arm64 defconfig.\n"
            "$ make ARCH=arm64 dtbs_check rc=0 and two playbacks returned 0.\n"
            "Rollback: revert the commit.", ""))
        good2 = mk("answercov-0001-fix.patch", GOOD_PATCH)
        run_case("positive-cover-quote-answered", expect=0, extra=[anscov, good2],
                 forbid=("parrot-quote",))

        # 叙述项：正文没有改动/意图动词 ⇒ narr-what-changed warn（不判红）
        run_case("neg21-what-changed-no-verb", _patch(
            "[PATCH] drm/msm: foo: bar",
            "The file is in the tree and this is the situation there.\n"
            "drivers/gpu/drm/msm/foo.c:12 foo_probe().\n"
            "Test environment: v7.3.6 arm64 defconfig, dtbs_check rc=0.\n"
            "Rollback: revert.\n", DIFF_DRIVER), expect=2)
    finally:
        shutil.rmtree(tmp, ignore_errors=True)

    print("selftest:", "PASS" if ok else "FAIL")
    return 0 if ok else 1


# ---------------------------------------------------------------- 入口
def main(argv):
    ap = argparse.ArgumentParser(add_help=False)
    ap.add_argument("--series", help="系列目录（根 *.patch 优先，空则回退 series/*.patch）")
    ap.add_argument("--patch", action="append", default=[], help="单枚补丁（可多次）")
    ap.add_argument("--name", default="", help="系列名（--patch 模式用）")
    ap.add_argument("--reviewer", help="维护者原信（开逐字复述检测）")
    ap.add_argument("--strict-narrative", action="store_true", help="必填叙述项缺项判红")
    ap.add_argument("--selftest", "--self-test", action="store_true", dest="selftest")
    ap.add_argument("-h", "--help", action="store_true")
    a, rest = ap.parse_known_args(argv[1:])
    if a.help:
        print(__doc__)
        return 0
    if a.selftest:
        return selftest()

    paths = list(a.patch)
    name = a.name
    if a.series:
        if not os.path.isdir(a.series):
            print("ERROR: series 目录不存在：%s" % a.series)
            return 2
        found = discover(a.series)
        if not found:
            print("ERROR: %s 里没有 *.patch（也没有 series/*.patch）" % a.series)
            return 2
        paths = found + [p for p in paths if p not in found]
        name = name or os.path.basename(os.path.normpath(a.series))
    if not paths:
        print("ERROR: 没给 --series 或 --patch")
        return 2
    missing = [p for p in paths if not os.path.isfile(p)]
    if missing:
        print("ERROR: 补丁不存在：%s" % ", ".join(missing))
        return 2
    if not name:
        name = os.path.basename(os.path.dirname(os.path.abspath(paths[0]))) or "patches"
    reviewer = a.reviewer
    if not reviewer and a.series:
        for cand in ("REVIEWER.txt", "reviewer.txt", "reviewer.eml"):
            c = os.path.join(a.series, cand)
            if os.path.isfile(c):
                reviewer = c
                break
    if a.reviewer and not os.path.isfile(a.reviewer):
        print("ERROR: --reviewer 文件不存在：%s" % a.reviewer)
        return 2
    res = check_series(paths, name, reviewer=reviewer,
                       strict_narrative=a.strict_narrative)
    print_result(res, name)
    return rc_of(res)


if __name__ == "__main__":
    sys.exit(main(sys.argv))
