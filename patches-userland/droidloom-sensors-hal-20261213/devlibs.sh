#!/bin/bash
# devlibs.sh — 从在役 cell 拉取构建 sensors HAL 需要的 .so（只读引用，不上设备）
# 数据路径: cell /system/lib64 → (adb pull) 平板 /tmp/genhal → (scp) 本机 $DEST
# 用法: out/sensors-r94/devlibs.sh [目标目录]
set -euo pipefail
DEST=${1:-$HOME/elden-cache/src/dl-sensors/sysroot}
SER=10.177.0.2:5555
HOST=root@192.168.7.1
mkdir -p "$DEST"
LIBS="libbinder_ndk.so libfmq.so libbase.so liblog.so libutils.so libpower.so libcutils.so libc++.so android.hardware.sensors-V3-ndk.so android.hardware.common.fmq-V1-ndk.so android.hardware.common-V2-ndk.so android.system.suspend-V1-ndk.so"
timeout -k 5 60 ssh -o BatchMode=yes "$HOST" "mkdir -p /tmp/genhal"
for f in $LIBS; do
  if timeout -k 5 120 ssh -o BatchMode=yes "$HOST" \
      "timeout -k 5 60 adb -s $SER pull /system/lib64/$f /tmp/genhal/$f" >/dev/null 2>&1; then
    timeout -k 5 120 scp -q -o BatchMode=yes "$HOST:/tmp/genhal/$f" "$DEST/$f"
    echo "OK $f $(stat -c %s "$DEST/$f")"
  else
    echo "MISS $f"
  fi
done
timeout -k 5 30 ssh -o BatchMode=yes "$HOST" "rm -rf /tmp/genhal"
