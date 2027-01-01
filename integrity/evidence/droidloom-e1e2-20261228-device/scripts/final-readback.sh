#!/bin/sh
# Final readback after rollback (tablet host side, root; READ-ONLY).
set -u
ADB="adb -s 10.177.0.2:5555"
APPDATA=/var/lib/droidloom/users/1001/data/data/data/com.ProjectMoon.LimbusCompany
TARGET_USER=xuqianhui1001
RUN_UID=1001
echo "=== final readback $(date -u +%FT%TZ) ==="
echo "boot_id=$(cat /proc/sys/kernel/random/boot_id 2>&1)"
echo "uname=$(uname -a 2>&1)"
echo "release=$(grep -oE '"release"[^,]*' /usr/share/droidloom/package.json 2>&1 | head -1)"
echo "--- droidloomctl status ---"
timeout -k 5 20 runuser -u "$TARGET_USER" -- env XDG_RUNTIME_DIR=/run/user/$RUN_UID DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$RUN_UID/bus droidloomctl status 2>&1
echo "ctl_rc=$?"
echo "--- systemctl --failed ---"
systemctl --failed --no-legend 2>&1
echo "failed_lines=$(systemctl --failed --no-legend 2>/dev/null | wc -l)"
echo "--- /usr/bin/droidloom* ---"
echo "usr_bin_count=$(ls /usr/bin/droidloom* | wc -l) zero_byte=$(find /usr/bin -maxdepth 1 -name 'droidloom*' -size 0 | wc -l)"
sha256sum /usr/bin/droidloom* 2>&1
echo "cell_json_sha=$(sha256sum /etc/droidloom/cell.json | awk '{print $1}')"
echo "--- adb / package ---"
$ADB devices 2>&1
$ADB shell "dumpsys package com.ProjectMoon.LimbusCompany | grep -E 'versionName|versionCode'" 2>&1 | head -4
echo "--- processes ---"
ps -eo pid,etimes,comm | grep -E 'droidloom|system_server' 2>&1
echo "--- sealing files (read-only sha) ---"
find "$APPDATA/.sealing_reports" -type f -exec sha256sum {} \; 2>&1 | sort -k2
echo "--- /tmp e1e2 listing (pre-cleanup) ---"
ls -ld /tmp/e1e2* /tmp/droidloom-e1e2* 2>&1
echo "=== final readback end $(date -u +%FT%TZ) ==="
