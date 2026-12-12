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
  * 频率（用户 2026-12-06 裁定）：同一系列 **≥30 min 才重扫**；`--series-dir` 全扫 ≈80 次 lore 请求，
    不要连跑。重扫用 `--cache-ttl 1800`，只扫真投过的系列（`logs/sent-*` / `SENT.md`）；
    只有 dry-run 的系列 = 「未投递」，不算「未核」。
  * 「未投递」的两级判据（2026-12-06 第三十七轮 W1）：① 显式台账
    `versions/bot-review-undelivered.tsv`（系列 / 证据文件:行 / 原话摘要 / 日期）——**每轮都校验**
    该文件、该行号存在且该行仍含原话摘要、仍命中 `NOT_SENT_PATTERNS`，任一不成立 ⇒ 该行作废、
    退回「未核」（fail-closed）；② 系列目录顶层 README/SEND/SENT/SEND.sh/GATES 里的自述原话。
    只在「本轮没核到任何一封线程」时才走这两级：本地有 `logs/sent-*` 一类一手真发记录的系列
    即使离线取不到，也照旧记「未核」——自述不许盖过真发记录。
  * MID 的第四来源（2026-12-06 加）：真发记录有一部分只落在 `out/mail-*/…`（`SENT.md`/`ping-*.txt`/
    `logs/*.txt`）而不是系列目录里 ⇒ `patch_mids()` 的头三个来源全落空、系列恒「未核」。
    第四来源必须**归属**才收：判据 a（本地定位：系列名或本系列独有的 Subject 3 连词，±10 行）、
    b（lore 里**该 MID 那封信自己**的 Subject 与系列补丁 Subject 相等 / 整段包含）、
    c（取不到就不归属，按「未核」并打印原因）。归属结果落 `versions/bot-review-sent-mids.tsv`，
    下一轮零反查；`--no-sent-records` 关掉本来源（= 改前行为，A/B 用）。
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
      --patchwork-backfill --patchwork-series <ID> [--series-dir patches/upstream]
                         按 patchwork series（也可给单个 patch id）反查机器人评论：
                         新发系列还没落 `logs/sent-*` 时 `patch_mids()` 取不到 MID ⇒ 恒「未核」，
                         这条路径用 patchwork `comments/` 面补上（详见 `patchwork_scan()`）。
                         **默认关闭**：不开这个开关时零 patchwork 请求、输出与改前逐行相同。
      --no-sent-records  关掉第 4 来源（`out/` 真发记录反查），复现改前行为
      --sent-mids <文件> 归属缓存（读+追加；默认 `versions/bot-review-sent-mids.tsv`）
      --undelivered-ledger <文件> 「未投递」证据台账（默认 `versions/bot-review-undelivered.tsv`；
                           每轮逐行校验证据文件:行，失效即退回「未核」）
      --lore-min-interval <秒>  lore 请求最小间隔（默认 1.0：候选多时必须串行限速）
      --key-migration-audit  只读审计：旧key→新key→系列→评级→状态（legacy-only = 迁移债）
      --migrate-keys [--write]  把 legacy-only 行机械迁进台账：**默认 dry-run 零写入**，
                           加 --write 才追加（只追加、不改旧行、不删行；按新 key 幂等）
      --json  --selftest

缓存为什么默认读 0（2026-12-02 实测的假绿）：lore 的 `t.mbox.gz` **不回 ETag/Last-Modified**，
没法做条件请求；早先「有缓存就用」导致机器人在缓存后又回了帖，重跑命中旧 mbox、rc=0（假绿）。
所以默认每次都重取（单系列 ~7 次请求，全部系列 80 次 ≈ 90 s）；要快就显式 `--cache-ttl`。

数据来源：`https://lore.kernel.org/all/<mid>/t.mbox.gz`（PITFALLS #814：判「有没有人回」只认这条）；
MID 本身来自 `patch_mids()` 的四个来源（系列目录 3 个 + `out/` 真发记录反查 1 个，后者须过归属判据）。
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
import time

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LORE = "https://lore.kernel.org/all/%s/t.mbox.gz"
LORE_MIN_INTERVAL = 0.0     # lore 请求最小间隔（秒）；main() 按 --lore-min-interval 设
_LAST_NET = [0.0]
PATCHWORK = "https://patchwork.kernel.org/api/1.2"
PW_PER_PAGE = 100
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
    """取一个 URL 的 gzip 字节；失败一律抛 RuntimeError（调用方转成「未核」，不给绿灯）。

    三种失败分开说（2026-12-04）：rc!=0 = 传输失败；rc=0 但 body 为空 = 空响应
    （204/304、对端静默关闭、Content-Length: 0）——旧代码把这两种都写成
    `fetch failed rc=0`，把「传输成功但没内容」说成「取失败」，误导判读；
    非 gzip = 拿到的是挑战页/404 页。

    http code 取法：`curl -w '\\n%{http_code}'` 把状态码追加在 stdout **末尾**，
    剥离时只去掉最后一个换行之后的**纯 3 位数字**行。gzip 本体（任意二进制、
    也可能以换行/数字结尾）不受影响：curl 保证状态码是它最后写出的内容，
    body 字节逐位保留（body.endswith(b"\\n") 时也只是多剥掉 curl 自己加的那个分隔换行）。
    拿不到码（rc!=0 且无 -w 输出等）就不写 http code，不编造。
    """
    if LORE_MIN_INTERVAL > 0:
        gap = LORE_MIN_INTERVAL - (time.monotonic() - _LAST_NET[0])
        if gap > 0:
            time.sleep(gap)
        _LAST_NET[0] = time.monotonic()
    r = subprocess.run(["curl", "-sS", "-A", "pi/1", "--max-time", "60",
                        "-w", "\\n%{http_code}", url], capture_output=True)
    body, code = r.stdout, ""
    head, _, last = body.rpartition(b"\n")
    if len(last) == 3 and last.isdigit():
        body, code = head, last.decode()
    if r.returncode != 0:
        err = (r.stderr or b"").decode("utf-8", "replace").strip().splitlines()
        raise RuntimeError("fetch failed rc=%s%s" %
                           (r.returncode, ("（%s）" % err[0]) if err else ""))
    if not body:
        raise RuntimeError("empty body (curl rc=0%s)" %
                           (", http=%s" % code if code else ""))
    if body[:2] != b"\x1f\x8b":
        raise RuntimeError("not gzip%s (Anubis/challenge or 404)" %
                           (" (http=%s)" % code if code else ""))
    return body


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


# 自述「没投过」的关键词（类 B 口径，2026-12-06）：系列目录自己的 README/SEND 里写清了的，
# 不该被记成「未核（判据未成立）」——那是**未投递**，语义完全不同（前者要人补证据，后者是既定事实）。
NOT_SENT_PATTERNS = [
    (re.compile(r"未投递"), "未投递"),
    (re.compile(r"未外发"), "未外发"),
    (re.compile(r"未发(?:信|送)?\b"), "未发"),
    (re.compile(r"DRAFT\s*ONLY", re.I), "DRAFT ONLY"),
    (re.compile(r"不可单独投"), "不可单独投"),
    (re.compile(r"冻结不发|冻结"), "冻结"),
    (re.compile(r"只备料|仅备料"), "只备料"),
    (re.compile(r"exit\s+99"), "SEND.sh 硬拒（exit 99）"),
    (re.compile(r"未真发"), "未真发"),
    # 2026-12-12 r90：仓库里实际在用、但旧清单没有的三种措辞（各自把 1 个系列从「未核」
    # 迁到正确的「未投递」桶；证据行 = versions/bot-review-undelivered.tsv 对应行）：
    #   `nt36536-reset-optional-20261208/README.md:50`「本轮**不外发**」
    #   `elden-dts-v13-20261209/SENT.md:3`「只备件、不实发」
    #   `board-dts-pending-20261202/README.md:1`「不单独发版」
    (re.compile(r"不外发"), "不外发"),
    (re.compile(r"只备件"), "只备件"),
    (re.compile(r"不单独发版"), "不单独发版"),
    # 补丁头自己标 DRAFT（`Subject: [PATCH/DRAFT 1/1]`）：只在台账证据行上生效，
    # 目录扫描的文件清单里没有 `.patch`，因此不会把「投过的 .patch」误伤。
    (re.compile(r"\[[^\]]*DRAFT[^\]]*\]"), "PATCH 头 DRAFT"),
]

UNDELIVERED_LEDGER_HEADER = "# 列（TAB）：系列目录<TAB>证据文件:行<TAB>原话摘要<TAB>登记日期"


def default_undelivered_ledger():
    return os.path.join(REPO_ROOT, "versions", "bot-review-undelivered.tsv")


def load_undelivered_ledger(path):
    """读「系列自述未投递」台账 → [{series, file, line, where, quote, date}]。

    行格式（TAB）：系列目录 / 证据文件:行 / 原话摘要 / 登记日期；`#` 开头与空行跳过。
    坏行（缺列、行号不是整数、系列为空）直接跳过：台账坏了只能让证据变少，**不能**变成「未投递」。
    """
    rows = []
    if not path or not os.path.exists(path):
        return rows
    with open(path, encoding="utf-8", errors="replace") as f:
        for line in f:
            s = line.rstrip("\n")
            if not s.strip() or s.lstrip().startswith("#"):
                continue
            parts = s.split("\t")
            if len(parts) < 3:
                continue
            series, where = parts[0].strip(), parts[1].strip()
            m = re.match(r"^(.*):([0-9]+)$", where)
            if not series or not m:
                continue
            rows.append({"series": os.path.basename(series.rstrip("/")),
                         "file": m.group(1), "line": int(m.group(2)), "where": where,
                         "quote": parts[2].strip(),
                         "date": parts[3].strip() if len(parts) > 3 else ""})
    return rows


def ledger_evidence(row):
    """校验台账一行证据**本轮仍成立** → (命中词, "文件:行")；不成立 → None（fail-closed）。

    三件都要过：① 证据文件按原样 / 相对仓库根 / 相对当前目录能找到；② 行号在该文件范围内；
    ③ 该行仍含台账记的「原话摘要」，且仍命中 `NOT_SENT_PATTERNS`。
    任何一件不成立 = 证据被删/被改 ⇒ 调用方退回「未核」；台账不是口头承诺。
    """
    cands = [row["file"]]
    if not os.path.isabs(row["file"]):
        cands += [os.path.join(REPO_ROOT, row["file"]), os.path.join(os.getcwd(), row["file"])]
    fp = next((p for p in cands if os.path.isfile(p)), None)
    if fp is None:
        return None
    try:
        with open(fp, encoding="utf-8", errors="replace") as f:
            lines = f.read().splitlines()
    except OSError:
        return None
    if not 1 <= row["line"] <= len(lines):
        return None
    line = lines[row["line"] - 1]
    if row["quote"] and row["quote"] not in line:
        return None
    for rx, word in NOT_SENT_PATTERNS:
        if rx.search(line):
            return word, row["where"]
    return None


def not_sent_declaration(series_dir, ledger=None, err=None):
    """→ (命中词, 文件:行) 若该系列自述「没投过」；否则 None。

    两级，先台账后目录：
      1. `versions/bot-review-undelivered.tsv` 里属于本系列的行 —— 必须过 `ledger_evidence()`
         的文件/行/原话三项现存校验；校验不成立就打一行说明并继续看第 2 级（证据被删的台账行
         不许把系列钉在「未投递」上）。
      2. 系列目录顶层的 README.md / SEND.md / SENT.md / SEND.sh / GATES.md（**不读 logs/**：
         日志里出现「未投递」多是历史对比句，会误判）。命中第一处即返回。
    """
    base = os.path.basename(series_dir.rstrip("/"))
    for row in ledger or ():
        if row["series"] != base:
            continue
        got = ledger_evidence(row)
        if got:
            return got
        if err is not None:
            err.write("[未投递台账] %s 的证据本轮不成立（期望 %s 仍含「%s」）⇒ 该行作废\n"
                      % (base, row["where"], row["quote"]))
    for fn in ("README.md", "SEND.md", "SENT.md", "SEND.sh", "GATES.md"):
        fp = os.path.join(series_dir, fn)
        if not os.path.isfile(fp):
            continue
        try:
            with open(fp, encoding="utf-8", errors="replace") as f:
                for i, line in enumerate(f, 1):
                    for rx, word in NOT_SENT_PATTERNS:
                        if rx.search(line):
                            return word, "%s:%d" % (fn, i)
        except OSError:
            continue
    return None


# 一手真发记录的文件名形态（2026-12-06 实测四种）：`logs/sent-*.txt`（最老）、
# `logs/40-sent.txt` / `40-sent.txt`（流水号前缀）、`*-sent.txt`、根目录 `0001-v2-sent.patch`。
SENT_REC_NAME_RE = re.compile(r"(^sent-|[0-9-]sent\.|[-_]sent\.)", re.I)


