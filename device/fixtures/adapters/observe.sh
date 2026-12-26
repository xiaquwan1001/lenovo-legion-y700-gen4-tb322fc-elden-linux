#!/bin/bash
# observe.sh — 观察面适配器（帧/日志窗/a11y/读回/截屏/录音的薄封装；不重写既有工具）
#
# 用法：
#   observe.sh [--dry-run] probe
#   observe.sh [--dry-run] frame NAME            # device-ctl grab -> effects/<phase>-<NAME>.png
#   observe.sh [--dry-run] log-window SECS       # 上传 device/log-window.sh 后只读抓取 -> effects/log-window.txt
#   observe.sh [--dry-run] a11y-dump [ARGS...]   # AT-SPI（强制 phosh/ux/scripts 路径）-> effects/<phase>-a11y-dump.txt
#   observe.sh [--dry-run] readback [NAME]       # 上传 device/readback-restore.sh 只读快照
#   observe.sh [--dry-run] screencap [NAME]      # 转 android.sh read screencap
#   observe.sh [--dry-run] record WAV            # 转 audio.sh read record
#   observe.sh [--dry-run] teardown
#
# 环境：FIXTURE_OUT / FIXTURE_PHASE(baseline|capture|restore) / FIXTURE_OUT_SUBDIR
#       DEVICE_CTL / FIXTURE_DEVICE_CTL，ATSPI_PROBE/A11Y_CLICK 强制指向 phosh/ux/scripts（P0-2）。
# 退出码：0 成功；1 执行失败；2 用法；4 BLOCKED（设备不可达/依赖缺失）。
set -u
. "$(dirname "$0")/_common.sh"

usage() {
	adapter_usage "$0" 2 20
}

if [ "${1:-}" = "--dry-run" ]; then FIXTURE_DRY=1; shift; fi
SUB=${1:-}
[ -n "$SUB" ] || { usage >&2; exit 2; }
shift || true

case "$SUB" in
-h|--help|help) usage; exit 0 ;;
esac

TMP_SCRIPT_LOG=/tmp/fixture-log-window.sh
TMP_SCRIPT_READBACK=/tmp/fixture-readback-restore.sh

case "$SUB" in
probe)
	if adapter_dry; then
		echo "[dry-run] observe probe: test -x $DEVICE_CTL; test -f $ATSPI_PROBE; test -f $A11Y_CLICK; $DEVICE_CTL who"
		exit 0
	fi
	for f in "$DEVICE_CTL" "$ATSPI_PROBE" "$A11Y_CLICK" "$FIXTURE_ROOT/device/log-window.sh" "$FIXTURE_ROOT/device/readback-restore.sh"; do
		[ -e "$f" ] || { echo "observe: 缺 $f" >&2; exit 4; }
	done
	[ -x "$DEVICE_CTL" ] || { echo "observe: device-ctl 不可执行：$DEVICE_CTL" >&2; exit 4; }
	who_rc=0
	who_out=$("$DEVICE_CTL" who 2>&1) || who_rc=$?
	printf 'atspi_probe=%s\na11y_click=%s\ndevice_ctl=%s\nwho_rc=%d\n' \
		"$ATSPI_PROBE" "$A11Y_CLICK" "$DEVICE_CTL" "$who_rc"
	[ "$who_rc" = 0 ] || { echo "observe: 设备不可达（device-ctl who rc=$who_rc）" >&2; exit 4; }
	echo "probe=ok"
	exit 0 ;;
frame)
	name=${1:-frame}
	phase=${FIXTURE_PHASE:-capture}
	phase=$(printf '%s' "$phase" | tr -c 'A-Za-z0-9._-' '_')
	name=$(printf '%s' "$name" | tr -c 'A-Za-z0-9._-' '_')
	adapter_need_out
	dest="$FIXTURE_OUT/effects/${phase}-${name}.png"
	if adapter_dry; then
		echo "[dry-run] mkdir -p $(dirname "$dest"); $DEVICE_CTL grab $dest"
		exit 0
	fi
	mkdir -p "$FIXTURE_OUT/effects" || exit 1
	"$DEVICE_CTL" grab "$dest"
	rc=$?
	[ "$rc" = 0 ] || exit "$rc"
	echo "frame=$dest"
	exit 0 ;;
