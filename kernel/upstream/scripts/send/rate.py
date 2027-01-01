#!/usr/bin/env python3
"""rate.py（旧名 send-rate.py 已降为 deprecated wrapper）— 发信频率/节奏闸：每域/列表/系列族每天 ≤1；目标子系统列表 7 天 ≤2；同系列族间隔 ≥2 天；答复只按地址 ≤3/天。

为什么有这个（2026-12-05 事故，维护者当面点名）：
  WCN7861 Bluetooth 系列 **v1 2026-12-05T01:59:45Z** 投出，**v2 2026-12-05T05:00:48Z**（同一 UTC 日、
  相隔 **3 小时 1 分**）又投一遍。Krzysztof Kozlowski 回信：
  “v1 was sent three hours before. I think you just keep ignoring our feedback - you were told
   multiple times you send too many versions the same day.”
  ⇒ 现有门（preflight / send-approval）只看**内容**，**完全不看收件人当天已经收过几次**。
  本脚本补这一面：**同一收件人域一天最多一次投递；同一邮件列表一天最多一次；同一系列族
  （`-v2`/`-v3`/`-sent-日期` 等后缀剥掉后同名）一天最多一次。**

第二段（2026-12-10 立，`Marco Giunta` 口径）：只卡「一天一次」不够——**11-30 投 aw88461 v1、
12-01 投 v3、12-02 投 sm8250-widgets**，每次都跨了 UTC 日，闸门全绿，但同一个人两天内收到 3 个系列。
Marco 原文（aw88461 评审，INBOX 12052 末段）：
  “you sent 3 series in the span of 2 days. Please don't do that. … please give actual humans
   time to look into the code before resubmitting, unless something is seriously broken.”
⇒ 新增两层**节奏**（只对新系列/新版本，答复不受限，见下「类别」）：
  · **窗口**：同一**目标子系统列表**（linux-sound / linux-bluetooth / linux-input …），滚动 7 天内 ≤2 次
    投递（第三次起硬拦）——「两天三系列」直接不可能。全仓广播列表（lkml / devicetree / arm-msm /
    dri-devel / arm-kernel）**不计**：实测历史 44 个 series 事件里 36 个都 Cc 这几张，按它们算等于
    把上游线全卡死；维护者感知的「你发太快」落在目标列表上。
  · **间隔**：同一系列族两版之间 ≥2 天（48 h）——给人类时间；真有急修走 `--override-reason`（审计）。

类别（台账行与待发件都按 series 名判定，台账不加列、无需迁移）
  · `series` = 新系列 / 新版本（`<名>-v2`、`<名>-20261205` …）：受全部三层（日 / 窗口 / 间隔）。
  · `reply`  = 回信与散件（`mail-*` / `reply-*` / `ping-*` / `*-reply`）：**不受上两段限制**——
    逐条回应是维护者要的行为，卡它就等于逼人拖着不回；只按**具体地址**限 ≤3 封/天（`--reply-cap`）。

口径（三件，缺一不可）
  1. 个人地址 → 键 = **域**（`holtmann.org` / `kernel.org` / `gmail.com` …）：
     一个人一天只该收到我们一个版本，谁在他的域里都一样（Cc 里的 Rob/Krzysztof 全 @kernel.org 合算一次）。
  2. 邮件列表 → 键 = **列表地址**（`linux-bluetooth@vger.kernel.org` 与 `devicetree@vger.kernel.org` 分开算）：
     列表是不同受众；但同一列表一天也只发一次。
  3. 系列族 → 键 = `family:<名>`：`wcn7861-bt` / `wcn7861-bt-v2` / `wcn7861-bt-v3` 同族，
     一天只许一版（这条直接对住维护者的原话）。
  上限默认 **1 次/天**（`--cap N` 可调；UTC 日界，与本仓「日期一律 UTC」一致）。

真源 = `versions/send-log.tsv`（**从发送日志生成**，不靠人记）
  · `--backfill`：扫 `patches/upstream/*/logs/sent-*.txt` 与 `out/mail-*/logs/sent-*.txt`，
    从每份日志抓 `RCPT TO:` / `Date:` / `Message-ID:`，**一次投递 = 一行事件**（一个系列多枚补丁仍算 1 次）。
    默认 dry-run，`--write` 才落盘；按 `(series, msgid 集合)` 幂等，重复跑不重复记。
  · `--record --from-log <文件>`：单次补记（真发立刻记，SEND 模板收尾会调它）。
  · 手工行（`--record --series X --to a,b --cc c --when ISO`）用于没有日志的答复/评论。

用法
  scripts/send/rate.py --check --from-send-sh patches/upstream/<系列>/SEND.sh [--date YYYY-MM-DD]
  scripts/send/rate.py --check --to "a@x.org,b@kernel.org" --cc "c@vger.kernel.org" [--series 名]
  scripts/send/rate.py --backfill [--write]
  scripts/send/rate.py --record --from-log patches/upstream/<系列>/logs/sent-<UTC>.txt
  scripts/send/rate.py --stats [--days 7]        # 近 N 天每键投递数（人看/审计）
  scripts/send/rate.py --self-test               # 离线自检（含 NEG：被拦必须拦）
  scripts/send/rate.py --check --no-pace …       # 只跑「一天一次」那层（A/B 或诊断用，正常别关）
  scripts/send/rate.py --pace-cap N --pace-window-days D --family-gap-days G --reply-cap R

退出码：0 = 当天该键组合无超额（可发）；1 = 有键超额（**拒发**）；2 = 用法/环境错。
边界：本闸只判频率，**不判内容/收件人是否合理**（那是 preflight G1–G7 与 approval 的事）。
"""
import argparse
import hashlib
import importlib.util
import os
import re
import sys
import tempfile
from datetime import datetime, timedelta, timezone
from email.utils import parsedate_to_datetime
from pathlib import Path

_HERE = Path(__file__).resolve()
REPO_DEFAULT = _HERE.parents[4]   # kernel/upstream/scripts/send/rate.py ⇒ 仓库根
LEDGER = Path("kernel/upstream/versions/send-log.tsv")
LEDGER_HEADER = (
    "# 发信频率台账 —— scripts/send/rate.py 的唯一真源（从发送日志回填，不手改）。\n"
    "# 列（TAB）：utc  series  keys  addresses  n_msg  msgid_first  source\n"
    "# keys = 本次投递命中的频率键（域 / 列表地址 / family:<名>，逗号分隔），同一次投递的多枚补丁算 1 条事件。\n"
)

