#!/usr/bin/env python3
"""upstream-dup-check.py — 发前重复性门（G11；2026-12-18 camss v3 撞 e7c03fedf123a 后新增）。

查两面：
  ① 维护者树：按补丁改动路径匹配 upstream/versions/dup-check-trees.tsv 的 (prefix -> GitLab
     project/ref)，取该路径最近提交；若提交 message 含补丁 hunk 头里的函数名 ⇒ 判红。
  ② lore：按「函数名 + 补丁正文里最长的特色标识符」搜 lore（排除作者本人），
     命中非本方的 `[PATCH ...]`（非 Re:）⇒ 判红。

判据不能空转：路径无映射 / 网络不可达 / 夹具缺失或非法 ⇒ WARN（rc=2，未判定），
不打印 GREEN；只有真实查询成功且零命中才是 GREEN（rc=0）。判红 rc=1。

用法：
  kernel/upstream/scripts/upstream-dup-check.py --series patches/upstream/<dir>
  kernel/upstream/scripts/upstream-dup-check.py --name <名> --patch <a.patch> [--patch ...]
  kernel/upstream/scripts/upstream-dup-check.py --selftest
"""
import argparse
import json
import os
import re
import subprocess
import sys
import tempfile
from datetime import datetime, timedelta, timezone
import urllib.parse
import urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(HERE)
DEFAULT_TREE_CONFIG = os.path.abspath(os.path.join(HERE, "..", "..", "..", "device", "versions", "dup-check-trees.tsv"))
MAILCTL = os.path.join(REPO, "scripts", "mailctl.py")
OUR_EMAIL = "xiaqinghuan@mail.ustc.edu.cn"
FIXTURE_ENV = "DUP_CHECK_FIXTURE_DIR"

STOP = frozenset("""a an and are as at be by for from has have in into is it its
not of on or that the their this to was were will with without change changes
patch patches commit commits when which while after before only also same than
such then there these those they use used using make makes made set sets get gets
return returns error errors path paths function functions caller callers""".split())


def read_patches(paths):
    subjects = []
    file_paths = set()
    symbols = []
    tokens = []
    froms = set()
    for p in paths:
        if not os.path.isfile(p):
            continue
        raw = open(p, encoding="utf-8", errors="replace").read()
        # commit message = before first standalone '---'
        head_and_msg = raw.split("\n---\n", 1)[0]
        subj = ""
        for line in head_and_msg.splitlines():
            if line.startswith("Subject: "):
                subj = line[len("Subject: "):].strip()
                break
        if subj:
            subjects.append(subj)
        # headers until first blank line; body after it
        parts = re.split(r"\n\s*\n", head_and_msg, maxsplit=1)
        header = parts[0] if parts else ""
        body = parts[1] if len(parts) > 1 else ""
        for line in header.splitlines():
            if line.startswith(("Signed-off-by: ", "Reviewed-by: ", "From: ")):
                m = re.search(r"<([^>]+)>", line)
                if m:
                    froms.add(m.group(1).lower())
        for line in body.splitlines():
            if line.startswith(("Signed-off-by:", "Reviewed-by:", "Fixes:", "Cc:")):
                continue
            # identifiers from message body (favouring long/underscored ones)
            for w in re.findall(r"[A-Za-z_][A-Za-z0-9_]{5,}", line):
                lw = w.lower()
                if lw in STOP:
                    continue
                if re.match(r"^[0-9a-fA-F]{12,}$", w):
                    continue
                if "_" in w or len(w) >= 10:
                    tokens.append(w)
        # diff files
        for m in re.finditer(r"^diff --git a/(\S+) b/(\S+)", raw, re.M):
            for fp in (m.group(1), m.group(2)):
                if fp != "/dev/null":
                    file_paths.add(fp)
        # function names from hunk headers (trailing context after @@ ... @@)
        for m in re.finditer(r"^@@ [^@]+ @@ ?(.*)$", raw, re.M):
            tail = m.group(1)
            fm = re.search(r"\b([A-Za-z_][A-Za-z0-9_]*)\s*\(", tail)
            if fm:
                name = fm.group(1)
                if name not in symbols:
                    symbols.append(name)
    if not symbols:
        # fallback: underscored identifiers in subjects/body
        for t in tokens:
            if "_" in t and t not in symbols:
                symbols.append(t)
                break
    # distinctive second token: longest body identifier that is not a symbol
    second = ""
    for t in sorted(set(tokens), key=lambda x: (-len(x), x)):
        if t not in symbols:
            second = t
            break
    return {
        "subjects": subjects,
        "paths": sorted(file_paths),
        "symbols": symbols,
        "second": second,
        "authors": froms or {OUR_EMAIL},
    }


