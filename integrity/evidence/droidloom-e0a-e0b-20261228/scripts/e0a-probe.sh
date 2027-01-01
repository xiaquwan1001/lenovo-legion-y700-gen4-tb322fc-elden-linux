#!/bin/sh
# E0a wrapper (tablet host side). Pipes cell probe script into adb shell stdin (no file written in cell).
set -u
ADB="adb -s 10.177.0.2:5555"
echo "=== E0A wrapper start $(date -u +%FT%TZ) ==="
echo "boot_id=$(cat /proc/sys/kernel/random/boot_id 2>&1)"
echo "uname=$(uname -a 2>&1)"
echo "droidloomctl=$(droidloomctl status 2>&1)"
echo "adb_devices:"; $ADB devices 2>&1
echo "--- cell probe output ---"
$ADB shell sh -s < /tmp/e0a-cell.sh
echo "e0a_cell_rc=$?"
echo "=== E0A wrapper end $(date -u +%FT%TZ) ==="