# 邮件列表域：这些域下**按列表地址**计（列表 ≠ 个人）
LIST_DOMAINS = {
    "vger.kernel.org",
    "lists.linux.dev",
    "lists.infradead.org",
    "lists.freedesktop.org",
    "lists.osuosl.org",
    "lists.denx.de",
    "lists.openwrt.org",
    "lists.01.org",
    "lists.sourceforge.net",
    "lore.kernel.org",  # 只作防御：从未见真实收件人用，误配就按列表算
}
# `kernel.org` 域下既有**个人**（robh@ / krzk+dt@ / konradybcio@）也有**列表**（linux-firmware@kernel.org 等）。
# 2026-12-09（r67）实测缺陷：列表地址被当成个人 ⇒ 派生域键 `kernel.org`，于是「给 linux-firmware 投一封」
# 就把当天所有 kernel.org 个人联系全封掉（回 Loic 那封就是这么被误拦的）。列表地址一律只按地址计。
KERNEL_ORG_LISTS = {
    "linux-firmware", "linux-kernel", "linux-arm-msm", "linux-usb", "linux-input",
    "linux-pm", "linux-media", "linux-bluetooth", "linux-wireless", "linux-fsdevel",
    "linux-arm-kernel", "linux-clk", "linux-gpio", "linux-iio", "linux-sound",
    "devicetree", "dri-devel", "freedreno", "netdev", "bpf", "kexec", "stable",
    "patches", "alsa-devel", "soc", "rust-for-linux", "lkml", "workflows",
}
ADDR_RE = re.compile(r"[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}")
RCPT_RE = re.compile(r"^RCPT TO:<([^>]+)>", re.M)
MSGID_RE = re.compile(r"^Message-ID:\s*(<[^>]+>)", re.M)
DATE_RE = re.compile(r"^Date:\s*(.+)$", re.M)
RESULT250_RE = re.compile(r"^Result: 250(?:\s|$)", re.M)
VOLATILE = re.compile(r"-(v\d+|sent|r\d+|prep)(-[\w.]+)?$")
# 散件（`out/mail-<日期>/` 里的回信/ping）不参与「系列族」维度：一天里给不同人回不同信是正常的，
# 那种情况只靠「收件人域 / 列表」两维卡频率。
ADHOC_PREFIXES = ("mail-", "ping-", "reply-")
# 人工改道记录（append-only）。硬门必须留一个**显式、可审计、带理由**的口子：
# 否则「用户裁决要发」时只能手工绕过，事后查不到是谁为什么放的行。
OVERRIDES = Path("kernel/upstream/versions/send-log-overrides.tsv")
OVERRIDE_MIN_REASON = 12

# 节奏层缺省（口径见文件头「第二段」）。数字来源 = Marco Giunta 2026-12-09 原话 + 本仓
# 2026-11-30/12-01/12-02 那次真实投递序列（三天三系列，旧闸全绿）：
PACE_WINDOW_DAYS_DEFAULT = 7
PACE_CAP_DEFAULT = 2
FAMILY_GAP_DAYS_DEFAULT = 2
REPLY_CAP_DEFAULT = 3

# 广播型列表：几乎每封都会 Cc，按它们算频率 = 整个上游线被卡死（2026-12-10 实测：历史 44 个 series
# 事件里 36 个都会踩上 devicetree/arm-msm/dri-devel/lkml 的计数）。维护者感知的「你发太快」发生在
# **目标子系统列表**（linux-sound / linux-bluetooth / linux-input …），不在这几张全仓广播上。
BROADCAST_LISTS = {
    "linux-kernel@vger.kernel.org",
    "devicetree@vger.kernel.org",
    "linux-arm-msm@vger.kernel.org",
    "dri-devel@lists.freedesktop.org",
    "linux-arm-kernel@lists.infradead.org",
}


# ---------------------------------------------------------------- 键推导
def load_recipient_parser():
    """复用 mail-rcpt-check.py 的 SEND.sh 解析器（单一真源；失败退内置正则）。"""
    p = _HERE.parents[1] / "mail-rcpt-check.py"
    if not p.exists():
        p = Path.home() / "y700-elden" / "kernel" / "upstream" / "scripts" / "mail-rcpt-check.py"
    try:
        spec = importlib.util.spec_from_file_location("mail_rcpt_check", p)
        mod = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(mod)
        return mod.parse_recipients
    except Exception:
        def fallback(text):
            out, seen = [], set()
            for m in ADDR_RE.findall(text):
                k = m.lower()
                if k not in seen:
                    seen.add(k)
                    out.append(m)
            return out
        return fallback


parse_recipients = load_recipient_parser()


def is_list_addr(addr):
    """该地址是邮件列表吗（列表只按地址计键，**不**派生个人域键）。"""
    a = addr.strip().lower()
    local, _, dom = a.rpartition("@")
    if dom in LIST_DOMAINS:
        return True
    if dom == "kernel.org":
        return local in KERNEL_ORG_LISTS or local.startswith("linux-")
    return False


def event_kind(series):
    """台账行/待发件的类别：`reply`（回信/散件）或 `series`（新系列/新版本）。

    只看 series 名，不需要台账新列 —— 存量 66 行一律按同一规则现判，回填/历史口径不变。
    """
    s = (series or "").strip().lower()
    if not s:
        return "series"
    if s.startswith(ADHOC_PREFIXES) or s.endswith("-reply") or "-reply-" in s:
        return "reply"
    return "series"


def parse_utc(stamp):
    return datetime.strptime(stamp, "%Y-%m-%dT%H:%M:%SZ").replace(tzinfo=timezone.utc)


def keys_for(addrs, series=None):
    """地址集合 → 频率键集合（列表按地址、个人按域、另加 series family）。"""
    keys = set()
    for a in addrs:
        a = a.strip().lower()
        if not a:
            continue
        keys.add(a if is_list_addr(a) else a.rsplit("@", 1)[-1])
    if series and not series.lower().startswith(ADHOC_PREFIXES):
        keys.add("family:" + series_family(series))
    return keys


def series_family(series):
    """`wcn7861-bt-v3` / `wcn7861-bt-20261205` / `drm-panel-failed-state-v6-20261204`
    / `nt36536-ts-20261201-v5-20261202` → 同一族名（反复剥尾部日期与版本后缀）。"""
    s = series
    while True:
        s2 = re.sub(r"-\d{8}$", "", s)
        s2 = VOLATILE.sub("", s2)
        if s2 == s:
            break
        s = s2
    return s


def family_of_dated_dir(series):
    return series_family(series)


# ---------------------------------------------------------------- 台账 IO
def ledger_path(args):
    return Path(args.ledger) if args.ledger else (Path(args.repo) / LEDGER)


def read_ledger(path):
    rows = []
    if not path.exists():
        return rows
    for line in path.read_text(encoding="utf-8").splitlines():
        if not line.strip() or line.lstrip().startswith("#"):
            continue
        f = line.split("\t")
        if len(f) < 7:
            continue
        rows.append({
            "utc": f[0], "series": f[1], "keys": [k for k in f[2].split(",") if k],
            "addresses": [a for a in f[3].split(",") if a], "n_msg": f[4],
            "msgid_first": f[5], "source": f[6],
        })
    return rows