def load_tree_config(path):
    rows = []
    if not os.path.isfile(path):
        return rows
    for line in open(path, encoding="utf-8"):
        line = line.rstrip("\n")
        if not line.strip() or line.lstrip().startswith("#"):
            continue
        cols = line.split("\t")
        if len(cols) < 4:
            continue
        rows.append({"prefix": cols[0], "api": cols[1].rstrip("/"),
                     "project": cols[2], "ref": cols[3]})
    return rows


def query_tree(api, project, ref, path, timeout):
    q = urllib.parse.urlencode({"ref_name": ref, "path": path, "per_page": 50})
    url = "%s/projects/%s/repository/commits?%s" % (
        api, urllib.parse.quote(project, safe=""), q)
    req = urllib.request.Request(url, headers={"User-Agent": "elden-dup-check/1"})
    with urllib.request.urlopen(req, timeout=timeout) as r:
        data = json.loads(r.read().decode("utf-8"))
    if not isinstance(data, list):
        raise ValueError("unexpected API payload")
    return data


def query_lore(query, timeout):
    p = subprocess.run([sys.executable, MAILCTL, "lore-search", query],
                       stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True,
                       timeout=timeout)
    if p.returncode != 0:
        raise RuntimeError("mailctl lore-search rc=%d: %s" % (
            p.returncode, (p.stderr or p.stdout).strip()[:200]))
    hits = []
    lines = p.stdout.splitlines()
    for i, line in enumerate(lines):
        s = line.strip()
        if not s.startswith("· "):
            continue
        title = s[2:].strip()
        date = url = ""
        for j in range(i + 1, min(i + 4, len(lines))):
            if "|" in lines[j]:
                left, right = lines[j].split("|", 1)
                date = left.strip()
                url = right.strip()
                break
        hits.append({"title": title, "date": date, "url": url})
    return hits


