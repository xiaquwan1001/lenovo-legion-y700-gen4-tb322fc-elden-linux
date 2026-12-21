#!/usr/bin/env python3
# gate-upstream-series.py — 主线 Linux 上游化验收门禁（L/G 可机械检查项）
# 三态退出码 0=PASS / 1=FAIL / 2=SKIP（--selftest / --checklist）
"""gate-upstream-series.py — 主线 Linux 内核上游化验收门禁（L/G 机械可检项，2026-12-19）。

为什么有这个：`droidloom/archive/20261219-denial-line/denial-mainline-lessons-20261219.md` §2（L1–L10）+ §2.1（G1–G16）
把主线 `Documentation/` 的成文规则逐条核验完了，但其中**可机械检查**的条目当时只写在
报告里、没有可复跑的门：换个人、换一轮就靠手抄，漏检（例如 25 枚 series 一次投、
新 binding 缺双许可、binding 与 driver 混提）不会有任何东西响。本脚本把这些项固化成
一条命令，其余不可机检项收敛成 `--checklist` 一页人工清单（不允许把未知装成 PASS）。

主线条目 → 本脚本检查：
  提交形态/风格
    L1  一逻辑一 patch（可机检面）：binding 独立且排在 driver 之前；DTS 置于系列末尾；
        defconfig 不与 driver/DTS 混提（WARN）；binding/DTS 与 driver 混枚 → FAIL/WARN
    L2List  逐枚 `checkpatch.pl --no-tree --strict`：ERROR=0，WARNING 逐条列出
    G6  `Fixes:` 标签格式（≥12 位 hash + ("标题")）；疑似修复无 Fixes → WARN
    G7  backport：检出 `(cherry picked from commit <sha>)` 记 PASS；疑似 backport 无此痕迹 → WARN
    G8  系列一次 ≤15 枚；多枚必须有 cover letter
    G9  多枚系列必须有 `base-commit:` trailer（`git format-patch --base=auto`）
  署名 / AI 规则
    L10 每枚非 cover 补丁必须有 `Signed-off-by:`
    G4  `Signed-off-by:` 由 AI/agent 身份填写 → FAIL（`coding-assistants.rst:34-41`）；
        检出 AI 标识/披露 → 按 `generated-content.rst:72-83` 要求 cover/changelog 披露
        （AI 标识用词边界/显式名字，不误伤 `Co-developed-by` 的 gmail/maintainer 与 `Ai Zhang`）
  DT / binding
    L1  binding 拆分与顺序（见上）
    G2  新 binding（`Documentation/devicetree/bindings/**.yaml`）必须双许可
        `GPL-2.0-only OR BSD-2-Clause`（精确匹配 OR，不接受 AND）
    G10 binding patch subject：`dt-bindings:` 前缀、≤80 字符、避免 Documentation/doc/YAML/binding（WARN）
    L3/G1/G3  `--dt-checks` 时在 `--tree`（须已含该系列改动的工作树/已应用状态）内跑
        `make dt_binding_check` 与 `CHECK_DTBS=1`（树存在且有 dtc/make 才跑；
        否则诚实 SKIP，绝不判 PASS）。`.dts` 直接映射同名 dtb，`.dtsi` 按 BOARD_DTBS 映射到
        板级 dtb；dtbs_check 前先 `make defconfig` 建 `.config`；默认不加 `W=1`
  Kconfig / 收件人
    G13 新增 Kconfig 选项必须有 help 文本（只机检 help；菜单顺序/default 见 --checklist）
    G14 `scripts/get_maintainer.pl` 收件人提示（改动含 DT 路径时校验 devicetree 列表；WARN/SKIP）

不在本脚本（人工）：`--checklist` 打印 L5/L6/L7/L8/L9、G5/G11/G12/G15/G16 等，逐条带
主线 `Documentation/` 依据与核对问题。另：L4 的 module_param 文档化、G3 的 dt-check-style
strict 面、L2 的 WARNING「逐条 justification」、G13 的菜单/default 规则也未机检。

用法:
  kernel/upstream/scripts/gate-upstream-series.py <系列目录|*.patch...> [--tree <主线树>]
  kernel/upstream/scripts/gate-upstream-series.py --range <rev-range> --tree <git 树>
      [--checkpatch <checkpatch.pl>] [--no-maintainer] [--dt-checks]
      [--dtc <dtc>] [--dt-obj <dir>] [--arch arm64] [--cross-compile <prefix>]
      [--dt-w1] [--dt-baseline N] [--dt-timeout S] [--jobs N]
  kernel/upstream/scripts/gate-upstream-series.py --checklist
  kernel/upstream/scripts/gate-upstream-series.py --selftest

退出码（三态，按本仓 gate 约定；SKIP 不是 PASS）:
  0 = PASS：没有 FAIL；标 `[SKIP]` 的项**未核**（原因逐条打印，不计 PASS）
  1 = FAIL：至少一项 FAIL（逐条列出）
  2 = SKIP / 未判定：输入为空（无补丁）、核心工具缺失（checkpatch.pl / perl / git）、
      用法错、或 `--dt-checks` 显式请求但树/dtc 缺失 —— 不出 PASS 结论

约束：不联网；不碰设备；不 git commit；不写仓库文件（selftest 只在临时目录造夹具）；
不修改现有门禁行为。复用：主线树自带 `scripts/checkpatch.pl` / `scripts/get_maintainer.pl`
/ `make dt_binding_check` / `make CHECK_DTBS=1`；dt make 走 build-slot（与既有 gate-upstream-dtbs 同口径）。
"""
import argparse
import os
import re
import shutil
import subprocess
import sys
import tempfile

DEFAULT_TREE = os.environ.get("MAINLINE_TREE") or os.path.expanduser("~/src/qcom-for-next")

EXIT_PASS, EXIT_FAIL, EXIT_SKIP = 0, 1, 2

# AI 标识强判据：显式 AI 厂牌/模型/域/粘连词（`CodexBot` 等），可在 author/trailer/正文任意面判定。
# 裸 `claude|gemini|codex` 另行处理：只在搭配 AI 厂牌域（anthropic.com/openai.com/gemini.google.com…）
# 或 agent/bot/assistant/model 上下文时才算，避免误伤 `Claude Dubois` / `Gemini Liu` 与主线 `gemini` 平台名。
AI_IDENT_RE = re.compile(
    r"(?i)(?:\bchatgpt\b|\bgpt-?\d[\w.-]*|\bopenai\b|\banthropic\b|\bcopilot\b|"
    r"\bdeepseek\b|\bllm\b|\bcodexbot\b|"
    r"\b(?:claude|gemini|codex)[-_ ]?(?:bot|agent|assistant|model)\b|"
    r"\bai[- ](?:agent|assistant|model|tool)\b|"
    r"\b(?:ai|a\.?i\.?)\s+(?:agent|assistant|model)\b|"
    r"anthropic\.com|openai\.com|gemini\.google\.com|claude\.ai|chatgpt\.com)")
AI_NAME_RE = re.compile(r"(?i)\b(?:claude|gemini|codex)\b")
AI_NAME_CONTEXT_RE = re.compile(r"(?i)\b(?:agent|bot|assistant|model|llm|ai)\b")
# trailer 里 display name 恰为单 token 模型名（`Claude <x@y>`）时判 AI 自加，不依赖域/上下文。
AI_SINGLE_NAME_RE = re.compile(r"(?i)^(?:claude|gemini|codex)(?:[-_ ]?\d+(?:\.\d+)?)?$")


def has_ai_ident(text, strong_only=False):
    """AI 身份/标识判据。strong_only=True（正文面）只认强标识，避免平台名/人名误伤。"""
    if not text:
        return False
    if AI_IDENT_RE.search(text):
        return True
    if strong_only:
        return False
    return bool(AI_NAME_RE.search(text) and AI_NAME_CONTEXT_RE.search(text))
AI_DISCLOSURE_RE = re.compile(
    r"(?i)(\bai[- ]?assist(?:ed|ance)?\b|\bassisted[- ]by\b|\bgenerated (?:with|by)\b|"
    r"\bprepared (?:with|by)\b|\bllm coding\b|\bai tools?\b|\bai[- ]?generated\b|"
    r"\bwritten (?:with|by)\s+(?:an?\s+)?(?:ai|llm)\b)")

# G2：新 binding 的双许可必须是 `OR`（不允许 `AND`），允许外层括号。
DUAL_LICENSE_RE = re.compile(
    r"(?i)^\(?(?:GPL-2\.0-only\s+OR\s+BSD-2-Clause|BSD-2-Clause\s+OR\s+GPL-2\.0-only)\)?$")

# 改 .dtsi 时实际受影响的板级 dtb（与 kernel/upstream/scripts/gate-upstream-dtbs.sh:53 同口径）。
BOARD_DTBS = {"arm64": ("qcom/sm8750-lenovo-elden.dtb",)}

TRAILER_KEYS = (
    "Signed-off-by", "Co-developed-by", "Reviewed-by", "Tested-by", "Acked-by",
    "Reported-by", "Suggested-by", "Helped-by", "Assisted-by", "Fixes",
    "Cc", "Link", "Closes", "Bug", "Fixes",
)

DIFF_GIT_RE = re.compile(r"^diff --git a/(.*) b/(.*)$")
SPDX_RE = re.compile(r"^\s*#\s*SPDX-License-Identifier:\s*(.+?)\s*$")
NEW_BINDING_RE = re.compile(r"^Documentation/devicetree/bindings/.*\.(?:yaml|json)$")
DT_BINDINGS_RE = re.compile(r"^(?:Documentation/devicetree/bindings/|include/dt-bindings/)")
DTS_RE = re.compile(r"^arch/[^/]+/boot/dts/")
DEFCONFIG_RE = re.compile(r"^arch/[^/]+/configs/")


class Outcomes:
    """收集每条检查结果；三态结论只由 FAIL / 核心 SKIP 决定。"""

    def __init__(self):
        self.items = []          # (level, tags, message, details)
        self.core_skips = 0

    def add(self, level, tags, message, details=None):
        self.items.append((level, tags, message, list(details or [])))

    def pas(self, tags, message, details=None):
        self.add("PASS", tags, message, details)

    def fail(self, tags, message, details=None):
        self.add("FAIL", tags, message, details)

    def warn(self, tags, message, details=None):
        self.add("WARN", tags, message, details)

    def skip(self, tags, message, details=None, core=False):
        """core=True 时表示核心工具/输入缺失（整体 rc=2，不给 PASS）。"""
        if core:
            self.core_skips += 1
        self.add("SKIP", tags, message, details)

    def na(self, tags, message, details=None):
        self.add("N/A", tags, message, details)

    def counts(self):
        c = {"PASS": 0, "FAIL": 0, "WARN": 0, "SKIP": 0, "N/A": 0}
        for level, _, _, _ in self.items:
            c[level] += 1
        return c

    def render(self):
        for level, tags, message, details in self.items:
            print(f"[{level}] {tags} {message}")
            for d in details:
                print(f"       {d}")
        c = self.counts()
        print("-" * 64)
        print(f"== 汇总: PASS={c['PASS']} FAIL={c['FAIL']} WARN={c['WARN']} "
              f"SKIP={c['SKIP']} N/A={c['N/A']}（SKIP=未核，不计 PASS）")
        return c

    def verdict(self, counts):
        if counts["FAIL"]:
            print("VERDICT: FAIL")
            return EXIT_FAIL
        if self.core_skips or counts["PASS"] == 0:
            print("VERDICT: SKIP（输入/环境不满足，未核项见上，不给 PASS）")
            return EXIT_SKIP
        if counts["SKIP"]:
            print(f"VERDICT: PASS（含 SKIP 未核项 {counts['SKIP']} 条，见上）")
        else:
            print("VERDICT: PASS")
        return EXIT_PASS


