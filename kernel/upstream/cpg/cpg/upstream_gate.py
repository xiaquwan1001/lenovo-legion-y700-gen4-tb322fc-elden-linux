#!/usr/bin/env python3
"""upstream-gate — 向上游提 issue / PR / MR / 邮件 / 回帖的通用流程审查与门禁。

单一真源：阈值与判据都在本文件；技能 `upstream-contribution-gate`（流程）与
`upstream-pr-etiquette` / `upstream-kernel-style`（域细则）引用本文件的规则号。

用法（概览；完整参数见 `upstream-gate check -h`）：
  upstream-gate check --draft FILE --channel github|gitlab|kernel-mail \
      --kind issue|pr|mr|patch|cover|reply [--repo OWNER/NAME] ...
  upstream-gate dedup --forge github|gitlab --repo OWNER/NAME --keywords "a,b,c" -o FILE
  upstream-gate flood --forge github|gitlab --repo OWNER/NAME -o FILE
  upstream-gate probe --forge github|gitlab --repo OWNER/NAME -o FILE
  upstream-gate blocklist [--json]
  upstream-gate rules
  upstream-gate selftest

退出码：
  0 = PASS（无 FAIL；可能有 WARN）
  1 = FAIL 或 --strict 下有 WARN
  2 = 用法/环境错误；cpg 口径另有 77 = SKIP

设计约束（criterion-self-proof）：
  - 坏输入必红、空输入不得 PASS、缺后端/缺证据是 SKIP/WARN 而非 PASS；
  - check 每次产出 receipt（含草稿 sha256），供 pi 扩展 upstream-gate.ts 做写前门禁；
  - `selftest` 覆盖每条规则的正/负样本，并验证「空草稿不 PASS」。

规则号（U1–U14）：
  U1  落点（--placement）
  U2  动机（--motivation）
  U3  复用现有框架（--reuse；feature 时必需）
  U4  投前查重证据（--dedup-evidence）
  U5  新功能先问（--asked-first；feature / --new-semantics 必需）
  U6  通道可用性（--channel-evidence；PR/MR 必需）
  U7  长度与噪声（通道硬线 + AI 腔/模板/表格/emoji；内核调 msg-style-check.py）
  U8  证据（file:line / 命令 / 测试数 / 真机读数 / URL；回帖不写本地 commit）
  U9  AI 披露（Assisted-by:）
  U10 trailer / DCO（Signed-off-by / Fixes / Closes）
  U11 单项收口（topic-count、files-changed）
  U12 批量/刷屏（--flood-evidence）
  U13 回帖伦理（M1–M8，调 mail-style-audit.py；缺后端 → SKIP）
  U14 已知拒绝名单（blocklist）
  U15 普通内核回信由 send-gate 核同版批准；其他走 --reviewed-by
  U16 环境与意图（--env；只谈改动意图，不写空泛动机）
  U17 问题与最小复现（--repro + 关键数据佐证；feature 不要求 repro）
  U18 改动面/框架/新定义评审/无下游私货/不超前承诺（--changes）
  U19 真人偏好特化门禁（preferences.tsv + --preference-evidence）
  U20 文件级查重（--files-changed-list + dedup evidence pulls[].files）
  U21 回帖本地路径/裸 sha/时间戳；--posted-body 发后回读
  U22 receipt TTL + 草稿/系列哈希绑定（record/verify）
  U23 系列 cover 完整性（y700-kernel profile）
  U24 上游负反馈逐步升级（escalation.tsv：WARN→FAIL→BLOCK）
  U25 可选 peer 评审（--peer-review JSON；profile 可要求）
  U26 无实证归因（因果/根因措辞缺 --attribution-evidence 实证即 FAIL）
"""
import argparse
import email.policy
from email.parser import BytesParser, Parser
import json
import os
import re
import subprocess
import sys
import tempfile
import datetime as _dt
import hashlib
from pathlib import Path

HOME = Path(os.path.expanduser("~"))
STATE_DIR = Path(os.environ.get("CPG_STATE_DIR") or (HOME / ".pi" / "agent" / "state" / "upstream-gate"))
RECEIPT_DIR = STATE_DIR / "receipts"
BLOCKLIST = Path(os.environ.get("CPG_BLOCKLIST") or (STATE_DIR / "blocklist.tsv"))
SCRIPTS = Path(__file__).resolve().parents[2] / "scripts"
STYLE_CHECK = Path(os.environ.get("CPG_STYLE_CHECK") or SCRIPTS / "msg-style-check.py")
MAIL_AUDIT = Path(os.environ.get("CPG_MAIL_AUDIT") or SCRIPTS / "mail-style-audit.py")
PREFS = Path(os.environ.get("CPG_PREFS") or (STATE_DIR / "preferences.tsv"))
REPO_ROOT = Path(__file__).resolve().parent.parent
DEFAULT_ESCALATION = STATE_DIR / "escalation.tsv"
DEFAULT_CONFIG = Path(os.environ.get("CPG_CONFIG") or (REPO_ROOT / "config" / "projects.json"))


def _escalation_path():
    return Path(os.environ.get("CPG_ESCALATION") or DEFAULT_ESCALATION)

def _prefs_path():
    return Path(os.environ.get("UPSTREAM_GATE_PREFS") or os.environ.get("CPG_PREFS") or PREFS)

def load_escalation(include_seed=True):
    rows = []
    p = _escalation_path()
    if not p.exists() and include_seed:
        p = REPO_ROOT / "data" / "escalation.tsv"
    if not p.exists():
        return rows
    for ln in p.read_text(encoding="utf-8").splitlines():
        if not ln.strip() or ln.lstrip().startswith("#"):
            continue
        parts = ln.rstrip("\n").split("\t")
        if len(parts) < 8:
            continue
        rows.append({
            "repo": parts[0].strip(), "rule": parts[1].strip(),
            "symptom": parts[2].strip(), "strikes": int(parts[3] or 0),
            "level": parts[4].strip().upper(), "reason": parts[5].strip(),
            "evidence": parts[6].strip(), "updated": parts[7].strip(),
        })
    return rows

def _write_escalation(rows):
    p = _escalation_path()
    p.parent.mkdir(parents=True, exist_ok=True)
    lines = ["# repo\trule\tsymptom\tstrikes\tlevel\treason\tevidence\tupdated"]
    for r in rows:
        lines.append("\t".join(str(r.get(k, "")) for k in
                              ("repo", "rule", "symptom", "strikes", "level",
                               "reason", "evidence", "updated")))
    p.write_text("\n".join(lines) + "\n", encoding="utf-8")

def check_escalation(R, args):
    """U24：负反馈逐步升级（仅命中对应 repo+rule 违规时升红，不整仓一刀切）。"""
    if not getattr(args, "repo", ""):
        return []
    rows = [r for r in load_escalation() if _repo_matches(r["repo"], args.repo)]
    if not rows:
        return []
    rule_ids = {rid for rid in (r["rule"] for r in rows) for rid in rid.split("/")}
    files = []
    if getattr(args, "files_changed_list", ""):
        try:
            files = [ln.strip() for ln in Path(args.files_changed_list).read_text(encoding="utf-8").splitlines() if ln.strip()]
        except Exception:
            files = []
    for r in rows:
        rid = r["rule"]
        ids = rid.split("/")
        level = r["level"].upper()
        if level == "BLOCK":
            # 若 U14 已 FAIL（blocklist 同一事件），不重复刷行；否则由 U24 兜底
            if not any(x["level"] == "FAIL" for x in R.rows):
                R.fail("U24", f"escalation BLOCK：{r['repo']} {rid} strikes={r['strikes']} {r['reason']}")
            continue
        violation = any(x["id"] in ids and x["level"] in ("WARN", "FAIL") for x in R.rows)
        if "ci-script" in r["symptom"] and files:
            if any(re.search(r"(^|/)(check_[^/]*\.sh|\.github/workflows/.*)", f) for f in files):
                violation = True
        if not violation:
            continue
        if level == "FAIL" or r["strikes"] >= 2:
            R.fail("U24", f"escalation FAIL（strikes={r['strikes']}）：{rid} {r['symptom']} — {r['reason']}")
        else:
            R.warn("U24", f"escalation WARN（strikes={r['strikes']}）：{rid} {r['symptom']} — {r['reason']}")
    return rows

def check_peer_review(R, args):
    """U25：可选 peer 评审；只有 profile.require_peer_review=true 时缺失才 FAIL。"""
    cfg = _profile_cfg(args)
    required = bool(cfg.get("require_peer_review", False))
    pr = getattr(args, "peer_review", "")
    if not pr:
        if required:
            R.fail("U25", "缺 --peer-review <review.json>（本 profile 要求产出方之外的独立复跑评审）")
        return None
    data = _read_json(pr)
    if not isinstance(data, dict):
        R.fail("U25", f"peer-review 不是 JSON：{pr}")
        return None
    reviewer = str(data.get("reviewer", "")).strip()
    if not reviewer:
        R.fail("U25", "peer-review 缺 reviewer")
    elif reviewer == (args.reviewed_by or "").strip():
        R.fail("U25", "peer-review reviewer 不能等于产出方 --reviewed-by")
    cmds = data.get("commands") or []
    if not isinstance(cmds, list) or not cmds:
        R.fail("U25", "peer-review 缺 commands[]（独立复跑命令）")
    if not re.fullmatch(r"[0-9a-f]{64}", str(data.get("output_sha256", ""))):
        R.fail("U25", "peer-review 缺 output_sha256（64 hex）")
    if str(data.get("verdict", "")).upper() not in ("ACCEPT", "REJECT"):
        R.fail("U25", "peer-review verdict 必须是 ACCEPT/REJECT")
    if not R.fails:
        R.ok("U25", f"peer 评审已归档：{reviewer}")
    return data

def cmd_feedback(args):
    rows = load_escalation(include_seed=True)
    hit = None
    for r in rows:
        if _repo_matches(r["repo"], args.repo) and r["rule"] == args.rule and r["symptom"] == args.symptom:
            hit = r
            break
    if hit:
        hit["strikes"] = int(hit["strikes"]) + 1
    else:
        hit = {"repo": args.repo, "rule": args.rule, "symptom": args.symptom,
               "strikes": 1, "level": "WARN", "reason": args.reason,
               "evidence": args.evidence, "updated": _now_iso()[:10]}
        rows.append(hit)
    s = hit["strikes"]
    hit["level"] = "WARN" if s < 2 else ("FAIL" if s < 3 else "BLOCK")
    hit["reason"] = args.reason or hit.get("reason", "")
    hit["evidence"] = args.evidence or hit.get("evidence", "")
    hit["updated"] = _now_iso()[:10]
    _write_escalation(rows)
    if hit["level"] == "BLOCK":
        # 自动补 blocklist（scope 默认 any；已存在同 repo+scope 时不重复）
        scope = args.scope or "any"
        existing = load_blocklist()
        if not any(_repo_matches(e["repo"], args.repo) and e["scope"] == scope for e in existing):
            bp = _blocklist_path()
            bp.parent.mkdir(parents=True, exist_ok=True)
            with bp.open("a", encoding="utf-8") as f:
                f.write(f"{args.repo}\t{scope}\tBLOCKED_BY_ESCALATION\t{_now_iso()[:10]}\t"
                        f"{hit['reason']}\t{hit['evidence']}\n")
    print(f"feedback: {hit['repo']} {hit['rule']} {hit['symptom']} strikes={s} level={hit['level']}")
    return 0



def load_config(path=None):
    p = Path(path) if path else DEFAULT_CONFIG
    try:
        return json.loads(p.read_text(encoding="utf-8"))
    except Exception:
        return {}

def _expand(path):
    return Path(os.path.expanduser(str(path)))

def _sha256_file(path):
    try:
        return hashlib.sha256(Path(path).read_bytes()).hexdigest()
    except Exception:
        return ""

def _profile_cfg(args):
    cfg = load_config(getattr(args, "config", ""))
    name = getattr(args, "profile", "") or ""
    return (cfg.get("profiles") or {}).get(name, {}) if name else {}

def _project_cfg(args):
    return load_config(getattr(args, "config", "")).get("projects", {})

def series_patches(series_dir):
    """系列补丁列表：SEND.conf 的 PATCH_GLOB 优先；否则根 *.patch，再否则 series/*.patch。"""
    d = Path(series_dir)
    if not d.is_dir():
        return []
    glob = ""
    conf = d / "SEND.conf"
    if conf.exists():
        try:
            for ln in conf.read_text(encoding="utf-8").splitlines():
                if ln.strip().startswith("PATCH_GLOB"):
                    glob = ln.split("=", 1)[1].strip().strip('"\'')
        except Exception:
            pass
    if glob:
        return sorted(p for p in d.glob(glob) if p.is_file())
    roots = sorted(d.glob("*.patch"))
    if roots:
        return roots
    return sorted((d / "series").glob("*.patch")) if (d / "series").is_dir() else []

def series_sha256(series_dir):
    patches = series_patches(series_dir)
    h = hashlib.sha256()
    for p in patches:
        rel = str(p.relative_to(Path(series_dir)))
        h.update(f"{rel}\t{_sha256_file(p)}\n".encode("utf-8"))
    return h.hexdigest() if patches else ""

SCHEMA_RECEIPT = "upstream-gate/receipt/1"
SCHEMA_DEDUP = "upstream-gate/dedup/1"
SCHEMA_CHANNEL = "upstream-gate/channel/1"
SCHEMA_FLOOD = "upstream-gate/flood/1"
RECEIPT_TTL_HOURS = 4

# ---------------------------------------------------------------- 判据常量

RED_PHRASES = [
    r"aims?\s+to", r"it\s+is\s+worth\s+noting", r"comprehensive", r"robust",
    r"seamless(ly)?", r"we\s+are\s+excited", r"leverage", r"delve",
    r"[Ii]n\s+order\s+to", r"[Nn]ote\s+that",
    r"[Tt]his\s+(patch|commit)\s+(adds|implements|introduces)",
    r"utilize", r"enhance(ment)?\s+of", r"various", r"cutting[- ]edge",
    r"state[- ]of[- ]the[- ]art",
]
WARN_ADJ = [
    r"significant(ly)?", r"greatly", r"improve[sd]?", r"optimi[sz]e[sd]?",
    r"\bbetter\b", r"moderni[sz]e", r"clean\s+up", r"streamline",
]
# 四级标题 / markdown 表格 / emoji / 模板化小节
RE_H4 = re.compile(r"^#{3,}\s", re.M)
RE_TABLE_ROW = re.compile(r"^\s*\|.*\|\s*$", re.M)
RE_EMOJI = re.compile("[\U0001F300-\U0001FAFF\u2600-\u27BF\uFE0F]")
RE_TEMPLATE_SECTION = re.compile(
    r"^##\s*(Problem|Root\s*cause|Solution|Testing|Risk|Summary|Background|"
    r"背景|问题|根因|方案|测试|风险)\s*$", re.I | re.M)
# 测试叙述句（失败才值得写）——warn
RE_TEST_NARRATIVE = re.compile(
    r"(dt_binding_check|checkpatch|dtbs_check|build(ing)? (the )?kernel|"
    r"all tests? pass(ed)?|flutter test).{0,40}"
    r"(\bpass(es|ed)?\b|\bis clean\b|\bcleanly\b)", re.I)
