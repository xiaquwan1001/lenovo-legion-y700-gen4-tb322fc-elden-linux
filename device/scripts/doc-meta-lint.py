#!/usr/bin/env python3
"""doc-meta-lint.py — 元层精简：文档 TTL 字段清零 + meta docs 文本指针检查。

口径（.pi/plans/meta-slim-20261223/PLAN.md）：
  - 纯文本 md 不记录时效字段（status/verified_at/review_after/source_commit），
    时效信息在 kb（repo=y700-elden, tags=doc-ttl）。
  - meta docs 的文档指针只能指向 `git log -- <path>` / 机器脚本命令，禁止
    `见/详见/权威/总则/标准见/索引` + `*.md` 与 `§` 段号指针。
  - 扫描面：meta docs + 全仓非 archive/peer 面 *.md 的 TTL 字段。
  - `--selftest`：空夹具 ⇒ SKIP(3)；坏 TTL 必红；文本指针必红；好样本 PASS。
输出数字：scanned=<n> ttl_hits=<n> pointer_hits=<n> kb_doc_ttl=<n>
"""
import argparse
import glob
import os
import re
import shutil
import subprocess
import sys
import tempfile

TTL_KEYS = ("status", "verified_at", "review_after", "source_commit")
FM_RE = re.compile(r"\A---\s*\n(.*?)\n---\s*(?:\n|\Z)", re.S)
TTL_LINE_RE = re.compile(r"^\s*(%s)\s*:" % "|".join(TTL_KEYS))
POINTER_CUES = re.compile(
    r"(详见|参见|见|权威|总则|标准见|为准|索引|数据来源|来源见|说明见|边界节|清单|口径)"
)
ALLOWED_CMD_RE = re.compile(r"`?git\s+(?:-C\s+\S+\s+)?log\b[^`\n]*`?")
# peer / archive 面不属本 lane 写面
SKIP_PATH_PARTS = ("/.git/", "/archive/", "/out/", "/node_modules/")
SKIP_PREFIXES = (
    "device/wt/", "device/logs/", "device/runs/", "device/backup/", "device/out/",
    "kernel/cache/", "out/", "build/", "device/external/",
)
PEER_PREFIXES = (
    "device/docs/UPSTREAM-WATCH/",
    "device/drafts/upstream-watch-20261223/",
    "kernel/upstream/",
    ".pi/plans/upstream-watch",
)
PEER_EXACT = {"upstream/reports/upstream-watch-20261223.md"}


def repo_root_default():
    try:
        out = subprocess.check_output(
            ["git", "-C", os.path.dirname(os.path.abspath(__file__)), "rev-parse", "--show-toplevel"],
            text=True,
            stderr=subprocess.DEVNULL,
        )
        return out.strip()
    except Exception:
        return os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))


def meta_docs(root):
    paths = ["AGENTS.md", "README.md", "kernel/MODULAR-BOUNDARY.md"]
    for topic in ("device", "kernel", "phosh", "droidloom", "waydroid", "atl", "ime", "gaming"):
        for name in ("README.md", "TRAJECTORY.md", "MIGRATION.md"):
            paths.append(f"{topic}/{name}")
    paths += glob.glob(os.path.join(root, "*/external/projects/armlinux-*/TRAJECTORY.md"))
    out = []
    for p in paths:
        full = p if os.path.isabs(p) else os.path.join(root, p)
        if os.path.isfile(full):
            out.append(os.path.relpath(full, root).replace(os.sep, "/"))
    return sorted(set(out))


def skipped(rel):
    if rel in PEER_EXACT:
        return True
    if rel.startswith(PEER_PREFIXES):
        return True
    if rel.startswith(SKIP_PREFIXES):
        return True
    p = "/" + rel
    if any(part in p for part in SKIP_PATH_PARTS):
        return True
    return False


def all_md(root):
    out = []
    for dirpath, dirnames, filenames in os.walk(root):
        dirnames[:] = [d for d in dirnames if d not in (".git", "out", "node_modules")]
        for name in filenames:
            if not name.endswith(".md"):
                continue
            full = os.path.join(dirpath, name)
            rel = os.path.relpath(full, root).replace(os.sep, "/")
            if skipped(rel):
                continue
            out.append(rel)
    return sorted(out)


def ttl_hits_in_text(text):
    hits = []
    fm_end = 0
    m = FM_RE.match(text)
    if m:
        fm_end = m.end()
        for idx, line in enumerate(m.group(1).splitlines(), start=2):
            k = line.split(":", 1)[0].strip()
            if k in TTL_KEYS:
                hits.append(idx)
    for idx, line in enumerate(text.splitlines(), start=1):
        if idx <= text[:fm_end].count("\n"):
            continue
        if TTL_LINE_RE.match(line):
            hits.append(idx)
    return sorted(set(hits))


def pointer_hits_in_text(text):
    hits = []
    for idx, line in enumerate(text.splitlines(), start=1):
        if "§" in line:
            hits.append((idx, "section"))
            continue
        cleaned = ALLOWED_CMD_RE.sub("", line)
        if ".md" in cleaned and POINTER_CUES.search(cleaned):
            hits.append((idx, "md-pointer"))
    return hits


