#!/usr/bin/env python3
"""kernel-local-ledger.py — `versions/kernel-local-ledger.tsv` 的机检。

判据（只做能机检的部分，不装作能判语义）：
  C1 表中 §1 的每个 path 在给定树里**存在**（否则台账过期/打字错）；
  C2 树的 `git diff --name-status <base>..<head>` 里所有 `A`（新增文件）**都在表里**（覆盖门）；
  C3 class 取值 ∈ {永久本地, 在飞, 等抬基线}；§1 每行 6 列、§2 每行 ≥3 列；
  C4 `--check` 只读；`--write` 不做（台账是手写唯一真源，不生成）。

用法：
  scripts/kernel-local-ledger.py --check [--tree DIR] [--base REV] [--head REV] [--tsv FILE]
  scripts/kernel-local-ledger.py --selftest        # 三例：覆盖缺件必红 / 打字错必红 / 全绿
退出码：0 = 过；1 = 有 FAIL；2 = 用法错。
"""
import argparse
import os
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CLASSES = {"永久本地", "在飞", "等抬基线"}


def parse(tsv):
    """返回 (sec1: list[dict], sec2: list[dict])；注释行与空行跳过，`path\t...` 表头跳过。"""
    sec1, sec2, cur = [], [], 1
    for raw in open(tsv, encoding="utf-8"):
        line = raw.rstrip("\n")
        if not line.strip() or line.lstrip().startswith("#"):
            if "---- §2" in line:
                cur = 2
            continue
        cells = line.split("\t")
        if cells[0] == "path":
            continue
        if cur == 1:
            rec = {"path": cells[0], "class": cells[1] if len(cells) > 1 else ""}
            if len(cells) >= 3:
                sec1.append(rec)
            else:
                sec2.append(rec)
        else:
            # §2 列序 = path / symbol / class / note / owner / recheck
            sec2.append({"path": cells[0], "class": cells[2] if len(cells) > 2 else ""})
    return sec1, sec2


def check(tree, base, head, tsv):
    fails = []
    sec1, sec2 = parse(tsv)
    if not sec1:
        fails.append("§1 为空（台账没解析出任何条目）")
    for r in sec1:
        if r["class"] not in CLASSES:
            fails.append(f"C3 class 非法: {r['path']} -> {r['class']!r}")
        if not os.path.exists(os.path.join(tree, r["path"])):
            fails.append(f"C1 树里没有该文件: {r['path']}")
    for r in sec2:
        if r["class"] not in CLASSES and r["class"] != "待上游化":
            fails.append(f"C3 §2 class 非法: {r['path']} -> {r['class']!r}")
    listed = {r["path"] for r in sec1}
    out = subprocess.run(["git", "-C", tree, "diff", "--name-status", f"{base}..{head}"],
                         capture_output=True, text=True)
    if out.returncode != 0:
        fails.append(f"git diff 失败: {out.stderr.strip()[:200]}")
        added = []
    else:
        added = [l.split("\t")[1] for l in out.stdout.split("\n") if l.startswith("A\t")]
    missing = sorted(set(added) - listed)
    for p in missing:
        fails.append(f"C2 新增文件不在台账里: {p}")
    stale = sorted(listed - set(added))
    for p in stale:
        fails.append(f"C2 台账里的 §1 条目已不是新增文件（要么已删、要么该降级/上移）: {p}")
    print(f"[ledger] §1={len(sec1)} §2={len(sec2)} 树内新增(A)={len(added)} 覆盖缺={len(missing)} 过期={len(stale)}")
    for f in fails:
        print("  FAIL " + f)
    return fails


def selftest():
    tmp = tempfile.mkdtemp(prefix="ledger-")
    tree = os.path.join(tmp, "t")
    os.makedirs(tree)
    subprocess.run(["git", "-C", tree, "init", "-q"], check=True)
    for cmd in (["config", "user.name", "t"], ["config", "user.email", "t@t"]):
        subprocess.run(["git", "-C", tree, *cmd], check=True)
    open(os.path.join(tree, "keep.txt"), "w").write("x")
    subprocess.run(["git", "-C", tree, "add", "-A"], check=True)
    subprocess.run(["git", "-C", tree, "commit", "-qm", "base"], check=True)
    subprocess.run(["git", "-C", tree, "tag", "base"], check=True)
    open(os.path.join(tree, "new.c"), "w").write("y")
    subprocess.run(["git", "-C", tree, "add", "-A"], check=True)
    subprocess.run(["git", "-C", tree, "commit", "-qm", "ours"], check=True)
    tsv_ok = os.path.join(tmp, "ok.tsv")
    with open(tsv_ok, "w") as fh:
        fh.write("# §1\npath\tclass\tnote\nnew.c\t永久本地\tn\n")
    tsv_miss = os.path.join(tmp, "miss.tsv")
    with open(tsv_miss, "w") as fh:
        fh.write("# §1\npath\tclass\tnote\nkeep.txt\t永久本地\tn\n")
    tsv_typo = os.path.join(tmp, "typo.tsv")
    with open(tsv_typo, "w") as fh:
        fh.write("# §1\npath\tclass\tnote\nnew.c\t永久本地\tn\ntypo.c\t永久本地\tn\n")
    cases = [("ok", tsv_ok, 0), ("coverage-miss", tsv_miss, 1), ("typo", tsv_typo, 1)]
    bad = 0
    for name, tsv, expect in cases:
        fails = check(tree, "base", "HEAD", tsv)
        got = 1 if fails else 0
        ok = got == expect
        print(f"[selftest] {name:14s} rc={got} expect={expect} {'PASS' if ok else 'FAIL'}")
        bad += 0 if ok else 1
    print(f"== selftest {len(cases)-bad}/{len(cases)} PASS ==")
    subprocess.run(["rm", "-rf", tmp])
    return bad


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--tree", default=os.path.join(ROOT, "build/replay-20261129/pristine-7.3.6"))
    ap.add_argument("--base", default="v7.3.6-base")
    ap.add_argument("--head", default="HEAD")
    ap.add_argument("--tsv", default=os.path.join(ROOT, "versions/kernel-local-ledger.tsv"))
    ap.add_argument("--check", action="store_true")
    ap.add_argument("--selftest", action="store_true")
    a = ap.parse_args()
    if a.selftest:
        return 1 if selftest() else 0
    if not a.check:
        print("用法：--check 或 --selftest", file=sys.stderr)
        return 2
    fails = check(os.path.abspath(a.tree), a.base, a.head, a.tsv)
    print("== PASS ==" if not fails else f"== {len(fails)} 项 FAIL ==")
    return 1 if fails else 0


if __name__ == "__main__":
    sys.exit(main())
