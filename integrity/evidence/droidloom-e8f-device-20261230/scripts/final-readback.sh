#!/bin/sh
# Final readback after E8-F rollback (tablet host side, root; READ-ONLY).
set -u
ADB="adb -s 10.177.0.2:5555"
APPDATA=/var/lib/droidloom/users/1001/data/data/data/com.ProjectMoon.LimbusCompany
TARGET_USER=xuqianhui1001
RUN_UID=1001
INTERPOSER=/usr/lib/droidloom/current/lib64/libdroidloom_selinux_compat.so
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
echo "interposer=$(sha256sum "$INTERPOSER" 2>&1)"
echo "--- adb / package ---"
timeout -k 3 8 $ADB connect 10.177.0.2:5555 >/dev/null 2>&1 || true
timeout 30 $ADB devices 2>&1
timeout 30 $ADB shell "getprop sys.boot_completed; dumpsys package com.ProjectMoon.LimbusCompany | grep -E 'versionName|versionCode'" 2>&1 | head -4
echo "--- processes ---"
ps -eo pid,etimes,comm | grep -E 'droidloom|system_server' 2>&1
echo "system_server_etimes=$(ps -eo etimes,comm | awk '$2=="system_server"{print $1; exit}')"
echo "system_server_pid=$(ps -eo pid,comm | awk '$2=="system_server"{print $1; exit}')"
echo "--- sealing files (read-only sha) ---"
ls -la "$APPDATA/.sealing_reports" "$APPDATA/.sealing_reports/com_ProjectMoon_LimbusCompany" 2>&1
find "$APPDATA/.sealing_reports" -type f -exec sha256sum {} \; 2>&1 | sort -k2
echo "sealing_file_count=$(find "$APPDATA/.sealing_reports" -type f 2>/dev/null | wc -l)"
echo "--- cell selinux nodes after rollback (expect ENOENT) ---"
timeout 60 $ADB shell "stat /sys/fs/selinux/load 2>&1; echo load_stat_rc=\$?; stat /sys/fs/selinux/enforce 2>&1; echo enforce_stat_rc=\$?; stat /sys/fs/selinux 2>&1; echo dir_stat_rc=\$?; ls -l /selinux_version 2>&1; echo selinux_version_ls_rc=\$?; wc -l /proc/self/mounts; grep -c droidloom /proc/self/mounts; getenforce" 2>&1
echo "--- /tmp e8f listing (pre-cleanup) ---"
ls -ld /tmp/droidloom-e8f* 2>&1
echo "=== final readback end $(date -u +%FT%TZ) ==="