class Patch:
    def __init__(self, label, path, text):
        self.label = label
        self.path = path
        self.text = text
        self.raw_subject = ""
        self.author = ""
        self.subject = ""
        self.message = ""
        self.body_lines = []
        self.trailers = []       # [(key, value)]
        self.files = []          # [{"path","new","deleted","lines"}]
        self.is_cover = False

    def has_path(self, pred):
        return any(pred(f["path"]) for f in self.files)

    def paths(self):
        return [f["path"] for f in self.files]


def _header_block(lines):
    """返回 (headers dict, body_start_index)；处理折行头部。"""
    headers = {}
    body_start = 0
    i = 0
    while i < len(lines):
        ln = lines[i]
        if ln == "":
            body_start = i + 1
            break
        m = re.match(r"^([A-Za-z][A-Za-z0-9-]*):\s*(.*)$", ln)
        if m:
            key, val = m.group(1), m.group(2).strip()
            j = i + 1
            while j < len(lines) and lines[j][:1] in (" ", "\t"):
                val += " " + lines[j].strip()
                j += 1
            headers[key] = val
            i = j
            continue
        i += 1
    else:
        body_start = len(lines)
    if body_start == 0 and lines and not lines[0].startswith("From "):
        # 没有邮件头的裸补丁（缺 Subject/From，格式检查会判红）
        body_start = 0
    return headers, body_start


def parse_patch(label, path, text):
    p = Patch(label, path, text)
    lines = text.splitlines()
    headers, body_start = _header_block(lines)

    # 第一个单独的 `---` 行 = commit message 与 diffstat/diff 的分界（cover letter 可能没有）
    sep = None
    for i in range(body_start, len(lines)):
        if lines[i] == "---":
            sep = i
            break
    msg_end = sep if sep is not None else len(lines)
    p.raw_subject = headers.get("Subject", "")
    m = re.match(r"^(?:\[[^\]]*\]\s*)*(.*)$", p.raw_subject)
    p.subject = m.group(1).strip() if m else ""
    p.author = headers.get("From", "")
    p.body_lines = lines[body_start:msg_end]
    p.message = "\n".join(p.body_lines)

    # 识别 cover letter：文件名 0000-* 或 Subject 里 `[PATCH ... 0/N]`
    base = os.path.basename(path) if path else ""
    if base.startswith("0000") or re.match(r"^\[(?:RFC\s+)?[^\]]*\b0/\d+\]", p.raw_subject):
        p.is_cover = True
    if p.is_cover and not p.raw_subject and base.startswith("0000"):
        p.is_cover = True

    # trailer 块：从 body 末尾起，取形如 `Key: value` 的行（含折行续行）
    block = []
    started = False
    for ln in reversed(p.body_lines):
        if not started:
            if ln.strip() == "":
                continue
            if re.match(r"^[A-Z][A-Za-z-]*:\s+", ln):
                started = True
                block.append(ln)
            else:
                break
        else:
            if ln.strip() == "":
                break
            if ln[:1] in (" ", "\t"):
                if block:
                    block[-1] = ln.strip() + " " + block[-1]
            elif re.match(r"^[A-Z][A-Za-z-]*:\s+", ln):
                block.append(ln)
            else:
                break
    for ln in reversed(block):
        m = re.match(r"^([A-Za-z][A-Za-z0-9-]*):\s*(.*)$", ln)
        if m and m.group(1) in TRAILER_KEYS:
            p.trailers.append((m.group(1), m.group(2).strip()))

    # diff 解析
    cur = None
    for ln in lines:
        m = DIFF_GIT_RE.match(ln)
        if m:
            cur = {"path": m.group(2), "new": False, "deleted": False, "lines": []}
            p.files.append(cur)
            continue
        if cur is None:
            continue
        if ln.startswith("new file mode"):
            cur["new"] = True
        elif ln.startswith("deleted file mode"):
            cur["deleted"] = True
        cur["lines"].append(ln)
    return p


def added_lines(f):
    """文件 diff 里真正新增的行（去掉 `+++` 头）。"""
    return [ln[1:] for ln in f["lines"] if ln.startswith("+") and not ln.startswith("+++")]


def diff_content_lines(f):
    """hunk 内带前缀的行：[(prefix, content)]；prefix ∈ {'+','-',' '}。"""
    out = []
    in_hunk = False
    for ln in f["lines"]:
        if ln.startswith("@@"):
            in_hunk = True
            continue
        if not in_hunk:
            continue
        if ln.startswith(("---", "+++", "\\")):
            continue
        if ln[:1] in ("+", "-", " "):
            out.append((ln[0], ln[1:]))
        elif ln == "":
            out.append((" ", ""))
    return out


def is_driver_path(path):
    if path.startswith(("drivers/", "sound/", "fs/", "net/", "block/", "crypto/",
                        "security/", "io_uring/")):
        return True
    if re.match(r"^arch/[^/]+/(?!boot/dts/|configs/)", path):
        return True
    return False


def load_patches(args, out):
    """返回 (list[Patch], mode)；mode ∈ {'files','range'}；空输入返回 ([], mode)。"""
    if args.range_:
        if not os.path.isdir(args.tree or ""):
            out.skip("输入", f"--range 需要 --tree 指向 git 树，但 {args.tree!r} 不存在", core=True)
            return [], "range"
        if not shutil.which("git"):
            out.skip("输入", "环境缺 git，无法展开 --range（未核）", core=True)
            return [], "range"
        try:
            r = subprocess.run(["git", "-C", args.tree, "rev-list", "--reverse", args.range_],
                               capture_output=True, text=True, timeout=60)
        except (OSError, subprocess.TimeoutExpired) as e:
            out.skip("输入", f"--range 展开失败：{e}", core=True)
            return [], "range"
        if r.returncode != 0 or not r.stdout.strip():
            out.skip("输入", f"--range {args.range_} 取不到提交：{r.stderr.strip()}",
                     core=True)
            return [], "range"
        patches = []
        for sha in r.stdout.split():
            rr = subprocess.run(["git", "-C", args.tree, "format-patch", "-1", "--stdout", sha],
                                capture_output=True, text=True, timeout=60)
            if rr.returncode != 0:
                out.skip("输入", f"git format-patch -1 --stdout {sha[:12]} 失败：{rr.stderr.strip()}",
                         core=True)
                return [], "range"
            patches.append(parse_patch(sha[:12], None, rr.stdout))
        return patches, "range"

    files = []
    for item in args.patches:
        if os.path.isdir(item):
            for name in sorted(os.listdir(item)):
                if name.endswith(".patch"):
                    files.append(os.path.join(item, name))
        elif os.path.isfile(item):
            files.append(item)
        else:
            out.skip("输入", f"路径不存在：{item}（未核，不给 PASS）", core=True)
    files.sort(key=lambda p: os.path.basename(p))
    patches = []
    for f in files:
        try:
            with open(f, encoding="utf-8", errors="replace") as fh:
                text = fh.read()
        except OSError as e:
            out.skip("输入", f"读不了补丁 {f}：{e}", core=True)
            continue
        patches.append(parse_patch(os.path.basename(f), f, text))
    return patches, "files"


# ---------------------------------------------------------------- 各项检查

def check_format(patches, out):
    bad = []
    for p in patches:
        if not p.raw_subject:
            bad.append(f"{p.label}: 缺 Subject 头（非 git format-patch 输出？）")
        elif not p.is_cover and not p.files:
            bad.append(f"{p.label}: 无 diff（非补丁？）")
        elif not p.is_cover and not p.author:
            bad.append(f"{p.label}: 缺 From 头（作者缺失）")
    if bad:
        out.fail("L1", f"{len(bad)} 枚补丁形态不完整", bad)
    else:
        out.pas("L1", f"补丁形态：{len(patches)} 枚均可解析（From/Subject/diff 齐）")


def check_sob_and_ai(patches, effectives, out):
    missing = []
    ai_sob = []
    for p in effectives:
        sobs = [v for k, v in p.trailers if k == "Signed-off-by"]
        if not sobs:
            missing.append(f"{p.label}: 无 Signed-off-by（DCO 必需，submitting-patches.rst:396-443）")
        for v in sobs:
            disp = re.sub(r"<[^>]*>", "", v).strip()
            if has_ai_ident(v) or AI_SINGLE_NAME_RE.match(disp):
                ai_sob.append(f"{p.label}: Signed-off-by: {v} — AI/agent 不得自加 SoB"
                              f"（coding-assistants.rst:34-41）")
    if missing:
        out.fail("L10", f"Signed-off-by：{len(missing)}/{len(effectives)} 枚缺失", missing)
    else:
        out.pas("L10", f"Signed-off-by：{len(effectives)}/{len(effectives)} 枚均有")

    if ai_sob:
        out.fail("G4", f"AI/agent 自加 Signed-off-by：{len(ai_sob)} 处", ai_sob)

    # AI 标识 / 披露义务（cover letter 与所有补丁正文一起看）
    marker = []
    disclosure = []
    for p in patches:
        # marker 扫描面：author + trailers 走完整判据；正文只看强标识（主线 `gemini` 等平台名不误 WARN）
        head_text = "\n".join(([p.author] if p.author else []) +
                              [f"{k}: {v}" for k, v in p.trailers])
        body_text = "\n".join(p.body_lines)
        if has_ai_ident(head_text) or has_ai_ident(body_text, strong_only=True):
            marker.append(p.label)
        if AI_DISCLOSURE_RE.search(p.message or ""):
            disclosure.append(p.label)
    if marker and not disclosure:
        out.warn("G4", f"检出 AI 标识（{','.join(marker)}）但未见披露句；"
                       "generated-content.rst:72-83 要求在 cover letter/changelog 如实披露"
                       "工具/输入/哪些部分/如何测试")
    elif marker or disclosure:
        out.pas("G4", "AI 标识/披露：" +
                (f"检出 {len(marker)} 处且已有披露" if marker else f"已有披露（{','.join(disclosure)}）"))
    else:
        out.na("G4", "未检出 AI 标识或披露句（若用了 AI 工具，披露是成文义务）")


