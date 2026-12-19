#!/usr/bin/env python3
"""comm-monitor.py — D10 七面通信巡检的机械读数器（只读；不发信/不回帖/不碰设备）。

用法
----
  python3 scripts/comm-monitor.py --since 2026-12-07T04:10:19Z [--json] [--report PATH]
  python3 scripts/comm-monitor.py --selftest                 # 离线：临时 fixture + 6 条断言 + 2 阴性对照
  python3 scripts/comm-monitor.py --since ... --fixture DIR  # 离线：读 DIR/<face>.json

七面（face 名 = --fixture 文件名）
  1 mail       USTC 三箱：调 `scripts/mailctl.py inbox --json` 取件，再用 mailctl 的凭据补 To/Cc
  2 gitlab     gitlab.gnome.org：`World/Phosh` 组级 `updated_after` + `GITLAB_OBJECTS` 逐对象列表端点
  3 salsa      salsa.debian.org：`Mobian-team` 组级 + `SALSA_OBJECTS`
  4 forge      gitlab.com `mobian1` + ATL，GitHub `droidloom` / `hexagonrpc`
  5 lore       `versions/lore-watch.tsv` 逐条取 `/raw` 字节数，与 last_bytes 比
  6 botreview  `scripts/bot-review-check.py`（默认走缓存离线，`--botreview-net` 才联网），rc 原样带出
  7 fdowp      fd.o `wayland/wayland-protocols` #343：有 PAT 走 REST v4 GET，无 PAT 回退匿名 GraphQL GET（只读）

口径（照 reports/d10-monitor-r47-20261207.md，勿重新发明）
  · mailctl `--json` 的 `date` 是 `Date:` 头、`id` 是 seq 不是 UID ⇒ 窗口按 `Date:` 头近似，报告里必须写清。
  · mailctl 的 JSON **没有 To/Cc 列**（只取 DATE/FROM/SUBJECT/MESSAGE-ID 头）⇒ To/Cc 由本脚本用
    mailctl 的 `get_pw_ustc()` 另开一条 IMAP 连接批量取 `HEADER.FIELDS (TO CC)`（同一凭据，不重写登录逻辑）。
  · GitLab 单对象端点（`merge_requests/<iid>`）本机间歇 406 ⇒ 一律用列表端点 `merge_requests?iids[]=<iid>`；
    GNOME 判 MR 可合性必须带 token，匿名读数不可用（r47 §2-(a)）。
  · lore `t.mbox.gz` 是 gzip，只看 `size_download` 字节数，不解压（gzip 下 msgs=0 是已知假象）。
  · bot-review 全树冷扫 ≈ 4 min > 本脚本 180 s 预算 ⇒ 默认 `--offline`（读已有缓存，秒级）；
    要新鲜读数就单跑 `scripts/bot-review-check.py` 或用 `--botreview-net`（受 `--botreview-timeout` 限制）。

退出码
  0 七面都跑完（**某面 status=error 仍返回 0**，错误在 JSON/报告里逐面标出）
  1 自检失败
  2 用法错误
"""
import argparse
import email
import email.utils
import importlib.util
import json
import os
import pathlib
import re
import shutil
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.parse
import urllib.request
from datetime import datetime, timedelta, timezone

REPO = pathlib.Path(__file__).resolve().parent.parent
MAILCTL = REPO / "scripts" / "mailctl.py"
BOTREVIEW = REPO / "scripts" / "bot-review-check.py"
LORE_WATCH = REPO / "versions" / "lore-watch.tsv"
BOTREVIEW_CACHE = pathlib.Path.home() / ".cache" / "bot-review-check"
TOKENS_ENV = pathlib.Path.home() / ".config" / "pi-auto" / "tokens.env"

FACES = ("mail", "gitlab", "salsa", "forge", "lore", "botreview", "fdowp")

UA = "elden-comm-monitor/1.0"
HTTP_TIMEOUT = 25     # 单次 HTTP 读超时（秒）；脚本总预算 < 180 s
HTTP_PACE = 1.0       # 串行请求之间最小间隔（r47 口径 ≥1.3 s，这里按面内 1.0 s 取整）
MAILCTL_TIMEOUT = 60
BOTREVIEW_TIMEOUT = 60

SELF_ADDRS = ("xiaqinghuan@mail.ustc.edu.cn",)

GNOME_API = "https://gitlab.gnome.org/api/v4"
GNOME_GROUP = "World%2FPhosh"
# 面 2 对象清单：kind = merge_requests|issues；project 是 URL-encode 过的 namespace/path
GITLAB_OBJECTS = (
    {"name": "phosh!2018", "project": "World%2FPhosh%2Fphosh", "kind": "merge_requests", "iid": "2018"},
    {"name": "phosh#1165", "project": "World%2FPhosh%2Fphosh", "kind": "issues", "iid": "1165"},
    {"name": "phosh#1329", "project": "World%2FPhosh%2Fphosh", "kind": "issues", "iid": "1329"},
    {"name": "phoc#125", "project": "World%2FPhosh%2Fphoc", "kind": "issues", "iid": "125"},
    {"name": "phoc!829", "project": "World%2FPhosh%2Fphoc", "kind": "merge_requests", "iid": "829"},
    {"name": "stevia!348", "project": "World%2FPhosh%2Fstevia", "kind": "merge_requests", "iid": "348"},
    {"name": "gmobile!131", "project": "World%2FPhosh%2Fgmobile", "kind": "merge_requests", "iid": "131"},
    {"name": "p-m-s#26", "project": "World%2FPhosh%2Fphosh-mobile-settings", "kind": "issues", "iid": "26"},
    {"name": "p-m-s#143", "project": "World%2FPhosh%2Fphosh-mobile-settings", "kind": "issues", "iid": "143"},
)

SALSA_API = "https://salsa.debian.org/api/v4"
SALSA_GROUP = "Mobian-team"
SALSA_OBJECTS = (
    {"name": "qcom-linux#61", "project": "Mobian-team%2Fdevices%2Fkernels%2Fqcom-linux", "kind": "issues", "iid": "61"},
    {"name": "qcom-linux#62", "project": "Mobian-team%2Fdevices%2Fkernels%2Fqcom-linux", "kind": "issues", "iid": "62"},
    {"name": "packaging-tools#3", "project": "Mobian-team%2Fpackaging-tools", "kind": "issues", "iid": "3"},
)

COM_API = "https://gitlab.com/api/v4"
COM_GROUP = "mobian1"
COM_OBJECTS = (
    {"name": "droid-juicer!46", "project": "mobian1%2Fdroid-juicer", "kind": "merge_requests", "iid": "46"},
    {"name": "ATL!368", "project": "android_translation_layer%2Fandroid_translation_layer",
     "kind": "merge_requests", "iid": "368"},
    {"name": "ATL!369", "project": "android_translation_layer%2Fandroid_translation_layer",
     "kind": "merge_requests", "iid": "369"},
)
GITHUB_API = "https://api.github.com"
GITHUB_OBJECTS = (
    {"name": "droidloom#106", "repo": "denialwm/droidloom", "number": "106"},
    {"name": "hexagonrpc#31", "repo": "linux-msm/hexagonrpc", "number": "31"},
)

