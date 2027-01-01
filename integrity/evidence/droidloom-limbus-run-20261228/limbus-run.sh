#!/bin/sh
# Limbus 1.122.0 launch capture on droidloom cell (POSIX sh, root on tablet host, via device-ctl ssh)
# Reads .sealing_reports read-only (never writes/deletes it); collects logcat/process/timing.
set -u

A="adb -s 10.177.0.2:5555"
OUT=/tmp/limbus-run-20261228
HOST_APP=/var/lib/droidloom/users/1001/data/data/data/com.ProjectMoon.LimbusCompany
PKG=com.ProjectMoon.LimbusCompany

mkdir -p "$OUT"
echo "=== run $(date -u +%FT%TZ) ===" > "$OUT/summary.txt"
{
	echo "== cell =="
	$A shell "getprop ro.build.fingerprint; getprop ro.build.version.release; getprop ro.build.version.sdk; id" 2>&1
	echo "== package =="
	$A shell "dumpsys package $PKG | grep -E 'versionName|versionCode|primaryCpuAbi|splits|codePath'" 2>&1
	echo "== resolve activity =="
	$A shell cmd package resolve-activity --brief "$PKG" 2>&1
	echo "== baseline sealing dir =="
	ls -la "$HOST_APP" 2>&1 | head -20
	n_before=$(find "$HOST_APP/.sealing_reports" -maxdepth 1 -type f 2>/dev/null | wc -l)
	echo "sealing_files_before=$n_before"
} | tee -a "$OUT/summary.txt"

$A logcat -c
$A logcat -v threadtime > "$OUT/logcat-live.txt" 2>&1 &
LP=$!
sleep 1

comp=$($A shell "cmd package resolve-activity --brief $PKG" 2>/dev/null | tail -1 | tr -d '\r')
echo "component=$comp" | tee -a "$OUT/summary.txt"

t0=$(date +%s.%N)
date -u +%FT%TZ > "$OUT/launch.txt"
echo "t0_epoch=$t0" >> "$OUT/launch.txt"
( timeout 25 $A shell "am start -n $comp" > "$OUT/am-start.txt" 2>&1; echo "am_start_rc=$?" >> "$OUT/am-start.txt" ) &
AMP=$!

first_pid=""
death_epoch=""
alive_at_end=0
i=0
while [ "$i" -lt 400 ]; do
	line=$($A shell "ps -A | grep '[L]imbusCompany'" 2>/dev/null | tr -d '\r' | head -3)
	if [ -n "$line" ]; then
		now=$(date +%s.%N)
		echo "$now $line" >> "$OUT/alive-samples.txt"
		if [ -z "$first_pid" ]; then
			first_pid=$now
			echo "first_seen_epoch=$first_pid" >> "$OUT/launch.txt"
		fi
		if [ "$i" -eq 25 ]; then
			$A exec-out screencap -p > "$OUT/screen-t5.png" 2>/dev/null || true
			$A shell "dumpsys activity activities | grep -E 'ResumedActivity|mFocusedApp' | head -3" > "$OUT/top-activity-t5.txt" 2>&1
		fi
		if [ "$i" -eq 150 ]; then
			$A exec-out screencap -p > "$OUT/screen-t30.png" 2>/dev/null || true
			$A shell "dumpsys activity activities | grep -E 'ResumedActivity|mFocusedApp' | head -3" > "$OUT/top-activity-t30.txt" 2>&1
		fi
		alive_at_end=1
	else
		if [ -n "$first_pid" ] && [ -z "$death_epoch" ]; then
			death_epoch=$(date +%s.%N)
			echo "died_epoch=$death_epoch (alive_after_first_seen=$(awk -v a=$first_pid -v b=$death_epoch 'BEGIN{printf \"%.3f\", b-a}') s; since_t0=$(awk -v a=$t0 -v b=$death_epoch 'BEGIN{printf \"%.3f\", b-a}') s)" >> "$OUT/launch.txt"
			break
		fi
	fi
	sleep 0.2
	i=$((i+1))
done

end_epoch=$(date +%s.%N)
wait "$AMP" 2>/dev/null || true
kill "$LP" 2>/dev/null || true
sleep 1
{
	echo "end_epoch=$end_epoch"
	echo "alive_at_end=$alive_at_end"
	[ -n "$death_epoch" ] || echo "no_death_within_window"
	if [ -n "$first_pid" ] && [ -n "$death_epoch" ]; then
		echo "survival_since_t0=$(awk -v a=$t0 -v b=$death_epoch 'BEGIN{printf \"%.3f\", b-a}')"
	fi
	if [ "$alive_at_end" = 1 ]; then
		echo "survival_since_t0_at_end=$(awk -v a=$t0 -v b=$end_epoch 'BEGIN{printf \"%.3f\", b-a}')"
	fi
} >> "$OUT/launch.txt"

$A logcat -d -v threadtime > "$OUT/logcat-dump.txt" 2>&1
$A shell "ps -A" > "$OUT/ps-after.txt" 2>&1
$A shell "dumpsys activity activities | grep -E 'ResumedActivity|mFocusedApp' | head -5" > "$OUT/top-activity-end.txt" 2>&1

{
	echo "== logcat AppSealing / Kill Process / Root_Detection / ErrCode lines =="
	grep -a -E "AppSealing|Kill Process|Root_Detection|ErrCode|20059|sealing" "$OUT/logcat-dump.txt" | head -200
	echo "== logcat Limbus/Unity/AndroidRuntime lines =="
	grep -a -E "LimbusCompany|Unity|AndroidRuntime|FATAL EXCEPTION|ActivityManager.*Limbus|lowmemorykiller|am_kill" "$OUT/logcat-dump.txt" | head -200
	echo "== process family lines =="
	grep -a -E "LimbusCompany" "$OUT/ps-after.txt" | head -20
} > "$OUT/appsealing-extract.txt"

if [ -d "$HOST_APP/.sealing_reports" ]; then
	mkdir -p "$OUT/sealing_reports-snapshot"
	cp -a "$HOST_APP/.sealing_reports/." "$OUT/sealing_reports-snapshot/" 2>/dev/null || true
fi
{
	echo "== sealing_reports after =="
	ls -la "$HOST_APP" 2>&1 | head -20
	n_after=$(find "$HOST_APP/.sealing_reports" -maxdepth 1 -type f 2>/dev/null | wc -l)
	echo "sealing_files_after=$n_after"
	find "$HOST_APP/.sealing_reports" -maxdepth 1 -type f -printf '%f %s %TY-%Tm-%TdT%TH:%TM:%TS\n' 2>/dev/null | sort
	echo "== snapshot files =="
	find "$OUT/sealing_reports-snapshot" -maxdepth 1 -type f -printf '%f %s\n' 2>/dev/null | sort
	for f in "$OUT/sealing_reports-snapshot"/*; do
		[ -f "$f" ] || continue
		case "$f" in
			*.hkr|*.ro|*.str|*.hkr.*|*.so.hkr|*.ext)
				echo "--- $(basename "$f") ---"
				cat "$f" 2>/dev/null | tr -d '\000' | head -80
				;;
		esac
	done
} >> "$OUT/summary.txt"

echo "=== done $(date -u +%FT%TZ) ===" >> "$OUT/summary.txt"
cat "$OUT/summary.txt"
cat "$OUT/launch.txt"
