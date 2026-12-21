#!/bin/bash
# uefi-build-variant.sh — 在 7-mu-lenovo 树上构建一个 **可追溯的 UEFI 变体**（G1-29 线）
#
# 用途：UEFI 实验的唯一构建入口。产出 = FD + boot payload + v0 镜像 + sha256 + 构建日志，
#       并保证「改了什么」写进 manifest；结束时把树还原（只还原本脚本动过的文件）。
#
# 用法：
#   kernel/uefi/scripts/uefi-build-variant.sh <outdir> [--ufsdxe mu|vendor] [--rmvmdxe mu|vendor]
#                                 [--shim stock|cachefix|markers|ddrmarks|ddrmarksclean|ddrmarkssys|custom:<file>]
#                                 [--patch <patchfile>]... [--clean] [--no-restore]
#
# 默认：--ufsdxe mu --rmvmdxe mu --shim stock（= 纯 Mu 基线 N）
#
# 说明：
#  - UEFI_BASE=0xFF300000 / UEFI_SIZE=0x400000 与上游 build_uefi.py 一致（ABL 报告该窗 5 MiB 可用）。
#  - 变体镜像一律 repack 成 **header v0 + base 0x10000000**（PITFALLS #387/#418：v3 被 ABL 静默忽略）。
#  - 构建可复现性：同源两次构建 FD 应逐字节相同（2026-10-24 已验证 C 变体两次同 sha）。
set -euo pipefail

REPO=${REPO:-$HOME/y700-elden/kernel/cache/build/uefi-woa-prep/repos/7-mu-lenovo}
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)
ART=$ROOT/kernel/uefi/reports/artifacts
UEFI_BASE=${UEFI_BASE:-0xff300000}
UEFI_SIZE=${UEFI_SIZE:-0x400000}

OUT=""
UFSDXE=mu
RMVMDXE=mu
SHIM=stock
SCALE=0
PATCHES=()
CLEAN=0
RESTORE=1

while [ $# -gt 0 ]; do
	case "$1" in
		--ufsdxe) UFSDXE=$2; shift 2;;
		--rmvmdxe) RMVMDXE=$2; shift 2;;
		--shim) SHIM=$2; shift 2;;
		--scale) SCALE=$2; shift 2;;
		--scale3) SCALE=3; shift;;
		--patch) PATCHES+=("$2"); shift 2;;
		--clean) CLEAN=1; shift;;
		--no-restore) RESTORE=0; shift;;
		-*) echo "unknown option: $1" >&2; exit 2;;
		*) OUT=$1; shift;;
	esac
done

[ -n "$OUT" ] || { echo "usage: $0 <outdir> [--ufsdxe mu|vendor] [--rmvmdxe mu|vendor] [--shim stock|cachefix|markers|ddrmarks|ddrmarksclean|ddrmarkssys|custom:<file>] [--patch <p>]... [--clean]" >&2; exit 2; }
[ -d "$REPO" ] || { echo "missing repo: $REPO" >&2; exit 1; }
mkdir -p "$OUT"
OUT=$(cd "$OUT" && pwd)

DEV=Platforms/PakalaPkg/Device/lenovo-y700g4
UFSDXE_DST=$DEV/PatchedBinaries/UFSDxe.efi
RMVMDXE_DST=$DEV/Binaries/QcomPkg/Drivers/RmVmDxe/RmVmDxe.efi
SHIM_SRC=$REPO/BootShim/BootShim.S
SHIM_BIN=$REPO/BootShim/BootShim.bin

cd "$REPO"

# ---------- 还原用快照 ----------
FONT_H=Platforms/AndromedaPkg/Include/Resources/font5x12.h
BK=$(mktemp -d)
trap 'rm -rf "$BK"' EXIT
cp "$SHIM_SRC" "$BK/BootShim.S"
cp "$FONT_H" "$BK/font5x12.h"
cp "$SHIM_BIN" "$BK/BootShim.bin" 2>/dev/null || true
cp "$UFSDXE_DST" "$BK/UFSDxe.efi"
cp "$RMVMDXE_DST" "$BK/RmVmDxe.efi"
APPLIED=()

