#!/usr/bin/env bash
# install.sh — 把 r86 的提供方（jsoncpp / OpenXR loader soname / zlib）铺进一个**新**ATL 前缀。
#
# 只做四件事，全部加法（零编译、零源码改动、零 git 改动）：
#   1) cp -a <base> <out>                      基线前缀（默认 = 累计链 ~/.local/atl-r74-chain）
#   2) libjsoncpp.so.25 -> /usr/lib/x86_64-linux-gnu/libjsoncpp.so.26   （oculus 的 loader DT_NEEDED）
#   3) libz.so.1         -> /lib/x86_64-linux-gnu/libz.so.1             （glmark2 的 libz.so NEEDED）
#   4) share/bionic_translation/cfg.d/{jsoncpp,openxr-loader-soname,zlib}-r86.cfg
#
# 用法：
#   patches-userland/atl-gap-r86-20261212/install.sh [--base <前缀>] [--out <前缀>] [--dry-run]
# 运行期（r50 §2 现查的硬约束）：shim linker 只读 $XDG_DATA_DIRS/bionic_translation/cfg.d，前缀内 cfg.d 从不被读，
#   所以跑 ATL 必须带 XDG_DATA_DIRS=<out>/share:/usr/local/share:/usr/share
# 回退：rm -rf <out>（基线前缀一字未动）
set -eu

HERE="$(cd "$(dirname "$0")" && pwd)"
BASE="$HOME/.local/atl-r74-chain"
OUT=""
DRY=0

while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help) sed -n '2,20p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    --base) BASE="${2:?--base 需要值}"; shift 2 ;;
    --out)  OUT="${2:?--out 需要值}"; shift 2 ;;
    --dry-run) DRY=1; shift ;;
    *) echo "[usage] 未知选项: $1" >&2; exit 2 ;;
  esac
done

[ -n "$OUT" ] || { echo "[usage] 必须给 --out <新前缀>" >&2; exit 2; }
[ -x "$BASE/bin/android-translation-layer" ] || { echo "[env] 基线前缀不可用: $BASE" >&2; exit 2; }
[ "$OUT" = "$BASE" ] && { echo "[env] --out 不得等于 --base（基线只读）" >&2; exit 2; }

JSONCPP_TARGET=/usr/lib/x86_64-linux-gnu/libjsoncpp.so.26
ZLIB_TARGET=/lib/x86_64-linux-gnu/libz.so.1
[ -e "$JSONCPP_TARGET" ] || { echo "[env] 宿主缺 $JSONCPP_TARGET（apt install libjsoncpp26 或改本脚本）" >&2; exit 2; }
[ -e "$ZLIB_TARGET" ]    || { echo "[env] 宿主缺 $ZLIB_TARGET" >&2; exit 2; }

echo "[install] base=$BASE out=$OUT"
if [ "$DRY" = 1 ]; then
  echo "[dry-run] cp -a $BASE $OUT"
  echo "[dry-run] ln -sfn $JSONCPP_TARGET $OUT/lib/x86_64-linux-gnu/libjsoncpp.so.25"
  echo "[dry-run] ln -sfn $ZLIB_TARGET    $OUT/lib/x86_64-linux-gnu/libz.so.1"
  echo "[dry-run] install -m 0644 $HERE/cfg/{jsoncpp,openxr-loader-soname,zlib}-r86.cfg $OUT/share/bionic_translation/cfg.d/"
  exit 0
fi

[ -e "$OUT" ] || cp -a "$BASE" "$OUT"
ln -sfn "$JSONCPP_TARGET" "$OUT/lib/x86_64-linux-gnu/libjsoncpp.so.25"
ln -sfn "$ZLIB_TARGET"    "$OUT/lib/x86_64-linux-gnu/libz.so.1"
install -m 0644 "$HERE"/cfg/jsoncpp-r86.cfg "$HERE"/cfg/openxr-loader-soname-r86.cfg "$HERE"/cfg/zlib-r86.cfg \
  "$OUT/share/bionic_translation/cfg.d/"

echo "[install] 前缀内与基线相比的增量（应当恰好 5 项）:"
diff -rq "$BASE" "$OUT" 2>/dev/null | sed -n '1,10p'
echo "[install] api-impl.jar sha256: $(sha256sum "$OUT/lib/x86_64-linux-gnu/java/dex/android_translation_layer/api-impl.jar" | cut -d' ' -f1)"
echo "[install] 运行期请带: XDG_DATA_DIRS=$OUT/share:/usr/local/share:/usr/share"
