#!/bin/bash
# 生成 sensors HAL 需要的 AIDL NDK 头（android.hardware.{sensors,common,common.fmq}）
# 输入 = AOSP android17-release 稀疏克隆（aidl_api/*/current 冻结快照，与设备 V3 ABI 一致）
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
AIDL=${AIDL:-/tmp/bt-pre/linux-x86/bin/aidl}
LIB=${AIDL_LIB:-/tmp/bt-pre/linux-x86/lib64}
SRCROOT=${SRCROOT:-/tmp/hwi-sensors}
OUT=${OUT_AIDL:-$HERE/gen-aidl}
SRC=${OUT_AIDL_SRC:-$HERE/gen-aidl-src}
[ -x "$AIDL" ] || { echo "缺 aidl: $AIDL" >&2; exit 1; }
export LD_LIBRARY_PATH=$LIB${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}
INC=""; files=""
for i in "$SRCROOT"/sensors/aidl "$SRCROOT"/common/aidl "$SRCROOT"/common/fmq/aidl; do
  for cur in "$i"/aidl_api/*/current; do
    [ -d "$cur" ] || continue
    INC="$INC -I$cur"
    files="$files $(find "$cur" -name '*.aidl' | sort | tr '\n' ' ')"
  done
done
rm -rf "$OUT" "$SRC"; mkdir -p "$OUT" "$SRC"
"$AIDL" --lang=ndk --structured --stability=vintf $INC -h "$OUT" -o "$SRC" $files
echo "gen-aidl: ndk $(find "$OUT/aidl" -name '*.h' | wc -l) headers"
ls "$OUT/aidl/android/hardware/sensors" | head
