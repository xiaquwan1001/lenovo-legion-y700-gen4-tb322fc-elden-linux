#!/usr/bin/env python3
"""send-rate.py — 每收件人域 / 每邮件列表 / 每系列的**每日发信频率闸**（2026-12-05 立）。

为什么有这个（2026-12-05 事故，维护者当面点名）：
  WCN7861 Bluetooth 系列 **v1 2026-12-05T01:59:45Z** 投出，**v2 2026-12-05T05:00:48Z**（同一 UTC 日、
  相隔 **3 小时 1 分**）又投一遍。Krzysztof Kozlowski 回信：
  “v1 was sent three hours before. I think you just keep ignoring our feedback - you were told
   multiple times you send too many versions the same day.”
  ⇒ 现有门（preflight / send-approval）只看**内容**，**完全不看收件人当天已经收过几次**。
  本脚本补这一面：**同一收件人域一天最多一次投递；同一邮件列表一天最多一次；同一系列族
  （`-v2`/`-v3`/`-sent-日期` 等后缀剥掉后同名）一天最多一次。**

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
  scripts/send-rate.py --check --from-send-sh patches/upstream/<系列>/SEND.sh [--date YYYY-MM-DD]
  scripts/send-rate.py --check --to "a@x.org,b@kernel.org" --cc "c@vger.kernel.org" [--series 名]
  scripts/send-rate.py --backfill [--write]
  scripts/send-rate.py --record --from-log patches/upstream/<系列>/logs/sent-<UTC>.txt
  scripts/send-rate.py --stats [--days 7]        # 近 N 天每键投递数（人看/审计）
  scripts/send-rate.py --self-test               # 离线自检（含 NEG：被拦必须拦）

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

REPO_DEFAULT = Path(__file__).resolve().parent.parent
LEDGER = Path("versions/send-log.tsv")
LEDGER_HEADER = (
    "# 发信频率台账 —— scripts/send-rate.py 的唯一真源（从发送日志回填，不手改）。\n"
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
ADDR_RE = re.compile(r"[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}")
RCPT_RE = re.compile(r"^RCPT TO:<([^>]+)>", re.M)
MSGID_RE = re.compile(r"^Message-ID:\s*(<[^>]+>)", re.M)
DATE_RE = re.compile(r"^Date:\s*(.+)$", re.M)
VOLATILE = re.compile(r"-(v\d+|sent|r\d+|prep)(-[\w.]+)?$")
# 散件（`out/mail-<日期>/` 里的回信/ping）不参与「系列族」维度：一天里给不同人回不同信是正常的，
# 那种情况只靠「收件人域 / 列表」两维卡频率。
ADHOC_PREFIXES = ("mail-", "ping-", "reply-")


# ---------------------------------------------------------------- 键推导
def load_recipient_parser():
    """复用 mail-rcpt-check.py 的 SEND.sh 解析器（单一真源；失败退内置正则）。"""
    p = Path(__file__).resolve().parent / "mail-rcpt-check.py"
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


def keys_for(addrs, series=None):
    """地址集合 → 频率键集合（列表按地址、个人按域、另加 series family）。"""
    keys = set()
    for a in addrs:
        a = a.strip().lower()
        if not a:
            continue
        dom = a.rsplit("@", 1)[-1]
        keys.add(a if dom in LIST_DOMAINS else dom)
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
    if not rcpts or "Result: 250" not in text:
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
    series = series_hint or Path(logfile).resolve().parent.parent.name
    addrs = sorted({a.lower() for a in rcpts})
    n_msg = text.count("Result: 250")
    return {
        "utc": when.strftime("%Y-%m-%dT%H:%M:%SZ"),
        "series": series,
        "keys": sorted(keys_for(addrs, series)),
        "addresses": addrs,
        "n_msg": str(n_msg),
        "msgid_first": msgids[0] if msgids else "-",
        "source": str(Path(logfile)),
        "_id": event_id(series, msgids or [str(logfile)]),
    }


def discover_logs(repo):
    pats = ["patches/upstream/*/logs/sent-*.txt", "out/mail-*/logs/sent-*.txt", "out/mail-*/sent-*.txt"]
    seen, out = set(), []
    for p in pats:
        for f in sorted(Path(repo).glob(p)):
            rp = f.resolve()
            if rp in seen:
                continue
            seen.add(rp)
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
def check(rows, keys, date, cap):
    hit = {}
    for r in rows:
        if r["utc"][:10] != date:
            continue
        for k in r["keys"]:
            if k in keys:
                hit.setdefault(k, []).append((r["utc"], r["series"], r["msgid_first"]))
    blocked = {k: v for k, v in hit.items() if len(v) >= cap}
    return hit, blocked


def cooldown_warns(rows, keys, now, hours):
    """非阻断建议：同一系列族在 `hours` 小时内发过 ⇒ 即使跨了 UTC 日也提醒「别连着投」。"""
    if hours <= 0:
        return []
    edge = (now - timedelta(hours=hours)).strftime("%Y-%m-%dT%H:%M:%SZ")
    out = []
    for r in rows:
        if r["utc"] < edge:
            continue
        for k in r["keys"]:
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
    (repo / "patches/upstream/series-a-v2/logs").mkdir(parents=True)
    log = repo / "patches/upstream/series-a-v2/logs/sent-20261205T050048Z.txt"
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

    print("PASS=%d FAIL=%d" % (passes, fails))
    return 0 if fails == 0 else 1


# ---------------------------------------------------------------- main
def main():
    ap = argparse.ArgumentParser(prog="send-rate.py", description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--repo", default=str(REPO_DEFAULT))
    ap.add_argument("--ledger", default=None, help="台账路径（默认 <repo>/versions/send-log.tsv）")
    ap.add_argument("--date", default=datetime.now(timezone.utc).strftime("%Y-%m-%d"),
                    help="判定日（UTC，默认今天）")
    ap.add_argument("--cap", type=int, default=1, help="每键每天最多投递次数（默认 1）")
    ap.add_argument("--from-send-sh", dest="from_send_sh", default=None)
    ap.add_argument("--to", default="")
    ap.add_argument("--cc", default="")
    ap.add_argument("--series", default=None)
    ap.add_argument("--check", action="store_true")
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
            for k in r["keys"]:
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
    hit, blocked = check(rows, keys, a.date, a.cap)
    warns = cooldown_warns(rows, keys, datetime.now(timezone.utc), a.warn_hours)
    if warns and not a.json:
        for k, u, s in warns:
            print("  WARN  冷却：%s 在 %s 已发过（%s）⇒ 同族连投会被维护者点名，建议 ≥%dh 间隔" % (
                k, u, s, max(a.warn_hours, 1)), file=sys.stderr)

    if a.json:
        import json
        print(json.dumps({"date": a.date, "cap": a.cap, "keys": sorted(keys),
                          "hit": {k: v for k, v in hit.items()},
                          "blocked": sorted(blocked),
                          "cooldown_warns": [{"key": k, "utc": u, "series": s} for k, u, s in warns]}, ensure_ascii=False, indent=2))
    else:
        print("send-rate: 判定日 %s（UTC）· 上限 %d 次/天 · 收件人 %d 个 · 键 %d 个" % (
            a.date, a.cap, len(addrs), len(keys)))
        for k in sorted(keys):
            prev = hit.get(k, [])
            state = "BLOCKED" if k in blocked else ("已用 %d/%d" % (len(prev), a.cap) if prev else "clear")
            print("  %-42s %-12s %s" % (k, state, " ".join("%s(%s)" % (u, s) for u, s, _ in prev)))
    if blocked:
        print("❌ 拒发：%d 个频率键在 %s 已用满（%s）" % (len(blocked), a.date, ", ".join(sorted(blocked))),
              file=sys.stderr)
        print("   维护者口径：“you were told multiple times you send too many versions the same day” "
              "⇒ 同一天不给同一域/同一列表/同一系列族发第二个版本；等下一个 UTC 日。", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