def check_series_shape(patches, effectives, covers, mode, out):
    n = len(effectives)
    if n > 15:
        out.fail("G8", f"系列 {n} 枚 > 15（submitting-patches.rst:196-197：一次最多 ~15 枚）")
    else:
        out.pas("G8", f"系列 {n} 枚 ≤ 15")

    if mode == "range":
        out.warn("G8/G9", "commit 范围模式：cover letter / base-commit trailer 不在 commit 对象里，"
                          "未做机检（format-patch 输出后可复查 --cover-letter --base=auto）")
    else:
        if n > 1 and not covers:
            out.fail("G8", f"多枚系列（{n} 枚）缺 cover letter"
                           "（submitting-patches.rst:865-871：--cover-letter）")
        elif n > 1:
            out.pas("G8", f"cover letter 在位：{', '.join(c.label for c in covers)}")
        else:
            out.na("G8", "单枚补丁无需 cover letter")

        base = None
        for p in patches:
            m = re.search(r"^base-commit:\s*([0-9a-f]{40,})\s*$", p.text, re.M)
            if m:
                base = m.group(1)
                break
        if base:
            out.pas("G9", f"base-commit: {base[:12]}…（submitting-patches.rst:841-889）")
        elif n > 1:
            out.fail("G9", "多枚系列无 base-commit: trailer（git format-patch --base=auto）")
        else:
            out.warn("G9", "单枚补丁未带 base-commit: trailer（非 mainline 基线时用 --base=auto）")


def check_binding_layout(effectives, out):
    binding_idx, driver_idx, dts_idx = [], [], []
    mixed_binding, mixed_dts, defcfg_mix = [], [], []
    for i, p in enumerate(effectives):
        paths = p.paths()
        has_binding = any(DT_BINDINGS_RE.match(x) for x in paths)
        has_driver = any(is_driver_path(x) for x in paths)
        has_dts = any(DTS_RE.match(x) for x in paths)
        has_defcfg = any(DEFCONFIG_RE.match(x) for x in paths)
        if has_binding:
            binding_idx.append(i)
            if has_driver or has_dts:
                mixed_binding.append(f"补丁 #{i + 1} {p.label}：同时改 binding 与 "
                                     f"{'driver ' if has_driver else ''}{'DTS' if has_dts else ''}"
                                     "（binding 必须独立成枚，bindings/submitting-patches.rst:13-16）")
        if has_driver:
            driver_idx.append(i)
        if has_dts:
            dts_idx.append(i)
            if has_driver:
                mixed_dts.append(f"补丁 #{i + 1} {p.label}：同时改 DTS 与 driver（建议拆开）")
        if has_defcfg and (has_driver or has_dts):
            defcfg_mix.append(f"补丁 #{i + 1} {p.label}：同时改 defconfig 与 driver/DTS"
                              "（maintainer-soc.rst:181-183 要求 driver/defconfig/dt 分开）")

    if not (binding_idx or driver_idx or dts_idx or mixed_binding):
        out.na("L1", "系列未触及 binding / DTS / driver 布局")
        return

    if mixed_binding:
        out.fail("L1", f"binding 未拆成独立提交：{len(mixed_binding)} 枚", mixed_binding)
    else:
        if binding_idx:
            first_driver = min(driver_idx) if driver_idx else None
            late = [i for i in binding_idx if first_driver is not None and i > first_driver]
            if late:
                out.fail("L1", "binding 补丁排在 driver 之后（bindings/submitting-patches.rst:57-58："
                               "binding 必须在实现代码之前）",
                         [f"binding 补丁 #{i + 1} {effectives[i].label} 在 driver 补丁 "
                          f"#{first_driver + 1} {effectives[first_driver].label} 之后" for i in late])
            elif driver_idx:
                out.pas("L1", f"binding 独立且位于 driver 之前：binding #{',#'.join(str(i + 1) for i in binding_idx)}"
                              f" < driver #{',#'.join(str(i + 1) for i in driver_idx)}")
            else:
                out.pas("L1", f"binding 拆分为独立提交：{len(binding_idx)} 枚")

    if mixed_dts:
        out.warn("L1", f"DTS 与 driver 混枚：{len(mixed_dts)} 枚", mixed_dts)
    if dts_idx:
        last_non_dts = max((i for i in range(len(effectives)) if i not in dts_idx), default=-1)
        if dts_idx and max(dts_idx) < last_non_dts:
            bad = [i for i in dts_idx if i < last_non_dts]
            out.warn("L1", "DTS 补丁未置于系列末尾（bindings/submitting-patches.rst:68-73："
                           "DTS 单独 posting 或放系列末尾，否则不可 bisect）",
                     [f"DTS 补丁 #{i + 1} {effectives[i].label} 之后还有非 DTS 补丁" for i in bad])
        else:
            out.pas("L1", f"DTS 补丁共 {len(dts_idx)} 枚，位于系列末尾")
    if defcfg_mix:
        out.warn("L1", f"defconfig 与 driver/DTS 混枚：{len(defcfg_mix)} 枚", defcfg_mix)


def check_binding_license(effectives, out):
    fails, passes, na = [], [], 0
    for p in effectives:
        for f in p.files:
            if not NEW_BINDING_RE.match(f["path"]):
                continue
            adds = added_lines(f)
            spdx = [m.group(1) for m in (SPDX_RE.match(l) for l in adds) if m]
            is_new = f["new"] or any(l.startswith("new file mode") for l in f["lines"])
            if not spdx:
                if is_new:
                    fails.append(f"{p.label}: 新 binding {f['path']} 无 SPDX 双许可行"
                                 "（bindings/submitting-patches.rst:47-48）")
                else:
                    na += 1
                continue
            if any(DUAL_LICENSE_RE.match(s.strip()) for s in spdx):
                passes.append(f"{p.label}: {f['path']}")
            else:
                fails.append(f"{p.label}: {f['path']} SPDX 不是 GPL-2.0-only OR BSD-2-Clause"
                             f"（实际：{'; '.join(spdx)}）")
    if fails:
        out.fail("G2", f"binding 双许可不合规：{len(fails)} 处", fails)
    elif passes:
        out.pas("G2", f"binding 双许可合规：{len(passes)} 个 yaml")
    elif na:
        out.na("G2", f"仅改既有 binding 且未新增 SPDX 行（{na} 处，无法从 diff 判定）")
    else:
        out.na("G2", "系列未改 binding")


def check_binding_subject(effectives, out):
    issues, ok = [], 0
    for p in effectives:
        if not p.has_path(lambda x: DT_BINDINGS_RE.match(x)):
            continue
        desc = p.subject
        prob = []
        if not desc.startswith("dt-bindings:"):
            prob.append("缺 `dt-bindings:` 前缀")
        else:
            desc = desc[len("dt-bindings:"):].strip()
            if re.search(r"(?i)\b(Documentation|doc|yaml|binding|bindings)\b", desc):
                prob.append("描述出现禁用词 Documentation/doc/YAML/binding"
                            "（bindings/submitting-patches.rst:23-29）")
        if len(p.subject) > 80:
            prob.append(f"subject 长度 {len(p.subject)} > 80")
        if prob:
            issues.append(f"{p.label}: {'; '.join(prob)} | Subject: {p.subject}")
        else:
            ok += 1
    if issues:
        out.warn("G10", f"binding subject 纪律：{len(issues)} 枚需检查（WARN，非硬拒）", issues)
    elif ok:
        out.pas("G10", f"binding subject 前缀/长度/禁用词合规：{ok} 枚")
    else:
        out.na("G10", "系列未改 binding")


def check_fixes(effectives, out):
    bad, good, missing = [], [], []
    fixlike = re.compile(r"(?i)(^|\s)(fix(es|ed)?|bug|regression)\b")
    for p in effectives:
        fixes = [v for k, v in p.trailers if k == "Fixes"]
        if not fixes:
            if fixlike.search(p.subject) or re.search(r"(?im)^\s*(fixes|this fixes)\b", p.message):
                missing.append(f"{p.label}: Subject: {p.subject}")
            continue
        for v in fixes:
            if re.match(r'^[0-9a-f]{12,40}\s+\("(.+)"\)\s*$', v):
                good.append(f"{p.label}: Fixes: {v}")
            else:
                bad.append(f"{p.label}: Fixes: {v}")
    if bad:
        out.fail("G6", f"Fixes: 标签格式不合规：{len(bad)} 处"
                       "（需 ≥12 位 hash + (\"标题\")，submitting-patches.rst:146-151,604-611）", bad)
    elif good:
        out.pas("G6", f"Fixes: 标签格式合规：{len(good)} 处")
    if missing:
        out.warn("G6", f"疑似修复提交未见 Fixes: 标签：{len(missing)} 枚"
                       "（coding-assistants.rst:66-67）", missing)
    if not (bad or good or missing):
        out.na("G6", "未见 Fixes: 标签或修复类提交")


def check_cherry_pick(patches, out):
    picked, hints = [], []
    for p in patches:
        m = re.findall(r"\(cherry picked from commit ([0-9a-f]{40})\)", p.text)
        if m:
            picked.append(f"{p.label}: cherry picked from {m[0][:12]}…")
    if picked:
        out.pas("G7", f"检出 cherry-pick -x 来源行：{len(picked)} 条", picked)
    for p in patches:
        if re.search(r"\(cherry picked from commit [0-9a-f]{40}\)", p.text):
            continue
        if re.search(r"(?i)\b(backport|backported|stable tree|from upstream|upstream commit)\b",
                     p.message or p.subject):
            hints.append(f"{p.label}: {p.subject}")
    if hints:
        out.warn("G7", f"疑似 backport 未见 cherry-pick -x 来源行：{len(hints)} 枚"
                       "（backporting.rst:73）", hints)
    if not picked and not hints:
        out.na("G7", "无 backport / cherry-pick 痕迹")


def check_kconfig(effectives, out):
    fails, ok = [], 0
    cfg_re = re.compile(r"^\s*(?:menu)?config\s+([A-Za-z0-9_]+)\s*$")
    end_re = re.compile(r"^\s*(?:menu|endmenu|if|endif|choice|endchoice|source|comment)\b")
    for p in effectives:
        for f in p.files:
            base = os.path.basename(f["path"])
            if not base.startswith("Kconfig"):
                continue
            cur, has_help = None, False

            def close(sym, helped):
                nonlocal ok
                if sym is None:
                    return
                if helped:
                    ok += 1
                else:
                    fails.append(f"{p.label}: {f['path']} 新增 config {sym} 缺 help 文本"
                                 "（submit-checklist.rst:28-39）")

            for prefix, content in diff_content_lines(f):
                if prefix == "-":
                    continue
                m = cfg_re.match(content)
                if m and prefix == "+":
                    close(cur, has_help)
                    cur, has_help = m.group(1), False
                    continue
                if m or end_re.match(content):
                    close(cur, has_help)
                    cur, has_help = None, False
                    continue
                if cur is not None and re.match(r"^\s*(?:help|---help---)\s*$", content):
                    has_help = True
            close(cur, has_help)
    if fails:
        out.fail("G13", f"Kconfig 新选项缺 help：{len(fails)} 处", fails)
    elif ok:
        out.pas("G13", f"Kconfig 新选项 help 文本：{ok} 个 config 有")
    else:
        out.na("G13", "系列未新增 Kconfig 选项（菜单顺序/default 规则见 --checklist）")


