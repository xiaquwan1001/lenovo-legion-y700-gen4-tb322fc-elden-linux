#!/bin/bash
set -u
ROOT=$(cd "$(dirname "$0")/../../../.." && pwd)
OUT=$(cd "$(dirname "$0")" && pwd)
cd "$ROOT"
. device/scripts/lib-ssh.sh
. device/scripts/lib-wait.sh
export TAB=root@192.168.7.1
LOG=$OUT/return-production-$(date -u +%Y%m%dT%H%M%SZ).log
exec > >(tee "$LOG") 2>&1
S 'sync; systemctl reboot' 8 || true
sleep 5
wait_ssh 240 || { echo "FAIL: ssh not back"; exit 1; }
sleep 3
S --stdin 40 > "$OUT/post-production.remote.txt" 2>&1 <<'EOF'
echo "UTC=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
echo "UNAME=$(uname -r)"
echo "UNAME_A=$(uname -a)"
echo "BOOT_ID=$(cat /proc/sys/kernel/random/boot_id)"
echo "UPTIME=$(cut -d. -f1 /proc/uptime)"
echo "-- qbootctl --"; qbootctl -a 2>&1 || true
echo "-- slot attrs --"; python3 /usr/local/sbin/slot-attr.py show 2>&1 | grep -E '  boot_[ab] ' || true
echo "-- ramoops/initrd --"; journalctl -k -b --no-pager 2>/dev/null | grep -iE 'ramoops|initrd|initramfs' | head -20
echo "-- systemd --"; systemctl is-system-running 2>&1
EOF
cat "$OUT/post-production.remote.txt"
