#!/bin/sh
# E8-F + uprobe window preflight (tablet host side, root; strictly READ-ONLY).
# Records device state, in-service /usr/bin/droidloom* shas, cell.json sha, interposer sha,
# sealing dir hashes, cell baseline readback, qbootctl read-only, /tmp residue listing.
set -u
ADB="adb -s 10.177.0.2:5555"
APPDATA=/var/lib/droidloom/users/1001/data/data/data/com.ProjectMoon.LimbusCompany
TARGET_USER=xuqianhui1001
RUN_UID=1001
INTERPOSER=/usr/lib/droidloom/current/lib64/libdroidloom_selinux_compat.so

echo "=== preflight start $(date -u +%FT%TZ) ==="
echo "host=$(hostname 2>&1) uname=$(uname -a 2>&1)"
echo "boot_id=$(cat /proc/sys/kernel/random/boot_id 2>&1)"
echo "release=$(grep -oE '"release"[^,]*' /usr/share/droidloom/package.json 2>&1 | head -1)"
echo "--- droidloomctl status (timeout 20) ---"
timeout -k 5 20 runuser -u "$TARGET_USER" -- env XDG_RUNTIME_DIR=/run/user/$RUN_UID DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$RUN_UID/bus droidloomctl status 2>&1
echo "ctl_rc=$?"
echo "--- systemctl --failed ---"
systemctl --failed --no-legend 2>&1
echo "failed_lines=$(systemctl --failed --no-legend 2>/dev/null | wc -l)"
echo "droidloomd_active=$(systemctl is-active droidloomd.service 2>&1)"
echo "--- /usr/bin/droidloom* ---"
ls -l /usr/bin/droidloom* 2>&1
echo "usr_bin_count=$(ls /usr/bin/droidloom* 2>/dev/null | wc -l)"
echo "zero_byte_count=$(find /usr/bin -maxdepth 1 -name 'droidloom*' -size 0 2>/dev/null | wc -l)"
sha256sum /usr/bin/droidloom* 2>&1
echo "--- cell.json ---"
ls -l /etc/droidloom/cell.json 2>&1
echo "cell_json_sha=$(sha256sum /etc/droidloom/cell.json 2>/dev/null | awk '{print $1}')"
echo "--- interposer (expect c4e9e187...d5a944) ---"
ls -l "$INTERPOSER" 2>&1
sha256sum "$INTERPOSER" 2>&1
echo "--- processes ---"
ps -eo pid,etimes,comm | grep -E 'droidloom|system_server' 2>&1
echo "system_server_etimes=$(ps -eo etimes,comm | awk '$2=="system_server"{print $1; exit}')"
echo "system_server_pid=$(ps -eo pid,comm | awk '$2=="system_server"{print $1; exit}')"
echo "--- qbootctl (read-only) ---"
timeout 20 qbootctl -c 2>&1; echo "qbootctl_c_rc=$?"
timeout 20 qbootctl -n b 2>&1; echo "qbootctl_n_b_rc=$?"
echo "--- sealing dir (read-only) ---"
ls -la "$APPDATA/.sealing_reports" "$APPDATA/.sealing_reports/com_ProjectMoon_LimbusCompany" 2>&1
find "$APPDATA/.sealing_reports" -type f -exec sha256sum {} \; 2>&1 | sort -k2
echo "sealing_file_count=$(find "$APPDATA/.sealing_reports" -type f 2>/dev/null | wc -l)"
echo "--- adb (tablet-side adb server; only -s 10.177.0.2:5555) ---"
timeout 30 $ADB devices 2>&1
timeout 90 $ADB shell "getprop sys.boot_completed; dumpsys package com.ProjectMoon.LimbusCompany | grep -E 'versionName|versionCode|primaryCpuAbi'" 2>&1 | head -8
echo "--- adb cell baseline readback (read-only) ---"
timeout 60 $ADB shell "stat /sys/fs/selinux/load 2>&1; echo load_stat_rc=\$?; stat /sys/fs/selinux/enforce 2>&1; echo enforce_stat_rc=\$?; stat /sys/fs/selinux 2>&1; echo dir_stat_rc=\$?; echo ---; wc -l /proc/self/mounts; grep -c droidloom /proc/self/mounts; echo ---; getenforce; echo getenforce_rc=\$?; echo ---; ls -l /selinux_version 2>&1; echo selinux_version_ls_rc=\$?; echo ---; grep ' /sys ' /proc/self/mounts" 2>&1
echo "--- /tmp residue listing (pre-window, no removal) ---"
ls -ld /tmp/droidloom-e8f-uprobe* 2>&1
echo "TMP_THIS_WINDOW_REMAINING_PRE=$(ls -d /tmp/droidloom-e8f-uprobe* 2>/dev/null | wc -l)"
echo "--- tracefs baseline (read-only) ---"
T=/sys/kernel/tracing
echo "buffer_size_kb=$(cat $T/buffer_size_kb 2>&1 | awk '{print $1}') tracing_on=$(cat $T/tracing_on 2>&1) kprobe_events_bytes=$(wc -c < $T/kprobe_events 2>&1) uprobe_events_bytes=$(wc -c < $T/uprobe_events 2>&1)"
echo "=== preflight end $(date -u +%FT%TZ) ==="