# 证据锚点
RE_EVIDENCE = [
    ("file:line", re.compile(r"\b[\w./-]+\.[A-Za-z0-9]+:\d+\b")),
    ("test-count", re.compile(r"\b\d+\s*(tests?|例|passed|pass|个测试)\b", re.I)),
    ("register/hex", re.compile(r"0x[0-9a-fA-F]{2,}")),
    ("url", re.compile(r"https?://\S+")),
    ("real-device", re.compile(r"实测|measured|on[- ]device|dmesg|logcat|journalctl|"
                               r"screenshot|backtrace|coredump|grim\b|Adreno|"
                               r"renderD128|evtest", re.I)),
    ("command", re.compile(r"(^|\n)\s*[$#]\s+\S")),
]
RE_LOCAL_COMMIT = re.compile(r"\bcommit\s+[0-9a-f]{7,40}\b", re.I)
RE_BARE_SHA = re.compile(r"(?<![0-9a-zA-Z])[0-9a-f]{7,40}(?![0-9a-zA-Z])")
RE_ASSISTED = re.compile(r"^\s*Assisted-by\s*:\s*\S+", re.I | re.M)
RE_SOB = re.compile(r"^\s*Signed-off-by\s*:\s*\S+", re.I | re.M)
RE_FIXES = re.compile(r"^\s*(Fixes|Closes|Resolves|Link)\s*:\s*\S+", re.I | re.M)
RE_FEATURE_HINT = re.compile(r"\b(feat|feature|FR|新功能|提案|proposal)\b", re.I)
# 环境线索（上游版本/commit + OS/设备/运行环境）
RE_ENV_HINT = re.compile(
    r"\b\d+\.\d+(\.\d+)?\b|\b[0-9a-f]{7,40}\b|kernel\s+\d|Linux\s+\d|"
    r"Android\s+\d|Ubuntu|Debian|Arch|Fedora|GNOME|Phosh|device|设备|真机", re.I)
# 实质性数据（数字/寄存器/夹具/测试数），只贴 URL 不算
RE_SUBSTANTIVE = re.compile(
    r"0x[0-9a-fA-F]{2,}|\b\d+\s*(tests?|例|passed|pass|ms|s|%|bytes?|MB|KB|fps|Hz|px|dp|x\d+)\b"
    r"|\b\d+\s*[x×]\s*\d+\b|\b\d{3,}\b", re.I)
# 超前承诺/未来计划（本件只说本件）
RE_OVER_PROMISE = re.compile(
    r"\b(will also|we will|shall|plan(ned|ning)?\s+to|future work|"
    r"in (a )?future|follow[- ]?up|roadmap|TODO|later on)\b"
    r"|后续|以后|将来|下一步|将会|未来|计划", re.I)
# 本地下游私有改动痕迹
RE_DOWNSTREAM = re.compile(
    r"\b(our fork|downstream[- ]only|local[- ]only|fork[- ]only|only in our)\b"
    r"|私有改动|下游私有|本地下游", re.I)
# 因果/根因归因措辞（U26：无实证不得归因；未确认只写「待确认」）
# 注意只匹配断言式措辞，避免误伤「根因未确认/根因待确认」这类撤回表述。
RE_ATTRIBUTION = re.compile(
    r"\b(root[- ]cause|caused\s+by|because\s+of|due\s+to|results?\s+from|"
    r"looks\s+like|seems\s+like|probably\s+(?:the\s+)?(?:cause|reason|bug)|"
    r"is\s+likely\s+(?:caused|due|the\s+cause)|the\s+(?:bug|issue|problem)\s+is\s+in)\b"
    r"|(?:根因|根本原因|原因|问题)\s*(?:是|为|在于|就是|[:：])"
    r"|因为|由于|导致|源于|造成|看起来是|像是|怀疑是|推断是", re.I)
# 归因实证锚点（--attribution-evidence 必须含至少一项可核对证据，不接受「看起来像」）
RE_ATTRIBUTION_EVIDENCE = re.compile(
    r"\b[\w./-]+\.[A-Za-z0-9]+:\d+\b"
    r"|\b(?:reproduced|repro\s+steps?|confirmed\s+by|measured|observed)\b"
    r"|\b\d+\s*(?:tests?|例|passed|failed|fail)\b"
    r"|0x[0-9a-fA-F]{2,}"
    r"|https?://\S+"
    r"|\b(?:go test|flutter test|pytest|cargo test|npm test|logcat|dmesg|journalctl|backtrace)\b"
    r"|实测|复现步骤|已确认|报告者确认", re.I)

# 通道/类型 → 长度硬线（soft=WARN, hard=FAIL）
LENGTH_LIMITS = {
    ("github", "issue"): (1600, 3200, 40, 80),
    ("github", "pr"): (1200, 2400, 30, 60),
    ("github", "reply"): (None, None, 12, 22),
    ("gitlab", "issue"): (1600, 3200, 40, 80),
    ("gitlab", "mr"): (1200, 2400, 30, 60),
    ("gitlab", "pr"): (1200, 2400, 30, 60),
    ("gitlab", "reply"): (None, None, 12, 22),
    ("kernel-mail", "patch"): (None, None, 20, 40),
    ("kernel-mail", "cover"): (None, None, 30, 60),
    ("kernel-mail", "reply"): (None, None, 12, 22),
    ("kernel-mail", "issue"): (None, None, 12, 22),  # 非标准，按短邮件
}
KERNEL_LINE_WIDTH = 75

FLOOD_FAIL = {"prs_24h": 5, "comments_24h": 6, "prs_7d": 12, "comments_7d": 15}
FLOOD_WARN = {"prs_24h": 3, "comments_24h": 3, "prs_7d": 6, "comments_7d": 8}

# 披露策略：这些 repo/渠道默认强制 Assisted-by
DISCLOSURE_REQUIRED_REPOS = ("world/phosh/", "torvalds/linux", "linux")
DISCLOSURE_REQUIRED_CHANNELS = ("kernel-mail",)


# ---------------------------------------------------------------- 基础工具

def _now_iso():
    return _dt.datetime.now(_dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def _read_text(path):
    if path == "-":
        return sys.stdin.read()
    return Path(path).read_text(encoding="utf-8", errors="replace")


def _read_json(path):
    try:
        return json.loads(Path(path).read_text(encoding="utf-8"))
    except Exception:
        return None


def _run(cmd, timeout=60):
    """跑子进程，返回 (rc, out)。缺命令 → (127, msg)。"""
    try:
        p = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout)
        return p.returncode, (p.stdout or "") + (p.stderr or "")
    except FileNotFoundError as e:
        return 127, str(e)
    except subprocess.TimeoutExpired:
        return 124, f"timeout after {timeout}s"


def _short(s, n=180):
    s = " ".join(str(s).split())
    return s if len(s) <= n else s[: n - 1] + "…"


class Result:
    def __init__(self):
        self.rows = []
    def add(self, rid, level, msg):
        self.rows.append({"id": rid, "level": level, "msg": msg})

    def ok(self, rid, msg):
        self.add(rid, "PASS", msg)

    def warn(self, rid, msg):
        self.add(rid, "WARN", msg)

    def fail(self, rid, msg):
        self.add(rid, "FAIL", msg)

    def skip(self, rid, msg):
        self.add(rid, "SKIP", msg)

    @property
    def fails(self):
        return [r for r in self.rows if r["level"] == "FAIL"]

    @property
    def warns(self):
        return [r for r in self.rows if r["level"] == "WARN"]

    @property
    def skips(self):
        return [r for r in self.rows if r["level"] == "SKIP"]

    def exit_code(self, strict=False, style="legacy"):
        if self.fails:
            return 1
        if style == "cpg":
            if self.skips:
                return 77
            if strict and self.warns:
                return 1
            return 0
        # legacy upstream-gate: 0/1/2 口径（保持旧调用方/技能不回退）
        if strict and self.warns:
            return 1
        return 0


# ---------------------------------------------------------------- blocklist

def _blocklist_path():
    """显式 CPG_BLOCKLIST > STATE_DIR/blocklist.tsv（若存在）> 仓内 data/blocklist.tsv（vendored）。"""
    env = os.environ.get("CPG_BLOCKLIST")
    if env:
        return Path(env)
    sp = STATE_DIR / "blocklist.tsv"
    if sp.exists():
        return sp
    rp = REPO_ROOT / "data" / "blocklist.tsv"
    return rp if rp.exists() else sp


def load_blocklist():
    rows = []
    p = _blocklist_path()
    if not p.exists():
        return rows
    for ln in p.read_text(encoding="utf-8").splitlines():
        if not ln.strip() or ln.lstrip().startswith("#"):
            continue
        parts = ln.rstrip("\n").split("\t")
        if len(parts) < 5:
            continue
        rows.append({
            "repo": parts[0].strip(),
            "scope": parts[1].strip().lower(),
            "status": parts[2].strip(),
            "date": parts[3].strip(),
            "reason": parts[4].strip(),
            "evidence": parts[5].strip() if len(parts) > 5 else "",
        })
    return rows


def _scope_matches(scope, kind):
    if scope in ("any", "*", ""):
        return True
    if scope == "pr":
        return kind in ("pr", "mr", "patch", "cover")
    if scope == "issue":
        return kind == "issue"
    if scope == "comment":
        return kind == "reply"
    return scope == kind


def _repo_matches(entry_repo, repo):
    if not repo:
        return False
    a = entry_repo.lower().rstrip("/")
    b = repo.lower().rstrip("/")
    return a == b or b.endswith("/" + a) or a.endswith("/" + b)


# ---------------------------------------------------------------- 各规则

def check_blocklist(R, repo, kind, override=None, draft_review=False):
    if not repo:
        R.skip("U14", "未给 --repo，跳过已知拒绝名单检查")
        return
    hits = [e for e in load_blocklist()
            if _repo_matches(e["repo"], repo) and _scope_matches(e["scope"], kind)]
    if not hits:
        R.ok("U14", f"{repo} 不在拒绝名单")
        return
    for e in hits:
        msg = f"{e['repo']} [{e['scope']}] {e['status']} {e['date']}: {e['reason']}"
        if override:
            R.warn("U14", msg + f"（--override-blocklist 放行：{_short(override, 80)}）")
        elif draft_review:
            R.warn("U14", msg + "（--draft-review：只做草稿评审，不构成投递许可）")
        else:
            R.fail("U14", msg + f"；证据：{e['evidence']}")


def check_placement(R, args, text):
    if args.placement and args.placement.strip():
        comp = args.placement.split(":", 1)[0].strip()
        if comp and len(comp) >= 3 and comp.lower() not in text.lower():
            R.warn("U1", f"落点组件名 '{comp}' 未出现在草稿正文（确认读者能看出放哪）")
        else:
            R.ok("U1", f"落点已声明：{_short(args.placement, 100)}")
    else:
        R.fail("U1", "缺 --placement（格式 '组件/层: 为什么属于这里'；先问落点再写）")


def check_motivation(R, args):
    if args.motivation and args.motivation.strip():
        R.ok("U2", f"动机已声明：{_short(args.motivation, 100)}")
    else:
        R.fail("U2", "缺 --motivation（一句用户可见收益/回归防护；答不出就别提）")


def check_reuse(R, args):
    is_feature = bool(args.feature) or bool(RE_FEATURE_HINT.search(args.kind or ""))
    if args.reuse and args.reuse.strip():
        R.ok("U3", f"复用了：{_short(args.reuse, 100)}")
    elif is_feature:
        R.fail("U3", "feature 类缺 --reuse（列出仓内已有 API/文件:行，证明不是新造轮子）")
    else:
        R.warn("U3", "未给 --reuse（bugfix 可接受；若能指出复用点更好）")


def check_dedup(R, args):
    if not args.dedup_evidence:
        R.fail("U4", "缺 --dedup-evidence（先跑 upstream-gate dedup：state=all、不限时间、同义词≥3、issue+MR 两边）")
        return
    p = Path(args.dedup_evidence)
    if not p.exists():
        R.fail("U4", f"查重证据不存在：{p}")
        return
    raw = p.read_text(encoding="utf-8", errors="replace")
    data = None
    try:
        data = json.loads(raw)
    except Exception:
        data = None
    if isinstance(data, dict) and str(data.get("schema", "")).startswith("upstream-gate/dedup"):
        kws = data.get("keywords") or []
        errs = []
        if len({str(k).strip().lower() for k in kws if str(k).strip()}) < 3:
            errs.append("同义词 <3 组")
        if str(data.get("state", "")).lower() != "all":
            errs.append("state != all")
        if not data.get("all_time"):
            errs.append("非全历史(all_time)")
        scope = " ".join(str(x).lower() for x in (data.get("scope") or []))
        if not (("issue" in scope) and ("pull" in scope or "mr" in scope or "merge" in scope)):
            errs.append("未同时查 issue 与 PR/MR")
        if data.get("branches_scanned") is not True:
            errs.append("未扫草案分支(branches_scanned)")
        if args.repo and data.get("repo") and not _repo_matches(data["repo"], args.repo):
            errs.append(f"repo 不一致({data.get('repo')})")
        if errs:
            R.fail("U4", "查重证据不合格：" + "；".join(errs))
            return
        hits = data.get("hits") or []
        branch_hits = data.get("branch_hits") or []
        if hits or branch_hits:
            total = len(hits) + len(branch_hits)
            if not args.attach_decision or not args.attach_decision.strip():
                R.fail("U4", f"查重有 {total} 条命中（issue/PR={len(hits)} 分支={len(branch_hits)}），"
                       "缺 --attach-decision（attach:<URL/编号> 或 new:<为何不能贴入>）")
            elif not re.match(r"^(attach|new)\s*[:：]", args.attach_decision.strip(), re.I):
                R.fail("U4", "--attach-decision 须以 attach:<URL/编号> 或 new:<理由> 开头")
            elif re.match(r"^attach", args.attach_decision.strip(), re.I):
                R.ok("U4", f"查重命中 {total} 条，选择贴入已有线：{_short(args.attach_decision, 90)}")
            else:
                R.warn("U4", f"查重命中 {total} 条，选择另起一线：{_short(args.attach_decision, 90)}（确认已说明为何不能贴入）")
        else:
            R.ok("U4", f"查重通过（{len(set(kws))} 组同义词 / state=all / 全历史 / issue+PR / 分支）")
        return
    # 纯文本证据：要求 4 个标记
    low = raw.lower()
    missing = []
    if not re.search(r"state\s*[=:]\s*all", low):
        missing.append("state=all")
    if not re.search(r"all[- ]time|不限时间|全历史", low):
        missing.append("全历史")
    if len(re.findall(r"[,\uFF0C/]", raw)) < 2 or not re.search(r"同义词|synonym", low):
        missing.append("同义词≥3")
    if not (re.search(r"\bissue", low) and re.search(r"\b(mr|merge|pull)", low)):
        missing.append("issue+MR")
    if missing:
        R.fail("U4", "文本查重证据缺标记：" + ",".join(missing))
    else:
        R.ok("U4", "查重证据（文本）含全部标记")


def check_asked_first(R, args):
    need = bool(args.feature) or bool(args.new_semantics)
    if args.asked_first and re.search(r"https?://\S+", args.asked_first):
        R.ok("U5", f"先问证据：{_short(args.asked_first, 90)}")
    elif need:
        R.fail("U5", "新功能/新语义缺 --asked-first <issue URL>（先发 issue 问落点，再写代码）")
    else:
        R.ok("U5", "非新功能，不要求先问")


def check_channel(R, args):
    need = args.kind in ("pr", "mr", "patch", "cover")
    if not args.channel_evidence:
        if args.offline:
            R.skip("U6", "离线模式且无 --channel-evidence：通道可用性未核")
        elif need:
            R.fail("U6", "缺 --channel-evidence（先跑 upstream-gate probe；避开 droidloom 类 PR 通道关闭）")
        else:
            R.warn("U6", "缺 --channel-evidence（issue 通道未核）")
        return
    data = _read_json(args.channel_evidence)
    if not isinstance(data, dict):
        R.fail("U6", f"通道证据不是 JSON：{args.channel_evidence}")
        return
    errs = []
    if data.get("archived"):
        errs.append("仓库已归档")
    if args.kind == "issue" and data.get("issues_enabled") is False:
        errs.append("issues 已关闭")
    if args.kind in ("pr", "mr", "patch", "cover") and data.get("pulls_enabled") is False:
        errs.append("PR/MR 通道已关闭")
    if args.repo and data.get("repo") and not _repo_matches(data["repo"], args.repo):
        errs.append(f"repo 不一致({data.get('repo')})")
    if errs:
        R.fail("U6", "通道检查失败：" + "；".join(errs))
    else:
        R.ok("U6", "通道可用（非归档、对应入口开启）")
        return data


def _commit_msg_part(text):
    """对补丁取 `---` 之前的 commit message；对普通草稿取全文。"""
    lines = text.splitlines()
    for i, ln in enumerate(lines):
        if ln.strip() == "---":
            return "\n".join(lines[:i])
    for i, ln in enumerate(lines):
        if ln.startswith("diff --git"):
            return "\n".join(lines[:i])
    return text


