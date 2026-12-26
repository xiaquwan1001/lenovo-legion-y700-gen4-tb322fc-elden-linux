#!/usr/bin/env bash
# install.sh — 把 r87 的 OpenXR 桩 fail-fast 补丁铺进**新**ATL 源树 + **新**前缀（r86 基线只读）。
#
# 做五件事（全部加法：源树是 cp -a 出来的新树，基线 out/atl-20261204 与 ~/.local/atl-gap-r86 一字未动）：
#   1) cp -a <src-base> <out-src>                        新 ATL 源树（含其 build/）
#   2) patch -p1 < 0001-...patch                         只改 src/libandroid/native_window.c
#   3) <out-src>/build/build.ninja 里把源树绝对路径改到新树（meson 构建目录搬家，唯一必要改动）
#   4) ninja -C <out-src>/build                          重编 libandroid.so.0
#   5) cp -a <prefix-base> <out-prefix> + 换掉前缀里的 libandroid.so.0
#
# 用法：
#   patches-userland/atl-openxr-failfast-20261212/install.sh \
#       [--src-base <ATL 源树>] [--out-src <新源树>] \
#       [--prefix-base <前缀>]  [--out-prefix <新前缀>] [--dry-run]
#
# 默认值 = 本轮 r87 实测参数：
#   --src-base    out/atl-20261204/src/android_translation_layer
#   --out-src     out/atl-gap-r87/src/android_translation_layer
#   --prefix-base ~/.local/atl-gap-r86
#   --out-prefix  out/atl-gap-r87/prefix
#
# ★ 为什么必须改 build.ninja：meson 生成的 ninja 文件里源树路径是绝对值，
#   cp -a 之后不搬这 250 处，ninja 编的还是旧树的 .c。`..` 合并出来的
#   `<新树>/../art_standalone` 要改回原处（是兄弟目录里的预编译 dx 工具，不属于本补丁）。
#
# 回退：rm -rf <out-src> <out-prefix>（基线全部只读）
set -eu

HERE="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$HERE/../../../.." && pwd)"
PATCH_FILE="$HERE/0001-libandroid-openxr-fail-fast-when-runtime-missing.patch"

SRC_BASE="$REPO/out/atl-20261204/src/android_translation_layer"
OUT_SRC="$REPO/out/atl-gap-r87/src/android_translation_layer"
PREFIX_BASE="$HOME/.local/atl-gap-r86"
OUT_PREFIX="$REPO/out/atl-gap-r87/prefix"
DRY=0

while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help) sed -n '2,28p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    --src-base)   SRC_BASE="${2:?--src-base 需要值}"; shift 2 ;;
    --out-src)    OUT_SRC="${2:?--out-src 需要值}"; shift 2 ;;
    --prefix-base) PREFIX_BASE="${2:?--prefix-base 需要值}"; shift 2 ;;
    --out-prefix) OUT_PREFIX="${2:?--out-prefix 需要值}"; shift 2 ;;
    --dry-run) DRY=1; shift ;;
    *) echo "[usage] 未知选项: $1" >&2; exit 2 ;;
  esac
done

[ -f "$SRC_BASE/src/libandroid/native_window.c" ] || { echo "[env] 源树不可用: $SRC_BASE" >&2; exit 2; }
[ -x "$PREFIX_BASE/bin/android-translation-layer" ] || { echo "[env] 前缀不可用: $PREFIX_BASE" >&2; exit 2; }
[ -f "$PATCH_FILE" ] || { echo "[env] 缺补丁: $PATCH_FILE" >&2; exit 2; }
[ "$OUT_SRC" = "$SRC_BASE" ] && { echo "[env] --out-src 不得等于 --src-base（基线只读）" >&2; exit 2; }
[ "$OUT_PREFIX" = "$PREFIX_BASE" ] && { echo "[env] --out-prefix 不得等于 --prefix-base（基线只读）" >&2; exit 2; }

echo "[install] src=$SRC_BASE -> $OUT_SRC"
echo "[install] prefix=$PREFIX_BASE -> $OUT_PREFIX"

if [ "$DRY" = 1 ]; then
  echo "[dry-run] cp -a $SRC_BASE $OUT_SRC"
  echo "[dry-run] patch -p1 -d $OUT_SRC < $PATCH_FILE"
  echo "[dry-run] python3: $OUT_SRC/build/build.ninja 里 '$SRC_BASE' -> '$OUT_SRC'，再把 '$OUT_SRC/../art_standalone' 改回 '$SRC_BASE/../art_standalone'"
  echo "[dry-run] ninja -C $OUT_SRC/build libandroid.so.0"
  echo "[dry-run] cp -a $PREFIX_BASE $OUT_PREFIX"
  echo "[dry-run] cp $OUT_SRC/build/libandroid.so.0 $OUT_PREFIX/lib/x86_64-linux-gnu/libandroid.so.0"
  exit 0
fi

# 1) 新源树
[ -d "$OUT_SRC" ] || cp -a "$SRC_BASE" "$OUT_SRC"

# 2) 打补丁（幂等：已打过的树跳过）
if grep -q 'returning XR_ERROR_RUNTIME_UNAVAILABLE' "$OUT_SRC/src/libandroid/native_window.c"; then
  echo "[install] 源树已含 fail-fast 补丁，跳过 patch"
else
  patch -p1 -d "$OUT_SRC" --batch < "$PATCH_FILE"
fi

# 3) 把 meson 构建目录里写死的源树绝对路径搬到新树
python3 - "$OUT_SRC/build/build.ninja" "$SRC_BASE" "$OUT_SRC" <<'PY'
import sys
ninja, src_base, out_src = sys.argv[1], sys.argv[2], sys.argv[3]
text = open(ninja).read()
sibling = src_base + "/../art_standalone"          # 兄弟目录里的预编译 dx，仍指原处
text = text.replace(sibling, "@@ART_STANDALONE@@")
text = text.replace(src_base, out_src)
text = text.replace("@@ART_STANDALONE@@", sibling)
open(ninja, "w").write(text)
PY

# 4) 重编（只 libandroid.so.0 需要；ninja 会连带把 upcalls.h 之类前置物重新生成）
ninja -C "$OUT_SRC/build" libandroid.so.0

# 5) 新前缀 + 换 .so
[ -d "$OUT_PREFIX" ] || cp -a "$PREFIX_BASE" "$OUT_PREFIX"
install -m 0755 "$OUT_SRC/build/libandroid.so.0" "$OUT_PREFIX/lib/x86_64-linux-gnu/libandroid.so.0"

echo "[install] done"
echo "[install] 跑法：ATL_PREFIX=$OUT_PREFIX XDG_DATA_DIRS=$OUT_PREFIX/share:/usr/local/share:/usr/share \\"
echo "                   bash scripts/atl-run.sh -o out/atl-gap-r87/after <apk>"
