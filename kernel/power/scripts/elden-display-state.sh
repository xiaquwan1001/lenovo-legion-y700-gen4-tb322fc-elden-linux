#!/bin/sh
# elden-display-state.sh — 持久化「屏幕/背光/会话/电池」状态采样器（POSIX sh，草案原型）
#
# 为什么：journald 在 2026-12-27 被 37 次低电 boot-loop 的日志挤出保留窗口（旧 boot journal 被
# vacuum），导致「整夜亮屏」只能靠 suspend-resource.tsv 电流/温度反推，缺直接 DPMS 证据。
# 本采样器只写一条极小的 append-only TSV（默认每 30 s 一行，~170 B/行 ≈ 0.5 MB/天），
# 落 /var/lib/elden/display-state.tsv（ext4 持久根），按大小轮转保留 2 份，不受 journal 轮转影响。
#
# 用法（设备侧，POSIX sh）：
#   sh elden-display-state.sh tick      # 追一行（systemd timer 走这里）；无表先写表头
#   sh elden-display-state.sh probe     # 只向 stdout 打一行快照（不写盘）
#   sh elden-display-state.sh selftest  # host 离线自测：假 sysfs + 临时目录验证表头/追加/轮转
#
# 路径/参数均可用环境变量覆盖（默认面向本机 TB322FC/elden；禁止写死个人家目录）：
#   OUT=/var/lib/elden/display-state.tsv MAX_BYTES=8388608
#   DRM_DIR=/sys/class/drm BL_DIR=/sys/class/backlight FB_BLANK=/sys/class/graphics/fb0/blank
#   BAT=/sys/class/power_supply/qcom-battmgr-bat
set -u

OUT=${OUT:-/var/lib/elden/display-state.tsv}
MAX_BYTES=${MAX_BYTES:-8388608}
DRM_DIR=${DRM_DIR:-/sys/class/drm}
BL_DIR=${BL_DIR:-/sys/class/backlight}
FB_BLANK=${FB_BLANK:-/sys/class/graphics/fb0/blank}
BAT=${BAT:-/sys/class/power_supply/qcom-battmgr-bat}
SUSPEND_STATS_DIR=${SUSPEND_STATS_DIR:-/sys/power/suspend_stats}
BOOT_ID_FILE=${BOOT_ID_FILE:-/proc/sys/kernel/random/boot_id}
UPTIME_FILE=${UPTIME_FILE:-/proc/uptime}
CONN=${CONN:-DSI-1}

header_row() {
	printf 'ts\tiso\tuptime_s\tboot_id\tdrm_dpms\tbl_power\tbrightness\tactual_brightness\tfb_blank\tphoc\tphosh\tbat_capacity\tbat_status\tbat_uA\tbat_temp_mc\tsuspend_ok\tsuspend_fail\n'
}

rd() { [ -r "$1" ] && cat "$1" 2>/dev/null || printf 'na'; }
now_iso() { date '+%Y-%m-%dT%H:%M:%S%z' 2>/dev/null || date '+%Y-%m-%dT%H:%M:%S' 2>/dev/null || echo na; }
ps_count() { c=$(ps -eo comm 2>/dev/null | grep -cx "$1" 2>/dev/null); echo "${c:-0}"; }

drm_dir() {
	for d in "$DRM_DIR"/card*-"$CONN" "$DRM_DIR/card0-$CONN"; do
		[ -d "$d" ] && { printf '%s\n' "$d"; return 0; }
	done
	printf '\n'
}