def _split_sections(text):
    """按 `^## ` 拆为 (标题, 正文) 段；标题无 `##` 时标题为空。"""
    parts = re.split(r"(?m)^(##\s+.*)$", text)
    out = []
    if parts and not parts[0].lstrip().startswith("##"):
        out.append(("", parts[0]))
        parts = parts[1:]
    for i in range(0, len(parts) - 1, 2):
        out.append((parts[i].strip(), parts[i + 1]))
    return out

def _allowed_sections(args):
    cfg = _profile_cfg(args)
    return [s.lower() for s in (cfg.get("sections_allow") or [])]

def _section_allowed(title, allow):
    t = re.sub(r"^#+\s*", "", title).strip().lower()
    return any(t.startswith(a) for a in allow)

def check_length_and_noise(R, args, text):
    cfg = _profile_cfg(args)
    key = (args.channel, args.kind)
    limits = cfg.get("length_limits") or {}
    if str(key) in limits or f"{args.channel}/{args.kind}" in limits:
        lim = limits.get(str(key)) or limits.get(f"{args.channel}/{args.kind}")
        soft_c, hard_c, soft_l, hard_l = lim
    else:
        soft_c, hard_c, soft_l, hard_l = LENGTH_LIMITS.get(key, (1200, 2400, 30, 60))
    body = _commit_msg_part(text) if args.channel == "kernel-mail" and args.kind in ("patch", "cover") else text
    lines = body.splitlines()
    n_lines = len(lines)
    n_chars = len(body)
    allow = _allowed_sections(args)
    # 允许小节：整段豁免模板/表格/长度噪声（仅白名单小节）
    noise_text_parts = []
    if allow:
        for title, sec in _split_sections(body):
            if not _section_allowed(title, allow):
                noise_text_parts.append(title + "\n" + sec)
        noise_body = "\n".join(noise_text_parts)
    else:
        noise_body = body
    bad = False
    # 行数（若配置了 sections_allow 且全文都在白名单小节，仍用 override 长度值）
    if n_lines > hard_l:
        R.fail("U7", f"长度：{n_lines} 行 > 硬线 {hard_l}（软线 {soft_l}）")
        bad = True
    elif n_lines > soft_l:
        R.warn("U7", f"长度：{n_lines} 行 > 软线 {soft_l}（同仓 merged 常态很短）")
        bad = True
    # 字符数
    if soft_c:
        if n_chars > hard_c:
            R.fail("U7", f"长度：{n_chars} 字符 > 硬线 {hard_c}（软线 {soft_c}）")
            bad = True
        elif n_chars > soft_c:
            R.warn("U7", f"长度：{n_chars} 字符 > 软线 {soft_c}")
            bad = True
    # 内核行宽
    if args.channel == "kernel-mail" and args.kind in ("patch", "cover"):
        wide = [i + 1 for i, ln in enumerate(lines) if len(ln) > KERNEL_LINE_WIDTH
                and not ln.startswith(">")]
        if wide:
            R.warn("U7", f"行宽 >{KERNEL_LINE_WIDTH} 的行：{wide[:8]}")
            bad = True
    # markdown 噪声（白名单小节内豁免）
    if RE_H4.search(noise_body):
        R.fail("U7", "含 #### 及更深标题（模板腔）")
        bad = True
    if len(RE_TABLE_ROW.findall(noise_body)) >= 2:
        R.fail("U7", "含 markdown 表格（上游极少用）")
        bad = True
    if RE_EMOJI.search(noise_body):
        R.fail("U7", "含 emoji")
        bad = True
    if RE_TEMPLATE_SECTION.search(noise_body):
        R.fail("U7", "含 ## Problem/Solution 式模板小节")
        bad = True
    # AI 腔
    hits = [p for p in RED_PHRASES if re.search(p, noise_body, re.I)]
    if hits:
        R.fail("U7", "判红词/句式：" + "，".join(hits[:6]))
        bad = True
    # 无数字形容词
    adj_hits = [p for p in WARN_ADJ if re.search(p, noise_body, re.I)]
    if len(adj_hits) >= 2 and not re.search(r"\d", body):
        R.warn("U7", "连续无数字形容词：" + "，".join(adj_hits[:5]))
        bad = True
    if RE_TEST_NARRATIVE.search(noise_body):
        R.warn("U7", "测试叙述句（跑挂了才需要写测试过没过）")
        bad = True
    if not bad:
        R.ok("U7", f"长度/噪声通过（{n_lines} 行 / {n_chars} 字符）")


def check_evidence(R, args, text):
    hits = [name for name, rx in RE_EVIDENCE if rx.search(text)]
    if hits:
        R.ok("U8", "证据锚点：" + "，".join(hits[:5]))
    else:
        R.fail("U8", "缺证据锚点（file:line / 命令 / 测试数 / 真机读数 / URL 任一）")
    # 回帖/草稿里写本地 commit（reviewer 没有你的树）
    if args.kind == "reply" and RE_LOCAL_COMMIT.search(text):
        R.fail("U8", "回帖里写了本地 commit（reviewer 无法复核）；投补丁或给公开 URL")
    elif args.kind != "reply":
        for m in RE_LOCAL_COMMIT.finditer(text):
            seg = m.group(0)
            # 若同句含 URL 则放过
            if "http" not in text[max(0, m.start() - 80): m.end() + 80]:
                R.warn("U8", f"引用了本地 commit '{seg}'（无 URL）；上游看不到你的本地树")
                break


def check_disclosure(R, args, text):
    cfg = _profile_cfg(args)
    auto_required = args.channel in DISCLOSURE_REQUIRED_CHANNELS
    if args.repo and any(x in args.repo.lower() for x in DISCLOSURE_REQUIRED_REPOS):
        auto_required = True
    if "disclosure_required" in cfg:
        auto_required = bool(cfg.get("disclosure_required"))
    required = args.require_disclosure if getattr(args, "require_disclosure", None) is not None else auto_required
    alt = re.search(cfg.get("disclosure_alt", ""), text, re.I) if cfg.get("disclosure_alt") else None
    if RE_ASSISTED.search(text) or alt:
        R.ok("U9", "已含披露（Assisted-by 或仓允许的披露形态）")
    elif required:
        R.fail("U9", "缺 Assisted-by: <tool>（commit 尾 + PR/MR 描述各一行；不写长免责段）")
    else:
        R.warn("U9", "未含 Assisted-by（该仓未强制；建议仍披露）")


# A reply subject may itself contain [PATCH]. Only the original thread and
# the payload tell us whether this is discussion or another submission.
_REPLY_HEADERS = {"to", "cc", "subject", "in-reply-to", "references",
                  "mime-version", "content-type", "content-transfer-encoding"}
_MID = r"<[^<>@\s]+@[^<>@\s]+>"
_PATCH_LINE = re.compile(
    r"^\s*(?:diff\s|index\s+[0-9a-f]+\.\.|---(?:\s|$)|\+\+\+|@@|\*\*\*\s|Index:|"
    r"GIT binary patch|(?:new|deleted) file mode |(?:old|new) mode |(?:rename|copy) (?:from|to) |"
    r"(?:base-commit|prerequisite-patch-id|Subject|Content-\S+|Attach|From):|From [0-9a-f]{40}\b|"
    r"\[\s*(?:RFC\s+)?PATCH\b|[+-](?!\d+\s)|```|~~~|#\s*(?:include|define|ifn?def)\b|"
    r".*(?:[;{}]|/\*)\s*$|\w+\s*(?:=|->).*;)", re.I)


def kernel_discussion(text, args):
    """Accept only the sender's plain-text, in-thread draft format. Never decode
    an arbitrary MIME payload as prose or drop a guessed first paragraph."""
    if args.patch or args.series or not args.thread:
        raise ValueError("需要 --thread 原信，不能同时指定 --patch/--series")
    headers, sep, body = text.partition("\n\n")
    if not sep or not body.strip() or '=?' in headers or re.search(r"[^\t\n -~]", text):
        raise ValueError("需要完整的 ASCII 邮件头、空行和正文")
    msg = Parser(policy=email.policy.default).parsestr(text)
    names = [n.lower() for n in msg.keys()]
    if (msg.defects or msg.get_unixfrom() or msg.get_payload() != body or
            set(names) - _REPLY_HEADERS or
            len(names) != len(set(names)) or any(h.defects for h in msg.values()) or
            not msg.get('To') or any(not a.domain for k in ('To', 'Cc') if k in msg
                                     for a in msg[k].addresses)):
        raise ValueError("信头异常、重复或含附件/不支持的字段")
    if (msg.get_content_type() != 'text/plain' or msg.is_multipart() or
            set(msg['Content-Type'].params if 'Content-Type' in msg else ()) - {'charset'} or
            msg.get_content_charset('us-ascii') not in ('us-ascii', 'utf-8') or
            msg.get('Content-Transfer-Encoding', '7bit').lower() not in ('7bit', '8bit')):
        raise ValueError("只接受未编码的单段 text/plain，附件/补丁走系列门")
    mid = msg.get('In-Reply-To', '').strip()
    refs = msg.get('References', '').split()
    if not refs or refs[-1] != mid or not all(re.fullmatch(_MID, x) for x in refs):
        raise ValueError("In-Reply-To 与 References 末尾须为同一原信 MID")
    parent = BytesParser(policy=email.policy.default).parsebytes(Path(args.thread).read_bytes())
    subject = ' '.join(msg.get('Subject', '').split())
    original = ' '.join(parent.get('Subject', '').split())
    chain = parent.get('References', '').split()
    if not chain and re.fullmatch(_MID, parent.get('In-Reply-To', '').strip()):
        chain = parent['In-Reply-To'].split()
    if (parent.defects or parent.get_all('Message-ID') != [mid] or refs != chain + [mid] or
            len(parent.get_all('Subject', [])) != 1 or not original or
            not re.match(r'(?i)^re:\s+', subject) or
            re.sub(r'(?i)^(re:\s*)+', '', subject) != re.sub(r'(?i)^(re:\s*)+', '', original)):
        raise ValueError("原信 MID、引用链或主题不匹配")
    part = parent.get_body(preferencelist=('plain',))
    if part is None or not (source := part.get_content()).strip():
        raise ValueError("原信缺纯文本")
    quoted = {line.rstrip() for line in source.splitlines()} | {''}
    prose = []
    for line in body.splitlines():
        if line.startswith('>'):
            if line[1:].removeprefix(' ').rstrip() not in quoted:
                raise ValueError("引文不在原信中")
        elif _PATCH_LINE.match(line):
            raise ValueError("疑似未引用的补丁/代码，走补丁门核验 DCO")
        elif line.strip() and not RE_ASSISTED.match(line) and not RE_SOB.match(line):
            prose.append(line)
    if not prose:
        raise ValueError("没有自有讨论正文")
    return body, mid


def check_trailers(R, args, text, discussion=False):
    body = _commit_msg_part(text) if args.channel == "kernel-mail" else text
    if discussion and not args.dco:
        R.ok("U10", "原线程纯讨论，无补丁：DCO 不适用（不代签）")
    elif RE_SOB.search(body):
        R.ok("U10", "含 Signed-off-by")
    elif args.channel == "kernel-mail" or args.dco:
        R.fail("U10", "缺 Signed-off-by（内核或项目明确要求 DCO）")
    else:
        R.warn("U10", "正文无 Signed-off-by；非内核不默认要求，项目明确要求时用 --dco，勿代签")
    if args.issue:
        if RE_FIXES.search(body) or re.search(rf"#{args.issue}\b", body):
            R.ok("U10", f"已关联 issue #{args.issue}")
        else:
            R.warn("U10", f"给了 --issue {args.issue} 但正文没有 Fixes/Closes/#{args.issue}")


def check_scope(R, args):
    n = args.topic_count
    if n > 2:
        R.fail("U11", f"topic-count={n} > 2（拆成单主题；大礼包会被要求 split）")
    elif n > 1:
        R.warn("U11", f"topic-count={n} > 1（尽量单主题）")
    else:
        R.ok("U11", "单主题")
    if args.files_changed is not None:
        if args.files_changed > 30:
            R.fail("U11", f"files-changed={args.files_changed} > 30（改动过大，先拆）")
        elif args.files_changed > 10:
            R.warn("U11", f"files-changed={args.files_changed} > 10")
        else:
            R.ok("U11", f"files-changed={args.files_changed}")


def check_flood(R, args):
    need = args.kind in ("pr", "mr", "reply")
    if not args.flood_evidence:
        if args.offline:
            R.skip("U12", "离线模式且无 --flood-evidence：未核批量/刷屏")
        elif need:
            R.fail("U12", "缺 --flood-evidence（先跑 upstream-gate flood；避开刚开通道就批量投 26 个 PR）")
        else:
            R.warn("U12", "缺 --flood-evidence（issue 也建议核一下近期频率）")
        return
    data = _read_json(args.flood_evidence)
    if not isinstance(data, dict):
        R.fail("U12", f"频率证据不是 JSON：{args.flood_evidence}")
        return
    if args.repo and data.get("repo") and not _repo_matches(data["repo"], args.repo):
        R.fail("U12", f"频率证据 repo 不一致（{data.get('repo')}）")
        return
    merged = int(data.get("my_merged_total", 0) or 0)
    if merged > 0:
        fail = {}
        warn = {"prs_24h": 15, "comments_24h": 20, "prs_7d": 25, "comments_7d": 30}
    else:
        fail = {"prs_24h": 5, "comments_24h": 3, "prs_7d": 12, "comments_7d": 10}
        warn = {"prs_24h": 3, "comments_24h": 2, "prs_7d": 6, "comments_7d": 6}
    bad = False
    for k in set(list(fail) + list(warn)):
        v = int(data.get(k, 0) or 0)
        if k in fail and v >= fail[k]:
            R.fail("U12", f"{k}={v} ≥ 硬线 {fail[k]}（无历史合并档：冷/敌意通道批量刷屏）")
            bad = True
        elif v >= warn[k]:
            R.warn("U12", f"{k}={v} ≥ 软线 {warn[k]}（有成功史，仅提示）" if merged > 0
                   else f"{k}={v} ≥ 软线 {warn[k]}")
            bad = True
    if not bad:
        R.ok("U12", "近期频率正常（prs_24h=%s comments_24h=%s merged_total=%s）" %
             (data.get("prs_24h", 0), data.get("comments_24h", 0), merged))


def check_style_backend(R, args, text, tmpdir):
    """内核补丁 → msg-style-check.py；回帖 → mail-style-audit.py。"""
    if args.kind in ("patch", "cover") and args.channel == "kernel-mail":
        if not STYLE_CHECK.exists():
            R.skip("U13", f"后端缺失：{STYLE_CHECK}")
            return
        target = args.patch or args.draft
        rc, out = _run(["python3", str(STYLE_CHECK), str(target)], timeout=60)
        if rc == 1:
            R.fail("U13", "msg-style-check.py 判红：" + _short(out, 220))
        elif rc in (2, 127):
            R.warn("U13", "msg-style-check.py WARN/环境：" + _short(out, 220))
        else:
            R.ok("U13", "msg-style-check.py 绿")
        return
    if args.kind == "reply":
        if not MAIL_AUDIT.exists():
            R.skip("U13", f"后端缺失：{MAIL_AUDIT}")
            return
        d = Path(tmpdir) / "reply.txt"
        d.write_text(text, encoding="utf-8")
        cmd = ["python3", str(MAIL_AUDIT)]
        if args.thread:
            cmd += ["--thread", args.thread]
        cmd.append(str(d))
        rc, out = _run(cmd, timeout=60)
        if rc == 0:
            R.ok("U13", "mail-style-audit.py 绿")
        elif rc == 2:
            R.warn("U13", "mail-style-audit.py WARN/SKIP：" + _short(out, 240))
        else:
            R.fail("U13", f"mail-style-audit.py rc={rc}：" + _short(out, 240))
        return
    R.ok("U13", "该 kind 不需要回帖风格后端")


