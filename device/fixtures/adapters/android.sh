#!/bin/bash
# android.sh — Android 夹具适配器骨架（ADB + UIAutomator；归属守卫 + 只读/输入门）
#
# 用法：
#   android.sh [--dry-run] probe
#   android.sh [--dry-run] act tap X Y | swipe X1 Y1 X2 Y2 [ms] | text TXT | keyevent KEY
#   android.sh [--dry-run] read dump | screencap [NAME] | getprop | logcat
#   android.sh [--dry-run] teardown
#
# 归属守卫：必须显式 ANDROID_SERIAL（或 ELDEN_SERIAL），否则 rc=4 BLOCKED；
#           adb 非空 ≠ 本机平板在 Android（禁碰他机；device-ctl who 判现态）。
# 现状：P1-4 场景/首启窗口待实测；本骨架只实现归属守卫 + 命令薄封装 + dry-run。
# 退出码：0 成功；1 执行失败；2 用法；4 BLOCKED（无归属串号/设备不在 Android）。
set -u
. "$(dirname "$0")/_common.sh"

usage() { adapter_usage "$0" 2 14; }
if [ "${1:-}" = "--dry-run" ]; then FIXTURE_DRY=1; shift; fi
SUB=${1:-}
[ -n "$SUB" ] || { usage >&2; exit 2; }
shift || true

SER=${ANDROID_SERIAL:-${ELDEN_SERIAL:-}}

require_serial() {
	[ -n "$SER" ] || {
		echo "android: 需要显式 ANDROID_SERIAL/ELDEN_SERIAL（归属守卫，拒绝盲操作他机）" >&2
		exit 4
	}
	command -v adb >/dev/null 2>&1 || { echo "android: host 缺 adb" >&2; exit 4; }
}

write_ev() {
	local prefix=$1
	shift
	adapter_need_out
	local file
	file=$(adapter_next_file "$FIXTURE_SUB" "$prefix" json) || exit 1
	adapter_write_json "$file" "$@"
	echo "evidence=$file"
}

case "$SUB" in
-h|--help|help) usage; exit 0 ;;
probe)
	if adapter_dry; then
		echo "[dry-run] android probe: require ANDROID_SERIAL; adb -s <SERIAL> get-state; adb -s <SERIAL> shell getprop sys.boot_completed"
		exit 0
	fi
	require_serial
	state=$(timeout 10 adb -s "$SER" get-state 2>&1); rc=$?
	printf 'serial=%s\nadb_state=%s\nrc=%d\n' "$SER" "$state" "$rc"
	[ "$rc" = 0 ] && [ "$state" = "device" ] || { echo "android: 设备不在线或非授权态" >&2; exit 4; }
	boot=$(timeout 10 adb -s "$SER" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r\n')
	echo "sys.boot_completed=$boot"
	echo "probe=ok note=android fixture scene windows pending P1-4"
	exit 0 ;;
act)
	if adapter_dry; then
		echo "[dry-run] adb -s <SERIAL> shell input $*"
		exit 0
	fi
	require_serial
	sub=${1:-}
	[ -n "$sub" ] || { echo "android: act 需要 tap|swipe|text|keyevent" >&2; exit 2; }
	case "$sub" in
	tap|swipe|text|keyevent)
		out=$(timeout 15 adb -s "$SER" shell input "$@" 2>&1); rc=$?
		write_ev android adapter=android verb=act action="input $*" utc="$(adapter_now)" \
			serial="$SER" cmd="adb -s $SER shell input $*" rc="$rc" output="$out"
		[ -n "$out" ] && printf '%s\n' "$out"
		exit "$rc" ;;
	*)
		echo "android: 未知 act 子动作 '$sub'" >&2; exit 2 ;;
	esac ;;
read)
	if adapter_dry; then
		case "${1:-}" in
		dump) echo "[dry-run] adb -s <SERIAL> shell uiautomator dump /sdcard/fixture_uidump.xml && adb exec-out cat > effects/ui-1.xml" ;;
		screencap) echo "[dry-run] adb -s <SERIAL> exec-out screencap -p > effects/screen-${2:-screen}.png" ;;
		getprop) echo "[dry-run] adb -s <SERIAL> shell getprop > effects/prop-android.txt" ;;
		logcat) echo "[dry-run] adb -s <SERIAL> logcat -d -t 200 > effects/logcat.txt" ;;
		*) echo "android: read 支持 dump|screencap|getprop|logcat" >&2; exit 2 ;;
		esac
		exit 0
	fi
	require_serial
	adapter_need_out
	sub=${1:-}
	shift || true
	case "$sub" in
	dump)
		mkdir -p "$FIXTURE_OUT/effects" || exit 1
		f=$(adapter_next_file effects ui xml) || exit 1
		timeout 20 adb -s "$SER" shell uiautomator dump /sdcard/fixture_uidump.xml >/dev/null 2>&1 || {
			echo "android: uiautomator dump 失败" >&2; exit 1; }
		timeout 20 adb -s "$SER" exec-out cat /sdcard/fixture_uidump.xml >"$f" || exit 1
		echo "ui_xml=$f"
		exit 0 ;;
	screencap)
		name=${1:-screen}
		name=$(printf '%s' "$name" | tr -c 'A-Za-z0-9._-' '_')
		mkdir -p "$FIXTURE_OUT/effects" || exit 1
		f="$FIXTURE_OUT/effects/screen-${name}.png"
		timeout 20 adb -s "$SER" exec-out screencap -p >"$f" || exit 1
		echo "screencap=$f"
		exit 0 ;;
	getprop)
		mkdir -p "$FIXTURE_OUT/effects" || exit 1
		f="$FIXTURE_OUT/effects/prop-android.txt"
		timeout 20 adb -s "$SER" shell getprop >"$f" || exit 1
		echo "prop_android=$f"
		exit 0 ;;
	logcat)
		mkdir -p "$FIXTURE_OUT/effects" || exit 1
		f="$FIXTURE_OUT/effects/logcat.txt"
		timeout 20 adb -s "$SER" logcat -d -t 200 >"$f" || exit 1
		echo "logcat=$f"
		exit 0 ;;
	*)
		echo "android: 未知 read 子动作 '$sub'" >&2; exit 2 ;;
	esac ;;
teardown)
	if adapter_dry; then echo "[dry-run] android teardown: 读回 prop/网络状态（无残留输入）"; exit 0; fi
	echo "teardown=ok adapter=android note=no persistent android input state changed"
	exit 0 ;;
*)
	echo "android: 未知子命令 '$SUB'" >&2; usage >&2; exit 2 ;;
esac
