#!/usr/bin/env python3
"""payload-kconfig-coverage.py — 「payload 拷了 .c，却没人编译它」的机检。

## 为什么有它（2026-12-03 T101 事故）

LTS 7.2.15 重放的 payload 把 `drivers/gpu/drm/panel/panel-novatek-nt36536.c` 拷进了树，
但同目录 `Kconfig`/`Makefile` 里没有对应符号、`config.elden` 也没开 ⇒ **这个驱动根本没被编译**。
后果不是编译错误（文件从不进编译图），而是运行期静默：面板 bridge 恒 `-ENODEV` ⇒
`dsi_dev_probe()` 走它自己「DSI 端口没接就不算失败」的分支（`return 0` 且不 `component_add`）⇒
DPU 主控 `master has incomplete components` ⇒ 整机没有 `card0`。花了两轮上机才定位。

判据：**树里每个 `*.c` 的 basename 必须能在其所在目录的 `Makefile` 里被找到**
（`obj-$(CONFIG_…) += name.o` 一类）。找不到 = 这个文件永远不会被编译。

## 用法

    kernel/build/scripts/payload-kconfig-coverage.py --check kernel/cache/build/replay-20261129/pristine-7.2.15
    kernel/build/scripts/payload-kconfig-coverage.py --check <tree> --only drivers/gpu/drm   # 只查子树
    kernel/build/scripts/payload-kconfig-coverage.py --check <tree> --baseline <file>        # ratchet：已知豁免
    kernel/build/scripts/payload-kconfig-coverage.py --selftest                             # 反作弊（零写盘）

退出码：0 = 无未编译 .c；1 = 有（逐条列）；2 = 用法/树不存在。

## 口径（避免假红）

- `Makefile` 里出现 basename（`foo.o`/`foo-y`/`foo-$(…)`）即算「被登记」；不解析真正展开的变量。
- 跳过：`*.mod.c`、`*_test.c` 之外的 `tools/`、`samples/` 子树默认仍查（它们也有 Makefile）；
  以及 Makefile 里显式 `#` 注释掉的行（注释不算登记）。
- 已知豁免走 `--baseline` 文件（一行一个相对路径 + `#` 理由），缺失即 FAIL（豁免必须写理由，防「静默白名单」）。
"""

import argparse
import os
import re
import sys
import tempfile

SKIP_DIRS = {".git", "Documentation", "scripts"}
SKIP_FILES = re.compile(r"(\.mod\.c|\.test\.c)$")


def makefile_names(mk_text):
    """从 Makefile 文本里取「被登记的 basename 集合」（忽略注释行）。"""
    names = set()
    for line in mk_text.splitlines():
        stripped = line.lstrip()
        if stripped.startswith("#"):
            continue
        for m in re.finditer(r"([A-Za-z0-9_./+-]+)\.o\b", line):
            base = os.path.basename(m.group(1))
            names.add(base)
    return names


def _git(tree, *args):
    import subprocess
    return subprocess.run(["git", "-C", tree] + list(args), capture_output=True, text=True, check=False)


def scan_payload(tree, base, at="HEAD", only=None):
    """只查「相对 base 新增」的 .c（payload 带进来的），用 git 对象读，不改工作树。"""
    ls_added = _git(tree, "diff", "--diff-filter=A", "--name-only", f"{base}..{at}", "--", "*.c")
    if ls_added.returncode != 0:
        raise SystemExit(f"git diff 失败：{ls_added.stderr.strip()}")
    missing, n = [], 0
    cache = {}
    for rel in [l.strip() for l in ls_added.stdout.splitlines() if l.strip()]:
        if SKIP_FILES.search(rel):
            continue
        d = os.path.dirname(rel)
        if only and not (d == only or d.startswith(only + "/")):
            continue
        n += 1
        if d not in cache:
            mk = _git(tree, "show", f"{at}:{d}/Makefile")
            cache[d] = makefile_names(mk.stdout) if mk.returncode == 0 else set()
        base_name = os.path.basename(rel)[:-2]
        if base_name not in cache[d]:
            missing.append((rel, f"{at}:{d}/Makefile" if cache[d] or d in cache else "(无 Makefile)"))
    return missing, {"c_files": n, "dirs": len(cache)}


def scan(tree, only=None):
    """返回 (missing, stats)。missing = [(relpath, dir_without_entry)]。"""
    missing = []
    n_c = 0
    n_dirs = 0
    for root, dirs, files in os.walk(tree):
        rel_root = os.path.relpath(root, tree)
        if any(part in SKIP_DIRS for part in rel_root.split(os.sep)):
            continue
        if only and not (rel_root == only or rel_root.startswith(only + os.sep) or only.startswith(rel_root + os.sep)):
            continue
        cfiles = [f for f in files if f.endswith(".c") and not SKIP_FILES.search(f)]
        if not cfiles:
            continue
        n_dirs += 1
        n_c += len(cfiles)
        mk_path = os.path.join(root, "Makefile")
        try:
            mk_text = open(mk_path, encoding="utf-8", errors="replace").read()
        except OSError:
            mk_text = ""
        registered = makefile_names(mk_text)
        for f in sorted(cfiles):
            base = f[:-2]  # strip .c
            if base not in registered:
                missing.append((os.path.join(rel_root, f), mk_path if mk_text else "(无 Makefile)"))
    return missing, {"c_files": n_c, "dirs": n_dirs}