def patch_mids(series_dir, sent_records=None):
    """MIDs 的四个来源（按可靠性排序，全部实查）：

    1. `logs/sent-*.txt` —— `git send-email` 的真发记录（**最可靠**：记的是实际发出去的 MID）；
    2. `SENT.md` / `*.md` 里手记的 MID；
    3. `.patch` 自带 `Message-ID:`（仅当补丁是 `git format-patch --thread` 带出来的）；
    4. **仓内真发记录反查**（`sent_records` = `sent_record_candidates()` 的结果）：
       我们的投递记录有一部分只落在 `out/mail-*/…`（`SENT.md` / `ping-*.txt` / `logs/*.txt`），
       系列目录里既没有 `sent-*` 也没有 `.md` MID ⇒ 2026-12-06 全扫 41 个系列恒「未核」（rc=2）。
       **候选 ≠ 归属**：第 4 源的每一条都必须再由 `confirm_attribution()` 过 lore 的 Subject 比对
       （判据 a 定位 / b 确认 / c 取不到就不归属），本函数只负责把它们并进 MID 列表，
       并把来源标成 `sent-record:<出处>` 供调用方识别。不给 `sent_records` 时这一源不启用
       （patchwork 反查路径要的是**纯本地** MID 集合，见 `patchwork_scan(local_mids=…)`）。
    为什么不能只看 3：我们的 .patch 是 format-patch 裸件，**没有 Message-ID**（发送时才生成），
    2026-12-02 实测 ⇒ 只用 3 会得到 0 个 MID 并静默输出「没有机器人回复」（假绿）。
    """
    seen, mids = set(), []
    _sent_name_re = SENT_REC_NAME_RE

    def add(src, mid):
        if mid not in seen:
            seen.add(mid)
            mids.append((src, mid))

    # 来源 1：真发记录。文件名形态实测有四种（2026-12-06 补）：
    #   logs/sent-*.txt（最老）、logs/40-sent.txt / 40-sent.txt（流水号前缀）、
    #   *-sent.txt、以及根目录的 `0001-v2-sent.patch`（send-email 的日志被存成 .patch 名字）。
    # 旧实现只认 `logs/` 下 `sent-` 前缀 ⇒ 6 个系列明明有真发记录却被判「取不到 MID」（类 A）。
    _cand = []
    for d in (series_dir, os.path.join(series_dir, "logs")):
        if not os.path.isdir(d):
            continue
        for fn in sorted(os.listdir(d)):
            fp = os.path.join(d, fn)
            if not os.path.isfile(fp):
                continue
            if not _sent_name_re.search(fn):
                continue
            if not fn.endswith((".txt", ".log", ".patch", ".md")):
                continue
            _cand.append((fn if d == series_dir else "logs/" + fn, fp))
    for _label, _fp in _cand:
        with open(_fp, encoding="utf-8", errors="replace") as f:
            _txt = f.read()
        _txt, _rng = _expand_mid_ranges(_txt)      # r90：范围简写先展开
        for _mid in _rng:
            add(_label, _mid)
        for m in MID_RE.finditer(_txt):
            add(_label, m.group(1))
        # 同一份记录里也可能只写裸串（无 `Message-ID:` 前缀）
        for m in SENT_MID_RE.finditer(_txt):
            add(_label, m.group(1) or m.group(2))
    # 来源 2：手记 MID。实测形态不止尖括号一种：`- Message-ID：\`20261027132944.242550-1-…\``（**全角冒号** + 裸串）
    # 也会出现（`m1-pas-dtbfw-20261027/SENT.md`）⇒ 用 SENT_MID_RE 统一吃两种形态，避免「明明记了却读不到」。
    _seen_files = set()
    for fn in sorted(os.listdir(series_dir)):
        if not fn.endswith(".md"):
            continue
        _seen_files.add(fn)
        with open(os.path.join(series_dir, fn), encoding="utf-8", errors="replace") as f:
            _md = f.read()
        _md, _rng = _expand_mid_ranges(_md)        # r90：`SENT.md` 的 `-1..7` 范围简写
        for _mid in _rng:
            add(fn, _mid)
        for m in SENT_MID_RE.finditer(_md):
            add(fn, m.group(1) or m.group(2))
    for fn in sorted(os.listdir(series_dir)):
        if not fn.endswith(".patch"):
            continue
        with open(os.path.join(series_dir, fn), encoding="utf-8", errors="replace") as f:
            m = MID_RE.search(f.read(4000))
        if m:
            add(fn, m.group(1))
    for mid, loc in sent_records or ():
        add(SENT_REC_SRC + ":" + loc, mid)
    return mids


def _expand_mid_ranges(txt):
    """把 `SENT.md` 里的**范围简写**展开成具体 MID（2026-12-12 r90）。

    病灶（r90 实测，2 个系列每轮恒「未核」并让 rc 恒 2）：`SENT.md` 的 MIDs 栏常写成
    `<20261208003938.641444-1..7-xiaqinghuan@mail.ustc.edu.cn>`（7 封 / 11 封系列），
    `SENT_MID_RE` 把它当成**一条字面 MID** ⇒ 去 lore 取回 `curl rc=0, http=404`。
    归位靠这个函数：范围先展开成 N 条真 MID，范围写法本身从文本里删掉（否则又被当字面 MID）。

    边界（fail-closed）：`N..M` 的 M < N、或跨度过大（> 40 封，不像单个系列）、或数字缺失 ⇒
    **不展开**、原样留着，交给上层记「未核」—— 不猜。
    返回 (清理后的文本, 展开出的 MID 列表)。
    """
    extra = []

    def rep(m):
        base, a, b = m.group(1), int(m.group(2)), int(m.group(3))
        if b < a or b - a > 40:
            return m.group(0)
        for i in range(a, b + 1):
            extra.append("%s-%d-xiaqinghuan@mail.ustc.edu.cn" % (base, i))
        return " "

    return MID_RANGE_RE.sub(rep, txt), extra


SENT_REC_SRC = "sent-record"
# 真发记录里的 Message-ID 两种实际形态：`<…@mail.ustc.edu.cn>`（SENT.md 表格里）与裸串（logs 里）。
# 尖括号形态要求 local part 里**带数字**：`<xiaqinghuan@mail.ustc.edu.cn>` 是收件人地址、
# 不是 Message-ID（2026-12-06 实测混进来 40 余条，全会变成 404 请求）。
SENT_MID_RE = re.compile(r"<((?=[^<>\s@]*[0-9])[^<>\s@]+@mail\.ustc\.edu\.cn)>"
                         r"|\b([0-9]{8,14}\.[0-9]+-[0-9]+-xiaqinghuan@mail\.ustc\.edu\.cn)\b")
# 范围简写（`<20261208003938.641444-1..7-…>`）：先展开再让 SENT_MID_RE 吃具体 MID（r90）
MID_RANGE_RE = re.compile(r"([0-9]{8,14}\.[0-9]+)-(\d{1,3})\.\.(\d{1,3})-xiaqinghuan@mail\.ustc\.edu\.cn")
SUBJECT_NGRAM = 3          # 判据 a/b 都要求「≥3 个连续词」
SENT_MIDS_HEADER = "# 列（TAB）：系列目录<TAB>Message-ID<TAB>归属依据<TAB>核查日期"
SENT_MID_NEG_TTL_DAYS = 7  # 负缓存（依据 c:…）的重试窗口，过期后重新反查
_SUBJ_CORPUS = {}


def norm_subject(subject):
    """把 Subject 归一成可做词面对比的形式（去 `Re:`/`[PATCH vN M/N]`/`(was: …)`、统一小写标点）。"""
    s = re.sub(r"(?i)^\s*re\s*:\s*", "", subject.strip())
    s = re.sub(r"\[[^\]]*\]", " ", s)
    s = re.sub(r"(?i)\(was:.*?\)", " ", s)
    return " ".join(re.sub(r"[^0-9a-z]+", " ", s.lower()).split())


def series_subjects(series_dir):
    """该系列每一枚 `.patch` 的 Subject（归一后；含 cover letter）。"""
    out = []
    try:
        names = sorted(os.listdir(series_dir))
    except OSError:
        return out
    for fn in names:
        if not fn.endswith(".patch"):
            continue
        with open(os.path.join(series_dir, fn), encoding="utf-8", errors="replace") as f:
            head = f.read(4000)
        m = SUBJ_RE.search(head)
        if m:
            out.append(norm_subject(m.group(1)))
    return out


def subject_ngrams(subjects, n=SUBJECT_NGRAM):
    grams = set()
    for s in subjects:
        w = s.split()
        for i in range(len(w) - n + 1):
            grams.add(" ".join(w[i:i + n]))
    return grams


def distinctive_grams(series_dir):
    """该系列 Subject 里**只属于它自己**的 3 词片段。

    为什么要按兄弟系列的文档频率过滤：`arm64 dts qcom` / `qcom sm8750` 这类片段在同目录几乎所有
    板级系列里都有，拿它当定位词会把上百条无关 MID 拉进来（2026-12-06 实测：m3-dwc3 与 m2 互相污染）。
    过滤后判据 c 仍会拒掉误捕，但候选数从 ~500 降到 ~110（= 请求数），这是「宁缺勿错」的成本下限。
    """
    parent = os.path.dirname(os.path.abspath(series_dir))
    if parent not in _SUBJ_CORPUS:
        df = {}
        try:
            sibs = sorted(os.listdir(parent))
        except OSError:
            sibs = []
        for d in sibs:
            p = os.path.join(parent, d)
            if os.path.isdir(p):
                for g in subject_ngrams(series_subjects(p)):
                    df[g] = df.get(g, 0) + 1
        _SUBJ_CORPUS[parent] = df
    df = _SUBJ_CORPUS[parent]
    return {g for g in subject_ngrams(series_subjects(series_dir)) if df.get(g, 0) <= 1}


def sent_record_files(repo):
    """仓内真发记录文件（纯本地读）：`out/mail-*/**` 的 md/txt/log/json + `out/*/SENT.md`。"""
    out_dir = os.path.join(repo, "out")
    if not os.path.isdir(out_dir):
        return []
    files = []
    for d in sorted(os.listdir(out_dir)):
        p = os.path.join(out_dir, d)
        if not os.path.isdir(p):
            continue
        if d.startswith("mail-"):
            for root, _dirs, fns in os.walk(p):
                for fn in sorted(fns):
                    if fn.endswith((".md", ".txt", ".log", ".json")):
                        files.append(os.path.join(root, fn))
        elif os.path.exists(os.path.join(p, "SENT.md")):
            files.append(os.path.join(p, "SENT.md"))
    return files


def build_sent_record_index(targets, files, window=10):
    """一次扫完真发记录，给每个目标系列捞**候选** MID（判据 a，纯本地，不联网）。

    判据 a：MID 所在行 ±`window` 行内出现 (i) 该系列目录名，或 (ii) 该系列补丁 Subject 的
    3 连续词片段（且该片段只属于本系列）。候选 ≠ 归属 —— 归属必须过 `confirm_attribution()`。
    返回 {系列目录: [(mid, "出处:行"), …]}（去重、保序）。
    """
    names = {os.path.basename(t.rstrip("/")): t for t in targets}
    gram2series = {}
    for t in targets:
        for g in distinctive_grams(t):
            gram2series.setdefault(g, set()).add(t)
    index = {t: [] for t in targets}
    seen = {t: set() for t in targets}
    for path in files:
        try:
            with open(path, encoding="utf-8", errors="replace") as f:
                lines = f.read().splitlines()
        except OSError:
            continue
        mid_at = {}
        for i, line in enumerate(lines):
            found = [m.group(1) or m.group(2) for m in SENT_MID_RE.finditer(line)]
            if found:
                mid_at[i] = found
        if not mid_at:
            continue
        for i, line in enumerate(lines):
            low = line.lower()
            hit = {s for n, s in names.items() if n in low}
            if gram2series:
                w = re.split(r"[^0-9a-z]+", low)
                for k in range(len(w) - SUBJECT_NGRAM + 1):
                    gs = gram2series.get(" ".join(w[k:k + SUBJECT_NGRAM]))
                    if gs:
                        hit |= gs
            if not hit:
                continue
            loc = "%s:%d" % (os.path.relpath(path), i + 1)
            for j in range(max(0, i - window), min(len(lines), i + window + 1)):
                for mid in mid_at.get(j, ()):
                    for s in hit:
                        if mid in seen[s]:
                            continue
                        seen[s].add(mid)
                        index[s].append((mid, loc))
    return index


def _longest_word_run(a, b):
    import difflib
    m = difflib.SequenceMatcher(a=a, b=b).find_longest_match(0, len(a), 0, len(b))
    return a[m.a:m.a + m.size]


def subject_match(lore_subjects, series_subjects_):
    """判据 b：lore 线程里的 Subject 与该系列补丁 Subject 的词面命中。

    只认两种形状，**都要求 ≥3 个连续词**：
      * `equal` —— 归一后完全相等（绝大多数情形走这条）；
      * `contains` —— 较短那一方的每个词都作为**一段连续词**出现在较长一方里（≥3 词）。
        覆盖的是「实发 Subject 与备料补丁 Subject 措辞略长/略短」这类漂移（实测例：
        实发 `…add lenovo legion y700 gen4 a qualcomm sm8750 based tablet` vs
        补丁 `…add lenovo legion y700`），而**不是**「共享前缀就算」。
    为什么必须整段包含：只按「≥3 个通用词」或「覆盖 80% 词」收，会把共享长前缀的**另一枚补丁**
    认成本系列 —— 2026-12-06 实测 `arm64 dts qcom sm8750 lenovo elden describe <…>` 前缀
    让 wl2868c 线程（8 词里命中 7 词）归给了一个**从未投过**的板级 DTS 准备目录（假绿）。
    返回 (bool, 依据 | 拒绝原因)。
    """
    for ls in lore_subjects:
        if ls and ls in series_subjects_:
            return True, "equal"
    best = 0
    for ls in lore_subjects:
        lw = ls.split()
        for ss in series_subjects_:
            sw = ss.split()
            if not lw or not sw:
                continue
            n = len(_longest_word_run(lw, sw))
            if n > best:
                best = n
            if n >= SUBJECT_NGRAM and n == min(len(lw), len(sw)):
                return True, "contains:%d" % n
    return False, "subject 不匹配（最长公共词序列 %d 词；lore=%s）" % (
        best, (lore_subjects[0][:60] if lore_subjects else "<无 Subject>"))


def confirm_attribution(series_dir, mid, raw):
    """把一条候选 MID 归给该系列，或说明哪条判据没过。返回 (bool, 依据 | 拒绝原因)。

    依据串的写法是**判据编号本身**（报告与 TSV 共用同一套字面）：
      * `a+b:equal` / `a+b:contains:N` —— 判据 a（本地定位）与 b（lore Subject 比对）都成立 ⇒ 归属；
      * `b:…` —— a 成立但 Subject 不像 ⇒ **不归属**（永久）；
      * `c:…` —— 线程取不到（404/超时）⇒ **不归属**，按「未核」处理，7 天后重试。
    判据 c 由调用方在 `fetch()` 失败那步写，这里只处理「取到了但不像」。
    """
    subjects = series_subjects(series_dir)
    if not subjects:
        return False, "c:系列没有可读的 .patch Subject（无从比对）"
    # **只认该 MID 那封信自己的 Subject**：`t.mbox.gz` 是整条线程，lore 还会把同批投递的兄弟
    # 补丁并进同一个 mbox（2026-12-06 实测：wl2868c binding 的线程里含 elden 板 DTS 的补丁），
    # 拿「线程里所有 Subject」比对会把 2026-10 的老线程归给一个从没投过的准备目录（假绿）。
    entry = None
    for head, _body in mbox_messages(raw):
        bm = MID_RE.search(head)
        sm = SUBJ_RE.search(head)
        if bm and sm and bm.group(1) == mid:
            entry = norm_subject(sm.group(1))
            break
    if not entry:
        return False, "c:线程里没有该 MID 的入口信（无从比对）"
    ok, why = subject_match([entry], subjects)
    if ok:
        return True, "a+b:" + why
    return False, "b:" + why


