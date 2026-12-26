#!/bin/sh
# uinput-power-build.sh — 构建 tools/uinput-power.c（只广告 KEY_POWER 的虚拟键盘，phosh !2018 夹具 P0-3）
#   默认交叉编 aarch64 -static（设备用），--host 用本机 gcc（只作 --list/--dry-run 自检）。
#   产物：phosh/out/tools/uinput-power（交叉）/ phosh/out/tools/uinput-power-host（本机）。
#   注：产物路径取 phosh/out/tools/（夹具草案 §8 P0-3 的验收口径）；uinput-back-build.sh 现落在
#   phosh/scripts/out/tools/，两处不一致，本脚本按草案落 phosh/out/tools/。
#   用法: tools/uinput-power-build.sh [--host]
set -eu
PHOSH=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
SRC="$PHOSH/scripts/tools/uinput-power.c"
OUT_DIR="$PHOSH/out/tools"
mkdir -p "$OUT_DIR"

if [ "${1:-}" = "--host" ]; then
	CC=${HOSTCC:-gcc}
	command -v "$CC" >/dev/null 2>&1 || { echo "[uinput-power-build] host compiler not found: $CC" >&2; exit 1; }
	echo "[uinput-power-build] $CC -O2 -Wall -Wextra -> out/tools/uinput-power-host"
	"$CC" -O2 -Wall -Wextra -o "$OUT_DIR/uinput-power-host" "$SRC"
	echo "[uinput-power-build] host build done: $OUT_DIR/uinput-power-host"
	exit 0
fi

CC=${CC:-}
[ -n "$CC" ] || CC=$(command -v aarch64-linux-gnu-gcc || echo "$HOME/bin/aarch64-linux-gnu-gcc")
[ -x "$CC" ] || { echo "[uinput-power-build] aarch64 cross compiler not found: $CC（或加 --host 用本机 gcc）" >&2; exit 1; }
echo "[uinput-power-build] $CC -static -O2 -Wall -Wextra -> out/tools/uinput-power"
"$CC" -static -O2 -Wall -Wextra -o "$OUT_DIR/uinput-power" "$SRC"
STRIP=$(echo "$CC" | sed 's/gcc$/strip/')
[ -x "$STRIP" ] && "$STRIP" "$OUT_DIR/uinput-power" || true
if command -v file >/dev/null 2>&1; then
	file "$OUT_DIR/uinput-power"
fi
echo "[uinput-power-build] aarch64 build done: $OUT_DIR/uinput-power"