# 面 7：fd.o wayland/wayland-protocols #343（项目 id 2891）
FDO_API = "https://gitlab.freedesktop.org/api/v4"
FDO_GRAPHQL = "https://gitlab.freedesktop.org/api/graphql"
FDOWP_PROJECT = "wayland%2Fwayland-protocols"
FDOWP_IID = "343"
FDOWP_TIMEOUT = HTTP_TIMEOUT
# GitLab GraphQL 只读查询（GET ?query=...；不用 POST）。注意 workItem(iid:) 不存在，必须 workItems。
FDOWP_GQL = (
    'query{project(fullPath:"wayland/wayland-protocols"){workItems(iid:"343"){nodes{'
    'iid title state createdAt updatedAt widgets{... on WorkItemWidgetNotes{'
    'discussions(first:100){nodes{notes(first:100){nodes{'
    'id author{username} createdAt system body}}}}}}}}}}'
)


# ---------------------------------------------------------------- 通用小件
def now_utc():
    return datetime.now(timezone.utc)


def iso(dt):
    return dt.astimezone(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def parse_iso(s):
    """宽容解析 ISO8601（含 `Z`、小数秒、无时区）；解析不了返回 None。"""
    s = (s or "").strip()
    if not s:
        return None
    try:
        dt = datetime.fromisoformat(s.replace("Z", "+00:00"))
    except ValueError:
        return None
    return dt.replace(tzinfo=timezone.utc) if dt.tzinfo is None else dt


def mail_date(s):
    """mailctl 的 `date` 是 `Date:` 头原文（RFC 2822），不是 ISO ⇒ 单独解析。"""
    try:
        dt = email.utils.parsedate_to_datetime(s)
    except (TypeError, ValueError):
        return None
    if dt is None:
        return None
    return dt.replace(tzinfo=timezone.utc) if dt.tzinfo is None else dt


def is_after(value, since):
    dt = parse_iso(value)
    return bool(dt and dt >= since)


_LAST_HTTP = [0.0]


def _pace():
    gap = time.monotonic() - _LAST_HTTP[0]
    if gap < HTTP_PACE:
        time.sleep(HTTP_PACE - gap)
    _LAST_HTTP[0] = time.monotonic()


def http_json(url, token=None, header="PRIVATE-TOKEN", timeout=HTTP_TIMEOUT, token_prefix=""):
    """GET 一个 JSON 端点；HTTP 非 2xx 抛 RuntimeError（带状态码与响应片段）。"""
    _pace()
    h = {"User-Agent": UA, "Accept": "application/json"}
    if token:
        h[header] = token_prefix + token
    req = urllib.request.Request(url, headers=h)
    try:
        with urllib.request.urlopen(req, timeout=timeout) as r:
            return json.loads(r.read().decode("utf-8", "replace"))
    except urllib.error.HTTPError as e:
        fragment = e.read()[:200].decode("utf-8", "replace")
        raise RuntimeError("http %s: %s" % (e.code, fragment))
    except Exception as e:  # 网络/解析：面内记 error，不整体崩
        raise RuntimeError("%s: %s" % (type(e).__name__, e))


def http_bytes(url, timeout=HTTP_TIMEOUT, accept="*/*"):
    """GET 原始字节；返回 (http_code, body)。非 2xx 也返回状态码而不抛（lore 404 有意义）。"""
    _pace()
    req = urllib.request.Request(url, headers={"User-Agent": "git/2.53.0", "Accept": accept})
    try:
        with urllib.request.urlopen(req, timeout=timeout) as r:
            return r.getcode(), r.read()
    except urllib.error.HTTPError as e:
        return e.code, b""
    except Exception as e:
        raise RuntimeError("%s: %s" % (type(e).__name__, e))


def read_tokens_env():
    out = {}
    try:
        for line in TOKENS_ENV.read_text(encoding="utf-8", errors="replace").splitlines():
            line = line.strip()
            if not line or line.startswith("#") or "=" not in line:
                continue
            k, v = line.split("=", 1)
            out[k.strip()] = v.strip().strip('"').strip("'")
    except OSError:
        pass
    return out


def token_for(host, env_keys):
    """凭据查找：环境变量 → `~/.config/pi-auto/tokens.env` → secret-tool；返回 (token, source)。"""
    for k in env_keys:
        if os.environ.get(k):
            return os.environ[k], "env:" + k
    env = read_tokens_env()
    for k in env_keys:
        if env.get(k):
            return env[k], "tokens.env:" + k
    try:
        c = subprocess.run(["secret-tool", "lookup", "host", host], capture_output=True,
                           text=True, timeout=5)
        if c.returncode == 0 and c.stdout.strip():
            return c.stdout.strip(), "secret-tool"
    except Exception:
        pass
    return None, "none"


def load_fixture(fixture, face):
    if not fixture:
        return None
    path = pathlib.Path(fixture) / ("%s.json" % face)
    if not path.is_file():
        raise RuntimeError("fixture 缺文件: %s" % path)
    return json.loads(path.read_text(encoding="utf-8"))


def face_result(face):
    return {"face": face, "status": "ok", "errors": [], "notes": []}


def one_line(text, limit=300):
    return re.sub(r"\s+", " ", (text or "")).strip()[:limit]


# ---------------------------------------------------------------- 面 1：USTC 三箱
def _mailctl_module():
    spec = importlib.util.spec_from_file_location("_mailctl", MAILCTL)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def mailctl_rows(since):
    """调现成 mailctl 取三箱清单（复用，不重写 IMAP 搜索）。"""
    days = max(1, (now_utc() - since).days + 1)
    cmd = ["timeout", "-k", "5", str(MAILCTL_TIMEOUT), sys.executable, str(MAILCTL),
           "--json", "inbox", "--days", str(days), "--limit", "0", "--mailbox", "all"]
    c = subprocess.run(cmd, capture_output=True, text=True, timeout=MAILCTL_TIMEOUT + 15)
    if c.returncode != 0:
        raise RuntimeError("mailctl rc=%d: %s" % (c.returncode, one_line(c.stderr)))
    return json.loads(c.stdout), days


def fetch_to_cc(rows):
    """补 To/Cc：mailctl 的 JSON 没这两列，用它的凭据另开一条 IMAP 连接批量取头。"""
    mc = _mailctl_module()
    import imaplib

    pw = mc.get_pw_ustc()
    by_box = {}
    for r in rows:
        by_box.setdefault(r["mailbox"], []).append(str(r["id"]))
    M = imaplib.IMAP4_SSL(mc.USTC_HOST, mc.USTC_PORT, timeout=HTTP_TIMEOUT)
    out = {}
    try:
        M.login(mc.USTC_USER, pw)
        for box, seqs in by_box.items():
            typ, _ = M.select('"%s"' % box, readonly=True)
            if typ != "OK":
                raise RuntimeError("select %s -> %s" % (box, typ))
            typ, data = M.fetch(",".join(seqs).encode(),
                                "(BODY.PEEK[HEADER.FIELDS (TO CC)])")
            if typ != "OK":
                raise RuntimeError("fetch %s -> %s" % (box, typ))
            for item in data:
                if not isinstance(item, tuple):
                    continue
                m = re.match(rb"(\d+)", item[0] or b"")
                if not m:
                    continue
                msg = email.message_from_bytes(item[1])
                out[(box, m.group(1).decode())] = {
                    "to": email.utils.getaddresses([msg.get("To", "")]),
                    "cc": email.utils.getaddresses([msg.get("Cc", "")]),
                }
    finally:
        try:
            M.logout()
        except Exception:
            pass
    return out


def mail_addrs_has_self(addrs):
    low = {a.lower() for _, a in addrs if a}
    return any(s in low for s in SELF_ADDRS)


def classify_mail(rows, since):
    """窗口判定 = 投递面优先：传入的 rows 来自 mailctl 的 IMAP `SEARCH SINCE`（INTERNALDATE
    口径，按投递日期筛），所以**每一行都已是「窗内投递」**；本函数不再按 `Date:` 头丢行。
    `Date:` 头只作辅助注记（date_in_window / stale_date）：它由发件方自写，可以是旧日
    ——实例：aw88461 v3 通告 `Date:`=12-04、实际 12-08 12:55Z 才投递（r53 口径发现）。
    不直接改用 INTERNALDATE 的原因：mailctl 的 JSON 不带该字段（要另加一轮 IMAP FETCH），
    且 INTERNALDATE 是服务器本地时区、跨箱不可移植；`SINCE` 搜索本身就是投递面口径，复用即可。
    返回 (window, undated)：undated = `Date:` 读不懂的行（仍计入窗口，仅少一条辅助注记）。"""
    window, undated = [], []
    for r in rows:
        dt = mail_date(r.get("date", ""))
        if dt is None:
            dt = parse_iso(r.get("date", ""))
        to_cc = (r.get("to") or []) + (r.get("cc") or [])
        frm = email.utils.parseaddr(r.get("frm", ""))[1].lower()
        self_in = mail_addrs_has_self(to_cc)
        row = {
            "mailbox": r.get("mailbox", ""),
            "seq": r.get("id", ""),
            "date": r.get("date", ""),
            "frm": r.get("frm", ""),
            "subject": r.get("subject", ""),
            "message_id": r.get("message-id", ""),
            "from_self": frm in SELF_ADDRS,
            "self_in_to_cc": self_in,
            "actionable": bool(self_in and frm not in SELF_ADDRS),
        }
        if dt is None:
            row["date_in_window"] = None   # Date 读不懂：只凭投递面在窗内
            undated.append(r)
        else:
            row["date_in_window"] = dt >= since
            row["stale_date"] = dt < since  # Date: 早于窗口但投递在窗内（不再因此丢行）
        window.append(row)
    return window, undated


def collect_mail(since, fixture=None):
    res = face_result("mail")
    res["notes"].append("窗口 = 投递面优先（mailctl SINCE/INTERNALDATE 口径）；Date: 头仅作辅助注记"
                        "（date_in_window/stale_date），不再按它丢行；seq = mailctl id")
    fx = load_fixture(fixture, "mail")
    try:
        if fx is not None:
            rows = fx["rows"]
            to_cc = None
            res["to_cc_source"] = "fixture"
        else:
            rows, days = mailctl_rows(since)
            res["mailctl_days"] = days
            try:
                to_cc = fetch_to_cc(rows)
                res["to_cc_source"] = "imap-batch"
            except SystemExit as e:
                to_cc = None
                res["to_cc_source"] = "error: mailctl 凭据不可用 (exit %r)" % e.code
            except Exception as e:
                to_cc = None
                res["to_cc_source"] = "error: %s" % one_line(str(e))
        if to_cc is not None:
            for r in rows:
                hit = to_cc.get((r["mailbox"], str(r["id"])))
                r["to"] = (hit or {}).get("to", [])
                r["cc"] = (hit or {}).get("cc", [])
        window, undated = classify_mail(rows, since)
        res["rows_total"] = len(rows)
        res["window_count"] = len(window)
        res["window_by_mailbox"] = {}
        for r in window:
            res["window_by_mailbox"][r["mailbox"]] = res["window_by_mailbox"].get(r["mailbox"], 0) + 1
        res["sent_window_count"] = res["window_by_mailbox"].get("Sent Items", 0)
        res["actionable"] = [r for r in window if r["actionable"]]
        res["window"] = window
        res["undated_dropped"] = [{"mailbox": r.get("mailbox"), "seq": r.get("id"),
                                   "subject": r.get("subject", "")} for r in undated]
        if res["to_cc_source"] == "imap-batch" and undated:
            res["status"] = "partial"
        if res["to_cc_source"].startswith("error"):
            res["status"] = "error"
            res["errors"].append(res["to_cc_source"])
    except Exception as e:
        res["status"] = "error"
        res["errors"].append(one_line(str(e)))
    return res


# ---------------------------------------------------------------- 面 2-4：GitLab / GitHub 通用件
def _narrate(obj, kind):
    d = {
        "state": obj.get("state"),
        "updated_at": obj.get("updated_at"),
        "notes": obj.get("user_notes_count"),
        "title": obj.get("title"),
    }
    if kind == "merge_requests":
        hp = obj.get("head_pipeline") or {}
        d.update({
            "sha": obj.get("sha"),
            "draft": obj.get("draft"),
            "detailed_merge_status": obj.get("detailed_merge_status"),
            "source_branch": obj.get("source_branch"),
            "target_branch": obj.get("target_branch"),
            "pipeline_id": hp.get("id"),
            "pipeline_status": hp.get("status"),
        })
    return d


def _gitlab_group(api, group, token, since, res, label):
    """组级 `updated_after` 反查（r47 §2-(d)：必要但不单用，报告里要配阳性对照）。"""
    out = {}
    for kind in ("issues", "merge_requests"):
        try:
            url = "%s/groups/%s/%s?updated_after=%s&state=all&per_page=20" % (
                api, group, kind, urllib.parse.quote(iso(since), safe=""))
            items = http_json(url, token=token)
            out[kind] = {"count": len(items),
                         "items": [{"title": i.get("title"), "updated_at": i.get("updated_at"),
                                    "web_url": i.get("web_url")} for i in items]}
        except Exception as e:
            out[kind] = {"count": None, "items": []}
            res["errors"].append("%s group/%s: %s" % (label, kind, one_line(str(e))))
    return out


def _gitlab_objects(api, objects, token, since, res, label):
    """逐对象：**列表端点** `?iids[]=`（单对象端点间歇 406，见 r47 / PITFALLS 线）。"""
    out = {}
    for o in objects:
        name = o["name"]
        try:
            url = "%s/projects/%s/%s?iids[]=%s&per_page=1" % (
                api, o["project"], o["kind"], o["iid"])
            items = http_json(url, token=token)
            if not isinstance(items, list) or not items:
                raise RuntimeError("端点返回非数组或空列表: %r" % (items,))
            d = _narrate(items[0], o["kind"])
            if o["kind"] == "merge_requests":
                # 列表端点的 detailed_merge_status/head_pipeline 实测**不可信**（2026-12-08 A/B：
                # 同一 token 下列表返回 discussions_not_resolved/null，单端点返回 mergeable/1160461）
                # ⇒ 列表端点拿身份字段，可合性再取一次单端点；单端点 406 时只记错误、面内不算失败。
                try:
                    one = http_json("%s/projects/%s/merge_requests/%s" % (
                        api, o["project"], o["iid"]), token=token)
                    d["merge_status_single"] = {
                        "detailed_merge_status": one.get("detailed_merge_status"),
                        "blocking_discussions_resolved": one.get("blocking_discussions_resolved"),
                        "pipeline_id": (one.get("head_pipeline") or {}).get("id"),
                    }
                    d["endpoint_conflict"] = (
                        d["merge_status_single"]["detailed_merge_status"] != d["detailed_merge_status"])
                except Exception as e:
                    d["merge_status_single"] = {"error": one_line(str(e))}
            d["changed"] = is_after(d.get("updated_at"), since)
            out[name] = d
        except Exception as e:
            out[name] = {"error": one_line(str(e))}
            res["errors"].append("%s %s: %s" % (label, name, one_line(str(e))))
    return out


def _finish_status(res, tried):
    if not res["errors"]:
        res["status"] = "ok"
    elif len(res["errors"]) >= tried:
        res["status"] = "error"
    else:
        res["status"] = "partial"
    return res


# ---------------------------------------------------------------- 面 2：gitlab.gnome.org
def collect_gitlab(since, fixture=None):
    res = face_result("gitlab")
    res["notes"].append("单对象走列表端点 iids[]=；判 MR 可合性必须带 token（匿名读数不可用）")
    fx = load_fixture(fixture, "gitlab")
    if fx is not None:
        res["token_source"] = "fixture"
        res["group"] = fx["group"]
        res["objects"] = fx["objects"]
        return _finalize_objects(res, since)
    tok, src = token_for("gitlab.gnome.org", ["GITLAB_TOKEN_GNOME"])
    res["token_source"] = src
    if not tok:
        res["notes"].append("无 token：detailed_merge_status / head_pipeline 不可信（r47 §2-(a)）")
    res["group"] = _gitlab_group(GNOME_API, GNOME_GROUP, tok, since, res, "gnome")
    res["objects"] = _gitlab_objects(GNOME_API, GITLAB_OBJECTS, tok, since, res, "gnome")
    return _finish_status(_finalize_objects(res, since), 2 + len(GITLAB_OBJECTS))


def _finalize_objects(res, since):
    for d in res["objects"].values():
        if "error" in d:
            continue
        d["changed"] = is_after(d.get("updated_at"), since)
    res["changed"] = sorted(k for k, d in res["objects"].items() if d.get("changed"))
    res["object_count"] = len(res["objects"])
    return res


# ---------------------------------------------------------------- 面 3：salsa.debian.org
def collect_salsa(since, fixture=None):
    res = face_result("salsa")
    res["notes"].append("组级 + 逐对象 issues（qcom-linux#61/#62、packaging-tools#3）")
    fx = load_fixture(fixture, "salsa")
    if fx is not None:
        res["token_source"] = "fixture"
        res["group"] = fx["group"]
        res["objects"] = fx["objects"]
        return _finalize_objects(res, since)
    tok, src = token_for("salsa.debian.org", ["GITLAB_TOKEN_SALSA"])
    res["token_source"] = src
    res["group"] = _gitlab_group(SALSA_API, SALSA_GROUP, tok, since, res, "salsa")
    res["objects"] = _gitlab_objects(SALSA_API, SALSA_OBJECTS, tok, since, res, "salsa")
    return _finish_status(_finalize_objects(res, since), 2 + len(SALSA_OBJECTS))


# ---------------------------------------------------------------- 面 4：gitlab.com + GitHub
def collect_forge(since, fixture=None):
    res = face_result("forge")
    res["notes"].append("gitlab.com mobian1 + ATL；GitHub droidloom / hexagonrpc（末条评论另取一次）")
    fx = load_fixture(fixture, "forge")
    if fx is not None:
        res["token_source"] = "fixture"
        res["gitlab_group"] = fx["gitlab_group"]
        res["gitlab_objects"] = fx["gitlab_objects"]
        res["github"] = fx["github"]
        return _finalize_forge(res, since)
    com_tok, com_src = token_for("gitlab.com", ["GITLAB_TOKEN_COM"])
    gh_tok, gh_src = token_for("github.com", ["GH_TOKEN", "GITHUB_TOKEN"])
    res["token_source"] = {"gitlab.com": com_src, "github.com": gh_src}
    res["gitlab_group"] = _gitlab_group(COM_API, COM_GROUP, com_tok, since, res, "gitlab.com")
    res["gitlab_objects"] = _gitlab_objects(COM_API, COM_OBJECTS, com_tok, since, res, "gitlab.com")
    res["github"] = {}
    for o in GITHUB_OBJECTS:
        name = o["name"]
        try:
            url = "%s/repos/%s/issues/%s" % (GITHUB_API, o["repo"], o["number"])
            d = http_json(url, token=gh_tok, header="Authorization", token_prefix="Bearer ")
            item = {"state": d.get("state"), "comments": d.get("comments"),
                    "updated_at": d.get("updated_at"), "title": d.get("title")}
            if d.get("comments"):
                cur = http_json("%s/repos/%s/issues/%s/comments?per_page=100" % (
                    GITHUB_API, o["repo"], o["number"]),
                    token=gh_tok, header="Authorization", token_prefix="Bearer ")
                if cur:
                    item["last_comment"] = {"user": (cur[-1].get("user") or {}).get("login"),
                                            "created_at": cur[-1].get("created_at")}
            item["changed"] = is_after(item.get("updated_at"), since)
            res["github"][name] = item
        except Exception as e:
            res["github"][name] = {"error": one_line(str(e))}
            res["errors"].append("github %s: %s" % (name, one_line(str(e))))
    return _finish_status(_finalize_forge(res, since),
                          2 + len(COM_OBJECTS) + len(GITHUB_OBJECTS))


def _finalize_forge(res, since):
    for d in res["gitlab_objects"].values():
        if "error" in d:
            continue
        d["changed"] = is_after(d.get("updated_at"), since)
    res["changed"] = sorted(
        [k for k, d in res["gitlab_objects"].items() if d.get("changed")] +
        [k for k, d in res["github"].items() if d.get("changed")])
    return res


# ---------------------------------------------------------------- 面 5：lore 在飞线程
LORE_URL = "https://lore.kernel.org/all/%s/t.mbox.gz"


def read_lore_watch(path=LORE_WATCH):
    """读 `versions/lore-watch.tsv`（表头 name<TAB>msgid<TAB>last_bytes）。"""
    if not path.is_file():
        raise RuntimeError("缺 %s" % path)
    rows = []
    for lineno, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        if not line.strip() or line.lstrip().startswith("#"):
            continue
        parts = line.split("\t")
        if parts[0].strip() == "name":
            continue
        if len(parts) < 3:
            raise RuntimeError("lore-watch.tsv 第 %d 行列数不足: %r" % (lineno, line))
        rows.append({"name": parts[0].strip(),
                     "msgid": parts[1].strip().strip("<>"),
                     "last_bytes": int(parts[2].strip())})
    if not rows:
        raise RuntimeError("lore-watch.tsv 无数据行")
    return rows


def lore_delta(last_bytes, observed):
    """字节数变化（None = 没取到，不算新件）。"""
    return None if observed is None else observed - int(last_bytes)


def collect_lore(since, fixture=None):
    res = face_result("lore")
    res["notes"].append("只看 /t.mbox.gz 字节数（gzip ⇒ 不解压，msgs=0 是已知假象）；UA=git/2.53.0")
    fx = load_fixture(fixture, "lore")
    try:
        watch = fx["watch"] if fx is not None else read_lore_watch()
        res["watch_file"] = None if fx is not None else str(LORE_WATCH.relative_to(REPO))
        rows = []
        for w in watch:
            http_code = w.get("http") if fx is not None else None
            observed = w.get("bytes") if fx is not None else None
            if fx is None:
                try:
                    http_code, body = http_bytes(LORE_URL % w["msgid"])
                    observed = len(body) if http_code == 200 else None
                except Exception as e:
                    observed = None
                    res["errors"].append("%s: %s" % (w["name"], one_line(str(e))))
                if http_code != 200:
                    res["errors"].append("%s: http %s" % (w["name"], http_code))
            delta = lore_delta(w["last_bytes"], observed)
            rows.append({"name": w["name"], "msgid": w["msgid"],
                         "last_bytes": int(w["last_bytes"]),
                         "http": http_code, "bytes": observed, "delta": delta,
                         "new": bool(delta is not None and delta > 0)})
        res["rows"] = rows
        res["thread_count"] = len(rows)
        res["new_items"] = [r["name"] for r in rows if r["new"]]
        res["shrunk_items"] = [r["name"] for r in rows if r["delta"] is not None and r["delta"] < 0]
        _finish_status(res, len(rows))
    except Exception as e:
        res["status"] = "error"
        res["errors"].append(one_line(str(e)))
    return res


# ---------------------------------------------------------------- 面 6：bot-review 全树
BOTREVIEW_SUMMARY = "小结："
BOTREVIEW_RC = {0: "ok", 1: "attention", 2: "incomplete", 3: "attention"}


def _last_summary(text):
    hits = [l.strip() for l in (text or "").splitlines() if l.strip().startswith(BOTREVIEW_SUMMARY)]
    return hits[-1] if hits else ""


def collect_botreview(since, fixture=None, net=False, timeout=BOTREVIEW_TIMEOUT):
    res = face_result("botreview")
    res["notes"].append("rc 原样带出：0=全绿 1=未处理 High 3=未处理 Medium/Low 2=扫描不完整")
    res["notes"].append("sent-mids 归属缓存用临时副本：bot-review-check.py 会追加写它，不能污染仓内台账")
    fx = load_fixture(fixture, "botreview")
    if fx is not None:
        res.update({"mode": "fixture", "rc": fx["rc"], "summary": fx["summary"],
                    "status": BOTREVIEW_RC.get(fx["rc"], "error")})
        return res
    tmpdir = tempfile.mkdtemp(prefix="comm-monitor-br-")
    sent_mids = pathlib.Path(tmpdir) / "sent-mids.tsv"
    src_mids = REPO / "versions" / "bot-review-sent-mids.tsv"
    if src_mids.is_file():
        shutil.copyfile(src_mids, sent_mids)
    cmd = ["timeout", "-k", "5", str(timeout), sys.executable, str(BOTREVIEW),
           "--series-dir", "patches/upstream",
           "--done-ledger", "versions/bot-review-handled.tsv",
           "--sent-mids", str(sent_mids),
           "--cache", str(BOTREVIEW_CACHE)]
    cmd += ["--cache-ttl", "1800"] if net else ["--offline"]
    res["mode"] = "net" if net else "cache"
    started = time.monotonic()
    try:
        c = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout + 10)
        res["rc"] = c.returncode
        res["summary"] = _last_summary(c.stderr) or _last_summary(c.stdout)
        res["status"] = BOTREVIEW_RC.get(c.returncode, "error")
        if c.returncode not in BOTREVIEW_RC:
            res["errors"].append("bot-review rc=%d: %s" % (c.returncode, one_line(c.stderr, 200)))
        if not res["summary"]:
            res["errors"].append("没解析到末行小结")
            res["status"] = "error"
    except subprocess.TimeoutExpired:
        res["rc"] = None
        res["status"] = "error"
        res["errors"].append("超时（%d s）：冷扫 ≈4 min，单跑 scripts/bot-review-check.py 或 --botreview-net" % timeout)
    except Exception as e:
        res["rc"] = None
        res["status"] = "error"
        res["errors"].append(one_line(str(e)))
    finally:
        shutil.rmtree(tmpdir, ignore_errors=True)
    res["seconds"] = round(time.monotonic() - started, 1)
    return res


