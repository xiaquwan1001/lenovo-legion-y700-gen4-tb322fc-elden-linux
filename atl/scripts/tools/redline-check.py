#!/usr/bin/env python3
"""Redline ratchet for the atl/ theme in the main y700-elden repo.

Blocks NEW occurrences of product/device identifiers (elden|TB322FC|Lenovo)
among git-tracked files under atl/ beyond the frozen baseline.

扫描根 = 主仓 git toplevel；只扫 git 跟踪的 atl/ 下文件。allowlist 里的路径相对
atl/ 主题目录（去掉 atl/ 前缀），位于 atl/scripts/tools/redline-allowlist.tsv；
脚本与 allowlist 自身同旧逻辑自排除。

Usage:
  python3 atl/scripts/tools/redline-check.py            # check; exit 1 on growth/new hits
  python3 atl/scripts/tools/redline-check.py --update   # refresh atl/scripts/tools/redline-allowlist.tsv (ratchet down)

退出码：0 = 通过（无新增/无超基线，打印 REDLINE OK）；1 = 有文件超基线或新命中（打印 REDLINE FAIL）；
2 = 无法定位主仓 git 仓库（非 git 目录/仓外调用，打印 REDLINE ERROR）。
"""
import os, re, subprocess, sys

PAT = re.compile(r"elden|TB322FC|Lenovo")
ATL_DIR = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
ALLOW = os.path.join(ATL_DIR, "scripts", "tools", "redline-allowlist.tsv")
SELF_PATHS = ("scripts/tools/redline-check.py", "scripts/tools/redline-allowlist.tsv")
PREFIX = "atl/"

def git_toplevel():
    return subprocess.check_output(
        ["git", "-C", ATL_DIR, "rev-parse", "--show-toplevel"], text=True
    ).strip()

def scan():
    toplevel = git_toplevel()
    out = {}
    raw = subprocess.check_output(["git", "-C", toplevel, "ls-files", "-z", "--", "atl"])
    for b in raw.split(b"\0"):
        if not b:
            continue
        p = b.decode()
        if not p.startswith(PREFIX):
            continue
        rel = p[len(PREFIX):]
        if rel in SELF_PATHS:
            continue
        fp = os.path.join(toplevel, p)
        try:
            data = open(fp, "rb").read()
        except OSError:
            continue
        if b"\0" in data:
            continue
        n = sum(1 for line in data.decode("utf-8", "ignore").splitlines() if PAT.search(line))
        if n:
            out[rel] = n
    return out

def load():
    allow = {}
    if not os.path.exists(ALLOW):
        return allow
    for line in open(ALLOW, encoding="utf-8"):
        line = line.rstrip("\n")
        if not line or line.startswith("#"):
            continue
        p, n = line.rsplit("\t", 1)
        allow[p] = int(n)
    return allow

def main():
    try:
        counts = scan()
    except (subprocess.CalledProcessError, FileNotFoundError) as exc:
        print(f"REDLINE ERROR: 无法定位 git 仓库（需在主仓内以 git 跟踪文件运行）: {exc}", file=sys.stderr)
        return 2
    if "--update" in sys.argv:
        os.makedirs(os.path.dirname(ALLOW), exist_ok=True)
        with open(ALLOW, "w", encoding="utf-8") as f:
            f.write("# Redline ratchet allowlist (path<TAB>max line hits).\n")
            f.write("# Paths are relative to the atl/ theme dir; baseline from y700-elden@05b1452\n")
            f.write("# migration (2026-12-18), refrozen for the atl/ layout on 2026-12-22.\n")
            f.write("# Regenerate with: python3 atl/scripts/tools/redline-check.py --update\n")
            for p in sorted(counts):
                f.write(f"{p}\t{counts[p]}\n")
        print(f"updated {ALLOW}: {len(counts)} files, {sum(counts.values())} lines")
        return 0
    allow = load()
    viol = []
    for p, n in sorted(counts.items()):
        lim = allow.get(p, 0)
        if n > lim:
            viol.append((p, n, lim))
    if viol:
        print(f"REDLINE FAIL: {len(viol)} file(s) exceed frozen baseline", file=sys.stderr)
        for p, n, lim in viol:
            print(f"  {p}: hits={n} > allowed={lim}", file=sys.stderr)
        return 1
    print(f"REDLINE OK: {len(counts)} files / {sum(counts.values())} hits <= frozen baseline ({len(allow)} allowlisted paths)")
    return 0

if __name__ == "__main__":
    sys.exit(main())
