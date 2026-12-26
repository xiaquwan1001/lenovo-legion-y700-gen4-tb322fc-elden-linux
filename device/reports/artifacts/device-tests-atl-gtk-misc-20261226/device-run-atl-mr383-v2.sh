#!/bin/sh
# 设备侧 ATL 运行脚本 v2（POSIX sh；整文件 scp 到 /tmp 后 sh 执行）
# 用途：在已安装 api-impl.jar 的前提下跑 Accelerrace 60~120s，收集弹窗路径标记。
# 用法: sh /tmp/device-run-atl-mr383-v2.sh <tag> [apk-path]
set -u
PREFIX=/opt/atl-arm64
JAR=/opt/atl-arm64/lib/aarch64-linux-gnu/java/dex/android_translation_layer/api-impl.jar
U=xuqianhui1001
TAG="${1:-mr383v2}"
APK="${2:-/home/xuqianhui1001/atl-accelerace.apk}"
RT=/tmp/atl-rt
H=/tmp/atl-home
TMPD=/tmp/atl-tmp
APP=/tmp/atl-appdata
OUT=/tmp/atl-run-$TAG
rm -rf "$OUT" "$RT" "$H" "$TMPD" "$APP"
mkdir -p "$OUT" "$RT" "$H" "$TMPD" "$APP"
chown -R "$U:$U" "$RT" "$H" "$TMPD" "$APP" "$OUT"
echo "jar_sha_at_run=$(sha256sum "$JAR" | cut -d' ' -f1)" > "$OUT/meta"
echo "apk_sha_at_run=$(sha256sum "$APK" | cut -d' ' -f1)" >> "$OUT/meta"
echo "date_start=$(date -u +%FT%TZ)" >> "$OUT/meta"
runuser -u "$U" -- env XDG_RUNTIME_DIR="$RT" WAYLAND_DISPLAY=atl-test timeout -k 5 160 weston --backend=headless --socket=atl-test --log="$OUT/weston.log" &
WPID=$!
i=0
while [ "$i" -lt 25 ]; do
	[ -S "$RT/atl-test" ] && break
	i=$((i + 1))
	sleep 1
done
echo "weston_wait_loops=$i" >> "$OUT/meta"
runuser -u "$U" -- timeout -k 10 110 env -u DISPLAY \
	PATH="$PREFIX/bin:/usr/local/bin:/usr/bin:/bin" \
	XDG_RUNTIME_DIR="$RT" WAYLAND_DISPLAY=atl-test \
	HOME="$H" TMPDIR="$TMPD" ANDROID_APP_DATA_DIR="$APP" \
	WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS=1 ATL_UGLY_ENABLE_WEBVIEW=1 \
	GSK_RENDERER=cairo \
	LD_LIBRARY_PATH=/opt/atl-arm64/lib/aarch64-linux-gnu:/opt/atl-arm64/lib/art:/opt/atl-arm64/lib \
	"$PREFIX/bin/android-translation-layer" "$APK" > "$OUT/atl.log" 2>&1
rc=$?
echo "atl_rc=$rc" > "$OUT/rc"
echo "date_end=$(date -u +%FT%TZ)" >> "$OUT/meta"
kill "$WPID" 2>/dev/null
wait "$WPID" 2>/dev/null
L="$OUT/atl.log"
echo "=== meta ==="
cat "$OUT/meta"
echo "=== marker counts ==="
for pat in 'onCreate' 'onJsConfirm' 'making an AlertDialog' 'setMessage called' 'setPositiveButton called' 'setNegativeButton called' 'setOnDismissListener' 'setOnDismissListener called' 'showing the Dialog' 'onCreate - Dialog' 'timed out waiting for the JsResult' 'dismissing the Dialog' 'NoSuchMethodError' 'JNI DETECTED ERROR' 'Fatal signal' 'SIGABRT' 'SIGSEGV'; do
	printf '%s=%s\n' "$pat" "$(tr -d '\000' < "$L" 2>/dev/null | grep -c "$pat")"
done
echo "=== key lines (numbered) ==="
tr -d '\000' < "$L" 2>/dev/null | grep -n -E 'onCreate|onJsConfirm|making an AlertDialog|setMessage called|setPositiveButton|setNegativeButton|setOnDismissListener|showing the Dialog|onCreate - Dialog|timed out waiting|dismissing the Dialog|NoSuchMethodError|JNI DETECTED|Fatal signal|SIGABRT|SIGSEGV' | head -40
echo "=== log tail ==="
tr -d '\000' < "$L" 2>/dev/null | tail -n 12
echo "=== files ==="
ls -la "$OUT"
exit 0
