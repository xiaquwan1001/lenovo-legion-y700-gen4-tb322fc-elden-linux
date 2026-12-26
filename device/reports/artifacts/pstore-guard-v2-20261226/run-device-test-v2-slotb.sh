#!/bin/bash
set -u
ROOT=$(cd "$(dirname "$0")/../../../.." && pwd)
OUT=$(cd "$(dirname "$0")" && pwd)
cd "$ROOT"
. device/scripts/lib-ssh.sh
. device/scripts/lib-fastboot.sh
. device/scripts/lib-wait.sh
export SER=HA2EXB0E TAB=root@192.168.7.1 FBTO=60
IMG=$ROOT/device/out/boot-elden-pstore-guard-v2-20261226.img
LOG=$OUT/device-run-slotb-$(date -u +%Y%m%dT%H%M%SZ).log
exec > >(tee "$LOG") 2>&1
say(){ echo; echo "=== $* ==="; }
usb_sig(){ lsusb 2>/dev/null | grep -iE "Lenovo|18d1|17ef|05c6" | sed 's/^.*ID /ID /' | tr '\n' ';'; }
say "pre-fastboot"; fbx getvar current-slot; echo "slot=$_FB_OUT"; sha256sum "$IMG"
say "fastboot boot v2"
fbx boot "$IMG"; rc=$?; echo "rc=$rc out=$_FB_OUT"
[ "$rc" = 0 ] || { echo "FAIL fastboot boot"; exit 1; }
t=0; seen=""
while [ $t -lt 260 ]; do
  sig=$(usb_sig)
  net=$(ip -br a | awk '$1 ~ /^enx/ {print $1"="$3}' | tr '\n' ' ')
  sshok=0; S_alive && sshok=1
  cur="usb=[$sig] net=[$net] ssh=$sshok"
  if [ "$cur" != "$seen" ]; then echo "[+${t}s] $cur"; seen=$cur; fi
  if [ $sshok -eq 1 ]; then echo "SSH UP at ${t}s"; break; fi
  sleep 2; t=$((t+2))
done
if ! S_alive; then echo "FAIL: SSH not up in 260s"; exit 1; fi
sleep 3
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
say "summary"
grep -E '^(UNAME=|BOOT_ID=|INITRD_|NODE=|dmesg=|console=|pmsg=|record=|ftrace=)' "$OUT/arm-pstore-guard-v2.remote.txt" | head -30
grep -iE 'ignoring .*zone|every zone overlaps|ramoops disabled|Run /init|Unpacking initramfs|Freeing initrd' "$OUT/arm-pstore-guard-v2.remote.txt" | head -30
echo "SNAPSHOT DONE"