def check_reply_scope(R, channel, parent_mid, *, signed_or_dco):
    """Classify the workflow, not the reviewer. Re: and Assisted-by alone
    cannot distinguish discussion from reporting an AI-discovered bug."""
    if channel.get('thread') != parent_mid:
        R.fail('U15', '请备稿方在 --channel-evidence 的 thread 记录对应原信 MID（含尖括号）')
    elif channel.get('reply_scope') == 'reporter-only':
        R.fail('U15', '须本人报送：只交付材料，不进入助手回信队列')
    elif signed_or_dco:
        R.fail('U15', '涉及签署，不能作为普通回信排期；按补丁或项目要求处理')
    elif channel.get('reply_scope') != 'discussion':
        R.fail('U15', '备稿方须按任务来源区分 reply_scope：discussion 或 reporter-only；不明不排期')
    else:
        R.ok('U15', '原线程普通讨论：由 send-gate 核对同版批准；本回执不证明审阅或授权')
        return 'discussion'


def check_reviewed_by(R, args):
    if args.reviewed_by and args.reviewed_by.strip():
        R.ok("U15", f"人工核对：{args.reviewed_by}")
    else:
        R.warn("U15", "未给 --reviewed-by（确认：不看 AI 输出，你能口述每处改动为什么吗？）")


def check_env(R, args, text):
    """U16：交代清楚环境与改动意图（上游版本 + OS/设备/运行环境）。"""
    need = args.kind in ("issue", "pr", "mr", "patch", "cover")
    if not need:
        R.ok("U16", "回帖不要求环境段（引用原线程环境即可）")
        return
    if not (args.env and args.env.strip()):
        R.fail("U16", "缺 --env（上游版本/commit + OS/设备/运行环境；读者要能复现你的环境）")
        return
    if not RE_ENV_HINT.search(args.env + "\n" + text):
        R.warn("U16", "--env/正文未看到版本号、commit、OS/设备等环境线索")
    else:
        R.ok("U16", f"环境已声明：{_short(args.env, 90)}")


def check_repro(R, args, text):
    """U17：原代码什么问题 + 最小复现 + 关键数据佐证。"""
    need = args.kind in ("issue", "pr", "mr", "patch", "cover") and not args.feature
    if not need:
        R.ok("U17", "feature/回帖不强制最小复现")
        return
    if not (args.repro and args.repro.strip()):
        R.fail("U17", "缺 --repro（最小复现步骤：在什么输入/调用下原代码错了）")
    else:
        R.ok("U17", f"最小复现已声明：{_short(args.repro, 90)}")
    if not (RE_SUBSTANTIVE.search(text) or RE_SUBSTANTIVE.search(args.repro or "")):
        R.fail("U17", "缺关键数据佐证（实测数字/寄存器/夹具/测试数；只贴 URL 不算）")


def check_attribution(R, args, text):
    """U26：根因/因果归因必须有实证；无实证只许写待确认并向报告者列所需信息。"""
    m = RE_ATTRIBUTION.search(text)
    if not m:
        R.ok("U26", "无因果归因措辞")
        return
    ev = (getattr(args, "attribution_evidence", "") or "").strip()
    if not ev:
        R.fail("U26", f"含归因措辞 '{m.group(0)}' 但无 --attribution-evidence（未复现/未确认的根因只许写『待确认』并列出所需信息，禁据此开 PR）")
        return
    if len(ev) < 12 or not RE_ATTRIBUTION_EVIDENCE.search(ev):
        R.fail("U26", f"--attribution-evidence 无实证锚点：{_short(ev, 100)}（需复现步骤/日志命令输出/file:line/测试名与数字/报告者确认）")
        return
    R.ok("U26", f"归因有实证：{_short(ev, 90)}")


def check_changes(R, args, text):
    """U18：改动面、纳入现有框架、新定义可评审、无下游私货、不超前承诺。"""
    body = _commit_msg_part(text) if args.channel == "kernel-mail" else text
    need = args.kind in ("pr", "mr", "patch", "cover")
    if need:
        if args.changes and args.changes.strip():
            R.ok("U18", f"改动面已声明：{_short(args.changes, 90)}")
        else:
            R.fail("U18", "缺 --changes（一句话说清补丁改了什么；不能只说'修了点东西'）")
    if args.new_semantics:
        if args.new_definition_review and re.search(r"https?://\S+", args.new_definition_review):
            R.ok("U18", f"新定义交维护者评审：{_short(args.new_definition_review, 80)}")
        else:
            R.fail("U18", "--new-semantics 缺 --new-definition-review <URL>（新 API/新语义定义权须交维护者评审）")
    cfg = _profile_cfg(args)
    allow = _allowed_sections(args)
    m = RE_OVER_PROMISE.search(body)
    if m:
        exempt = False
        if allow:
            for title, sec in _split_sections(body):
                if _section_allowed(title, allow) and re.search(m.group(0), sec, re.I):
                    # 只当该小节内 "follow up/Not in scope" 类句式被豁免
                    if any(a in title.lower() for a in ("not in scope", "not in this pr", "out of scope")):
                        exempt = True
                    break
        if cfg.get("over_promise_allow") and any(
                re.search(p, m.group(0), re.I) for p in cfg.get("over_promise_allow")):
            exempt = True
        if not exempt:
            R.fail("U18", f"超前承诺/未来计划：'{m.group(0)}'（本件只说本件，不承诺后续）")
    m = RE_DOWNSTREAM.search(body)
    if m:
        R.fail("U18", f"含本地下游私有改动痕迹：'{m.group(0)}'（剥离私有改动后再提）")


def check_file_overlap(R, args):
    """U20：文件级查重（仅当给 --files-changed-list 或 profile 要求时启用）。"""
    fcl = getattr(args, "files_changed_list", "")
    if not fcl:
        return
    try:
        mine = {ln.strip() for ln in Path(fcl).read_text(encoding="utf-8").splitlines() if ln.strip()}
    except Exception as e:
        R.fail("U20", f"读不了 --files-changed-list：{e}")
        return
    data = _read_json(getattr(args, "dedup_evidence", "") or "") or {}
    if data.get("files_fetched") is not True:
        R.fail("U20", "查重证据缺文件级字段（需 files_fetched=true 与 pulls[].files[]）")
        return
    pulls = data.get("pulls") or []
    if not isinstance(pulls, list) or not pulls:
        R.fail("U20", "查重证据 pulls[] 为空或缺失（不得因未采文件而假绿）")
        return
    overlaps = []
    for pr in pulls:
        if not isinstance(pr, dict):
            R.fail("U20", "pulls[] 项不是对象")
            return
        miss = [k for k in ("number", "state", "head_ref", "files") if k not in pr or pr.get(k) in (None, "")]
        if miss or not isinstance(pr.get("files"), list) or not pr.get("files"):
            R.fail("U20", f"pulls[] 项缺必填字段 {miss or ['files']}（不得漏字段假绿）")
            return
        inter = set(pr.get("files") or []) & mine
        if inter and str(pr.get("state")).lower() in ("open", "closed"):
            overlaps.append((pr.get("number"), sorted(inter)))
    if overlaps:
        dec = (getattr(args, "attach_decision", "") or "").strip()
        if not dec:
            R.fail("U20", f"文件级撞车命中 {overlaps[:3]}，缺 --attach-decision（attach/adjacent/new:file:<file>）")
        elif re.match(r"^(attach|adjacent|new)\s*[:：]", dec, re.I):
            R.ok("U20", f"文件级撞车 {len(overlaps)} 处，已给决策：{_short(dec, 80)}")
        else:
            R.fail("U20", "--attach-decision 须以 attach:/adjacent:/new: 开头并写明重叠文件")
    else:
        R.ok("U20", f"文件级查重无重叠（查 {len(pulls)} 个 PR / 本草稿 {len(mine)} 文件）")


def check_reply_lint(R, args, text):
    """U21：回帖送达/本地路径/裸 sha/时间戳；发后回读校验。"""
    if args.kind == "reply":
        if re.search(r"@\s*/tmp/\S*|^@/tmp", text, re.M):
            R.fail("U21", "回帖含 @/tmp 本地路径（发送事故形态）；改用 gh ... -F 并回读正文")
        if re.search(r"(?<![\w.])/(?:home|root)/\S+", text) or "~/" in text:
            R.fail("U21", "回帖含本地绝对路径/家目录路径")
        lint = re.sub(r'https?://\S+', '', text) if args.channel == 'kernel-mail' else text
        for m in RE_BARE_SHA.finditer(lint):
            if args.channel == 'kernel-mail' or "http" not in text[max(0, m.start() - 80): m.end() + 80]:
                R.fail("U21", f"回帖含裸本地 commit sha '{m.group(0)}'（无 URL）")
                break
        if re.search(r"\b20\d\d-\d\d-\d\d[T ]\d\d:\d\d", text):
            R.fail("U21", "回帖含原始时间戳日志")
        rounds = int(getattr(args, "reviewer_rounds", 0) or 0)
        if rounds > 0 and not getattr(args, "thread", ""):
            R.skip("U21", "reviewer 轮次>0 但未给 --thread，无法做逐条对应/parroting 检查")
        elif not any(r["id"] == "U21" for r in R.fails):
            R.ok("U21", "回帖文本 lint 通过")
    # 发后回读：--posted-body 文件对比草稿（确定性、离线）
    pb = getattr(args, "posted_body", "")
    if pb:
        try:
            posted = Path(pb).read_text(encoding="utf-8", errors="replace")
        except Exception as e:
            R.fail("U22", f"读不了 --posted-body：{e}")
        else:
            if "@/tmp" in posted or "@/tmp" in text:
                R.fail("U22", "posted body 含 @/tmp（送达事故）")
            elif posted.strip() != text.strip():
                R.fail("U22", "posted body 与本地草稿不一致（可能发成了路径/旧版本）")
            else:
                R.ok("U22", "posted body 与草稿一致且无本地路径")


def check_verify_receipt(R, args):
    """U22：--verify-receipt 校验 receipt TTL/哈希绑定（record/verify 共用）。"""
    vr = getattr(args, "verify_receipt", "")
    if not vr:
        return
    data = _read_json(vr)
    if not isinstance(data, dict):
        R.fail("U22", f"verify receipt 不是 JSON：{vr}")
        return
    if data.get("rc") not in (0, None):
        R.fail("U22", f"receipt rc={data.get('rc')} 不是 0")
    ttl = data.get("ttl_until")
    if not ttl:
        R.fail("U22", "receipt 缺 ttl_until")
    else:
        try:
            t = _dt.datetime.strptime(ttl, "%Y-%m-%dT%H:%M:%SZ").replace(tzinfo=_dt.timezone.utc)
            if _dt.datetime.now(_dt.timezone.utc) > t:
                R.fail("U22", f"receipt 已过期（ttl_until={ttl}）")
        except Exception:
            R.fail("U22", f"ttl_until 格式不可解析：{ttl}")
    if getattr(args, "series", ""):
        cur = series_sha256(args.series)
        if not cur:
            R.fail("U22", f"系列目录无补丁可算哈希：{args.series}")
        elif data.get("series_sha256") and data.get("series_sha256") != cur:
            R.fail("U22", "receipt 的 series_sha256 与当前系列不一致（旧 receipt 复用/系列已改）")
        elif not data.get("series_sha256"):
            R.fail("U22", "receipt 缺 series_sha256")
    if getattr(args, "draft", ""):
        try:
            cur = (_sha256_file(args.draft) if data.get("kernel_discussion") else
                   hashlib.sha256(_read_text(args.draft).encode("utf-8")).hexdigest())
        except Exception:
            cur = ""
        if not cur or data.get("draft_sha256") != cur:
            R.fail("U22", "receipt 的 draft_sha256 缺失或与当前草稿不一致")
    if getattr(args, 'kernel_reply', False):
        checks = data.get('results') or []
        needed = {'U1', 'U2', 'U3', 'U4', 'U5', 'U6', 'U7', 'U8', 'U9', 'U10', 'U11',
                  'U12', 'U13', 'U14', 'U15', 'U16', 'U17', 'U19', 'U21', 'U26'}
        if (not args.draft or args.series or data.get('schema') != SCHEMA_RECEIPT or
                data.get('rc') != 0 or data.get('engine') != 'cpg' or
                data.get('kind') != 'reply' or data.get('channel') != 'kernel-mail' or
                data.get('repo') != 'kernel-mail' or data.get('kernel_discussion') is not True or
                data.get('reply_scope') != 'discussion' or
                data.get('profile') or data.get('strict') is not True or
                not isinstance(checks, list) or
                any(not isinstance(r, dict) or r.get('level') != 'PASS' for r in checks) or
                not needed <= {r.get('id') for r in checks}):
            R.fail("U22", "需要原线程完整回信的严格全绿回执，不能用系列、草稿预审或缺项回执")
        try:
            start = _dt.datetime.strptime(data['generated_at'], '%Y-%m-%dT%H:%M:%SZ')
            end = _dt.datetime.strptime(ttl, '%Y-%m-%dT%H:%M:%SZ')
            now = _dt.datetime.now(_dt.timezone.utc).replace(tzinfo=None)
            if not (start.date() == now.date() and start <= now < end <= start + _dt.timedelta(hours=4)):
                raise ValueError
        except (KeyError, TypeError, ValueError):
            R.fail('U22', '回信回执须为当日 UTC、有效期不超过 4 小时')


def apply_advisory(R, args):
    """profile.advisory_rules: 把指定规则的 FAIL 降为 WARN（仅用于内容评审 profile）。"""
    adv = set(_profile_cfg(args).get("advisory_rules") or [])
    if not adv:
        return
    for r in R.rows:
        if r["id"] in adv and r["level"] == "FAIL":
            r["level"] = "WARN"
            r["msg"] = "[advisory] " + r["msg"]


def load_prefs():
    rows = []
    p = _prefs_path()
    if not p.exists():
        return rows
    for ln in p.read_text(encoding="utf-8").splitlines():
        if not ln.strip() or ln.lstrip().startswith("#"):
            continue
        parts = ln.rstrip("\n").split("\t")
        if len(parts) < 6:
            continue
        rows.append({
            "repo": parts[0].strip(), "dimension": parts[1].strip().lower(),
            "preference": parts[2].strip(), "gate": parts[3].strip(),
            "evidence": parts[4].strip(), "date": parts[5].strip(),
        })
    return rows


def check_preferences(R, args):
    """U19：该仓真人回复有明确倾向时，必须跑对应特化门禁并给证据。"""
    if not args.repo:
        R.skip("U19", "未给 --repo，跳过真人偏好检查")
        return
    rows = [r for r in load_prefs() if _repo_matches(r["repo"], args.repo)]
    if not rows:
        R.ok("U19", "该仓未登记真人偏好（若已出现风格/命名/路线/调用/频率偏好，先登记 preferences.tsv）")
        return
    dims = sorted({r["dimension"] for r in rows})
    if not args.preference_evidence:
        R.fail("U19", f"该仓有真人偏好维度 {','.join(dims)}，缺 --preference-evidence JSON（逐维说明已跑特化门禁）")
        return
    data = _read_json(args.preference_evidence)
    if not isinstance(data, dict):
        R.fail("U19", f"偏好证据不是 JSON：{args.preference_evidence}")
        return
    if args.repo and data.get("repo") and not _repo_matches(data["repo"], args.repo):
        R.fail("U19", f"偏好证据 repo 不一致（{data.get('repo')}）")
        return
    applied = data.get("applied") or []
    have = {str(a.get("dimension", "")).lower() for a in applied if a.get("gate")}
    missing = [d for d in dims if d not in have]
    if missing:
        R.fail("U19", f"真人偏好维度 {','.join(missing)} 未跑特化门禁（--preference-evidence 缺 applied）")
    else:
        R.ok("U19", f"已按真人偏好跑特化门禁：{','.join(dims)}")


# ---------------------------------------------------------------- check 主流程

def _backends_info(paths):
    out = {}
    for name, p in (paths or {}).items():
        pp = _expand(p)
        out[name] = {"path": str(pp), "exists": pp.exists(), "sha256": _sha256_file(pp)}
    return out

