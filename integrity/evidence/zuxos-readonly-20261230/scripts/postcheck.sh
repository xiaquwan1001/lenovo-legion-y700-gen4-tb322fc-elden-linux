#!/bin/bash
# postcheck.sh — Linux slot (_b) post-switch-back read-only state capture.
set -uo pipefail
SELF_DIR=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$SELF_DIR/../../../.." && pwd)
CTL="$ROOT/device/scripts/device-ctl"
TAB=${TAB:-root@192.168.7.1}
echo "=== postcheck start $(date -u +%FT%TZ) ==="
echo "host_boot_id=$(cat /proc/sys/kernel/random/boot_id 2>&1)"
echo "--- device-ctl who ---"
timeout 30 "$CTL" who 2>&1; echo "who_rc=$?"
echo "--- Linux ssh read-only ---"
timeout 15 ssh -o StrictHostKeyChecking=no -o ConnectTimeout=5 "$TAB" '
	echo "boot_id=$(cat /proc/sys/kernel/random/boot_id)"
	echo "uname=$(uname -a)"
	echo "uptime=$(uptime)"
	echo "slot_cmdline=$(tr " " "\n" < /proc/cmdline | grep -E "androidboot.slot_suffix|androidboot.serialno" | tr "\n" " ")"
	echo "qbootctl_current=$(qbootctl -c 2>&1)"
	echo "qbootctl_next_b=$(qbootctl -n b 2>&1 | tr "\n" "|")"
	echo "qbootctl_next_a=$(qbootctl -n a 2>&1 | tr "\n" "|")"
	echo "--- slot-attr.py show (known missing partlun.py -> expect traceback) ---"
	python3 /usr/local/sbin/slot-attr.py show 2>&1 | tail -3
' 2>&1; echo "ssh_rc=$?"
echo "--- adb devices (label only) ---"
timeout 10 adb devices -l 2>&1
echo "--- screen readback (read-only) ---"
timeout 20 ssh -o StrictHostKeyChecking=no -o ConnectTimeout=5 "$TAB" '
	for f in /sys/class/drm/card*-DSI-*/dpms /sys/class/backlight/*/bl_power /sys/class/graphics/fb0/blank; do
		[ -e "$f" ] && echo "$f=$(cat "$f" 2>&1)"
	done
' 2>&1 || true
echo "=== postcheck end $(date -u +%FT%TZ) ==="