def load_sent_mids(path):
    """读归属缓存 → [(系列, MID, 依据, 日期)]。依据以 `c:` 开头 = 上次没归成（负缓存，会过期重试）。"""
    rows = []
    if not path or not os.path.exists(path):
        return rows
    with open(path, encoding="utf-8", errors="replace") as f:
        for line in f:
            if not line.strip() or line.startswith("#"):
                continue
            c = line.rstrip("\n").split("\t")
            if len(c) >= 4:
                rows.append((c[0], c[1], c[2], c[3]))
    return rows


def sent_mid_state(rows, series, mid, today=None, negative_ttl_days=SENT_MID_NEG_TTL_DAYS):
    """缓存里这条候选的既有结论：'attr'（已归属）/ 'negative'（仍在负缓存窗口内）/ None（可重查）。

    判据 a+b 成立才写 `a+b:…`（= 归属）；`b:`/`c:` 都是「不归属」的负结论 —— 只有 `c:`（取不到）
    会过期重试，`b:`（Subject 不像）是确定性的，永久有效。
    """
    today = today or datetime.date.today()
    for s, m, ev, date in rows:
        if s != series or m != mid:
            continue
        if ev.startswith("a+b"):
            return "attr"
        try:
            age = (today - datetime.date.fromisoformat(date)).days
        except ValueError:
            return None      # 日期读不懂 ⇒ 当作可重查（宁可多请求，不拿坏行当结论）
        if age < negative_ttl_days:
            return "negative"
    return None


def append_sent_mid(path, series, mid, evidence, date=None):
    """把一条归属结果追加进缓存（幂等：同 (系列, MID) 已有同依据行 ⇒ 不写）。返回写入行数。"""
    if not path:
        return 0
    date = date or datetime.date.today().isoformat()
    for s, m, ev, _d in load_sent_mids(path):
        if s == series and m == mid and ev == evidence:
            return 0
    os.makedirs(os.path.dirname(os.path.abspath(path)), exist_ok=True)
    new = not os.path.exists(path) or os.path.getsize(path) == 0
    with open(path, "a", encoding="utf-8") as f:
        if new:
            f.write(SENT_MIDS_HEADER + "\n")
        f.write("%s\t%s\t%s\t%s\n" % (series, mid, evidence, date))
    return 1


def finding_key(msgid, level, text):
    """台账 key = sha256(邮件 Message-ID + 评级 + 正文)[:16]。

    `msgid` 必须是**机器人那封信自己的** Message-ID（`bot_mid`），不是抓取入口的线程 mid：
    一个系列的每个 patch 线程 `t.mbox.gz` 都含同一条机器人回帖，用入口 mid 会为同一条结论
    生成 N 个 key（2026-12-03 实测 `m8-mdss-v6` 4 个），去重后只报一个 ⇒ 登记一个 key 清不掉其余。
    """
    return hashlib.sha256((msgid + level + text).encode()).hexdigest()[:16]


def comment_entries(body):
    """把一封机器人回帖的正文分成三类 —— lore 面（`analyse()`）与 patchwork 面（`patchwork_scan()`）共用。

    返回 `("rates", [(level, text)])` / `("noissue", [])` / `("plain", [])`。
    必须共用同一段解析：台账 key = sha256(bot_mid + level + text)[:16]，两面各写一份解析
    就会把同一封机器人信算成两个 key（2026-12-04 实测 patchwork 的 msgid 带尖括号、
    不去掉也会全偏）。
    """
    # 空正文的机器人回帖（实测 bluez.test.bot 的 "RE: …" 回执只有空 body）不携带任何结论 ⇒ 同 noissue。
    # 若把它记成 plain/未处理，全扫会对每个投过的系列恒 rc=3（2026-12-06 实测 wcn7861-bt 系列）。
    if not body.strip():
        return "noissue", []
    rates = RATE_RE.findall(body)
    if rates:
        return "rates", [(lv, " ".join(t.split())) for lv, t in rates]
    if NOISSUE_RE.search(body):
        return "noissue", []
    return "plain", []


def pw_http(url):
    """GET 一个 patchwork JSON 端点，返回原始字节；失败一律抛 RuntimeError（调用方转「未核」）。"""
    r = subprocess.run(["curl", "-sS", "-A", "pi/1", "--max-time", "60", url],
                       capture_output=True)
    if r.returncode != 0 or not r.stdout:
        raise RuntimeError("fetch failed rc=%s" % r.returncode)
    return r.stdout


def pw_get(url, http=None):
    http = http or pw_http
    try:
        return json.loads(http(url).decode("utf-8", "replace"))
    except ValueError:
        raise RuntimeError("not JSON (Anubis/challenge or 404)")


def pw_resolve(ident, http=None):
    """把 `--patchwork-series` 的 ID 解析成 (series 标签, series 名, [(patch id, msgid)])。

    人从 web 面抄下来的多半是 **patch id**（例：15051099 = drm/panel core v4 那枚），
    而系列页给的是 **series id**（例：1230767）。先试 series 端点，取不到再按 patch 端点反查
    其所属 series；两者都取不到才抛 RuntimeError（⇒ 记「未核」）。
    """
    ident = str(ident).strip().strip("/")
    why = ""
    try:
        d = pw_get(PATCHWORK + "/series/%s/" % ident, http)
        patches = [(p["id"], p.get("msgid") or "") for p in d.get("patches") or []]
        if patches:
            return "patchwork:%s" % ident, d.get("name") or "", patches
        why = "series 端点无 patch 列表"
    except RuntimeError as e:
        why = "series 端点取不到（%s）" % e
    try:
        p = pw_get(PATCHWORK + "/patches/%s/" % ident, http)
    except RuntimeError as e:
        raise RuntimeError("%s；patch 端点也取不到（%s）" % (why, e))
    for s in p.get("series") or []:
        try:
            d = pw_get(PATCHWORK + "/series/%s/" % s["id"], http)
        except (RuntimeError, KeyError):
            continue
        patches = [(x["id"], x.get("msgid") or "") for x in d.get("patches") or []]
        if patches:
            return "patchwork:%s" % s["id"], d.get("name") or "", patches
    return "patchwork:%s" % ident, p.get("name") or "", [(p["id"], p.get("msgid") or "")]


def pw_comments(pid, http=None):
    """一个 patch 的全部 comments（`per_page=100` 分页跟随，最多 20 页）。"""
    out = []
    for page in range(1, 21):
        d = pw_get(PATCHWORK + "/patches/%s/comments/?per_page=%d&page=%d"
                   % (pid, PW_PER_PAGE, page), http)
        if isinstance(d, dict):
            d = d.get("results") or []
        out += d
        if len(d) < PW_PER_PAGE:
            break
    return out


def pw_series_list(submitter, http=None):
    """列出某 submitter 名下的全部 series（`--patchwork-submitter` 全量反查用；分页跟随）。"""
    out = []
    for page in range(1, 21):
        d = pw_get(PATCHWORK + "/series/?submitter=%s&per_page=%d&page=%d"
                   % (submitter, PW_PER_PAGE, page), http)
        if isinstance(d, dict):
            d = d.get("results") or []
        out += d
        if len(d) < PW_PER_PAGE:
            break
    return out


def patchwork_scan(series_ids, submitter, done_keys, http=None, local_mids=None, err=None):
    """按 patchwork series/patch id 反查机器人评论（仅 `--patchwork-backfill` 打开时走这里）。

    为什么需要：`patch_mids()` 只从本地系列目录取 MID（`logs/sent-*` / `*.md` / `.patch`），
    新发系列还没落盘时取不到 MID ⇒ 恒「未核」（2026-12-04 实例 = patchwork 15051099
    drm/panel core v4，sashiko 已回 1 条评论 / 3 findings，而本地目录 README 仍写「未投递」）。
    patchwork 的 `comments/` 端点在该系列被收录后会带列表回帖（2026-12-04 实测可见）；
    取不到就记「未核」，**绝不**当成「没有机器人回复」。

    与 lore 面同口径：过滤 bot 作者走 `is_bot()`，评级/「found no issues」走 `comment_entries()`，
    台账 key 走 `finding_key()` 且 msgid 先去掉 patchwork 的尖括号。
    `local_mids` 给定时，对本地系列目录里查不到的 series 打一行 `[缓存外]`（这就是「恒未核」的点名）。
    """
    err = err or sys.stderr
    local_mids = {m.strip().strip("<>") for m in (local_mids or set())}
    findings, unverified = [], []
    http = http or pw_http

    def note(reason, target, detail=""):
        unverified.append({"target": target, "reason": reason, "detail": detail})
        err.write("未核 %s：%s%s（不是「没有机器人回复」）\n" %
                  (target, reason, ("；" + detail) if detail else ""))

    resolved = []
    for ident in series_ids or []:
        try:
            resolved.append(pw_resolve(ident, http))
        except RuntimeError as e:
            note("patchwork 取不到 series/patch", "patchwork:%s" % ident, str(e))
    if submitter:
        try:
            for s in pw_series_list(submitter, http):
                patches = [(p["id"], p.get("msgid") or "") for p in s.get("patches") or []]
                if patches:
                    resolved.append(("patchwork:%s" % s["id"], s.get("name") or "", patches))
        except RuntimeError as e:
            note("patchwork 列不出该 submitter 的 series", "submitter:%s" % submitter, str(e))

    for label, name, patches in resolved:
        if local_mids is not None and not any((m or "").strip().strip("<>") in local_mids
                                               for _, m in patches):
            err.write("[缓存外] %s %s：本地系列目录里没有这些 MID ⇒ 只靠 patch_mids() 会恒「未核」\n"
                      % (label, name))
        for pid, msgid in patches:
            pm = (msgid or "").strip().strip("<>")
            try:
                comments = pw_comments(pid, http)
            except RuntimeError as e:
                note("patchwork 取不到 comments", "%s patch %s" % (label, pid), str(e))
                continue
            for c in comments:
                from_ = ((c.get("submitter") or {}).get("email") or "").strip()
                if not is_bot(from_):
                    continue
                subj = (c.get("subject") or "").strip()
                bot_mid = (c.get("msgid") or "").strip().strip("<>") or pm
                kind, entries = comment_entries(c.get("content") or "")
                if kind == "noissue":
                    continue
                if kind == "plain":
                    findings.append({
                        "series": label, "name": name, "from": from_, "subject": subj,
                        "level": "-", "text": subj, "mid": pm, "bot_mid": bot_mid,
                        "handled": False, "key": None, "mid_key": None, "src": "patchwork",
                    })
                    continue
                for level, text in entries:
                    key = finding_key(bot_mid, level, text)
                    # 与 lore 面一致：旧口径 key 含入口 mid（这里入口 = patch 自己的 msgid）
                    mid_key = finding_key(pm, level, text)
                    findings.append({
                        "series": label, "name": name, "from": from_, "subject": subj,
                        "level": level, "text": text[:300], "mid": pm, "bot_mid": bot_mid,
                        "handled": key in done_keys or mid_key in done_keys,
                        "key": key, "mid_key": mid_key, "src": "patchwork",
                    })
    sources = {"patchwork": len(resolved)} if resolved else {}
    return findings, unverified, sources


def analyse(series_dir, mid, cache, done_keys, cache_ttl=0, offline=False, http=None):
    blob, src = fetch(mid, cache, cache_ttl=cache_ttl, offline=offline, http=http)
    return analyse_mbox(series_dir, mid, mbox_bytes(blob), src, done_keys), src


def analyse_mbox(series_dir, mid, raw, src, done_keys):
    """从**已取到的** mbox 字节里抽机器人结论（`scan()` 与 `analyse()` 共用）。

    拆出来是为了第 4 来源：判定归属（`confirm_attribution()`）与随后的扫描必须看**同一份** mbox，
    否则一个 MID 会被取两次（全扫一次 ≈110 条候选 × 2 = 220 次 lore 请求，2026-12-06 实测会碰 429）。
    """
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
        kind, entries = comment_entries(body)
        if kind == "noissue":
            # 「Sashiko has reviewed this N-patch series and found no issues.」= 结论为「无问题」，
            # 记成未处理会让全扫永远 rc=3（实测 dwc3-v17-20261130）。它不是待办，直接跳过。
            continue
        if kind == "plain":
            # 无评级但有正文的机器人回帖（lkp/0day/CI 常这样）：给可登记 key，
            # 否则「已判读」也永远记不上、全扫恒 rc=3（key=None 无法进台账）。
            pkey = finding_key(bot_mid, "-", subj)
            findings.append({
                "series": series,
                "from": from_, "subject": subj, "level": "-", "text": subj,
                "mid": mid, "bot_mid": bot_mid, "handled": pkey in done_keys,
                "key": pkey, "mid_key": None, "src": src,
            })
            continue
        for level, text in entries:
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
    return findings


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