log-window)
	secs=${1:-30}
	adapter_need_out
	dest="$FIXTURE_OUT/effects/log-window.txt"
	if adapter_dry; then
		echo "[dry-run] $DEVICE_CTL put $FIXTURE_ROOT/device/log-window.sh $TMP_SCRIPT_LOG --mode 755"
		echo "[dry-run] $DEVICE_CTL ssh 'sh $TMP_SCRIPT_LOG $secs' > $dest"
		exit 0
	fi
	mkdir -p "$FIXTURE_OUT/effects" || exit 1
	"$DEVICE_CTL" put "$FIXTURE_ROOT/device/log-window.sh" "$TMP_SCRIPT_LOG" --mode 755 || exit 1
	"$DEVICE_CTL" ssh "sh $TMP_SCRIPT_LOG $secs" >"$dest" 2>"$FIXTURE_OUT/logs/log-window.stderr"
	rc=$?
	[ "$rc" = 0 ] || { echo "observe: log-window rc=$rc" >&2; exit "$rc"; }
	echo "log_window=$dest"
	exit 0 ;;
a11y-dump)
	adapter_need_out
	phase=${FIXTURE_PHASE:-capture}
	phase=$(printf '%s' "$phase" | tr -c 'A-Za-z0-9._-' '_')
	dest="$FIXTURE_OUT/effects/${phase}-a11y-dump.txt"
	if adapter_dry; then
		echo "[dry-run] ATSPI_PROBE=$ATSPI_PROBE OUT_ROOT=$FIXTURE_OUT/logs/atspi-probe $ATSPI_PROBE $* > $dest"
		exit 0
	fi
	mkdir -p "$FIXTURE_OUT/effects" "$FIXTURE_OUT/logs" || exit 1
	OUT_ROOT="$FIXTURE_OUT/logs/atspi-probe" ATSPI_PROBE="$ATSPI_PROBE" A11Y_CLICK="$A11Y_CLICK" \
		"$ATSPI_PROBE" "$@" >"$dest" 2>"$FIXTURE_OUT/logs/a11y.stderr"
	rc=$?
	[ "$rc" = 0 ] || { echo "observe: a11y-dump rc=$rc（atspi-probe 退出码原样透传）" >&2; exit "$rc"; }
	echo "a11y_dump=$dest"
	exit 0 ;;
readback)
	name=${1:-readback}
	phase=${FIXTURE_PHASE:-capture}
	name=$(printf '%s' "$name" | tr -c 'A-Za-z0-9._-' '_')
	adapter_need_out
	case "$phase" in
		baseline) dest="$FIXTURE_OUT/restore/baseline-${name}.txt" ;;
		restore)  dest="$FIXTURE_OUT/restore/restore-${name}.txt" ;;
		*)        dest="$FIXTURE_OUT/effects/readback-${name}.txt" ;;
	esac
	if adapter_dry; then
		echo "[dry-run] $DEVICE_CTL put $FIXTURE_ROOT/device/readback-restore.sh $TMP_SCRIPT_READBACK --mode 755"
		echo "[dry-run] $DEVICE_CTL ssh 'sh $TMP_SCRIPT_READBACK' > $dest"
		exit 0
	fi
	mkdir -p "$(dirname "$dest")" || exit 1
	"$DEVICE_CTL" put "$FIXTURE_ROOT/device/readback-restore.sh" "$TMP_SCRIPT_READBACK" --mode 755 || exit 1
	"$DEVICE_CTL" ssh "sh $TMP_SCRIPT_READBACK" >"$dest" 2>"$FIXTURE_OUT/logs/readback.stderr"
	rc=$?
	[ "$rc" = 0 ] || { echo "observe: readback rc=$rc" >&2; exit "$rc"; }
	echo "readback=$dest"
	exit 0 ;;
screencap)
	name=${1:-screen}
	if adapter_dry; then
		echo "[dry-run] $(dirname "$0")/android.sh read screencap $name"
		exit 0
	fi
	exec "$(dirname "$0")/android.sh" read screencap "$name" ;;
record)
	wav=${1:-audio.raw}
	if adapter_dry; then
		echo "[dry-run] $(dirname "$0")/audio.sh read record $wav"
		exit 0
	fi
	exec "$(dirname "$0")/audio.sh" read record "$wav" ;;
teardown)
	echo "teardown=ok adapter=observe"
	exit 0 ;;
*)
	echo "observe: 未知子命令 '$SUB'" >&2; usage >&2; exit 2 ;;
esac