def _run_checkpatch(checkpatch, effectives, out):
    if not shutil.which("perl"):
        out.skip("L2", "环境缺 perl，checkpatch 未跑（未核，不给 PASS）", core=True)
        return
    if not checkpatch or not os.path.isfile(checkpatch):
        out.skip("L2", f"checkpatch.pl 不可用：{checkpatch or '(未指定)'}（未核，不给 PASS）",
                 core=True)
        return
    total_err = total_warn = 0
    for p in effectives:
        try:
            r = subprocess.run(["perl", checkpatch, "--no-tree", "--strict"],
                               input=p.text, capture_output=True, text=True, timeout=120)
        except (OSError, subprocess.TimeoutExpired) as e:
            out.fail("L2", f"{p.label}: checkpatch 执行失败：{e}")
            continue
        outtxt = (r.stdout or "") + "\n" + (r.stderr or "")
        m = re.search(r"^total:\s*(\d+)\s+errors,\s*(\d+)\s+warnings,\s*(\d+)\s+checks",
                      outtxt, re.M)
        if not m:
            out.fail("L2", f"{p.label}: checkpatch 无 total 汇总行（工具/补丁异常）")
            continue
        err, warn, chk = int(m.group(1)), int(m.group(2)), int(m.group(3))
        total_err += err
        total_warn += warn
        warn_lines = [ln.strip() for ln in outtxt.splitlines() if ln.startswith("WARNING:")]
        err_lines = [ln.strip() for ln in outtxt.splitlines() if ln.startswith("ERROR:")]
        if err:
            out.fail("L2", f"{p.label}: checkpatch ERROR={err} WARNING={warn} CHECK={chk}",
                     err_lines)
        else:
            out.pas("L2", f"{p.label}: checkpatch ERROR=0 WARNING={warn} CHECK={chk}")
        for w in warn_lines:
            out.warn("L2", f"{p.label}: {w}")
    out.add("N/A", "L2", f"checkpatch 合计：ERROR={total_err} WARNING={total_warn}"
                         "（WARNING 逐条见上；需逐条 justification，submitting-patches.rst:201-227）")


def check_get_maintainer(tree, effectives, mode, out, opts):
    if opts.no_maintainer:
        out.skip("G14", "get_maintainer 检查按 --no-maintainer 关闭（未核，不计 PASS）")
        return
    gm = os.path.join(tree or "", "scripts", "get_maintainer.pl")
    if not os.path.isfile(gm):
        out.skip("G14", f"无 scripts/get_maintainer.pl（tree={tree or '(未给)'}）；收件人未核")
        return
    if mode == "range" or not all(p.path for p in effectives):
        out.skip("G14", "commit 范围模式无补丁文件，get_maintainer 未跑（format-patch 输出后复查）")
        return
    if not shutil.which("perl"):
        out.skip("G14", "环境缺 perl，get_maintainer 未跑")
        return
    paths = [os.path.abspath(p.path) for p in effectives if p.path]
    try:
        r = subprocess.run(["perl", gm, "--no-git-fallback", "--no-rolestats"] + paths,
                           cwd=tree, capture_output=True, text=True, timeout=60)
    except (OSError, subprocess.TimeoutExpired) as e:
        out.warn("G14", f"get_maintainer 执行失败：{e}")
        return
    if r.returncode != 0:
        out.warn("G14", f"get_maintainer rc={r.returncode}：{r.stderr.strip()[:200]}")
        return
    recips = [ln.strip() for ln in r.stdout.splitlines()
              if ln.strip() and "@" in ln and not ln.strip().startswith("#")]
    dt_touched = any(p.has_path(lambda x: DT_BINDINGS_RE.match(x) or DTS_RE.match(x))
                     for p in effectives)
    if not recips:
        out.warn("G14", "get_maintainer 无收件人输出（未核）")
        return
    if dt_touched and "devicetree@vger.kernel.org" not in recips:
        out.warn("G14", f"有 DT 改动但 get_maintainer 输出未含 devicetree@vger.kernel.org"
                        "（bindings/submitting-patches.rst:50-55）",
                 [f"收件人（{len(recips)}）：" + ", ".join(recips[:8])])
        return
    out.pas("G14", f"get_maintainer 给出 {len(recips)} 个收件人"
                   + ("（含 devicetree@vger.kernel.org）" if dt_touched else ""),
            ["提示：" + ", ".join(recips[:8]) + (" …" if len(recips) > 8 else "")])


# ---------------------------------------------------------------- DT 检查

def _slot_take(owner, jobs):
    if shutil.which("build-slot"):
        try:
            r = subprocess.run(["build-slot", "take", owner, "--jobs", str(jobs),
                                "--pid", str(os.getpid()), "--quiet"],
                               capture_output=True, text=True, timeout=30)
            if r.returncode == 0 and r.stdout.strip().isdigit():
                return int(r.stdout.strip())
        except (OSError, subprocess.TimeoutExpired):
            pass
    return jobs


def _slot_drop(owner):
    if shutil.which("build-slot"):
        try:
            subprocess.run(["build-slot", "drop", "--owner", owner],
                           capture_output=True, text=True, timeout=30)
        except (OSError, subprocess.TimeoutExpired):
            pass


def _boards_including_dtsi(tree, arch, rel_dtsi):
    """扫 arch/<arch>/boot/dts/**.dts，返回 include 该 .dtsi 的板级 dtb（相对 dts 根）。

    无显式 include 可查（小树/夹具）时返回空，由调用方回落到 BOARD_DTBS。
    """
    dts_root = os.path.join(tree or "", "arch", arch, "boot", "dts")
    if not os.path.isdir(dts_root):
        return []
    want = os.path.normpath(rel_dtsi)
    inc_re = re.compile(r'^\s*#\s*include\s+"([^"]+)"', re.M)
    boards = []
    for dirpath, _dirnames, filenames in os.walk(dts_root):
        board_rel = os.path.relpath(dirpath, dts_root)
        for name in filenames:
            if not name.endswith(".dts"):
                continue
            try:
                with open(os.path.join(dirpath, name), encoding="utf-8",
                          errors="replace") as fh:
                    txt = fh.read()
            except OSError:
                continue
            for inc in inc_re.findall(txt):
                if want in (os.path.normpath(os.path.join(board_rel, inc)),
                            os.path.normpath(inc)):
                    boards.append(os.path.normpath(
                        os.path.join(board_rel, name))[:-len(".dts")] + ".dtb")
                    break
    return sorted(set(boards))


def _dtbs_for_paths(tree, effectives, arch, out):
    """把系列改动的 .dts/.dtsi 映射到受影响的 dtb 目标（相对 arch/<arch>/boot/dts/）。

    `.dtsi` 没有自己的 dtb：先扫树内 include 它的板级 .dts（可多板），找不到再回落
    BOARD_DTBS（与 gate-upstream-dtbs.sh:53 同口径）；树内无对应板级 .dts 源时不猜、交回 skip。
    """
    dtbs, unmapped = [], []
    for p in effectives:
        for f in p.files:
            path = f["path"]
            if not DTS_RE.match(path) or not path.endswith((".dts", ".dtsi")):
                continue
            m = re.match(r"^arch/([^/]+)/boot/dts/(.+)\.dts$", path)
            if m:
                if m.group(1) == arch:
                    dtbs.append(m.group(2) + ".dtb")
                else:
                    unmapped.append(f"{path}（arch={m.group(1)} != --arch={arch}）")
                continue
            m = re.match(r"^arch/([^/]+)/boot/dts/", path)
            if not m or m.group(1) != arch:
                unmapped.append(f"{path}（arch={m.group(1) if m else '?'} != --arch={arch}）")
                continue
            rel_dtsi = path[len(f"arch/{arch}/boot/dts/"):]
            found = _boards_including_dtsi(tree, arch, rel_dtsi)
            mapped = found or BOARD_DTBS.get(arch, ())
            if not found and mapped:
                out.warn("L3", f"{path} 未扫到直接 include 该 .dtsi 的板级 .dts，回落 BOARD_DTBS 映射",
                         [f"arch/{arch}/boot/dts/{d[:-4]}.dts" for d in mapped])
            if not mapped:
                unmapped.append(f"{path}（arch={arch} 无板级 dtb 映射）")
            else:
                dtbs.extend(mapped)
    dtbs = sorted(set(dtbs))
    if unmapped:
        out.warn("L3", f"DT 路径未映射到 --arch={arch} 的 dtbs_check 目标：{len(unmapped)} 处",
                 unmapped)
    missing = [d for d in dtbs if not os.path.isfile(
        os.path.join(tree, "arch", arch, "boot", "dts", d[:-4] + ".dts"))]
    if missing:
        out.warn("L3", "树内无对应 .dts 源，跳过 dtb 目标",
                 [f"arch/{arch}/boot/dts/{d[:-4]}.dts" for d in missing])
        dtbs = [d for d in dtbs if d not in missing]
    return dtbs, bool(unmapped or missing)


