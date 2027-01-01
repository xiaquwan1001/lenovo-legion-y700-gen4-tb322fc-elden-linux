#!/bin/sh
# C3 single-variable rollback (POSIX sh, root on tablet host via device-ctl ssh)
# Restores /etc/droidloom/cell.json from backup, restarts cell, waits ready,
# verifies cell.json sha + baseline props readback.
set -u

CELL_JSON=/etc/droidloom/cell.json
DIR=/root/limbus-c3-20261228
BAK=$DIR/cell.json.bak
SHA_BEFORE=$DIR/celljson.before.sha256
RB=$DIR/readback-rollback.txt
CELL_ADB_SERIAL=10.177.0.2:5555
USER_UNIT=droidloom.service

log() { printf '[c3-rollback] %s\n' "$*"; }

cell_init_pid() {
	for p in $(ps -eo pid=,comm= 2>/dev/null | awk '$2=="init" && $1 != 1 {print $1}' | sort -rn); do
		[ -d "/proc/$p/root/system/lib64" ] && { printf '%s' "$p"; return 0; }
	done
	return 1
}

adb_ready() {
	v=$(timeout -k 5 20 adb -s "$CELL_ADB_SERIAL" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')
	[ "$v" = 1 ]
}

wait_ready() { # $1 = old cell init pid
	old=$1; waited=0
	while [ "$waited" -lt 300 ]; do
		p=$(cell_init_pid || true)
		if [ -n "$p" ] && [ "$p" != "$old" ] && adb_ready; then
			sleep 3
			printf '%s' "$p"; return 0
		fi
		sleep 3; waited=$((waited+3))
	done
	return 1
}

restart_cell() {
	log "restart cell ($USER_UNIT)"
	uid=$(id -u xuqianhui1001)
	timeout -k 10 240 runuser -u xuqianhui1001 -- env XDG_RUNTIME_DIR=/run/user/$uid DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$uid/bus WAYLAND_DISPLAY=wayland-0 systemctl --user restart "$USER_UNIT" || log "WARN: systemctl restart rc=$?"
}

main() {
	[ -f "$BAK" ] || { log "FATAL: missing backup $BAK"; exit 1; }
	[ -f "$SHA_BEFORE" ] || { log "FATAL: missing $SHA_BEFORE"; exit 1; }
	oldpid=$(cell_init_pid || true)
	log "old cell_init_pid=${oldpid:-none}"

	cp -a "$BAK" "$CELL_JSON" || { log "FATAL: restore failed"; exit 1; }
	restart_cell
	if newpid=$(wait_ready "${oldpid:-}"); then
		log "READY new cell_init_pid=$newpid"
	else
		log "FATAL: cell not ready after rollback restart"
		exit 2
	fi

	A="adb -s $CELL_ADB_SERIAL"
	cur_sha=$(sha256sum "$CELL_JSON" | awk '{print $1}')
	before_sha=$(cat "$SHA_BEFORE")
	{
		echo "=== readback rollback $(date -u +%FT%TZ) ==="
		echo "cell.json sha now=$cur_sha before=$before_sha match=$([ "$cur_sha" = "$before_sha" ] && echo yes || echo no)"
			timeout 20 droidloomctl status 2>&1 | tail -2
		for k in ro.product.name ro.product.product.name ro.build.flavor ro.build.display.id ro.build.fingerprint ro.product.device ro.build.product; do
			printf '%s=%s\n' "$k" "$($A shell getprop $k 2>/dev/null | tr -d '\r')"
		done
		echo "--- cell /product/etc/build.prop lines ---"
		$A shell "grep -n -E 'TB322FC|droidloom_elden|ro.product.name|ro.build.flavor' /product/etc/build.prop" 2>&1 | tr -d '\r'
		echo "--- mount entries for /product/etc/build.prop ---"
		grep -E ' /product/etc/build.prop ' /proc/$(cell_init_pid)/mountinfo 2>&1 | head -5
	} | tee "$RB"

	name=$($A shell getprop ro.product.name 2>/dev/null | tr -d '\r')
	flavor=$($A shell getprop ro.build.flavor 2>/dev/null | tr -d '\r')
	fp=$($A shell getprop ro.build.fingerprint 2>/dev/null | tr -d '\r')
	if [ "$cur_sha" = "$before_sha" ] && [ "$name" = "droidloom_elden" ] && [ "$flavor" = "droidloom_elden-user" ] && [ "$fp" = "Lenovo/droidloom_elden/elden:17/CP2A.260605.016/15885347:user/release-keys" ]; then
		log "ROLLBACK_OK"
		exit 0
	fi
	log "ROLLBACK_MISMATCH name=$name flavor=$flavor fp=$fp"
	exit 3
}

main
