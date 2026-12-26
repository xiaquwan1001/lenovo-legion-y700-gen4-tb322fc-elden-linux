#!/bin/sh
# device-run-atl-click.sh — 设备侧 ATL 弹窗点击闭环运行脚本（POSIX sh；整文件 scp 到 /tmp 后 sh 执行）
#
# 用法: sh /tmp/device-run-atl-click.sh <tag>   tag = probe | ok | cancel
#   probe  = 只读 a11y 树（不做动作）
#   ok     = AT-SPI DoAction(0) 点 OK 节点，等 JS 回值闭环（第二次 showing the Dialog）
#   cancel = AT-SPI DoAction(0) 点 Cancel 节点，等「无第二次弹窗 + 无 30 s 超时」
# 只写 /tmp；不改系统文件；weston headless（不抢物理屏）。
set -u
PREFIX=/opt/atl-arm64
JAR=/opt/atl-arm64/lib/aarch64-linux-gnu/java/dex/android_translation_layer/api-impl.jar
U=xuqianhui1001
TAG="${1:-probe}"
APK="${2:-/home/xuqianhui1001/atl-accelerace.apk}"
RT=/tmp/atl-rt
H=/tmp/atl-home
TMPD=/tmp/atl-tmp
APP=/tmp/atl-appdata
OUT=/tmp/atl-run-$TAG
BUSADDR="unix:path=/run/user/1001/bus"
A11YBUS="unix:path=/run/user/1001/at-spi/bus_0"
[ -e /run/user/1001/at-spi/bus ] && A11YBUS="unix:path=/run/user/1001/at-spi/bus"
rm -rf "$OUT" "$RT" "$H" "$TMPD" "$APP"
mkdir -p "$OUT" "$RT" "$H" "$TMPD" "$APP"
chown -R "$U:$U" "$RT" "$H" "$TMPD" "$APP" "$OUT"
{
	echo "tag=$TAG"
	echo "jar_sha_at_run=$(sha256sum "$JAR" | cut -d' ' -f1)"
	echo "apk_sha_at_run=$(sha256sum "$APK" | cut -d' ' -f1)"
	echo "date_start=$(date -u +%FT%TZ)"
} > "$OUT/meta"

runuser -u "$U" -- env XDG_RUNTIME_DIR="$RT" WAYLAND_DISPLAY=atl-test \
	timeout -k 5 230 weston --backend=headless --socket=atl-test --width=1024 --height=640 --log="$OUT/weston.log" &
WPID=$!
i=0
while [ "$i" -lt 25 ]; do
	[ -S "$RT/atl-test" ] && break
	i=$((i + 1))
	sleep 1
done
echo "weston_wait_loops=$i" >> "$OUT/meta"

runuser -u "$U" -- timeout -k 10 180 env -u DISPLAY \
	PATH="$PREFIX/bin:/usr/local/bin:/usr/bin:/bin" \
	XDG_RUNTIME_DIR="$RT" WAYLAND_DISPLAY=atl-test \
	DBUS_SESSION_BUS_ADDRESS="$BUSADDR" \
	HOME="$H" TMPDIR="$TMPD" ANDROID_APP_DATA_DIR="$APP" \
	WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS=1 ATL_UGLY_ENABLE_WEBVIEW=1 \
	GSK_RENDERER=cairo \
	LD_LIBRARY_PATH=/opt/atl-arm64/lib/aarch64-linux-gnu:/opt/atl-arm64/lib/art:/opt/atl-arm64/lib \
	"$PREFIX/bin/android-translation-layer" "$APK" > "$OUT/atl.log" 2>&1 &
APID=$!

# 等弹窗出现（showing the Dialog）
j=0
up=0
while [ "$j" -lt 130 ]; do
	if tr -d '\000' < "$OUT/atl.log" 2>/dev/null | grep -q 'showing the Dialog'; then up=$j; break; fi
	j=$((j + 1))
	sleep 1
done
echo "dialog_up_after_secs=$up" >> "$OUT/meta"
echo "=== dialog_up_after_secs=$up"

