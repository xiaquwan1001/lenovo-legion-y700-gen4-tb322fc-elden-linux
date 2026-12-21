#!/usr/bin/env python3
"""kernel-local-ledger.py — `kernel/build/versions/kernel-local-ledger.tsv` 的机检。

判据（只做能机检的部分，不装作能判语义）：
  C1 表中 §1 的每个 path 在给定树里**存在**（否则台账过期/打字错）；
  C2 树的 `git diff --name-status <base>..<head>` 里所有 `A`（新增文件）**都在表里**（覆盖门）；
  C3 class 取值 ∈ {永久本地, 在飞, 等抬基线}；§1 每行 6 列、§2 每行 ≥3 列；
  C5 `M`（上游已有文件上的改动）**每一个都被 §2 的精确 path 或 §2b 的 glob 覆盖**（2026-12-11 加，
     起因 = 132 个 M 文件里只有 4 行登记 ⇒ 抬基线靠人记）；§2b 为空则 C5 打印 SKIP 不算红；
  C4 `--check` 只读；`--write` 不做（台账是手写唯一真源，不生成）。

用法：
  kernel/build/scripts/kernel-local-ledger.py --check [--tree DIR] [--base REV] [--head REV] [--tsv FILE]
  kernel/build/scripts/kernel-local-ledger.py --selftest        # 三例：覆盖缺件必红 / 打字错必红 / 全绿
退出码：0 = 过；1 = 有 FAIL；2 = 用法错。
"""
import argparse
import fnmatch
import os
import subprocess
import sys
import tempfile

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..'))
CLASSES = {"永久本地", "在飞", "等抬基线"}


def parse(tsv):
    """返回 (sec1, sec2, sec2b)：§1 新增文件 / §2 精确 path 的 M 档 / §2b glob 的 M 档桶。"""
    sec1, sec2, sec2b, cur = [], [], [], 1
    for raw in open(tsv, encoding="utf-8"):
        line = raw.rstrip("\n")
        if not line.strip() or line.lstrip().startswith("#"):
            if "---- §2b" in line:
                cur = 3
            elif "---- §2" in line:
                cur = 2
            continue
        cells = line.split("\t")
        if cells[0] == "path" or cells[0] == "path_glob":
            continue
        if cur == 3:
            if len(cells) >= 2:
                sec2b.append({"glob": cells[0], "class": cells[1]})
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
    return sec1, sec2, sec2b


def m_coverage(mfiles, sec2, sec2b):
    """C5 的纯逻辑：返回未被任何条目覆盖的 M 文件（供 --check 与 --selftest 共用）。"""
    exact = {r["path"] for r in sec2} | {r.get("path") for r in sec2 if r.get("path")}
    pats = list(exact) + [r["glob"] for r in sec2b]
    missing = []
    for p in mfiles:
        if p in exact:
            continue
        if any(fnmatch.fnmatchcase(p, g) for g in pats):
            continue
        missing.append(p)
    return missing


def check(tree, base, head, tsv):
    fails = []
    sec1, sec2, sec2b = parse(tsv)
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
    for r in sec2b:
        if r["class"] not in CLASSES:
            fails.append(f"C3 §2b class 非法: {r['glob']} -> {r['class']!r}")
    listed = {r["path"] for r in sec1}
    out = subprocess.run(["git", "-C", tree, "diff", "--name-status", f"{base}..{head}"],
                         capture_output=True, text=True)
    if out.returncode != 0:
        fails.append(f"git diff 失败: {out.stderr.strip()[:200]}")
        added, modified = [], []
    else:
        rows = [l.split("\t") for l in out.stdout.split("\n") if "\t" in l]
        added = [r[1] for r in rows if r[0].startswith("A")]
        modified = [r[1] for r in rows if r[0].startswith("M")]
    missing = sorted(set(added) - listed)
    for p in missing:
        fails.append(f"C2 新增文件不在台账里: {p}")
    stale = sorted(listed - set(added))
    for p in stale:
        fails.append(f"C2 台账里的 §1 条目已不是新增文件（要么已删、要么该降级/上移）: {p}")
    if sec2b:
        m_missing = m_coverage(modified, sec2, sec2b)
        for p in m_missing:
            fails.append(f"C5 M 档文件没被 §2 path 或 §2b glob 覆盖: {p}")
        # 判别力自检：glob 在本次 diff 里 0 命中 ⇒ 打错或已过期（WARN，不当 FAIL）
        for r in sec2b:
            if not any(fnmatch.fnmatchcase(p, r["glob"]) for p in modified):
                print(f"  WARN §2b glob 在本次 diff 里 0 命中（打错/过期？）: {r['glob']}")
        m_state = f"覆盖缺={len(m_missing)}"
    else:
        m_state = "SKIP（§2b 未建立）"
    print(f"[ledger] §1={len(sec1)} §2={len(sec2)} §2b={len(sec2b)} 树内新增(A)={len(added)} "
          f"改动(M)={len(modified)} A覆盖缺={len(missing)} 过期={len(stale)} M:{m_state}")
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
    open(os.path.join(tree, "keep.txt"), "w").write("x2")  # ⇒ M 档样本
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
    # C5（M 档覆盖）：§2b 建了就必达；glob 命中 ⇒ 绿，glob 漏 ⇒ 必红
    tsv_mglob_ok = os.path.join(tmp, "mglob_ok.tsv")
    with open(tsv_mglob_ok, "w") as fh:
        fh.write("# §1\npath\tclass\tnote\nnew.c\t永久本地\tn\n"
                 "# ---- §2b M 档桶\npath_glob\tclass\tnote\nkeep*\t永久本地\tn\n")
    tsv_mglob_miss = os.path.join(tmp, "mglob_miss.tsv")
    with open(tsv_mglob_miss, "w") as fh:
        fh.write("# §1\npath\tclass\tnote\nnew.c\t永久本地\tn\n"
                 "# ---- §2b M 档桶\npath_glob\tclass\tnote\ndrivers/*\t永久本地\tn\n")
    cases = [("ok", tsv_ok, 0), ("coverage-miss", tsv_miss, 1), ("typo", tsv_typo, 1),
             ("m-glob-ok", tsv_mglob_ok, 0), ("m-glob-miss", tsv_mglob_miss, 1)]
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
    ap.add_argument("--tree", default=os.path.join(ROOT, "kernel/cache/build/replay-20261129/pristine-7.3.6"))
    ap.add_argument("--base", default="v7.3.6-base")
    ap.add_argument("--head", default="HEAD")
    ap.add_argument("--tsv", default=os.path.join(ROOT, "kernel/build/versions/kernel-local-ledger.tsv"))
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