# ---------------------------------------------------------------- 面 7：fd.o wayland-protocols #343
# 只读面：只读 #343 的 issue 元数据与 notes（REST GET 带 PAT；无 PAT 回退匿名 GraphQL GET）。
# REST notes 匿名 401，但 GraphQL GET 匿名 200（口径见 archive/20261219-reports-old/wayland-343-raof-challenge-20261203.md）。

def _fdowp_rest(token):
    base = "%s/projects/%s/issues/%s" % (FDO_API, FDOWP_PROJECT, FDOWP_IID)
    issue = http_json(base, token=token, timeout=FDOWP_TIMEOUT)
    notes = []
    page = 1
    while True:
        batch = http_json("%s/notes?per_page=100&sort=asc&page=%d" % (base, page),
                          token=token, timeout=FDOWP_TIMEOUT)
        if not isinstance(batch, list):
            raise RuntimeError("notes 端点返回非数组: %r" % (batch,))
        notes.extend(batch)
        if len(batch) < 100 or page >= 5:
            break
        page += 1
    return issue, notes


def _fdowp_graphql(token):
    url = FDO_GRAPHQL + "?" + urllib.parse.urlencode({"query": FDOWP_GQL})
    d = http_json(url, token=token, header="Authorization", token_prefix="Bearer ",
                  timeout=FDOWP_TIMEOUT)
    if d.get("errors"):
        raise RuntimeError("graphql: %s" % one_line(json.dumps(d["errors"], ensure_ascii=False)))
    try:
        w = d["data"]["project"]["workItems"]["nodes"][0]
    except (KeyError, IndexError, TypeError):
        raise RuntimeError("graphql 响应缺 data.project.workItems.nodes[0]")
    raw_notes = []
    for wd in w.get("widgets") or []:
        for disc in ((wd or {}).get("discussions") or {}).get("nodes") or []:
            raw_notes.extend(((disc or {}).get("notes") or {}).get("nodes") or [])
    issue = {"iid": w.get("iid"), "title": w.get("title"), "state": w.get("state"),
             "updated_at": w.get("updatedAt")}
    notes = [{"id": n.get("id"), "author": n.get("author"),
              "created_at": n.get("createdAt"), "system": n.get("system"),
              "body": n.get("body")} for n in raw_notes]
    return issue, notes