def _write_and_print(args, R, receipt, tag):
    style = getattr(args, "exit_style", "legacy")
    rc = R.exit_code(strict=args.strict, style=style)
    receipt["rc"] = rc
    receipt["exit_style"] = style
    receipt["counts"] = {
        "pass": sum(1 for r in R.rows if r["level"] == "PASS"),
        "warn": len(R.warns),
        "fail": len(R.fails),
        "skip": len(R.skips),
    }
    receipt["results"] = R.rows
    if not args.no_receipt:
        if getattr(args, "receipt_file", ""):
            fp = Path(args.receipt_file)
            fp.parent.mkdir(parents=True, exist_ok=True)
            fp.write_text(json.dumps(receipt, ensure_ascii=False, indent=1), encoding="utf-8")
            (fp.parent / "latest.json").write_text(json.dumps(receipt, ensure_ascii=False, indent=1), encoding="utf-8")
            # 旧路径的 consumer（extension/技能）固定读 RECEIPT_DIR/receipts；同份 receipt 也落那里
            rdir = RECEIPT_DIR
            rdir.mkdir(parents=True, exist_ok=True)
            safe = str(tag).replace("/", "-")
            name = f"{_dt.datetime.now(_dt.timezone.utc).strftime('%Y%m%dT%H%M%SZ')}-{safe}.json"
            (rdir / name).write_text(json.dumps(receipt, ensure_ascii=False, indent=1), encoding="utf-8")
            (rdir / "latest.json").write_text(json.dumps(receipt, ensure_ascii=False, indent=1), encoding="utf-8")
        else:
            rdir = Path(args.receipt_dir) if args.receipt_dir else RECEIPT_DIR
            rdir.mkdir(parents=True, exist_ok=True)
            safe = str(tag).replace("/", "-")
            name = f"{_dt.datetime.now(_dt.timezone.utc).strftime('%Y%m%dT%H%M%SZ')}-{safe}.json"
            (rdir / name).write_text(json.dumps(receipt, ensure_ascii=False, indent=1), encoding="utf-8")
            (rdir / "latest.json").write_text(json.dumps(receipt, ensure_ascii=False, indent=1), encoding="utf-8")
    if args.json:
        print(json.dumps(receipt, ensure_ascii=False, indent=1))
    else:
        for r in R.rows:
            print(f"[{r['level']:4}] {r['id']} {r['msg']}")
        print(f"== {tag} rc={rc} (FAIL={len(R.fails)} WARN={len(R.warns)} SKIP={len(R.skips)}) ==")
    return rc

def _verdict_of(out):
    m = re.search(r"^VERDICT:\s*(RED|WARN|GREEN)", out, re.M)
    return m.group(1) if m else ""

WAIVABLE_RULES = {"K1"}


def parse_waivers(raw_list):
    """解析 --waive RULE=REASON：规则必须在白名单、理由非空；否则抛 ValueError（fail-closed）。"""
    waivers = {}
    for item in raw_list or []:
        if "=" not in item:
            raise ValueError(f"需要 RULE=REASON 形态：{item!r}")
        rule, reason = item.split("=", 1)
        rule, reason = rule.strip().upper(), reason.strip()
        if not rule or not reason:
            raise ValueError(f"规则与理由均不得为空：{item!r}")
        if rule not in WAIVABLE_RULES:
            raise ValueError(f"规则 {rule} 不支持豁免（可豁免：{','.join(sorted(WAIVABLE_RULES))}）")
        waivers[rule] = reason
    return waivers


def cmd_check_kernel(args, cfg):
    """y700-kernel profile：不靠声明式参数；只对拍内核门后端 + 系列 cover 完整性。"""
    try:
        waivers = parse_waivers(getattr(args, "waive", []))
    except ValueError as e:
        print(f"invalid --waive: {e}", file=sys.stderr)
        return 2
    R = Result()
    backends = cfg.get("backends") or {}
    required = bool(cfg.get("backend_required", True))
    patches = []
    if args.series:
        patches = series_patches(args.series)
    if not patches and getattr(args, "patch", ""):
        patches = [Path(args.patch)]
    if not patches:
        R.fail("K0", f"无补丁可检（series={args.series or '-'}）")
        receipt = {
            "schema": SCHEMA_RECEIPT, "schema_rev": 2, "engine": "cpg",
            "generated_at": _now_iso(), "profile": args.profile,
            "channel": args.channel, "kind": args.kind, "repo": args.repo or "",
            "strict": bool(args.strict), "ttl_until": _ttl_iso(cfg.get("ttl_hours", 24)),
            "series_sha256": series_sha256(args.series) if args.series else "",
            "backends": _backends_info(backends),
            "disabled_rules": cfg.get("disabled_rules") or {},
            "rules_owner": cfg.get("rules_owner", ""),
            "waivers": waivers,
        }
        return _write_and_print(args, R, receipt, f"{args.profile}/{args.kind}")
    # K1: style 后端逐枚
    style_path = backends.get("msg_style") or str(STYLE_CHECK)
    sp = _expand(style_path)
    if not sp.exists():
        (R.fail if required else R.skip)("K1", f"style 后端缺失：{sp}")
    else:
        for p in patches:
            rc, out = _run(["python3", str(sp), str(p)], timeout=90)
            v = _verdict_of(out)
            if rc == 0:
                R.ok("K1", f"msg-style 绿 {p.name}")
            elif rc == 1 and "K1" in waivers:
                R.warn("K1", f"msg-style 判红 {p.name} 已豁免（理由: {waivers['K1']}）({v or 'no-verdict'}): {_short(out, 120)}")
            elif rc == 1:
                R.fail("K1", f"msg-style 判红 {p.name} ({v or 'no-verdict'}): {_short(out, 120)}")
            elif rc == 2:
                R.warn("K1", f"msg-style WARN {p.name}")
            else:
                R.fail("K1", f"msg-style 环境/超时 {p.name} rc={rc}")
    # K2: clean 后端系列
    clean_path = backends.get("clean_check") or ""
    cp = _expand(clean_path) if clean_path else Path("")
    if not clean_path or not cp.exists():
        (R.fail if required else R.skip)("K2", f"clean 后端缺失：{cp}")
    else:
        if args.series:
            cmd = ["python3", str(cp), "--series", str(args.series)]
        else:
            cmd = ["python3", str(cp), "--name", args.name or (Path(args.draft).stem if args.draft else "series")]
            for p in patches:
                cmd += ["--patch", str(p)]
        if getattr(args, "reviewer", ""):
            cmd += ["--reviewer", args.reviewer]
        if getattr(args, "clean_strict", False):
            cmd += ["--strict-narrative"]
        rc, out = _run(cmd, timeout=120)
        v = _verdict_of(out)
        if rc == 0:
            R.ok("K2", "clean-check 绿")
        elif rc == 1:
            R.fail("K2", f"clean-check 判红: {_short(out, 180)}")
        elif rc == 2 and v == "WARN":
            R.warn("K2", f"clean-check 仅 WARN（narr 缺项；不判红）")
        elif rc == 2 and not v:
            R.fail("K2", f"backend-no-verdict (rc=2 无 VERDICT / ERROR): {_short(out, 180)}")
        else:
            R.fail("K2", f"clean-check 环境/超时 rc={rc}: {_short(out, 180)}")
    # A patch named "recover-..." is not a cover. A real 0/N cover doesn't
    # contain a patch payload; every other file has to satisfy U10 itself.
    missing_sob = []
    has_cover = False
    for p in patches:
        try:
            t = p.read_text(encoding="utf-8")
        except (OSError, UnicodeError):
            R.fail("U10", f"无法读取签署：{p.name}")
            missing_sob.append(p.name)
            continue
        header, _, payload = t.partition('\n\n')
        cover = re.search(r"(?im)^Subject: \[[^\]\n]*\bPATCH\b[^\]\n]*\b0+/(\d+)\]", header)
        if (cover and not has_cover and len(patches) > 1 and int(cover[1]) == len(patches) - 1
                and not re.search(r"(?im)^(?:Content-Disposition:|Content-Type: (?!text/plain)|"
                                  r"Content-Transfer-Encoding: (?![78]bit))", header)
                and not re.search(r"(?im)^\s*(?:diff --|--- |\+\+\+ |@@|GIT binary patch)", payload)):
            has_cover = True
            continue
        if not RE_SOB.search(_commit_msg_part(payload)):
            missing_sob.append(p.name)
    if len(patches) > 1:
        if has_cover:
            R.ok("U23", f"多枚系列有 cover（{len(patches)} 枚）")
        else:
            R.warn("U23", f"多枚系列（{len(patches)} 枚）缺 cover letter")
    if missing_sob:
        R.fail("U10", f"缺 Signed-off-by：{missing_sob[:5]}")
    else:
        R.ok("U10", "全部补丁含 Signed-off-by")
    ttl_h = cfg.get("ttl_hours", 24)
    receipt = {
        "schema": SCHEMA_RECEIPT, "schema_rev": 2, "engine": "cpg",
        "generated_at": _now_iso(), "profile": args.profile,
        "channel": args.channel or cfg.get("channel", "kernel-mail"),
        "kind": args.kind or cfg.get("kind", "patch"),
        "repo": args.repo or cfg.get("repo", ""),
        "series": str(args.series or ""),
        "series_sha256": series_sha256(args.series) if args.series else "",
        "inputs_sha256": series_sha256(args.series) if args.series else "",
        "ttl_until": _ttl_iso(ttl_h),
        "strict": bool(args.strict),
        "backends": _backends_info(backends),
        "disabled_rules": cfg.get("disabled_rules") or {},
        "rules_owner": cfg.get("rules_owner", ""),
        "waivers": waivers,
    }
    return _write_and_print(args, R, receipt, f"{args.profile}/{receipt['kind']}")

def _ttl_iso(hours):
    t = _dt.datetime.now(_dt.timezone.utc) + _dt.timedelta(hours=float(hours or 4))
    return t.strftime("%Y-%m-%dT%H:%M:%SZ")

def cmd_check(args):
    cfg = _profile_cfg(args)
    # profile 默认值
    if cfg:
        if not args.channel:
            args.channel = cfg.get("channel", "github")
        if not args.kind:
            args.kind = cfg.get("kind", "pr")
        if not args.repo and cfg.get("repo"):
            args.repo = cfg["repo"]
    if args.profile == "y700-kernel":
        return cmd_check_kernel(args, cfg)
    if args.draft in (None, ""):
        print("missing --draft", file=sys.stderr)
        return 2
    kernel_reply = args.channel == 'kernel-mail' and args.kind == 'reply'
    try:
        if kernel_reply:
            raw = sys.stdin.buffer.read() if args.draft == '-' else Path(args.draft).read_bytes()
            text = raw.decode('utf-8').replace('\r\n', '\n')
        else:
            text = _read_text(args.draft)
            raw = text.encode('utf-8')
    except Exception as e:
        print(f"cannot read draft: {e}", file=sys.stderr)
        return 2
    if not text.strip():
        print("FAIL U0 空草稿（空输入不得 PASS）")
        return 1

    R = Result()
    full_draft = text
    parent_mid = None
    if kernel_reply:
        try:
            text, parent_mid = kernel_discussion(full_draft, args)
        except (OSError, ValueError, LookupError, email.errors.MessageError) as exc:
            R.fail('U10', f'不能确认是原线程纯讨论：{exc}')
    # 顺序：名单 → 落点/动机/复用 → 查重/先问 → 通道/频率 → 文本 → 后端
    check_blocklist(R, args.repo, args.kind, args.override_blocklist,
                    draft_review=getattr(args, "draft_review", False))
    check_placement(R, args, text)
    check_motivation(R, args)
    check_reuse(R, args)
    check_dedup(R, args)
    check_file_overlap(R, args)
    check_asked_first(R, args)
    channel = check_channel(R, args) or {}
    check_length_and_noise(R, args, text)
    check_evidence(R, args, text)
    check_disclosure(R, args, text)
    if not kernel_reply or parent_mid:
        check_trailers(R, args, text, bool(parent_mid))
    check_scope(R, args)
    check_flood(R, args)
    with tempfile.TemporaryDirectory(prefix="upstream-gate-") as tmpdir:
        check_style_backend(R, args, full_draft, tmpdir)
    reply_scope = None
    if parent_mid and args.repo == 'kernel-mail' and not args.profile:
        reply_scope = check_reply_scope(R, channel, parent_mid,
                                        signed_or_dco=args.dco or bool(RE_SOB.search(text)))
    else:
        check_reviewed_by(R, args)
    check_env(R, args, text)
    check_repro(R, args, text)
    check_attribution(R, args, text)
    check_changes(R, args, text)
    check_preferences(R, args)
    check_reply_lint(R, args, text)
    check_verify_receipt(R, args)
    apply_advisory(R, args)
    esc_rows = check_escalation(R, args)
    peer_data = check_peer_review(R, args)

    ttl_h = cfg.get("ttl_hours", 4)
    receipt = {
        "schema": SCHEMA_RECEIPT,
        "schema_rev": 2,
        "engine": "cpg",
        "generated_at": _now_iso(),
        "profile": getattr(args, "profile", "") or "",
        "channel": args.channel,
        "kind": args.kind,
        "repo": args.repo or "",
        "draft": str(args.draft),
        "draft_sha256": hashlib.sha256(raw).hexdigest(),
        "inputs_sha256": hashlib.sha256(raw).hexdigest(),
        "kernel_discussion": bool(parent_mid) and not args.draft_review and not args.override_blocklist and not args.offline,
        "reply_scope": reply_scope,
        "ttl_until": _ttl_iso(ttl_h),
        "strict": bool(args.strict),
        "disabled_rules": cfg.get("disabled_rules") or {},
        "advisory_rules": cfg.get("advisory_rules") or [],
        "backends": _backends_info(cfg.get("backends") or {}),
        "escalations": esc_rows,
        "peer_review": peer_data,
        # 兼容旧消费者字段名（extension 仍认 schema=upstream-gate/receipt/1）
        "rc": 0,
    }
    return _write_and_print(args, R, receipt, f"{args.channel}/{args.kind}")


# ---------------------------------------------------------------- record / verify

def cmd_record(args):
    ledger = Path(args.ledger) if args.ledger else (STATE_DIR / "records.tsv")
    ledger.parent.mkdir(parents=True, exist_ok=True)
    row = [
        _now_iso(), args.repo or "", args.kind or "", args.series or "",
        args.draft or "",
        hashlib.sha256(_read_text(args.draft).encode("utf-8")).hexdigest() if args.draft else "",
        series_sha256(args.series) if args.series else "",
        args.url or "", args.reviewed_by or "",
    ]
    header = not ledger.exists()
    with ledger.open("a", encoding="utf-8") as f:
        if header:
            f.write("ts\trepo\tkind\tseries\tdraft\tdraft_sha256\tseries_sha256\turl\treviewed_by\n")
        f.write("\t".join(str(x).replace("\t", " ") for x in row) + "\n")
    print("RECORDED", ledger)
    return 0

def cmd_verify(args):
    if not args.receipt:
        print("missing --receipt", file=sys.stderr)
        return 2
    R = Result()
    class A: pass
    a = A()
    a.receipt = args.receipt
    a.series = args.series or ""
    a.draft = args.draft or ""
    a.verify_receipt = args.receipt
    a.kernel_reply = args.kernel_reply
    check_verify_receipt(R, a)
    if not R.rows:
        R.ok("U22", "receipt 校验通过")
    for r in R.rows:
        print(f"[{r['level']:4}] {r['id']} {r['msg']}")
    if R.fails:
        return 1
    return 0



# ---------------------------------------------------------------- dedup

def _gh_api_json(args_list):
    rc, out = _run(["gh", "api"] + args_list, timeout=45)
    if rc != 0:
        return None, out
    try:
        return json.loads(out), out
    except Exception:
        return None, out


