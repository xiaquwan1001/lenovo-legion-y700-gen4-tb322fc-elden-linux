#!/usr/bin/env python3
"""replay-stable-merge-gate.py — 重放序列叠到新 stable 基点后的**双向保留**门。

问题：把 eledn 的下游 payload 用 `git am -3` 叠到新的 stable 基点（例 7.3.6 → 7.3.8）时，
git 可能"安静地"把某一侧的 hunk 吃掉（3-way 合并成 no-op、或我们的 hunk 覆盖了上游的
stable 修复）。两者都不报冲突，编译也照过 —— 唯一后果是**安全修复悄悄丢了**或
**我们的功能悄悄没了**，只有上机才炸。

判据（对"两侧都改过"的文件逐个）：
  * 我方基线→我方结果 的**新增行**，必须全部出现在合并结果里；
  * 上游基线→新 stable 基点 的**新增行**，同样必须全部出现。
缺任一行 ⇒ FAIL（并打印是缺哪一侧）。这是弱判据（只查行存在，不查位置/顺序），
但足以抓「整 hunk 被吃」这类高后果漏失；语义级差异仍需人工读 diff。

用法（三个 rev 各管一件事，别混）：
  --our-base   共同基点（例 v7.3.6-base）
  --our-head   我方序列**尚未叠新基点**时的末端（例 b479fc447；不是合并后的 HEAD！）
  --new-base   新 stable 基点（例 v7.3.8-base）
  --merged     **合并结果**（缺省 HEAD）—— 被判「行是否还在」的那棵树
  kernel/build/scripts/replay-stable-merge-gate.py --tree <git树> [--our-base R] [--our-head R]
      [--new-base R] [--merged R] [路径…]
  不给路径 ⇒ 自动取「两侧都改过」的交叉集。

  kernel/build/scripts/replay-stable-merge-gate.py --selftest    # 合成仓库四例：干净/丢上游/丢我方/双侧都丢

退出码：0 = 全保留；1 = 有缺行；2 = 用法错。
"""
import argparse
import collections
import os
import subprocess
import sys
import tempfile


def git(tree, *args, check=True):
    r = subprocess.run(["git", "-C", tree, *args], capture_output=True, text=True)
    if check and r.returncode != 0:
        raise SystemExit(f"git {' '.join(args)} 失败: {r.stderr.strip()}")
    return r


def changed_files(tree, base, head):
    out = git(tree, "diff", "--name-only", f"{base}..{head}").stdout
    return [l for l in out.split("\n") if l]


def added_lines(tree, base, head, path):
    d = git(tree, "diff", base, head, "--", path).stdout
    return [l[1:] for l in d.split("\n") if l.startswith("+") and not l.startswith("+++")]


def blob_lines(tree, rev, path):
    r = git(tree, "show", f"{rev}:{path}", check=False)
    if r.returncode != 0:
        return None
    return r.stdout.split("\n")


def check_file(tree, path, our_base, our_head, new_base, merged):
    ours = added_lines(tree, our_base, our_head, path)
    ups = added_lines(tree, our_base, new_base, path)
    head = blob_lines(tree, merged, path)
    if head is None:
        return ["文件在合并结果里不存在"], 0, 0
    cnt = collections.Counter(head)
    miss_ours = [l for l in ours if cnt[l] == 0]
    miss_ups = [l for l in ups if cnt[l] == 0]
    problems = []
    if miss_ours:
        problems.append(f"缺我方 {len(miss_ours)} 行，例: {miss_ours[0][:100]!r}")
        cnt = collections.Counter(head)
        for l in miss_ours:
            cnt[l] += 1
    if miss_ups:
        problems.append(f"缺上游 {len(miss_ups)} 行，例: {miss_ups[0][:100]!r}")
    return problems, len(miss_ours), len(miss_ups)


def gate(tree, paths, our_base, our_head, new_base, merged="HEAD", verbose=True, allow=None):
    allow = allow or {}
    if not paths:
        a = set(changed_files(tree, our_base, our_head))
        b = set(changed_files(tree, our_base, new_base))
        paths = sorted(a & b)
        if verbose:
            print(f"[gate] 两侧都改过的文件 = {len(paths)}")
    fails = 0
    for p in paths:
        problems, mo, mu = check_file(tree, p, our_base, our_head, new_base, merged)
        if problems and p in allow:
            status = "allow"
            if verbose:
                print(f"  [{status}] {p} —— {'; '.join(problems)} ⇒ 已声明例外：{allow[p]}")
            continue
        status = "ok" if not problems else "FAIL"
        if verbose:
            print(f"  [{status}] {p}" + (f" —— {'; '.join(problems)}" if problems else f"（我方 {mo} / 上游 {mu} 缺行=0）"))
        if problems:
            fails += 1
    return fails


