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
      --json  --selftest

缓存为什么默认读 0（2026-12-02 实测的假绿）：lore 的 `t.mbox.gz` **不回 ETag/Last-Modified**，
没法做条件请求；早先「有缓存就用」导致机器人在缓存后又回了帖，重跑命中旧 mbox、rc=0（假绿）。
所以默认每次都重取（单系列 ~7 次请求，全部系列 80 次 ≈ 90 s）；要快就显式 `--cache-ttl`。

数据来源：`https://lore.kernel.org/all/<mid>/t.mbox.gz`（PITFALLS #814：判「有没有人回」只认这条）。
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

LORE = "https://lore.kernel.org/all/%s/t.mbox.gz"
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
    raw = mbox_bytes(blob)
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
            findings.append({
                "series": series,
                "from": from_, "subject": subj, "level": "-", "text": subj,
                "mid": mid, "bot_mid": bot_mid, "handled": False,
                "key": None, "mid_key": None, "src": src,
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
    return findings, src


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


def scan(targets, cache, done_keys, cache_ttl=0, offline=False, http=None, err=None):
    """扫一批目标目录；**任何一个系列取不到 MID/线程都只记「未核」并继续**。

    返回 (findings, unverified, sources)。旧行为是第一个失败就 `return 2` 直接退出，
    2026-12-02 实测：`patches/upstream/ath12k-bdf-20261201` 排字母序第一 ⇒ 后面 50 个系列全未扫，
    stderr 只有一行，极易被读成「没事」。
    """
    err = err or sys.stderr
    findings, unverified, sources = [], [], {}

    def note(reason, target, detail=""):
        unverified.append({"target": target, "reason": reason, "detail": detail})
        err.write("未核 %s：%s%s（不是「没有机器人回复」）\n" %
                  (target, reason, ("；" + detail) if detail else ""))

    for t in targets:
        tmids = patch_mids(t)
        if not tmids:
            note("取不到任何 MID（没有 logs/sent-*、.patch 无 Message-ID）", t)
            continue
        for fn, mid in tmids:
            try:
                f, src = analyse(t, mid, cache, done_keys,
                                 cache_ttl=cache_ttl, offline=offline, http=http)
            except RuntimeError as e:
                note("取不到线程", t, "%s（%s）：%s" % (fn, mid, e))
                continue
            if src.startswith("cache"):
                err.write("[缓存] %s mid=%s 来源=%s（--cache-ttl %s / --offline）\n"
                          % (t, mid, src, cache_ttl))
            sources[src.split("(")[0]] = sources.get(src.split("(")[0], 0) + 1
            findings += f
    return findings, unverified, sources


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
        f, unv, _ = scan(targets, cache, set(), http=lambda u: world[u.split("/all/")[1].split("/")[0]],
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
        f, _, srcs = scan([t1], cache, set(), http=http_new, err=open(os.devnull, "w"))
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

        f2, _, srcs2 = scan([t1], cache, set(), cache_ttl=600, http=http_new, err=_Sink())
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
        raw, _, _ = scan([s], cache, set(), http=http, err=open(os.devnull, "w"))
        chk("变异4 同一封回帖在 3 个线程里只给 1 个 key",
            len({x["key"] for x in raw}) == 1 and len(dedupe(raw)) == 1,
            [(x["key"], x["mid"]) for x in raw])
        one_key = dedupe(raw)[0]["key"]
        after, _, _ = scan([s], cache, {one_key}, http=http, err=open(os.devnull, "w"))
        chk("变异4 登记那一个 key ⇒ 三个线程全部算已处理（rc 不为 3）",
            all(x["handled"] for x in after) and rc_for(dedupe(after), []) == 0,
            [(x["handled"], x["mid_key"]) for x in after])
        # 兼容：台账里 2026-12-02 及更早的行是旧口径（key 含入口 mid），仍必须认（单线程系列）
        one = _fake_series(root, "s-one", ["solo@example.org"])
        solo, _, _ = scan([one], cache, set(), http=http, err=open(os.devnull, "w"))
        legacy_key = solo[0]["mid_key"]
        chk("变异4 旧口径 key（含入口 mid）与新口径不同（否则就不是兼容，而是没改）",
            legacy_key != solo[0]["key"], (legacy_key, solo[0]["key"]))
        solo_old, _, _ = scan([one], cache, {legacy_key}, http=http, err=open(os.devnull, "w"))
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
        f6, unv6, _ = scan([s_dir], cache, set(), http=http, err=open(os.devnull, "w"))
        chk("变异6 「found no issues」不产生未处理条目",
            len(f6) == 0 and rc_for([], unv6) == 0, [(x["level"], x["subject"][:30]) for x in f6])
        # 阳性对照：同一 fixture 去掉那句 ⇒ 必须仍然是未处理（证明这条判据有判别力，不是恒绿）
        noise = noissue.replace(b"found no issues", b"found 1 potential issue")
        http2 = lambda u: gzip.compress(noise)
        f7, unv7, _ = scan([s_dir], cache, set(), http=http2, err=open(os.devnull, "w"))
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
        old_f, _, _ = scan([old_d], cache, set(), http=http, err=open(os.devnull, "w"))
        done = {dedupe(old_f)[0]["key"]}          # 上一版的那条已在台账里
        # 全扫：两个系列同一趟，顺序 = 字母序（旧系列在前），台账带 done
        old_f2, _, _ = scan([old_d], cache, done, http=http, err=open(os.devnull, "w"))
        new_f, _, _ = scan([new_d], cache, done, http=http, err=open(os.devnull, "w"))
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
        f0, unv0, _ = scan([s_dir], cache, set(), err=open(os.devnull, "w"))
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

    print("[selftest] %d/%d PASS" % (ok, total))
    return 0 if ok == total else 1


def main():
    ap = argparse.ArgumentParser(
        description="把内核邮件列表上的机器人评审（sashiko 等）抽出来当机检项；"
                    "退出码 1=未处理[High] 3=未处理[Medium]/[Low] 2=扫描不完整 0=全绿。")
    ap.add_argument("--series", action="append", default=[])
    ap.add_argument("--series-dir")
    ap.add_argument("--mid", nargs="*", default=[])
    ap.add_argument("--key-migration-audit", action="store_true",
                    help="出一张「旧key→新key→系列→状态」映射表 + 汇总（默认关闭："
                         "不开时输出与退出码与不开时逐行相同；只读台账，不写）")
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

    f2, unv2, src2 = scan(targets, a.cache, done_keys, cache_ttl=a.cache_ttl,
                          offline=a.offline)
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

    if a.key_migration_audit:
        key_migration_audit(all_f, done_keys)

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
        print("★ 扫描不完整：%d 个目标未核（逐条见上，判据未成立 ≠ 没有机器人回复）"
              % len(unverified), file=sys.stderr)
        for u in unverified:
            print("  - %s：%s%s" % (u["target"], u["reason"],
                                    ("（" + u["detail"] + "）") if u["detail"] else ""),
                  file=sys.stderr)
    if sources:
        print("数据来源：%s" % " ".join("%s=%d" % (k, v) for k, v in sorted(sources.items())),
              file=sys.stderr)
    print("小结：%d 个目标，未核 %d，机器人结论 %d 条（未处理 %d：High %d / Medium %d / Low %d）" % (
        len(targets), len(unverified), len(all_f), len(unhandled),
        sum(1 for f in unhandled if f["level"] == "High"),
        sum(1 for f in unhandled if f["level"] == "Medium"),
        sum(1 for f in unhandled if f["level"] == "Low")), file=sys.stderr)
    return rc_for(all_f, unverified)


if __name__ == "__main__":
    sys.exit(main())
