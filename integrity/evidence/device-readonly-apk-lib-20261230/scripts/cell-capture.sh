#!/bin/sh
# cell-capture.sh — tablet-side strictly READ-ONLY capture for the cell vs ZUXOS
# apk/lib window (2026-12-30, task t-20261230-bee2c1).
# Runs on the tablet (Linux _b) via SSH stdin; only device command is
# `adb -s 10.177.0.2:5555 shell` against the cell container.
# Never writes/deletes anything on the cell; never launches/stops the app.
set -u
ADB="adb -s 10.177.0.2:5555"
PKG=com.ProjectMoon.LimbusCompany

echo "=== cell-capture start $(date -u +%FT%TZ) ==="
echo "tablet_boot_id=$(cat /proc/sys/kernel/random/boot_id 2>&1)"
timeout 15 $ADB devices -l 2>&1

echo "--- pm path ---"
PMOUT=$(timeout 40 $ADB shell "pm path $PKG" 2>&1 | tr -d '\r')
printf '%s\n' "$PMOUT"
BASE=$(printf '%s\n' "$PMOUT" | grep '^package:.*base\.apk$' | sed 's/^package://' | head -1)
CFG=$(printf '%s\n' "$PMOUT" | grep '^package:.*split_config\.arm64_v8a\.apk$' | sed 's/^package://' | head -1)
echo "BASE=$BASE"
echo "CFG=$CFG"

echo "--- base.apk stat + sha256 ---"
if [ -n "$BASE" ]; then
	timeout 120 $ADB shell "stat -c 'size=%s mode=%a uid=%u' '$BASE' 2>&1; sha256sum '$BASE' 2>&1; echo rc=\$?" 2>&1 | tr -d '\r'
else
	echo "denied/missing: base.apk path not found"
fi

echo "--- split_config.arm64_v8a.apk stat + sha256 ---"
if [ -n "$CFG" ]; then
	timeout 180 $ADB shell "stat -c 'size=%s mode=%a uid=%u' '$CFG' 2>&1; sha256sum '$CFG' 2>&1; echo rc=\$?" 2>&1 | tr -d '\r'
else
	echo "denied/missing: split_config.arm64_v8a.apk path not found"
fi

echo "--- libandroid_runtime.so link/stat/sha256 ---"
timeout 60 $ADB shell '
	p=/system/lib64/libandroid_runtime.so
	echo "ls_l=$(ls -l $p 2>&1)"
	echo "readlink=$(readlink $p 2>&1)"
	echo "readlink_f=$(readlink -f $p 2>&1)"
	echo "stat_s=$(stat -c %s $p 2>&1)"
	echo "stat_Ls=$(stat -Lc %s $p 2>&1)"
	echo "sha256=$(sha256sum $p 2>&1)"
	echo "head4=$(head -c 4 $p 2>/dev/null | od -An -tx1 2>&1)"
' 2>&1 | tr -d '\r'

echo "--- libc link + apex sha256 ---"
timeout 40 $ADB shell '
	echo "system_libc_readlink=$(readlink /system/lib64/libc.so 2>&1)"
	echo "system_libc_ls=$(ls -l /system/lib64/libc.so 2>&1)"
	echo "apex_libc_stat=$(stat -c %s /apex/com.android.runtime/lib64/bionic/libc.so 2>&1)"
	echo "apex_libc_sha256=$(sha256sum /apex/com.android.runtime/lib64/bionic/libc.so 2>&1)"
' 2>&1 | tr -d '\r'

echo "--- cell /data/local/tmp listing (read-only, residue check later) ---"
timeout 30 $ADB shell 'ls -1A /data/local/tmp 2>&1; echo ls_rc=$?' 2>&1 | tr -d '\r'

echo "--- cell identity ---"
for p in ro.build.version.sdk ro.build.fingerprint ro.boot.slot_suffix; do
	printf '%s=' "$p"
	timeout 20 $ADB shell "getprop $p" 2>&1 | tr -d '\r'
done
timeout 20 $ADB shell "echo boot_id=\$(cat /proc/sys/kernel/random/boot_id 2>&1); echo getenforce=\$(getenforce 2>&1)" 2>&1 | tr -d '\r'

echo "=== cell-capture end $(date -u +%FT%TZ) ==="