def check_dt(tree, effectives, out, opts):
    binding_paths, dt_paths = [], []
    for p in effectives:
        for f in p.files:
            if NEW_BINDING_RE.match(f["path"]):
                binding_paths.append(f["path"])
            elif DTS_RE.match(f["path"]) and f["path"].endswith((".dts", ".dtsi")):
                dt_paths.append(f["path"])
    binding_paths = sorted(set(binding_paths))
    dt_paths = sorted(set(dt_paths))

    if not opts.dt_checks:
        if binding_paths or dt_paths:
            out.skip("L3/G1/G3", "系列触及 binding/DT，但未加 --dt-checks（dt 检查未核；"
                                 "默认不跑内核 make，避免无 build 槽位；投递前应补跑）")
        else:
            out.skip("L3/G1/G3", "dt_binding_check / dtbs_check 未请求（加 --dt-checks 在 --tree 内跑 "
                                 "make；默认不跑内核 make，避免无 build 槽位）；未核，不给 PASS")
        return
    if not binding_paths and not dt_paths:
        out.na("L3/G1/G3", "系列未改 binding / DTS/DTSI，dt 检查不适用")
        return
    if not tree or not os.path.isdir(tree):
        out.skip("L3/G1/G3", f"--tree 不存在（{tree or '(未给)'}），dt 检查未核，不给 PASS",
                 core=True)
        return

    dtc = opts.dtc or "dtc"
    if not (shutil.which(dtc) or (os.path.sep in dtc and os.path.isfile(dtc))):
        out.skip("L3/G1/G3", f"缺 dtc（{dtc}），dt 检查未核，不给 PASS", core=True)
        return
    if not shutil.which("make"):
        out.skip("L3/G1/G3", "缺 make，dt 检查未核，不给 PASS", core=True)
        return

    arch = opts.arch
    cross = opts.cross_compile
    dtbs, partial = _dtbs_for_paths(tree, effectives, arch, out)
    dt_unmapped = bool(dt_paths) and not dtbs
    if dt_unmapped and not binding_paths:
        out.skip("L3", f"DT 改动未映射到 --arch={arch} 的 dtb 目标，dtbs_check 未核，不给 PASS",
                 core=True)
        return

    owner = f"y700-elden:gate-upstream-series-{os.getpid()}"
    jobs = _slot_take(owner, opts.jobs)
    keep_obj = bool(opts.dt_obj)
    if keep_obj:
        obj = os.path.abspath(os.path.expanduser(opts.dt_obj))
        os.makedirs(obj, exist_ok=True)
    else:
        obj = tempfile.mkdtemp(prefix="gate-upstream-series-dt-")
    base = ["make", "-C", tree, f"O={obj}", f"ARCH={arch}",
            f"CROSS_COMPILE={cross}", f"-j{jobs}"]
    try:
        if binding_paths:
            if not shutil.which("dt-doc-validate"):
                out.skip("G1", "缺 dt-doc-validate（dtschema），dt_binding_check 未核，不给 PASS",
                         core=True)
            else:
                cmd = base + ["dt_binding_check"]
                try:
                    r = subprocess.run(cmd, capture_output=True, text=True,
                                       timeout=opts.dt_timeout)
                    tail = (r.stdout + "\n" + r.stderr).splitlines()[-20:]
                    if r.returncode != 0:
                        out.fail("G1", f"make dt_binding_check rc={r.returncode}"
                                        f"（{len(binding_paths)} 个 binding 改动）", tail)
                    else:
                        out.pas("G1", f"make dt_binding_check rc=0（{len(binding_paths)} 个 binding 改动）")
                except subprocess.TimeoutExpired:
                    out.fail("G1", f"make dt_binding_check 超时（{opts.dt_timeout}s）")
        if dt_unmapped:
            # 早退挪到 binding 检查之后：同系列有 binding 时 G1 仍真跑，不整块漏印 G1
            out.skip("L3", f"DT 改动未映射到 --arch={arch} 的 dtb 目标，dtbs_check 未核，不给 PASS",
                     core=True)
            return
        if dtbs:
            # CHECK_DTBS=1 的 dtbs_prepare 链要求 .config（Makefile:898），先 defconfig。
            try:
                rconf = subprocess.run(base + ["defconfig"], capture_output=True, text=True,
                                       timeout=opts.dt_timeout)
            except subprocess.TimeoutExpired:
                out.fail("L3", f"dtbs_check 前置 defconfig 超时（{opts.dt_timeout}s）")
                return
            if rconf.returncode != 0:
                out.fail("L3", f"dtbs_check 前置 defconfig 失败 rc={rconf.returncode}",
                         (rconf.stdout + "\n" + rconf.stderr).splitlines()[-20:])
                return
            # binding 变了 processed-schema.json 不一定重建（PITFALLS #696）⇒ 删掉强制重生成。
            if binding_paths:
                stale = os.path.join(obj, "Documentation/devicetree/bindings/processed-schema.json")
                if os.path.exists(stale):
                    os.remove(stale)
            # 复用 --dt-obj 时已存在的 dtb 会被 make 当 up-to-date 跳过校验（假绿 0 诊断）
            # ⇒ 删目标 dtb 强制重建/重新校验（schema 缓存仍留着）。
            for d in dtbs:
                built = os.path.join(obj, "arch", arch, "boot", "dts", d)
                if os.path.exists(built):
                    os.remove(built)
            cmd = base + ["CHECK_DTBS=1"] + (["W=1"] if opts.dt_w1 else []) + dtbs
            try:
                r = subprocess.run(cmd, capture_output=True, text=True,
                                   timeout=opts.dt_timeout)
                outtxt = (r.stdout + "\n" + r.stderr)
                if re.search(r"^(?:Traceback|TypeError)", outtxt, re.M):
                    out.fail("L3", "dt-validate 崩溃（日志有 Traceback/TypeError，需重跑；不作绿）",
                             outtxt.splitlines()[-20:])
                    return
                diag = [ln for ln in outtxt.splitlines()
                        if re.match(r"^arch/[^:]+\.dtb: ", ln)]
                if r.returncode != 0 and not diag:
                    out.fail("L3", f"dtbs_check 构建失败 rc={r.returncode}（{','.join(dtbs)}）",
                             outtxt.splitlines()[-20:])
                elif len(diag) > opts.dt_baseline:
                    out.fail("L3", f"dtbs_check 诊断 {len(diag)} 条 > 基线 {opts.dt_baseline}"
                                   f"（{','.join(dtbs)}）", diag[:20])
                else:
                    out.pas("L3", f"dtbs_check 诊断 {len(diag)} 条 ≤ 基线 {opts.dt_baseline}"
                                  f"（{','.join(dtbs)}；继承自 DTSI 的 warning 归属见 --checklist G12）")
            except subprocess.TimeoutExpired:
                out.fail("L3", f"dtbs_check 超时（{opts.dt_timeout}s）")
        elif dt_paths and partial:
            out.skip("L3", "部分 DT 改动无法映射到 dtb 目标，dtbs_check 未全核")
    finally:
        _slot_drop(owner)
        if not keep_obj:
            shutil.rmtree(obj, ignore_errors=True)


# ---------------------------------------------------------------- 人工清单

CHECKLIST = """\
主线 Linux 上游化 — 人工核对清单（本脚本不可机检的项；逐条对应
droidloom/archive/20261219-denial-line/denial-mainline-lessons-20261219.md §2/§2.1 的依据）

1. L5 最小可启动级递增、一逻辑一 patch 可独立审阅/回退
   依据：submitting-patches.rst:168-196（bisect/可独立审阅）；bindings/submitting-patches.rst:57-73
   核对：每枚能否单独审阅与回退？系列是否按「最小可启动级 → 逐 feature」拆分，而非整批大系列？

2. L6 基于最新主线/子系统树开发 + 基线版本差逐条 triage
   依据：submitting-patches.rst:28-42；submit-checklist.rst:135-137（linux-next tag 测试）
   核对：是否基于最新树？shared 修改是否逐条 triage 而不是整批搬旧树？

3. L7 上机前可观测性（panic timeout / pstore / earlycon）+ 对照件单变量
   依据：admin-guide/pstore-blk.rst、ramoops.rst、serial-console.rst；
         kernel-parameters.txt:1407（earlycon=）；submit-checklist.rst:116-135
   核对：PANIC_TIMEOUT 非 0？pstore 已编入并配置 ramoops？earlycon 可用？对照件是否单变量？

4. L8 诚实标注功能清单与未实测面
   依据：submitting-patches.rst:45-83（描述问题/影响/改动）、:550-553（Tested-by 仅用于已测）；
         submit-checklist.rst:116-135；coding-assistants.rst:57-65、:70-72
   核对：cover/patch 是否明说未做/未上机测项？Tested-by 是否只给真测过的面？

5. L9 compatible 唯一/具体/已文档化（不买 Denial identity/disjoint 门）
   依据：bindings/writing-bindings.rst:51-71（SoC-specific + fallback，禁通配/族名）；
         bindings/submitting-patches.rst:60-66（DTS 用到的 compatible 必须已文档化）；
         arm/qcom.yaml:1385（Board compatibles go above）
   核对：compatible 是否唯一/具体/已有 binding 文档化？新板 compatible 是否登记到 qcom.yaml enum？

6. L4 out-of-tree / binding 写 OS 语义 / 新增 module_param 文档化
   依据：process/1.Intro.rst:126-176；submit-checklist.rst:52（MODULE_PARM_DESC）；
         bindings/writing-bindings.rst:21-22（binding 描述硬件而非 OS/driver）
   核对：无 out-of-tree 代码；binding 不写 Linux/driver 语义；新 module_param 有 MODULE_PARM_DESC。

7. G5 AI 助手 MUST 流程
   依据：coding-assistants.rst:46-56（先读整篇 process 文档）、:57-65（非平凡 bug 先给 reproducer，
         找到就必须写 fix）、:70-72（必须明说没做到/未上机测的）
   核对：是否读完 process 文档？非平凡 bug 有 reproducer？找到根因就带 fix？未做到项已明说？

8. G11 binding 是对外 ABI（改既有 binding 额外谨慎）
   依据：bindings/submitting-patches.rst:84-86；bindings/writing-bindings.rst:34-36
   核对：改既有 binding 是否保持向后兼容/ABI？节点名是否被当成 ABI 依赖？

9. G12 继承自 DTSI 的 warning 归属 + 跨树以 linux-next 判
   依据：maintainer-soc-clean-dts.rst:18-22
   核对：dtbs_check 的 warning 是否按归属分类（新板自身 vs include 的 DTSI 既有）？
         跨维护者树的系列是否以 linux-next 为判据？（本脚本 --dt-checks 只报诊断总数）

10. G15 跨维护者树分支依赖显式说明；缺 include/dt-bindings 头会让 DTS 分支 make dtbs 失败
    依据：maintainer-soc.rst:109-121
    核对：跨树依赖是否在 cover letter 写明？include/dt-bindings/ 头文件是否随 binding 一同提交？

11. G16 pstore/blk 内核事实
    依据：fs/pstore/blk.c:55-57、:291；block/early-lookup.c:236、:248
    核对：若配置 pstore/blk，是否传 pstore_blk.best_effort=Y？内建路径是否用 PARTLABEL=/整设备
          而不是 /dev/disk/by-partlabel/…？

12. G3 dt-check-style strict 面（binding example）
    依据：bindings/submitting-patches.rst:44-45；maintainer-soc.rst:173-175
    核对：--dt-checks 跑 dt_binding_check 时含 style 阶段；未跑时人工核对 binding example 过
          scripts/dtc/dt-check-style strict 无 warning。

13. L2 WARNING 逐条 justification
    依据：submitting-patches.rst:201-227（"You should be able to justify all violations that remain"）；
          submit-checklist.rst:66-69
    核对：脚本已逐条列出 checkpatch WARNING；每条都要能解释（或修掉）。

14. G13 Kconfig 菜单顺序与默认值（脚本只机检 help 文本）
    依据：submit-checklist.rst:28-39
    核对：新增选项未打乱菜单顺序；非例外默认 off；help 文本已有机检。

15. L1 剩余：SoC dtsi 与板 DTS 是否分开提交（主线无成文条文，属维护者惯例）
    依据：maintainer-soc.rst:143-157（只规定命名分层 $soc.dtsi / $soc-$board.dts）；
          bindings/submitting-patches.rst:68-73（DTS 单独 posting 或放系列末尾）
    核对：SoC dtsi 与板 DTS 是否分开提交/按维护者惯例拆分？driver/defconfig/dt 是否分分支？
"""


def print_checklist():
    print(CHECKLIST)


# ---------------------------------------------------------------- 自测（合成夹具）

def _git(root, *args, check=True):
    env = dict(os.environ)
    env.update({
        "GIT_AUTHOR_NAME": "Test Person", "GIT_AUTHOR_EMAIL": "test@example.com",
        "GIT_COMMITTER_NAME": "Test Person", "GIT_COMMITTER_EMAIL": "test@example.com",
        "GIT_CONFIG_GLOBAL": "/dev/null", "GIT_CONFIG_SYSTEM": "/dev/null",
    })
    cmd = ["git", "-C", root, "-c", "commit.gpgsign=false", "-c", "core.hooksPath=/dev/null"]
    cmd += list(args)
    return subprocess.run(cmd, capture_output=True, text=True, env=env, check=check, timeout=60)