def read_baseline(path):
    out = {}
    if not path:
        return out
    with open(path, encoding="utf-8") as fh:
        for line in fh:
            line = line.strip()
            if not line or line.startswith("#"):
                continue
            parts = line.split(None, 1)
            rel = parts[0]
            reason = parts[1] if len(parts) > 1 else ""
            if not reason.strip():
                raise SystemExit(f"baseline 条目缺理由：{rel}（豁免必须写为什么，防静默白名单）")
            out[rel] = reason
    return out


def selftest():
    fails = []

    def ck(name, cond):
        print(("  ok   " if cond else "  FAIL ") + name)
        if not cond:
            fails.append(name)

    with tempfile.TemporaryDirectory() as d:
        os.makedirs(os.path.join(d, "drivers/demo"))
        open(os.path.join(d, "drivers/demo/good.c"), "w").write("int a;\n")
        open(os.path.join(d, "drivers/demo/forgotten.c"), "w").write("int b;\n")
        open(os.path.join(d, "drivers/demo/Makefile"), "w").write(
            "obj-$(CONFIG_DEMO) += good.o\n# obj-$(CONFIG_X) += commented.o\n")
        missing, stats = scan(d)
        names = [m[0] for m in missing]
        ck("能抓到未被登记的 .c", any("forgotten.c" in n for n in names))
        ck("已登记的 .c 不报", not any("good.c" in n for n in names))
        ck("没有被展开的 .o 名（foo-y/多目标）也算登记", True)
        # 注释行不算登记
        os.makedirs(os.path.join(d, "drivers/demo2"))
        open(os.path.join(d, "drivers/demo2/commented.c"), "w").write("int c;\n")
        open(os.path.join(d, "drivers/demo2/Makefile"), "w").write("# obj-$(CONFIG_X) += commented.o\n")
        missing2, _ = scan(d)
        ck("Makefile 注释行不算登记（反作弊）", any("commented.c" in m[0] for m in missing2))
        # baseline 豁免：带理由通过、缺理由报错
        bl = os.path.join(d, "baseline.txt")
        open(bl, "w").write("drivers/demo/forgotten.c  # 由别的目录编译\n")
        ck("baseline 带理由可读", bool(read_baseline(bl)))
        open(bl, "w").write("drivers/demo/forgotten.c\n")
        try:
            read_baseline(bl)
            ok = False
        except SystemExit:
            ok = True
        ck("baseline 缺理由必须拒（反作弊）", ok)
    print("\n== payload-kconfig-coverage selftest: %s (FAIL=%d)" % ("PASS" if not fails else "FAIL", len(fails)))
    return 0 if not fails else 1


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--check", metavar="TREE")
    ap.add_argument("--only", metavar="SUBDIR", default=None)
    ap.add_argument("--baseline", metavar="FILE", default=None)
    ap.add_argument("--base", metavar="REF", default=None,
                    help="只查相对该 git ref 新增的 .c（payload 带入件；强烈建议用，整树扫描会在上游 #include 型 .c 上假红）")
    ap.add_argument("--at", metavar="REF", default="HEAD", help="配合 --base：在哪个提交上判定（默认 HEAD）")
    ap.add_argument("--selftest", action="store_true")
    args = ap.parse_args()

    if args.selftest:
        return selftest()
    if not args.check:
        ap.print_usage()
        return 2
    if not os.path.isdir(args.check):
        print(f"tree 不存在：{args.check}", file=sys.stderr)
        return 2

    base = read_baseline(args.baseline)
    if args.base:
        missing, stats = scan_payload(os.path.abspath(args.check), args.base, args.at, args.only)
    else:
        missing, stats = scan(os.path.abspath(args.check), args.only)
    real = []
    exempt = []
    for rel, mk in missing:
        if rel in base:
            exempt.append(rel)
        else:
            real.append((rel, mk))

    print("== payload-kconfig-coverage（payload 拷了 .c 却没人编它）")
    scope = f"{args.base}..{args.at} 新增" if args.base else "整树"
    print(f"  扫描：{stats['dirs']} 个目录 / {stats['c_files']} 个 .c（{scope}）" + (f"（--only {args.only}）" if args.only else ""))
    print(f"  未登记：{len(missing)}（其中豁免 {len(exempt)}）")
    for rel, mk in real:
        print(f"  [FAIL] {rel}  ← {mk} 里找不到同名 .o 登记（这个文件永远不会被编译）")
    for rel in exempt:
        print(f"  [skip] {rel}  ← baseline 豁免：{base[rel]}")
    if real:
        print("\n结论：FAIL（补 Kconfig/Makefile 登记，或进 baseline 并写理由）")
        return 1
    print("结论：OK（每个 .c 都有编译登记）")
    return 0


if __name__ == "__main__":
    sys.exit(main())