def fmt_row(r):
    return "\t".join([r["utc"], r["series"], ",".join(r["keys"]), ",".join(r["addresses"]),
                      r["n_msg"], r["msgid_first"], r["source"]])


def write_ledger(path, rows):
    rows = sorted(rows, key=lambda r: (r["utc"], r["series"]))
    out = [LEDGER_HEADER.rstrip("\n")] + [fmt_row(r) for r in rows]
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_suffix(".tsv.tmp")
    tmp.write_text("\n".join(out) + "\n", encoding="utf-8")
    tmp.replace(path)


def event_id(series, msgids):
    h = hashlib.sha256(("\n".join(sorted(msgids)) + "|" + series).encode()).hexdigest()[:16]
    return h


# ---------------------------------------------------------------- 从发送日志抽事件
def events_from_log(logfile, series_hint=None):
    """一份 `git send-email` 原文 → 一个事件 dict（多枚补丁仍只算 1 次投递）。"""
    text = Path(logfile).read_text(encoding="utf-8", errors="replace")
    rcpts = [m.group(1).strip() for m in RCPT_RE.finditer(text)]
    msgids = MSGID_RE.findall(text)
    n_msg = len(RESULT250_RE.findall(text))
    if not rcpts or n_msg == 0:
        return None
    when = None
    m = DATE_RE.search(text)
    if m:
        try:
            when = parsedate_to_datetime(m.group(1)).astimezone(timezone.utc)
        except Exception:
            when = None
    if when is None:  # 退文件名里的 UTC 戳：sent-20261205T050048Z.txt
        m2 = re.search(r"(\d{8})T(\d{6})Z", Path(logfile).name)
        if not m2:
            return None
        when = datetime.strptime(m2.group(1) + m2.group(2), "%Y%m%d%H%M%S").replace(tzinfo=timezone.utc)
    series = series_hint or infer_series(logfile)
    addrs = sorted({a.lower() for a in rcpts})
    return {
        "utc": when.strftime("%Y-%m-%dT%H:%M:%SZ"),
        "series": series,
        "keys": sorted(keys_for(addrs, series)),
        "addresses": addrs,
        "n_msg": str(n_msg),
        "msgid_first": msgids[0] if msgids else "-",
        "source": str(Path(logfile)),
        # 账表只存首个 Message-ID；事件 ID 也只用首 ID，日志改名/移动后仍能幂等去重。
        "_id": event_id(series, [msgids[0]] if msgids else [Path(logfile).name]),
    }


def infer_series(logfile):
    """日志所属系列：gate 目录的 `<系列>-sent-<UTC>.txt` 取前缀，其余取系列目录名。"""
    p = Path(logfile)
    if p.parent.name == "logs":
        if p.parent.parent.name == "send-gate":
            m = re.match(r"^(.+)-sent-.+\.txt$", p.name)
            if m:
                return m.group(1)
        return p.resolve().parent.parent.name
    # device/out/mail-<日期>/sent-*.txt 是平铺目录（没有 logs/ 子层）：系列名是 mail-* 本身。
    if p.parent.name.startswith("mail-"):
        return p.parent.name
    return p.resolve().parent.parent.name


def discover_logs(repo):
    pats = ["*/drafts/*/logs/sent-*.txt", "*/drafts/*/*/logs/sent-*.txt",
            "kernel/*/drafts/*/logs/sent-*.txt", "kernel/*/drafts/*/*/logs/sent-*.txt",
            "kernel/*/*/drafts/*/logs/sent-*.txt", "kernel/*/*/drafts/*/*/logs/sent-*.txt",
            "*/archive/topics/patches-upstream/*/logs/sent-*.txt",
            "kernel/*/archive/topics/patches-upstream/*/logs/sent-*.txt",
            "device/out/mail-*/logs/sent-*.txt", "device/out/mail-*/sent-*.txt",
            "device/reports/artifacts/send-gate/logs/*-sent-*.txt",
            "kernel/*/reports/artifacts/send-gate/logs/*-sent-*.txt",
            "kernel/*/*/reports/artifacts/send-gate/logs/*-sent-*.txt"]
    seen, out = set(), []
    for p in pats:
        for f in sorted(Path(repo).glob(p)):
            rel = f.relative_to(repo).as_posix()
            if ("/archive/" in rel or rel.startswith("archive/")) \
               and "/archive/topics/patches-upstream/" not in rel:
                continue
            rp = f.resolve()
            try:
                st = f.stat()
                key = (st.st_dev, st.st_ino)
            except OSError:
                key = ("path", str(rp))
            if key in seen:
                continue
            seen.add(key)
            out.append(rp)
    return out


def backfill(repo, write=False):
    path = ledger_path(argparse.Namespace(repo=str(repo), ledger=None))
    rows = read_ledger(path)
    have = {event_id(r["series"], [r["msgid_first"]]) for r in rows}
    have_src = {r["source"] for r in rows}
    added, skipped = [], []
    for log in discover_logs(repo):
        ev = events_from_log(log)
        if ev is None:
            skipped.append((log, "无 RCPT/无 Result:250/无时间戳"))
            continue
        if str(log) in have_src:  # 同一份日志已记过
            continue
        if ev["_id"] in have:
            continue
        added.append(ev)
        have.add(ev["_id"])
        have_src.add(str(log))
    if write and added:
        write_ledger(path, rows + [{k: v for k, v in ev.items() if not k.startswith("_")} for ev in added])
    return added, skipped, path


# ---------------------------------------------------------------- check / stats
def effective_keys(row):
    """台账行的频率键：**由 addresses + series 现算**（keys 列只是缓存）。
    2026-12-09（r67）：分类规则修好后（列表地址不再派生个人域键），存量行的缓存键是旧规则的产物
    ⇒ 一律现算，避免「改了判据但历史行仍按旧键拦人」。addresses 缺失时才退回缓存列。"""
    raw = row.get("addresses") or []
    addrs = raw if isinstance(raw, list) else [a for a in str(raw).split(",")]
    addrs = [a.strip() for a in addrs if str(a).strip()]
    if not addrs:
        ks = row.get("keys") or []
        return set(ks if isinstance(ks, list) else [k for k in str(ks).split(",") if k])
    return keys_for(addrs, row.get("series"))