def cmd_dedup(args):
    kws = [k.strip() for k in args.keywords.split(",") if k.strip()]
    if len(set(k.lower() for k in kws)) < 3:
        print("dedup 需要 >=3 组同义词：--keywords 'a,b,c'", file=sys.stderr)
        return 2
    hits = []
    backend = None
    if args.forge == "github":
        backend = "gh api search/issues (state=all, issues+pulls)"
        for kw in kws:
            rc, out = _run([
                "gh", "api", "-X", "GET", "search/issues",
                "-f", f"q=repo:{args.repo} {kw}",
                "-f", "per_page=30",
            ], timeout=45)
            if rc != 0:
                print(f"gh api search failed: {_short(out, 200)}", file=sys.stderr)
                return 2
            try:
                d = json.loads(out)
            except Exception:
                return 2
            for it in (d.get("items") or []):
                hits.append({
                    "number": it.get("number"),
                    "title": it.get("title"),
                    "state": it.get("state"),
                    "isPullRequest": "pull_request" in it,
                    "updatedAt": it.get("updated_at"),
                    "_kw": kw,
                })
    elif args.forge == "gitlab":
        backend = "glab api"
        # 需要已登录且对目标 host 有 token；不在此时暴露 token
        proj_q = args.repo.replace("/", "%2F")
        for kw in kws:
            rc, out = _run([
                "glab", "api", f"projects/{proj_q}/search",
                "-f", f"scope=issues", "-f", f"search={kw}",
                "-f", "per_page=20",
            ], timeout=45)
            if rc != 0:
                print(f"glab api failed: {_short(out, 200)}", file=sys.stderr)
                return 2
            try:
                items = json.loads(out)
            except Exception:
                return 2
            for it in items:
                hits.append({
                    "number": it.get("iid"), "title": it.get("title"),
                    "state": it.get("state"), "isPullRequest": False,
                    "updatedAt": it.get("updated_at"), "_kw": kw,
                })
    else:
        return 2
    # 扫草案/推进中的分支名（要求 1：先看是否已有推进中的草案分支）
    branch_hits = []
    branches_scanned = False
    try:
        if args.forge == "github":
            rc_b, out_b = _run(["gh", "api", "-X", "GET",
                                f"repos/{args.repo}/branches",
                                "-f", "per_page=100"], timeout=45)
            if rc_b == 0:
                bl = json.loads(out_b)
                branches_scanned = True
                for b in bl:
                    nm = str(b.get("name", ""))
                    mkw = [k for k in kws if k.lower() in nm.lower()]
                    if mkw:
                        branch_hits.append({"name": nm, "kw": mkw})
        elif args.forge == "gitlab":
            proj_q = args.repo.replace("/", "%2F")
            rc_b, out_b = _run(["glab", "api",
                                f"projects/{proj_q}/repository/branches",
                                "-f", "per_page=100"], timeout=45)
            if rc_b == 0:
                bl = json.loads(out_b)
                branches_scanned = True
                for b in bl:
                    nm = str(b.get("name", ""))
                    mkw = [k for k in kws if k.lower() in nm.lower()]
                    if mkw:
                        branch_hits.append({"name": nm, "kw": mkw})
    except Exception:
        branches_scanned = False
    # 去重
    seen = {}
    for h in hits:
        n = h.get("number")
        if n not in seen:
            h2 = dict(h)
            h2["_kw"] = [h["_kw"]]
            seen[n] = h2
        else:
            seen[n]["_kw"].append(h["_kw"])
    uniq = list(seen.values())
    ev = {
        "schema": SCHEMA_DEDUP,
        "generated_at": _now_iso(),
        "forge": args.forge,
        "backend": backend,
        "repo": args.repo,
        "keywords": kws,
        "state": "all",
        "all_time": True,
        "scope": ["issues", "pulls", "branches"],
        "hits": uniq,
        "branches_scanned": branches_scanned,
        "branch_hits": branch_hits,
    }
    if args.out:
        Path(args.out).parent.mkdir(parents=True, exist_ok=True)
        Path(args.out).write_text(json.dumps(ev, ensure_ascii=False, indent=1), encoding="utf-8")
    print(json.dumps({"hits": len(uniq), "branch_hits": len(branch_hits),
                      "branches_scanned": branches_scanned,
                      "items": [{"number": h.get("number"), "state": h.get("state"),
                                 "isPullRequest": h.get("isPullRequest"),
                                 "title": _short(h.get("title"), 80),
                                 "kw": h.get("_kw")} for h in uniq[:30]],
                      "branch_matches": branch_hits[:20]},
                     ensure_ascii=False, indent=1))
    return 1 if (uniq or branch_hits) else 0


# ---------------------------------------------------------------- flood / probe

def cmd_probe(args):
    if args.forge == "github":
        data, err = _gh_api_json([f"repos/{args.repo}"])
        if data is None:
            print(f"probe failed: {_short(err, 200)}", file=sys.stderr)
            return 2
        ev = {
            "schema": SCHEMA_CHANNEL,
            "generated_at": _now_iso(),
            "forge": "github",
            "repo": args.repo,
            "archived": bool(data.get("archived")),
            "issues_enabled": bool(data.get("has_issues")),
            "pulls_enabled": bool(data.get("has_pull_requests")),
            "permissions": data.get("permissions") or {},
        }
    elif args.forge == "gitlab":
        proj_q = args.repo.replace("/", "%2F")
        rc, out = _run(["glab", "api", f"projects/{proj_q}"], timeout=45)
        data = None
        if rc == 0:
            try:
                data = json.loads(out)
            except Exception:
                data = None
        if data is None:
            print(f"probe failed: {_short(out, 200)}", file=sys.stderr)
            return 2
        ev = {
            "schema": SCHEMA_CHANNEL,
            "generated_at": _now_iso(),
            "forge": "gitlab",
            "repo": args.repo,
            "archived": bool(data.get("archived")),
            "issues_enabled": bool(data.get("issues_enabled", True)),
            "pulls_enabled": bool(data.get("merge_requests_enabled", True)),
            "permissions": {},
        }
    else:
        return 2
    if args.out:
        Path(args.out).parent.mkdir(parents=True, exist_ok=True)
        Path(args.out).write_text(json.dumps(ev, ensure_ascii=False, indent=1), encoding="utf-8")
    print(json.dumps(ev, ensure_ascii=False, indent=1))
    bad = ev["archived"] or (not ev["issues_enabled"]) or (not ev["pulls_enabled"])
    return 1 if bad else 0


def _parse_time(s):
    try:
        return _dt.datetime.fromisoformat(s.replace("Z", "+00:00"))
    except Exception:
        return None


def cmd_flood(args):
    now = _dt.datetime.now(_dt.timezone.utc)
    since = now - _dt.timedelta(days=7)
    if args.forge == "github":
        rc, out = _run(["gh", "api", "user", "--jq", ".login"], timeout=30)
        me = out.strip() if rc == 0 else ""
        if not me:
            print(f"flood: 无法取得当前 gh 用户：{_short(out, 200)}", file=sys.stderr)
            return 2
        # 我方在该 repo 的 PR（近 7 天 created）
        rc, out = _run(["gh", "api", "-X", "GET", "search/issues",
                        "-f", f"q=repo:{args.repo} author:@me is:pr",
                        "-f", "per_page=100"], timeout=45)
        if rc != 0:
            print(f"flood failed: {_short(out, 200)}", file=sys.stderr)
            return 2
        try:
            d = json.loads(out)
        except Exception:
            return 2
        items = d.get("items") or []
        prs_24h = prs_7d = 0
        for it in items:
            t = _parse_time(it.get("created_at", ""))
            if not t or t < since:
                continue
            prs_7d += 1
            if t >= now - _dt.timedelta(hours=24):
                prs_24h += 1
        # 历史已合并 PR 数（决定阈值档位）
        my_merged_total = 0
        rc3, out3 = _run(["gh", "api", "-X", "GET", "search/issues",
                          "-f", f"q=repo:{args.repo} author:@me is:pr is:merged",
                          "-f", "per_page=1"], timeout=45)
        if rc3 == 0:
            try:
                my_merged_total = int(json.loads(out3).get("total_count") or 0)
            except Exception:
                my_merged_total = 0
        # 我方 issue/PR 评论：repo issues/comments?since=7d，过滤 user.login
        comments_24h = comments_7d = 0
        since_iso = since.strftime("%Y-%m-%dT%H:%M:%SZ")
        page = 1
        while page <= 5:
            rc2, out2 = _run(["gh", "api", "-X", "GET",
                              f"repos/{args.repo}/issues/comments",
                              "-f", f"since={since_iso}",
                              "-f", "sort=created", "-f", "direction=desc",
                              "-f", "per_page=100", "-f", f"page={page}"], timeout=45)
            if rc2 != 0:
                print(f"flood comments failed: {_short(out2, 200)}", file=sys.stderr)
                return 2
            try:
                arr = json.loads(out2)
            except Exception:
                return 2
            if not arr:
                break
            for c in arr:
                if (c.get("user") or {}).get("login") != me:
                    continue
                t = _parse_time(c.get("created_at", ""))
                if not t or t < since:
                    continue
                comments_7d += 1
                if t >= now - _dt.timedelta(hours=24):
                    comments_24h += 1
            if len(arr) < 100:
                break
            page += 1
        ev = {
            "schema": SCHEMA_FLOOD,
            "generated_at": _now_iso(),
            "forge": "github",
            "repo": args.repo,
            "login": me,
            "my_merged_total": my_merged_total,
            "prs_24h": prs_24h, "prs_7d": prs_7d,
            "comments_24h": comments_24h, "comments_7d": comments_7d,
        }
    elif args.forge == "gitlab":
        print("gitlab flood 尚未接（请手工提供 --flood-evidence JSON）", file=sys.stderr)
        return 2
    else:
        return 2
    if args.out:
        Path(args.out).parent.mkdir(parents=True, exist_ok=True)
        Path(args.out).write_text(json.dumps(ev, ensure_ascii=False, indent=1), encoding="utf-8")
    print(json.dumps(ev, ensure_ascii=False, indent=1))
    over, _warn = _flood_levels(ev)
    return 1 if over else 0


def _flood_levels(data):
    """按历史已合并 PR 数选档：有成功史只 WARN；无历史（冷通道/敌意通道）才 FAIL。"""
    merged = int(data.get("my_merged_total", 0) or 0)
    if merged > 0:
        fail = {}
        warn = {"prs_24h": 15, "comments_24h": 20, "prs_7d": 25, "comments_7d": 30}
    else:
        fail = {"prs_24h": 5, "comments_24h": 3, "prs_7d": 12, "comments_7d": 10}
        warn = {"prs_24h": 3, "comments_24h": 2, "prs_7d": 6, "comments_7d": 6}
    over = any(int(data.get(k, 0) or 0) >= v for k, v in fail.items())
    w = any(int(data.get(k, 0) or 0) >= v for k, v in warn.items())
    return over, w


# ---------------------------------------------------------------- blocklist / rules

def cmd_blocklist(args):
    rows = load_blocklist()
    if args.json:
        print(json.dumps(rows, ensure_ascii=False, indent=1))
    else:
        for e in rows:
            print(f"{e['repo']}\t{e['scope']}\t{e['status']}\t{e['date']}\t{e['reason']}")
    return 0


RULES_TEXT = """upstream-gate 规则表（U1–U26）
U1  落点：--placement "组件/层: 为什么属于这里"
U2  动机：--motivation "用户可见收益/回归防护"
U3  复用：--reuse "文件:行 或 API"（feature 必需）
U4  查重：--dedup-evidence（state=all/全历史/同义词>=3/issue+PR/分支）；命中需 --attach-decision
U5  先问：--asked-first URL（feature 或 --new-semantics 必需）
U6  通道：--channel-evidence（probe 输出；PR/MR 必需）
U7  长度/噪声：通道硬线 + AI 腔/模板/表格/emoji（内核调 msg-style-check.py）
U8  证据：file:line / 命令 / 测试数 / 真机读数 / URL；回帖不写本地 commit
U9  披露：Assisted-by: <tool>（内核/GNOME 强制）
U10 trailer：Signed-off-by / Fixes|Closes|#N
U11 单项：--topic-count（默认 1）/ --files-changed
U12 频率：--flood-evidence（prs_24h>=5 或 comments_24h>=6 判红）
U13 回帖伦理：mail-style-audit.py（M1–M8；缺后端 SKIP）
U14 已知拒绝名单：~/.pi/agent/state/upstream-gate/blocklist.tsv（缺省回落 kernel/upstream/cpg/data/blocklist.tsv）
U15 普通内核回信：--channel-evidence 中 thread / reply_scope 分流，send-gate 核同版批准；其他：--reviewed-by NAME
U16 环境与意图：--env（上游版本/commit + OS/设备）+ 正文 why
U17 问题与复现：--repro + 实质性数据（数字/寄存器/夹具/测试数）
U18 改动面：--changes / --new-definition-review URL / 禁下游私货 / 禁超前承诺
U19 真人偏好：~/.pi/agent/state/upstream-gate/preferences.tsv + --preference-evidence
U20 文件级查重：--files-changed-list + dedup pulls[].files（缺字段必红）
U21 回帖 lint：本地路径/@/tmp/裸 sha/原始时间戳；--posted-body 发后回读
U22 台账绑定：record/verify 校验 TTL/ttl_until + draft/series sha256
U23 系列 cover：多枚系列缺 cover → WARN（y700-kernel profile）
U24 负反馈升级：escalation.tsv strikes 1→WARN 2→FAIL 3→BLOCK（feedback 子命令）
U25 可选 peer 评审：--peer-review JSON（独立复核存档；profile 可要求）
U26 无实证归因：因果/根因措辞需 --attribution-evidence 实证；未确认只写「待确认」，禁据此开 PR
"""


def cmd_rules(args):
    if getattr(args, "json", False):
        cfg = load_config()
        print(json.dumps({
            "schema": "cpg/rules/1",
            "rules": ["U1", "U2", "U3", "U4", "U5", "U6", "U7", "U8", "U9", "U10",
                      "U11", "U12", "U13", "U14", "U15", "U16", "U17", "U18", "U19",
                      "U20", "U21", "U22", "U23", "U24", "U25", "U26"],
            "profiles": sorted((cfg.get("profiles") or {}).keys()),
        }, ensure_ascii=False, indent=1))
    else:
        print(RULES_TEXT)
    return 0


def cmd_prefs(args):
    rows = load_prefs()
    if args.repo:
        rows = [r for r in rows if _repo_matches(r["repo"], args.repo)]
    if args.json:
        print(json.dumps(rows, ensure_ascii=False, indent=1))
    else:
        for r in rows:
            print(f"{r['repo']}\t{r['dimension']}\t{r['preference']}\t"
                  f"{r['gate']}\t{r['evidence']}\t{r['date']}")
    return 0


# ---------------------------------------------------------------- selftest