# --------------------------------------------------------------------------
# selftest：合成小仓库，四例（干净 / 丢上游 / 丢我方 / 双侧丢）
# --------------------------------------------------------------------------
def selftest():
    tmp = tempfile.mkdtemp(prefix="merge-gate-")
    def sh(*a):
        return subprocess.run(["git", "-C", tmp, *a], capture_output=True, text=True)
    sh("init", "-q", "-b", "main")
    sh("config", "user.name", "t")
    sh("config", "user.email", "t@t")
    base = "".join(f"line{i}\n" for i in range(1, 21))
    with open(os.path.join(tmp, "f.c"), "w") as fh:
        fh.write(base)
    sh("add", "-A"); sh("commit", "-qm", "base"); sh("tag", "our-base")
    # 上游侧：改第 3 行后（stable 修复）
    up = base.replace("line3\n", "line3\nupstream-fix\n")
    with open(os.path.join(tmp, "f.c"), "w") as fh:
        fh.write(up)
    sh("commit", "-qam", "upstream"); sh("tag", "new-base")
    sh("checkout", "-q", "our-base")
    # 我方侧：改第 15 行后
    ours = base.replace("line15\n", "line15\nour-feature\n")
    with open(os.path.join(tmp, "f.c"), "w") as fh:
        fh.write(ours)
    sh("commit", "-qam", "ours"); sh("tag", "our-head-clean")
    cases = []
    # 1) 干净合并：两侧都在
    sh("checkout", "-q", "-B", "c1", "our-head-clean")
    merged = base.replace("line3\n", "line3\nupstream-fix\n").replace("line15\n", "line15\nour-feature\n")
    with open(os.path.join(tmp, "f.c"), "w") as fh:
        fh.write(merged)
    sh("commit", "-qam", "clean-merge"); sh("tag", "case-clean")
    cases.append(("clean", 0, "case-clean"))
    # 2) 丢上游
    sh("checkout", "-q", "-B", "c2", "our-head-clean")
    with open(os.path.join(tmp, "f.c"), "w") as fh:
        fh.write(ours)
    sh("commit", "-qam", "lost-upstream"); sh("tag", "case-lost-upstream")
    cases.append(("lost-upstream", 1, "case-lost-upstream"))
    # 3) 丢我方
    with open(os.path.join(tmp, "f.c"), "w") as fh:
        fh.write(up)
    sh("commit", "-qam", "lost-ours"); sh("tag", "case-lost-ours")
    cases.append(("lost-ours", 1, "case-lost-ours"))
    # 4) 双侧都丢（= 回到基线）
    with open(os.path.join(tmp, "f.c"), "w") as fh:
        fh.write(base)
    sh("commit", "-qam", "lost-both"); sh("tag", "case-lost-both")
    cases.append(("lost-both", 1, "case-lost-both"))
    bad = 0
    for name, expect, rev in cases:
        fails = gate(tmp, ["f.c"], "our-base", "our-head-clean", "new-base", merged=rev, verbose=False)
        got = 1 if fails else 0
        ok = got == expect
        print(f"[selftest] {name:14s} rc={got} expect={expect} {'PASS' if ok else 'FAIL'}")
        bad += 0 if ok else 1
    print(f"== selftest {len(cases)-bad}/{len(cases)} PASS ==")
    subprocess.run(["rm", "-rf", tmp])
    return bad


def main():
    ap = argparse.ArgumentParser(add_help=True)
    ap.add_argument("--tree", default=".")
    ap.add_argument("--our-base", default="v7.3.6-base")
    ap.add_argument("--our-head", default="HEAD")
    ap.add_argument("--new-base", default="v7.3.8-base")
    ap.add_argument("--merged", default="HEAD")
    ap.add_argument("--selftest", action="store_true")
    ap.add_argument("--allow", action="append", default=[], metavar="PATH=理由",
                    help="声明例外（可重复）：缺行是**有意的**，理由必须写清（例 a6xx_catalog.c=被上游 a8xx_catalog.c 取代）")
    ap.add_argument("paths", nargs="*")
    a = ap.parse_args()
    if a.selftest:
        return 1 if selftest() else 0
    tree = os.path.abspath(a.tree)
    if not os.path.isdir(os.path.join(tree, ".git")) and not os.path.exists(os.path.join(tree, ".git")):
        print(f"ERROR: {tree} 不是 git 树", file=sys.stderr)
        return 2
    allow = {}
    for item in a.allow:
        k, _, why = item.partition("=")
        if not why.strip():
            print(f"ERROR: --allow {item!r} 缺理由（写 PATH=为什么这是有意的）", file=sys.stderr)
            return 2
        allow[k.strip()] = why.strip()
    fails = gate(tree, a.paths, a.our_base, a.our_head, a.new_base, merged=a.merged, allow=allow)
    print(f"== {fails} 个文件缺行 ==" if fails else f"== PASS：两侧新增行全部保留（例外 {len(allow)} 条已声明） ==")
    return 1 if fails else 0


if __name__ == "__main__":
    sys.exit(main())