def _fdowp_live(res):
    tok, src = token_for("gitlab.freedesktop.org", ["GITLAB_TOKEN_FREEDESKTOP"])
    res["token_source"] = src
    errors = []
    if tok:
        try:
            issue, notes = _fdowp_rest(tok)
            res["source"] = "rest-v4+pat"
            return issue, notes
        except Exception as e:
            errors.append("REST(PAT): %s" % one_line(str(e)))
    try:
        issue, notes = _fdowp_graphql(tok)
        res["source"] = "graphql-get" + ("+pat" if tok else "-anon")
        if errors:
            res["notes"].append("REST 失败已回退 GraphQL GET: %s" % errors[0])
        return issue, notes
    except Exception as e:
        errors.append("GraphQL: %s" % one_line(str(e)))
        raise RuntimeError("; ".join(errors))


def _fdowp_issue(raw):
    return {"iid": raw.get("iid"), "title": raw.get("title"),
            "state": (raw.get("state") or "").lower(),
            "updated_at": raw.get("updated_at") or raw.get("updatedAt"),
            "user_notes_count": raw.get("user_notes_count")}


def _fdowp_notes(raw_notes):
    out, seen = [], set()
    for n in raw_notes:
        nid = n.get("id")
        if isinstance(nid, str) and "/" in nid:
            m = re.search(r"(\d+)$", nid)
            nid = int(m.group(1)) if m else nid
        if nid in seen:
            continue
        seen.add(nid)
        author = n.get("author")
        if isinstance(author, dict):
            author = author.get("username")
        out.append({"id": nid, "author": author,
                    "created_at": n.get("created_at") or n.get("createdAt"),
                    "system": bool(n.get("system")),
                    "body_head": one_line(n.get("body"), 200)})
    out.sort(key=lambda n: n.get("created_at") or "")
    return out


