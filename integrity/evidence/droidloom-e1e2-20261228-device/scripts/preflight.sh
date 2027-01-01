#!/bin/sh
# E1/E2 device window preflight (tablet host side, root; READ-ONLY: stdout only).
set -u
ADB="adb -s 10.177.0.2:5555"
APPDATA=/var/lib/droidloom/users/1001/data/data/data/com.ProjectMoon.LimbusCompany
TARGET_USER=xuqianhui1001
RUN_UID=1001

echo "=== preflight start $(date -u +%FT%TZ) ==="
echo "boot_id=$(cat /proc/sys/kernel/random/boot_id 2>&1)"
echo "uname=$(uname -a 2>&1)"
echo "--- droidloomctl status (timeout 20) ---"
timeout -k 5 20 runuser -u "$TARGET_USER" -- env XDG_RUNTIME_DIR=/run/user/$RUN_UID DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$RUN_UID/bus droidloomctl status 2>&1
echo "ctl_rc=$?"
echo "--- package.json release ---"
grep -oE '"release"[^,]*' /usr/share/droidloom/package.json 2>&1 | head -3
echo "--- systemctl --failed ---"
systemctl --failed --no-legend 2>&1
echo "failed_lines=$(systemctl --failed --no-legend 2>/dev/null | wc -l)"
echo "--- /usr/bin/droidloom* ---"
ls -l /usr/bin/droidloom* 2>&1
echo "count=$(ls /usr/bin/droidloom* 2>/dev/null | wc -l)"
echo "zero_byte_count=$(find /usr/bin -maxdepth 1 -name 'droidloom*' -size 0 2>/dev/null | wc -l)"
sha256sum /usr/bin/droidloom* 2>&1
echo "--- cell.json ---"
ls -l /etc/droidloom/cell.json 2>&1
sha256sum /etc/droidloom/cell.json 2>&1
echo "--- adb ---"
$ADB devices 2>&1
$ADB shell "dumpsys package com.ProjectMoon.LimbusCompany | grep -E 'versionName|versionCode|primaryCpuAbi'" 2>&1 | head -6
echo "--- processes ---"
ps -eo pid,etimes,comm | grep -E 'droidloom|system_server' 2>&1
ps -eo comm | grep -E '^droidloom' | sort | uniq -c
echo "system_server_etimes=$(ps -eo etimes,comm | awk '$2=="system_server"{print $1; exit}')"
echo "system_server_pid=$(ps -eo pid,comm | awk '$2=="system_server"{print $1; exit}')"
echo "--- host /sys/module ---"
echo "host_sys_module_count=$(ls /sys/module 2>/dev/null | wc -l)"
echo "host_sys_entries=$(ls /sys 2>/dev/null | tr '\n' ' ')"
echo "host_loop_max_part=$(cat /sys/module/loop/parameters/max_part 2>&1)"
echo "--- sealing dir (read-only) ---"
ls -la "$APPDATA/.sealing_reports" "$APPDATA/.sealing_reports/com_ProjectMoon_LimbusCompany" 2>&1
find "$APPDATA/.sealing_reports" -type f -exec sha256sum {} \; 2>&1 | sort -k2
echo "sealing_file_count=$(find "$APPDATA/.sealing_reports" -type f 2>/dev/null | wc -l)"
echo "--- /tmp before ---"
ls -ld /tmp/e1e2* /tmp/droidloom-e1e2* 2>&1
echo "=== preflight end $(date -u +%FT%TZ) ==="
