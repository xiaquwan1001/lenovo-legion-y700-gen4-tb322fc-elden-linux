#!/bin/bash
# Real-device retest for v2 (struct range) pstore ramoops/initrd guard.
# Run under device/scripts/device-lock.sh. Boots test image with `fastboot boot` (zero writes),
# snapshots the live kernel, then reboots back to the active slot (Android _a as of this run).
set -u
ROOT=$(cd "$(dirname "$0")/../../../.." && pwd)
OUT=$(cd "$(dirname "$0")" && pwd)
cd "$ROOT"
. device/scripts/lib-ssh.sh
. device/scripts/lib-fastboot.sh
. device/scripts/lib-wait.sh
export SER=HA2EXB0E TAB=root@192.168.7.1 FBTO=60
IMG=$ROOT/device/out/boot-elden-pstore-guard-v2-20261226.img
LOG=$OUT/device-run-$(date -u +%Y%m%dT%H%M%SZ).log
exec > >(tee "$LOG") 2>&1
say() { echo; echo "=== $* ==="; }

say "pre-state (Android on active slot)"
adb -s "$SER" shell 'echo SLOT=$(getprop ro.boot.slot_suffix); echo UNAME=$(uname -r); echo BOOT_ID=$(cat /proc/sys/kernel/random/boot_id)' 2>&1 | tee "$OUT/pre-android.txt"

say "adb reboot bootloader"
timeout 20 adb -s "$SER" reboot bootloader || true
sleep 2
if ! wait_fastboot 120 "$SER"; then echo "FAIL: fastboot not up"; exit 1; fi
fbx getvar current-slot; echo "current-slot out: $_FB_OUT"

say "fastboot boot $(basename "$IMG")"
sha256sum "$IMG"
fbx boot "$IMG"; rc=$?
echo "fastboot boot rc=$rc out=$_FB_OUT"
[ "$rc" = 0 ] || { echo "FAIL: fastboot boot rc=$rc"; exit 1; }

say "wait ssh"
if ! wait_ssh 300; then echo "FAIL: ssh timeout"; exit 1; fi
sleep 5

say "remote snapshot"
S --stdin 60 <<'EOF' > "$OUT/arm-pstore-guard-v2.remote.txt" 2>&1
echo "UTC=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
echo "UNAME=$(uname -r)"
echo "UNAME_A=$(uname -a)"
echo "VERSION=$(cat /proc/version)"
echo "BOOT_ID=$(cat /proc/sys/kernel/random/boot_id)"
echo "UPTIME=$(cut -d. -f1 /proc/uptime)"
echo "CMDLINE=$(cat /proc/cmdline)"
echo "-- chosen initrd --"
if [ -f /proc/device-tree/chosen/linux,initrd-start ]; then
	echo "INITRD_START_HEX=$(od -An -tx1 /proc/device-tree/chosen/linux,initrd-start | tr -d ' \n')"
	echo "INITRD_END_HEX=$(od -An -tx1 /proc/device-tree/chosen/linux,initrd-end | tr -d ' \n')"
fi
echo "-- ramoops dt node --"
ls -d /proc/device-tree/reserved-memory/ramoops* 2>&1
for n in /proc/device-tree/reserved-memory/ramoops*; do
	[ -e "$n" ] || continue
	echo "NODE=$n"
	for f in status reg record-size console-size pmsg-size; do
		[ -f "$n/$f" ] && echo "$f=$(od -An -tx1 "$n/$f" | tr -d ' \n')"
	done
done
echo "-- pstore params --"
for f in /sys/module/ramoops/parameters/*; do
	[ -e "$f" ] && echo "$(basename $f)=$(cat "$f" 2>&1)"
done
echo "-- fs pstore --"
ls -la /sys/fs/pstore 2>&1
echo "-- journal ramoops/initrd/initramfs --"
journalctl -k -b --no-pager 2>/dev/null | grep -iE 'ramoops|initrd|initramfs|ignoring .*zone|every zone overlaps' | head -80
echo "-- dmesg ramoops/initrd/initramfs --"
dmesg 2>/dev/null | grep -iE 'ramoops|initrd|initramfs|ignoring .*zone|every zone overlaps' | head -80
echo "-- systemd --"
systemctl is-system-running 2>&1
echo "-- failed units --"
systemctl --failed --no-legend 2>&1 | head
EOF
cat "$OUT/arm-pstore-guard-v2.remote.txt"
echo "--- summary ---"
grep -E '^(UNAME=|BOOT_ID=|INITRD_|NODE=|dmesg=|console=|pmsg=|record=|ftrace=)' "$OUT/arm-pstore-guard-v2.remote.txt" | head -30
grep -iE 'ignoring .*zone|every zone overlaps|ramoops disabled|Run /init|Unpacking initramfs|Freeing initrd' "$OUT/arm-pstore-guard-v2.remote.txt" | head -30

say "reboot back to active slot"
S 'sync; systemctl reboot' 8 || true
sleep 5
if ! wait_adb "$SER" 300; then echo "FAIL: adb did not return"; exit 1; fi
sleep 3
say "post-state (should be Android active slot as pre)"
adb -s "$SER" shell 'echo SLOT=$(getprop ro.boot.slot_suffix); echo UNAME=$(uname -r); echo BOOT_ID=$(cat /proc/sys/kernel/random/boot_id)' 2>&1 | tee "$OUT/post-android.txt"
echo "ALL DONE rc=0"
