#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""upstream-watch.py — 全仓上游修复跟进清单（upstream-watch.tsv）只读扫描器。

用途：
  读 upstream/versions/upstream-watch.tsv（人工维护的声明式清单），对 provider=gitlab 的条目
  做只读 API 查询（MR/issue/commit/release/branch），判定 UNCHANGED / ACTIONABLE /
  ERROR / SKIP；GitHub 可选（有 GH_TOKEN 才查，否则计 skipped）；lore 查
  lore.kernel.org 的 mid 线程 Atom（只读，无需凭据）；debian 查 sources.debian.org
  API 的源码包版本并按上游版本核与 local_baseline 比较（只读，无需凭据）。只读：不写上游、
  不建单、不改设备、不删补丁。

用法：
  upstream/scripts/upstream-watch.py [--manifest FILE] [--check] [--json] [--validate]
                                   [--selftest] [--only-topic T] [--date YYYY-MM-DD]
                                   [--cache-dir DIR] [--emit-tasks] [--dry-run]
                                   [--taskboard-bin PATH] [--help]

  --manifest FILE    清单路径（默认 upstream/versions/upstream-watch.tsv）
  --validate         只做离线 schema 校验（不联网）：合法 rc=0，坏行 rc=2 并打印行号
  --check            扫描并按下面的退出码语义返回（人类模式打印摘要数字）
  --json             输出单个 JSON 对象（checked/actionable/error/skipped/items）
  --only-topic T     只扫描指定 topic
  --date YYYY-MM-DD  覆盖「今天」（review_after 过期判定与 selftest 用）
  --cache-dir DIR    原始 API 响应落盘缓存（无 token，按 URL sha256 命名）
  --selftest         纯离线自检（monkeypatch HTTP，黑洞代理下也 rc=0），末行
                     `SELFTEST pass=N fail=0`
  --emit-tasks       对每个 ACTIONABLE item 执行一条 `taskboard create ... --draft
                     --key upstream-watch:<id>:<fingerprint> --level p2 ...`；key 幂等
  --dry-run          配合 --emit-tasks：只打印命令文本，不执行 taskboard
  --taskboard-bin P  taskboard 可执行文件（默认 env UPSTREAM_WATCH_TASKBOARD 或 taskboard）

退出码（--check，优先级 2 > 4 > 3 > 10 > 0；另：无 checked 且无 error → 6）：
  0   扫描完成、至少 1 行真正被检查、无 actionable
  10  有 actionable（MR merged / issue closed / commit 或 release 新于 local_baseline /
      review_after 已过）
  2   用法或清单 schema 错（坏行/缺列/多列/枚举/日期/重复 id）
  3   网络/provider 不可达或数据坏（超时/5xx/解析坏/引用 404）；或 --emit-tasks 真实
      建单失败（taskboard 返回非零/超时）——失败会打印，绝不静默吞掉
  4   凭据缺失或认证失败（无 token / 401 / 403 / 406）
  6   SKIP：空清单、空过滤结果或全部行 skipped（manual/github 无 token/state=retired）
      ——明确 SKIP，不算绿

清单表头（TSV，`#` 注释与空行允许）：
  id topic component local_baseline provider upstream_project watch_refs watch_paths
  local_artifacts state retire_when review_after notes

凭据：
  只读来源：先环境变量，再 ~/.config/pi-auto/tokens.env；不读 keyring。
  键序：GITLAB_TOKEN_<HOST 子域>（GITLAB_TOKEN_GNOME / GITLAB_TOKEN_FREEDESKTOP /
  GITLAB_TOKEN_COM …）→ GITLAB_TOKEN；GitHub 用 GH_TOKEN / GITHUB_TOKEN。
  token 绝不写入 stdout/stderr/json/异常文本（统一 redact）。

网络：
  单请求 timeout <= 8s，同一请求最多重试 1 次。gitlab.gnome.org 走直连（ProxyHandler({})），
  不走 http(s)_proxy——见 device/pitfalls #866：经本机 IPv4 代理出口一律 406。
  lore.kernel.org 需显式 User-Agent=upstream-watch/1.0（默认 curl/urllib UA 会被 nginx 403），
  debian 走 sources.debian.org 的公开只读 JSON API。
