#!/bin/sh
# 设备侧 ATL 运行脚本（POSIX sh；整文件 scp 到 /tmp 后 sh 执行）
# 用法: sh /tmp/device-run-atl-mr383.sh <tag> <apk-path>
set -u
PREFIX=/opt/atl-arm64
U=xuqianhui1001
TAG="${1:-mr383}"
APK="${2:-/home/xuqianhui1001/atl-accelerace.apk}"
RT=/tmp/atl-rt
H=/tmp/atl-home
TMPD=/tmp/atl-tmp
APP=/tmp/atl-appdata
OUT=/tmp/atl-run-$TAG
rm -rf "$OUT" "$RT" "$H" "$TMPD" "$APP"
mkdir -p "$OUT" "$RT" "$H" "$TMPD" "$APP"
chown -R "$U:$U" "$RT" "$H" "$TMPD" "$APP" "$OUT"
runuser -u "$U" -- env XDG_RUNTIME_DIR="$RT" WAYLAND_DISPLAY=atl-test timeout -k 5 90 weston --backend=headless --socket=atl-test --log="$OUT/weston.log" &
WPID=$!
i=0
while [ "$i" -lt 20 ]; do
	[ -S "$RT/atl-test" ] && break
	i=$((i + 1))
	sleep 1
done
runuser -u "$U" -- timeout -k 10 60 env -u DISPLAY \
	PATH="$PREFIX/bin:/usr/local/bin:/usr/bin:/bin" \
	XDG_RUNTIME_DIR="$RT" WAYLAND_DISPLAY=atl-test \
	HOME="$H" TMPDIR="$TMPD" ANDROID_APP_DATA_DIR="$APP" \
	WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS=1 ATL_UGLY_ENABLE_WEBVIEW=1 \
	GSK_RENDERER=cairo \
	LD_LIBRARY_PATH=/opt/atl-arm64/lib/aarch64-linux-gnu:/opt/atl-arm64/lib/art:/opt/atl-arm64/lib \
	"$PREFIX/bin/android-translation-layer" "$APK" > "$OUT/atl.log" 2>&1
rc=$?
echo "atl_rc=$rc" > "$OUT/rc"
kill "$WPID" 2>/dev/null
wait "$WPID" 2>/dev/null
echo "=== marker counts ==="
echo "onCreate=$(grep -c 'onCreate' "$OUT/atl.log" 2>/dev/null || true)"
echo "onJsConfirm=$(grep -c 'onJsConfirm' "$OUT/atl.log" 2>/dev/null || true)"
echo "setOnDismissListener_called=$(grep -c 'setOnDismissListener called' "$OUT/atl.log" 2>/dev/null || true)"
echo "setOnDismissListener_any=$(grep -c 'setOnDismissListener' "$OUT/atl.log" 2>/dev/null || true)"
echo "showing_dialog=$(grep -c 'showing the Dialog' "$OUT/atl.log" 2>/dev/null || true)"
echo "timedout=$(grep -c 'timed out waiting for the JsResult' "$OUT/atl.log" 2>/dev/null || true)"
echo "NoSuchMethodError=$(grep -c 'NoSuchMethodError' "$OUT/atl.log" 2>/dev/null || true)"
echo "JNI_DETECTED_ERROR=$(grep -c 'JNI DETECTED ERROR' "$OUT/atl.log" 2>/dev/null || true)"
echo "Fatal_signal=$(grep -c 'Fatal signal' "$OUT/atl.log" 2>/dev/null || true)"
echo "SIGSEGV=$(grep -c 'SIGSEGV' "$OUT/atl.log" 2>/dev/null || true)"
cat "$OUT/rc"
echo "=== log tail ==="
tail -n 30 "$OUT/atl.log" 2>/dev/null
exit 0