# a11y 树（只读）
if [ -f /tmp/atspi-atl.py ]; then
	python3 /tmp/atspi-atl.py list --app android-translation-layer --max-depth 10 --bus "$A11YBUS" > "$OUT/a11y-list.txt" 2>&1
	echo "a11y_list_rc=$?" >> "$OUT/meta"
	python3 /tmp/atspi-atl.py list --app android-translation-layer --actions-only --max-depth 10 --bus "$A11YBUS" > "$OUT/a11y-actions.txt" 2>&1
	echo "a11y_actions_rc=$?" >> "$OUT/meta"
	python3 /tmp/atspi-atl.py list --app android-translation-layer --grep asafonov --max-depth 10 --bus "$A11YBUS" > "$OUT/a11y-asafonov.txt" 2>&1
else
	echo "atspi-atl.py missing" > "$OUT/a11y-list.txt"
fi

if [ "$TAG" = ok ] || [ "$TAG" = cancel ] || [ "$TAG" = close ]; then
	case "$TAG" in
		ok)     ACTARGS="--name OK --role button --index 0" ;;
		cancel) ACTARGS="--name Cancel --role button --index 0" ;;
		close)  ACTARGS="--name asafonov.org --role window --index 0" ;;
	esac
	echo "=== act $TAG ($ACTARGS)"
	# shellcheck disable=SC2086
	python3 /tmp/atspi-atl.py act --app android-translation-layer $ACTARGS --bus "$A11YBUS" > "$OUT/act.txt" 2>&1
	echo "act_rc=$?" >> "$OUT/meta"
	cat "$OUT/act.txt"
	# 等 JS 回值闭环：OK -> 第二次 showing the Dialog（reload）；Cancel/close -> 无第二次
	k=0
	while [ "$k" -lt 40 ]; do
		k=$((k + 1))
		n=$(tr -d '\000' < "$OUT/atl.log" 2>/dev/null | grep -c 'showing the Dialog')
		if [ "${n:-0}" -ge 2 ]; then echo "second_dialog_after_secs=$k" >> "$OUT/meta"; break; fi
		sleep 1
	done
	echo "second_dialog_count=$(tr -d '\000' < "$OUT/atl.log" 2>/dev/null | grep -c 'showing the Dialog')" >> "$OUT/meta"
fi

sleep 2
kill "$APID" 2>/dev/null
sleep 1
kill "$WPID" 2>/dev/null
wait "$APID" 2>/dev/null
wait "$WPID" 2>/dev/null
echo "date_end=$(date -u +%FT%TZ)" >> "$OUT/meta"

L="$OUT/atl.log"
echo "=== meta ==="
cat "$OUT/meta"
echo "=== marker counts ==="
for pat in 'onJsConfirm' 'making an AlertDialog' 'setPositiveButton called' 'setNegativeButton called' 'setOnDismissListener' 'showing the Dialog' 'onCreate - Dialog' 'timed out waiting for the JsResult' 'dismissing the Dialog' 'NoSuchMethodError' 'JNI DETECTED ERROR' 'Fatal signal' 'SIGABRT' 'SIGSEGV'; do
	printf '%s=%s\n' "$pat" "$(tr -d '\000' < "$L" 2>/dev/null | grep -c "$pat")"
done
echo "=== key lines (numbered) ==="
tr -d '\000' < "$L" 2>/dev/null | grep -n -E 'onCreate|onJsConfirm|making an AlertDialog|setMessage called|setPositiveButton|setNegativeButton|setOnDismissListener|showing the Dialog|onCreate - Dialog|timed out waiting|dismissing the Dialog|NoSuchMethodError|JNI DETECTED|Fatal signal|SIGABRT|SIGSEGV' | head -60
echo "=== key lines tail ==="
tr -d '\000' < "$L" 2>/dev/null | tail -n 8
echo "=== a11y (list, first 60) ==="
head -60 "$OUT/a11y-list.txt" 2>/dev/null
echo "=== a11y (actions-only, first 60) ==="
head -60 "$OUT/a11y-actions.txt" 2>/dev/null
echo "=== files ==="
ls -la "$OUT"
exit 0