def collect_fdowp(since, fixture=None):
    res = face_result("fdowp")
    res["notes"].append("fd.o wayland/wayland-protocols #343（项目 2891）：有 PAT 走 REST v4 GET，"
                        "无 PAT 回退匿名 GraphQL GET；只读，不发任何东西")
    try:
        fx = load_fixture(fixture, "fdowp")
        if fx is not None:
            res["token_source"] = "fixture"
            res["source"] = "fixture"
            issue_raw, notes_raw = fx["issue"], fx["notes"]
        else:
            issue_raw, notes_raw = _fdowp_live(res)
        issue = _fdowp_issue(issue_raw)
        notes = _fdowp_notes(notes_raw)
        if not notes:
            raise RuntimeError("notes 为空（0 条）—— 不静默当 0，按 error")
        human = [n for n in notes if not n["system"]]
        if not human:
            raise RuntimeError("只有 system note（%d 条），无人类 note" % len(notes))
        res["issue"] = issue
        res["total_notes"] = len(notes)
        res["system_notes"] = len(notes) - len(human)
        res["human_notes"] = len(human)
        res["last_note"] = {k: human[-1][k] for k in ("id", "author", "created_at")}
        res["new_notes"] = [{"id": n["id"], "author": n["author"],
                             "created_at": n["created_at"]}
                            for n in human if is_after(n["created_at"], since)]
        res["changed"] = bool(res["new_notes"]) or is_after(issue.get("updated_at"), since)
        res["items"] = notes
        res["status"] = "ok"
    except Exception as e:
        res["status"] = "error"
        res["errors"].append(one_line(str(e)))
    return res