def cmd_selftest(_args):
    tmp = Path(tempfile.mkdtemp(prefix="upstream-gate-selftest-"))
    good = (
        "fix(linux): reset stale fullscreen state on startup\n\n"
        "A window closed while fullscreen is restored as fullscreen on the next start, "
        "which overlaps the Phosh top bar. Clear the stored flag on startup and restore "
        "to maximize when the saved bounds cover the work area.\n\n"
        "Reuses calcWindowBounds() (lib/utils/desktop/calc_window_position.dart:31) and "
        "the existing window_controller callbacks. Tested on device (3040x1902): 12 tests pass, "
        "analyze 0 issue.\n\n"
        "Signed-off-by: Qianhui Xu <x@example.com>\n"
        "Assisted-by: pi coding agent (LLM)\n"
    )
    verbose = "# Title\n\n" + "## Problem\n" + "This patch aims to comprehensively robustly improve things. " * 60 + "\n| a | b |\n|---|---|\n| 1 | 2 |\n"
    reply_bad = "You are right! I reviewed every line and checked every claim. Thanks so much, sorry, thank you. From now on I'll keep it brief. commit 1234abc\n"
    reply_good = "Changed both points: 1) dropped the extra commit, 2) guarded shouldMaximize to Linux only (lib/x.dart:42). Tests: 12 pass.\n"

    dedup_ok = tmp / "dedup-ok.json"
    dedup_ok.write_text(json.dumps({
        "schema": SCHEMA_DEDUP, "repo": "o/r", "keywords": ["a", "b", "c"],
        "state": "all", "all_time": True, "scope": ["issues", "pulls", "branches"],
        "hits": [], "branches_scanned": True, "branch_hits": [],
    }), encoding="utf-8")
    dedup_hit = tmp / "dedup-hit.json"
    dedup_hit.write_text(json.dumps({
        "schema": SCHEMA_DEDUP, "repo": "o/r", "keywords": ["a", "b", "c"],
        "state": "all", "all_time": True, "scope": ["issues", "pulls", "branches"],
        "hits": [{"number": 7, "title": "same thing", "isPullRequest": True}],
        "branches_scanned": True, "branch_hits": [],
    }), encoding="utf-8")
    dedup_bad = tmp / "dedup-bad.json"
    dedup_bad.write_text(json.dumps({
        "schema": SCHEMA_DEDUP, "repo": "o/r", "keywords": ["a"],
        "state": "open", "all_time": False, "scope": ["issues"], "hits": [],
    }), encoding="utf-8")
    chan_ok = tmp / "chan-ok.json"
    chan_ok.write_text(json.dumps({
        "schema": SCHEMA_CHANNEL, "repo": "o/r", "archived": False,
        "issues_enabled": True, "pulls_enabled": True, "permissions": {},
    }), encoding="utf-8")
    chan_bad = tmp / "chan-bad.json"
    chan_bad.write_text(json.dumps({
        "schema": SCHEMA_CHANNEL, "repo": "denialwm/droidloom", "archived": False,
        "issues_enabled": True, "pulls_enabled": False, "permissions": {},
    }), encoding="utf-8")
    flood_ok = tmp / "flood-ok.json"
    flood_ok.write_text(json.dumps({
        "schema": SCHEMA_FLOOD, "repo": "o/r",
        "prs_24h": 1, "prs_7d": 2, "comments_24h": 1, "comments_7d": 2,
        "my_merged_total": 2,
    }), encoding="utf-8")
    flood_bad = tmp / "flood-bad.json"
    flood_bad.write_text(json.dumps({
        "schema": SCHEMA_FLOOD, "repo": "o/r",
        "prs_24h": 26, "prs_7d": 26, "comments_24h": 6, "comments_7d": 6,
        "my_merged_total": 0,
    }), encoding="utf-8")
    flood_hist = tmp / "flood-hist.json"
    flood_hist.write_text(json.dumps({
        "schema": SCHEMA_FLOOD, "repo": "o/r", "my_merged_total": 14,
        "prs_24h": 18, "prs_7d": 19, "comments_24h": 25, "comments_7d": 33,
    }), encoding="utf-8")
    (tmp / "good.md").write_text(good, encoding="utf-8")
    (tmp / "verbose.md").write_text(verbose, encoding="utf-8")
    (tmp / "reply-bad.md").write_text(reply_bad, encoding="utf-8")
    (tmp / "reply-good.md").write_text(reply_good, encoding="utf-8")
    (tmp / "empty.md").write_text("   \n", encoding="utf-8")
    (tmp / "patch-good.patch").write_text(
        "Subject: [PATCH] foo: bar\n\nWhy this is needed.\n\n"
        "Measured 0x12 at reg (file.c:42). 12 tests pass.\n"
        "Signed-off-by: Qianhui Xu <x@example.com>\nAssisted-by: pi coding agent (LLM)\n\n---\n"
        "diff --git a/file.c b/file.c\n", encoding="utf-8")

    # ---- y700-kernel K1 waiver 夹具（T141：回复型 ping 的冻结文本豁免）----
    yk_series = tmp / "yk-series"
    yk_series.mkdir()
    (yk_series / "0001-fix-demo.patch").write_text(
        "From 0 Mon Sep 17 00:00:00 2001\n"
        "From: X <x@example.com>\n"
        "Subject: [PATCH 1/1] fix: demo\n\n"
        "Why this is needed.\n\n"
        "Signed-off-by: X <x@example.com>\n\n---\n"
        "diff --git a/a.c b/a.c\n", encoding="utf-8")
    yk_style = tmp / "yk-style.py"
    yk_style.write_text(
        'import sys\nprint("VERDICT: RED")\nprint("   RED: fixture verbose")\nsys.exit(1)\n',
        encoding="utf-8")
    yk_clean = tmp / "yk-clean.py"
    yk_clean.write_text('print("VERDICT: GREEN")\n', encoding="utf-8")
    yk_cfg = tmp / "yk-config.json"
    yk_cfg.write_text(json.dumps({"profiles": {"y700-kernel": {
        "mode": "adapter", "channel": "kernel-mail", "kind": "patch",
        "backend_required": True, "ttl_hours": 24,
        "backends": {"msg_style": str(yk_style), "clean_check": str(yk_clean)},
        "mandatory_rules": ["K1", "K2", "U10", "U23"],
    }}}), encoding="utf-8")
    yk_cmd = ["check", "--profile", "y700-kernel", "--channel", "kernel-mail",
              "--kind", "patch", "--series", str(yk_series), "--config", str(yk_cfg),
              "--exit-style", "cpg"]
    yk_receipt = tmp / "yk-waive-receipt.json"
    yk_state = tmp / "yk-state"

    base_pr = ["--channel", "github", "--kind", "pr", "--repo", "o/r",
               "--placement", "lib/x: Linux window logic", "--motivation", "top bar overlap",
               "--reuse", "calcWindowBounds file:31",
               "--env", "Phosh 47 / Linux 6.12 on device 3040x1902",
               "--repro", "close window while fullscreen then restart",
               "--changes", "clear stored fullscreen flag on startup",
               "--dedup-evidence", str(dedup_ok), "--channel-evidence", str(chan_ok),
               "--flood-evidence", str(flood_ok), "--reviewed-by", "tester",
               "--no-receipt", "--json"]
    base_reply = ["--channel", "github", "--kind", "reply", "--repo", "o/r"]
    overpromise_md = tmp / "overpromise.md"
    overpromise_md.write_text(good + "\nWe will also clean this up in a follow-up.\n", encoding="utf-8")
    private_md = tmp / "private.md"
    private_md.write_text(good + "\nThis downstream-only patch is for our fork.\n", encoding="utf-8")
    prefs_file = tmp / "preferences.tsv"
    prefs_file.write_text(
        "# repo\tdimension\tpreference\tgate\tevidence\tdate\n"
        "o/r\tstyle\tshort replies\tmail-style-audit\tthread.eml\t2026-12-18\n",
        encoding="utf-8")
    pref_ok = tmp / "pref-ok.json"
    pref_ok.write_text(json.dumps({"repo": "o/r", "applied": [
        {"dimension": "style", "gate": "mail-style-audit", "evidence": "ran"}]}), encoding="utf-8")
    pref_bad = tmp / "pref-bad.json"
    pref_bad.write_text(json.dumps({"repo": "o/r", "applied": []}), encoding="utf-8")

    cases = []
    def add(name, argv, want, env_extra=None):
        cases.append((name, argv, want, env_extra))

    no_arg = lambda argv, flag: [a for i, a in enumerate(argv)
                                 if a != flag and (i == 0 or argv[i-1] != flag)]

    add("good-github-pr", ["check", "--draft", str(tmp / "good.md")] + base_pr, 0)
    add("env-missing", ["check", "--draft", str(tmp / "good.md")] + no_arg(base_pr, "--env"), 1)
    add("repro-missing", ["check", "--draft", str(tmp / "good.md")] + no_arg(base_pr, "--repro"), 1)
    add("changes-missing", ["check", "--draft", str(tmp / "good.md")] + no_arg(base_pr, "--changes"), 1)
    add("overpromise", ["check", "--draft", str(overpromise_md)] + base_pr, 1)
    add("downstream-private", ["check", "--draft", str(private_md)] + base_pr, 1)
    add("new-semantics-needs-review", ["check", "--draft", str(tmp / "good.md"),
        "--new-semantics", "--asked-first", "https://github.com/o/r/issues/1"] + base_pr, 1)
    add("new-semantics-with-review", ["check", "--draft", str(tmp / "good.md"),
        "--new-semantics", "--asked-first", "https://github.com/o/r/issues/1",
        "--new-definition-review", "https://github.com/o/r/issues/2"] + base_pr, 0)
    add("dedup-hit-no-attach", ["check", "--draft", str(tmp / "good.md")] +
        [a if a != str(dedup_ok) else str(dedup_hit) for a in base_pr], 1)
    add("dedup-hit-attach", ["check", "--draft", str(tmp / "good.md"),
        "--attach-decision", "attach:https://github.com/o/r/pull/7"] +
        [a if a != str(dedup_ok) else str(dedup_hit) for a in base_pr], 0)
    add("prefs-missing-evidence", ["check", "--draft", str(tmp / "good.md")] + base_pr,
        1, {"UPSTREAM_GATE_PREFS": str(prefs_file)})
    add("prefs-evidence-bad", ["check", "--draft", str(tmp / "good.md"),
        "--preference-evidence", str(pref_bad)] + base_pr, 1,
        {"UPSTREAM_GATE_PREFS": str(prefs_file)})
    add("prefs-evidence-ok", ["check", "--draft", str(tmp / "good.md"),
        "--preference-evidence", str(pref_ok)] + base_pr, 0,
        {"UPSTREAM_GATE_PREFS": str(prefs_file)})
    add("verbose-fail", ["check", "--draft", str(tmp / "verbose.md")] + base_pr, 1)
    add("empty-not-pass", ["check", "--draft", str(tmp / "empty.md")] + base_pr, 1)
    add("missing-dedup", ["check", "--draft", str(tmp / "good.md")] + [a for a in base_pr if a not in (str(dedup_ok), "--dedup-evidence")], 1)
    add("bad-dedup", ["check", "--draft", str(tmp / "good.md")] +
        [a if a != str(dedup_ok) else str(dedup_bad) for a in base_pr], 1)
    add("blocklisted-repo", ["check", "--draft", str(tmp / "good.md")] +
        [a if a != "o/r" else "denialwm/droidloom" for a in base_pr] +
        ["--dedup-evidence", str(dedup_ok)], 1)
    add("channel-pulls-closed", ["check", "--draft", str(tmp / "good.md")] +
        [a if a != str(chan_ok) else str(chan_bad) for a in base_pr], 1)
    add("flood-over", ["check", "--draft", str(tmp / "good.md")] +
        [a if a != str(flood_ok) else str(flood_bad) for a in base_pr], 1)
    add("flood-history-warn-only", ["check", "--draft", str(tmp / "good.md")] +
        [a if a != str(flood_ok) else str(flood_hist) for a in base_pr], 0)
    add("feature-needs-asked", ["check", "--draft", str(tmp / "good.md"), "--feature"] + base_pr, 1)
    add("feature-with-asked", ["check", "--draft", str(tmp / "good.md"), "--feature",
                               "--asked-first", "https://github.com/o/r/issues/1"] + base_pr, 0)
    add("reply-bad", ["check", "--draft", str(tmp / "reply-bad.md")] + base_reply +
        ["--placement", "lib/x", "--motivation", "fix", "--offline", "--no-receipt"], 1)
    add("kernel-patch-good", ["check", "--draft", str(tmp / "patch-good.patch"),
                              "--channel", "kernel-mail", "--kind", "patch",
                              "--placement", "drivers/x: foo", "--motivation", "fix bar",
                              "--env", "Linux 6.12 / device",
                              "--repro", "echo 1 > reg triggers wrong value",
                              "--changes", "reset reg in probe",
                              "--repo", "o/r", "--reuse", "probe", "--reviewed-by", "fixture",
                              "--dedup-evidence", str(dedup_ok), "--channel-evidence", str(chan_ok),
                              "--flood-evidence", str(flood_ok), "--no-receipt"], 0)

    # ---- 新规则 U20-U22 / profile / exit-style 的自测夹具 ----
    (tmp / "reply-tmp.md").write_text("@/tmp/c1234.md\n", encoding="utf-8")
    (tmp / "reply-sha.md").write_text("fixed in 6f8cb78d without link\n", encoding="utf-8")
    files_hit = tmp / "dedup-files-hit.json"
    files_hit.write_text(json.dumps({
        "schema": SCHEMA_DEDUP, "repo": "o/r", "keywords": ["a", "b", "c"],
        "state": "all", "all_time": True, "scope": ["issues", "pulls", "branches"],
        "hits": [], "branches_scanned": True, "branch_hits": [],
        "files_fetched": True, "pulls": [
            {"number": 9, "state": "open", "head_ref": "fix/x", "files": ["lib/x.dart"]}]}),
        encoding="utf-8")
    files_missing = tmp / "dedup-files-missing.json"
    files_missing.write_text(json.dumps({
        "schema": SCHEMA_DEDUP, "repo": "o/r", "keywords": ["a", "b", "c"],
        "state": "all", "all_time": True, "scope": ["issues", "pulls", "branches"],
        "hits": [], "branches_scanned": True, "branch_hits": [],
        "files_fetched": True, "pulls": [
            {"number": 9, "state": "open", "head_ref": "fix/x"}]}),
        encoding="utf-8")
    (tmp / "files.txt").write_text("lib/x.dart\n", encoding="utf-8")

    rec_good = tmp / "rec-good.json"
    rec_good.write_text(json.dumps({"rc": 0, "ttl_until": _ttl_iso(4),
                                    "draft_sha256": hashlib.sha256(good.encode()).hexdigest()}), encoding="utf-8")
    rec_expired = tmp / "rec-expired.json"
    rec_expired.write_text(json.dumps({"rc": 0, "ttl_until": "2020-01-01T00:00:00Z",
                                       "draft_sha256": hashlib.sha256(good.encode()).hexdigest()}), encoding="utf-8")
    rec_badsha = tmp / "rec-badsha.json"
    rec_badsha.write_text(json.dumps({"rc": 0, "ttl_until": _ttl_iso(4),
                                      "draft_sha256": "deadbeef"}), encoding="utf-8")

    gopeed_ev = tmp / "gopeed-evidence"
    gopeed_ev.mkdir()
    (gopeed_ev / "dedup.json").write_text(json.dumps({
        "schema": SCHEMA_DEDUP, "repo": "GopeedLab/gopeed", "keywords": ["a", "b", "c"],
        "state": "all", "all_time": True, "scope": ["issues", "pulls", "branches"],
        "hits": [], "branches_scanned": True, "branch_hits": []}), encoding="utf-8")
    (gopeed_ev / "channel.json").write_text(json.dumps({
        "schema": SCHEMA_CHANNEL, "repo": "GopeedLab/gopeed", "archived": False,
        "issues_enabled": True, "pulls_enabled": True, "permissions": {}}), encoding="utf-8")
    (gopeed_ev / "flood.json").write_text(json.dumps({
        "schema": SCHEMA_FLOOD, "repo": "GopeedLab/gopeed", "my_merged_total": 5,
        "prs_24h": 0, "prs_7d": 0, "comments_24h": 0, "comments_7d": 0}), encoding="utf-8")
    empty_prefs = tmp / "empty-prefs.tsv"
    empty_prefs.write_text("# empty\n", encoding="utf-8")
    gp_body = REPO_ROOT / "fixtures" / "real" / "gopeed-pr1287.md"
    if gp_body.exists():
        gp_args = ["check", "--profile", "gopeed", "--draft", str(gp_body),
                   "--placement", "ui/flutter: create task page", "--motivation", "checkbox stuck disabled",
                   "--reuse", "rebaseBuiltinCategoryPaths", "--env", "Flutter 3.50.1 / Android",
                   "--repro", "reopen picker then checkbox stays grey; 34/34 tests",
                   "--changes", "save default dir before resolve; reuse rebaseBuiltinCategoryPaths",
                   "--attribution-evidence", "reproduced on Android: create_task_window_page.dart:558 gate; 34/34 tests pass",
                   "--dedup-evidence", str(gopeed_ev / "dedup.json"),
                   "--channel-evidence", str(gopeed_ev / "channel.json"),
                   "--flood-evidence", str(gopeed_ev / "flood.json"),
                   "--reviewed-by", "selftest", "--no-receipt", "--exit-style", "cpg"]
        add("gopeed-real-positive", gp_args, 0,
            {"CPG_PREFS": str(empty_prefs)})
        gp_bad = tmp / "gopeed-no-disclosure.md"
        gp_bad.write_text(gp_body.read_text(encoding="utf-8").replace(
            "AI assistance was used for the implementation; the test results above come from local runs.", ""),
            encoding="utf-8")
        add("gopeed-real-missing-disclosure",
            [a if a != str(gp_body) else str(gp_bad) for a in gp_args] + ["--require-disclosure"], 1,
            {"CPG_PREFS": str(empty_prefs)})

    add("u20-overlap-no-decision", ["check", "--draft", str(tmp / "good.md"),
        "--files-changed-list", str(tmp / "files.txt")] +
        [a if a != str(dedup_ok) else str(files_hit) for a in base_pr], 1)
    add("u20-overlap-with-adjacent", ["check", "--draft", str(tmp / "good.md"),
        "--files-changed-list", str(tmp / "files.txt"),
        "--attach-decision", "adjacent:https://github.com/o/r/pull/9 file:lib/x.dart"] +
        [a if a != str(dedup_ok) else str(files_hit) for a in base_pr], 0)
    add("u20-missing-files-field", ["check", "--draft", str(tmp / "good.md"),
        "--files-changed-list", str(tmp / "files.txt")] +
        [a if a != str(dedup_ok) else str(files_missing) for a in base_pr], 1)
    add("u21-at-tmp-fail", ["check", "--draft", str(tmp / "reply-tmp.md")] + base_reply +
        ["--placement", "x", "--motivation", "y", "--offline", "--no-receipt"], 1)
    add("u21-bare-sha-fail", ["check", "--draft", str(tmp / "reply-sha.md")] + base_reply +
        ["--placement", "x", "--motivation", "y", "--offline", "--no-receipt"], 1)
    add("u22-verify-good", ["verify", "--receipt", str(rec_good),
        "--draft", str(tmp / "good.md")], 0)
    add("u22-verify-expired", ["verify", "--receipt", str(rec_expired),
        "--draft", str(tmp / "good.md")], 1)
    add("u22-verify-badsha", ["verify", "--receipt", str(rec_badsha),
        "--draft", str(tmp / "good.md")], 1)

    # ---- U24 escalation / U25 optional peer review ----
    no_sob = tmp / "good-no-sob.md"
    no_sob.write_text(good.replace("Signed-off-by: Qianhui Xu <x@example.com>\n", ""), encoding="utf-8")
    # An MR description is not a DCO attestation. A forge alone is not a policy.
    mr_no_sob = ["check", "--draft", str(no_sob), "--channel", "gitlab", "--kind", "mr"] + base_pr[4:]
    add("gitlab-mr-no-implicit-dco", mr_no_sob, 0)
    add("gitlab-mr-explicit-dco", mr_no_sob + ["--dco"], 1)
    esc_ok = tmp / "esc-empty.tsv"
    esc_ok.write_text("# empty\n", encoding="utf-8")
    esc_warn = tmp / "esc-warn.tsv"
    esc_warn.write_text("# repo\trule\tsymptom\tstrikes\tlevel\treason\tevidence\tupdated\n"
                        "o/r\tU10\tmissing-sob\t1\tWARN\ttest\tev\t2026-12-18\n", encoding="utf-8")
    esc_fail = tmp / "esc-fail.tsv"
    esc_fail.write_text("# repo\trule\tsymptom\tstrikes\tlevel\treason\tevidence\tupdated\n"
                        "o/r\tU10\tmissing-sob\t2\tFAIL\ttest\tev\t2026-12-18\n", encoding="utf-8")
    peer_ok = tmp / "peer-ok.json"
    peer_ok.write_text(json.dumps({"reviewer": "peer-bot", "commands": ["cpg selftest"],
                                   "output_sha256": "a" * 64, "verdict": "ACCEPT"}), encoding="utf-8")
    peer_bad = tmp / "peer-bad.json"
    peer_bad.write_text(json.dumps({"reviewer": "tester", "commands": []}), encoding="utf-8")
    add("u24-no-escalation-warn-only",
        ["check", "--draft", str(no_sob)] + base_pr, 0,
        {"CPG_ESCALATION": str(esc_ok)})
    add("u24-escalation-warn-still-pass",
        ["check", "--draft", str(no_sob)] + base_pr, 0,
        {"CPG_ESCALATION": str(esc_warn)})
    add("u24-escalation-fail-forces-red",
        ["check", "--draft", str(no_sob)] + base_pr, 1,
        {"CPG_ESCALATION": str(esc_fail)})
    add("u25-peer-review-ok",
        ["check", "--draft", str(tmp / "good.md"), "--peer-review", str(peer_ok)] + base_pr, 0)
    add("u25-peer-review-bad",
        ["check", "--draft", str(tmp / "good.md"), "--peer-review", str(peer_bad)] + base_pr, 1)
    # ---- U26 无实证归因（2026-12-20 #1829/#1743 关闭事故）----
    attr_bad = tmp / "attr-bad.md"
    attr_bad.write_text(good.replace(
        "A window closed while fullscreen is restored as fullscreen on the next start, ",
        "The root cause is a missing guard. A window closed while fullscreen is restored as fullscreen on the next start, "),
        encoding="utf-8")
    add("u26-attribution-no-evidence",
        ["check", "--draft", str(attr_bad)] + base_pr, 1)
    add("u26-attribution-vague-evidence",
        ["check", "--draft", str(attr_bad),
         "--attribution-evidence", "看起来像缺失的 guard"] + base_pr, 1)
    add("u26-attribution-with-evidence",
        ["check", "--draft", str(attr_bad),
         "--attribution-evidence", "reproduced: go test TestX passes; lib/x.dart:31 shows missing guard"] + base_pr, 0)
    attr_zh = tmp / "attr-zh.md"
    attr_zh.write_text(good.replace(
        "A window closed while fullscreen is restored as fullscreen on the next start, ",
        "根因是缺少状态重置。A window closed while fullscreen is restored as fullscreen on the next start, "),
        encoding="utf-8")
    add("u26-attribution-zh-no-evidence",
        ["check", "--draft", str(attr_zh)] + base_pr, 1)
    add("y700-k1-red-no-waiver", yk_cmd + ["--no-receipt"], 1)
    add("y700-k1-waived", yk_cmd + ["--waive", "K1=frozen text",
        "--receipt-file", str(yk_receipt)], 0, {"CPG_STATE_DIR": str(yk_state)})
    add("y700-k1-waive-empty-reason", yk_cmd + ["--no-receipt", "--waive", "K1="], 2)
    add("y700-k1-waive-unknown-rule", yk_cmd + ["--no-receipt", "--waive", "K2=why"], 2)


    # 直接验证 exit-code 映射表（cpg 口径：FAIL>1, SKIP>77, WARN+strict>1）
    mapping = [
        ("pass", [("PASS",)], {}, 0),
        ("fail", [("FAIL",)], {}, 1),
        ("warn-strict", [("WARN",)], {"strict": True}, 1),
        ("warn-nonstrict", [("WARN",)], {}, 0),
        ("pass+skip", [("PASS",), ("SKIP",)], {}, 77),
        ("fail+skip", [("FAIL",), ("SKIP",)], {}, 1),
        ("only-skip", [("SKIP",)], {}, 77),
    ]
    meth = {"PASS": "ok", "WARN": "warn", "FAIL": "fail", "SKIP": "skip"}
    fails = 0
    for nm, levels, kw, want in mapping:
        rr = Result()
        for (lv,) in levels:
            getattr(rr, meth[lv])("U0", nm)
        got = rr.exit_code(style="cpg", **kw)
        ok = got == want
        print(f"[{'OK' if ok else 'BAD'}] exit-map:{nm}: want={want} got={got}")
        if not ok:
            fails += 1
    for name, argv, want, env_extra in cases:
        env = dict(os.environ)
        if env_extra:
            env.update(env_extra)
        p = subprocess.run([sys.executable, __file__] + argv,
                           capture_output=True, text=True, env=env)
        got = p.returncode
        ok = (got == want)
        print(f"[{'OK' if ok else 'BAD'}] {name}: want={want} got={got}")
        if not ok:
            fails += 1
            print((p.stdout + p.stderr)[-600:])
    extra_total = 1
    try:
        rec = json.loads(yk_receipt.read_text(encoding="utf-8"))
        ok = (rec.get("waivers", {}).get("K1") == "frozen text"
              and any(r["id"] == "K1" and r["level"] == "WARN" and "frozen text" in r["msg"]
                      for r in rec.get("results", [])))
    except Exception:
        ok = False
    print(f"[{'OK' if ok else 'BAD'}] y700-k1-waiver-receipt: waivers+WARN 留理由 ok={ok}")
    if not ok:
        fails += 1
    print(f"selftest: {'ok' if fails == 0 else 'FAILED'} ({len(cases)+len(mapping)+extra_total-fails}/{len(cases)+len(mapping)+extra_total})")
    return 0 if fails == 0 else 1


