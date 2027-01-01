#!/bin/sh
# C3 single-variable apply (POSIX sh, run as root on tablet host, via device-ctl ssh)
# Adds one android_file_overrides entry to /etc/droidloom/cell.json so
# /product/etc/build.prop is replaced by /root/limbus-c3-20261228/product-build.prop
# (brand token droidloom_elden -> TB322FC). Backs up cell.json, restarts cell,
# waits for new cell init + adb sys.boot_completed=1, writes readback; auto-rolls
# back cell.json + restarts if not ready.
set -u

CELL_JSON=/etc/droidloom/cell.json
DIR=/root/limbus-c3-20261228
SRC=$DIR/product-build.prop
TGT=/product/etc/build.prop
BAK=$DIR/cell.json.bak
SHA_BEFORE=$DIR/celljson.before.sha256
RB=$DIR/readback-apply.txt
CELL_ADB_SERIAL=10.177.0.2:5555
USER_UNIT=droidloom.service

log() { printf '[c3-apply] %s\n' "$*"; }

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

readback() { # $1 = tag
	A="adb -s $CELL_ADB_SERIAL"
	cp_pid=$(cell_init_pid || true)
	{
		echo "=== readback $1 $(date -u +%FT%TZ) ==="
		echo "cell_init_pid=$cp_pid"
		timeout 20 droidloomctl status 2>&1 | tail -2
		for k in ro.product.name ro.product.product.name ro.product.system.name ro.product.vendor.name ro.build.flavor ro.build.display.id ro.build.description ro.build.fingerprint ro.product.build.fingerprint ro.product.device ro.build.product; do
			printf '%s=%s\n' "$k" "$($A shell getprop $k 2>/dev/null | tr -d '\r')"
		done
		echo "--- cell /product/etc/build.prop lines ---"
		$A shell "grep -n -E 'TB322FC|droidloom_elden|ro.product.name|ro.build.flavor' /product/etc/build.prop" 2>&1 | tr -d '\r'
		echo "--- runtime android-product.prop lines ---"
		grep -n -E 'TB322FC|droidloom_elden|ro.product.name|ro.build.flavor' /run/droidloom/cells/u1001/android-product.prop 2>&1
		echo "--- mounts lines ---"
		$A shell "wc -l /proc/self/mounts" 2>&1 | tr -d '\r'
		echo "--- seccomp/selinux ---"
		$A shell "cat /proc/self/status | grep -E 'Seccomp|TracerPid'" 2>&1 | tr -d '\r'
		echo "selinux=$( $A shell getenforce 2>&1 | tr -d '\r')"
		echo "--- cell.json overrides entries for product build.prop ---"
		python3 - "$CELL_JSON" "$TGT" <<'PY'
import json,sys
d=json.load(open(sys.argv[1]))
for e in d.get('android_file_overrides',[]):
    if e.get('target')==sys.argv[2]:
        print(e.get('source'),'->',e.get('target'))
PY
	} | tee -a "$RB"
}

restart_cell() {
	log "restart cell ($USER_UNIT)"
	uid=$(id -u xuqianhui1001)
	timeout -k 10 240 runuser -u xuqianhui1001 -- env XDG_RUNTIME_DIR=/run/user/$uid DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$uid/bus WAYLAND_DISPLAY=wayland-0 systemctl --user restart "$USER_UNIT" || log "WARN: systemctl restart rc=$?"
}

main() {
	if [ ! -f "$SRC" ]; then log "FATAL: missing $SRC"; exit 1; fi
	if [ ! -f "$CELL_JSON" ]; then log "FATAL: missing $CELL_JSON"; exit 1; fi
	if [ -f "$BAK" ]; then log "FATAL: backup $BAK already exists (refuse overwrite)"; exit 1; fi
	cp -a "$CELL_JSON" "$BAK" || { log "FATAL: backup failed"; exit 1; }
	sha256sum "$CELL_JSON" | awk '{print $1}' > "$SHA_BEFORE"
	log "backup=$BAK sha=$(cat "$SHA_BEFORE")"

	oldpid=$(cell_init_pid || true)
	log "old cell_init_pid=${oldpid:-none}"

	python3 - "$CELL_JSON" "$SRC" "$TGT" <<'PY' || { log "FATAL: cell.json edit failed"; exit 1; }
import json, os, sys, tempfile
path, src, tgt = sys.argv[1:]
with open(path, 'r', encoding='utf-8') as f:
    doc = json.load(f)
entries = doc.setdefault('android_file_overrides', [])
if any(e.get('target') == tgt for e in entries):
    sys.exit('target already present')
entries.append({'source': src, 'target': tgt})
d = os.path.dirname(os.path.abspath(path)) or '.'
fd, tmp = tempfile.mkstemp(dir=d, prefix='.cell-json-')
with os.fdopen(fd, 'w', encoding='utf-8') as f:
    json.dump(doc, f, indent=2, ensure_ascii=False)
    f.write('\n')
os.replace(tmp, path)
print('INSERTED', src, '->', tgt, 'count', len(entries))
PY

	restart_cell
	if newpid=$(wait_ready "${oldpid:-}"); then
		log "READY new cell_init_pid=$newpid"
		readback after-apply
		log "APPLY_OK"
		exit 0
	fi

	log "NOT READY in 300s -> rolling back cell.json and restarting"
	cp -a "$BAK" "$CELL_JSON"
	curpid=$(cell_init_pid || true)
	restart_cell
	if rbpid=$(wait_ready "${curpid:-}"); then
		log "ROLLBACK_READY cell_init_pid=$rbpid"
		readback after-auto-rollback
		log "AUTO_ROLLBACK_OK"
	else
		log "FATAL: auto-rollback restart also not ready (manual intervention needed)"
	fi
	exit 2
}

main