def selftest():
    okc = failc = 0

    def chk(name, cond):
        nonlocal okc, failc
        if cond:
            okc += 1
            print("selftest ok: " + name)
        else:
            failc += 1
            print("selftest FAIL: " + name)

    with tempfile.TemporaryDirectory(prefix="dup-check-selftest.") as td:
        patch = os.path.join(td, "0001-test.patch")
        open(patch, "w").write("""From 0 Mon Sep 17 00:00:00 2001
From: Someone <someone@example.org>
Subject: [PATCH 1/1] media: qcom: camss: csid: fix unwind

csid_set_power() misses pm_runtime_resume_and_get cleanup.

---
diff --git a/drivers/media/platform/qcom/camss/camss-csid.c b/drivers/media/platform/qcom/camss/camss-csid.c
--- a/drivers/media/platform/qcom/camss/camss-csid.c
+++ b/drivers/media/platform/qcom/camss/camss-csid.c
@@ -696,7 +696,7 @@ static int csid_set_power(struct v4l2_subdev *sd, int on)
-old
+new
""")
        conf = os.path.join(td, "trees.tsv")
        open(conf, "w").write(
            "drivers/media/platform/qcom/camss/\thttp://127.0.0.1:9\tdemo/camss\tcamss-next\n")
        fix = os.path.join(td, "fix")
        os.makedirs(fix)
        recent_date = (datetime.now(timezone.utc) - timedelta(days=30)).strftime("%Y-%m-%dT%H:%M:%SZ")
        env = dict(os.environ)
        env[FIXTURE_ENV] = fix

        def run(fixture_tree=None, fixture_lore=None, config=conf):
            for f in ("tree.json", "lore.txt"):
                try:
                    os.unlink(os.path.join(fix, f))
                except OSError:
                    pass
            if fixture_tree is not None:
                open(os.path.join(fix, "tree.json"), "w").write(fixture_tree)
            if fixture_lore is not None:
                open(os.path.join(fix, "lore.txt"), "w").write(fixture_lore)
            p = subprocess.run(
                [sys.executable, os.path.abspath(__file__), "--name", "selftest",
                 "--patch", patch, "--tree-config", config],
                stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, env=env)
            return p.returncode, p.stdout

        rc, out = run('[]', "")
        chk("clean query ⇒ GREEN rc=0", rc == 0 and "VERDICT: GREEN" in out)
        rc, out = run(json.dumps([{
            "id": "e7c03fedf123a", "title": "csid: release parent device on power-on failure",
            "message": "csid_set_power() acquires a reference on the parent device",
            "committed_date": recent_date}]), "")
        chk("maintainer commit mentions csid_set_power ⇒ RED rc=1",
            rc == 1 and "VERDICT: RED" in out and "e7c03fedf123" in out)
        rc, out = run(json.dumps([{
            "id": "aaaa", "title": "unrelated", "message": "touches another function",
            "committed_date": recent_date}]),
            " · [PATCH v2 3/5] media: qcom: camss: csid: release parent device on failure\n"
            "     %s | https://lore.kernel.org/all/msg\n" % recent_date)
        chk("lore external [PATCH] hit ⇒ RED rc=1",
            rc == 1 and "VERDICT: RED" in out and "lore" in out.lower())
        rc, out = run(None, None)
        chk("missing fixture ⇒ WARN rc=2, never GREEN",
            rc == 2 and "VERDICT: WARN" in out and "VERDICT: GREEN" not in out)
        rc, out = run("{not json", "")
        chk("malformed fixture ⇒ WARN rc=2, never GREEN",
            rc == 2 and "VERDICT: WARN" in out and "VERDICT: GREEN" not in out)
        conf2 = os.path.join(td, "trees-empty.tsv")
        open(conf2, "w").write("# no mapping\n")
        rc, out = run('[]', "", config=conf2)
        chk("no maintainer-tree mapping ⇒ WARN rc=2 (skip, not pass)",
            rc == 2 and "VERDICT: WARN" in out and "VERDICT: GREEN" not in out)
    print("upstream-dup-check selftest: %d ok, %d FAIL" % (okc, failc))
    return 0 if failc == 0 else 1


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--series")
    ap.add_argument("--patch", action="append", default=[])
    ap.add_argument("--name", default="")
    ap.add_argument("--tree-config", default=DEFAULT_TREE_CONFIG)
    ap.add_argument("--timeout", type=int, default=40)
    ap.add_argument("--since-days", type=int, default=365)
    ap.add_argument("--selftest", action="store_true")
    args = ap.parse_args()
    if args.selftest:
        return selftest()

    patches = list(args.patch)
    if args.series:
        if not os.path.isdir(args.series):
            print("ERROR: series dir not found: %s" % args.series, file=sys.stderr)
            return 2
        sd = args.series
        found = sorted(f for f in os.listdir(sd)
                       if f.endswith(".patch") and os.path.isfile(os.path.join(sd, f)))
        if not found and os.path.isdir(os.path.join(sd, "series")):
            sub = os.path.join(sd, "series")
            found = [os.path.join("series", f) for f in sorted(os.listdir(sub))
                     if f.endswith(".patch") and os.path.isfile(os.path.join(sub, f))]
        patches += [os.path.join(sd, f) for f in found]
    name = args.name or (os.path.basename(args.series.rstrip("/")) if args.series else "series")
    if not patches:
        print("ERROR: no patches given", file=sys.stderr)
        return 2

    info = read_patches(patches)
    print("== upstream-dup-check: %s (%d patch%s)" % (name, len(patches),
                                                       "" if len(patches) == 1 else "es"))
    print("   paths: " + ", ".join(info["paths"])[:300])
    print("   symbols: " + ", ".join(info["symbols"][:6]))
    print("   second token: " + (info["second"] or "（无）"))
    if not info["paths"]:
        print("   WARN: no diff paths in patches")
        print("VERDICT: WARN")
        return 2

    cfg = load_tree_config(args.tree_config)
    matched = []
    for P in info["paths"]:
        for row in cfg:
            if P.startswith(row["prefix"]):
                matched.append((P, row))
                break
    if not matched:
        print("   WARN: no maintainer-tree mapping for touched paths (upstream/versions/dup-check-trees.tsv)")
        print("VERDICT: WARN")
        return 2

    fixture = os.environ.get(FIXTURE_ENV)
    cutoff = datetime.now(timezone.utc) - timedelta(days=max(0, args.since_days))

    def recent(date_str):
        if args.since_days <= 0:
            return True
        try:
            s = (date_str or "").strip().replace("Z", "+00:00")
            dt = datetime.fromisoformat(s)
            if dt.tzinfo is None:
                dt = dt.replace(tzinfo=timezone.utc)
            return dt >= cutoff
        except Exception:
            return False

    reds, warns = [], []
    for P, row in matched:
        print("   tree: %s -> %s@%s" % (row["prefix"], row["project"], row["ref"]))
        try:
            if fixture:
                tp = os.path.join(fixture, "tree.json")
                if not os.path.isfile(tp):
                    raise RuntimeError("fixture tree.json missing")
                commits = json.load(open(tp, encoding="utf-8"))
                if not isinstance(commits, list):
                    raise ValueError("fixture tree.json not a list")
            else:
                commits = query_tree(row["api"], row["project"], row["ref"], P,
                                     args.timeout)
        except Exception as e:
            warns.append("maintainer tree query failed for %s: %s" % (P, e))
            continue
        for c in commits[:50]:
            if not recent(c.get("committed_date") or ""):
                continue
            msg = c.get("message") or c.get("title") or ""
            for sym in info["symbols"]:
                if re.search(r"\b%s\b" % re.escape(sym), msg):
                    reds.append("maintainer tree %s@%s has %s (%s): %s" % (
                        row["project"], row["ref"], c.get("id", "?")[:12],
                        (c.get("committed_date") or "")[:10], c.get("title", "")))
                    break

    # lore: only when we have at least one symbol
    if not info["symbols"]:
        warns.append("no function symbol extracted; lore search skipped")
    else:
        for sym in info["symbols"][:3]:
            q = sym
            if info["second"]:
                q += " " + info["second"]
            q += " -f:" + OUR_EMAIL.split("@")[0]
            print("   lore: %s" % q)
            try:
                if fixture:
                    lp = os.path.join(fixture, "lore.txt")
                    if not os.path.isfile(lp):
                        raise RuntimeError("fixture lore.txt missing")
                    lines = open(lp, encoding="utf-8").read().splitlines()
                    hits = []
                    for i, line in enumerate(lines):
                        s = line.strip()
                        if not s.startswith("· "):
                            continue
                        title = s[2:].strip()
                        date = url = ""
                        for j in range(i + 1, min(i + 4, len(lines))):
                            if "|" in lines[j]:
                                left, right = lines[j].split("|", 1)
                                date, url = left.strip(), right.strip()
                                break
                        hits.append({"title": title, "date": date, "url": url})
                else:
                    hits = query_lore(q, args.timeout)
            except Exception as e:
                warns.append("lore query failed for %s: %s" % (sym, e))
                continue
            seen = set()
            for h in hits:
                t = h["title"]
                if not re.search(r"\[PATCH", t):
                    continue
                if re.match(r"(?i)^Re:\s*\[PATCH", t):
                    continue
                if not recent(h["date"]):
                    continue
                key = (h["url"], t)
                if key in seen:
                    continue
                seen.add(key)
                reds.append("lore external patch: %s | %s | %s" % (
                    h["date"], h["url"], t))
                if len(seen) >= 10:
                    break

    for r in reds:
        print("   RED: " + r)
    for w in warns:
        print("   WARN: " + w)
    if reds:
        print("VERDICT: RED")
        return 1
    if warns:
        print("VERDICT: WARN")
        return 2
    print("VERDICT: GREEN")
    return 0


if __name__ == "__main__":
    sys.exit(main())