def _write(root, rel, content):
    path = os.path.join(root, rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8") as fh:
        fh.write(content)


def _make_fixture(root, commits, cover=True, base=True, signoff=True):
    """在 root 建临时 git 仓、提交 commits（默认 -s 带 SoB），format-patch 输出到返回的目录。"""
    os.makedirs(root, exist_ok=True)
    _git(root, "init", "-q", ".")
    _git(root, "commit", "-q", "--allow-empty", "-m", "base commit")
    for c in commits:
        for rel, content in c.get("files", {}).items():
            _write(root, rel, content)
        if c.get("files"):
            _git(root, "add", "-A")
        msg_args = ["commit", "-q", "-m", c["msg"]]
        if signoff:
            msg_args = ["commit", "-q", "-s", "-m", c["msg"]]
        _git(root, *msg_args)
    n = len(commits)
    base_sha = _git(root, "rev-parse", f"HEAD~{n}").stdout.strip()
    outdir = os.path.join(root, "patches")
    args = ["format-patch", "-o", outdir]
    if cover:
        args += ["--cover-letter"]
    if base:
        args += ["--base", base_sha]
    args += [f"-{n}"]
    _git(root, *args)
    return outdir


GOOD_YAML = """\
# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
%YAML 1.2
---
$id: http://devicetree.org/schemas/foo/bar.yaml#
$schema: http://devicetree.org/meta-schemas/core.yaml#

title: Foo bar device

maintainers:
  - Test Person <test@example.com>

properties:
  compatible:
    enum:
      - foo,bar

required:
  - compatible

additionalProperties: false
"""

GOOD_DRIVER = """\
// SPDX-License-Identifier: GPL-2.0-only
#include <linux/module.h>

static int foo_probe(void)
{
\treturn 0;
}

module_init(foo_probe);
MODULE_DESCRIPTION("foo driver");
MODULE_LICENSE("GPL");
"""

GOOD_KCONFIG = """\
menu "Foo drivers"

config FOO_BAR
\tbool "Foo bar support"
\thelp
\t  Say Y here to enable support for the Foo bar device.
\t  This driver provides basic support for the Foo bar device.
\t  The driver is required for the device to be usable.
\t  It is safe to say N here.

endmenu
"""


def _good_commits():
    return [
        {"msg": "dt-bindings: foo: add bar device\n\nAdd binding.",
         "files": {"Documentation/devicetree/bindings/foo/bar.yaml": GOOD_YAML}},
        {"msg": "soc: foo: add bar driver\n\nAdd bar driver.",
         "files": {"drivers/soc/foo.c": GOOD_DRIVER}},
        {"msg": "soc: foo: fix probe return value\n\nFixes: 123456789abc (\"soc: foo: add bar driver\")",
         "files": {"drivers/soc/foo.c": GOOD_DRIVER.replace("return 0;", "return 1;")}},
        {"msg": "soc: foo: add Kconfig option\n\nAdd Kconfig.",
         "files": {"drivers/soc/Kconfig": GOOD_KCONFIG}},
    ]


FAKE_DT_MAKEFILE = (
    "O ?= .\n"
    "defconfig:\n"
    "\t@mkdir -p \"$(O)\"\n"
    "\t@if [ \"$$FAKE_DT_MODE\" = \"defconfig-fail\" ]; then echo \"fake defconfig failed\" >&2; exit 1; fi\n"
    "\t@if [ \"$$FAKE_DT_MODE\" = \"defconfig-nocfg\" ]; then echo \"  SYNC    defconfig (no .config)\"; else touch \"$(O)/.config\"; echo \"  SYNC    defconfig\"; fi\n"
    "dt_binding_check:\n"
    "\t@if [ \"$$FAKE_DT_MODE\" = \"binding-fail\" ]; then echo \"ERROR: fake binding failure\" >&2; exit 1; fi\n"
    "\t@echo \"  CHKDT   bindings\"\n"
    "%.dtb:\n"
    "\t@if [ ! -f \"$(O)/.config\" ]; then echo 'Configuration file \".config\" not found!' >&2; exit 2; fi\n"
    "\t@if [ \"$$FAKE_DT_MODE\" = \"dtb-build-fail\" ]; then echo \"make: *** fake build failure\" >&2; exit 2; fi\n"
    "\t@if [ \"$$FAKE_DT_MODE\" = \"dtb-diag\" ]; then echo \"arch/arm64/boot/dts/$@: compatible: 'oneOf' conditional failed\"; exit 0; fi\n"
    "\t@echo \"  DTC     $@\"\n"
)


def _fake_dt_tree(root, with_board=True, extra_boards=()):
    """假树：Makefile 模拟主线 `defconfig`/`dt_binding_check`/`CHECK_DTBS=1 <dtb>` 的接口。"""
    _write(root, "Makefile", FAKE_DT_MAKEFILE)
    _write(root, "arch/arm64/boot/dts/qcom/sm8750.dtsi",
           "// SPDX-License-Identifier: GPL-2.0-only\n/dts-v1/;\n")
    board_body = ("// SPDX-License-Identifier: GPL-2.0-only\n/dts-v1/;\n"
                  "#include \"sm8750.dtsi\"\n")
    if with_board:
        _write(root, "arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dts", board_body)
    for board in extra_boards:
        _write(root, f"arch/arm64/boot/dts/qcom/{board}.dts", board_body)
    return root


def _single_patch(d):
    return [os.path.join(d, n) for n in sorted(os.listdir(d))
            if n.endswith(".patch")][0]


def _inject_trailers(d, lines):
    """在补丁 commit message 末尾（`---` 之前）插入 trailer 行。"""
    pf = _single_patch(d)
    with open(pf, encoding="utf-8") as fh:
        txt = fh.read()
    txt = txt.replace("\n---\n", "\n" + "\n".join(lines) + "\n---\n", 1)
    with open(pf, "w", encoding="utf-8") as fh:
        fh.write(txt)
    return pf


def _run_gate(args, timeout=180, env=None):
    cmd = [sys.executable, os.path.abspath(__file__)] + args
    r = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout,
                       env=env)
    return r.returncode, (r.stdout or "") + (r.stderr or "")


