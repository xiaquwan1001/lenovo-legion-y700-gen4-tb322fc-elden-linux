#!/usr/bin/env python3
"""TRAJECTORY 元数据门：纯文本无 TTL 字段 + kb 有有效 doc-ttl 条目。

口径（TTL 迁出纯文本到 kb）：
  - `TRAJECTORY.md` 只留方向/判据/未决正文，不记录时效字段
    （status/verified_at/review_after/source_commit）。
  - 时效信息在 kb：claim = `doc-ttl:<相对主仓根的路径>`，
    tag=doc-ttl，status=active 且未过 review_after。
  - 空夹具不得 PASS：缺文件 ⇒ SKIP(3)；空文件 ⇒ FAIL(1)；TTL 字段残留 ⇒ FAIL(1)；
    kb 无有效 doc-ttl 条目 ⇒ FAIL(1)。

用法:
  python3 tools/trajectory-check.py            # 检查本仓 TRAJECTORY.md
  python3 tools/trajectory-check.py --selftest # 自测（空夹具不得 PASS；坏样本必红）
  python3 tools/trajectory-check.py --file PATH [--kb-claim REL]

退出码：0 通过；1 失败；3 SKIP（找不到 TRAJECTORY.md）。
"""
import argparse
import os
import re
import shutil
import subprocess
import sys
import tempfile

TTL_KEYS = ("status", "verified_at", "review_after", "source_commit")
FM_RE = re.compile(r"\A---\s*\n(.*?)\n---\s*(?:\n|\Z)", re.S)
TTL_LINE_RE = re.compile(r"^\s*(%s)\s*:" % "|".join(TTL_KEYS))


def ttl_hits(text):
    """返回 TTL 字段所在行号（front-matter 与正文裸字段都算命中）。"""
    hits = []
    fm_end = 0
    m = FM_RE.match(text)
    if m:
        fm_end = m.end()
        for idx, line in enumerate(m.group(1).splitlines(), start=2):
            key = line.split(":", 1)[0].strip()
            if key in TTL_KEYS:
                hits.append(idx)
    fm_lines = text[:fm_end].count("\n")
    for idx, line in enumerate(text.splitlines(), start=1):
        if idx <= fm_lines:
            continue
        if TTL_LINE_RE.match(line):
            hits.append(idx)
    return sorted(set(hits))


def find_main_root(path):
    """向上找主仓根（有 AGENTS.md 的祖先目录）。"""
    cur = os.path.dirname(os.path.abspath(path))
    while True:
        if os.path.isfile(os.path.join(cur, "AGENTS.md")):
            return cur
        parent = os.path.dirname(cur)
        if parent == cur:
            return None
        cur = parent


def default_claim_rel(path):
    main_root = find_main_root(path)
    if not main_root:
        return None
    rel = os.path.relpath(os.path.abspath(path), main_root)
    return rel.replace(os.sep, "/")


def kb_lookup(claim):
    """kb 中是否存在有效（active 且未过 review_after）的 doc-ttl 条目。"""
    try:
        proc = subprocess.run(
            ["kb", "query", "--kind", "decision",
             "--tag", "doc-ttl", "--limit", "20", claim],
            capture_output=True,
            text=True,
            timeout=15,
        )
    except (OSError, subprocess.SubprocessError) as exc:
        print(f"TRAJECTORY FAIL: 无法调用 kb: {exc}", file=sys.stderr)
        return False
    if proc.returncode != 0:
        return False
    suffix = "| " + claim
    return any(line.rstrip().endswith(suffix) for line in proc.stdout.splitlines())


def check_path(path, claim_rel=None, kb_lookup_fn=None):
    """返回 (rc, errors)。缺文件 rc=3（SKIP），不是 PASS。"""
    if not os.path.isfile(path):
        return 3, [f"SKIP: 找不到 {path}（空夹具不得 PASS）"]
    try:
        with open(path, encoding="utf-8", errors="replace") as f:
            text = f.read()
    except OSError as exc:
        return 1, [f"无法读取 {path}: {exc}"]
    if not text.strip():
        return 1, [f"{path} 为空文件（空夹具不得 PASS）"]
    errors = []
    hits = ttl_hits(text)
    for ln in hits:
        errors.append(f"TTL 字段残留（时效信息应迁 kb）: line {ln}")
    rel = claim_rel or default_claim_rel(path)
    if not rel:
        errors.append("无法定位主仓根（用 --kb-claim 显式指定相对路径）")
        return 1, errors
    claim = "doc-ttl:" + rel
    lookup = kb_lookup_fn or kb_lookup
    if not lookup(claim):
        errors.append(f"kb 缺有效 doc-ttl 条目: {claim}")
    return (1 if errors else 0), errors


