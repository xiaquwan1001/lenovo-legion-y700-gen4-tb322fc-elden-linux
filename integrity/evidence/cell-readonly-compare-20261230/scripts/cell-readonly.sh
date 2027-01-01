#!/bin/sh
# cell-readonly.sh — tablet-side strictly READ-ONLY collection for the
# cell vs ZUXOS comparison window (2026-12-30, task t-20261230-252db4).
# Runs on the tablet (Linux _b) via SSH stdin; only device command is
# `adb -s 10.177.0.2:5555 shell/exec-out` against the cell container.
# Never launches/stops the app, never writes/deletes anything anywhere.
set -u
ADB="adb -s 10.177.0.2:5555"
PKG=com.ProjectMoon.LimbusCompany

echo "=== cell-readonly start $(date -u +%FT%TZ) ==="
echo "tablet_host=$(hostname 2>&1) uname=$(uname -a 2>&1)"
echo "tablet_boot_id=$(cat /proc/sys/kernel/random/boot_id 2>&1)"
echo "tablet_utc=$(date -u +%FT%TZ)"

echo "--- adb devices (before) ---"
timeout 15 $ADB devices 2>&1
if ! timeout 15 $ADB devices 2>&1 | grep -q "10.177.0.2:5555"; then
	echo "--- adb connect ---"
	timeout -k 3 10 $ADB connect 10.177.0.2:5555 2>&1 || true
	sleep 2
	timeout 15 $ADB devices 2>&1
fi

echo "================ SECTION 1: cell identity ================"
timeout 30 $ADB shell "echo t0_utc=\$(date -u +%FT%TZ); echo id_output=\$; id; echo getenforce=\$(getenforce 2>&1); echo boot_id=\$(cat /proc/sys/kernel/random/boot_id 2>&1); echo uptime=\$(cat /proc/uptime 2>&1); echo uname=\$(uname -a 2>&1)" 2>&1
for p in ro.build.version.sdk ro.build.version.release ro.product.model ro.product.manufacturer ro.product.cpu.abi ro.build.fingerprint ro.boot.slot_suffix sys.boot_completed ro.product.name; do
	printf '%s=' "$p"
	timeout 20 $ADB shell "getprop $p" 2>&1 | tr -d '\r'
done
echo "--- dumpsys package (version fields, read-only) ---"
timeout 40 $ADB shell "dumpsys package $PKG | grep -E 'versionName|versionCode|primaryCpuAbi|codePath|dataDir' | head -12" 2>&1

echo "================ SECTION 2: Limbus APK ================"
echo "--- pm path ---"
PMOUT=$(timeout 30 $ADB shell "pm path $PKG" 2>&1)
printf '%s\n' "$PMOUT"
echo "pm_path_rc=$?"
echo "--- stat sizes ---"
for line in $(printf '%s\n' "$PMOUT" | tr -d '\r' | grep '^package:' | sed 's/^package://'); do
	printf 'PATH=%s ' "$line"
	timeout 30 $ADB shell "stat -c 'size=%s mtime=%Y mode=%a uid=%u' '$line' 2>&1 || ls -l '$line' 2>&1" 2>&1 | tr -d '\r'
done
BASE=$(printf '%s\n' "$PMOUT" | tr -d '\r' | grep '^package:.*base\.apk$' | sed 's/^package://' | head -1)
CFG=$(printf '%s\n' "$PMOUT" | tr -d '\r' | grep '^package:.*split_config\.arm64_v8a\.apk$' | sed 's/^package://' | head -1)
UNI=$(printf '%s\n' "$PMOUT" | tr -d '\r' | grep '^package:.*split_UnityDataAssetPack\.apk$' | sed 's/^package://' | head -1)
echo "BASE=$BASE"
echo "CFG=$CFG"
echo "UNI=$UNI"
echo "--- sha256 base.apk ---"
if [ -n "$BASE" ]; then
	T0=$(date +%s)
	timeout 120 $ADB shell "sha256sum '$BASE' 2>&1; echo rc=\$?" 2>&1 | tr -d '\r'
	T1=$(date +%s); echo "elapsed_s=$((T1 - T0))"
else
	echo "denied/missing: base.apk path not found"
fi
echo "--- sha256 split_config.arm64_v8a.apk ---"
if [ -n "$CFG" ]; then
	T0=$(date +%s)
	timeout 180 $ADB shell "sha256sum '$CFG' 2>&1; echo rc=\$?" 2>&1 | tr -d '\r'
	T1=$(date +%s); echo "elapsed_s=$((T1 - T0))"
else
	echo "denied/missing: split_config.arm64_v8a.apk path not found"
fi
echo "--- split_UnityDataAssetPack.apk size + sha256 (only if size matches ZUXOS 1450719451) ---"
if [ -n "$UNI" ]; then
	USZ=$(timeout 30 $ADB shell "stat -c %s '$UNI' 2>&1" 2>&1 | tr -d '\r')
	echo "uni_size_cell=$USZ"
	if [ "$USZ" = "1450719451" ]; then
		T0=$(date +%s)
		timeout 600 $ADB shell "sha256sum '$UNI' 2>&1; echo rc=\$?" 2>&1 | tr -d '\r'
		T1=$(date +%s); echo "elapsed_s=$((T1 - T0))"
	else
		echo "uni_sha256=SKIPPED (size differs from ZUXOS)"
	fi