# ---------------------------------------------------------------- argparse

def build_parser():
    p = argparse.ArgumentParser(prog="upstream-gate", description="上游 issue/PR/MR/邮件投前门禁")
    sub = p.add_subparsers(dest="cmd", required=True)

    c = sub.add_parser("check", help="审查一份草稿并产出 receipt")
    c.add_argument("--draft", default="", help="草稿文件（或 -）")
    c.add_argument("--channel", default="", choices=["github", "gitlab", "kernel-mail", ""])
    c.add_argument("--kind", default="", choices=["issue", "pr", "mr", "patch", "cover", "reply", ""])
    c.add_argument("--repo", default="")
    c.add_argument("--issue", default="")
    c.add_argument("--thread", default="", help="reviewer 原信（回帖 M1/M6 用）")
    c.add_argument("--reviewer", default="", help="维护者原信（clean 后端 parrot 检测）")
    c.add_argument("--patch", default="", help="内核补丁文件（msg-style-check 用）")
    c.add_argument("--series", default="", help="系列目录（y700-kernel profile）")
    c.add_argument("--waive", action="append", default=[], metavar="RULE=REASON",
                   help="显式豁免某规则（当前仅 y700-kernel 的 K1；理由非空且写入 receipt）")
    c.add_argument("--name", default="", help="系列名（--patch 模式）")
    c.add_argument("--profile", default="", help="profile 名：y700-kernel / gopeed / pili")
    c.add_argument("--config", default="", help="项目/后端配置 JSON（默认 repo config/projects.json）")
    c.add_argument("--clean-strict", action="store_true", help="内核 clean 叙述项缺项升红")
    c.add_argument("--reviewer-rounds", type=int, default=0, help="reviewer 轮次（>0 需 --thread）")
    c.add_argument("--posted-body", default="", help="发后回读的评论/正文文件（与草稿比对）")
    c.add_argument("--verify-receipt", default="", help="校验已有 receipt（TTL + 哈希绑定）")
    c.add_argument("--files-changed-list", default="", help="本次改动文件列表（U20 文件级查重）")
    c.add_argument("--draft-review", action="store_true", help="草稿评审模式：blocklist 命中只 WARN（不构成投递许可）")
    c.add_argument("--peer-review", default="", help="可选 peer 评审 JSON（独立复核存档）")
    c.add_argument("--attribution-evidence", default="",
                   help="U26 因果/根因归因的实证（复现步骤/日志命令输出/file:line/测试名与数字/报告者确认）")
    c.add_argument("--exit-style", default=os.environ.get("CPG_EXIT_STYLE", "legacy"),
                   choices=["legacy", "cpg"], help="退出码口径：legacy 0/1/2；cpg 0/1/77/2")
    c.add_argument("--receipt-file", default="", help="将 receipt 写到指定文件（同时写同目录 latest.json）")
    c.add_argument("--placement", default="")
    c.add_argument("--motivation", default="")
    c.add_argument("--reuse", default="")
    c.add_argument("--env", default="", help="环境：上游版本/commit + OS/设备/运行环境")
    c.add_argument("--repro", default="", help="最小复现步骤")
    c.add_argument("--changes", default="", help="补丁改动面一句话")
    c.add_argument("--feature", action="store_true")
    c.add_argument("--new-semantics", action="store_true")
    c.add_argument("--asked-first", default="")
    c.add_argument("--new-definition-review", default="",
                   help="新 API/新语义定义的维护者评审 URL")
    c.add_argument("--attach-decision", default="",
                   help="查重命中时的路线决定：attach:<URL/编号> 或 new:<理由>")
    c.add_argument("--preference-evidence", default="",
                   help="真人偏好特化门禁证据 JSON（applied[]）")
    c.add_argument("--dedup-evidence", default="")
    c.add_argument("--channel-evidence", default="",
                   help="通道 JSON；内核回信含 thread=<原信 MID>、reply_scope=discussion 或 reporter-only")
    c.add_argument("--flood-evidence", default="")
    c.add_argument("--files-changed", type=int, default=None)
    c.add_argument("--topic-count", type=int, default=1)
    c.add_argument("--reviewed-by", default="")
    c.add_argument("--dco", action="store_true", help="非内核仓明确要求 DCO 时开启；不按托管平台推定")
    c.add_argument("--require-disclosure", dest="require_disclosure", action="store_true", default=None)
    c.add_argument("--no-require-disclosure", dest="require_disclosure", action="store_false")
    c.add_argument("--offline", action="store_true")
    c.add_argument("--override-blocklist", default="")
    c.add_argument("--strict", action="store_true")
    c.add_argument("--json", action="store_true")
    c.add_argument("--no-receipt", action="store_true")
    c.add_argument("--receipt-dir", default="")
    c.set_defaults(func=cmd_check)

    d = sub.add_parser("dedup", help="全量查重并产出证据")
    d.add_argument("--forge", required=True, choices=["github", "gitlab"])
    d.add_argument("--repo", required=True)
    d.add_argument("--keywords", required=True, help="逗号分隔，>=3 组同义词")
    d.add_argument("--out", default="")
    d.set_defaults(func=cmd_dedup)

    f = sub.add_parser("flood", help="统计我方近 24h/7d 在该 repo 的 PR/评论频率")
    f.add_argument("--forge", required=True, choices=["github", "gitlab"])
    f.add_argument("--repo", required=True)
    f.add_argument("--out", default="")
    f.set_defaults(func=cmd_flood)

    pr = sub.add_parser("probe", help="通道可用性探针")
    pr.add_argument("--forge", required=True, choices=["github", "gitlab"])
    pr.add_argument("--repo", required=True)
    pr.add_argument("--out", default="")
    pr.set_defaults(func=cmd_probe)

    b = sub.add_parser("blocklist", help="列出已知拒绝名单")
    b.add_argument("--json", action="store_true")
    b.set_defaults(func=cmd_blocklist)

    r = sub.add_parser("rules", help="打印规则表")
    r.add_argument("--json", action="store_true")
    r.set_defaults(func=cmd_rules)

    rec = sub.add_parser("record", help="写投递/评审台账（SENT/ledger）")
    rec.add_argument("--draft", default="")
    rec.add_argument("--series", default="")
    rec.add_argument("--repo", default="")
    rec.add_argument("--kind", default="")
    rec.add_argument("--url", default="")
    rec.add_argument("--reviewed-by", default="")
    rec.add_argument("--ledger", default="")
    rec.set_defaults(func=cmd_record)

    ver = sub.add_parser("verify", help="校验 receipt TTL 与草稿/系列哈希绑定")
    ver.add_argument("--receipt", required=True)
    ver.add_argument("--series", default="")
    ver.add_argument("--draft", default="")
    ver.add_argument("--kernel-reply", action="store_true", help="要求当日 kernel-mail 纯回信严格回执")
    ver.set_defaults(func=cmd_verify)

    fb = sub.add_parser("feedback", help="记录上游负反馈并自动逐步升级（WARN→FAIL→BLOCK）")
    fb.add_argument("--repo", required=True)
    fb.add_argument("--rule", required=True, help="规则/症状键，如 U18")
    fb.add_argument("--symptom", required=True, help="症状名，如 ci-script-scope-creep")
    fb.add_argument("--reason", default="")
    fb.add_argument("--evidence", default="")
    fb.add_argument("--scope", default="any")
    fb.set_defaults(func=cmd_feedback)

    pf = sub.add_parser("prefs", help="列出真人偏好及其特化门禁")
    pf.add_argument("--repo", default="")
    pf.add_argument("--json", action="store_true")
    pf.set_defaults(func=cmd_prefs)

    s = sub.add_parser("selftest", help="门禁自测（正/负样本）")
    s.set_defaults(func=cmd_selftest)
    return p


def main():
    p = build_parser()
    a = p.parse_args()
    try:
        return int(a.func(a))
    except KeyboardInterrupt:
        return 130


if __name__ == "__main__":
    sys.exit(main())