def check(rows, keys, date, cap):
    """日限层：同一键（人域 / 列表 / 系列族）同一 UTC 日 ≤ `cap` 次。

    只累计 `series` 类事件：`reply` 行按口径「答复不受日限」（见文件头注释与
    `.pi/AGENT-OPS.md` §7 ③）——否则同日先回一封评审，当天就再也发不了系列
    （2026-12-11 实测：两封回信把 aw88461 系列的 7 个键全占满）。
    """
    hit = {}
    for r in rows:
        if r["utc"][:10] != date or event_kind(r["series"]) != "series":
            continue
        for k in effective_keys(r):
            if k in keys:
                hit.setdefault(k, []).append((r["utc"], r["series"], r["msgid_first"]))
    blocked = {k: v for k, v in hit.items() if len(v) >= cap}
    return hit, blocked


def pace_keys(addrs):
    """节奏层的键：只取**目标子系统列表**（列表地址、减去广播列表）。

    为什么不按人域/个人地址：2026-12-10 实录里 DT 三位维护者（robh / conor+dt / krzk+dt）7 天内各收到
    **12** 个 series（不同子系统、每封都 Cc devicetree），按人卡会把整条 DT 上游线押死；
    而 Marco 那次「3 series / 2 days」全落在 `linux-sound@vger.kernel.org` 上 —— 目标列表才是受体。
    个人地址的频率由上一层「1 次/天/域」管。
    """
    return {a.strip().lower() for a in addrs
            if a.strip() and is_list_addr(a) and a.strip().lower() not in BROADCAST_LISTS}


def check_pace(rows, addrs, series, now, window_days, cap, family_gap_days):
    """Marco 口径的两层节奏（只累计 `series` 类事件；答复不占额度也不被拦）。

    · 窗口：同一**目标列表**滚动 `window_days` 天内 ≤ `cap` 次；
    · 间隔：同一**系列族**两版之间 ≥ `family_gap_days` 天。
    返回 (violations, window)：violations = [{"reason", "key", "utc", "series", "n"}]，
    window = {键: [(utc, series), …]}（滚动窗口内已用的次数，供人读）。
    """
    violations, window = [], {}
    cand_lists = pace_keys(addrs)
    cand_family = {k for k in keys_for(addrs, series) if k.startswith("family:")}
    edge = now - timedelta(days=window_days)
    for r in rows:
        if event_kind(r["series"]) != "series":
            continue
        try:
            when = parse_utc(r["utc"])
        except ValueError:
            continue
        if family_gap_days > 0:
            for k in sorted(effective_keys(r) & cand_family):
                if now - when < timedelta(days=family_gap_days):
                    violations.append({"reason": "family-gap", "key": k, "utc": r["utc"],
                                       "series": r["series"], "n": 1})
        if window_days > 0 and when >= edge:
            for k in sorted(pace_keys(r["addresses"]) & cand_lists):
                window.setdefault(k, []).append((r["utc"], r["series"]))
    for k, evs in window.items():
        if cap > 0 and len(evs) >= cap:
            violations.append({"reason": "pace", "key": k, "utc": evs[-1][0],
                               "series": evs[-1][1], "n": len(evs)})
    return violations, window


def check_replies(rows, addrs, date, cap):
    """答复只按**具体地址**计：同一地址同一 UTC 日最多 `cap` 封。

    返回 (当日最大已用数, **达上限的地址集合**)。
    2026-12-11 修：此前返回 bool，调用点算 `blocked_all` 时漏了它 ⇒ 答复 cap 成死代码
    （`reply_blocked` 赋值后从未参与判定，答复超限仍 rc=0）。见 PITFALLS #907。
    """
    want = {a.lower() for a in addrs}
    used = {}
    for r in rows:
        if r["utc"][:10] != date or event_kind(r["series"]) != "reply":
            continue
        for a in want & {x.lower() for x in r["addresses"]}:
            used[a] = used.get(a, 0) + 1
    blocked = {a for a, n in used.items() if cap > 0 and n >= cap}
    return (max(used.values()) if used else 0), blocked


def record_override(repo, date, series, blocked, reason, keys=()):
    """把一次人工改道写进审计文件（append-only）：谁在什么日子、放过了哪些键、理由。"""
    p = Path(repo) / OVERRIDES
    fresh = not p.exists()
    reason = " ".join(str(reason).split())
    with p.open("a", encoding="utf-8") as f:
        if fresh:
            f.write("# 频率门人工改道记录（append-only，审计用）\n")
            f.write("# utc\tdate\tseries\tblocked_keys\tkeys\treason\n")
        f.write("%s\t%s\t%s\t%s\t%s\t%s\n" % (
            datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"), date, series or "-",
            ",".join(sorted(blocked)), ",".join(sorted(keys)), reason))
    return p


def cooldown_warns(rows, keys, now, hours):
    """非阻断建议：同一系列族在 `hours` 小时内发过 ⇒ 即使跨了 UTC 日也提醒「别连着投」。"""
    if hours <= 0:
        return []
    edge = (now - timedelta(hours=hours)).strftime("%Y-%m-%dT%H:%M:%SZ")
    out = []
    for r in rows:
        if r["utc"] < edge:
            continue
        for k in effective_keys(r):
            if k in keys and k.startswith("family:"):
                out.append((k, r["utc"], r["series"]))
    return out


def parse_addrs(to, cc):
    addrs = []
    for blob in (to or "", cc or ""):
        addrs += parse_recipients(blob.replace(",", " "))
    out, seen = [], set()
    for a in addrs:
        k = a.lower()
        if k not in seen:
            seen.add(k)
            out.append(a)
    return out