def run_selftest():
    results = []
    failures = []

    def expect(name, rc, out, want_rc, must=(), must_not=()):
        good = (rc == want_rc) and all(s in out for s in must) and \
               all(s not in out for s in must_not)
        results.append((name, good, rc, want_rc, must, must_not, out))
        print(f"  [selftest] {'PASS' if good else 'FAIL'} {name}: rc={rc} 期望 rc={want_rc}")
        if not good:
            failures.append((name, rc, want_rc, out))

    if not shutil.which("git"):
        print("SELFTEST: SKIP（环境缺 git，无法造合成夹具）")
        return EXIT_SKIP
    tree = DEFAULT_TREE
    cp = os.path.join(tree, "scripts", "checkpatch.pl")
    if not os.path.isfile(cp):
        print(f"SELFTEST: SKIP（找不到主线 checkpatch.pl：{cp}，无法验证 checkpatch 面）")
        return EXIT_SKIP
    if not shutil.which("perl"):
        print("SELFTEST: SKIP（环境缺 perl）")
        return EXIT_SKIP

    tmp = tempfile.mkdtemp(prefix="gate-upstream-series-selftest-")
    try:
        common = ["--checkpatch", cp, "--no-maintainer"]

        # 1) 好样本：应 rc=0，读出 checkpatch 计数与各 PASS
        good_dir = _make_fixture(os.path.join(tmp, "good"), _good_commits())
        rc, out = _run_gate([good_dir, "--tree", tree, "--checkpatch", cp, "--no-maintainer"])
        expect("good/good-sample", rc, out, 0,
               must=("[PASS] L10", "[PASS] L2", "ERROR=0", "[PASS] G2", "[PASS] G8",
                     "[PASS] G9", "[PASS] G6", "[PASS] G13", "[PASS] L1"))

        # 2) 无 SoB（阴性对照：坏样本必红）
        d = _make_fixture(os.path.join(tmp, "no-sob"), [
            {"msg": "soc: foo: add driver\n\nAdd driver.",   # 不带 -s ⇒ 无 SoB
             "files": {"drivers/soc/foo.c": GOOD_DRIVER}}], cover=False, base=False,
            signoff=False)
        rc, out = _run_gate([d, "--tree", tree] + common)
        expect("neg/no-sob", rc, out, 1, must=("[FAIL] L10", "Signed-off-by"))

        # 3) AI 自加 SoB → FAIL G4
        d = _make_fixture(os.path.join(tmp, "ai-sob"), [
            {"msg": "soc: foo: add driver\n\nAdd driver.",
             "files": {"drivers/soc/foo.c": GOOD_DRIVER}}], cover=False, base=False)
        _inject_trailers(d, ["Signed-off-by: Claude <noreply@anthropic.com>"])
        rc, out = _run_gate([d, "--tree", tree] + common)
        expect("neg/ai-sob", rc, out, 1, must=("[FAIL] G4", "不得自加 SoB"))

        # 3b) 裸模型名单 token SoB（非 AI 域）→ 仍 FAIL G4（不得因躲人名误伤而漏检）
        d = _make_fixture(os.path.join(tmp, "ai-sob-bare"), [
            {"msg": "soc: foo: add driver\n\nAdd driver.",
             "files": {"drivers/soc/foo.c": GOOD_DRIVER}}], cover=False, base=False)
        _inject_trailers(d, ["Signed-off-by: Claude <claude@example.com>"])
        rc, out = _run_gate([d, "--tree", tree] + common)
        expect("neg/ai-sob-bare-model", rc, out, 1, must=("[FAIL] G4", "不得自加 SoB"))

        # 4) binding 未拆（同一枚里 binding + driver）→ FAIL L1
        d = _make_fixture(os.path.join(tmp, "bind-mixed"), [
            {"msg": "soc: foo: add binding and driver\n\nMixed.",
             "files": {"Documentation/devicetree/bindings/foo/bar.yaml": GOOD_YAML,
                       "drivers/soc/foo.c": GOOD_DRIVER}}], cover=False, base=False)
        rc, out = _run_gate([d, "--tree", tree] + common)
        expect("neg/binding-not-split", rc, out, 1, must=("[FAIL] L1", "binding 未拆"))

        # 5) 新 binding 缺双许可 → FAIL G2
        bad_yaml = GOOD_YAML.replace("(GPL-2.0-only OR BSD-2-Clause)", "GPL-2.0-only")
        d = _make_fixture(os.path.join(tmp, "bind-license"), [
            {"msg": "dt-bindings: foo: add bar device\n\nAdd binding.",
             "files": {"Documentation/devicetree/bindings/foo/bar.yaml": bad_yaml}}],
            cover=False, base=False)
        rc, out = _run_gate([d, "--tree", tree] + common)
        expect("neg/binding-no-dual-license", rc, out, 1, must=("[FAIL] G2",))

        # 6) 系列 > 15 枚 → FAIL G8
        commits = []
        for i in range(16):
            commits.append({"msg": f"soc: foo: change {i}\n\nChange {i}.",
                            "files": {f"drivers/soc/foo{i}.c":
                                      GOOD_DRIVER.replace("foo_probe", f"foo{i}_probe")}})
        d = _make_fixture(os.path.join(tmp, "too-many"), commits)
        rc, out = _run_gate([d, "--tree", tree] + common)
        expect("neg/series-over-15", rc, out, 1, must=("[FAIL] G8", "> 15"))

        # 7) checkpatch ERROR → FAIL L2（阴性对照：判据腿真的在咬）
        bad_driver = "// SPDX-License-Identifier: GPL-2.0-only\nint foo(int x)\n{\n\tif(x)\n\t\treturn 1;\n\treturn 0;\n}\n"
        d = _make_fixture(os.path.join(tmp, "cp-error"), [
            {"msg": "soc: foo: add bad driver\n\nAdd.",
             "files": {"drivers/soc/foo.c": bad_driver}}], cover=False, base=False)
        rc, out = _run_gate([d, "--tree", tree] + common)
        expect("neg/checkpatch-error", rc, out, 1, must=("[FAIL] L2", "ERROR=1"))

        # 8) 多枚缺 cover letter → FAIL G8
        d = _make_fixture(os.path.join(tmp, "no-cover"), _good_commits(), cover=False)
        rc, out = _run_gate([d, "--tree", tree] + common)
        expect("neg/no-cover-letter", rc, out, 1, must=("[FAIL] G8", "cover letter"))

        # 9) 多枚缺 base-commit → FAIL G9
        d = _make_fixture(os.path.join(tmp, "no-base"), _good_commits(), base=False)
        rc, out = _run_gate([d, "--tree", tree] + common)
        expect("neg/no-base-commit", rc, out, 1, must=("[FAIL] G9", "base-commit"))

        # 10) Fixes 格式错 → FAIL G6
        commits = _good_commits()
        commits[2] = {"msg": "soc: foo: fix probe return value\n\nFixes: deadbeef (\"wrong\")",
                      "files": {"drivers/soc/foo.c": GOOD_DRIVER.replace("return 0;", "return 1;")}}
        d = _make_fixture(os.path.join(tmp, "bad-fixes"), commits)
        rc, out = _run_gate([d, "--tree", tree] + common)
        expect("neg/bad-fixes-tag", rc, out, 1, must=("[FAIL] G6",))

        # 11) Kconfig 新选项缺 help → FAIL G13
        bad_kconfig = "menu \"Foo drivers\"\n\nconfig FOO_BAR\n\tbool \"Foo bar support\"\n\nendmenu\n"
        commits = _good_commits()
        commits[3] = {"msg": "soc: foo: add Kconfig option\n\nAdd Kconfig.",
                      "files": {"drivers/soc/Kconfig": bad_kconfig}}
        d = _make_fixture(os.path.join(tmp, "kconfig-no-help"), commits)
        rc, out = _run_gate([d, "--tree", tree] + common)
        expect("neg/kconfig-no-help", rc, out, 1, must=("[FAIL] G13", "help"))

        # 12) binding 排在 driver 之后 → FAIL L1
        commits = _good_commits()
        d = _make_fixture(os.path.join(tmp, "bind-after"), commits)
        # 重排文件名：把 0001(binding) 与 0002(driver) 交换编号
        names = sorted(n for n in os.listdir(d) if n.endswith(".patch"))
        p1, p2 = names[1], names[2]   # 跳过 0000 cover letter，只交换 binding 与 driver
        os.rename(os.path.join(d, p1), os.path.join(d, "zz-tmp.patch"))
        os.rename(os.path.join(d, p2), os.path.join(d, p1))
        os.rename(os.path.join(d, "zz-tmp.patch"), os.path.join(d, p2))
        rc, out = _run_gate([d, "--tree", tree] + common)
        expect("neg/binding-after-driver", rc, out, 1, must=("[FAIL] L1", "排在 driver 之后"))

        # 13) 空夹具 → SKIP（rc=2），不得 PASS
        empty = os.path.join(tmp, "empty")
        os.makedirs(empty)
        rc, out = _run_gate([empty, "--tree", tree] + common)
        expect("neg/empty-fixture", rc, out, 2, must=("SKIP",), must_not=("VERDICT: PASS",))

        # 14) 缺工具（checkpatch 不可用）→ SKIP（rc=2），不得 PASS
        rc, out = _run_gate([good_dir, "--tree", tree, "--checkpatch", "/nonexistent/checkpatch.pl",
                             "--no-maintainer"])
        expect("neg/missing-checkpatch", rc, out, 2,
               must=("[SKIP] L2",), must_not=("VERDICT: PASS",))

        # 15) --dt-checks 请求但 dtc 缺失 → SKIP（rc=2），dt 面不得 PASS
        rc, out = _run_gate([good_dir, "--tree", tree, "--checkpatch", cp, "--no-maintainer",
                             "--dt-checks", "--dtc", "/nonexistent/dtc"])
        expect("neg/dt-missing-dtc", rc, out, 2,
               must=("[SKIP] L3/G1/G3",), must_not=("[PASS] L3/G1/G3",))

        # 16) --checklist 打印人工清单（含不可机检编号）
        rc, out = _run_gate(["--checklist"])
        expect("checklist", rc, out, 0, must=("L5", "L6", "L7", "L8", "L9",
                                              "G5", "G11", "G12", "G15", "G16"))

        # 17) get_maintainer 路径冒烟（默认开启；仅当 tree 有该件）
        if os.path.isfile(os.path.join(tree, "scripts", "get_maintainer.pl")):
            rc, out = _run_gate([good_dir, "--tree", tree, "--checkpatch", cp])
            expect("good/get-maintainer", rc, out, 0, must=("[PASS] G14",))

        # 18) AI 标识（gmail Co-developed-by + Claude）但无披露句 → WARN（不得假 PASS）
        d = _make_fixture(os.path.join(tmp, "ai-marker"), [
            {"msg": "soc: foo: add driver\n\nAdd driver.",
             "files": {"drivers/soc/foo.c": GOOD_DRIVER}}], cover=False, base=False)
        _inject_trailers(d, ["Co-developed-by: John Doe <john@gmail.com>",
                             "Co-developed-by: Claude <noreply@anthropic.com>"])
        rc, out = _run_gate([d, "--tree", tree] + common)
        expect("neg/ai-marker-no-disclosure", rc, out, 0,
               must=("[WARN] G4",), must_not=("[PASS] G4",))

        # 19) AI 标识 + 正文披露句 → PASS G4（阳性对照）
        d = _make_fixture(os.path.join(tmp, "ai-disclosed"), [
            {"msg": "soc: foo: add driver\n\nAdd driver; this patch was prepared with Claude.",
             "files": {"drivers/soc/foo.c": GOOD_DRIVER}}], cover=False, base=False)
        _inject_trailers(d, ["Co-developed-by: Claude <noreply@anthropic.com>"])
        rc, out = _run_gate([d, "--tree", tree] + common)
        expect("good/ai-disclosed", rc, out, 0,
               must=("[PASS] G4",), must_not=("[WARN] G4",))

        # 20) 人名 Ai / 常见 Co-developed-by（gmail、maintainer）不得误判为 AI
        d = _make_fixture(os.path.join(tmp, "ai-name"), [
            {"msg": "soc: foo: add driver\n\nAdd driver.",
             "files": {"drivers/soc/foo.c": GOOD_DRIVER}}], cover=False, base=False)
        pf = _single_patch(d)
        with open(pf, encoding="utf-8") as fh:
            txt = fh.read()
        txt = txt.replace("Test Person <test@example.com>",
                          "Ai Zhang <zhang@example.com>")
        with open(pf, "w", encoding="utf-8") as fh:
            fh.write(txt)
        _inject_trailers(d, ["Co-developed-by: Maintainer <m@kernel.org>",
                             "Co-developed-by: John Doe <john@gmail.com>"])
        rc, out = _run_gate([d, "--tree", tree] + common)
        expect("pos/ai-name-and-gmail", rc, out, 0,
               must=("[N/A] G4",),
               must_not=("[FAIL] G4", "[WARN] G4", "[PASS] G4"))

        # 21) G2 双许可必须是 OR；AND 必红
        and_yaml = GOOD_YAML.replace("(GPL-2.0-only OR BSD-2-Clause)",
                                     "GPL-2.0-only AND BSD-2-Clause")
        d = _make_fixture(os.path.join(tmp, "bind-license-and"), [
            {"msg": "dt-bindings: foo: add bar device\n\nAdd binding.",
             "files": {"Documentation/devicetree/bindings/foo/bar.yaml": and_yaml}}],
            cover=False, base=False)
        rc, out = _run_gate([d, "--tree", tree] + common)
        expect("neg/binding-license-and", rc, out, 1, must=("[FAIL] G2",))

        # 22) --range 模式：从临时 git 仓展开 commit
        range_repo = os.path.join(tmp, "range-repo")
        _make_fixture(range_repo, [
            {"msg": "soc: foo: add driver\n\nAdd driver.",
             "files": {"drivers/soc/foo.c": GOOD_DRIVER}}], cover=False, base=False)
        rc, out = _run_gate(["--range", "HEAD~1..HEAD", "--tree", range_repo] + common)
        expect("good/range-mode", rc, out, 0,
               must=("[PASS] L1", "commit 范围模式"))

        # 23) --dt-checks 正例：假树先 defconfig 再 CHECK_DTBS=1 单 dtb → PASS L3
        fake_tree = _fake_dt_tree(os.path.join(tmp, "fake-dt-tree"))
        dt_common = ["--dt-checks", "--dtc", "/bin/true", "--checkpatch", cp,
                     "--no-maintainer"]
        d = _make_fixture(os.path.join(tmp, "dt-dts"), [
            {"msg": "arm64: dts: qcom: sm8750-lenovo-elden: add foo node\n\nAdd node.",
             "files": {"arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dts":
                       "// SPDX-License-Identifier: GPL-2.0-only\n/dts-v1/;\n"}}],
            cover=False, base=False)
        rc, out = _run_gate([d, "--tree", fake_tree] + dt_common)
        expect("good/dt-dts-check", rc, out, 0,
               must=("[PASS] L3", "dtbs_check 诊断 0 条", "qcom/sm8750-lenovo-elden.dtb"),
               must_not=("[N/A] L3",))

        # 24) --dt-checks 阴性：前置 defconfig 失败必须显式 FAIL（不是静默通过）
        env = dict(os.environ, FAKE_DT_MODE="defconfig-fail")
        rc, out = _run_gate([d, "--tree", fake_tree] + dt_common, env=env)
        expect("neg/dt-defconfig-fail", rc, out, 1,
               must=("[FAIL] L3", "前置 defconfig 失败"))

        # 25) --dt-checks 阴性：无 .config 的 dtb 构建失败必须 FAIL（.config 依赖真在咬）
        env = dict(os.environ, FAKE_DT_MODE="defconfig-nocfg")
        rc, out = _run_gate([d, "--tree", fake_tree] + dt_common, env=env)
        expect("neg/dt-no-config", rc, out, 1,
               must=("[FAIL] L3", "dtbs_check 构建失败", ".config"))

        # 26) --dt-checks 阴性：dtbs_check 诊断 > 基线 → FAIL
        env = dict(os.environ, FAKE_DT_MODE="dtb-diag")
        rc, out = _run_gate([d, "--tree", fake_tree] + dt_common, env=env)
        expect("neg/dt-dts-diag", rc, out, 1,
               must=("[FAIL] L3", "诊断 1 条 > 基线 0"))

        # 27) --dt-checks 正例：仅改 .dtsi → 映射板 dtb 进入 L3（不得静默 N/A）
        d_dtsi = _make_fixture(os.path.join(tmp, "dt-dtsi"), [
            {"msg": "arm64: dts: qcom: sm8750: add foo node\n\nAdd node.",
             "files": {"arch/arm64/boot/dts/qcom/sm8750.dtsi":
                       "// SPDX-License-Identifier: GPL-2.0-only\n/dts-v1/;\n"}}],
            cover=False, base=False)
        rc, out = _run_gate([d_dtsi, "--tree", fake_tree] + dt_common)
        expect("good/dt-dtsi-check", rc, out, 0,
               must=("[PASS] L3", "qcom/sm8750-lenovo-elden.dtb"),
               must_not=("[N/A] L3",))

        # 28) --dt-checks 阴性：dtsi 变更但树内无板级 .dts 源 → 诚实 SKIP（rc=2）
        fake_tree_noboard = _fake_dt_tree(os.path.join(tmp, "fake-dt-noboard"),
                                          with_board=False)
        rc, out = _run_gate([d_dtsi, "--tree", fake_tree_noboard] + dt_common)
        expect("neg/dt-dtsi-no-board-dts", rc, out, 2,
               must=("[SKIP] L3",), must_not=("[PASS] L3",))

        # 29) --dt-checks binding：正例 PASS G1 / 阴性 FAIL G1
        d_bind = _make_fixture(os.path.join(tmp, "dt-bind"), [
            {"msg": "dt-bindings: foo: add bar device\n\nAdd binding.",
             "files": {"Documentation/devicetree/bindings/foo/bar.yaml": GOOD_YAML}}],
            cover=False, base=False)
        rc, out = _run_gate([d_bind, "--tree", fake_tree] + dt_common)
        expect("good/dt-binding-check", rc, out, 0, must=("[PASS] G1",))
        env = dict(os.environ, FAKE_DT_MODE="binding-fail")
        rc, out = _run_gate([d_bind, "--tree", fake_tree] + dt_common, env=env)
        expect("neg/dt-binding-check-fail", rc, out, 1, must=("[FAIL] G1",))

        # 30) P2-2：人名 Claude Dubois / Gemini Liu 不得误判 AI 自加 SoB
        d = _make_fixture(os.path.join(tmp, "ai-human-names"), [
            {"msg": "soc: foo: add driver\n\nAdd driver.",
             "files": {"drivers/soc/foo.c": GOOD_DRIVER}}], cover=False, base=False)
        _inject_trailers(d, ["Signed-off-by: Claude Dubois <claude.dubois@example.org>",
                             "Signed-off-by: Gemini Liu <gem@example.com>"])
        rc, out = _run_gate([d, "--tree", tree] + common)
        expect("pos/ai-human-names", rc, out, 0, must=("[N/A] G4",),
               must_not=("[FAIL] G4", "[WARN] G4", "[PASS] G4"))

        # 31) P2-2：主线平台名 gemini 在正文不得触发 G4 WARN
        d = _make_fixture(os.path.join(tmp, "gemini-platform"), [
            {"msg": "arm: gemini: convert to platform remove callback returning void\n\n"
                    "The gemini platform uses a single clock and no remove callback.",
             "files": {"drivers/soc/foo.c": GOOD_DRIVER}}], cover=False, base=False)
        rc, out = _run_gate([d, "--tree", tree] + common)
        expect("pos/gemini-platform-name", rc, out, 0, must=("[N/A] G4",),
               must_not=("[WARN] G4", "[FAIL] G4"))

        # 32) P2-2：粘连词 CodexBot 仍判 AI 自加 SoB → FAIL G4
        d = _make_fixture(os.path.join(tmp, "ai-codexbot"), [
            {"msg": "soc: foo: add driver\n\nAdd driver.",
             "files": {"drivers/soc/foo.c": GOOD_DRIVER}}], cover=False, base=False)
        _inject_trailers(d, ["Signed-off-by: CodexBot <bot@example.com>"])
        rc, out = _run_gate([d, "--tree", tree] + common)
        expect("neg/ai-glued-codexbot", rc, out, 1, must=("[FAIL] G4", "不得自加 SoB"))

        # 33) P2-3：.dtsi 板级映射扫 include 它的全部板（非只 elden）
        fake_tree_multi = _fake_dt_tree(os.path.join(tmp, "fake-dt-multi"),
                                        extra_boards=("sm8750-mtp", "sm8750-qrd"))
        rc, out = _run_gate([d_dtsi, "--tree", fake_tree_multi] + dt_common)
        expect("good/dt-dtsi-include-scan", rc, out, 0,
               must=("[PASS] L3", "qcom/sm8750-lenovo-elden.dtb",
                     "qcom/sm8750-mtp.dtb", "qcom/sm8750-qrd.dtb"),
               must_not=("[N/A] L3",))

        # 34) P2-4：binding + 未映射 DT 同系列 → G1 仍真跑（不漏印 G1 行）
        d_bind_unmapped = _make_fixture(os.path.join(tmp, "dt-bind-unmapped"), [
            {"msg": "dt-bindings: foo: add bar device\n\nAdd binding.",
             "files": {"Documentation/devicetree/bindings/foo/bar.yaml": GOOD_YAML}},
            {"msg": "arm: dts: foo: add board node\n\nAdd node.",
             "files": {"arch/arm/boot/dts/vendor/foo.dts":
                       "// SPDX-License-Identifier: GPL-2.0-only\n/dts-v1/;\n"}}])
        rc, out = _run_gate([d_bind_unmapped, "--tree", fake_tree] + dt_common)
        expect("neg/dt-binding-unmapped-dts", rc, out, 2,
               must=("[SKIP] L3", "[PASS] G1"))
    finally:
        shutil.rmtree(tmp, ignore_errors=True)

    ok = sum(1 for _, good, *_ in results if good)
    print(f"SELFTEST: PASS={ok} FAIL={len(results) - ok}")
    if failures:
        for name, rc, want, out in failures:
            print(f"---- 失败用例 {name}: rc={rc} 期望 {want} ----")
            print(out[-2500:])
        return EXIT_FAIL
    return EXIT_PASS