# ==== collectors-end ====


def collect_faces(since, fixture=None, botreview_net=False, botreview_timeout=BOTREVIEW_TIMEOUT):
    out = {}
    for face in FACES:
        try:
            if face == "botreview":
                out[face] = collect_botreview(since, fixture=fixture, net=botreview_net,
                                              timeout=botreview_timeout)
            else:
                out[face] = {
                    "mail": collect_mail,
                    "gitlab": collect_gitlab,
                    "salsa": collect_salsa,
                    "forge": collect_forge,
                    "lore": collect_lore,
                    "fdowp": collect_fdowp,
                }[face](since, fixture=fixture)
        except Exception as e:  # 兜底：任何未预料异常也只污染该面（整脚本仍返 0）
            r = face_result(face)
            r["status"] = "error"
            r["errors"].append(one_line(str(e)))
            out[face] = r
    return out


def run(since, fixture=None, botreview_net=False, botreview_timeout=BOTREVIEW_TIMEOUT):
    return {
        "tool": "comm-monitor",
        "since": iso(since),
        "generated_at": iso(now_utc()),
        "fixture": fixture or None,
        "faces": collect_faces(since, fixture=fixture, botreview_net=botreview_net,
                               botreview_timeout=botreview_timeout),
    }


# ---------------------------------------------------------------- 报告骨架
FACE_LABEL = {
    "mail": "面 1 USTC 三箱",
    "gitlab": "面 2 gitlab.gnome.org",
    "salsa": "面 3 salsa.debian.org",
    "forge": "面 4 gitlab.com / GitHub",
    "lore": "面 5 lore 在飞线程",
    "botreview": "面 6 bot-review 全树",
    "fdowp": "面 7 fd.o wayland-protocols #343",
}


def face_digest(face, r):
    """§0 表的一行读数（只陈述，不判读）。"""
    if face == "mail":
        return "窗内 %s（%s），Sent %s，我方在 To/Cc 可动作 %s，To/Cc=%s" % (
            r.get("window_count"), r.get("window_by_mailbox"), r.get("sent_window_count"),
            len(r.get("actionable") or []), r.get("to_cc_source"))
    if face in ("gitlab", "salsa"):
        g = r.get("group") or {}
        return "%s 对象，changed=%s；组级 issues/MRs=%s/%s；token=%s" % (
            r.get("object_count"), r.get("changed"),
            (g.get("issues") or {}).get("count"), (g.get("merge_requests") or {}).get("count"),
            r.get("token_source"))
    if face == "forge":
        g = r.get("gitlab_group") or {}
        return "%s gitlab 对象 + %s GitHub 对象，changed=%s；mobian1 issues/MRs=%s/%s" % (
            len(r.get("gitlab_objects") or {}), len(r.get("github") or {}), r.get("changed"),
            (g.get("issues") or {}).get("count"), (g.get("merge_requests") or {}).get("count"))
    if face == "lore":
        return "%s 线程，新件 %s，缩水 %s" % (
            r.get("thread_count"), r.get("new_items"), r.get("shrunk_items"))
    if face == "botreview":
        return "rc=%s（%s），%s" % (r.get("rc"), r.get("mode"), r.get("summary") or "（无小结）")
    if face == "fdowp":
        ln = r.get("last_note") or {}
        return "#343 notes=%s（human %s / system %s），窗内新 note %s，末条=%s@%s" % (
            r.get("total_notes"), r.get("human_notes"), r.get("system_notes"),
            [n.get("id") for n in (r.get("new_notes") or [])],
            ln.get("created_at"), ln.get("author"))
    return ""


def render_report(doc):
    out = []
    out.append("# D10 通信巡检 — 机械读数骨架（%s 现查；窗口 since `%s`）" % (
        doc["generated_at"], doc["since"]))
    out.append("")
    out.append("> 本文件由 `scripts/comm-monitor.py` 生成：**只有读数与原始字段，结论判断归 agent**。")
    if doc.get("fixture"):
        out.append("> `--fixture %s`：离线读数，不是现网。" % doc["fixture"])
    out.append("")
    out.append("## 0. 一页读数表")
    out.append("")
    out.append("| 面 | status | 读数 |")
    out.append("|---|---|---|")
    for face in FACES:
        r = doc["faces"][face]
        out.append("| %s | `%s` | %s |" % (FACE_LABEL[face], r.get("status"),
                                          face_digest(face, r).replace("|", "\\|")))
    out.append("")
    out.append("## 1. 逐面原始字段")
    out.append("")
    for face in FACES:
        out.append("### %s（`%s`）" % (FACE_LABEL[face], face))
        out.append("")
        r = doc["faces"][face]
        if r.get("errors"):
            out.append("errors：")
            for e in r["errors"]:
                out.append("- %s" % e)
            out.append("")
        out.append("```json")
        out.append(json.dumps(r, ensure_ascii=False, indent=1))
        out.append("```")
        out.append("")
    return "\n".join(out) + "\n"


# ---------------------------------------------------------------- 自检（离线）
SELFTEST_SINCE = "2026-12-07T04:10:19Z"


