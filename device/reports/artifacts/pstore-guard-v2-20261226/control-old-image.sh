#!/bin/bash
set -u
ROOT=$(cd "$(dirname "$0")/../../../.." && pwd)
OUT=$(cd "$(dirname "$0")" && pwd)
cd "$ROOT"
. device/scripts/lib-ssh.sh
. device/scripts/lib-fastboot.sh
. device/scripts/lib-wait.sh
export SER=HA2EXB0E TAB=root@192.168.7.1 FBTO=60
IMG=$ROOT/device/out/boot-elden-pstore-guard-20261224.img
LOG=$OUT/control-old-$(date -u +%Y%m%dT%H%M%SZ).log
exec > >(tee "$LOG") 2>&1
say(){ echo; echo "=== $* ==="; }
usb_sig(){ lsusb 2>/dev/null | grep -iE "Lenovo|18d1|17ef" | sed 's/^.*ID /ID /' | tr '\n' ';'; }
say "pre"; adb -s "$SER" shell 'getprop ro.boot.slot_suffix; uname -r' 2>&1
say "adb reboot bootloader"; timeout 20 adb -s "$SER" reboot bootloader || true; sleep 2
wait_fastboot 120 "$SER" || { echo FAIL fastboot; exit 1; }
say "fastboot boot OLD $(basename "$IMG")"; sha256sum "$IMG"; fbx boot "$IMG"; echo "rc=$? out=$_FB_OUT"
t=0; seen=""
while [ $t -lt 160 ]; do
  sig=$(usb_sig)
  net=$(ip -br a | awk '$1 ~ /^enx/ {print $1"="$3}' | tr '\n' ' ')
  sshok=0; S_alive && sshok=1
  cur="usb=[$sig] net=[$net] ssh=$sshok"
  if [ "$cur" != "$seen" ]; then echo "[+${t}s] $cur"; seen=$cur; fi
  if [ $sshok -eq 1 ]; then echo "SSH UP at ${t}s"; break; fi
  sleep 2; t=$((t+2))
done
if S_alive; then
  say "snapshot"
  S --stdin 40 <<'EOF' > "$OUT/control-old.remote.txt" 2>&1
echo "UNAME=$(uname -r)"; echo "BOOT_ID=$(cat /proc/sys/kernel/random/boot_id)"
echo "-- ramoops --"; journalctl -k -b --no-pager 2>/dev/null | grep -iE 'ramoops|initrd|ignoring .*zone|every zone overlaps' | head -40
echo "-- pstore --"; ls -la /sys/fs/pstore
EOF
  cat "$OUT/control-old.remote.txt"
fi
say "recover: reboot (fastboot if needed)"
if fastboot devices 2>/dev/null | grep -q "$SER"; then
  timeout -k 2 30 ~/.local/opt/platform-tools/fastboot -s "$SER" reboot >/dev/null 2>&1 || true
fi
sleep 5
wait_adb "$SER" 180 || echo "warn: adb not back"
adb -s "$SER" shell 'echo POST_SLOT=$(getprop ro.boot.slot_suffix); echo POST_UNAME=$(uname -r)' 2>&1