# ---------------------------------------------------------------- 自检
def selftest():
    fails, passes = 0, 0

    def want(cond, what):
        nonlocal fails, passes
        if cond:
            passes += 1
            print("  PASS  " + what)
        else:
            fails += 1
            print("  FAIL  " + what)

    print("== send-rate self-test ==")
    tmp = Path(tempfile.mkdtemp(prefix="send-rate-st-"))
    repo = tmp / "repo"
    (repo / "versions").mkdir(parents=True)
    (repo / "kernel/audio/drafts/series-a-v2/logs").mkdir(parents=True)
    log = repo / "kernel/audio/drafts/series-a-v2/logs/sent-20261205T050048Z.txt"
    log.write_text(
        "OK. Log says:\nServer: smtp.x\nMAIL FROM:<me@x>\n"
        "RCPT TO:<marcel@holtmann.org>\nRCPT TO:<linux-bt@vger.kernel.org>\n"
        "RCPT TO:<robh@kernel.org>\n"
        "Date: Sat,  5 Dec 2026 13:00:46 +0800\n"
        "Message-ID: <20261205050048.1@x>\nResult: 250\n"
        "Message-ID: <20261205050048.2@x>\nResult: 250\n", encoding="utf-8")
    ev = events_from_log(log, "series-a-v2")
    want(ev is not None, "日志可解析成事件")
    want(ev and ev["utc"] == "2026-12-05T05:00:46Z", "Date 头 → UTC 事件时间（13:00:46 +0800）")
    want(ev and "holtmann.org" in ev["keys"], "个人地址 → 键=域")
    want(ev and "linux-bt@vger.kernel.org" in ev["keys"], "列表 → 键=列表地址")
    want(ev and "family:series-a" in ev["keys"], "series 族键（-v2 被剥掉）")
    want(ev and ev["n_msg"] == "2", "多枚补丁仍算 1 次投递（n_msg=2）")
    want(series_family("drm-panel-failed-state-v6-20261204") == "drm-panel-failed-state",
         "带日期+版本的目录名 → 族名")

    rows = [{k: v for k, v in ev.items() if not k.startswith("_")}]
    hit, blocked = check(rows, keys_for(["marcel@holtmann.org"], "series-a-v3"), "2026-12-05", 1)
    want("holtmann.org" in blocked, "NEG：同日同域第二次 ⇒ 拦")
    want("family:series-a" in blocked, "NEG：同日同族新版本 ⇒ 拦（维护者原话那条）")
    hit2, blocked2 = check(rows, keys_for(["marcel@holtmann.org"]), "2026-12-06", 1)
    want(not blocked2, "次日同域 ⇒ 放行（UTC 日界）")
    hit3, blocked3 = check(rows, keys_for(["someone@example.com"], "other-series"), "2026-12-05", 1)
    want(not blocked3, "不同域不同族 ⇒ 放行")
    hit4, blocked4 = check(rows, keys_for(["devicetree@vger.kernel.org"]), "2026-12-05", 1)
    want(not blocked4, "同域不同列表 ⇒ 放行（列表按地址计）")
    want("kernel.org" in rows[0]["keys"], "Cc 里的 kernel.org 个人地址合并成一个域键")
    now = datetime(2026, 12, 5, 12, 0, tzinfo=timezone.utc)
    want(len(cooldown_warns(rows, keys_for(["a@x.org"], "series-a-v3"), now, 24)) == 1,
         "WARN 冷却：同族 24h 内发过（跨日也提醒）")
    want(len(cooldown_warns(rows, keys_for(["a@x.org"], "series-b"), now, 24)) == 0,
         "NEG：不同族无冷却提醒")

    added, skipped, led = backfill(repo, write=False)
    want(len(added) == 1, "backfill dry-run 找到 1 条未记事件")
    want(not led.exists(), "NEG：dry-run 不落盘")
    backfill(repo, write=True)
    rowsn = read_ledger(led)
    want(len(rowsn) == 1, "backfill --write 落 1 行")
    added2, _, _ = backfill(repo, write=False)
    want(len(added2) == 0, "NEG：backfill 幂等（再跑不多记）")
    # 一行坏台账不得当绿
    led.write_text(led.read_text() + "garbage-line\n", encoding="utf-8")
    want(len(read_ledger(led)) == 1, "NEG：坏行被跳过而不是当成事件")

    # 2026-12-09（r67）：列表地址不许派生个人域键 + 改道审计
    kl = keys_for(["linux-firmware@kernel.org", "robh@kernel.org"])
    want("linux-firmware@kernel.org" in kl, "kernel.org 上的列表 → 键=列表地址")
    want("robh@kernel.org" in kl or "kernel.org" in kl, "kernel.org 上的个人 → 键=域（仍算一次）")
    want("kernel.org" not in keys_for(["linux-firmware@kernel.org"]),
         "NEG：列表地址不派生个人域键（否则一次列表投递封掉当天所有 kernel.org 个人）")
    want("kernel.org" in keys_for(["robh@kernel.org"]), "个人 kernel.org 仍按域计")
    strow = {"utc": "2026-12-09T01:55:42Z", "series": "linux-firmware-sm8750-tplg-20261208",
             "keys": ["kernel.org", "oss.qualcomm.com"],          # 旧规则缓存（故意写脏）
             "addresses": ["linux-firmware@kernel.org", "srinivas.kandagatla@oss.qualcomm.com"],
             "n_msg": "1", "msgid_first": "-", "source": "test"}
    want("kernel.org" not in effective_keys(strow), "存量行按 addresses 现算 ⇒ 旧缓存域键不再拦人")
    ov = record_override(repo, "2026-12-09", "reply-x", {"oss.qualcomm.com"}, "测试理由：对方主动提问需当日回复", {"a@x.org"})
    want(ov.exists() and "oss.qualcomm.com" in ov.read_text(encoding="utf-8"), "改道记录落盘（含键与理由）")
    want(ov.read_text(encoding="utf-8").count("reply-x") == 1, "改道记录 append（一条一行）")

    # ---- 2026-12-10（Marco 口径）：节奏层（窗口 + 间隔）与答复类别 ----
    def srow(utc, series, addrs, msgid="-"):
        return {"utc": utc, "series": series, "keys": sorted(keys_for(addrs, series)),
                "addresses": [a.lower() for a in addrs], "n_msg": "1",
                "msgid_first": msgid, "source": "test"}

    want(event_kind("mail-20261202") == "reply" and event_kind("reply-loic") == "reply"
         and event_kind("wcn7861-bt-reply") == "reply", "类别：散件/回信 ⇒ reply")
    want(event_kind("aw88461-20261201-v3") == "series"
         and event_kind("sm8250-widgets-20261202") == "series", "类别：新版本/新系列 ⇒ series")

    # 真实事故序列回放（11-30 v1、12-01 v3、12-02 第三个系列）
    ls = ["linux-sound@vger.kernel.org", "broonie@kernel.org"]
    hist = [srow("2026-11-30T15:28:38Z", "aw88461-20261201", ls),
            srow("2026-12-01T06:03:08Z", "aw88461-20261201-v3", ls)]
    addrs3 = ["linux-sound@vger.kernel.org"]
    keys3 = keys_for(addrs3, "sm8250-widgets-20261202")
    _, blocked_old = check(hist, keys3, "2026-12-02", 1)
    want(not blocked_old, "旧规则（一天一次）对 12-02 第三个系列是绿的 = 事故原样复现")
    pace3, win3 = check_pace(hist, addrs3, "sm8250-widgets-20261202", parse_utc("2026-12-02T00:31:54Z"), 7, 2, 2)
    want(any(v["reason"] == "pace" and v["key"] == "linux-sound@vger.kernel.org" for v in pace3),
         "NEG：7 天窗口内第 3 次 ⇒ 节奏层拦住（两天三系列不再可能）")
    pace2, _ = check_pace(hist[:1], addrs3, "sm8250-widgets-20261202", parse_utc("2026-12-02T00:31:54Z"), 7, 2, 2)
    want(not [v for v in pace2 if v["reason"] == "pace"], "窗口内第 2 次 ⇒ 放行（≤2 次/7 天）")
    old = [srow("2026-11-20T00:00:00Z", "z-old-1", ls), srow("2026-11-21T00:00:00Z", "z-old-2", ls)]
    pace_slide, _ = check_pace(old, ["linux-sound@vger.kernel.org"], "z-new-20261202", 
                               parse_utc("2026-12-02T00:00:00Z"), 7, 2, 2)
    want(not [v for v in pace_slide if v["reason"] == "pace"], "窗口滑过（>7 天）⇒ 不占额度")

    # 同系列族两版间隔 ≥2 天
    fam = ["linux-sound@vger.kernel.org"]
    one = [srow("2026-12-09T10:00:00Z", "aw88461-20261201", fam)]
    kf = keys_for(fam, "aw88461-20261201-v3")
    # 只看间隔层：窗口调 0 天，避免面量被 pace 混进来
    gap_bad, _ = check_pace(one, fam, "aw88461-20261201-v3", parse_utc("2026-12-10T12:00:00Z"), 0, 2, 2)
    want(any(v["reason"] == "family-gap" for v in gap_bad), "NEG：同族 26 h 后重投 ⇒ 间隔层拦")
    gap_ok, _ = check_pace(one, fam, "aw88461-20261201-v3", parse_utc("2026-12-11T11:00:00Z"), 0, 2, 2)
    want(not [v for v in gap_ok if v["reason"] == "family-gap"], "同族 49 h 后（≥2 天）⇒ 放行")

    # 答复：不占人域/列表/系列族额度，只按地址限 3 封/天
    rep = [srow("2026-12-10T02:00:00Z", "mail-20261210", ["marco.giunta@outlook.it"]),
           srow("2026-12-10T03:00:00Z", "mail-20261210", ["marco.giunta@outlook.it"])]
    want(check_replies(rep, ["marco.giunta@outlook.it"], "2026-12-10", 3) == (2, set()),
         "答复 2 封/天 ⇒ 仍可发（Marco 三封信可以当天逐封回）")
    rep3 = rep + [srow("2026-12-10T04:00:00Z", "mail-20261210", ["marco.giunta@outlook.it"])]
    want(check_replies(rep3, ["marco.giunta@outlook.it"], "2026-12-10", 3)
         == (3, {"marco.giunta@outlook.it"}),
         "NEG：答复第 4 封/天同址 ⇒ 拦（防刷屏）")
    want(check_replies(rep3, ["other@example.com"], "2026-12-10", 3) == (0, set()),
         "NEG：别的地址不计入（按地址而非按域）")
    # 接线门（2026-12-11 修）：check_replies 的拦截必须真的进 blocked_all —— 否则 cap 是死代码。
    # 用真实 CLI 跑（不复制公式），否则「改了公式但没接线」这种 bug 测不出来。
    import subprocess as _sp
    import sys as _sys
    led2 = repo / "reply-ledger.tsv"
    led2.write_text(LEDGER_HEADER + "".join(fmt_row(r) + "\n" for r in rep3), encoding="utf-8")
    _r = _sp.run([_sys.executable, str(Path(__file__).resolve()), "--check",
                  "--ledger", str(led2), "--series", "reply-demo-20261210",
                  "--date", "2026-12-10", "--to", "marco.giunta@outlook.it"],
                 capture_output=True, text=True)
    want(_r.returncode != 0, "接线：答复达上限 ⇒ CLI rc≠0（cap 不是死代码）")
    _r2 = _sp.run([_sys.executable, str(Path(__file__).resolve()), "--check",
                   "--ledger", str(led2), "--series", "reply-demo-20261210",
                   "--date", "2026-12-11", "--to", "marco.giunta@outlook.it"],
                  capture_output=True, text=True)
    want(_r2.returncode == 0, "NEG：次日同址答复 ⇒ 放行（UTC 日界）")

    # 日限层：答复行不占系列/人域键的日限（同日先回信 ⇒ 当天仍可发系列）
    DAY = ["linux-sound@vger.kernel.org", "broonie@kernel.org"]
    rep_row = srow("2026-12-11T02:11:45Z", "reply-aw88461-trigger-20261211", DAY)
    daykeys = keys_for(DAY, "aw88461-followup-20261211")
    _, blk_reply_only = check([rep_row], daykeys, "2026-12-11", 1)
    want(not blk_reply_only, "日限层只算 series：仅有答复行 ⇒ 系列不被拦")
    ser_row = srow("2026-12-11T03:00:00Z", "aw88461-followup-20261211", DAY)
    _, blk_mixed = check([rep_row, ser_row], daykeys, "2026-12-11", 1)
    want(bool(blk_mixed), "NEG：同日已有一个 series ⇒ 同键第二封仍拦（答复行不干扰拦截力）")
    _, blk_ser_only = check([ser_row], daykeys, "2026-12-11", 1)
    want(bool(blk_ser_only), "NEG：单有 series 行 ⇒ 拦（正样本不是靠 reply 跳过才绿的）")
    pace_rep, _ = check_pace(rep3, ["marco.giunta@outlook.it"], "mail-20261210", 
                             parse_utc("2026-12-10T05:00:00Z"), 1, 1, 2)
    want(not pace_rep, "答复不占节奏层额度（每天 1 次/窗口 1 次的极端参数下也不拦）")
    pace_mix, _ = check_pace(rep3 + one, ["marco.giunta@outlook.it"], "mail-20261210",
                             parse_utc("2026-12-10T05:00:00Z"), 7, 2, 2)
    want(not [v for v in pace_mix if v["reason"] == "pace"], "节奏层只累计 series 行，reply 行被跳过")

    # 广播列表不计：一周边 12 封都 Cc devicetree 也不该拦；目标列表 2 次就拦
    dt = [srow("2026-12-0%dT00:00:00Z" % d, "dt-batch-%d" % d, ["devicetree@vger.kernel.org"]) for d in (3, 4, 5, 6)]
    pace_dt, _ = check_pace(dt, ["devicetree@vger.kernel.org"], "dt-batch-20261207", parse_utc("2026-12-07T00:00:00Z"), 7, 2, 2)
    want(not [v for v in pace_dt if v["reason"] == "pace"],
         "NEG：devicetree 这类全仓广播不占节奏额度（否则整个 DT 线发不出去）")
    lsnd = [srow("2026-11-30T15:28:38Z", "aw88461-20261201", ls),
            srow("2026-12-01T06:03:08Z", "aw88461-20261201-v3", ls)]
    pace_snd, _ = check_pace(lsnd, ["linux-sound@vger.kernel.org"], "sm8250-widgets-20261202", parse_utc("2026-12-02T00:31:54Z"), 7, 2, 2)
    want("linux-sound@vger.kernel.org" in {v["key"] for v in pace_snd if v["reason"] == "pace"},
         "目标列表（linux-sound）2 次后第三次 ⇒ 拦")

    print("PASS=%d FAIL=%d" % (passes, fails))
    return 0 if fails == 0 else 1