# ---- 补丁应用（支持子模块内的补丁：路径按子模块根生成）----
SUBMODULES="MU_BASECORE Common/MU Common/MU_TIANO Silicon/Arm/MU_TIANO Features/CONFIG Platforms/CranePkg Platforms/SurfaceDuoACPI"
# 2026-11-07R39: 子模块里的补丁若含 CRLF，`git diff` 会把它归一化 ⇒ 裸 `git apply` 对不上，
# 补丁被静默跳过（2026-11-07 的 R40「异常 dump 不清屏」就是这样没进配方）。
# 现在每层都给一次 `--ignore-whitespace` 的兜底，只在严格 apply 失败后才用。
apply_patch() {
	local p=$1 sm
	if git apply --check "$p" 2>/dev/null; then
		git apply --verbose "$p" && { APPLIED+=(":$p"); return 0; }
		return 1
	fi
	if git apply --check --ignore-whitespace "$p" 2>/dev/null; then
		git apply --verbose --ignore-whitespace "$p" && { APPLIED+=(":$p"); echo "note: 以 --ignore-whitespace 应用 $p" >&2; return 0; }
		return 1
	fi
	for sm in $SUBMODULES; do
		[ -d "$sm/.git" ] || [ -f "$sm/.git" ] || continue
		if git -C "$sm" apply --check "$p" 2>/dev/null; then
			git -C "$sm" apply --verbose "$p" && { APPLIED+=("$sm:$p"); return 0; }
			return 1
		fi
		if git -C "$sm" apply --check --ignore-whitespace "$p" 2>/dev/null; then
			git -C "$sm" apply --verbose --ignore-whitespace "$p" && { APPLIED+=("$sm:$p"); echo "note: 以 --ignore-whitespace 应用 $sm:$p" >&2; return 0; }
			return 1
		fi
	done
	echo "patch does not apply anywhere: $p" >&2
	return 1
}
revert_patch() {
	local sm=${1%%:*} p=${1#*:}
	if [ -z "$sm" ]; then
		git apply -R "$p" 2>/dev/null || git apply -R --ignore-whitespace "$p" 2>/dev/null || return 1
	else
		git -C "$sm" apply -R "$p" 2>/dev/null || git -C "$sm" apply -R --ignore-whitespace "$p" 2>/dev/null || return 1
	fi
}
reset_tree() {
	# 必须逆序回滚：后打的补丁依赖先打的补丁的上下文
	local i
	for ((i=${#APPLIED[@]}-1; i>=0; i--)); do
		p=${APPLIED[$i]}
		[ -n "$p" ] && { revert_patch "$p" || echo "WARN: 回滚失败，工作区可能残留改动: $p" >&2; }
	done
	cp "$BK/BootShim.S" "$SHIM_SRC"
	[ -f "$BK/BootShim.bin" ] && cp "$BK/BootShim.bin" "$SHIM_BIN"
	cp "$BK/UFSDxe.efi" "$UFSDXE_DST"
	cp "$BK/font5x12.h" "$FONT_H"
	cp "$BK/RmVmDxe.efi" "$RMVMDXE_DST"
	rm -f BootShim/BootShim.elf
}
[ "$RESTORE" = 1 ] && trap 'reset_tree; rm -rf "$BK"' EXIT

# ---------- 组装变体 ----------
case "$UFSDXE" in
	mu) ;;  # PatchedBinaries 默认就是 Mu 件
	vendor) cp "$ART/uefi-dxe-20261024/vendor-UFSDxe.efi" "$UFSDXE_DST";;
	treevendor) cp "$DEV/Binaries/QcomPkg/Drivers/UFSDxe/UFSDxe.efi" "$UFSDXE_DST";;
	*) echo "bad --ufsdxe $UFSDXE" >&2; exit 2;;
esac
case "$RMVMDXE" in
	mu) [ -f "$RMVMDXE_DST.orig-mu" ] && cp "$RMVMDXE_DST.orig-mu" "$RMVMDXE_DST";;
	vendor) cp "$ART/uefi-dxe-20261024/vendor-RmVmDxe.efi" "$RMVMDXE_DST";;
	*) echo "bad --rmvmdxe $RMVMDXE" >&2; exit 2;;
esac

if [ "$SCALE" != 0 ]; then
	sed -i "s/^#define SCALE_FACTOR [0-9]*$/#define SCALE_FACTOR $SCALE/" "$FONT_H"
	grep -q "^#define SCALE_FACTOR $SCALE$" "$FONT_H" || { echo "scale patch failed" >&2; exit 1; }
fi

for p in "${PATCHES[@]:-}"; do
	[ -n "$p" ] || continue
	apply_patch "$p" >>"$OUT/build.log" 2>&1 || { echo "failed to apply $p" >&2; exit 1; }
done