def kb_doc_ttl_count():
    try:
        out = subprocess.run(
            ["kb", "query", "--repo", "y700-elden", "--tag", "doc-ttl", "--all",
             "--limit", "500", "doc-ttl"],
            capture_output=True,
            text=True,
            timeout=15,
        )
    except Exception:
        return 0
    return sum(1 for line in out.stdout.splitlines() if line.startswith("#"))


def scan(root, quiet_kb=False):
    meta = meta_docs(root)
    md = all_md(root)
    ttl = []
    for rel in md:
        try:
            with open(os.path.join(root, rel), encoding="utf-8", errors="replace") as f:
                text = f.read()
        except OSError:
            continue
        for ln in ttl_hits_in_text(text):
            ttl.append((rel, ln))
    ptr = []
    for rel in meta:
        try:
            with open(os.path.join(root, rel), encoding="utf-8", errors="replace") as f:
                text = f.read()
        except OSError:
            continue
        for ln, kind in pointer_hits_in_text(text):
            ptr.append((rel, ln, kind))
    kb_count = 0 if quiet_kb else kb_doc_ttl_count()
    return {
        "meta": meta,
        "md": md,
        "ttl": ttl,
        "ptr": ptr,
        "kb_doc_ttl": kb_count,
    }


def run_normal(root):
    if not all_md(root):
        print("SKIP: 空夹具（无 md 可扫）")
        return 3
    res = scan(root)
    print(
        "doc-meta-lint scanned=%d ttl_hits=%d pointer_hits=%d kb_doc_ttl=%d"
        % (len(res["md"]), len(res["ttl"]), len(res["ptr"]), res["kb_doc_ttl"])
    )
    for rel, ln in res["ttl"]:
        print("TTL %s:%d" % (rel, ln))
    for rel, ln, kind in res["ptr"]:
        print("POINTER %s:%d %s" % (rel, ln, kind))
    return 0 if not res["ttl"] and not res["ptr"] else 1


def run_selftest():
    passed = 0
    failed = 0
    tmp = tempfile.mkdtemp(prefix="doc-meta-lint-selftest-")
    try:
        # 1) 空夹具 ⇒ SKIP 退出码 3（不得 PASS）
        empty = os.path.join(tmp, "empty")
        os.makedirs(empty)
        rc_empty = run_normal(empty)
        if rc_empty == 3:
            print("CASE empty_skip PASS rc=3")
            passed += 1
        else:
            print("CASE empty_skip FAIL rc=%d" % rc_empty)
            failed += 1

        # 2) 坏 TTL 必红
        bad_ttl = os.path.join(tmp, "bad_ttl")
        os.makedirs(bad_ttl)
        with open(os.path.join(bad_ttl, "notes.md"), "w", encoding="utf-8") as f:
            f.write("---\nstatus: active\nverified_at: 2026-12-23\nreview_after: 2027-03-23\n---\n# x\n")
        res = scan(bad_ttl, quiet_kb=True)
        if res["ttl"] and not res["ptr"]:
            print("CASE bad_ttl PASS ttl_hits=%d" % len(res["ttl"]))
            passed += 1
        else:
            print("CASE bad_ttl FAIL ttl_hits=%d" % len(res["ttl"]))
            failed += 1

        # 3) 文本指针必红（*.md 指针 + §）
        bad_ptr = os.path.join(tmp, "bad_ptr")
        os.makedirs(bad_ptr)
        with open(os.path.join(bad_ptr, "AGENTS.md"), "w", encoding="utf-8") as f:
            f.write("# rules\n- 详见 `device/docs/DEVICE/README.md` §2.2。\n")
        res2 = scan(bad_ptr, quiet_kb=True)
        if res2["ptr"] and not res2["ttl"]:
            print("CASE bad_pointer PASS pointer_hits=%d" % len(res2["ptr"]))
            passed += 1
        else:
            print("CASE bad_pointer FAIL pointer_hits=%d" % len(res2["ptr"]))
            failed += 1

        # 4) 好样本 PASS（git log 指针允许）
        good = os.path.join(tmp, "good")
        os.makedirs(good)
        with open(os.path.join(good, "AGENTS.md"), "w", encoding="utf-8") as f:
            f.write("# rules\n- 口径复核 `git log -3 -- AGENTS.md`。\n- 脚本 `python3 x.py`。\n")
        res3 = scan(good, quiet_kb=True)
        if not res3["ttl"] and not res3["ptr"]:
            print("CASE good_sample PASS")
            passed += 1
        else:
            print("CASE good_sample FAIL ttl=%d ptr=%d" % (len(res3["ttl"]), len(res3["ptr"])))
            failed += 1

        # 5) 正常模式空夹具再验一次退出码契约
        print("SELFTEST pass=%d fail=%d" % (passed, failed))
        return 0 if failed == 0 and passed >= 4 else 1
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--selftest", action="store_true")
    ap.add_argument("--root", default=None)
    args = ap.parse_args()
    if args.selftest:
        return run_selftest()
    root = args.root or repo_root_default()
    return run_normal(root)


if __name__ == "__main__":
    sys.exit(main())