# ---------------------------------------------------------------- main
def main():
    ap = argparse.ArgumentParser(prog="send-rate.py", description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--repo", default=str(REPO_DEFAULT))
    ap.add_argument("--ledger", default=None, help="台账路径（默认 <repo>/kernel/upstream/versions/send-log.tsv）")
    ap.add_argument("--date", default=datetime.now(timezone.utc).strftime("%Y-%m-%d"),
                    help="判定日（UTC，默认今天）")
    ap.add_argument("--cap", type=int, default=1, help="每键每天最多投递次数（默认 1）")
    ap.add_argument("--pace-window-days", dest="pace_window_days", type=int, default=PACE_WINDOW_DAYS_DEFAULT,
                    help="节奏层：滚动窗口天数（默认 %d；0 = 关窗口规则）" % PACE_WINDOW_DAYS_DEFAULT)
    ap.add_argument("--pace-cap", dest="pace_cap", type=int, default=PACE_CAP_DEFAULT,
                    help="节奏层：窗口内同一人域/列表最多几次投递（默认 %d）" % PACE_CAP_DEFAULT)
    ap.add_argument("--family-gap-days", dest="family_gap_days", type=int, default=FAMILY_GAP_DAYS_DEFAULT,
                    help="节奏层：同一系列族两版之间最少隔多少天（默认 %d；0 = 关）" % FAMILY_GAP_DAYS_DEFAULT)
    ap.add_argument("--reply-cap", dest="reply_cap", type=int, default=REPLY_CAP_DEFAULT,
                    help="答复：同一地址一天最多几封（默认 %d）" % REPLY_CAP_DEFAULT)
    ap.add_argument("--no-pace", dest="no_pace", action="store_true",
                    help="只跑「一天一次」那层（诊断/A-B 用；正常投递不要关）")
    ap.add_argument("--override-reason", dest="override_reason", default=None,
                    help="人工改道：键已满仍放行，并把理由写进 versions/send-log-overrides.tsv（≥%d 字）" % OVERRIDE_MIN_REASON)
    ap.add_argument("--from-send-sh", dest="from_send_sh", default=None)
    ap.add_argument("--to", default="")
    ap.add_argument("--cc", default="")
    ap.add_argument("--series", default=None)
    ap.add_argument("--check", action="store_true")
    ap.add_argument("--shadow-kind", choices=('series', 'reply', 'ping'),
                    help="仅影子对照用的事件类型；不改变生产判定或记账")
    ap.add_argument("--shadow-family", help="影子用的原系列族（ping 必填）")
    ap.add_argument("--record", action="store_true")
    ap.add_argument("--from-log", dest="from_log", default=None)
    ap.add_argument("--when", default=None, help="record: ISO 时间（默认现在 UTC）")
    ap.add_argument("--backfill", action="store_true")
    ap.add_argument("--write", action="store_true")
    ap.add_argument("--stats", action="store_true")
    ap.add_argument("--days", type=int, default=7)
    ap.add_argument("--warn-hours", dest="warn_hours", type=int, default=24,
                    help="非阻断：同系列族在该小时数内发过 ⇒ 只打 WARN（默认 24，0 关）")
    ap.add_argument("--json", action="store_true")
    ap.add_argument("--self-test", action="store_true")
    a = ap.parse_args()

    if a.self_test:
        return selftest()

    repo = Path(a.repo)
    led = ledger_path(a)
    rows = read_ledger(led)

    if a.backfill:
        added, skipped, path = backfill(repo, write=a.write)
        print("backfill: 新事件 %d，跳过 %d，台账 %s%s" % (
            len(added), len(skipped), path, "" if a.write else "（dry-run，--write 才落盘）"))
        for ev in added:
            print("  + %s  %s  keys=%s  n_msg=%s" % (ev["utc"], ev["series"], ",".join(ev["keys"]), ev["n_msg"]))
        for log, why in skipped:
            print("  ! 跳过 %s：%s" % (log, why))
        return 0

    if a.stats:
        since = (datetime.now(timezone.utc) - timedelta(days=a.days)).strftime("%Y-%m-%dT00:00:00Z")
        cnt = {}
        for r in rows:
            if r["utc"] < since:
                continue
            for k in effective_keys(r):
                cnt.setdefault(k, []).append(r["utc"][:16])
        for k in sorted(cnt, key=lambda x: (-len(cnt[x]), x)):
            print("%-42s %d  %s" % (k, len(cnt[k]), " ".join(sorted(cnt[k]))))
        n_win = sum(1 for r in rows if r["utc"] >= since)
        print("-- 近 %d 天 %d 个键 / %d 条事件" % (a.days, len(cnt), n_win))
        return 0

    if a.record:
        if a.from_log:
            ev = events_from_log(a.from_log, a.series)
            if ev is None:
                print("send-rate: %s 解析不出 RCPT/Result250/时间戳" % a.from_log, file=sys.stderr)
                return 2
        else:
            addrs = parse_addrs(a.to, a.cc)
            if not addrs or not a.series:
                print("send-rate: --record 需要 --from-log，或 --series + --to/--cc", file=sys.stderr)
                return 2
            when = (datetime.now(timezone.utc) if not a.when
                    else datetime.fromisoformat(a.when.replace("Z", "+00:00")).astimezone(timezone.utc))
            ev = {"utc": when.strftime("%Y-%m-%dT%H:%M:%SZ"), "series": a.series,
                  "keys": sorted(keys_for(addrs, a.series)), "addresses": sorted({x.lower() for x in addrs}),
                  "n_msg": "1", "msgid_first": "-", "source": "manual"}
        if any(r["utc"] == ev["utc"] and r["series"] == ev["series"] and r["msgid_first"] == ev["msgid_first"]
               for r in rows):
            print("send-rate: 该事件已在台账（幂等，不重复记）")
            return 0
        write_ledger(led, rows + [{k: v for k, v in ev.items() if not k.startswith("_")}])
        print("record: %s  %s  keys=%s" % (ev["utc"], ev["series"], ",".join(ev["keys"])))
        return 0

    if not a.check:
        ap.print_help()
        return 2

    text = ""
    if a.from_send_sh:
        try:
            text = Path(a.from_send_sh).read_text(encoding="utf-8")
        except OSError as e:
            print("send-rate: 读不到 --from-send-sh %s: %s" % (a.from_send_sh, e), file=sys.stderr)
            return 2
        series = a.series or Path(a.from_send_sh).resolve().parent.name
    else:
        series = a.series
    addrs = parse_addrs(a.to, a.cc) if not a.from_send_sh else sorted({x.lower() for x in parse_recipients(text)})
    if not addrs:
        print("send-rate: 没有收件人可判（给 --to/--cc 或 --from-send-sh）", file=sys.stderr)
        return 2
    keys = keys_for(addrs, series)
    kind = event_kind(series)
    now = datetime.now(timezone.utc)
    pace, window, reply_used = [], {}, 0
    if kind == "reply":
        # 答复：不占「人域/列表/系列族」额度（逐条回应是维护者要的行为），只按具体地址限流
        reply_used, reply_blocked = check_replies(rows, addrs, a.date, a.reply_cap)
        hit, blocked = {}, {}
    else:
        reply_blocked = set()
        hit, blocked = check(rows, keys, a.date, a.cap)
        if not a.no_pace:
            pace, window = check_pace(rows, addrs, series, now, a.pace_window_days,
                                      a.pace_cap, a.family_gap_days)
    pace_blocked = {v["key"] for v in pace}
    blocked_all = set(blocked) | pace_blocked | set(reply_blocked)
    # One-way comparison: no access to overrides, ledger writes or the return code.
    if a.shadow_kind:
        try:
            if __package__:
                from . import rate_shadow
            else:
                import rate_shadow
            comparison = rate_shadow.observe(rows, now, a, addrs, bool(blocked_all))
        except Exception as exc:
            comparison = f'unavailable: {exc}'
        if comparison:
            print(f"  SHADOW (not enforced) {comparison}", file=sys.stderr)
    warns = [] if kind == "reply" else cooldown_warns(rows, keys, now, a.warn_hours)
    if warns and not a.json:
        for k, u, s in warns:
            print("  WARN  冷却：%s 在 %s 已发过（%s）⇒ 同族连投会被维护者点名，建议 ≥%dh 间隔" % (
                k, u, s, max(a.warn_hours, 1)), file=sys.stderr)
    if pace and not a.json:
        for v in pace:
            if v["reason"] == "family-gap":
                print("  PACE  %s：同系列族 %s 已发过（%s）⇒ 两版间隔 ≥%d 天（Marco 口径：给人类时间）" % (
                    v["key"], v["series"], v["utc"], a.family_gap_days), file=sys.stderr)
            else:
                print("  PACE  %s：滚动 %d 天内已 %d 次（最近 %s / %s）⇒ 上限 %d 次" % (
                    v["key"], a.pace_window_days, v["n"], v["utc"], v["series"], a.pace_cap),
                    file=sys.stderr)
        print("  PACE  广播列表不计频率（%s）：%d 张。" % (
            "/".join(sorted(b.split("@")[0] for b in BROADCAST_LISTS)), len(BROADCAST_LISTS)),
            file=sys.stderr)
    if kind == "reply" and not a.json:
        print("  REPLY 类别=答复（不占人域/列表/系列族额度）：同一地址今日已 %d 封，上限 %d" % (
            reply_used, a.reply_cap), file=sys.stderr)

    if a.json:
        import json
        print(json.dumps({"date": a.date, "cap": a.cap, "kind": kind, "keys": sorted(keys),
                          "hit": {k: v for k, v in hit.items()},
                          "blocked": sorted(blocked_all),
                          "blocked_day": sorted(blocked),
                          "blocked_pace": sorted(pace_blocked),
                          "pace": pace,
                          "pace_window": {k: [list(e) for e in v] for k, v in window.items()},
                          "reply_used": reply_used,
                          "cooldown_warns": [{"key": k, "utc": u, "series": s} for k, u, s in warns]},
                         ensure_ascii=False, indent=2))
    else:
        print("send-rate: 判定日 %s（UTC）· 类别 %s · 上限 %d 次/天 · 收件人 %d 个 · 键 %d 个" % (
            a.date, kind, a.cap, len(addrs), len(keys)))
        if kind != "reply" and not a.no_pace:
            print("           节奏层：%d 天内同一目标列表 ≤%d 次（广播列表不计）；同系列族两版间隔 ≥%d 天" % (
                a.pace_window_days, a.pace_cap, a.family_gap_days))
        for k in sorted(keys):
            prev = hit.get(k, [])
            win = window.get(k, [])
            if k in blocked:
                state = "BLOCKED"
            elif k in pace_blocked:
                state = "PACE-BLOCKED"
            elif prev:
                state = "已用 %d/%d" % (len(prev), a.cap)
            elif win:
                state = "窗口 %d/%d" % (len(win), a.pace_cap)
            else:
                state = "clear"
            detail = " ".join("%s(%s)" % (u, s) for u, s, _ in prev) or \
                     " ".join("%s(%s)" % (u, s) for u, s in win)
            print("  %-42s %-14s %s" % (k, state, detail))
    if blocked_all:
        if kind == "reply":
            print("❌ 拒发：按地址计今日答复额度已满（已 %d 封，上限 %d）" % (reply_used, a.reply_cap),
                  file=sys.stderr)
            return 1   # 2026-12-11：此前这里没有 return ⇒ 拒发消息打完仍 rc=0（PITFALLS #907）
        elif a.override_reason is not None:
            reason = " ".join(a.override_reason.split())
            if len(reason) < OVERRIDE_MIN_REASON:
                print("send-rate: --override-reason 太短（%d < %d 字）⇒ 不认" % (len(reason), OVERRIDE_MIN_REASON),
                      file=sys.stderr)
                return 2
            p = record_override(a.repo, a.date, series, blocked_all, reason, keys)
            print("⚠ OVERRIDE：%s 已用满的键 %s 按人工理由放行" % (a.date, ", ".join(sorted(blocked_all))),
                  file=sys.stderr)
            print("   理由：%s" % reason, file=sys.stderr)
            print("   改道记录已追加：%s（append-only，审计用）" % p, file=sys.stderr)
            return 0
        else:
            print("❌ 拒发：%d 个频率键在 %s 已用满（%s）" % (len(blocked_all), a.date,
                                                          ", ".join(sorted(blocked_all))), file=sys.stderr)
            if pace_blocked:
                print("   节奏层（Marco 口径，INBOX 12052）：同一目标列表 %d 天内 ≤%d 次、同系列族间隔 ≥%d 天。"
                      % (a.pace_window_days, a.pace_cap, a.family_gap_days), file=sys.stderr)
                print("   要么等窗口滑过/间隔够了，要么 --override-reason 写明对方要求加快或急修。",
                      file=sys.stderr)
            if blocked:
                print("   维护者口径：“you were told multiple times you send too many versions the same day” "
                      "⇒ 同一天不给同一域/同一列表/同一系列族发第二个版本；等下一个 UTC 日。", file=sys.stderr)
            return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