"""

import argparse
import contextlib
import datetime
import hashlib
import io
import json
import os
import re
import shlex
import socket
import subprocess
import sys
import tempfile
import urllib.error
import urllib.parse
import urllib.request
import xml.etree.ElementTree as ET

HEADER = (
    "id topic component local_baseline provider upstream_project watch_refs "
    "watch_paths local_artifacts state retire_when review_after notes"
).split()

# 合法 topic = 仓库主题目录（顶层目录按主题分仓；`Android/` 在清单里写作小写 android）。
TOPICS = {
    "kernel", "phosh", "ime", "atl", "droidloom", "waydroid", "gaming", "device",
    "sensors-userspace", "integrity", "android", "distro", "uefi", "forensic",
    "hostnet",
}
PROVIDERS = {"gitlab", "github", "lore", "debian", "manual"}
STATES = {"watch", "upstream-pending", "temporary", "device-only", "retired"}
SKIP_PROVIDERS = {"manual"}

DEFAULT_MANIFEST = "upstream/versions/upstream-watch.tsv"
TOKENS_ENV = os.path.expanduser("~/.config/pi-auto/tokens.env")
HTTP_TIMEOUT = 8.0
TASKBOARD_TIMEOUT = 30.0
DIRECT_HOSTS = {"gitlab.gnome.org"}
REPO_ROOT = os.path.abspath(
    os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
ID_RE = re.compile(r"^[a-z0-9][a-z0-9._-]*$")
DATE_RE = re.compile(r"^\d{4}-\d{2}-\d{2}$")


# ---------------------------------------------------------------- 错误与凭据

class FetchError(Exception):
    """HTTP/数据层错误；kind ∈ auth | network | parse | notfound。"""

    def __init__(self, kind, message):
        super().__init__(message)
        self.kind = kind
        self.message = message


def load_tokens_file(path):
    out = {}
    try:
        with open(path, encoding="utf-8") as f:
            for line in f:
                line = line.strip()
                if not line or line.startswith("#") or "=" not in line:
                    continue
                k, v = line.split("=", 1)
                k = k.strip()
                v = v.strip().strip('"').strip("'")
                if k:
                    out[k] = v
    except OSError:
        pass
    return out


def redact(text, secrets):
    if not isinstance(text, str):
        text = str(text)
    for s in sorted(secrets, key=len, reverse=True):
        if s and s in text:
            text = text.replace(s, "***")
    return text


class TokenStore:
    """凭据只读来源：先环境变量，再 tokens.env；不碰 keyring。"""

    def __init__(self, tokens_file=TOKENS_ENV, environ=None):
        self.environ = os.environ if environ is None else environ
        self.tokens_file = tokens_file
        self._file = None

    def file_tokens(self):
        if self._file is None:
            self._file = load_tokens_file(self.tokens_file)
        return self._file

    def get(self, keys):
        for k in keys:
            v = (self.environ.get(k) or "").strip()
            if v:
                return v
        for k in keys:
            v = (self.file_tokens().get(k) or "").strip()
            if v:
                return v
        return None

    def all_secrets(self):
        s = set()
        for k, v in self.environ.items():
            if "TOKEN" in k and isinstance(v, str) and len(v) >= 8:
                s.add(v.strip())
        for k, v in self.file_tokens().items():
            if "TOKEN" in k and isinstance(v, str) and len(v) >= 8:
                s.add(v.strip())
        s.discard("")
        return s


def gitlab_token_keys(host):
    labels = [l for l in host.lower().split(".") if l]
    generic = {"gitlab", "www", "com", "org", "net", "io", "edu"}
    keys = []
    for l in labels:
        if l in generic:
            continue
        k = "GITLAB_TOKEN_" + re.sub(r"[^A-Za-z0-9]+", "_", l).upper()
        if k not in keys:
            keys.append(k)
    if host.lower() == "gitlab.com" and "GITLAB_TOKEN_COM" not in keys:
        keys.append("GITLAB_TOKEN_COM")
    keys.append("GITLAB_TOKEN")
    return keys


def github_token_keys():
    return ["GH_TOKEN", "GITHUB_TOKEN"]


# ---------------------------------------------------------------- HTTP

def _build_opener(host):
    if host in DIRECT_HOSTS:
        return urllib.request.build_opener(urllib.request.ProxyHandler({}))
    return urllib.request.build_opener()


def _http_get(url, headers, host=None, cache_dir=None, timeout=HTTP_TIMEOUT):
    """GET JSON；401/403/406 → FetchError('auth')，5xx/超时 → 'network'，坏 JSON → 'parse'。"""
    cache_path = None
    if cache_dir:
        key = hashlib.sha256(url.encode("utf-8")).hexdigest()
        cache_path = os.path.join(cache_dir, key + ".json")
        if os.path.exists(cache_path):
            try:
                with open(cache_path, encoding="utf-8") as f:
                    return json.load(f)
            except Exception:
                pass

    last = None
    for _attempt in range(2):  # 最多重试 1 次
        try:
            req = urllib.request.Request(url, headers=headers, method="GET")
            opener = _build_opener(host)
            with opener.open(req, timeout=timeout) as resp:
                status = getattr(resp, "status", 200)
                body = resp.read()
            if status >= 500:
                last = FetchError("network", "HTTP %d for %s" % (status, url))
                continue
            try:
                data = json.loads(body.decode("utf-8"))
            except Exception as e:
                raise FetchError("parse", "JSON 解析失败 for %s: %s" % (url, e))
            if cache_path:
                try:
                    os.makedirs(cache_dir, exist_ok=True)
                    with open(cache_path, "w", encoding="utf-8") as f:
                        json.dump(data, f)
                except OSError:
                    pass
            return data
        except urllib.error.HTTPError as e:
            code = e.code
            if code in (401, 403, 406):
                raise FetchError("auth", "HTTP %d for %s" % (code, url))
            if code == 404:
                raise FetchError("notfound", "HTTP 404 for %s" % url)
            if 500 <= code < 600:
                last = FetchError("network", "HTTP %d for %s" % (code, url))
                continue
            raise FetchError("network", "HTTP %d for %s" % (code, url))
        except FetchError:
            raise
        except (urllib.error.URLError, OSError, TimeoutError, socket.timeout) as e:
            reason = getattr(e, "reason", e)
            last = FetchError("network", "网络错误 for %s: %s" % (url, reason))
    raise last if last else FetchError("network", "请求失败 for %s" % url)


def _http_get_text(url, headers, host=None, cache_dir=None, timeout=HTTP_TIMEOUT):
    """GET 纯文本（lore Atom/raw）；错误分类与重试策略同 _http_get（timeout<=8s、最多重试 1 次）。"""
    cache_path = None
    if cache_dir:
        key = hashlib.sha256(("text:" + url).encode("utf-8")).hexdigest()
        cache_path = os.path.join(cache_dir, key + ".txt")
        if os.path.exists(cache_path):
            try:
                with open(cache_path, encoding="utf-8") as f:
                    return f.read()
            except Exception:
                pass

    last = None
    for _attempt in range(2):  # 最多重试 1 次
        try:
            req = urllib.request.Request(url, headers=headers, method="GET")
            opener = _build_opener(host)
            with opener.open(req, timeout=timeout) as resp:
                status = getattr(resp, "status", 200)
                body = resp.read()
            if status >= 500:
                last = FetchError("network", "HTTP %d for %s" % (status, url))
                continue
            text = body.decode("utf-8", "replace")
            if cache_path:
                try:
                    os.makedirs(cache_dir, exist_ok=True)
                    with open(cache_path, "w", encoding="utf-8") as f:
                        f.write(text)
                except OSError:
                    pass
            return text
        except urllib.error.HTTPError as e:
            code = e.code
            # lore 无凭据：nginx 403/429 属出口/限流面，重试 1 次后仍失败记 network（不误判 auth）
            if code in (403, 429):
                last = FetchError("network", "HTTP %d for %s" % (code, url))
                if _attempt == 0:
                    continue
                raise last
            if code in (401, 406):
                raise FetchError("auth", "HTTP %d for %s" % (code, url))
            if code == 404:
                raise FetchError("notfound", "HTTP 404 for %s" % url)
            if 500 <= code < 600:
                last = FetchError("network", "HTTP %d for %s" % (code, url))
                continue
            raise FetchError("network", "HTTP %d for %s" % (code, url))
        except FetchError:
            raise
        except (urllib.error.URLError, OSError, TimeoutError, socket.timeout) as e:
            reason = getattr(e, "reason", e)
            last = FetchError("network", "网络错误 for %s: %s" % (url, reason))
    raise last if last else FetchError("network", "请求失败 for %s" % url)


# ---------------------------------------------------------------- 清单校验

def validate_row(r, lineno, seen_ids):
    errs = []
    rid = r["id"].strip()
    tag = "line %d id=%s 行" % (lineno, rid or "<empty>")
    if not ID_RE.match(rid):
        errs.append("%s: 坏 id（需 [a-z0-9][a-z0-9._-]*）" % tag)
    elif rid in seen_ids:
        errs.append("%s: 重复 id（首见 line %d）" % (tag, seen_ids[rid]))
    else:
        seen_ids[rid] = lineno
    if r["topic"] not in TOPICS:
        errs.append("%s: 坏 topic=%r" % (tag, r["topic"]))
    if r["provider"] not in PROVIDERS:
        errs.append("%s: 坏 provider=%r" % (tag, r["provider"]))
    if r["state"] not in STATES:
        errs.append("%s: 坏 state=%r" % (tag, r["state"]))
    if not r["upstream_project"].strip():
        errs.append("%s: 缺 upstream_project" % tag)
    ra = r["review_after"].strip()
    if ra:
        if not DATE_RE.match(ra):
            errs.append("%s: 坏 review_after 日期格式 %r（需 YYYY-MM-DD）" % (tag, ra))
        else:
            try:
                datetime.date.fromisoformat(ra)
            except ValueError:
                errs.append("%s: 非法 review_after 日期 %r" % (tag, ra))
    if r["state"] == "temporary":
        if not r["retire_when"].strip():
            errs.append("%s: temporary 缺 retire_when" % tag)
        if not ra:
            errs.append("%s: temporary 缺 review_after" % tag)
    return errs


def validate_manifest(path):
    """返回 (rows, errors)；rows 为 [(lineno, dict)]。"""
    try:
        with open(path, encoding="utf-8") as f:
            raw = f.read().splitlines()
    except OSError as e:
        return [], ["manifest 不可读 %s: %s" % (path, e)]

    errors = []
    rows = []
    seen_ids = {}
    header_seen = False
    for lineno, line in enumerate(raw, 1):
        line = line.rstrip("\r")
        if not line.strip() or line.lstrip().startswith("#"):
            continue
        cells = line.split("\t")
        if not header_seen:
            if cells != HEADER:
                errors.append(
                    "line %d: 表头不符（期望 %s，得 %s）"
                    % (lineno, " ".join(HEADER), " ".join(cells))
                )
                return [], errors
            header_seen = True
            continue
        if len(cells) != len(HEADER):
            errors.append(
                "line %d: 列数 %d != %d" % (lineno, len(cells), len(HEADER))
            )
            continue
        r = dict(zip(HEADER, cells))
        errors.extend(validate_row(r, lineno, seen_ids))
        rows.append((lineno, r))
    if not header_seen:
        errors.append("line 1: 缺表头行（%s）" % path)
    return rows, errors


# ---------------------------------------------------------------- provider: gitlab

def parse_refs(cell):
    cell = (cell or "").strip()
    if not cell or cell == "-":
        return []
    out = []
    for tok in cell.split(","):
        tok = tok.strip()
        if tok and tok != "-":
            out.append(tok)
    return out


def parse_ref(tok):
    if tok.startswith("mr!"):
        return "mr", tok[3:]
    if tok.startswith("pr#"):
        return "mr", tok[3:]
    if tok.startswith("issue#"):
        return "issue", tok[6:]
    if tok.startswith("commit:"):
        return "commit", tok[7:]
    if tok in ("release", "release:"):
        return "release", ""
    if tok.startswith("release:"):
        return "release", tok[len("release:"):]
    if tok.startswith("tag:"):
        return "release", tok[4:]
    if tok.startswith("branch:"):
        return "branch", tok[7:]
    if tok.startswith("mid:"):
        return "mid", tok[4:]
    raise FetchError("parse", "未知 watch_ref: %s" % tok)


def version_core(s):
    m = re.search(r"(\d+(?:\.\d+)+)", s or "")
    if not m:
        return None
    parts = [int(x) for x in m.group(1).split(".")]
    while len(parts) < 3:
        parts.append(0)
    return tuple(parts[:3])


def baseline_candidates(base):
    base = (base or "").strip()
    if not base:
        return []
    out = [base]
    if base.startswith("v") and len(base) > 1:
        out.append(base[1:])
    elif re.match(r"^\d", base):
        out.append("v" + base)
    m = re.match(r"^(\d+(?:\.\d+)+)", base)
    if m and m.group(1) != base:
        core = m.group(1)
        for cand in (core, "v" + core):
            if cand not in out:
                out.append(cand)
    if re.match(r"^\d", base) and "mesa-" + base not in out:
        out.append("mesa-" + base)
    seen = []
    for c in out:
        if c not in seen:
            seen.append(c)
    return seen


def parse_iso(s):
    if not s:
        return None
    try:
        return datetime.datetime.fromisoformat(s.replace("Z", "+00:00"))
    except ValueError:
        return None


class GitlabClient:
    def __init__(self, host, project, token, http_get, cache_dir=None):
        self.host = host
        self.project = project
        self.token = token
        self.http_get = http_get
        self.cache_dir = cache_dir
        self.api = "https://%s/api/v4/projects/%s" % (
            host,
            urllib.parse.quote(project, safe=""),
        )

    def get(self, subpath, params=None):
        url = self.api + subpath
        if params:
            url += "?" + urllib.parse.urlencode(params)
        headers = {"Accept": "application/json", "User-Agent": "upstream-watch"}
        if self.token:
            headers["PRIVATE-TOKEN"] = self.token
        return self.http_get(url, headers, self.host, self.cache_dir)


def split_gitlab_project(upstream_project, provider="gitlab"):
    p = (upstream_project or "").strip()
    p = re.sub(r"^https?://", "", p)
    parts = [x for x in p.split("/") if x]
    if not parts:
        raise FetchError("parse", "upstream_project 为空: %r" % p)
    if len(parts) > 1 and "." in parts[0]:
        return parts[0], "/".join(parts[1:])
    if parts[0].isdigit() and len(parts) == 1:
        return "gitlab.com", parts[0]
    default_host = "gitlab.com" if provider == "gitlab" else "github.com"
    return default_host, "/".join(parts)


def check_gitlab_commit(client, sha, baseline):
    if not re.match(r"^[0-9a-fA-F]{6,40}$", sha):
        raise FetchError("parse", "坏 commit sha: %r" % sha)
    data = client.get("/repository/commits/%s" % urllib.parse.quote(sha, safe=""))
    committed = parse_iso(data.get("committed_date") or data.get("created_at"))

    for cand in baseline_candidates(baseline):
        try:
            cmp_data = client.get("/repository/compare", {"from": cand, "to": sha})
        except FetchError as e:
            if e.kind == "notfound":
                continue
            raise
        commits = cmp_data.get("commits") or []
        if commits:
            return "ACTIONABLE", "commit %s 不在基线 %s 内（compare 得 %d 个新提交）" % (
                sha[:12], cand, len(commits))
        return "UNCHANGED", "commit %s 已在基线 %s 内" % (sha[:12], cand)

    # 基线 ref 无法解析（非 tag/版本名）：退回按 tag 日期比较
    tags = client.get("/repository/tags", {"per_page": 100})
    if not isinstance(tags, list):
        raise FetchError("parse", "tags 响应非列表")
    tag_best = None
    baseline_date = None
    cands = set(baseline_candidates(baseline))
    for t in tags:
        c = t.get("commit") or {}
        d = parse_iso(c.get("committed_date") or c.get("created_at"))
        if d and (tag_best is None or d > tag_best):
            tag_best = d
        if t.get("name") in cands and d and (baseline_date is None or d > baseline_date):
            baseline_date = d
    ref_date = baseline_date or tag_best
    if not (committed and ref_date):
        return "UNCHANGED", "commit %s 无法与基线 %s 比较（baseline-unresolved）" % (sha[:12], baseline or "-")
    if committed > ref_date:
        return "ACTIONABLE", "commit %s 晚于基线 %s 的 tag 日期（fallback-date-compare）" % (
            sha[:12], baseline or "-")
    return "UNCHANGED", "commit %s 不晚于基线 %s 的 tag 日期（fallback-date-compare）" % (
        sha[:12], baseline or "-")


def check_gitlab_release(client, baseline):
    tags = client.get("/repository/tags", {"per_page": 100})
    if not isinstance(tags, list):
        raise FetchError("parse", "tags 响应非列表")
    if not tags:
        return "UNCHANGED", "上游无 tag"
    base_core = version_core(baseline)
    best = None
    for t in tags:
        name = t.get("name") or ""
        core = version_core(name)
        if core is None:
            continue
        if best is None or core > best[0]:
            best = (core, name)
    if best is None:
        return "UNCHANGED", "上游 tag 无可比版本号"
    if base_core is None:
        return "UNCHANGED", "上游最新 tag=%s（本地基线无可比版本号）" % best[1]
    if best[0] > base_core:
        return "ACTIONABLE", "上游新 tag %s > 基线 %s" % (best[1], baseline)
    return "UNCHANGED", "上游最新 tag %s <= 基线 %s" % (best[1], baseline)


def check_gitlab_row(r, http_get, tokens, cache_dir):
    host, project = split_gitlab_project(r["upstream_project"], "gitlab")
    token = tokens.get(gitlab_token_keys(host))
    if not token:
        raise FetchError("auth", "缺凭据：%s 无可用 token（键 %s）"
                         % (host, "/".join(gitlab_token_keys(host))))
    client = GitlabClient(host, project, token, http_get, cache_dir)
    refs = parse_refs(r["watch_refs"])
    if not refs:
        return "UNCHANGED", "无 watch_refs（%s/%s）" % (host, project)

    evidences = []
    actionable = False
    for tok in refs:
        kind, payload = parse_ref(tok)
        if kind == "mr":
            if not payload.isdigit():
                raise FetchError("parse", "坏 MR 号: %s" % tok)
            data = client.get("/merge_requests/%s" % payload)
            state = (data.get("state") or "").lower()
            if state == "merged":
                actionable = True
                evidences.append("mr!%s merged (merge_commit=%s)" % (
                    payload, (data.get("merge_commit_sha") or "-")[:12]))
            else:
                evidences.append("mr!%s %s" % (payload, state or "unknown"))
        elif kind == "issue":
            if not payload.isdigit():
                raise FetchError("parse", "坏 issue 号: %s" % tok)
            data = client.get("/issues/%s" % payload)
            state = (data.get("state") or "").lower()
            if state == "closed":
                actionable = True
                evidences.append("issue#%s closed" % payload)
            else:
                evidences.append("issue#%s %s" % (payload, state or "unknown"))
        elif kind == "commit":
            st, ev = check_gitlab_commit(client, payload, r["local_baseline"])
            if st == "ACTIONABLE":
                actionable = True
            evidences.append(ev)
        elif kind == "release":
            st, ev = check_gitlab_release(client, r["local_baseline"])
            if st == "ACTIONABLE":
                actionable = True
            evidences.append(ev)
        elif kind == "branch":
            if not payload:
                raise FetchError("parse", "坏 branch ref: %s" % tok)
            data = client.get("/repository/branches/%s" % urllib.parse.quote(payload, safe=""))
            head = ((data.get("commit") or {}).get("id") or "-")[:12]
            evidences.append("branch %s head %s" % (payload, head))
        else:
            raise FetchError("parse", "未知 watch_ref: %s" % tok)
    return ("ACTIONABLE" if actionable else "UNCHANGED"), "; ".join(evidences)


# ---------------------------------------------------------------- provider: github（可选）

def check_github_row(r, http_get, tokens, cache_dir):
    token = tokens.get(github_token_keys())
    if not token:
        return "SKIP", "github: 无 GH_TOKEN，按 skipped 计"
    _host, repo = split_gitlab_project(r["upstream_project"], "github")
    parts = [p for p in repo.split("/") if p]
    if len(parts) < 2:
        raise FetchError("parse", "github upstream_project 需 owner/repo: %r" % r["upstream_project"])
    repo = "/".join(parts[:2])
    api = "https://api.github.com/repos/%s" % repo
    headers = {
        "Authorization": "Bearer %s" % token,
        "Accept": "application/vnd.github+json",
        "User-Agent": "upstream-watch",
    }

    def gh(path, params=None):
        url = api + path
        if params:
            url += "?" + urllib.parse.urlencode(params)
        return http_get(url, headers, "api.github.com", cache_dir)

    refs = parse_refs(r["watch_refs"])
    if not refs:
        return "UNCHANGED", "无 watch_refs（%s）" % repo
    evidences = []
    actionable = False
    for tok in refs:
        kind, payload = parse_ref(tok)
        if kind == "issue":
            if not payload.isdigit():
                raise FetchError("parse", "坏 issue 号: %s" % tok)
            data = gh("/issues/%s" % payload)
            state = (data.get("state") or "").lower()
            if state == "closed":
                actionable = True
                evidences.append("issue#%s closed" % payload)
            else:
                evidences.append("issue#%s %s" % (payload, state or "unknown"))
        elif kind == "mr":
            if not payload.isdigit():
                raise FetchError("parse", "坏 PR 号: %s" % tok)
            data = gh("/pulls/%s" % payload)
            state = (data.get("state") or "").lower()
            merged = bool(data.get("merged"))
            if merged or (state == "closed" and data.get("merged_at")):
                actionable = True
                evidences.append("pr#%s merged" % payload)
            else:
                evidences.append("pr#%s %s" % (payload, state or "unknown"))
        elif kind == "commit":
            if not re.match(r"^[0-9a-fA-F]{6,40}$", payload):
                raise FetchError("parse", "坏 commit sha: %r" % payload)
            base = (r["local_baseline"] or "").strip()
            if not base:
                raise FetchError("parse", "commit 比较需 local_baseline")
            cmp_data = gh("/compare/%s...%s" % (urllib.parse.quote(base, safe=""), payload))
            total = int(cmp_data.get("total_commits") or 0)
            if total > 0:
                actionable = True
                evidences.append("commit %s 不在基线 %s 内（%d 个新提交）" % (payload[:12], base, total))
            else:
                evidences.append("commit %s 已在基线 %s 内" % (payload[:12], base))
        elif kind == "release":
            data = gh("/releases/latest")
            tag = data.get("tag_name") or ""
            base_core = version_core(r["local_baseline"])
            tag_core = version_core(tag)
            if base_core and tag_core and tag_core > base_core:
                actionable = True
                evidences.append("上游新 release %s > 基线 %s" % (tag, r["local_baseline"]))
            else:
                evidences.append("上游最新 release %s <= 基线 %s" % (tag, r["local_baseline"]))
        elif kind == "branch":
            if not payload:
                raise FetchError("parse", "坏 branch ref: %s" % tok)
            data = gh("/branches/%s" % urllib.parse.quote(payload, safe=""))
            head = ((data.get("commit") or {}).get("sha") or "-")[:12]
            evidences.append("branch %s head %s" % (payload, head))
        else:
            raise FetchError("parse", "未知 watch_ref: %s" % tok)
    return ("ACTIONABLE" if actionable else "UNCHANGED"), "; ".join(evidences)


# ---------------------------------------------------------------- provider: lore（只读 Atom 线程）

ATOM_NS = "{http://www.w3.org/2005/Atom}"
LORE_HEADERS = {
    "Accept": "application/atom+xml, text/plain",
    "User-Agent": "upstream-watch/1.0",
}
DEBIAN_HEADERS = {
    "Accept": "application/json",
    "User-Agent": "upstream-watch/1.0",
}


def _split_lore_project(upstream_project):
    p = re.sub(r"^https?://", "", (upstream_project or "").strip()).strip("/")
    parts = [x for x in p.split("/") if x]
    if not parts:
        raise FetchError("parse", "lore upstream_project 为空: %r" % upstream_project)
    if len(parts) == 1:
        return "lore.kernel.org", parts[0]
    return parts[0], "/".join(parts[1:])


def check_lore_row(r, http_get_text, cache_dir):
    """查 lore.kernel.org 的 mid 线程 Atom（只读）。

    watch_refs 必须给 `mid:<message-id>`；upstream_project 形如
    `lore.kernel.org/linux-sound`（省略 host 默认 lore.kernel.org）。
    线程条目数为 0、Atom 解析坏、404/网络错 ⇒ FetchError（记 ERROR，不静默判绿）。
    local_baseline 可写成 ISO 时间：线程最新 updated 晚于基线 ⇒ ACTIONABLE；
    若 baseline 是不可解析的 ref（如分支名），仅确认线程可达并报 UNCHANGED。
    """
    host, list_name = _split_lore_project(r["upstream_project"])
    mids = []
    for tok in parse_refs(r["watch_refs"]):
        kind, payload = parse_ref(tok)
        if kind != "mid":
            raise FetchError("parse", "lore 只支持 mid:<message-id>，得 %s" % tok)
        if not payload or "@" not in payload:
            raise FetchError("parse", "坏 lore mid: %s" % tok)
        mids.append(payload)
    if not mids:
        raise FetchError("parse", "lore 行缺 mid:<message-id> watch_ref")

    base = (r["local_baseline"] or "").strip()
    base_dt = parse_iso(base) if base else None
    evidences = []
    actionable = False
    for mid in mids:
        url = "https://%s/%s/%s/t.atom" % (
            host,
            urllib.parse.quote(list_name, safe="/"),
            urllib.parse.quote(mid, safe="@"),
        )
        text = http_get_text(url, dict(LORE_HEADERS), host, cache_dir)
        if not isinstance(text, str) or not text.strip():
            raise FetchError("parse", "lore 空响应 for %s" % mid)
        try:
            root = ET.fromstring(text)
        except ET.ParseError as e:
            raise FetchError("parse", "lore Atom 解析失败 for %s: %s" % (mid, e))
        entries = root.findall(ATOM_NS + "entry")
        if not entries:
            raise FetchError("parse", "lore 线程无 entry: %s" % mid)
        latest = None
        for e in entries:
            upd = e.findtext(ATOM_NS + "updated") or e.findtext(ATOM_NS + "published")
            dt = parse_iso((upd or "").strip())
            if dt is not None and (latest is None or dt > latest[0]):
                latest = (dt, (upd or "").strip())
        if latest is None:
            raise FetchError("parse", "lore 线程 entry 缺可解析 updated 时间: %s" % mid)
        msgs = len(entries)
        if base_dt is not None:
            if latest[0] > base_dt:
                actionable = True
                evidences.append("lore thread %s msgs=%d latest=%s > baseline %s" % (
                    mid, msgs, latest[1], base))
            else:
                evidences.append("lore thread %s msgs=%d latest=%s <= baseline %s" % (
                    mid, msgs, latest[1], base))
        else:
            evidences.append("lore thread %s msgs=%d latest=%s（baseline 非时间，仅确认线程可达）" % (
                mid, msgs, latest[1]))
    return ("ACTIONABLE" if actionable else "UNCHANGED"), "; ".join(evidences)


# ---------------------------------------------------------------- provider: debian（只读 sources API）

def check_debian_row(r, http_get, cache_dir):
    """查 sources.debian.org /api/src/<pkg>/ 的版本列表，与 local_baseline 比较。

    upstream_project = Debian 源码包名（也接受 `debian:<pkg>` 或 path 末段）。
    版本按上游版本号核（version_core）比较：最新 > 基线 ⇒ ACTIONABLE，否则 UNCHANGED。
    空 versions / 坏 JSON / 网络错 ⇒ FetchError（记 ERROR，不静默判绿）。
    """
    project = (r["upstream_project"] or "").strip()
    if project.startswith("debian:"):
        project = project[len("debian:"):]
    pkg = project.strip("/").split("/")[-1]
    if not re.match(r"^[a-z0-9][a-z0-9.+-]*$", pkg):
        raise FetchError("parse", "坏 debian 包名: %r" % r["upstream_project"])
    url = "https://sources.debian.org/api/src/%s/" % urllib.parse.quote(pkg, safe="")
    data = http_get(url, dict(DEBIAN_HEADERS), "sources.debian.org", cache_dir)
    if not isinstance(data, dict):
        raise FetchError("parse", "debian 响应非对象: %s" % pkg)
    versions = data.get("versions")
    if not isinstance(versions, list) or not versions:
        raise FetchError("parse", "debian 响应缺/空 versions: %s" % pkg)
    best = None
    for v in versions:
        if not isinstance(v, dict):
            raise FetchError("parse", "debian versions 条目非对象: %s" % pkg)
        ver = (v.get("version") or "").strip()
        core = version_core(ver)
        if core is None:
            continue
        if best is None or core > best[0]:
            best = (core, ver)
    if best is None:
        raise FetchError("parse", "debian versions 无可比版本号: %s" % pkg)
    base = (r["local_baseline"] or "").strip()
    base_core = version_core(base)
    if base_core is None:
        return "UNCHANGED", "debian %s 最新=%s（本地基线无编号 %s）" % (pkg, best[1], base or "-")
    if best[0] > base_core:
        return "ACTIONABLE", "debian %s 最新=%s > 基线 %s" % (pkg, best[1], base)
    return "UNCHANGED", "debian %s 最新=%s <= 基线 %s" % (pkg, best[1], base)


# ---------------------------------------------------------------- 扫描

def check_row(r, lineno, http_get, tokens, cache_dir, today, http_get_text=None):
    base = {
        "id": r["id"].strip(),
        "topic": r["topic"],
        "provider": r["provider"],
        "state": None,
        "evidence": "",
    }
    if r["state"].strip() == "retired":
        item = dict(base)
        item["state"] = "SKIP"
        item["evidence"] = "state=retired 归档，不扫描"
        return item
    prov = r["provider"].strip()
    if prov in SKIP_PROVIDERS:
        item = dict(base)
        item["state"] = "SKIP"
        item["evidence"] = "provider=%s 未接入，按 skipped 计" % prov
        return item

    try:
        if prov == "gitlab":
            state, ev = check_gitlab_row(r, http_get, tokens, cache_dir)
        elif prov == "github":
            state, ev = check_github_row(r, http_get, tokens, cache_dir)
        elif prov == "lore":
            state, ev = check_lore_row(r, http_get_text or _http_get_text, cache_dir)
        elif prov == "debian":
            state, ev = check_debian_row(r, http_get, cache_dir)
        else:
            item = dict(base)
            item["state"] = "SKIP"
            item["evidence"] = "provider=%s 未知，按 skipped 计" % prov
            return item
    except FetchError as e:
        return {
            "id": base["id"],
            "topic": base["topic"],
            "provider": base["provider"],
            "state": "ERROR",
            "kind": e.kind,
            "evidence": e.message,
        }

    if state in ("UNCHANGED", "ACTIONABLE") and r["review_after"].strip():
        ra = r["review_after"].strip()
        if today >= ra:
            state = "ACTIONABLE"
            ev = (ev + "; " if ev else "") + "review_after %s 已过（today=%s）" % (ra, today)

    return {
        "id": base["id"],
        "topic": base["topic"],
        "provider": base["provider"],
        "state": state,
        "evidence": ev,
    }


def scan_manifest(path, today, only_topic=None, cache_dir=None, http_get=None, tokens=None,
                  http_get_text=None):
    """返回 (summary, schema_errors)。schema 坏时 summary=None。"""
    rows, errors = validate_manifest(path)
    if errors:
        return None, errors
    if http_get is None:
        http_get = _http_get
    if tokens is None:
        tokens = TokenStore()

    items = []
    for lineno, r in rows:
        if only_topic and r["topic"] != only_topic:
            continue
        items.append(check_row(r, lineno, http_get, tokens, cache_dir, today,
                               http_get_text=http_get_text))

    secrets = tokens.all_secrets() if hasattr(tokens, "all_secrets") else set()
    if secrets:
        for it in items:
            if it.get("evidence"):
                it["evidence"] = redact(it["evidence"], secrets)

    summary = {
        "checked": sum(1 for i in items if i["state"] in ("UNCHANGED", "ACTIONABLE")),
        "actionable": sum(1 for i in items if i["state"] == "ACTIONABLE"),
        "error": sum(1 for i in items if i["state"] == "ERROR"),
        "skipped": sum(1 for i in items if i["state"] == "SKIP"),
        "items": items,
    }
    return summary, []


def exit_code(summary):
    if summary is None:
        return 2
    kinds = {i.get("kind") for i in summary["items"] if i["state"] == "ERROR"}
    if "auth" in kinds:
        return 4
    if summary["error"] > 0:
        return 3
    if summary["checked"] == 0:
        return 6
    if summary["actionable"] > 0:
        return 10
    return 0


def render_human(summary):
    lines = []
    for i in summary["items"]:
        lines.append("%-10s %s [%s] %s" % (
            i["state"], i["id"], i["provider"], i.get("evidence", "")))
    lines.append("SUMMARY checked=%d actionable=%d error=%d skipped=%d" % (
        summary["checked"], summary["actionable"],
        summary["error"], summary["skipped"]))
    return "\n".join(lines)


# ---------------------------------------------------------------- 幂等建单（--emit-tasks）

def resolve_taskboard_bin(cli_value=None, environ=None):
    """CLI 参数 > env UPSTREAM_WATCH_TASKBOARD > 默认 taskboard。"""
    if cli_value:
        return cli_value
    env = os.environ if environ is None else environ
    v = (env.get("UPSTREAM_WATCH_TASKBOARD") or "").strip()
    return v or "taskboard"


def evidence_fingerprint(item):
    """稳定短哈希：id + 排序后的证据片段；同事件重复扫描同值，证据变化换值。

    剔除会随上游推进而变的计数/分支头：gitlab `（compare 得 N 个新提交）`、
    github `（N 个新提交）` / `(N new commits)`，以及 `branch <name> head <sha>` 的
    head sha（保留 branch 名）。新事件（状态/版本/标签/分支变化）仍换 key。
    """
    segs = [x.strip() for x in re.split(r"[;\n]+", item.get("evidence") or "") if x.strip()]
    segs = [re.sub(
        r"[（(]\s*(?:compare\s*得\s*)?\d+\s*(?:个新提交|new commits?)\s*[）)]",
        "", x).strip() for x in segs]
    segs = [re.sub(r"(\bbranch\s+\S+)\s+head\s+[0-9a-fA-F]+", r"\1", x).strip() for x in segs]
    segs = [x for x in segs if x]
    payload = "%s|%s" % (item.get("id", ""), ";".join(sorted(segs)))
    return hashlib.sha1(payload.encode("utf-8")).hexdigest()[:12]


def build_task(item, repo_root=None):
    rid = item.get("id", "")
    fp = evidence_fingerprint(item)
    key = "upstream-watch:%s:%s" % (rid, fp)
    title = "upstream-watch: %s (%s) 上游变化跟进" % (rid, item.get("topic") or "-")
    spec = ("upstream-watch 事件 id=%s topic=%s provider=%s key=%s 证据: %s" % (
        rid, item.get("topic") or "-", item.get("provider") or "-", key,
        item.get("evidence") or "-"))
    acceptance = ("核对上游证据并更新 upstream/versions/upstream-watch.tsv 中 id=%s 行"
                  "（state/retire_when/notes 与证据一致），或说明无需动作并关闭本单" % rid)
    return {
        "id": rid,
        "topic": item.get("topic"),
        "provider": item.get("provider"),
        "fingerprint": fp,
        "key": key,
        "title": title,
        "cwd": repo_root or REPO_ROOT,
        "spec": spec,
        "acceptance": acceptance,
    }


def taskboard_command(task, taskboard_bin):
    return [taskboard_bin, "create", task["title"], "--cwd", task["cwd"],
            "--draft", "--key", task["key"], "--level", "p2",
            "--spec", task["spec"], "--acceptance", task["acceptance"]]


def _taskboard_child_env():
    """子进程不继承任何 *TOKEN* 环境变量（凭据不落到 taskboard 侧）。"""
    return {k: v for k, v in os.environ.items() if "TOKEN" not in k}


def _run_taskboard(cmd, timeout):
    proc = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout,
                          env=_taskboard_child_env())
    return proc.returncode, proc.stdout, proc.stderr


def _apply_emit_rc(base_rc, emit_result):
    """优先级 2>4>3>10>0：建单失败只在本来会返回 0/10 时抬成 3。"""
    if emit_result and emit_result.get("failed") and base_rc in (0, 10):
        return 3
    return base_rc


def render_emit_lines(emit_result, dry_run=False):
    """人类模式输出行：dry-run 每 actionable 一条命令行；真实执行给每单一行结果。"""
    lines = []
    for t in emit_result.get("tasks", []):
        if dry_run:
            lines.append(t["command_line"])
        elif t["status"] == "created":
            lines.append("EMIT ok key=%s" % t["key"])
        else:
            lines.append("EMIT FAIL key=%s rc=%s error=%s" % (
                t["key"], t["returncode"], t.get("error", "")))
    return lines


def emit_tasks(summary, taskboard_bin="taskboard", dry_run=False, runner=None,
               timeout=TASKBOARD_TIMEOUT, repo_root=None):
    """对每个 ACTIONABLE item 建单（dry-run 只打印）。返回 {tasks, emitted, failed}。"""
    tasks = []
    for item in summary.get("items", []):
        if item.get("state") != "ACTIONABLE":
            continue
        t = build_task(item, repo_root=repo_root)
        cmd = taskboard_command(t, taskboard_bin)
        t["command"] = cmd
        t["command_line"] = shlex.join(cmd)
        if dry_run:
            t["status"] = "printed"
            t["returncode"] = None
            t["error"] = ""
            tasks.append(t)
            continue
        run = runner or _run_taskboard
        try:
            rc, _out, err = run(cmd, timeout)
        except Exception as e:  # TimeoutExpired / OSError（含可执行缺失）/ 注入错误
            rc, err = None, "%s: %s" % (type(e).__name__, e)
        t["returncode"] = rc
        if rc == 0:
            t["status"] = "created"
            t["error"] = ""
        else:
            t["status"] = "error"
            t["error"] = (err or "").strip() or ("returncode=%s" % rc)
        tasks.append(t)
    emitted = sum(1 for t in tasks if t["status"] in ("created", "printed"))
    failed = sum(1 for t in tasks if t["status"] == "error")
    return {"tasks": tasks, "emitted": emitted, "failed": failed}


# ---------------------------------------------------------------- selftest（离线）

_SELFTEST_HEADER = "\t".join(HEADER)


def _row(cells):
    return "\t".join(cells)


def _selftest_row(**kw):
    defaults = {
        "id": "row1",
        "topic": "phosh",
        "component": "phosh",
        "local_baseline": "v0.59.0",
        "provider": "gitlab",
        "upstream_project": "gitlab.gnome.org/World/Phosh/phosh",
        "watch_refs": "mr!2022",
        "watch_paths": "-",
        "local_artifacts": "-",
        "state": "watch",
        "retire_when": "",
        "review_after": "2027-01-31",
        "notes": "selftest",
    }
    defaults.update(kw)
    return [defaults[k] for k in HEADER]


def _write_tsv(dirpath, name, row_cells_list, header=True):
    p = os.path.join(dirpath, name)
    with open(p, "w", encoding="utf-8") as f:
        if header:
            f.write(_SELFTEST_HEADER + "\n")
        for cells in row_cells_list:
            f.write(cells + "\n")
    return p


def _no_network(url, headers, host=None, cache_dir=None):
    raise AssertionError("selftest 不允许真实网络调用: %s" % url)


def _fake_tokens(**extra):
    env = {"GITLAB_TOKEN_GNOME": "fixture-token-value"}
    env.update(extra)
    return TokenStore(tokens_file="/nonexistent/tokens.env", environ=env)


def _sf_empty_skip(td):
    p = _write_tsv(td, "empty.tsv", [])
    rows, errs = validate_manifest(p)
    assert not errs, "空清单（仅表头）应 schema 合法: %r" % errs
    summary, errs = scan_manifest(p, "2026-12-23", http_get=_no_network,
                                  tokens=_fake_tokens())
    assert not errs and summary is not None
    assert summary["checked"] == 0 and summary["error"] == 0
    rc = exit_code(summary)
    assert rc == 6, "空清单应 rc=6，得 %d" % rc

    p2 = _write_tsv(td, "manual.tsv", [
        _row(_selftest_row(id="m1", provider="manual", upstream_project="-")),
    ])
    summary2, errs2 = scan_manifest(p2, "2026-12-23", http_get=_no_network,
                                    tokens=_fake_tokens())
    assert not errs2
    assert summary2["checked"] == 0 and summary2["skipped"] == 1
    rc2 = exit_code(summary2)
    assert rc2 == 6, "全 manual 应 rc=6，得 %d" % rc2


def _sf_invalid_row(td):
    bad = _row(_selftest_row(id="bad1", state="BOGUS_STATE", review_after="2027-13-99"))
    p = _write_tsv(td, "bad.tsv", [bad])
    rows, errs = validate_manifest(p)
    assert errs, "坏行应报错"
    assert any("line 2" in e for e in errs), "坏行输出未带行号: %r" % errs
    with contextlib.redirect_stdout(io.StringIO()):
        rc = run(["--manifest", p, "--validate"])
    assert rc == 2, "坏行 --validate 应 rc=2，得 %d" % rc

    # 缺列（12 列）与重复 id
    short_row = "\t".join(_selftest_row(id="short1")[:12])
    p2 = _write_tsv(td, "short.tsv", [short_row])
    _, errs2 = validate_manifest(p2)
    assert any("列数" in e for e in errs2), "缺列应报错: %r" % errs2
    dup_a = _row(_selftest_row(id="dup1"))
    p3 = _write_tsv(td, "dup.tsv", [dup_a, dup_a])
    _, errs3 = validate_manifest(p3)
    assert any("重复 id" in e for e in errs3), "重复 id 应报错: %r" % errs3


def _sf_actionable_merged(td):
    p = _write_tsv(td, "merged.tsv", [
        _row(_selftest_row(id="mr-merged", watch_refs="mr!2022,issue#607")),
    ])

    def fake(url, headers, host=None, cache_dir=None):
        assert "/projects/World%2FPhosh%2Fphosh/" in url, "project path 未 URL-encode: %s" % url
        if url.endswith("/merge_requests/2022"):
            return {"state": "merged", "merge_commit_sha": "c7d8f097abcdef"}
        if url.endswith("/issues/607"):
            return {"state": "closed"}
        raise AssertionError("unexpected url: %s" % url)

    summary, errs = scan_manifest(p, "2026-12-23", http_get=fake, tokens=_fake_tokens())
    assert not errs
    assert summary["actionable"] == 1 and summary["checked"] == 1, summary
    assert summary["items"][0]["state"] == "ACTIONABLE"
    assert "merged" in summary["items"][0]["evidence"]
    rc = exit_code(summary)
    assert rc == 10, "merged 应 rc=10，得 %d" % rc


def _sf_unchanged(td):
    p = _write_tsv(td, "unchanged.tsv", [
        _row(_selftest_row(
            id="all-same",
            local_baseline="v0.59.0",
            watch_refs="mr!100,issue#5,commit:abc1234,release:any",
        )),
    ])

    def fake(url, headers, host=None, cache_dir=None):
        if url.endswith("/merge_requests/100"):
            return {"state": "opened"}
        if url.endswith("/issues/5"):
            return {"state": "opened"}
        if "/repository/commits/abc1234" in url:
            return {"committed_date": "2026-11-01T00:00:00.000Z"}
        if "/repository/compare" in url:
            return {"commits": []}
        if "/repository/tags" in url:
            return [{"name": "v0.59.0",
                     "commit": {"committed_date": "2026-11-01T00:00:00.000Z"}}]
        raise AssertionError("unexpected url: %s" % url)

    summary, errs = scan_manifest(p, "2026-12-23", http_get=fake, tokens=_fake_tokens())
    assert not errs
    assert summary["checked"] == 1 and summary["actionable"] == 0, summary
    assert summary["items"][0]["state"] == "UNCHANGED"
    rc = exit_code(summary)
    assert rc == 0, "全不变应 rc=0，得 %d" % rc


def _sf_auth_error(td):
    p = _write_tsv(td, "auth.tsv", [_row(_selftest_row(id="auth1"))])

    def fake_401(url, headers, host=None, cache_dir=None):
        raise FetchError("auth", "HTTP 401 for %s" % url)

    summary, errs = scan_manifest(p, "2026-12-23", http_get=fake_401, tokens=_fake_tokens())
    assert not errs
    assert summary["error"] == 1 and summary["checked"] == 0, summary
    assert summary["items"][0]["state"] == "ERROR"
    assert summary["items"][0]["kind"] == "auth"
    rc = exit_code(summary)
    assert rc == 4, "401 应 rc=4，得 %d" % rc

    # 缺凭据（env 为空且 tokens.env 不存在）同样 rc=4，不算 skipped/unchanged
    empty_tokens = TokenStore(tokens_file="/nonexistent/tokens.env", environ={})
    summary2, _ = scan_manifest(p, "2026-12-23", http_get=_no_network, tokens=empty_tokens)
    assert summary2["error"] == 1 and summary2["items"][0]["kind"] == "auth", summary2
    assert exit_code(summary2) == 4, "缺凭据应 rc=4，得 %d" % exit_code(summary2)

    # 优先级：auth 与 network 同时存在 → 4
    p2 = _write_tsv(td, "auth+net.tsv", [
        _row(_selftest_row(id="auth1")),
        _row(_selftest_row(id="net1", watch_refs="issue#9")),
    ])

    def fake_mixed(url, headers, host=None, cache_dir=None):
        if url.endswith("/merge_requests/2022"):
            raise FetchError("auth", "HTTP 403 for %s" % url)
        raise FetchError("network", "HTTP 502 for %s" % url)

    summary3, _ = scan_manifest(p2, "2026-12-23", http_get=fake_mixed, tokens=_fake_tokens())
    assert exit_code(summary3) == 4, "auth>network 应 rc=4，得 %d" % exit_code(summary3)


def _sf_network_error(td):
    p = _write_tsv(td, "net.tsv", [_row(_selftest_row(id="net1"))])

    def fake_timeout(url, headers, host=None, cache_dir=None):
        raise FetchError("network", "网络错误 for %s: timed out" % url)

    summary, _ = scan_manifest(p, "2026-12-23", http_get=fake_timeout, tokens=_fake_tokens())
    assert summary["error"] == 1 and summary["items"][0]["state"] == "ERROR"
    rc = exit_code(summary)
    assert rc == 3, "超时应 rc=3，得 %d" % rc

    def fake_503(url, headers, host=None, cache_dir=None):
        raise FetchError("network", "HTTP 503 for %s" % url)

    summary2, _ = scan_manifest(p, "2026-12-23", http_get=fake_503, tokens=_fake_tokens())
    assert exit_code(summary2) == 3, "5xx 应 rc=3，得 %d" % exit_code(summary2)

    def fake_parse(url, headers, host=None, cache_dir=None):
        raise FetchError("parse", "JSON 解析失败 for %s" % url)

    summary3, _ = scan_manifest(p, "2026-12-23", http_get=fake_parse, tokens=_fake_tokens())
    assert exit_code(summary3) == 3, "解析坏应 rc=3，得 %d" % exit_code(summary3)


def _sf_token_no_leak(td):
    marker = "SELFTEST_TOKEN_%d_DO_NOT_LEAK" % os.getpid()
    p = _write_tsv(td, "leak.tsv", [_row(_selftest_row(id="leak1"))])
    tokens = TokenStore(tokens_file="/nonexistent/tokens.env",
                        environ={"GITLAB_TOKEN_GNOME": marker})

    def fake(url, headers, host=None, cache_dir=None):
        assert headers.get("PRIVATE-TOKEN") == marker, "未带上凭据"
        # 故意把 token 塞进错误文本，验证统一 redact
        raise FetchError("auth", "HTTP 401 for %s (token=%s)" % (url, marker))

    summary, _ = scan_manifest(p, "2026-12-23", http_get=fake, tokens=tokens)
    secrets = tokens.all_secrets() | {marker}
    human = redact(render_human(summary), secrets)
    js = redact(json.dumps(summary, ensure_ascii=False), secrets)
    assert exit_code(summary) == 4
    assert marker not in human, "夹具 token 出现在人类输出中"
    assert marker not in js, "夹具 token 出现在 JSON 输出中"
    assert "***" in js, "redact 未生效"


def _emit_fixture_summary(td, name, evidence_override=None):
    p = _write_tsv(td, name, [_row(_selftest_row(id="emit-row", watch_refs="issue#607"))])

    def fake(url, headers, host=None, cache_dir=None):
        if url.endswith("/issues/607"):
            return {"state": "closed"}
        raise AssertionError("unexpected url: %s" % url)

    summary, errs = scan_manifest(p, "2026-12-23", http_get=fake, tokens=_fake_tokens())
    assert not errs and summary is not None
    assert summary["actionable"] == 1 and summary["items"][0]["state"] == "ACTIONABLE", summary
    if evidence_override is not None:
        summary["items"][0]["evidence"] = evidence_override
    return summary


def _write_fake_taskboard(td, name, body):
    path = os.path.join(td, name)
    with open(path, "w", encoding="utf-8") as f:
        f.write(body)
    os.chmod(path, 0o755)
    return path


def _sf_emit_tasks_dry_run(td):
    summary = _emit_fixture_summary(td, "emit-dry.tsv")
    marker = os.path.join(td, "dry-called")
    binp = _write_fake_taskboard(
        td, "tb-dry.py",
        "#!/usr/bin/env python3\n"
        "open(%r, 'a').write('called\\n')\n" % marker)
    res = emit_tasks(summary, taskboard_bin=binp, dry_run=True)
    assert not os.path.exists(marker), "dry-run 真调了 taskboard"
    assert res["failed"] == 0 and res["emitted"] == 1, res
    assert len(res["tasks"]) == 1, res
    line = res["tasks"][0]["command_line"]
    for tok in ("create", "--draft", "--key upstream-watch:"):
        assert tok in line, "dry-run 命令行缺 %s: %s" % (tok, line)
    lines = render_emit_lines(res, dry_run=True)
    assert len(lines) == 1, lines
    assert "taskboard create" in lines[0].replace(binp, "taskboard"), lines[0]
    assert exit_code(summary) == 10, "dry-run 不应改 ACTIONABLE rc"


def _sf_emit_tasks_idempotent(td):
    summary = _emit_fixture_summary(td, "emit-idem.tsv")
    store = os.path.join(td, "tb-store.txt")
    body = "\n".join([
        "#!/usr/bin/env python3",
        "import os, sys",
        "store = %r" % store,
        "args = sys.argv[1:]",
        "key = ''",
        "for i, a in enumerate(args):",
        "    if a == '--key' and i + 1 < len(args):",
        "        key = args[i + 1]",
        "existing = []",
        "if os.path.exists(store):",
        "    with open(store, encoding='utf-8') as f:",
        "        existing = [l.strip() for l in f if l.strip()]",
        "if key in existing:",
        "    print('exists key=' + key)",
        "else:",
        "    with open(store, 'a', encoding='utf-8') as f:",
        "        f.write(key + '\\n')",
        "    print('created key=' + key)",
        "",
    ])
    binp = _write_fake_taskboard(td, "tb-idem.py", body)
    r1 = emit_tasks(summary, taskboard_bin=binp)
    r2 = emit_tasks(summary, taskboard_bin=binp)
    assert r1["failed"] == 0 and r2["failed"] == 0, (r1, r2)
    k1 = r1["tasks"][0]["key"]
    k2 = r2["tasks"][0]["key"]
    assert k1 == k2, "同事件重复扫描 key 变了: %s != %s" % (k1, k2)
    assert k1.startswith("upstream-watch:emit-row:"), k1
    assert len(k1.split(":")[-1]) == 12, "fingerprint 非 12 位短哈希: %s" % k1
    with open(store, encoding="utf-8") as f:
        lines = [l.strip() for l in f if l.strip()]
    assert lines == [k1], "fake taskboard 幂等下应仅 1 单，得 %r" % lines

    same_ev = _emit_fixture_summary(
        td, "emit-idem3.tsv",
        evidence_override="issue#607 closed（compare 得 99 个新提交）")
    r_same = emit_tasks(same_ev, taskboard_bin=binp)
    assert r_same["tasks"][0]["key"] == k1, "compare 计数变化不应换 key: %s" % r_same["tasks"][0]["key"]
    changed = _emit_fixture_summary(
        td, "emit-idem2.tsv",
        evidence_override="issue#607 closed; 上游 tag v0.60.0 新于基线 v0.59.0")
    r3 = emit_tasks(changed, taskboard_bin=binp)
    k3 = r3["tasks"][0]["key"]
    assert k3 != k1, "证据变化后 key 未变: %s" % k3
    assert r3["failed"] == 0, r3
    with open(store, encoding="utf-8") as f:
        lines2 = [l.strip() for l in f if l.strip()]
    assert len(lines2) == 2, "证据变化应新增一单，store=%r" % lines2


def _sf_emit_tasks_failure(td):
    summary = _emit_fixture_summary(td, "emit-fail.tsv")
    binp = _write_fake_taskboard(
        td, "tb-fail.sh", "#!/usr/bin/env sh\necho boom-nonzero >&2\nexit 1\n")
    res = emit_tasks(summary, taskboard_bin=binp)
    assert res["failed"] == 1 and res["emitted"] == 0, res
    t = res["tasks"][0]
    assert t["status"] == "error" and t["returncode"] == 1, t
    assert "boom-nonzero" in t["error"], "失败细节被吞: %r" % t["error"]
    base_rc = exit_code(summary)
    assert base_rc == 10, base_rc
    assert _apply_emit_rc(base_rc, res) == 3, "非零失败应 rc=3"

    def timeout_runner(cmd, timeout):
        raise subprocess.TimeoutExpired(cmd, timeout)

    res2 = emit_tasks(summary, taskboard_bin=binp, runner=timeout_runner, timeout=0.01)
    assert res2["failed"] == 1 and "TimeoutExpired" in res2["tasks"][0]["error"], res2
    assert _apply_emit_rc(base_rc, res2) == 3, "超时应 rc=3"


def _sf_fingerprint_normalization(td):
    base = {"id": "fp-row", "evidence": "issue#1 closed"}
    fp_base = evidence_fingerprint(base)
    # gitlab compare 计数变体
    gl_a = {"id": "fp-row",
            "evidence": "issue#1 closed; commit abc1234 不在基线 v1 内（compare 得 75 个新提交）"}
    gl_b = {"id": "fp-row",
            "evidence": "issue#1 closed; commit abc1234 不在基线 v1 内（compare 得 1 个新提交）"}
    assert evidence_fingerprint(gl_a) == evidence_fingerprint(gl_b), "gitlab compare 计数仍漂移"
    assert evidence_fingerprint(gl_a) != fp_base, "剔除计数后误把不同事件归一"
    # github 计数变体（`（N 个新提交）` 及英文 new commits）
    gh_a = {"id": "fp-row",
            "evidence": "issue#1 closed; commit abc1234 不在基线 v1 内（75 个新提交）"}
    gh_b = {"id": "fp-row",
            "evidence": "issue#1 closed; commit abc1234 不在基线 v1 内（3 个新提交）"}
    gh_c = {"id": "fp-row",
            "evidence": "issue#1 closed; commit abc1234 不在基线 v1 内 (3 new commits)"}
    assert evidence_fingerprint(gh_a) == evidence_fingerprint(gh_b), "github 计数变体漂移"
    assert evidence_fingerprint(gh_b) == evidence_fingerprint(gh_c), "英文 new commits 变体漂移"
    # branch head sha 易变项剔除，但 branch 名变化仍换 key
    br_a = {"id": "fp-row", "evidence": "branch main head 111111111111"}
    br_b = {"id": "fp-row", "evidence": "branch main head 222222222222"}
    br_c = {"id": "fp-row", "evidence": "branch next head 111111111111"}
    assert evidence_fingerprint(br_a) == evidence_fingerprint(br_b), "branch head sha 仍漂移"
    assert evidence_fingerprint(br_a) != evidence_fingerprint(br_c), "branch 变化未换 key"
    # 新事件换 key
    ev_new = {"id": "fp-row", "evidence": "issue#1 closed; 上游 tag v2 新于基线 v1"}
    assert evidence_fingerprint(ev_new) != fp_base, "新事件未换 key"


def _lore_atom(updated_list):
    entries = "".join(
        "<entry><updated>%s</updated><title>msg</title></entry>" % u
        for u in updated_list)
    return ('<?xml version="1.0" encoding="us-ascii"?>'
            '<feed xmlns="http://www.w3.org/2005/Atom">%s</feed>' % entries)


def _sf_lore_provider(td):
    p = _write_tsv(td, "lore.tsv", [_row(_selftest_row(
        id="lore1", provider="lore", upstream_project="lore.kernel.org/linux-sound",
        watch_refs="mid:abc@example.com", local_baseline="sound-for-7.5@f8943fa"))])

    calls = []

    def ok_text(url, headers, host=None, cache_dir=None):
        calls.append((url, headers, host))
        assert url == "https://lore.kernel.org/linux-sound/abc@example.com/t.atom", url
        assert headers.get("User-Agent") == "upstream-watch/1.0", headers
        return _lore_atom(["2026-12-22T12:32:32Z", "2026-12-22T12:44:26Z"])

    summary, errs = scan_manifest(p, "2026-12-23", http_get=_no_network,
                                  http_get_text=ok_text, tokens=_fake_tokens())
    assert not errs
    assert summary["checked"] == 1 and summary["error"] == 0, summary
    it = summary["items"][0]
    assert it["state"] == "UNCHANGED", it
    assert "lore thread abc@example.com msgs=2 latest=2026-12-22T12:44:26Z" in it["evidence"], it
    assert exit_code(summary) == 0, exit_code(summary)

    # local_baseline 可解析为时间 ⇒ 最新晚于基线 → ACTIONABLE
    p2 = _write_tsv(td, "lore-time.tsv", [_row(_selftest_row(
        id="lore2", provider="lore", upstream_project="lore.kernel.org/linux-sound",
        watch_refs="mid:abc@example.com", local_baseline="2026-12-01T00:00:00Z"))])
    s2, _ = scan_manifest(p2, "2026-12-23", http_get=_no_network,
                          http_get_text=ok_text, tokens=_fake_tokens())
    assert s2["items"][0]["state"] == "ACTIONABLE", s2
    assert exit_code(s2) == 10, exit_code(s2)

    # 网络失败 ⇒ ERROR kind=network，rc=3（不 skipped 不判绿）
    def net_fail(url, headers, host=None, cache_dir=None):
        raise FetchError("network", "网络错误 for %s: timed out" % url)

    s3, _ = scan_manifest(p, "2026-12-23", http_get=_no_network,
                          http_get_text=net_fail, tokens=_fake_tokens())
    assert s3["error"] == 1 and s3["items"][0]["state"] == "ERROR", s3
    assert s3["items"][0]["kind"] == "network", s3
    assert exit_code(s3) == 3, exit_code(s3)

    # 空线程 / 坏 Atom 响应 ⇒ ERROR kind=parse，rc=3
    for label, body in (
            ("empty", _lore_atom([])),
            ("bad", "<html><body>not xml"),
            ("blank", "   ")):
        def fake_body(url, headers, host=None, cache_dir=None, body=body):
            return body
        s4, _ = scan_manifest(p, "2026-12-23", http_get=_no_network,
                              http_get_text=fake_body, tokens=_fake_tokens())
        assert s4["error"] == 1 and s4["items"][0]["kind"] == "parse", (label, s4)
        assert exit_code(s4) == 3, (label, exit_code(s4))

    # 404（不存在的 mid）⇒ ERROR notfound，rc=3
    def not_found(url, headers, host=None, cache_dir=None):
        raise FetchError("notfound", "HTTP 404 for %s" % url)

    s5, _ = scan_manifest(p, "2026-12-23", http_get=_no_network,
                          http_get_text=not_found, tokens=_fake_tokens())
    assert s5["error"] == 1 and s5["items"][0]["kind"] == "notfound", s5
    assert exit_code(s5) == 3, exit_code(s5)

    # 坏 mid 引用 ⇒ ERROR parse，rc=3
    p_bad = _write_tsv(td, "lore-badmid.tsv", [_row(_selftest_row(
        id="lore3", provider="lore", upstream_project="lore.kernel.org/linux-sound",
        watch_refs="mid:not-a-mid"))])
    s6, _ = scan_manifest(p_bad, "2026-12-23", http_get=_no_network,
                          http_get_text=_no_network, tokens=_fake_tokens())
    assert s6["error"] == 1 and s6["items"][0]["kind"] == "parse", s6
    assert exit_code(s6) == 3, exit_code(s6)


def _sf_debian_provider(td):
    p = _write_tsv(td, "debian.tsv", [_row(_selftest_row(
        id="deb1", provider="debian", upstream_project="phosh",
        watch_refs="-", local_baseline="0.59.0"))])

    def ok_json(url, headers, host=None, cache_dir=None):
        assert url == "https://sources.debian.org/api/src/phosh/", url
        assert headers.get("User-Agent") == "upstream-watch/1.0", headers
        return {"package": "phosh", "versions": [
            {"version": "0.59.0-1", "suites": ["trixie"]},
            {"version": "0.60.0-1", "suites": ["sid"]},
        ]}

    s1, errs = scan_manifest(p, "2026-12-23", http_get=ok_json, tokens=_fake_tokens())
    assert not errs
    assert s1["items"][0]["state"] == "ACTIONABLE", s1
    assert "debian phosh 最新=0.60.0-1 > 基线 0.59.0" in s1["items"][0]["evidence"], s1
    assert exit_code(s1) == 10, exit_code(s1)

    # 最新 <= 基线 ⇒ UNCHANGED rc=0
    p2 = _write_tsv(td, "debian-same.tsv", [_row(_selftest_row(
        id="deb2", provider="debian", upstream_project="phosh",
        watch_refs="-", local_baseline="0.60.0"))])
    s2, _ = scan_manifest(p2, "2026-12-23", http_get=ok_json, tokens=_fake_tokens())
    assert s2["items"][0]["state"] == "UNCHANGED", s2
    assert exit_code(s2) == 0, exit_code(s2)

    # 网络失败 ⇒ ERROR network rc=3
    def net_fail(url, headers, host=None, cache_dir=None):
        raise FetchError("network", "HTTP 503 for %s" % url)

    s3, _ = scan_manifest(p, "2026-12-23", http_get=net_fail, tokens=_fake_tokens())
    assert s3["error"] == 1 and s3["items"][0]["kind"] == "network", s3
    assert exit_code(s3) == 3, exit_code(s3)

    # 空 versions / 坏响应 / 坏 JSON ⇒ ERROR parse rc=3
    bad_fixtures = [
        {"package": "phosh", "versions": []},
        {"package": "phosh", "versions": "nope"},
        {"package": "phosh"},
        ["not", "a", "dict"],
    ]
    for idx, resp in enumerate(bad_fixtures):
        def fake_resp(url, headers, host=None, cache_dir=None, resp=resp):
            return resp
        s4, _ = scan_manifest(p, "2026-12-23", http_get=fake_resp, tokens=_fake_tokens())
        assert s4["error"] == 1 and s4["items"][0]["kind"] == "parse", (idx, s4)
        assert exit_code(s4) == 3, (idx, exit_code(s4))

    def parse_fail(url, headers, host=None, cache_dir=None):
        raise FetchError("parse", "JSON 解析失败 for %s" % url)

    s5, _ = scan_manifest(p, "2026-12-23", http_get=parse_fail, tokens=_fake_tokens())
    assert s5["error"] == 1 and s5["items"][0]["kind"] == "parse", s5
    assert exit_code(s5) == 3, exit_code(s5)


_SELFTEST_CASES = [
    ("empty_skip", _sf_empty_skip),
    ("invalid_row", _sf_invalid_row),
    ("actionable_merged", _sf_actionable_merged),
    ("unchanged", _sf_unchanged),
    ("auth_error", _sf_auth_error),
    ("network_error", _sf_network_error),
    ("token_no_leak", _sf_token_no_leak),
    ("emit_tasks_dry_run", _sf_emit_tasks_dry_run),
    ("emit_tasks_idempotent", _sf_emit_tasks_idempotent),
    ("emit_tasks_failure", _sf_emit_tasks_failure),
    ("fingerprint_normalization", _sf_fingerprint_normalization),
    ("lore_provider", _sf_lore_provider),
    ("debian_provider", _sf_debian_provider),
]


def run_selftest():
    global_secrets = TokenStore().all_secrets()
    passed = 0
    failed = 0
    with tempfile.TemporaryDirectory(prefix="upstream-watch-selftest-") as td:
        for name, fn in _SELFTEST_CASES:
            try:
                fn(td)
                print("SELFTEST %s ok" % name)
                passed += 1
            except Exception as e:
                msg = redact("%s: %s" % (type(e).__name__, e), global_secrets)
                print("SELFTEST %s FAIL %s" % (name, msg))
                failed += 1
    print("SELFTEST pass=%d fail=%d" % (passed, failed))
    return 0 if failed == 0 else 1


# ---------------------------------------------------------------- CLI

EPILOG = """\
示例：
  upstream/scripts/upstream-watch.py --validate
  upstream/scripts/upstream-watch.py --check
  upstream/scripts/upstream-watch.py --check --json
  upstream/scripts/upstream-watch.py --check --emit-tasks --dry-run
  upstream/scripts/upstream-watch.py --selftest       # 纯离线，黑洞代理下也 rc=0