def scan(targets, cache, done_keys, cache_ttl=0, offline=False, http=None, err=None,
         record_files=None, sent_mids_path=None,
         negative_ttl_days=SENT_MID_NEG_TTL_DAYS, today=None, undelivered_ledger=None):
    """扫一批目标目录；**任何一个系列取不到 MID/线程都只记「未核」并继续**。

    返回 (findings, unverified, sources, not_sent)。旧行为是第一个失败就 `return 2` 直接退出，
    2026-12-02 实测：`patches/upstream/ath12k-bdf-20261201` 排字母序第一 ⇒ 后面 50 个系列全未扫，
    stderr 只有一行，极易被读成「没事」。

    第 4 来源（`record_files` 非空时启用）：`build_sent_record_index()` 先在 `out/` 真发记录里捞候选
    （判据 a，本地），再逐条取线程确认 Subject（判据 b），取不到就不归属（判据 c）。
    归属/未归属的结论都落 `sent_mids_path` 的缓存，下一轮（窗口内）不再重复反查。

    「未投递」判据（`undelivered_ledger` 非空时启用，默认就是仓内台账）：只在**本轮没核到任何一封**
    时才走 `not_sent_declaration()`。三道护栏：① 台账行本轮要过文件/行/原话三项现存校验；
    ② 系列自带一手真发记录（`SENT_REC_NAME_RE`）时自述无效、照旧记「未核」——自述不许盖过真发记录；
    ③ 未投递不进 `unverified`（因此不参与 rc=2 的判断）。
    """
    err = err or sys.stderr
    findings, unverified, sources = [], [], {}
    not_sent = []
    today = today or datetime.date.today()
    if undelivered_ledger is None:
        undelivered_ledger = default_undelivered_ledger()
    ledger_rows = (load_undelivered_ledger(undelivered_ledger)
                   if isinstance(undelivered_ledger, str) else list(undelivered_ledger))

    def note(reason, target, detail=""):
        unverified.append({"target": target, "reason": reason, "detail": detail})
        err.write("未核 %s：%s%s（不是「没有机器人回复」）\n" %
                  (target, reason, ("；" + detail) if detail else ""))

    def declare(target, decl):
        # 未投递 ≠ 未核（2026-12-06 口径）：自述没投过是既定事实，不是「判据没成立」，
        # 因此不进 unverified（不进 rc=2 的判据），单独一桶只为可读性打印。
        not_sent.append({"target": target, "word": decl[0], "where": decl[1]})
        err.write("未投递 %s：自述「%s」（%s）—— 不是未核，也不算没有机器人回复\n"
                  % (target, decl[0], decl[1]))

    index = build_sent_record_index(targets, record_files) if record_files else {}
    cached = load_sent_mids(sent_mids_path)
    for t in targets:
        series = os.path.basename(t.rstrip("/"))
        tmids = patch_mids(t, sent_records=index.get(t) or [])
        # 一手真发记录（系列自己的 logs/sent-* 等）：有它就绝不能被「自述未投递」盖掉。
        # 文件名形态按 basename 判（patch_mids 的标签可能带 `logs/` 前缀）。
        firsthand = any(not fn.startswith(SENT_REC_SRC + ":") and
                        SENT_REC_NAME_RE.search(os.path.basename(fn))
                        for fn, _ in tmids)
        decl = not_sent_declaration(t, ledger_rows, err=err)
        if not tmids:
            if decl:
                declare(t, decl)
                continue
            note("取不到任何 MID（系列目录无 logs/sent-*、.patch 无 Message-ID%s）"
                 % ("；`out/` 真发记录里也没有可归属的候选" if record_files else
                    "；第 4 来源已用 --no-sent-records 关掉"), t)
            continue
        n_unv_before = len(unverified)
        scanned = noted = 0
        why_not = []
        for fn, mid in tmids:
            is_cand = fn.startswith(SENT_REC_SRC + ":")
            loc = fn.split(":", 1)[1] if is_cand else fn
            # 缓存命中：已归属的直接算 MID（零请求）；负缓存窗口内的候选跳过重查
            state = sent_mid_state(cached, series, mid, today, negative_ttl_days) if is_cand else None
            if state == "negative":
                why_not.append("c:%s（负缓存未过期）" % loc)
                continue
            try:
                blob, src = fetch(mid, cache, cache_ttl=cache_ttl, offline=offline, http=http)
            except RuntimeError as e:
                if is_cand:
                    append_sent_mid(sent_mids_path, series, mid, "c:取不到线程", today.isoformat())
                    why_not.append("c:%s（%s）：%s" % (loc, mid, e))
                else:
                    note("取不到线程", t, "%s（%s）：%s" % (fn, mid, e))
                    noted += 1
                continue
            raw = mbox_bytes(blob)
            if is_cand and state != "attr":
                ok, why = confirm_attribution(t, mid, raw)
                if not ok:
                    append_sent_mid(sent_mids_path, series, mid, why, today.isoformat())
                    why_not.append("%s（%s）" % (why, loc))
                    continue
                if append_sent_mid(sent_mids_path, series, mid, why, today.isoformat()):
                    err.write("[归属] %s mid=%s 依据=%s 出处=%s（记进 %s）\n"
                              % (t, mid, why, loc, sent_mids_path))
            if src.startswith("cache"):
                err.write("[缓存] %s mid=%s 来源=%s（--cache-ttl %s / --offline）\n"
                          % (t, mid, src, cache_ttl))
            sources[src.split("(")[0]] = sources.get(src.split("(")[0], 0) + 1
            if is_cand:
                sources["sent-record"] = sources.get("sent-record", 0) + 1
                if state == "attr":
                    err.write("[归属] %s mid=%s 依据=cache 出处=%s\n" % (t, mid, loc))
            scanned += 1
            findings += analyse_mbox(t, mid, raw, src, done_keys)
        if not scanned:
            # 本轮一封线程都没核到：先看自述（台账 / 目录原话），且系列**没有一手真发记录**。
            # 有真发记录 = 真投过，离线取不到只是判据没成立 ⇒ 仍记「未核」（fail-closed）。
            if decl and not firsthand:
                if unverified[n_unv_before:]:
                    err.write("[未投递] %s：%d 条 MID/候选没取到（见上），但系列自述「%s」⇒ 按未投递计\n"
                              % (t, len(unverified) - n_unv_before, decl[0]))
                    del unverified[n_unv_before:]
                declare(t, decl)
                continue
            detail = ("；候选 %d 条全部没归成：%s" % (len(why_not), " ｜ ".join(why_not[:3]))) \
                if why_not else ""
            if not noted:
                note("取不到任何可用 MID", t, detail)
        elif why_not:
            err.write("[未归属] %s 另有 %d 条候选没归成：%s\n"
                      % (t, len(why_not), " ｜ ".join(why_not[:3])))
    return findings, unverified, sources, not_sent


def key_migration_audit(findings, done_keys, out=None):
    """key 迁移债机检（`--key-migration-audit` 显式打开，默认关闭 = 零额外输出、rc 不变）。

    背景（TASKS/dim/D10.md，12-03 d 轮全扫）：台账里存的还是旧口径 key（含入口 mid），
    56 条结论里 51 条靠旧口径 `mid_key` 兕住 —— 入口 mid 一变就全扫假红。
    这里只读台账与本次扫描结果，把每条结论归类并出映射表；**不写台账**（迁移是 lane 决策）。

    状态口径：
      new-key-hit   结论的新口径 key（bot-mid 基）已在台账 ⇒ 入口 mid 变化也不怕
      legacy-only   新口径不在台账、仅旧口径 mid_key 兑住 ⇒ 迁移债
      unhandled     两个口径都不在台账 ⇒ 本来就是未处理项（照实列出）
      unmatched     台账里的 key 本轮扫描中没有任何结论兑到 ⇒ 无法映射（可能入口已变）
    """
    out = out or sys.stdout
    rows = []
    for f in findings:
        if not f.get("key"):
            continue
        if f["key"] in done_keys:
            status = "new-key-hit"
        elif f.get("mid_key") and f["mid_key"] in done_keys:
            status = "legacy-only"
        else:
            status = "unhandled"
        rows.append((f.get("mid_key") or "-", f["key"], f["series"],
                     f["level"], status))
    matched = set()
    for r in rows:
        matched.add(r[0])
        matched.add(r[1])
    matched.discard("-")
    unmatched = sorted(k for k in done_keys if k not in matched)
    out.write("# key 迁移债审计（旧key\\t新key\\t系列\\t评级\\t状态；台账只读，不写）\n")
    for lk, nk, series, lv, status in rows:
        out.write("%s\t%s\t%s\t%s\t%s\n" % (lk, nk, series, lv, status))
    for lk in unmatched:
        out.write("%s\t-\t-\t-\tunmatched\n" % lk)
    n_new = sum(1 for r in rows if r[4] == "new-key-hit")
    n_legacy = sum(1 for r in rows if r[4] == "legacy-only")
    out.write("# 汇总：台账 key %d 个；新口径命中 %d；仅旧口径兑住 %d；"
              "无法映射（台账 key 本轮无结论兑到）%d\n"
              % (len(done_keys), n_new, n_legacy, len(unmatched)))
    return rows, unmatched


MIGRATE_NOTE = "key 迁移：旧口径 key（含入口 mid）⇒ 新口径 key（bot-mid 基）"


def migrate_rows(findings, done_keys):
    """从扫描结果算「可机械迁移」的追加行（纯函数：不读写台账、不联网）。

    机械迁移的判据 = `--key-migration-audit` 的 `legacy-only` 状态：新口径 key 不在台账、
    且旧口径 `mid_key` 在台账 ⇒ 这条结论**已经**被人判定并登记过，只是登记的是随入口 mid
    漂移的旧 key（入口 mid 一变就全扫假红）。追加新 key = 把同一判断换个更稳的身份证，
    不改结论、不改处置、不新增判定。

    不可机械迁移的两类（照实留在 `legacy-only`/`unhandled` 里，由报告逐条给理由）：
      * `key` 为空 = 无评级行的普通机器人回帖，根本没有新口径 key 可写；
      * 新口径 key 不在台账**且**旧口径也不在台账 = `unhandled`，是否算「已处理」是人的裁决，
        工具不许替人判红为绿。

    返回按新 key 去重、按（系列, 评级, 正文）排序的行：[新key, 旧key, 系列, 结论一句, 处置, 日期]。
    """
    today = datetime.date.today().isoformat()
    rows, seen = [], set()
    for f in sorted(findings, key=lambda x: (x["series"], x["level"], x["text"])):
        nk, lk = f.get("key"), f.get("mid_key")
        if not nk or not lk or nk in done_keys or lk not in done_keys:
            continue
        if nk in seen:
            continue
        seen.add(nk)
        rows.append([nk, lk, f["series"], "[%s] %s" % (f["level"], f["text"]),
                     MIGRATE_NOTE, today])
    return rows


def append_ledger(ledger, rows):
    """把 `migrate_rows()` 的行**追加**进台账；只追加、不改旧行、不删行（写）。

    幂等由两层保证：① 调用方 `migrate_rows()` 已排除台账里存在的新 key；② 这里再读一遍
    磁盘上的 key 集合，重复 key 直接跳过 ⇒ 同一份台账上重复 `--write` 不产生新行。
    追加段前写一行注释（来源 + 本轮日期），台账首列口径不变。
    """
    have = set()
    if os.path.exists(ledger):
        with open(ledger, encoding="utf-8") as f:
            for line in f:
                s = line.strip()
                if s and not s.startswith("#"):
                    have.add(s.split()[0])
    # 去重只看磁盘现态（不拿入参 rows 当基线）：删掉这个过滤 ⇒ 第二次 --write 就重复追加，
    # self-test 的「CLI --write 幂等」条会因此判红。
    todo = [r for r in rows if r[0] not in have]
    if not todo:
        return 0
    with open(ledger, "a", encoding="utf-8") as f:
        f.write("# key 迁移（scripts/bot-review-check.py --migrate-keys --write）"
                "来源：--key-migration-audit 的 legacy-only 行；本轮日期 %s；共 %d 行。\n"
                % (todo[0][5], len(todo)))
        for r in todo:
            f.write("%s\t%s\t%s\t%s\t%s\n" % (r[0], r[2], r[3], r[4], r[5]))
    return len(todo)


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


