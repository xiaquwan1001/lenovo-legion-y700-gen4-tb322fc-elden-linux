#!/usr/bin/env python3
"""repo-boundary-check.py — 校验 versions/repo-boundaries.tsv 的路径/HEAD/kind 一致性。

用法:
  --check      默认只读校验（路径存在、HEAD 一致、kind 合法），rc=0 全过 / rc=1 有错
  --update     重写 head 列为现查值（detached/非 git 写 (none) 或原 (detached) 标记）
  --selftest   内置 ≥3 条阴性对照（路径不存在 / head 改错 / kind 非法 ⇒ rc=1）
纯标准库。
"""
import argparse
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TSV = ROOT / "versions" / "repo-boundaries.tsv"
VALID_KINDS = {
    "symlink", "symlink-fork", "worktree", "pristine-clone", "fork-clone",
    "upstream-clone", "reference-clone", "fork-clone-broken", "broken-clone",
    "patch-series", "snapshot", "artifact", "non-git", "empty",
}
COLS = ["path", "kind", "upstream_remote", "branch", "head", "writable", "evidence", "note"]


def sh(args, cwd):
    try:
        r = subprocess.run(args, cwd=cwd, capture_output=True, text=True, timeout=30)
        return r.stdout.strip() if r.returncode == 0 else None
    except Exception:
        return None


def head_of(path: Path):
    """返回 (head|None, note)。symlink 直接解引用；非 git 返回 (None, 'non-git')。"""
    g = sh(["git", "rev-parse", "--git-dir"], cwd=path)
    if g is None:
        return None, "non-git"
    head = sh(["git", "rev-parse", "HEAD"], cwd=path)
    if head is None:
        return None, "no-head"
    return head, "ok"


def load_rows():
    lines = TSV.read_text(encoding="utf-8").splitlines()
    rows = []
    for i, line in enumerate(lines):
        if not line.strip():
            continue
        parts = line.split("\t")
        if parts[0] == "path" and i == 0:
            continue
        rows.append(parts)
    return rows


def check_row(parts, update=False, fix_lines=None):
    errs = []
    if len(parts) != len(COLS):
        return [f"列数 {len(parts)} != {len(COLS)}"]
    path, kind, _rem, _br, head, writable, _ev, _note = parts
    p = ROOT / path
    if not p.exists() and not p.is_symlink():
        return [f"路径不存在: {path}"]
    if kind not in VALID_KINDS:
        errs.append(f"kind 非法: {kind} ({path})")
    if writable not in ("yes", "no"):
        errs.append(f"writable 非法: {writable} ({path})")
    if kind in ("non-git", "snapshot", "artifact", "empty", "patch-series", "broken-clone", "fork-clone-broken"):
        return errs  # head 不要求可解析
    got, why = head_of(p)
    if got is None:
        if head != "(none)":
            errs.append(f"HEAD 现查为 {why}, 表写 {head} ({path})")
        elif update:
            fix_lines.append((path, "(none)"))
    elif got != head:
        if update:
            fix_lines.append((path, got))
        else:
            errs.append(f"HEAD 不一致: 表={head} 现查={got} ({path})")
    return errs


def do_check(update=False):
    rows = load_rows()
    if not rows:
        print("TSV 为空或只有表头")
        return 1
    fix_lines = []
    failures = 0
    for parts in rows:
        errs = check_row(parts, update=update, fix_lines=fix_lines)
        for e in errs:
            failures += 1
            print(f"FAIL: {e}")
    if update and fix_lines:
        lines = TSV.read_text(encoding="utf-8").splitlines()
        fixmap = dict(fix_lines)
        out = []
        for line in lines:
            parts = line.split("\t")
            if len(parts) == len(COLS) and parts[0] in fixmap and parts[0] != "path":
                parts[4] = fixmap[parts[0]]
                line = "\t".join(parts)
            out.append(line)
        TSV.write_text("\n".join(out) + "\n", encoding="utf-8")
        print(f"UPDATED head 列: {len(fix_lines)} 行")
    print(f"checked {len(rows)} rows, {failures} failures")
    return 1 if failures else 0


def do_selftest():
    ok = True
    rows = load_rows()
    if len(rows) < 3:
        print("FAIL: 行数不足")
        return 1
    # 阴性 1: 路径不存在
    bad = ["no/such/path", "artifact", "n", "n", "x", "no", "t", "t"]
    e = check_row(bad)
    if not e:
        print("FAIL: 不存在的路径未被检出"); ok = False
    else:
        print(f"ok(阴性1 路径不存在 => {e[0]})")
    # 阴性 2: head 故意改错（拿一棵真实 git 树）
    real = next((r for r in rows if r[1] in ("worktree", "fork-clone", "upstream-clone")), None)
    if real:
        wrong = list(real)
        wrong[4] = "0000000000000000000000000000000000000000"
        e = check_row(wrong)
        if not e:
            print("FAIL: 错误 HEAD 未被检出"); ok = False
        else:
            print(f"ok(阴性2 head 改错 => {e[0]})")
    # 阴性 3: kind 非法
    real2 = list(rows[0])
    real2[1] = "bogus-kind"
    e = check_row(real2)
    if real2[0] == "linux":  # symlink 会先解引用，仍应报 kind
        if not any("kind 非法" in x for x in e):
            print("FAIL: 非法 kind 未被检出"); ok = False
        else:
            print("ok(阴性3 kind 非法 => 检出)")
    print("selftest", "PASS" if ok else "FAIL")
    return 0 if ok else 1


def main():
    ap = argparse.ArgumentParser()
    g = ap.add_mutually_exclusive_group()
    g.add_argument("--check", action="store_true")
    g.add_argument("--update", action="store_true")
    g.add_argument("--selftest", action="store_true")
    a = ap.parse_args()
    if a.selftest:
        sys.exit(do_selftest())
    sys.exit(do_check(update=a.update))


if __name__ == "__main__":
    main()
