#!/bin/bash
# build-jitter-capture.sh — 构建 phosh/scripts/tools/jitter-capture（App 网格首滑抖动夹具 §3.3）。
#
#   phosh/scripts/build-jitter-capture.sh --host    # host 自检件 → phosh/scripts/tools/jitter-capture
#   phosh/scripts/build-jitter-capture.sh           # 同 --host（默认）
#   phosh/scripts/build-jitter-capture.sh --cross   # aarch64 → device/out/tools/jitter-capture
#
# 照 build-cursor-capture.sh：从**本机装的** wayland-protocols staging 现生协议码
# （ext-image-capture-source-v1 / ext-image-copy-capture-v1 / ext-foreign-toplevel-list-v1
#  —— 最后一个只因 ext-image-capture-source 引用了 ext_foreign_toplevel_handle_v1_interface，
#  不链它会 undefined symbol）。生成码落 device/out/gen/jitter-capture/（每次重生成）。
#
# 协议头/依赖在 host 不可用时：**不伪造通过** —— 打印 `BUILD-SKIPPED: ...` 并以 75 退出。
set -uo pipefail
REPO=$(cd "$(dirname "$0")/../.." && pwd)
OUT_HOST="$REPO/phosh/scripts/tools/jitter-capture"
OUT_CROSS="$REPO/device/out/tools/jitter-capture"
GEN="$REPO/device/out/gen/jitter-capture"
SRC="$REPO/phosh/scripts/tools/jitter-capture.c"

MODE=host
case "${1:-}" in
--host)  MODE=host ;;
--cross) MODE=cross ;;
-h|--help) sed -n '2,16p' "$0"; exit 0 ;;
"") MODE=host ;;
*) echo "build-jitter-capture: 未知参数 '${1}'（--host|--cross）" >&2; exit 2 ;;
esac

skip() { echo "BUILD-SKIPPED: $*"; exit 75; }

[ -f "$SRC" ] || skip "缺源文件 $SRC"

SCANNER=${SCANNER:-$(pkg-config --variable=wayland_scanner wayland-scanner 2>/dev/null || echo wayland-scanner)}
command -v "$SCANNER" >/dev/null 2>&1 || skip "找不到 wayland-scanner（缺 wayland-protocols/wayland-bin？）"

WP_DATADIR=${WP_DATADIR:-$(pkg-config --variable=pkgdatadir wayland-protocols 2>/dev/null || echo /usr/share/wayland-protocols)}
STAGING="$WP_DATADIR/staging"
for f in ext-image-capture-source/ext-image-capture-source-v1.xml \
         ext-image-copy-capture/ext-image-copy-capture-v1.xml \
         ext-foreign-toplevel-list/ext-foreign-toplevel-list-v1.xml; do
	[ -f "$STAGING/$f" ] || skip "缺 $STAGING/$f（wayland-protocols 太老，需含 ext-image-copy-capture 的 staging）"
done

mkdir -p "$GEN" || skip "建不了生成目录 $GEN"
GEN_SRCS=()
for base in ext-image-capture-source-v1 ext-image-copy-capture-v1 ext-foreign-toplevel-list-v1; do
	case "$base" in
	ext-image-capture-source-v1) dir=ext-image-capture-source ;;
	ext-image-copy-capture-v1)   dir=ext-image-copy-capture ;;
	*)                           dir=ext-foreign-toplevel-list ;;
	esac
	"$SCANNER" client-header "$STAGING/$dir/$base.xml" "$GEN/$base-client-protocol.h" ||
		skip "wayland-scanner client-header 失败（$base）"
	"$SCANNER" private-code "$STAGING/$dir/$base.xml" "$GEN/$base-protocol.c" ||
		skip "wayland-scanner private-code 失败（$base）"
	GEN_SRCS+=("$GEN/$base-protocol.c")
done
echo "== generated ${#GEN_SRCS[@]} protocol sources in $GEN"

if [ "$MODE" = cross ]; then
	SYSROOT="$REPO/device/out/sysroot-sid-arm64"
	CC=${CC:-aarch64-linux-gnu-gcc}
	[ -d "$SYSROOT" ] || skip "缺食 sysroot $SYSROOT"
	command -v "$CC" >/dev/null 2>&1 || skip "缺交叉编译器 $CC"
	mkdir -p "$(dirname "$OUT_CROSS")"
	echo "== $CC --sysroot=$SYSROOT → $OUT_CROSS"
	"$CC" -Wall -Wextra -O2 --sysroot="$SYSROOT" -I"$GEN" \
		-o "$OUT_CROSS" "$SRC" "${GEN_SRCS[@]}" \
		-L"$SYSROOT/usr/lib/aarch64-linux-gnu" -lwayland-client ||
		{ echo "build-jitter-capture: 交叉编译失败" >&2; exit 1; }
	file -b "$OUT_CROSS"
	echo "== sha256 $(sha256sum "$OUT_CROSS" | cut -d' ' -f1)"
	exit 0
fi

CC=${CC:-cc}
pkg-config --exists wayland-client 2>/dev/null || skip "host 缺 wayland-client（pkg-config wayland-client 不可用）"
echo "== $CC — $OUT_HOST"
# shellcheck disable=SC2046
"$CC" -Wall -Wextra -O2 -I"$GEN" -o "$OUT_HOST" "$SRC" "${GEN_SRCS[@]}" \
	$(pkg-config --cflags --libs wayland-client) ||
	{ echo "build-jitter-capture: host 编译失败" >&2; exit 1; }
file -b "$OUT_HOST"
echo "== self-check: $OUT_HOST --selftest"
"$OUT_HOST" --selftest