def _selftest_fixtures():
    """七面 fixture：形状与真实 collector 的输入一致（mail 的 to/cc 已是地址对列表）。"""
    return {
        "mail": {"rows": [
            {"mailbox": "INBOX", "id": "100", "date": "Mon, 07 Dec 2026 04:18:14 +0000",
             "frm": "linux-fsdevel+help@vger.kernel.org", "subject": "Confirm subscription",
             "message-id": "<a@b>", "to": [["", "xiaqinghuan@mail.ustc.edu.cn"]], "cc": []},
            {"mailbox": "INBOX", "id": "101", "date": "Mon, 07 Dec 2026 03:00:00 +0000",
             "frm": "old@example.org", "subject": "before window", "message-id": "<c@d>",
             "to": [["", "xiaqinghuan@mail.ustc.edu.cn"]], "cc": []},
            {"mailbox": "INBOX", "id": "102", "date": "Mon, 07 Dec 2026 05:00:00 +0000",
             "frm": "list@vger.kernel.org", "subject": "third-party thread", "message-id": "<e@f>",
             "to": [["", "marcel@example.org"]], "cc": [["", "lkml@vger.kernel.org"]]},
            {"mailbox": "Sent Items", "id": "7", "date": "Mon, 07 Dec 2026 05:22:24 +0000",
             "frm": "xiaqinghuan@mail.ustc.edu.cn", "subject": "[PATCH v4] x", "message-id": "<g@h>",
             "to": [["", "marcel@example.org"]], "cc": []},
        ]},
        "gitlab": {"group": {"issues": {"count": 0, "items": []},
                             "merge_requests": {"count": 0, "items": []}},
                   "objects": {
                       "phosh!2018": {"state": "opened", "updated_at": "2026-12-07T03:51:13.524Z",
                                      "notes": 0, "title": "t", "detailed_merge_status": "mergeable"},
                       "phosh#1165": {"state": "opened", "updated_at": "2026-12-07T05:00:00.000Z",
                                      "notes": 6, "title": "t"},
                       "phosh#1329": {"state": "opened", "updated_at": "2026-12-03T05:01:19.560Z",
                                      "notes": 8, "title": "t"},
                       "phoc#125": {"state": "opened", "updated_at": "2026-11-28T09:42:12.077Z",
                                    "notes": 13, "title": "t"},
                       "phoc!829": {"state": "opened", "updated_at": "2026-11-28T09:42:08.756Z",
                                    "notes": 2, "title": "t"},
                       "stevia!348": {"state": "merged", "updated_at": "2026-12-04T07:46:39.853Z",
                                      "notes": 1, "title": "t"},
                       "gmobile!131": {"state": "merged", "updated_at": "2026-11-30T14:52:41.922Z",
                                       "notes": 7, "title": "t"},
                       "p-m-s#26": {"state": "opened", "updated_at": "2026-11-30T23:48:37.802Z",
                                    "notes": 9, "title": "t"},
                       "p-m-s#143": {"state": "closed", "updated_at": "2026-11-30T14:49:53.282Z",
                                     "notes": 1, "title": "t"},
                   }},
        "salsa": {"group": {"issues": {"count": 0, "items": []},
                            "merge_requests": {"count": 0, "items": []}},
                  "objects": {
                      "qcom-linux#61": {"state": "opened", "updated_at": "2026-12-03T03:18:25.977Z",
                                        "notes": 2, "title": "t"},
                      "qcom-linux#62": {"state": "opened", "updated_at": "2026-12-03T13:05:18.129Z",
                                        "notes": 2, "title": "t"},
                      "packaging-tools#3": {"state": "opened", "updated_at": "2026-12-04T04:07:10.188Z",
                                            "notes": 0, "title": "t"},
                  }},
        "forge": {"gitlab_group": {"issues": {"count": 0, "items": []},
                                   "merge_requests": {"count": 0, "items": []}},
                  "gitlab_objects": {
                      "droid-juicer!46": {"state": "opened", "updated_at": "2026-12-03T13:57:37.646Z",
                                          "notes": 1, "title": "t"},
                      "ATL!368": {"state": "opened", "updated_at": "2026-12-06T11:13:24.795Z",
                                  "notes": 0, "title": "t"},
                      "ATL!369": {"state": "opened", "updated_at": "2026-12-06T11:19:34.116Z",
                                  "notes": 0, "title": "t"},
                  },
                  "github": {
                      "droidloom#106": {"state": "open", "comments": 1, "updated_at": "2026-12-07T12:15:50Z",
                                        "title": "t", "last_comment": {"user": "xiaquwan1001",
                                                                       "created_at": "2026-12-07T12:15:50Z"}},
                      "hexagonrpc#31": {"state": "open", "comments": 0, "updated_at": "2026-11-29T00:26:47Z",
                                        "title": "t"},
                  }},
        "lore": {"watch": [
            {"name": "wcn7861-v2", "msgid": "20261205050048.2994538-1-x@mail.ustc.edu.cn",
             "last_bytes": 23527, "http": 200, "bytes": 23527},
            {"name": "m8-mdss-v6", "msgid": "20261202090933.3989092-1-x@mail.ustc.edu.cn",
             "last_bytes": 11802, "http": 200, "bytes": 11802},
            {"name": "elden-dts-v10", "msgid": "20261126052057.1544590-1-x@mail.ustc.edu.cn",
             "last_bytes": 14092, "http": 200, "bytes": 14092},
            {"name": "elden-dts-v10-delta", "msgid": "20261206140441.3420706-1-x@mail.ustc.edu.cn",
             "last_bytes": 8079, "http": 200, "bytes": 8079},
            {"name": "m11-pstore-v1", "msgid": "20261116040049.434247-1-x@mail.ustc.edu.cn",
             "last_bytes": 11276, "http": 200, "bytes": 11276},
            {"name": "battmgr-a2-v3", "msgid": "179591275081.1950356.3705166610865085128@mail.ustc.edu.cn",
             "last_bytes": 135325, "http": 200, "bytes": 135325},
            {"name": "m2-p3-dpu-gamma-v2", "msgid": "20261117052046.32092-1-x@mail.ustc.edu.cn",
             "last_bytes": 5628, "http": 200, "bytes": 5628},
        ]},
        "botreview": {"rc": 3,
                      "summary": "小结：71 个目标，未核 0，未投递 23（自述没投过，不计入未核），"
                                 "机器人结论 129 条（未处理 3：High 0 / Medium 3 / Low 0）"},
        "fdowp": {"issue": {"iid": "343", "title": "t", "state": "opened",
                            "updated_at": "2026-12-08T20:18:36.000Z", "user_notes_count": 3},
                  "notes": [
                      {"id": 1, "author": {"username": "agx"},
                       "created_at": "2026-11-30T07:52:53Z", "system": False, "body": "a"},
                      {"id": 4, "author": {"username": "xuqianhui"},
                       "created_at": "2026-12-04T06:31:08Z", "system": True,
                       "body": "changed the description"},
                      {"id": 2, "author": {"username": "xuqianhui"},
                       "created_at": "2026-12-04T09:11:15Z", "system": False, "body": "b"},
                      {"id": 3, "author": {"username": "FredFunk"},
                       "created_at": "2026-12-08T20:18:36Z", "system": False, "body": "c"},
                  ]},
    }


def _write_fixtures(dst, fixtures):
    for face, data in fixtures.items():
        pathlib.Path(dst, "%s.json" % face).write_text(
            json.dumps(data, ensure_ascii=False, indent=1), encoding="utf-8")


def _cli_json(fixture_dir, since=SELFTEST_SINCE):
    cmd = [sys.executable, str(REPO / "scripts" / "comm-monitor.py"),
           "--since", since, "--fixture", str(fixture_dir), "--json"]
    c = subprocess.run(cmd, capture_output=True, text=True, timeout=60)
    return c.returncode, c.stdout, c.stderr


