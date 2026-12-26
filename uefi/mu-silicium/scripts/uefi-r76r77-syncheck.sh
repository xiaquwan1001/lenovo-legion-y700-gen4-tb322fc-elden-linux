#!/bin/bash
# uefi-r76r77-syncheck.sh — R76/R77 两个 BdsDxe 补丁的**隔离语法检查**（纯主机侧、不要 Mu 源树、不要设备）
#
# 为什么有它（2026-12-26）：Mu 源树 `7-mu-lenovo` 不在盘 ⇒ 两个新补丁无法走 `uefi-build-variant.sh`
# 的真构建。本脚本把「能在这台机器上做的那部分编译验证」做成可重复过的检查：
#
#   1) 用配方里 **R54→R61→R64→R66→R67→R68** 六个 BdsDxe 补丁，重建 `BdsEntry.c` 的「R54TryEspBoot 区」
#      （该区在真树里就是这六个补丁叠出来的，见 p70-recipe.txt；`patch` 只跑这一段，别处的 hunk 自然跳过）；
#   2) 把 **R76 / R77** 两个补丁按 `git apply` 打到这份重建基座上（必须**干净成功**，有偏移可以——真树里
#      这些 hunk 的绝对行号在 873 起，重建基座里在 79 起；`git apply` 允许偏移，本脚本同时校验上下文）；
#   3) 抽出 R76/R77 新增的 4 个函数 + R64 的两个 helper，配上 stub 头，`clang -fsyntax-only -Wall -Wextra`。
#
# 它**不能**替代真构建（没有 EDK2 头/库/链接/GenFw，也没有 FD 产物）——只证明「补丁上下文对得上、C 语法/警告干净」。
#
# 用法： uefi/mu-silicium/scripts/uefi-r76r77-syncheck.sh        # 需要 clang、patch、git
#        退出码 0 = 全过
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/../../.." && pwd)
P=$ROOT/uefi/mu-silicium/patches
STUB=$ROOT/uefi/mu-silicium/scripts/uefi-bdsdxe-syncheck-stub.h
W=$(mktemp -d /tmp/r76r77-syn.XXXXXX) || exit 1
trap 'rm -rf "$W"' EXIT

die() { echo "r76r77-syncheck: $*" >&2; exit 1; }
command -v clang >/dev/null || die "缺 clang"
command -v patch >/dev/null || die "缺 patch"
command -v git   >/dev/null || die "缺 git"
[ -f "$STUB" ] || die "缺 stub 头 $STUB"

mkdir -p "$W/MdeModulePkg/Universal/BdsDxe"
cd "$W" || die "cd 失败"
git init -q .

# ---- 1) 重建基座：R54 的 R54TryEspBoot 块 ----
python3 - "$P/20261108R54-espfirst/0001-bdsdxe-esp-first.patch" MdeModulePkg/Universal/BdsDxe/BdsEntry.c <<'PY' || die "重建基座失败"
import re, sys
d = open(sys.argv[1], 'rb').read().decode('utf-8')
parts = re.split(r'(?m)^(@@ [^\n]*@@\r?\n)', d)
body = parts[4]  # 第 2 个 hunk（index 1）= R54TryEspBoot 整块
out = []
for ln in body.splitlines(keepends=True):
    if ln.startswith('-'):
        continue
    if ln.startswith('+') or ln.startswith(' '):
        out.append(ln[1:])
    elif ln.startswith('\\'):
        continue
    else:
        out.append(ln)
open(sys.argv[2], 'wb').write(''.join(out).encode('utf-8'))
PY

# ---- 2) 依序叠 R61/R64/R66/R67/R68（别处 hunk 会因缺上下文被跳过，属预期）----
for pf in \
  20261108R61-hoist-exchook/0001-bdsdxe-hoist-exception-rehook.patch \
  20261109R64-pidicensus/0001-bdsdxe-partition-census-and-esp-by-name.patch \
  20261109R66-beacon2/0001-bdsdxe-raw-sector-beacon-v2.patch \
  20261109R67-panelhold/0001-bdsdxe-panel-counts-and-hold.patch \
  20261110R68-trace/0001-bdsdxe-beacon-v3-trace-and-stage-fix.patch ; do
	patch -p1 -l --binary --no-backup-if-mismatch -r "$W/rej" -i "$P/$pf" >/dev/null 2>&1
done
grep -q 'R68Trace (' MdeModulePkg/Universal/BdsDxe/BdsEntry.c || die "基座重建失败（没有 R68Trace）"

# ---- 3) 打 R76 / R77（必须干净成功；偏移允许）----
git add -A && git -c user.email=s@x -c user.name=s commit -qm base >/dev/null
git apply "$P/20261226R76-logfs-gpt/0001-bdsdxe-logfs-by-gpt-partition.patch" || die "R76 补丁打不上基座"
git apply "$P/20261226R77-esp-fatlabel/0001-bdsdxe-esp-by-fat-volume-label.patch" || die "R77 补丁打不上基座"
echo "[ok] R76 / R77 均干净应用到重建基座（上下文逐行对上）"

# ---- 4) 抽出新函数 + R64 helper，配 stub 头做 -fsyntax-only ----
python3 - MdeModulePkg/Universal/BdsDxe/BdsEntry.c "$W/check.c" <<'PY' || die "抽函数失败"
import sys
t = open(sys.argv[1], 'rb').read().decode('utf-8').replace('\r\n', '\n')
def between(a, b):
    i = t.index(a)
    return t[i:t.index(b, i)]
r76 = between('// 2026-12-26R76 y700-elden: `logfs` 的 GPT', 'STATIC\nVOID\nR68Trace (')
r64 = between('STATIC\nBOOLEAN\nR64DpPart (', 'STATIC\nBOOLEAN\nR64EspByName (')
r77 = between('// 2026-12-26R77 y700-elden: ESP 兜底', 'STATIC\nBOOLEAN\nR54TryEspBoot (')
out = ('#include "uefi-bdsdxe-syncheck-stub.h"\n\n'
       '#define R66_BUF_SZ  16384\nSTATIC UINT8  m_R66Buf[R66_BUF_SZ];\n\n'
       + r64 + '\n' + r76 + '\n' + r77 + '\n')
open(sys.argv[2], 'w').write(out)
PY
cp "$STUB" "$W/uefi-bdsdxe-syncheck-stub.h"
# -Wno-unused-function：隔离编译里新函数没人调用，该警告是必然的（真树里由 R68Trace / R54TryEspBoot 调）
clang -fsyntax-only -std=c99 -fshort-wchar -Wall -Wextra \
  -Wno-unused-function -Wno-unused-parameter -Wno-unused-variable -Wno-sign-compare \
  -Wno-unused-but-set-variable "$W/check.c" 2>"$W/clang.err"
rc=$?
if [ "$rc" != 0 ] || [ -s "$W/clang.err" ]; then
	echo "--- clang 输出 ---" >&2
	cat "$W/clang.err" >&2
	die "隔离语法检查未通过"
fi
echo "[ok] clang -fsyntax-only -Wall -Wextra：R76/R77 新增函数 + R64 helper 0 error / 0 实质 warning"
echo "r76r77-syncheck: PASS（仅隔离语法检查；真构建未做 —— Mu 源树不在盘）"