bl_dir() {
	for d in "$BL_DIR"/*; do
		[ -d "$d" ] && { printf '%s\n' "$d"; return 0; }
	done
	printf '\n'
}

row() {
	D=$(drm_dir); B=$(bl_dir)
	DPMS=na; BLP=na; BRI=na; ABRI=na
	if [ -n "$D" ]; then DPMS=$(rd "$D/dpms"); fi
	if [ -n "$B" ]; then
		BLP=$(rd "$B/bl_power")
		BRI=$(rd "$B/brightness")
		ABRI=$(rd "$B/actual_brightness")
	fi
	UP_RAW=$(rd "$UPTIME_FILE")
	UP=${UP_RAW%% *}
	[ -n "$UP" ] || UP=na
	TS=$(date +%s 2>/dev/null || echo 0)
	ISO=$(now_iso)
	BID=$(rd "$BOOT_ID_FILE")
	FBB=$(rd "$FB_BLANK")
	PHOC=$(ps_count phoc)
	PHOSH=$(ps_count phosh)
	CAP=$(rd "$BAT/capacity")
	BST=$(rd "$BAT/status")
	BUA=$(rd "$BAT/current_now")
	BTM=$(rd "$BAT/temp")
	SS=$(rd "$SUSPEND_STATS_DIR/success")
	SF=$(rd "$SUSPEND_STATS_DIR/fail")
	# 字段内不留 TAB/换行（sysfs 值本身干净；防御性替换）
	printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
		"$TS" "$ISO" "$UP" "$BID" "$DPMS" "$BLP" "$BRI" "$ABRI" "$FBB" \
		"$PHOC" "$PHOSH" "$CAP" "$BST" "$BUA" "$BTM" "$SS" "$SF" \
		| tr -d '\r'
}

rotate_if_needed() {
	[ -f "$OUT" ] || return 0
	sz=$(wc -c <"$OUT" 2>/dev/null || echo 0)
	[ "${sz:-0}" -gt "$MAX_BYTES" ] 2>/dev/null || return 0
	rm -f "${OUT}.1" 2>/dev/null || true
	mv "$OUT" "${OUT}.1" 2>/dev/null || true
}

tick() {
	dir=$(dirname -- "$OUT")
	mkdir -p "$dir" 2>/dev/null || true
	rotate_if_needed
	if [ ! -s "$OUT" ]; then
		header_row >>"$OUT" 2>/dev/null || return 1
	fi
	row >>"$OUT" 2>/dev/null || return 1
	# 不每 tick 全局 sync：ext4 默认 commit=5s 内落盘；干净关机也会 sync。
	# 如需更强持久化可置 SYNC=1（仅在状态变化/强制场景再开，避免 30s 全局 sync）。
	[ "${SYNC:-0}" = "1" ] && sync 2>/dev/null || true
	return 0
}

selftest() {
	fail=0
	T=$(mktemp -d "${TMPDIR:-/tmp}/displaylog-selftest.XXXXXX") || exit 1
	mkdir -p "$T/drm/card0-DSI-1" "$T/bl/aw99706-backlight" "$T/bat" "$T/power"
	printf 'On\n' >"$T/drm/card0-DSI-1/dpms"
	printf '0\n' >"$T/bl/aw99706-backlight/bl_power"
	printf '1024\n' >"$T/bl/aw99706-backlight/brightness"
	printf '1024\n' >"$T/bl/aw99706-backlight/actual_brightness"
	printf '0\n' >"$T/fb_blank"
	printf '42\n' >"$T/bat/capacity"
	printf 'Discharging\n' >"$T/bat/status"
	printf '%s\n' '-750000' >"$T/bat/current_now"
	printf '313\n' >"$T/bat/temp"
	printf '0\n' >"$T/power/success"
	printf '0\n' >"$T/power/fail"
	printf '12345678-1234-1234-1234-123456789abc\n' >"$T/boot_id"
	printf '12345.67 0.00\n' >"$T/uptime"
	export OUT="$T/display-state.tsv" MAX_BYTES=400 DRM_DIR="$T/drm" BL_DIR="$T/bl" \
		FB_BLANK="$T/fb_blank" BAT="$T/bat" BOOT_ID_FILE="$T/boot_id" UPTIME_FILE="$T/uptime" \
		SUSPEND_STATS_DIR="$T/power"

	probe_out=$(row)
	case "$probe_out" in
		*"	On	0	1024	1024	0	"*) : ;;
		*) echo "FAIL probe: $probe_out"; fail=1 ;;
	esac
	tick || { echo "FAIL tick"; fail=1; }
	head -1 "$OUT" | grep -q '^ts	iso	uptime_s	boot_id	drm_dpms	' || { echo "FAIL header"; fail=1; }
	[ "$(grep -c '	On	' "$OUT")" -ge 1 ] || { echo "FAIL row append"; fail=1; }
	[ -z "$(awk -F'\t' 'NF!=17' "$OUT")" ] || { echo "FAIL column count"; fail=1; }
	# 轮转：反复写直到 > MAX_BYTES
	i=0
	while [ "$i" -lt 30 ]; do tick; i=$((i + 1)); done
	[ -f "${OUT}.1" ] || { echo "FAIL rotate .1"; fail=1; }
	[ "$(wc -c <"$OUT")" -le 600 ] || { echo "FAIL rotate new size"; fail=1; }
	rm -rf "$T"
	[ "$fail" = 0 ] && echo "SELFTEST PASS" || { echo "SELFTEST FAIL"; return 1; }
	return 0
}

case "${1:-tick}" in
tick) tick ;;
probe) row ;;
selftest) selftest ;;
*) echo "usage: $0 tick|probe|selftest" >&2; exit 2 ;;
esac
