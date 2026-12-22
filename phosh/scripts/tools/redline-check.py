#!/usr/bin/env python3
"""Generic redline ratchet for this repo.

Blocks NEW occurrences of product/device identifiers (elden|TB322FC|Lenovo)
beyond the frozen migration baseline (2026-12-18, from y700-elden@05b1452).

Usage:
  python3 tools/redline-check.py            # check tracked files, exit 1 on growth/new hits
  python3 tools/redline-check.py --update   # refresh tools/redline-allowlist.tsv (ratchet down)
"""
import os, re, subprocess, sys

PAT = re.compile(r"elden|TB322FC|Lenovo")
ROOT = subprocess.check_output(["git", "rev-parse", "--show-toplevel"], text=True).strip()
ALLOW = os.path.join(ROOT, "tools", "redline-allowlist.tsv")

def scan():
    out = {}
    raw = subprocess.check_output(["git", "-C", ROOT, "ls-files", "-z"])
    for b in raw.split(b"\0"):
        if not b:
            continue
        p = b.decode()
        if p in ("tools/redline-check.py", "tools/redline-allowlist.tsv"):
            continue
        fp = os.path.join(ROOT, p)
        try:
            data = open(fp, "rb").read()
        except OSError:
            continue
        if b"\0" in data:
            continue
        n = sum(1 for line in data.decode("utf-8", "ignore").splitlines() if PAT.search(line))
        if n:
            out[p] = n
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
    counts = scan()
    if "--update" in sys.argv:
        os.makedirs(os.path.dirname(ALLOW), exist_ok=True)
        with open(ALLOW, "w", encoding="utf-8") as f:
            f.write("# Redline ratchet allowlist (path<TAB>max line hits).\n")
            f.write("# Baseline: y700-elden@05b1452 migration, 2026-12-18.\n")
            f.write("# Regenerate with: python3 tools/redline-check.py --update\n")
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