# ---------------------------------------------------------------- 入口

def main(argv=None):
    ap = argparse.ArgumentParser(
        description="主线 Linux 内核上游化验收门禁（L/G 可机械检查项）",
        formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("patches", nargs="*", help="补丁文件或 format-patch 输出目录")
    ap.add_argument("--range", dest="range_", default=None,
                    help="commit 范围（需配 --tree；用 git format-patch 展开）")
    ap.add_argument("--tree", default=None,
                    help=f"主线树（默认 {DEFAULT_TREE}）；--range 时必须是 git 树")
    ap.add_argument("--checkpatch", default=None, help="checkpatch.pl 路径（默认 <tree>/scripts/checkpatch.pl）")
    ap.add_argument("--no-maintainer", action="store_true", help="跳过 G14 get_maintainer 提示")
    ap.add_argument("--dt-checks", action="store_true", help="在 --tree 内跑 dt_binding_check / dtbs_check")
    ap.add_argument("--dtc", default=None, help="dtc 路径（默认 PATH 的 dtc）")
    ap.add_argument("--dt-obj", default=None,
                    help="dt make 的 O= 目录（复用缓存 obj；默认每次新建临时目录并在结束时删除）")
    ap.add_argument("--arch", default="arm64", help="dt make 的 ARCH（默认 arm64；DTS 映射按此过滤）")
    ap.add_argument("--cross-compile", default="aarch64-linux-gnu-",
                    help="dt make 的 CROSS_COMPILE（默认 aarch64-linux-gnu-）")
    ap.add_argument("--dt-w1", action="store_true",
                    help="CHECK_DTBS=1 额外加 W=1（默认不加，与 gate-upstream-dtbs.sh 同口径）")
    ap.add_argument("--dt-baseline", type=int, default=0, help="允许的 dtbs_check 诊断数（默认 0）")
    ap.add_argument("--dt-timeout", type=int, default=1800, help="单个 dt make 超时秒数")
    ap.add_argument("--jobs", type=int, default=4, help="向 build-slot 申请的并行度")
    ap.add_argument("--checklist", action="store_true", help="打印人工核对清单")
    ap.add_argument("--selftest", action="store_true", help="合成夹具阴性对照自测")
    args = ap.parse_args(argv)

    if args.checklist:
        print_checklist()
        return EXIT_PASS
    if args.selftest:
        return run_selftest()

    if args.range_ and args.patches:
        print("用法错：--range 与补丁路径不能同时给", file=sys.stderr)
        return EXIT_SKIP
    if not args.range_ and not args.patches:
        print("[SKIP] 输入 未给补丁目录/文件也未给 --range（空输入，不给 PASS）")
        print("VERDICT: SKIP")
        return EXIT_SKIP

    args.tree = os.path.abspath(os.path.expanduser(args.tree or DEFAULT_TREE))
    checkpatch = args.checkpatch or os.path.join(args.tree, "scripts", "checkpatch.pl")

    out = Outcomes()
    patches, mode = load_patches(args, out)
    if not patches:
        if not out.items:
            out.skip("输入", "空输入：目录下无 *.patch（未核，不给 PASS）", core=True)
        out.render()
        return out.verdict(out.counts())

    covers = [p for p in patches if p.is_cover]
    effectives = [p for p in patches if not p.is_cover]
    if not effectives:
        out.skip("输入", "只有 cover letter、无实际补丁（未核，不给 PASS）", core=True)
        out.render()
        return out.verdict(out.counts())

    check_format(patches, out)
    check_sob_and_ai(patches, effectives, out)
    check_series_shape(patches, effectives, covers, mode, out)
    check_binding_layout(effectives, out)
    check_binding_license(effectives, out)
    check_binding_subject(effectives, out)
    check_fixes(effectives, out)
    check_cherry_pick(patches, out)
    check_kconfig(effectives, out)
    _run_checkpatch(checkpatch, effectives, out)
    check_get_maintainer(args.tree, effectives, mode, out, args)
    check_dt(args.tree, effectives, out, args)

    counts = out.render()
    return out.verdict(counts)


if __name__ == "__main__":
    sys.exit(main())