退出码（--check）：0 无变化 / 10 actionable / 2 schema 错 / 3 网络坏或建单失败 / 4 凭据或认证错 / 6 SKIP
"""


def build_parser():
    ap = argparse.ArgumentParser(
        prog="upstream-watch.py",
        description="全仓上游跟踪清单只读扫描器（--check / --json / --validate / --selftest）",
        epilog=EPILOG,
        formatter_class=argparse.RawDescriptionHelpFormatter,
    )
    ap.add_argument("--manifest", default=DEFAULT_MANIFEST,
                    help="清单 TSV 路径（默认 %s）" % DEFAULT_MANIFEST)
    ap.add_argument("--check", action="store_true", help="扫描并按退出码语义返回")
    ap.add_argument("--json", action="store_true", help="输出单个 JSON 对象")
    ap.add_argument("--validate", action="store_true", help="只做离线 schema 校验")
    ap.add_argument("--selftest", action="store_true", help="纯离线自检（不联网）")
    ap.add_argument("--only-topic", default=None, help="只扫指定 topic")
    ap.add_argument("--date", default=None, help="覆盖今天（YYYY-MM-DD）")
    ap.add_argument("--cache-dir", default=None, help="原始 API 响应落盘缓存目录")
    ap.add_argument("--emit-tasks", action="store_true",
                    help="对每个 ACTIONABLE 执行 taskboard create（--key 幂等，--draft）")
    ap.add_argument("--dry-run", action="store_true",
                    help="配合 --emit-tasks：只打印命令，不执行 taskboard")
    ap.add_argument("--taskboard-bin", default=None,
                    help="taskboard 可执行文件（默认 env UPSTREAM_WATCH_TASKBOARD 或 taskboard）")
    return ap


def run(argv=None):
    ap = build_parser()
    args = ap.parse_args(argv)

    if args.selftest:
        return run_selftest()

    today = args.date or datetime.date.today().isoformat()
    if not DATE_RE.match(today):
        print("坏 --date（需 YYYY-MM-DD）: %s" % today, file=sys.stderr)
        return 2
    try:
        datetime.date.fromisoformat(today)
    except ValueError:
        print("非法 --date: %s" % today, file=sys.stderr)
        return 2

    tokens = TokenStore()
    secrets = tokens.all_secrets()

    if args.validate:
        rows, errors = validate_manifest(args.manifest)
        if errors:
            print(redact("VALIDATE FAIL (%s)" % args.manifest, secrets))
            for e in errors:
                print("  " + redact(e, secrets))
            return 2
        print("VALIDATE OK rows=%d manifest=%s" % (len(rows), args.manifest))
        return 0

    summary, errors = scan_manifest(
        args.manifest,
        today,
        only_topic=args.only_topic,
        cache_dir=args.cache_dir,
        tokens=tokens,
    )
    if errors:
        print(redact("SCHEMA ERROR (%s)" % args.manifest, secrets), file=sys.stderr)
        for e in errors:
            print("  " + redact(e, secrets), file=sys.stderr)
        return 2

    if args.dry_run and not args.emit_tasks:
        print("NOTE: --dry-run 只在 --emit-tasks 下生效（本次仍执行只读扫描）", file=sys.stderr)

    emit_result = None
    if args.emit_tasks:
        emit_result = emit_tasks(
            summary,
            taskboard_bin=resolve_taskboard_bin(args.taskboard_bin),
            dry_run=args.dry_run,
        )
        summary["emitted"] = emit_result["emitted"]
        if emit_result["failed"]:
            summary["emit_failed"] = emit_result["failed"]
        summary["tasks"] = emit_result["tasks"]

    if args.json:
        print(redact(json.dumps(summary, ensure_ascii=False, indent=2), secrets))
    else:
        print(redact(render_human(summary), secrets))
        if emit_result is not None:
            for line in render_emit_lines(emit_result, dry_run=args.dry_run):
                print(redact(line, secrets))
            if emit_result["failed"]:
                for t in emit_result["tasks"]:
                    if t["status"] == "error":
                        print(redact("EMIT FAIL %s key=%s rc=%s: %s" % (
                            t["id"], t["key"], t["returncode"], t.get("error", "")),
                            secrets), file=sys.stderr)

    rc = exit_code(summary)
    return _apply_emit_rc(rc, emit_result)


def main():
    sys.exit(run())


if __name__ == "__main__":
    main()