case "$SHIM" in
	stock) ;;
	cachefix) git apply "$ROOT/kernel/uefi/patches/uefi/0001-bootshim-add-dc-civac-ic-iallu-before-entry.patch" 2>>"$OUT/build.log";;
	markers) git apply "$ROOT/kernel/uefi/patches/uefi/0001-bootshim-add-dc-civac-ic-iallu-before-entry.patch" \
	                "$ROOT/kernel/uefi/patches/uefi/20261031-vis/0002-bootshim-framebuffer-milestone-markers.patch" 2>>"$OUT/build.log";;
	ddrmarks) git apply "$ROOT/kernel/uefi/patches/uefi/20261101-ddr/0001-bootshim-ddr-stage-markers.patch" 2>>"$OUT/build.log";;
	ddrmarksclean) git apply "$ROOT/kernel/uefi/patches/uefi/20261102-ddr-clean/0001-bootshim-ddr-stage-markers-clean.patch" 2>>"$OUT/build.log";;
	ddrmarkssys) git apply "$ROOT/kernel/uefi/patches/uefi/20261102-ddr-clean/0002-bootshim-ddr-markers-sysram.patch" 2>>"$OUT/build.log";;
	custom:*) cp "${SHIM#custom:}" "$SHIM_BIN";;
	*) echo "bad --shim $SHIM" >&2; exit 2;;
esac

case "$SHIM" in
	custom:*) ;;
	*) rm -f BootShim/BootShim.elf BootShim/BootShim.bin
	   ./build_boot_shim.sh -b $UEFI_BASE -s $UEFI_SIZE >>"$OUT/build.log" 2>&1;;
esac

# ---------- 构建 ----------
if [ "$CLEAN" = 1 ]; then rm -rf Build/PakalaPkg/RELEASE_CLANGPDB; fi
BUILD_START=$(date +%s)
PATH=$HOME/.local/bin:$PATH GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null \
	timeout -k 10 ${BUILD_TIMEOUT:-2400} ./build_uefi.py -d lenovo-y700g4 -t RELEASE >>"$OUT/build.log" 2>&1 \
	|| echo "note: build_uefi.py rc!=0 (see build.log)" >>"$OUT/build.log"

FD=Build/PakalaPkg/RELEASE_CLANGPDB/FV/SM8750_EFI.fd
[ -f "$FD" ] || { echo "no FD produced" >&2; exit 1; }
# 防止把上一轮的旧 FD 当成本轮产物（增量构建失败时 build_uefi.py 仍返回 0 的情形）
FD_MTIME=$(stat -c %Y "$FD")
if [ "$FD_MTIME" -lt "$BUILD_START" ]; then
	echo "BUILD FAILED: FD 未被重新生成（mtime $(date -d @$FD_MTIME '+%F %T') < 构建开始）—— 见 $OUT/build.log" >&2
	exit 1
fi

cp "$FD" "$OUT/SM8750_EFI.fd"
cp BootShim/BootShim.bin "$OUT/BootShim.bin"
cp Build/PakalaPkg/bootpayload.bin "$OUT/bootpayload.bin" 2>/dev/null || true
cp Build/PakalaPkg/lenovo-y700g4.img "$OUT/lenovo-y700g4-v3.img" 2>/dev/null || true

# ---------- repack v0（PITFALLS #387/#418） ----------
# header v3/v4 的布局与 v0 不同（offset 36 不是 page_size ⇒ 不能按 v0 解析）；
# v3/v4 的 kernel 恒在 offset 4096（bootimg 规范：kernel_offset = 4096）。
python3 - "$OUT" <<'PY'
import sys, os, struct
out = sys.argv[1]
d = open(os.path.join(out, 'lenovo-y700g4-v3.img'), 'rb').read()
ks = struct.unpack_from('<I', d, 8)[0]
kv = struct.unpack_from('<I', d, 40)[0]
page = 4096 if kv >= 3 else struct.unpack_from('<I', d, 36)[0]
open(os.path.join(out, 'kernel.bin'), 'wb').write(d[page:page+ks])
PY
python3 "$REPO/ImageResources/mkbootimg.py" --kernel "$OUT/kernel.bin" --header_version 0 \
	--base 0x10000000 --kernel_offset 0x8000 --pagesize 4096 -o "$OUT/uefi-v0.img" \
	>>"$OUT/build.log" 2>&1

# ---------- manifest ----------
{
	echo "# uefi-build-variant manifest"
	echo "date=$(date -Is)"
	echo "repo=$REPO"
	echo "repo_head=$(git rev-parse HEAD)"
	echo "submodules=$(git submodule status | tr '\n' ';')"
	echo "clang=$(clang --version | head -1)"
	echo "python=$(python3 --version)"
	echo "uefi_base=$UEFI_BASE uefi_size=$UEFI_SIZE"
	echo "variant.ufsdxe=$UFSDXE variant.rmvmdxe=$RMVMDXE variant.shim=$SHIM variant.scale=$SCALE"
	echo "patches=${PATCHES[*]:-none}"
	echo "worktree_after=$(git status --porcelain | tr '\n' ';')"
} > "$OUT/manifest.txt"
(cd "$OUT" && sha256sum SM8750_EFI.fd BootShim.bin kernel.bin uefi-v0.img > SHA256SUMS)
cat "$OUT/SHA256SUMS"