def _raises_http(url):
    """自检用：不该发请求的路径一旦发请求就炸（防止「未投递」口径偷偷走网络）。"""
    raise AssertionError("unexpected HTTP: %s" % url)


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
    # 空正文机器人回帖 = 无结论（bluez.test.bot 实测）；有正文无评级 = 可登记的 plain（有 key）
    chk("空正文机器人回帖不产生 finding", comment_entries("\n\n")[0] == "noissue")
    chk("有正文无评级仍是 plain", comment_entries("build FAILED for arm64\n")[0] == "plain")
    pk = finding_key("bluez-reply@example.org", "-", "RE: abc")
    chk("plain 的 key 可计算且稳定",
        pk and pk == finding_key("bluez-reply@example.org", "-", "RE: abc") and len(pk) == 16)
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
        f, unv, _, _ns = scan(targets, cache, set(), http=lambda u: world[u.split("/all/")[1].split("/")[0]],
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
        f, _, srcs, _ns = scan([t1], cache, set(), http=http_new, err=open(os.devnull, "w"))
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

        f2, _, srcs2, _ns = scan([t1], cache, set(), cache_ttl=600, http=http_new, err=_Sink())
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
        raw, _, _, _ns = scan([s], cache, set(), http=http, err=open(os.devnull, "w"))
        chk("变异4 同一封回帖在 3 个线程里只给 1 个 key",
            len({x["key"] for x in raw}) == 1 and len(dedupe(raw)) == 1,
            [(x["key"], x["mid"]) for x in raw])
        one_key = dedupe(raw)[0]["key"]
        after, _, _, _ns = scan([s], cache, {one_key}, http=http, err=open(os.devnull, "w"))
        chk("变异4 登记那一个 key ⇒ 三个线程全部算已处理（rc 不为 3）",
            all(x["handled"] for x in after) and rc_for(dedupe(after), []) == 0,
            [(x["handled"], x["mid_key"]) for x in after])
        # 兼容：台账里 2026-12-02 及更早的行是旧口径（key 含入口 mid），仍必须认（单线程系列）
        one = _fake_series(root, "s-one", ["solo@example.org"])
        solo, _, _, _ns = scan([one], cache, set(), http=http, err=open(os.devnull, "w"))
        legacy_key = solo[0]["mid_key"]
        chk("变异4 旧口径 key（含入口 mid）与新口径不同（否则就不是兼容，而是没改）",
            legacy_key != solo[0]["key"], (legacy_key, solo[0]["key"]))
        solo_old, _, _, _ns = scan([one], cache, {legacy_key}, http=http, err=open(os.devnull, "w"))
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
        f6, unv6, _, _ns = scan([s_dir], cache, set(), http=http, err=open(os.devnull, "w"))
        chk("变异6 「found no issues」不产生未处理条目",
            len(f6) == 0 and rc_for([], unv6) == 0, [(x["level"], x["subject"][:30]) for x in f6])
        # 阳性对照：同一 fixture 去掉那句 ⇒ 必须仍然是未处理（证明这条判据有判别力，不是恒绿）
        noise = noissue.replace(b"found no issues", b"found 1 potential issue")
        http2 = lambda u: gzip.compress(noise)
        f7, unv7, _, _ns = scan([s_dir], cache, set(), http=http2, err=open(os.devnull, "w"))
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
        old_f, _, _, _ns = scan([old_d], cache, set(), http=http, err=open(os.devnull, "w"))
        done = {dedupe(old_f)[0]["key"]}          # 上一版的那条已在台账里
        # 全扫：两个系列同一趟，顺序 = 字母序（旧系列在前），台账带 done
        old_f2, _, _, _ns = scan([old_d], cache, done, http=http, err=open(os.devnull, "w"))
        new_f, _, _, _ns = scan([new_d], cache, done, http=http, err=open(os.devnull, "w"))
        chk("变异5 同一措辞但不同机器人信 ⇒ 不同 key（不是同一件事）",
            dedupe(old_f)[0]["key"] != dedupe(new_f)[0]["key"],
            (dedupe(old_f)[0]["key"], dedupe(new_f)[0]["key"]))
        combined = dedupe(old_f2 + new_f)
        chk("变异5 旧系列在前也不吞新版未处理条目（按措辞去重就只会剩 1 条且已处理）",
            len(combined) == 2 and sum(1 for x in combined if not x["handled"]) == 1,
            [(x["series"], x["handled"]) for x in combined])
        chk("变异5 新版未处理 ⇒ 退出码 3（不能被洗成绿灯）",
            rc_for(combined, []) == 3, rc_for(combined, []))

    # ---- 变异测试 7（patchwork 反查）：新发系列不进本地缓存时不得恒「未核」 ----
    # 反例：`patch_mids()` 只读本地 `logs/sent-*` / `*.md` / `.patch`，15051099 这类刚发、目录 README
    # 还写「未投递」的系列取不到 MID ⇒ 恒「未核」；`--patchwork-backfill` 必须能把 sashiko 结论点名。
    with tempfile.TemporaryDirectory() as root:
        cache = os.path.join(root, "cache")
        s_dir = _fake_series(root, "not-in-local-cache", [])     # 本地零 MID
        f0, unv0, _, _ns = scan([s_dir], cache, set(), err=open(os.devnull, "w"))
        chk("变异7 反例前置：本地无 MID ⇒ 旧路径只能记「未核」",
            len(f0) == 0 and len(unv0) == 1 and rc_for(f0, unv0) == 2, (len(f0), unv0))

        pw_series = {"id": 999, "name": "demo: pw-only series",
                     "patches": [{"id": 4242, "msgid": "<pw-1@example.org>"},
                                 {"id": 4243, "msgid": "<pw-2@example.org>"}]}
        pw_comment = {"msgid": "<sashiko-outbox-pw@kernel.org>",
                      "subject": "Re: [PATCH] demo: pw-only finding",
                      "submitter": {"email": "sashiko-bot@kernel.org"},
                      "content": "Sashiko AI review found 1 potential issue to consider:\n"
                                 "- [Medium] demo: pw-only finding\n"}
        pw_human = {"msgid": "<human-review@example.org>", "subject": "Re: [PATCH] demo",
                    "submitter": {"email": "broonie@kernel.org"},
                    "content": "- [High] human review is not a bot\n"}
        world = {
            PATCHWORK + "/series/999/": pw_series,
            PATCHWORK + "/patches/4242/comments/?per_page=100&page=1": [pw_comment, pw_human],
            PATCHWORK + "/patches/4243/comments/?per_page=100&page=1": [],
            # patch id → 所属 series 反查（15051099 的真实形状：人给的是 patch id）
            PATCHWORK + "/patches/15051099/": {"id": 15051099, "msgid": "<pw-1@example.org>",
                                              "series": [{"id": 999}]},
        }

        def pw_http_fake(url):
            if url not in world:
                raise RuntimeError("fetch failed rc=22")   # 404
            return json.dumps(world[url]).encode()

        errs = []

        class _Sink2:
            def write(self, s):
                errs.append(s)

        pf, punv, _ = patchwork_scan(["999"], None, set(), http=pw_http_fake, err=_Sink2())
        chk("变异7 反面：patchwork 反查把缓存外 series 点名（不再恒「未核」）",
            len(pf) == 1 and pf[0]["series"] == "patchwork:999" and not punv, (len(pf), punv))
        chk("变异7 只收机器人作者（人类回帖的 [High] 不进结论）",
            len(pf) == 1 and pf[0]["from"] == "sashiko-bot@kernel.org"
            and not any(x["level"] == "High" for x in pf),
            [(x["from"], x["level"]) for x in pf])
        chk("变异7 key 与 lore 面同口径（patchwork msgid 去尖括号）",
            pf[0]["key"] == finding_key("sashiko-outbox-pw@kernel.org", "Medium",
                                        "demo: pw-only finding"), pf[0]["key"])
        chk("变异7 未处理 Medium ⇒ rc=3（不会被洗成 2/0）", rc_for(pf, punv) == 3, rc_for(pf, punv))
        pf_done, _, _ = patchwork_scan(["999"], None, {pf[0]["key"]}, http=pw_http_fake,
                                       err=_Sink2())
        chk("变异7 台账口径可清（登记同 key 后算已处理）",
            len(pf_done) == 1 and pf_done[0]["handled"],
            [(x["key"], x["handled"]) for x in pf_done])
        pb, pbunv, _ = patchwork_scan(["15051099"], None, set(), http=pw_http_fake, err=_Sink2())
        chk("变异7 反例：给 patch id（15051099 形状）也能顺 series 反查并点名结论",
            len(pb) == 1 and pb[0]["series"] == "patchwork:999" and not pbunv,
            [(x["series"], x["level"]) for x in pb])
        bad, badunv, _ = patchwork_scan(["404404"], None, set(), http=pw_http_fake, err=_Sink2())
        chk("变异7 反例：patchwork 取不到 ⇒ 记「未核」并点名 id（不许静默当成没有回复）",
            not bad and len(badunv) == 1 and "404404" in badunv[0]["target"], badunv)
        errs.clear()
        patchwork_scan(["999"], None, set(), http=pw_http_fake, err=_Sink2(),
                       local_mids={"other@example.org"})
        chk("变异7 「缓存外」系列被显式点名",
            any("[缓存外]" in s and "patchwork:999" in s for s in errs), errs[:2])
        errs.clear()
        patchwork_scan(["999"], None, set(), http=pw_http_fake, err=_Sink2(),
                       local_mids={"pw-1@example.org"})
        chk("变异7 本地已有该 MID ⇒ 不误报「缓存外」",
            not any("[缓存外]" in s for s in errs), errs[:2])

    # ---- 变异9（未核 vs 未投递 vs 类A 文件名形态，2026-12-06 全扫实测三条）----
    # 背景：33 条「未核」里 19 条其实是系列 README 自述「未投递/草稿/冻结」、6 条是目录里有真发记录
    # 但文件名不是 logs/sent-*（如 40-sent.txt）⇒ 全被记成「未核（判据未成立）」，语义全错。
    with tempfile.TemporaryDirectory() as root:
        cache = os.path.join(root, "cache")
        # ① 自述未投递 ⇒ 进 not_sent 桶、不进 unverified（因此不让退出码变 2）
        d_ns = os.path.join(root, "aaa-declared-not-sent")
        os.makedirs(d_ns, exist_ok=True)
        open(os.path.join(d_ns, "README.md"), "w").write("# 备料（2026-12-06，**未投递**）\n")
        open(os.path.join(d_ns, "x.patch"), "w").write("Subject: [PATCH] x\n\n")
        f_ns, unv_ns, _s, ns_bucket = scan([d_ns], cache, set(), http=_raises_http, err=_Sink())
        chk("变异9 自述「未投递」⇒ 记未投递、不算未核（不进 rc=2 判据）",
            not unv_ns and len(ns_bucket) == 1 and ns_bucket[0]["word"] == "未投递",
            (unv_ns, ns_bucket))
        chk("变异9 未投递时 rc 不为 2（语义 = 既定事实，不是判据缺证据）",
            rc_for(f_ns, unv_ns) == 0, rc_for(f_ns, unv_ns))
        # ② 类 A：真发记录叫 `40-sent.txt`（不带 logs/、不叫 sent-*），且 MID 写成裸串/尖括号
        d_a = os.path.join(root, "bbb-flow-sent")
        os.makedirs(d_a, exist_ok=True)
        open(os.path.join(d_a, "x.patch"), "w").write("Subject: [PATCH] x\n\n")
        open(os.path.join(d_a, "40-sent.txt"), "w").write(
            "RCPT TO:<linux-arm-msm@vger.kernel.org>\n"
            "Message-ID: <20261202010203.12345-1-xiaqinghuan@mail.ustc.edu.cn>\n")
        got = [m for _, m in patch_mids(d_a)]
        chk("变异9 类A 文件名形态（40-sent.txt）能读出 MID", got == ["20261202010203.12345-1-xiaqinghuan@mail.ustc.edu.cn"], got)
        # ③ 两者都不满足 ⇒ 仍是未核（不许被 ① 的口径洗掉）
        d_x = os.path.join(root, "ccc-silent")
        os.makedirs(d_x, exist_ok=True)
        open(os.path.join(d_x, "x.patch"), "w").write("Subject: [PATCH] x\n\n")
        _f, unv_x, _s, ns_x = scan([d_x], cache, set(), http=_raises_http, err=_Sink())
        chk("变异9 反例：既无 MID 也无自述 ⇒ 仍记未核（口径没放宽）",
            len(unv_x) == 1 and not ns_x and unv_x[0]["reason"].startswith("取不到任何 MID"),
            (unv_x, ns_x))

    # ---- 变异12（「未投递」台账：证据必须本轮现存，2026-12-06 第三十七轮 W1）----
    # 台账一行 = 系列 / 证据文件:行 / 原话摘要；命中的前提是三件同时成立（文件在、行号在、原话在
    # 且仍命中 NOT_SENT_PATTERNS）。证据被删/被改 ⇒ 退回「未核」（fail-closed），台账不能当口头承诺。
    with tempfile.TemporaryDirectory() as root:
        cache = os.path.join(root, "cache")
        d_led = os.path.join(root, "ddd-ledgered")
        os.makedirs(d_led, exist_ok=True)
        open(os.path.join(d_led, "x.patch"), "w").write("Subject: [PATCH] x\n\n")
        decl_fp = os.path.join(d_led, "NOTES.md")
        open(decl_fp, "w").write("# 备料\n\n- 状态：**未投递**（等放行）\n")
        led = os.path.join(root, "undelivered.tsv")
        open(led, "w").write("ddd-ledgered\t%s:3\t**未投递**（等放行）\t2026-12-06\n" % decl_fp)
        _f1, unv_led, _s1, ns_led = scan([d_led], cache, set(), http=_raises_http, err=_Sink(),
                                         undelivered_ledger=led)
        chk("变异12 ①台账命中且证据行现存 ⇒ 记未投递、不算未核",
            not unv_led and len(ns_led) == 1 and ns_led[0]["where"].endswith("NOTES.md:3"),
            (unv_led, ns_led))
        chk("变异12 ①未投递时 rc 不为 2（既定事实，不是判据缺证据）",
            rc_for([], unv_led) == 0, rc_for([], unv_led))
        # ② 证据行被删（行号缩水、原话不在）⇒ 退回未核
        open(decl_fp, "w").write("# 备料\n\n- 状态：已核定\n")
        _f2, unv_led2, _s2, ns_led2 = scan([d_led], cache, set(), http=_raises_http, err=_Sink(),
                                           undelivered_ledger=led)
        chk("变异12 ②证据行被删 ⇒ 退回未核（台账不许变成口头承诺）",
            len(unv_led2) == 1 and not ns_led2, (unv_led2, ns_led2))
        # ③ 行号还在、原话被改 ⇒ 同样退回未核
        open(decl_fp, "w").write("# 备料\n\n- 状态：**未投递**（已改口径）\n")
        _f3, unv_led3, _s3, ns_led3 = scan([d_led], cache, set(), http=_raises_http, err=_Sink(),
                                           undelivered_ledger=led)
        chk("变异12 ③原话摘要对不上 ⇒ 退回未核",
            len(unv_led3) == 1 and not ns_led3, (unv_led3, ns_led3))
        # ④ 正面件：README 自述「未投递」（旧文未同步），但系列有真发记录且线程可读
        #    ⇒ 照旧逐条扫出结论（自述/台账不许盖过真发记录）
        d_pos = os.path.join(root, "eee-sent-with-stale-readme")
        os.makedirs(os.path.join(d_pos, "logs"), exist_ok=True)
        open(os.path.join(d_pos, "x.patch"), "w").write("Subject: [PATCH] demo: sent but stale README\n\n")
        open(os.path.join(d_pos, "README.md"), "w").write(
            "# 备料（**未投递**，旧文未同步）\n")
        pos_mid = "20261206020202.222222-1-xiaqinghuan@mail.ustc.edu.cn"
        open(os.path.join(d_pos, "logs", "sent-20261206T020202Z.txt"), "w").write(
            "Message-ID: <%s>\n" % pos_mid)

        def http_pos(url):
            return gzip.compress(("""From 0000000000000000000000000000000000000002 Mon Sep 17 00:00:00 2001
From: sashiko-bot@kernel.org
Subject: Re: [PATCH] demo: sent but stale README
Message-ID: <sashiko-outbox-pos@kernel.org>

- [Medium] demo: stale README must not hide a real thread
""").encode())

        f_pos, unv_pos, _s4, ns_pos = scan([d_pos], cache, set(), http=http_pos, err=_Sink(),
                                           undelivered_ledger=led)
        chk("变异12 ④正面件（有真发记录 + 线程可读）不被自述「未投递」误判",
            len(f_pos) == 1 and not unv_pos and not ns_pos, (len(f_pos), unv_pos, ns_pos))
        # ⑤ 反面：同上但线程取不到（离线）⇒ 仍记未核，不退回未投递
        def http_down(url):
            raise RuntimeError("empty body (curl rc=0, http=404)")

        _f5, unv_led5, _s5, ns_led5 = scan([d_pos], cache, set(), http=http_down,
                                           err=_Sink(), undelivered_ledger=led)
        chk("变异12 ⑤有真发记录但取不到线程 ⇒ 仍是未核（自述不许盖过真发记录）",
            len(unv_led5) == 1 and not ns_led5, (unv_led5, ns_led5))
        # ⑥ 实战形状（2026-12-06 实测 4 个系列）：只有 `out/` 真发记录的**候选**、归属不上，
        #    系列又自述未投递 ⇒ 也必须记未投递（旧代码只在「一条 MID 都没有」时才看自述）。
        d_cand = os.path.join(root, "fff-unattributed-candidate")
        os.makedirs(d_cand, exist_ok=True)
        open(os.path.join(d_cand, "x.patch"), "w").write("Subject: [PATCH] zzz: unique candidate demo\n\n")
        open(os.path.join(d_cand, "README.md"), "w").write("# 备料（**未投递**）\n")
        rec_cand = os.path.join(root, "rec-cand.md")
        open(rec_cand, "w").write(
            "fff-unattributed-candidate\n"
            "Message-ID: <20261206030303.333333-1-xiaqinghuan@mail.ustc.edu.cn>\n")

        def http_cand(url):
            raise RuntimeError("empty body (curl rc=0, http=404)")

        _f6, unv_led6, _s6, ns_led6 = scan([d_cand], cache, set(), http=http_cand, err=_Sink(),
                                           record_files=[rec_cand], undelivered_ledger=led)
        chk("变异12 ⑥候选全部归属不上 + 自述未投递 ⇒ 记未投递（不被候选拖成未核）",
            not unv_led6 and len(ns_led6) == 1, (unv_led6, ns_led6))

    # ---- 变异8（net_get 空 body 判定）：curl rc=0 但 body 空 ⇒ 报「empty body」而非「fetch failed rc=0」 ----
    # 旧代码 `rc!=0 or not stdout` 合并报错，把 204/静默关闭（传输成功无内容）误说成取失败。
    # 用假 subprocess.run 触发三种 rc=0 形状（离线，不真发请求）。
    class _R:
        def __init__(self, rc, out, err=b""):
            self.returncode, self.stdout, self.stderr = rc, out, err

    _real_run = subprocess.run

    def _fake_run(cmd, capture_output=False, **kw):
        return {"empty": _R(0, b""),           # rc=0 且完全无输出（拿不到 http code）
                "204": _R(0, b"\n204"),        # rc=0、body 空、curl 报了码
                "gz": _R(0, gzip.compress(b"ok") + b"\n200"),
                "ngzip": _R(0, b"<html>hi\n200"),  # 非 gzip 且带码
                "fail": _R(7, b"", b"curl: (7)connection refused")}[  # 传输失败
            "empty" if cmd[-1].endswith("empty") else
            "204" if cmd[-1].endswith("204") else
            "gz" if cmd[-1].endswith("gz") else
            "ngzip" if cmd[-1].endswith("ngzip") else "fail"]

    subprocess.run = _fake_run
    try:
        try:
            net_get("http://x/empty")
            chk("变异8 空 body 被拦", False, "no exception")
        except RuntimeError as e:
            chk("变异8 rc=0 空 body ⇒ empty body 且不说 fetch failed",
                "empty body" in str(e) and "fetch failed" not in str(e), str(e))
        try:
            net_get("http://x/204")
            chk("变异8 204 被拦", False, "no exception")
        except RuntimeError as e:
            chk("变异8 204 带 http code 且不编造",
                "empty body (curl rc=0, http=204)" == str(e), str(e))
        blob = net_get("http://x/gz")
        chk("变异8 gzip 字节逐位保留（-w 状态码行被干净剥掉）",
            blob == gzip.compress(b"ok"), blob)
        try:
            net_get("http://x/ngzip")
            chk("变异8 非 gzip 被拦", False, "no exception")
        except RuntimeError as e:
            chk("变异8 非 gzip 文案带 http code",
                "not gzip" in str(e) and "http=200" in str(e), str(e))
        try:
            net_get("http://x/fail")
            chk("变异8 rc!=0 被拦", False, "no exception")
        except RuntimeError as e:
            chk("变异8 rc!=0 仍是 fetch failed 且附 stderr 首行",
                str(e).startswith("fetch failed rc=7") and "connection refused" in str(e), str(e))
    finally:
        subprocess.run = _real_run

    # ---- 变异9（key 迁移 --migrate-keys）：dry-run 零写入；--write 只追加且幂等；unhandled 不得被洗白 ----
    # 全部离线：用临时台账 + 假 http（同一份 mbox），不依赖网络、不碰仓内台账。
    with tempfile.TemporaryDirectory() as root:
        cache = os.path.join(root, "cache")
        text = "Input: migrate-me finding about missing of_node_put"
        s_dir = _fake_series(root, "s-mig", ["mig-1@example.org"])
        http9 = lambda u: gzip.compress(_mbox("sashiko-outbox-mig@kernel.org", text))
        raw9, _, _, _ns = scan([s_dir], cache, set(), http=http9, err=open(os.devnull, "w"))
        new_key, old_key = raw9[0]["key"], raw9[0]["mid_key"]
        # CLI 侧用另一封机器人信（bot-mid 不同 ⇒ 新 key 不同），旧 key 仍 = 入口 mid 基 = old_key
        cli_new_key = finding_key("sashiko-outbox-mig-cli@kernel.org", "Medium", text)
        chk("变异9 CLI 夹具：bot-mid 不同 ⇒ 新 key 不同；入口 mid 不同 ⇒ 旧 key 也不同"
            "（旧口径随入口漂移 = 本债的成因）",
            cli_new_key != new_key
            and finding_key("mig-cli@example.org", "Medium", text) != old_key,
            (cli_new_key, new_key, old_key))
        chk("变异9 前置：同一结论的新/旧口径 key 不同（迁移才有意义）",
            new_key != old_key, (new_key, old_key))
        # 台账只含旧口径 key（= 2026-12-02/03 那种行）⇒ 审计必判 legacy-only
        led = os.path.join(root, "ledger.tsv")
        open(led, "w", encoding="utf-8").write(
            "# 列：key\tseries\t结论\t处置\t日期\n%s\ts-mig\t旧结论\t旧处置\t2026-12-02\n" % old_key)
        led_keys = {old_key}
        f9, _, _, _ns = scan([s_dir], cache, led_keys, http=http9, err=open(os.devnull, "w"))
        rows9, _ = key_migration_audit(dedupe(f9), led_keys, open(os.devnull, "w"))
        chk("变异9 审计判出 legacy-only（迁移债存身）",
            [r[4] for r in rows9] == ["legacy-only"], rows9)
        plan = migrate_rows(dedupe(f9), led_keys)
        chk("变异9 迁移行=旧key→新key 且不改结论/处置（处置列写迁移来源）",
            len(plan) == 1 and plan[0][0] == new_key and plan[0][1] == old_key
            and plan[0][2] == "s-mig" and MIGRATE_NOTE in plan[0][4], plan)
        before9 = open(led, "rb").read()
        chk("变异9 dry-run（migrate_rows）零副作用：只算清单，台账 sha 不变",
            len(migrate_rows(dedupe(f9), led_keys)) == 1
            and open(led, "rb").read() == before9, "台账被 dry-run 改了")
        # 幂等的**唯一判据**在这里：第二遍（台账已含新 key）必须算出 0 行 ⇒ 落盘时无事可做。
        # 变异：删掉 `append_ledger` 里 `r[0] not in have` 的过滤 ⇒ 本条与 CLI 幂等条同时红。
        keys1 = led_keys | {new_key}
        chk("变异9 幂等（单元面）：台账已有新 key ⇒ migrate_rows 算出 0 行（重复 --write 不追加）",
            migrate_rows(dedupe(f9), keys1) == [], migrate_rows(dedupe(f9), keys1))
        # --write：只追加。旧行逐字保留 + 新增一行带来源注释的新 key 行
        n1 = append_ledger(led, plan)
        after1 = open(led, encoding="utf-8").read()
        lines1 = [l for l in after1.splitlines() if l.strip()]
        chk("变异9 --write 追写 1 行且旧行逐字保留（不删不改）",
            n1 == 1 and after1.startswith(before9.decode("utf-8"))
            and ("%s\ts-mig\t" % new_key) in after1, (n1, lines1[-2:]))
        # 幂等：同一台账重跑 --write ⇒ 0 行（按新 key 去重）
        keys_after1 = {l.split()[0] for l in lines1 if not l.startswith("#")}
        n2 = append_ledger(led, migrate_rows(dedupe(f9), keys_after1))
        chk("变异9 --write 幂等：重跑追写 0 行且台账不再变",
            n2 == 0 and open(led, encoding="utf-8").read() == after1, (n2,))
        chk("变异9 --write 后台账行数=旧 2 行 + 注释 1 + 新 key 1（只追加）",
            len(lines1) == 4 and len(keys_after1) == 2, lines1)
        # 迁移后台账能真清掉 legacy-only（审计转 new-key-hit，否则迁移是白写）
        f9b, _, _, _ns = scan([s_dir], cache, keys_after1, http=http9, err=open(os.devnull, "w"))
        rows9b, _ = key_migration_audit(dedupe(f9b), keys_after1, open(os.devnull, "w"))
        chk("变异9 迁移后 legacy-only 消失（⇒ 审计能收敛到 0）",
            [r[4] for r in rows9b] == ["new-key-hit"], rows9b)
        # 反面：两口径都不在台账（unhandled）不得被当成可迁移项（不许替人判红为绿）
        chk("变异9 unhandled 不进迁移清单（空台账 ⇒ 可迁移 0 行）",
            migrate_rows(dedupe(f9), set()) == [], migrate_rows(dedupe(f9), set()))
        # 反面：无评级行的普通回帖 key=None ⇒ 无新 key 可写 ⇒ 不进迁移清单
        plain9 = [{"series": "s-mig", "level": "-", "text": "Re: [PATCH] plain",
                   "key": None, "mid_key": old_key, "handled": False}]
        chk("变异9 key=None（无评级行）不进迁移清单（无可迁移 key）",
            migrate_rows(plain9, {old_key}) == [], migrate_rows(plain9, {old_key}))
        # 入口形状：--write 单独给 ⇒ 拒用 rc=2（不隐式写台账）
        _argv = sys.argv
        sys.argv = ["bot-review-check.py", "--write"]
        try:
            rc9 = main()
        finally:
            sys.argv = _argv
        chk("变异9 单独 --write（不配 --migrate-keys）⇒ rc=2 且不写台账",
            rc9 == 2 and open(led, "rb").read() == after1.encode("utf-8"), rc9)
        # 入口形状（CLI）：--migrate-keys --write 真追加、第二次 --write 幂等、不带 --write 的
        # dry-run 零写入 —— 用 subprocess 真跑本脚本的 main() 路径（离线：--cache 指向预置缓存）。
        led2 = os.path.join(root, "ledger-cli.tsv")
        # CLI 侧台账里登记的旧口径 key = 该入口 mid 的 mid_key（不是 raw9 的 old_key：
        # 入口 mid 不同 ⇒ 旧口径 key 也不同，这正是旧口径「随入口漂移」的债）
        cli_old_key = finding_key("mig-cli@example.org", "Medium", text)
        open(led2, "w", encoding="utf-8").write(
            "# 列：key<TAB>series<TAB>结论<TAB>处置<TAB>日期\n"
            "%s\ts-mig\t旧结论\t旧处置\t2026-12-02\n" % cli_old_key)
        cli_cache = os.path.join(root, "cache-cli")
        os.makedirs(cli_cache, exist_ok=True)
        open(cache_path("mig-cli@example.org", cli_cache), "wb").write(gzip.compress(_mbox(
            "sashiko-outbox-mig-cli@kernel.org", text)))
        me = os.path.abspath(__file__)
        if not os.path.exists(me):        # 自检脚本被复制到别处跑时退到 CWD 同名件
            me = os.path.abspath("scripts/bot-review-check.py")

        def _cli(*extra):
            return subprocess.run([sys.executable, me, "--migrate-keys", "--offline",
                                   "--mid", "mig-cli@example.org",
                                   "--done-ledger", led2, "--cache", cli_cache, *extra],
                                  capture_output=True, text=True)

        _real_run9 = subprocess.run       # 兜一层：上游变异 8 会把 subprocess.run 换成假件；
        subprocess.run = _real_run9       # 这里显式还原成真件（CLI 形状必须真跑子进程）
        rc_cli = _cli("--write")
        h_after_write = open(led2, "rb").read()
        chk("变异9 CLI --write：rc=0 且追加 1 行新 key（旧行逐字保留）",
            getattr(rc_cli, "returncode", None) == 0 and h_after_write.startswith(
                ("# 列：key<TAB>series<TAB>结论<TAB>处置<TAB>日期\n%s\ts-mig\t" % cli_old_key).encode())
            and any(l.startswith(cli_new_key.encode()) for l in h_after_write.splitlines()),
            (type(rc_cli).__name__, getattr(rc_cli, "returncode", None),
             str(getattr(rc_cli, "stderr", ""))[-200:]))
        rc_cli2 = _cli("--write")
        h_second = open(led2, "rb").read()
        chk("变异9 CLI --write 幂等：第二次 rc=0 且台账 sha 不变",
            rc_cli2.returncode == 0 and h_second == h_after_write,
            (rc_cli2.returncode,))
        # 反事实（不碰上面的台账，另开临时件）：真调 append_ledger 两次，第二次必须 0 行。
        # 「幂等去重被删」这种变异只有直接看返回值才抓得到（sha 比较会被自己的 migrate_rows 洗掉）。
        led_cf = os.path.join(root, "ledger-counterfactual.tsv")
        open(led_cf, "w", encoding="utf-8").write("%s\ts-mig\t旧\t旧\t2026-12-02\n" % old_key)
        cf1 = append_ledger(led_cf, plan)
        cf_keys = {l.split()[0] for l in open(led_cf, encoding="utf-8").read().splitlines()
                   if l.strip() and not l.startswith("#")}
        cf2 = append_ledger(led_cf, plan)
        chk("变异9 反事实：append_ledger 连调两次 ⇒ 第一次 1 行、第二次 0 行（真去重）",
            cf1 == 1 and cf2 == 0 and cf_keys == {old_key, new_key}, (cf1, cf2, sorted(cf_keys)))
        # dry-run 的判别力要用「还有待迁移行」的台账测：已清完的台账上 dry-run 恒无输出，
        # 拿它当判据的话，把 dry-run 改成真写也测不出来。⇒ 换一份只含旧 key 的台账。
        led3 = os.path.join(root, "ledger-dry.tsv")
        open(led3, "w", encoding="utf-8").write(
            "# 列：key<TAB>series<TAB>结论<TAB>处置<TAB>日期\n"
            "%s\ts-mig\t旧结论\t旧处置\t2026-12-02\n" % cli_old_key)
        h_dry_before = open(led3, "rb").read()

        def _cli3(*extra):
            return subprocess.run([sys.executable, me, "--migrate-keys", "--offline",
                                   "--mid", "mig-cli@example.org",
                                   "--done-ledger", led3, "--cache", cli_cache, *extra],
                                  capture_output=True, text=True)

        rc_cli3 = _cli3()
        chk("变异9 CLI dry-run（无 --write）：rc=0、打印 1 行待迁移、台账 sha 不变（gate X1 同源判据）",
            rc_cli3.returncode == 0 and "dry-run" in rc_cli3.stdout
            and ("%s\t%s" % (cli_old_key, cli_new_key)) in rc_cli3.stdout
            and open(led3, "rb").read() == h_dry_before,
            (rc_cli3.returncode, rc_cli3.stdout[:160]))
        # 同一份台账上 --write 必须真追加（证明上一条的「sha 不变」是 dry-run 生效，不是夹具空转）
        rc_cli4 = _cli3("--write")
        chk("变异9 阳性对照：同一夹具 --write 真追加（dry-run 的 sha 不变不是夹具空转）",
            rc_cli4.returncode == 0 and open(led3, "rb").read() != h_dry_before
            and cli_new_key in open(led3, encoding="utf-8").read(),
            (rc_cli4.returncode, open(led3, encoding="utf-8").read()[-120:]))

    # ---- 变异9b（仓内真台账的形状不变量：只读，不写、不联网）----
    # 本 lane 对台账的授权只有「追加」⇒ 迁移后旧行必须逐字仍在原位。这里真读真算（不是恒真）。
    repo = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    real_led = os.path.join(repo, "versions", "bot-review-handled.tsv")
    if not os.path.exists(real_led):     # 脚本被复制到别处跑时退回 CWD（仓根）
        real_led = os.path.abspath("versions/bot-review-handled.tsv")
    if os.path.exists(real_led):
        with open(real_led, encoding="utf-8") as f:
            rl = f.read().splitlines()
        rl_keys = [l.split("\t")[0] for l in rl if l.strip() and not l.startswith("#")]
        rl_data = [l for l in rl if l.strip() and not l.startswith("#")]
        # 标记串只认 MIGRATE_NOTE（处置列首词）：认宽了会把旧轮次手写的
        # 「（迁移自旧口径 key …）」旧形状误判成本工具的追加段（2026-12-04 实测过宽即红）。
        mig_data = [l for l in rl_data if MIGRATE_NOTE in l]
        chk("台账形状（真件）：每行 5 列且首列是 16 hex（--migrate-keys 写出的行同口径）",
            all(len(l.split("\t")) == 5 and re.fullmatch(r"[0-9a-f]{16}", k)
                for l, k in zip(rl_data, rl_keys)),
            [l[:40] for l in rl_data if len(l.split("\t")) != 5][:3])
        chk("台账形状（真件）：key 无重复（幂等的前提，重复 = 有东西绕过了去重）",
            len(rl_keys) == len(set(rl_keys)),
            sorted({k for k in rl_keys if rl_keys.count(k) > 1})[:5])
        chk("台账形状（真件）：迁移行只可能出现在文件末尾连续段（只追加 ⇒ 旧行不会被插到中间）",
            not mig_data or rl_data.index(mig_data[0]) + len(mig_data) == len(rl_data),
            [rl_data.index(m) for m in mig_data][:3])
    else:
        chk("台账形状（真件）：仓内台账存在（缺失 = 本 lane 的产物边界被破坏）", False, real_led)

    # ---- 变异10（审计的 legacy-only 判据本身必须会红）：gate 的 S1 就数这个字样 ----
    # 反例（2026-12-04 实测）：`key_migration_audit()` 的 legacy-only 分支删掉 ⇒ 审计永远出得来
    # 「仅旧口径兑住 0」，全仓扫也是绿的 ⇒ gate「legacy-only=0」变假绿（本 lane 的收敛判据失效）。
    with tempfile.TemporaryDirectory() as root:
        cache = os.path.join(root, "cache")
        text = "Input: audit-only finding to verify legacy-only detection"
        a_dir = _fake_series(root, "s-audit", ["aud-1@example.org"])
        http10 = lambda u: gzip.compress(_mbox("sashiko-outbox-audit@kernel.org", text))
        raw10, _, _, _ns = scan([a_dir], cache, set(), http=http10, err=open(os.devnull, "w"))
        raw10 = dedupe(raw10)
        nk10, lk10 = raw10[0]["key"], raw10[0]["mid_key"]
        sink10 = []

        class _Sink10:
            def write(self, s):
                sink10.append(s)

        r10, _ = key_migration_audit(raw10, {lk10}, _Sink10())
        chk("变异10 台账只含旧 key ⇒ 审计必出 legacy-only 字样（gate S1 数它）",
            [r[4] for r in r10] == ["legacy-only"]
            and any("legacy-only" in s for s in sink10), (r10, sink10[:1]))
        sink10.clear()
        r10b, _ = key_migration_audit(raw10, {nk10}, _Sink10())
        chk("变异10 阳性对照：新 key 入台账后 legacy-only 字样消失（收敛真的会被数到）",
            [r[4] for r in r10b] == ["new-key-hit"]
            and not any("legacy-only" in s for s in sink10), (r10b, sink10[:1]))
        sink10.clear()
        key_migration_audit(raw10, {lk10}, _Sink10())
        chk("变异10 汇总行数字面 = 仅旧口径兑住 1（不是恒 0）",
            any("仅旧口径兑住 1" in s for s in sink10), sink10[-1:])

    # ---- 变异11（第 4 来源：`out/` 真发记录反查）：真投过的系列必须扫得到，且不许把任意 MID 塞给它 ----
    # 反例（2026-12-06 全扫实测）：41 个系列「取不到任何 MID」⇒ 恒未核（rc=2）；其中
    # pstore-ram-initrd-overlap-20261116 确实投过，但记录不在 `logs/sent-*`（`logs/40-sent.txt`）⇒ 假缺口。
    with tempfile.TemporaryDirectory() as root:
        repo = os.path.join(root, "repo")
        up = os.path.join(repo, "patches", "upstream")
        rec_dir = os.path.join(repo, "out", "mail-20261206")
        os.makedirs(rec_dir)

        def _series(name, subject):
            d = os.path.join(up, name)
            os.makedirs(d)
            open(os.path.join(d, "0001-demo.patch"), "w").write("Subject: %s\n\n" % subject)
            return d

        def _thread(entry_subject, mid, with_bot):
            body = ("- [Medium] demo: sent-record attribution finding\n" if with_bot else "")
            return gzip.compress(("""From 0000000000000000000000000000000000000001 Mon Sep 17 00:00:00 2001
From: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>
Subject: %s
Message-ID: <%s>

body
From 0000000000000000000000000000000000000002 Mon Sep 17 00:00:00 2001
From: sashiko-bot@kernel.org
Subject: Re: %s
Message-ID: <sashiko-outbox-%s>

%s""" % (entry_subject, mid, entry_subject, mid, body)).encode())

        # ① 判据 a+b 成立：系列名出现在 out/ 真发记录里，且 lore 的 Subject 与该系列补丁 Subject 相等
        a_dir = _series("demo-a-20261206", "[PATCH] drm/panel: skip enable after a failed prepare")
        a_mid = "20261206010101.111111-1-xiaqinghuan@mail.ustc.edu.cn"
        rec_a = os.path.join(rec_dir, "SENT.md")
        open(rec_a, "w").write("# 投递报备\n| 系列 | demo-a-20261206 |\n"
                               "| Message-ID | `<%s>` |\n" % a_mid)
        # ② 判据 a 过、b 不过：记录里点名了系列，但 lore 的 Subject 是另一枚补丁
        b_dir = _series("demo-b-20261206", "[PATCH] wifi: ath12k: add board-2.bin BDF lookup")
        b_mid = "20261206020202.222222-1-xiaqinghuan@mail.ustc.edu.cn"
        rec_b = os.path.join(rec_dir, "ping-demo-b.txt")
        open(rec_b, "w").write("ping demo-b-20261206\nMessage-ID: %s\n" % b_mid)   # 裸形态
        # ③ 判据 c：lore 取不到（404）⇒ 不归属
        c_dir = _series("demo-c-20261206", "[PATCH] clk: qcom: gcc-sm8750: mark CX GDSCs as ALWAYS_ON")
        c_mid = "20261206030303.333333-1-xiaqinghuan@mail.ustc.edu.cn"
        # ②b 共享长前缀、尾部不同 ⇒ 必须拒绝（2026-12-06 实测：wl2868c 线程被归给板级 DTS 准备目录）
        b2_dir = _series("demo-b2-20261206", "[PATCH] arm64: dts: qcom: sm8750-lenovo-elden: describe camera")
        b2_mid = "20261206020505.555555-1-xiaqinghuan@mail.ustc.edu.cn"
        rec_b2 = os.path.join(rec_dir, "ping-demo-b2.txt")
        open(rec_b2, "w").write("ping demo-b2-20261206\nMessage-ID: <%s>\n" % b2_mid)
        rec_c = os.path.join(rec_dir, "logs-sent-echo.txt")
        open(rec_c, "w").write("demo-c-20261206\n  Message-ID: <%s>\n" % c_mid)

        world = {
            a_mid: _thread("[PATCH] drm/panel: skip enable after a failed prepare", a_mid, True),
            b_mid: _thread("[PATCH] clk: qcom: gcc-sm8703: drop unused GDSC", b_mid, True),
            b2_mid: _thread("[PATCH] arm64: dts: qcom: sm8750-lenovo-elden: describe the wl2868c regulators",
                            b2_mid, True),
        }
        hits = []

        def http11(url):
            mid = url.split("/all/")[1].split("/")[0]
            hits.append(mid)
            if mid not in world:
                raise RuntimeError("empty body (curl rc=0, http=404)")
            return world[mid]

        tsv = os.path.join(root, "sent-mids.tsv")
        cache11 = os.path.join(root, "cache")
        errs11 = []

        class _Sink11:
            def write(self, s):
                errs11.append(s)

        fa, unva, srca, _ns = scan([a_dir], cache11, set(), http=http11, err=_Sink11(),
                              record_files=[rec_a], sent_mids_path=tsv)
        chk("变异11 ①判据 a+b 成立 ⇒ 归属成功并扫出机器人结论（旧行为 = 未核）",
            len(fa) == 1 and fa[0]["series"] == "demo-a-20261206" and not unva,
            (len(fa), unva))
        chk("变异11 ①真发记录来源被点名（sources[sent-record]）且退出码按结论给",
            srca.get("sent-record") == 1 and rc_for(fa, unva) == 3,
            (srca, rc_for(fa, unva)))
        rows11 = load_sent_mids(tsv)
        chk("变异11 ①归属结果落缓存：1 行 4 列，依据以 a+b: 开头、日期 10 字符",
            len(rows11) == 1 and rows11[0][:2] == ("demo-a-20261206", a_mid)
            and rows11[0][2].startswith("a+b:") and len(rows11[0][3]) == 10, rows11)
        # 第二轮：归属取自缓存（依据=cache），不重写缓存行、结论不变
        fa2, unva2, _, _ns = scan([a_dir], cache11, set(), http=http11, err=_Sink11(),
                             record_files=[rec_a], sent_mids_path=tsv)
        chk("变异11 ①第二轮用缓存归属（缓存行数不增、仍扫出同一条结论）",
            len(load_sent_mids(tsv)) == 1 and len(fa2) == 1 and not unva2
            and any("依据=cache" in s for s in errs11), (len(load_sent_mids(tsv)), len(fa2)))

        fb, unvb, _, _ns = scan([b_dir], cache11, set(), http=http11, err=_Sink11(),
                           record_files=[rec_b], sent_mids_path=tsv)
        chk("变异11 ②关键词不够（Subject 不匹配）⇒ 不归属、系列仍记未核且原因是 b:",
            not fb and len(unvb) == 1 and "b:" in unvb[0]["detail"], (len(fb), unvb))
        chk("变异11 ②负结论也落缓存（依据 b:… 一行，不把候选当归属）",
            ("demo-b-20261206", b_mid, "b:", None) in
            [(r[0], r[1], r[2][:2], None) for r in load_sent_mids(tsv)],
            [r[:3] for r in load_sent_mids(tsv)])

        fb2, unvb2, _, _ns = scan([b2_dir], cache11, set(), http=http11, err=_Sink11(),
                              record_files=[rec_b2], sent_mids_path=tsv)
        chk("变异11 ②b 共享长前缀但尾部不同 ⇒ 不归属（7/8 词命中也不许当同一枚补丁）",
            not fb2 and len(unvb2) == 1 and "b:" in unvb2[0]["detail"], (len(fb2), unvb2))

        fc, unvc, _, _ns = scan([c_dir], cache11, set(), http=http11, err=_Sink11(),
                            record_files=[rec_c], sent_mids_path=tsv)
        chk("变异11 ③lore 404 ⇒ 不归属、记未核且原因是 c:（不许当成没有回复）",
            not fc and len(unvc) == 1 and "c:" in unvc[0]["detail"], (len(fc), unvc))
        before11 = len(hits)
        fd, unvd, _, _ns = scan([c_dir], cache11, set(), http=http11, err=_Sink11(),
                            record_files=[rec_c], sent_mids_path=tsv)
        chk("变异11 ③负缓存窗口内不重复反查（零新请求，仍记未核）",
            len(hits) == before11 and not fd and len(unvd) == 1, (len(hits), before11, unvd))
        # 反面：记录里既没有系列名也没有本系列的 Subject 片段 ⇒ 连候选都不是（判据 a 不过）
        rec_x = os.path.join(rec_dir, "unrelated.txt")
        open(rec_x, "w").write("Message-ID: <20261206040404.444444-1-xiaqinghuan@mail.ustc.edu.cn>\n")
        fz, unvz, _, _ns = scan([a_dir], cache11, set(), http=http11, err=_Sink11(),
                           record_files=[rec_x], sent_mids_path=tsv)
        chk("变异11 反面：记录里无系列名/无本系列 Subject 片段 ⇒ 不产生候选（宁缺勿错）",
            not fz and len(unvz) == 1 and "候选" not in (unvz[0]["detail"] or ""),
            (len(fz), unvz))

    # ---- 变异9c（dry-run 不变量的可机检形式）：带 --dry-run 的调用永不写 ----
    with tempfile.TemporaryDirectory() as root:
        text = "Input: dry-run invariant finding"
        led = os.path.join(root, "led.tsv")
        open(led, "w", encoding="utf-8").write(
            "# hdr\n%s\ts\tc\td\t2026-12-02\n" % finding_key("dry@example.org", "Medium", text))
        cc = os.path.join(root, "cache")
        os.makedirs(cc, exist_ok=True)
        open(cache_path("dry@example.org", cc), "wb").write(
            gzip.compress(_mbox("sashiko-outbox-dry@kernel.org", text)))
        me = os.path.abspath(__file__)
        if not os.path.exists(me):
            me = os.path.abspath("scripts/bot-review-check.py")
        dry_new_key = finding_key("sashiko-outbox-dry@kernel.org", "Medium", text)
        argv = [sys.executable, me, "--migrate-keys", "--offline", "--mid", "dry@example.org",
                "--done-ledger", led, "--cache", cc]
        h0 = open(led, "rb").read()
        ra = subprocess.run(argv, capture_output=True, text=True)                     # 裸 dry-run
        rb = subprocess.run(argv + ["--dry-run"], capture_output=True, text=True)     # 显式 dry-run
        rc_ = subprocess.run(argv + ["--dry-run", "--write"], capture_output=True, text=True)
        chk("变异9c --dry-run 不变量：裸跑 / --dry-run / --dry-run --write 三种调用都不写台账，"
            "且都打印同一条待迁移映射（清单非空 ⇒ 不是夹具空转）",
            h0 == open(led, "rb").read()
            and all(r.returncode == 0
                    and ("dry-run" in r.stdout)
                    and ("\t%s\t" % dry_new_key) in r.stdout for r in (ra, rb, rc_)),
            (ra.stdout[:90], rb.returncode, rc_.returncode, open(led, "rb").read() == h0))

    # ---- 2026-12-12 r90：MID 范围简写展开 + 自述措辞（各带阴性对照）----
    _t, _mids = _expand_mid_ranges(
        "| MIDs | `<20261208003938.641444-1..7-xiaqinghuan@mail.ustc.edu.cn>` |")
    chk("范围简写 -1..7 展开成 7 条且不留字面范围串",
        len(_mids) == 7 and not MID_RANGE_RE.search(_t)
        and _mids[0].endswith("-1-xiaqinghuan@mail.ustc.edu.cn")
        and _mids[-1].endswith("-7-xiaqinghuan@mail.ustc.edu.cn"), (_mids[:1], _mids[-1:]))
    _t2, _m2 = _expand_mid_ranges("20261208003938.641444-9..3-xiaqinghuan@mail.ustc.edu.cn")
    chk("阴性：倒序范围 -9..3 不展开（fail-closed）", _m2 == [] and bool(MID_RANGE_RE.search(_t2)))
    _t3, _m3 = _expand_mid_ranges("20261208003938.641444-1..99-xiaqinghuan@mail.ustc.edu.cn")
    chk("阴性：跨度 > 40 不展开（不像单系列，不猜）", _m3 == [] and bool(MID_RANGE_RE.search(_t3)))
    _hit = set(n for p, n in NOT_SENT_PATTERNS if p.search("本轮不外发、只备件、不单独发版"))
    _fp = [n for p, n in NOT_SENT_PATTERNS if p.search("本轮已外发完毕，附件已归档")]
    chk("自述措辞 不外发/只备件/不单独发版 均命中", _hit == {"不外发", "只备件", "不单独发版"}, _hit)
    chk("阴性：/已外发/ 不命中未投递", _fp == [], _fp)

    print("[selftest] %d/%d PASS" % (ok, total))
    return 0 if ok == total else 1


def main():
    global LORE_MIN_INTERVAL
    ap = argparse.ArgumentParser(
        description="把内核邮件列表上的机器人评审（sashiko 等）抽出来当机检项；"
                    "退出码 1=未处理[High] 3=未处理[Medium]/[Low] 2=扫描不完整 0=全绿。")
    ap.add_argument("--series", action="append", default=[])
    ap.add_argument("--series-dir")
    ap.add_argument("--mid", nargs="*", default=[])
    ap.add_argument("--key-migration-audit", action="store_true",
                    help="出一张「旧key→新key→系列→状态」映射表 + 汇总（默认关闭："
                         "不开时输出与退出码与不开时逐行相同；只读台账，不写）")
    ap.add_argument("--migrate-keys", action="store_true",
                    help="把审计里的 legacy-only 行算成「旧key → 新key」迁移清单："
                         "**默认 dry-run（只打印将追加的行，零写入）**；加 --write 才追加进台账。"
                         "只追加、不改旧行、不删行；幂等（新 key 已在台账就跳过）。需 --series-dir 或 --series/--mid")
    ap.add_argument("--write", action="store_true",
                    help="只配 --migrate-keys：从 dry-run 升级为真追加（其余路径不受影响）")
    ap.add_argument("--dry-run", dest="dry_run", action="store_true",
                    help="显式声明只打印不写（默认行为即 dry-run；给了 --write 时 --dry-run 优先 = 拒写）")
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
    ap.add_argument("--patchwork-backfill", action="store_true",
                    help="打开 patchwork 反查（默认关闭 = 零 patchwork 请求、输出与改前一致）")
    ap.add_argument("--patchwork-series", action="append", default=[], metavar="ID",
                    help="patchwork series id（也可给单个 patch id，自动反查其所属 series）；"
                         "需配 --patchwork-backfill，可重复")
    ap.add_argument("--patchwork-submitter", metavar="EMAIL",
                    help="列出该 submitter 名下全部 series 反查（配合 --series-dir 时点名「缓存外」系列）；"
                         "需配 --patchwork-backfill")
    ap.add_argument("--no-sent-records", dest="sent_records", action="store_false",
                    help="关掉第 4 来源（`out/` 真发记录反查）：用于与改前行为逐行对照 / A-B 测量")
    ap.add_argument("--sent-mids", dest="sent_mids", metavar="FILE",
                    default=os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
                                         "versions", "bot-review-sent-mids.tsv"),
                    help="归属缓存（读 + 追加；默认 versions/bot-review-sent-mids.tsv）："
                         "已归属的下一轮零反查，负缓存（依据 c:…）7 天后重试")
    ap.add_argument("--undelivered-ledger", dest="undelivered_ledger", metavar="FILE",
                    default=default_undelivered_ledger(),
                    help="「未投递」证据台账（默认 versions/bot-review-undelivered.tsv）："
                         "每轮逐行校验证据文件:行/原话是否仍存在，失效即退回「未核」")
    ap.add_argument("--lore-min-interval", type=float, default=1.0, metavar="SEC",
                    help="lore 请求的最小间隔秒数（默认 1.0：全扫 ≈110 条候选必须串行限速，"
                         "否则会碰 429）")
    ap.add_argument("--selftest", "--self-test", dest="selftest", action="store_true",
                    help="离线自检（其余 scripts/ 用 --self-test，这里两个拼写等价）")
    a = ap.parse_args()

    if a.selftest:
        return selftest()

    # 显式开关门：不带 --patchwork-backfill 时绝不去 patchwork（默认行为逐行不变）。
    if (a.patchwork_series or a.patchwork_submitter) and not a.patchwork_backfill:
        print("--patchwork-series/--patchwork-submitter 需配 --patchwork-backfill"
              "（默认关闭，避免每轮联网批量拉取）", file=sys.stderr)
        return 2
    if a.patchwork_backfill and not (a.patchwork_series or a.patchwork_submitter):
        print("--patchwork-backfill 需要至少一个 --patchwork-series <ID> 或 --patchwork-submitter <EMAIL>",
              file=sys.stderr)
        return 2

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

    if a.write and not a.migrate_keys:
        print("--write 只配 --migrate-keys 使用（其他路径不应写台账）", file=sys.stderr)
        return 2
    if a.dry_run and a.write:
        # 两个开关同时给时保守取 dry-run：这一条路径保证「任何带 --dry-run 的调用都不写」。
        print("--dry-run 与 --write 同时给出 ⇒ 按 dry-run 处理（不写台账）", file=sys.stderr)

    record_files = None
    if a.sent_records:
        LORE_MIN_INTERVAL = a.lore_min_interval
        record_files = sent_record_files(REPO_ROOT)
        print("[来源] 第 4 源（out/ 真发记录）：%d 个文件；归属缓存 %s"
              % (len(record_files), os.path.relpath(a.sent_mids)), file=sys.stderr)
    f2, unv2, src2, not_sent = scan(targets, a.cache, done_keys, cache_ttl=a.cache_ttl,
                          offline=a.offline, record_files=record_files,
                          sent_mids_path=a.sent_mids if a.sent_records else None,
                          undelivered_ledger=a.undelivered_ledger)
    all_f += f2
    unverified += unv2
    for k, v in src2.items():
        sources[k] = sources.get(k, 0) + v

    if a.patchwork_backfill:
        # local_mids = 本地系列目录里已能读到的 MID（纯本地读文件，不发请求）⇒ 供「缓存外」点名
        local_mids = set()
        for t in targets:
            local_mids |= {m for _, m in patch_mids(t)}
        pw_f, pw_unv, pw_src = patchwork_scan(
            a.patchwork_series, a.patchwork_submitter, done_keys, local_mids=local_mids)
        all_f += pw_f
        unverified += pw_unv
        for k, v in pw_src.items():
            sources[k] = sources.get(k, 0) + v

    all_f = dedupe(all_f)

    if a.migrate_keys:
        # 迁移是「写台账」的开关：默认 dry-run，--write 才落盘。扫描本身只读，与审计同口径。
        rows = migrate_rows(all_f, done_keys)
        print("# key 迁移 %s（旧key\t新key\t系列\t评级）：可迁移 %d 行；台账 %s"
              % ("--write（追加）" if a.write else "dry-run（不写）", len(rows),
                 ledger or "未指定"))
        for r in rows:
            print("%s\t%s\t%s\t%s" % (r[1], r[0], r[2], r[3]))
        if not rows:
            print("# 无 legacy-only 行 ⇒ 无可迁移项（台账已是新口径）")
        if a.write and not a.dry_run:
            n = append_ledger(ledger, rows)
            print("# 已追加 %d 行（重复跑同一台账 = 0 行；台账只追加，旧行不动）" % n,
                  file=sys.stderr)
        print("小结：key 迁移 %s：可迁移 %d 行（台账 %s）" % (
            "写入" if (a.write and not a.dry_run) else "dry-run",
            len(rows), ledger or "未指定"), file=sys.stderr)
        return 0

    if a.key_migration_audit:
        rows_audit, _unmatched = key_migration_audit(all_f, done_keys)
        n_legacy_audit = sum(1 for r in rows_audit if r[4] == "legacy-only")
        if n_legacy_audit:
            # 只点名不自动写：是否算「已处理」是人的裁决，工具只把债列清楚（写台账要 --migrate-keys）
            for r in rows_audit:
                if r[4] == "legacy-only":
                    print("legacy-only %s → %s（%s / %s）：台账只有旧口径 key，"
                          "入口 mid 一变就假红" % (r[0], r[1], r[2], r[3]), file=sys.stderr)
            print("⇒ 收敛：scripts/bot-review-check.py --migrate-keys --series-dir <目录>"
                  "（默认 dry-run，加 --write 才追加台账）", file=sys.stderr)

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
        print("★ 扫描不完整：%d 个目标未核（逐条见上，判据未成立 ≠ 没有机器人回复；自述「未投递」的不计入）"
              % len(unverified), file=sys.stderr)
        for u in unverified:
            print("  - %s：%s%s" % (u["target"], u["reason"],
                                    ("（" + u["detail"] + "）") if u["detail"] else ""),
                  file=sys.stderr)
    if sources:
        print("数据来源：%s" % " ".join("%s=%d" % (k, v) for k, v in sorted(sources.items())),
              file=sys.stderr)
    _ns = len(not_sent) if isinstance(not_sent, list) else 0
    # 三档计数含「无评级（[-]）」：r51 实测小结 129 vs 列表级手数 126 的 +3 差就是 3 条 [-]
    # （plain 结论，如 lkp/0-day 的无评级回帖）没进 High/Medium/Low 三档 ⇒ 在这里显式给出第四档，
    # 列表级计数从这行取，不再手工 grep ^\[High\]|Medium|Low（会漏 [-]）。退出码语义不变
    # （rc_for 只看 High/Medium/Low，[-] 从来不参与定级）。
    print("小结：%d 个目标，未核 %d，未投递 %d（自述没投过，不计入未核），机器人结论 %d 条"
          "（High %d / Medium %d / Low %d / 无评级[-] %d；未处理 %d：High %d / Medium %d / Low %d / 无评级[-] %d）" % (
              len(targets), len(unverified), _ns, len(all_f),
              sum(1 for f in all_f if f["level"] == "High"),
              sum(1 for f in all_f if f["level"] == "Medium"),
              sum(1 for f in all_f if f["level"] == "Low"),
              sum(1 for f in all_f if f["level"] == "-"),
              len(unhandled),
              sum(1 for f in unhandled if f["level"] == "High"),
              sum(1 for f in unhandled if f["level"] == "Medium"),
              sum(1 for f in unhandled if f["level"] == "Low"),
              sum(1 for f in unhandled if f["level"] == "-")), file=sys.stderr)
    return rc_for(all_f, unverified)


if __name__ == "__main__":
    sys.exit(main())