def run_selftest():
    import tempfile

    since = parse_iso(SELFTEST_SINCE)
    results = []

    def t(name, ok, note=""):
        results.append((name, bool(ok), note))

    fixtures = _selftest_fixtures()
    with tempfile.TemporaryDirectory(prefix="comm-monitor-fx-") as tmp:
        _write_fixtures(tmp, fixtures)
        doc = run(since, fixture=tmp)
        faces = doc["faces"]

        # ① 七面齐全且 fixture 下都 ok（collector 各自 try/except 的分母）；
        #    fdowp 同条带上 #343 阳性读数（notes 4 = human 3 / system 1，窗内新 note=[3 FredFunk]，末条=newest）
        fd = faces["fdowp"]
        t("① 七面齐全且没有被判 error（botreview rc=3=attention）；fdowp #343 notes 4"
          "（human 3/system 1），窗内新=[3 FredFunk]，末条=newest",
          [f for f in FACES if f in faces] == list(FACES)
          and all(faces[f]["status"] != "error" for f in FACES)
          and fd["total_notes"] == 4 and fd["human_notes"] == 3
          and fd["system_notes"] == 1 and fd["last_note"]["author"] == "FredFunk"
          and [n["id"] for n in fd["new_notes"]] == [3] and fd["changed"] is True,
          "statuses=%r fdowp total=%s human=%s last=%r new=%r" % (
              {f: faces[f]["status"] for f in FACES},
              fd.get("total_notes"), fd.get("human_notes"), fd.get("last_note"),
              [n.get("id") for n in (fd.get("new_notes") or [])]))

        # ② mail：「我方在 To/Cc」判读（阳性 1 条）+ 投递面优先阴性：
        # seq101 的 Date 早于窗口（旧判据会丢它）但投递在窗内 ⇒ 新判据必须计入且标 stale_date
        m = faces["mail"]
        stale101 = [r for r in m["window"] if r["seq"] == "101"]
        t("② mail 窗口 4 封（投递面优先：seq101 Date 旧仍计入）/ 可动作 2（100+101 都 To 我）/ Sent 1",
          m["window_count"] == 4 and [a["seq"] for a in m["actionable"]] == ["100", "101"]
          and m["actionable"][0]["seq"] == "100" and m["sent_window_count"] == 1
          and len(stale101) == 1 and stale101[0].get("stale_date") is True
          and stale101[0].get("date_in_window") is False,
          "window=%s actionable=%s sent=%s stale101=%r" % (m["window_count"],
                                               [a["seq"] for a in m["actionable"]],
                                               m["sent_window_count"], stale101))

        # ③ gitlab：对象数 = 常量长度，changed 只认 updated_at ≥ since
        g = faces["gitlab"]
        t("③ gitlab 对象数=len(GITLAB_OBJECTS) 且 changed=[phosh#1165]",
          g["object_count"] == len(GITLAB_OBJECTS) and g["changed"] == ["phosh#1165"],
          "count=%s changed=%s" % (g["object_count"], g["changed"]))

        # ④ lore：7 条基线全部「无新件」
        l = faces["lore"]
        t("④ lore 7 线程、new_items=[]（字节数相同 = 零新件）",
          l["thread_count"] == 7 and l["new_items"] == [] and l["shrunk_items"] == [],
          "new=%s" % l["new_items"])

        # ⑤ botreview：rc 原样带出 + 末行小结解析
        b = faces["botreview"]
        t("⑤ botreview rc=3 原样带出且解析到「未处理 3」",
          b["rc"] == 3 and "未处理 3" in b["summary"] and b["status"] == "attention",
          "rc=%r status=%s" % (b["rc"], b["status"]))

        # ⑥ 报告骨架：§0 表七行 + 逐面原始字段（JSON 块可解析）
        rep = render_report(doc)
        t("⑥ 报告骨架含 §0 七行 + 七面 json 块",
          all(("| %s |" % FACE_LABEL[f]) in rep for f in FACES)
          and rep.count("```json") == len(FACES),
          "len=%d" % len(rep))

        # 阴性对照 1：lore last_bytes 改不同值 ⇒ 必须报「有新件」（字节被改的是观察值）
        neg1 = json.loads(json.dumps(fixtures))
        neg1["lore"]["watch"][0]["bytes"] += 7
        with tempfile.TemporaryDirectory(prefix="comm-monitor-neg1-") as tmp1:
            _write_fixtures(tmp1, neg1)
            rc1, out1, err1 = _cli_json(tmp1)
            try:
                d1 = json.loads(out1)
            except ValueError:
                d1 = {"faces": {}}
            row0 = (d1["faces"].get("lore", {}).get("rows") or [{}])[0]
            t("阴性1 lore 字节 +7 ⇒ new_items 命中且 delta=7（rc 仍 0）",
              rc1 == 0 and d1["faces"]["lore"]["new_items"] == ["wcn7861-v2"]
              and row0.get("delta") == 7,
              "rc=%d new=%r delta=%r %s" % (rc1, d1["faces"].get("lore", {}).get("new_items"),
                                            row0.get("delta"), one_line(err1, 120)))

        # 阴性对照 2：某面 {"status":"error"} ⇒ rc=0，该面 error，其余面不受污染；
        #   同时把 fdowp notes 置空 ⇒ 必须 status=error 且 errors 非空（不得静默 0 note 假绿）
        neg2 = json.loads(json.dumps(fixtures))
        neg2["gitlab"] = {"status": "error"}
        neg2["fdowp"]["notes"] = []
        with tempfile.TemporaryDirectory(prefix="comm-monitor-neg2-") as tmp2:
            _write_fixtures(tmp2, neg2)
            rc2, out2, err2 = _cli_json(tmp2)
            try:
                d2 = json.loads(out2)
            except ValueError:
                d2 = {"faces": {}}
            st2 = {f: d2["faces"].get(f, {}).get("status") for f in FACES}
            fd2 = d2["faces"].get("fdowp", {})
            t("阴性2 单面 error 只污染该面 + fdowp 空 notes ⇒ status=error（不得静默 0 假绿；rc 仍 0）",
              rc2 == 0 and st2["gitlab"] == "error"
              and all(st2[f] != "error" for f in FACES if f not in ("gitlab", "fdowp"))
              and fd2.get("status") == "error" and bool(fd2.get("errors"))
              and fd2.get("total_notes") is None,
              "rc=%d statuses=%r fdowp_errors=%r %s" % (
                  rc2, st2, fd2.get("errors"), one_line(err2, 120)))

    fails = 0
    for name, ok, note in results:
        print("[%s] %s%s" % ("PASS" if ok else "FAIL", name, (" — " + note) if note else ""))
        fails += 0 if ok else 1
    print("selftest: %d/%d 通过" % (len(results) - fails, len(results)))
    return 1 if fails else 0


def main():
    ap = argparse.ArgumentParser(prog="comm-monitor.py",
                                 description="D10 七面通信巡检机械读数器（只读）")
    ap.add_argument("--since", help="窗口起点 ISO8601 UTC，如 2026-12-07T04:10:19Z")
    ap.add_argument("--json", action="store_true", help="stdout 打成一份 JSON")
    ap.add_argument("--report", metavar="PATH", help="写报告骨架（§0 表 + 逐面原始字段）")
    ap.add_argument("--fixture", metavar="DIR", help="离线：读 DIR/<face>.json")
    ap.add_argument("--selftest", action="store_true", help="离线自检（临时 fixture + 断言 + 阴性对照）")
    ap.add_argument("--botreview-net", action="store_true",
                    help="botreview 面联网（默认 --offline 读缓存；冷扫 ≈4 min，见 --botreview-timeout）")
    ap.add_argument("--botreview-timeout", type=int, default=BOTREVIEW_TIMEOUT,
                    metavar="SEC", help="botreview 面墙钟上限（默认 %d）" % BOTREVIEW_TIMEOUT)
    a = ap.parse_args()

    if a.selftest:
        sys.exit(run_selftest())
    if not a.since:
        ap.error("--since 必填（或 --selftest）")
    since = parse_iso(a.since)
    if since is None:
        ap.error("--since 解析不了: %r" % a.since)

    doc = run(since, fixture=a.fixture, botreview_net=a.botreview_net,
              botreview_timeout=a.botreview_timeout)
    if a.report:
        pathlib.Path(a.report).write_text(render_report(doc), encoding="utf-8")
    print(json.dumps(doc, ensure_ascii=False, indent=1) if a.json else render_report(doc))


if __name__ == "__main__":
    main()
