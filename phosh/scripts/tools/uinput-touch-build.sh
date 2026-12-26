#!/bin/sh
# uinput-touch-build.sh — 构建 tools/uinput-touch.c（虚拟多点触摸屏注入器）。
#   usage: phosh/scripts/tools/uinput-touch-build.sh [--host]
# 默认交叉编 aarch64（设备用）；--host 编本机 x86_64（仅离线自检/--dry-run 用）。
# 产物（统一路径，与 device-ctl --install-uinput 读取的 device/out/tools/uinput-touch 一致）：
#   交叉：<repo>/device/out/tools/uinput-touch
#   宿主：<repo>/device/out/tools/uinput-touch-host
# 可用 UINPUT_OUT_DIR 覆盖输出目录（目录自动创建）。
set -eu
SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$SCRIPT_DIR/../../.." && pwd)
OUT_DIR=${UINPUT_OUT_DIR:-$ROOT/device/out/tools}
mkdir -p "$OUT_DIR"

CC=${CC:-aarch64-linux-gnu-gcc}
OUT=$OUT_DIR/uinput-touch
STATIC="-static"
if [ "${1:-}" = "--host" ]; then
	CC=${HOSTCC:-gcc}
	OUT=$OUT_DIR/uinput-touch-host
	STATIC=""
fi
command -v "$CC" >/dev/null 2>&1 || { echo "缺编译器 $CC（或加 --host 用本机 gcc）" >&2; exit 1; }
# shellcheck disable=SC2086
$CC -O2 -Wall -Wextra $STATIC -o "$OUT" "$SCRIPT_DIR/uinput-touch.c" -lm
echo "built: $OUT"
file "$OUT" | sed 's/^/  /'