else
	echo "denied/missing: split_UnityDataAssetPack.apk path not found"
fi

echo "================ SECTION 3: current Limbus process seccomp ================"
timeout 30 $ADB shell "echo ps_limbus_lines=\$(ps -A 2>/dev/null | grep -c LimbusCompany); ps -A 2>/dev/null | grep LimbusCompany" 2>&1 | tr -d '\r'
PIDS=$(timeout 30 $ADB shell "ps -A 2>/dev/null | grep LimbusCompany | awk '{print \$2}'" 2>&1 | tr -d '\r' | tr '\n' ' ')
echo "limbus_pids=$PIDS"
if [ -z "$PIDS" ]; then
	echo "proc_seccomp=none (no Limbus process running; not launched by this window)"
else
	for pid in $PIDS; do
		echo "--- /proc/$pid/status Seccomp fields ---"
		timeout 20 $ADB shell "grep -E '^(Name|Pid|Uid|TracerPid|Seccomp|Seccomp_filters):' /proc/$pid/status 2>&1" 2>&1 | tr -d '\r'
	done
fi

echo "================ SECTION 4: /system/etc/seccomp_policy ================"
echo "--- ls -l ---"
timeout 30 $ADB shell "ls -l /system/etc/seccomp_policy 2>&1; echo ls_rc=\$?; ls /system/etc/seccomp_policy 2>/dev/null | wc -l" 2>&1 | tr -d '\r'
for f in code_coverage.arm.policy code_coverage.arm64.policy crash_dump.arm.policy crash_dump.arm64.policy gppservice.policy mediacodec.policy mediaextractor.policy; do
	echo "=== FILE $f ==="
	timeout 20 $ADB shell "stat -c 'size=%s mode=%a uid=%u' /system/etc/seccomp_policy/$f 2>&1; sha256sum /system/etc/seccomp_policy/$f 2>&1" 2>&1 | tr -d '\r'
done
echo "--- socket / AF_NETLINK grep across policy dir ---"
timeout 30 $ADB shell "grep -rn -E 'socket|AF_NETLINK|netlink' /system/etc/seccomp_policy 2>&1; echo grep_rc=\$?" 2>&1 | tr -d '\r'
echo "--- per-file content dump ---"
for f in $(timeout 20 $ADB shell "ls /system/etc/seccomp_policy 2>/dev/null" 2>&1 | tr -d '\r'); do
	echo "=== CONTENT /system/etc/seccomp_policy/$f ==="
	timeout 20 $ADB shell "cat /system/etc/seccomp_policy/$f 2>&1" 2>&1 | tr -d '\r'
	echo "=== END $f ==="
done

echo "================ SECTION 5: libc ================"
timeout 30 $ADB shell "ls -l /system/lib64/libc.so 2>&1; echo rc1=\$?; ls -l /apex/com.android.runtime/lib64/bionic/libc.so 2>&1; echo rc2=\$?" 2>&1 | tr -d '\r'
timeout 40 $ADB shell "find /apex -name libc.so 2>/dev/null" 2>&1 | tr -d '\r'
echo "--- stat/sha256 candidates ---"
for p in /system/lib64/libc.so /apex/com.android.runtime/lib64/bionic/libc.so; do
	echo "CAND $p"
	timeout 30 $ADB shell "stat -Lc 'size=%s mode=%a' '$p' 2>&1; sha256sum '$p' 2>&1" 2>&1 | tr -d '\r'
done
for p in $(timeout 40 $ADB shell "find /apex -name libc.so 2>/dev/null" 2>&1 | tr -d '\r'); do
	echo "APEX_FOUND $p"
	timeout 30 $ADB shell "stat -Lc 'size=%s' '$p' 2>&1; sha256sum '$p' 2>&1" 2>&1 | tr -d '\r'
done

echo "================ SECTION 6: app data path readability (read-only) ================"
timeout 30 $ADB shell "ls -ld /data/data/$PKG 2>&1; echo ld_rc=\$?; ls -la /data/data/$PKG 2>&1; echo ls_rc=\$?; ls -la /data/data/$PKG/files 2>&1; echo files_rc=\$?; find /data/data/$PKG -maxdepth 2 -iname '*kill*' 2>&1 | head -20; echo find_rc=\$?" 2>&1 | tr -d '\r'
echo "--- external storage dirs (read-only) ---"
timeout 30 $ADB shell "ls -ld /sdcard/Android/data/$PKG 2>&1; echo sd_rc=\$?; ls -la /sdcard/Android/data/$PKG 2>&1; echo sdls_rc=\$?" 2>&1 | tr -d '\r'

echo "--- adb devices (after) ---"
timeout 15 $ADB devices 2>&1
echo "=== cell-readonly end $(date -u +%FT%TZ) boot_id=$(cat /proc/sys/kernel/random/boot_id 2>&1) ==="