def selftest(root):
    passed = 0
    failed = 0
    td = tempfile.mkdtemp(prefix="trajectory-check-selftest-")
    try:
        def report(name, ok, detail=""):
            nonlocal passed, failed
            if ok:
                passed += 1
                print(f"CASE {name} PASS {detail}".rstrip())
            else:
                failed += 1
                print(f"CASE {name} FAIL {detail}".rstrip())

        def write(name, content):
            d = os.path.join(td, name)
            os.makedirs(d, exist_ok=True)
            p = os.path.join(d, "TRAJECTORY.md")
            with open(p, "w", encoding="utf-8") as f:
                f.write(content)
            return p

        # 1) 空夹具（无文件）⇒ SKIP rc=3，不得 PASS
        rc, _ = check_path(os.path.join(td, "empty_dir", "TRAJECTORY.md"),
                           claim_rel="x/TRAJECTORY.md", kb_lookup_fn=lambda c: True)
        report("empty_missing_skip", rc == 3, f"rc={rc}")

        # 2) 空文件 ⇒ 必红
        p = write("empty_file", "")
        rc, _ = check_path(p, claim_rel="x/TRAJECTORY.md", kb_lookup_fn=lambda c: True)
        report("empty_file_red", rc == 1, f"rc={rc}")

        # 3) 坏样本：front-matter TTL 字段必红
        good_body = "# TRAJECTORY\n- 方向与判据（无时效字段）。\n"
        p = write("bad_ttl",
                  "---\nstatus: active\nverified_at: 2026-12-23\nreview_after: 2027-03-23\n---\n"
                  + good_body)
        rc, _ = check_path(p, claim_rel="x/TRAJECTORY.md", kb_lookup_fn=lambda c: True)
        report("bad_ttl_front_matter_red", rc == 1, f"rc={rc}")

        # 4) 坏样本：正文裸 TTL 字段必红
        p = write("bad_ttl_bare", good_body + "review_after: 2027-03-23\n")
        rc, _ = check_path(p, claim_rel="x/TRAJECTORY.md", kb_lookup_fn=lambda c: True)
        report("bad_ttl_bare_red", rc == 1, f"rc={rc}")

        # 5) 好正文但 kb 无 doc-ttl 条目 ⇒ 必红
        p = write("kb_miss", good_body)
        rc, _ = check_path(p, claim_rel="x/TRAJECTORY.md", kb_lookup_fn=lambda c: False)
        report("kb_miss_red", rc == 1, f"rc={rc}")

        # 6) 好样本（无 TTL + kb 有 doc-ttl）⇒ PASS，且 claim 路径正确
        p = write("good", good_body)
        seen = []
        rc, errs = check_path(
            p, claim_rel="x/TRAJECTORY.md",
            kb_lookup_fn=lambda c: (seen.append(c) or True),
        )
        report("good_sample_pass", rc == 0 and seen == ["doc-ttl:x/TRAJECTORY.md"], f"rc={rc}")

        print(f"SELFTEST pass={passed} fail={failed}")
        return 0 if failed == 0 and passed >= 5 else 1
    finally:
        shutil.rmtree(td, ignore_errors=True)


def default_target():
    here = os.path.abspath(__file__)
    tools_dir = os.path.dirname(here)
    parent = os.path.dirname(tools_dir)
    if os.path.basename(parent) == "scripts":
        # <y700>/<topic>/scripts/tools/trajectory-check.py ⇒ 检查 <topic>/TRAJECTORY.md
        root = os.path.dirname(parent)
    else:
        # <repo>/tools/trajectory-check.py ⇒ 检查 <repo>/TRAJECTORY.md
        root = parent
    return root, os.path.join(root, "TRAJECTORY.md")


def main():
    root, default_file = default_target()
    ap = argparse.ArgumentParser()
    ap.add_argument("--file", default=default_file)
    ap.add_argument("--kb-claim", default=None,
                    help="相对主仓根的路径（默认按路径自动推导）")
    ap.add_argument("--selftest", action="store_true")
    args = ap.parse_args()
    if args.selftest:
        return selftest(root)
    rc, errors = check_path(args.file, claim_rel=args.kb_claim)
    if rc == 0:
        print(f"TRAJECTORY OK: {os.path.relpath(args.file, root)} 无 TTL 字段且 kb doc-ttl 有效")
    else:
        print(f"TRAJECTORY {'SKIP' if rc == 3 else 'FAIL'}: {len(errors)} 项", file=sys.stderr)
        for err in errors:
            print("  - " + err, file=sys.stderr)
    return rc


if __name__ == "__main__":
    sys.exit(main())
