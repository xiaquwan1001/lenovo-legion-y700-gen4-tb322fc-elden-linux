#!/bin/sh
# E0b capture (tablet host side, root). Read-only: launches Limbus 1.122.0 once (baseline behavior),
# samples the cell app process (via host /proc/<pid>/..., which exposes the app's own mount/env/map view
# per-process without ptrace attach), collects /proc/modules, app-view /sys/module, baseline 3 criteria,
# and copies .sealing_reports out read-only (never writes/deletes originals).
set -u
ADB="adb -s 10.177.0.2:5555"
PKG=com.ProjectMoon.LimbusCompany
APPDATA=/var/lib/droidloom/users/1001/data/data/data/$PKG
OUT=/tmp/e0b-20261228
mkdir -p "$OUT/app" "$OUT/baseline" "$OUT/logcat" "$OUT/sealing" "$OUT/shell"
LOG="$OUT/e0b-run.log"
exec > "$LOG" 2>&1

echo "=== E0B start $(date -u +%FT%TZ) ==="
echo "boot_id_start=$(cat /proc/sys/kernel/random/boot_id 2>&1)"
echo "uname=$(uname -a 2>&1)"
echo "droidloomctl=$(droidloomctl status 2>&1 | tr '\n' ' ')"
echo "adb_devices=$($ADB devices 2>&1 | tr '\n' ' ')"
echo "--- package ---"
$ADB shell "dumpsys package $PKG | grep -E 'versionName|versionCode|primaryCpuAbi|codePath'" 2>&1 | head -10
comp=$($ADB shell "cmd package resolve-activity --brief $PKG" 2>/dev/null | tail -1 | tr -d '\r')
echo "component=$comp"

echo "--- sealing dir before ---"
ls -la "$APPDATA/.sealing_reports" 2>&1 | tee "$OUT/baseline/sealing-dir-before.txt"
find "$APPDATA/.sealing_reports" -type f -exec sha256sum {} \; 2>&1 | sort -k2 > "$OUT/baseline/sealing-before.sha256"
find "$APPDATA/.sealing_reports" -type f -printf '%p\t%s\t%TY-%Tm-%TdT%TH:%TM:%TS\n' 2>&1 | sort > "$OUT/baseline/sealing-files-before.tsv"
cat "$OUT/baseline/sealing-before.sha256"

# app-view / host-root probe of known-permission-gated + root paths (no ptrace)
echo "--- host-root view of cell paths (via /proc/1/root unavailable from host? use cell /data host path map) ---"
ls -ld /var/lib/droidloom/users/1001/data 2>&1
ls -ld /var/lib/droidloom/users/1001/data/adb 2>&1
ls -ld /var/lib/droidloom/users/1001/data/adb/magisk_simple 2>&1
for p in /system/bin/su /vendor/bin/su /vendor/xbin/su /sbin/su /system/lib/libsupol.so /system/lib64/libsupol.so /system/etc/init.d/99SuperSUDaemon /dev/.su.d /dev/.magisk.unblock /su /subin /system/xbin/.tmpsu /system/xbin/daemonsu /system/xbin/sugote /system/xbin/sugote-mksh; do
	echo "host_stat $p: $(stat "$p" 2>&1 | head -1)"
done

$ADB logcat -c 2>&1
T0N=$(date +%s%N)
date -u +%FT%TZ > "$OUT/launch-t0-utc.txt"
echo "t0_epoch=$(date +%s.%N)" > "$OUT/launch.txt"
echo "t0_monotonic_ns=$T0N" >> "$OUT/launch.txt"

( $ADB shell "am start -n $comp" > "$OUT/am-start.txt" 2>&1; echo "am_rc=$?" >> "$OUT/am-start.txt" ) &
AMP=$!

snaps_done=""
first_seen_ms=""
dead_ms=""
main_pid=""
empty_streak=0
alive_samples="$OUT/alive-samples.txt"
: > "$alive_samples"

# take_snap <hostpid> <tag> <elapsed_ms>
take_snap() {
	_pid=$1; _tag=$2; _ms=$3
	_d="$OUT/app/$_pid-$_tag"
	mkdir -p "$_d"
	echo "elapsed_ms=$_ms" > "$_d/meta.txt"
	echo "utc=$(date -u +%FT%TZ)" >> "$_d/meta.txt"
	for f in environ mounts mountstats maps status cmdline; do
		if cat "/proc/$_pid/$f" > "$_d/$f" 2> "$_d/$f.err"; then
			:
		else
			echo "READ_FAIL $f rc=$?" >> "$_d/meta.txt"
		fi
	done
	if [ -s "$_d/environ" ]; then tr '\0' '\n' < "$_d/environ" > "$_d/environ.txt"; fi
	echo "task_count=$(ls /proc/$_pid/task 2>/dev/null | wc -l)" >> "$_d/meta.txt"
	grep '^NSpid:' "/proc/$_pid/status" 2>/dev/null >> "$_d/meta.txt"
	{
		echo "== /proc/$_pid/root/sys/module =="
		stat "/proc/$_pid/root/sys/module" 2>&1; echo "stat_rc=$?"
		ls -ld "/proc/$_pid/root/sys/module" 2>&1
		echo "module_count=$(ls "/proc/$_pid/root/sys/module" 2>/dev/null | wc -l)"
		ls "/proc/$_pid/root/sys/module" 2>&1 | head -20
		echo "== /proc/$_pid/root/sys =="
		ls -la "/proc/$_pid/root/sys" 2>&1
		echo "== /proc/$_pid/root/sys/class =="
		ls "/proc/$_pid/root/sys/class" 2>/dev/null | tr '\n' ' '; echo
		echo "== /proc/$_pid/root/sys/fs =="
		ls "/proc/$_pid/root/sys/fs" 2>/dev/null | tr '\n' ' '; echo
		echo "== /proc/$_pid/root/proc/modules =="
		echo "lines=$(wc -l < "/proc/$_pid/root/proc/modules" 2>&1)"
		head -5 "/proc/$_pid/root/proc/modules" 2>&1
		echo "== /proc/$_pid/root path probes (host-root stat) =="
		for q in /data/adb /data/adb/magisk_simple /system/bin/su /system/xbin/su /vendor/bin/su /vendor/xbin/su /sbin/su /su /subin /system/lib/libsupol.so /system/lib64/libsupol.so /system/etc/init.d/99SuperSUDaemon /dev/.su.d /dev/.magisk.unblock /sbin/.magisk /system/xbin/.tmpsu /system/xbin/daemonsu /system/xbin/sugote /system/xbin/sugote-mksh /system/app/Superuser.apk /system/lib/egl/libGLESv1_CM_tiantianVM.so /system/priv-app/LDAppStore; do
			_r=$(stat "/proc/$_pid/root$q" 2>&1); _rc=$?
			_line=$(printf '%s' "$_r" | head -1 | tr '\t' ' ')
			echo "$q stat_rc=$_rc $_line"
		done
	} > "$_d/app-view.txt" 2>&1
	# cell-shell reads via adb (once, backgrounded so it does not delay next snapshot)
	if [ ! -f "$OUT/shell/attempted" ]; then
		echo "host_pid=$_pid elapsed_ms=$_ms" > "$OUT/shell/attempted"
		( _cellpid=$(grep '^NSpid:' "/proc/$_pid/status" 2>/dev/null | awk '{print $NF}')
		  echo "host_pid=$_pid cell_pid=$_cellpid elapsed_ms=$_ms" > "$OUT/shell/cell-shell-meta.txt"
		  : > "$OUT/shell/cell-shell-rc.txt"
		  for f in status environ mounts mountstats maps; do
			$ADB shell "cat /proc/$_cellpid/$f" > "$OUT/shell/shell-$f.out" 2> "$OUT/shell/shell-$f.err"
			echo "$f rc=$? size=$(wc -c < "$OUT/shell/shell-$f.out")" >> "$OUT/shell/cell-shell-rc.txt"
		  done
		) &
	fi
}

while :; do
	NS=$(date +%s%N)
	EL=$(( (NS - T0N) / 1000000 ))
	psout=$(ps -eo pid,ppid,uid,comm 2>/dev/null | awk '$3==10105 {print $1" "$2" "$4}')
	pids=$(printf '%s\n' "$psout" | awk 'NF>0 {print $1}')
	echo "$EL ms pids=$(printf '%s' "$pids" | tr '\n' ',')" >> "$alive_samples"

	if [ -n "$pids" ]; then
		empty_streak=0
		if [ -z "$first_seen_ms" ]; then
			first_seen_ms=$EL
			echo "first_seen_ms=$first_seen_ms" >> "$OUT/launch.txt"
			echo "first_seen_ps: $psout" >> "$OUT/launch.txt"
		fi
		if [ -z "$main_pid" ]; then
			main_pid=$(printf '%s\n' "$pids" | sort -n | head -1)
			echo "main_host_pid=$main_pid" >> "$OUT/launch.txt"
			echo "uid_10105_procs: $psout" >> "$OUT/launch.txt"
		fi
		if [ -d "/proc/$main_pid" ]; then
			for off in 200 500 1000 1500 2000; do
				case " $snaps_done " in
				*" $off "*) : ;;
				*)
					if [ "$EL" -ge "$off" ]; then
						take_snap "$main_pid" "$off" "$EL"
						snaps_done="$snaps_done $off"
					fi
					;;
				esac
			done
		fi
	else
		if [ -n "$first_seen_ms" ] && [ -z "$dead_ms" ]; then
			empty_streak=$((empty_streak + 1))
			if [ "$empty_streak" -ge 2 ]; then
				dead_ms=$EL
				echo "dead_ms=$dead_ms" >> "$OUT/launch.txt"
			fi
		fi
		if [ -n "$dead_ms" ]; then
			break
		fi
	fi
	if [ "$EL" -gt 20000 ]; then
		echo "monitor_timeout_ms=$EL" >> "$OUT/launch.txt"
		break
	fi
	sleep 0.05
done

wait "$AMP" 2>/dev/null || true
ENDN=$(date +%s%N)
ENDMS=$(( (ENDN - T0N) / 1000000 ))
echo "loop_end_ms=$ENDMS" >> "$OUT/launch.txt"
if [ -n "$dead_ms" ] && [ -n "$first_seen_ms" ]; then
	surv_t0=$(( dead_ms / 1000 ))
	surv_fs=$(( (dead_ms - first_seen_ms) / 1000 ))
	echo "survival_since_t0_s_approx=$surv_t0" >> "$OUT/launch.txt"
	echo "survival_since_first_seen_s_approx=$surv_fs" >> "$OUT/launch.txt"
fi
if [ -z "$dead_ms" ]; then
	echo "alive_at_end=1" >> "$OUT/launch.txt"
else
	echo "alive_at_end=0" >> "$OUT/launch.txt"
fi

$ADB logcat -d -v threadtime > "$OUT/logcat/logcat-dump.txt" 2>&1
{
	echo "== AppSealing / Kill Process / Limbus death lines =="
	grep -aE 'AppSealing|Kill Process|Root_Detection|ErrCode|20059|Process: Sending signal|has died|Zygote.*exited|Start proc .*LimbusCompany|AppSealingAlertDialog' "$OUT/logcat/logcat-dump.txt" | head -200
	echo "== counts =="
	echo "appsealing_lines=$(grep -ac 'AppSealing' "$OUT/logcat/logcat-dump.txt")"
	echo "kill_process_lines=$(grep -ac 'Kill Process' "$OUT/logcat/logcat-dump.txt")"
	echo "kill_20059_lines=$(grep -ac 'Kill Process.*20059\|20059.*Kill Process' "$OUT/logcat/logcat-dump.txt")"
} > "$OUT/logcat/appsealing-extract.txt" 2>&1

echo "--- sealing dir after ---"
ls -la "$APPDATA/.sealing_reports" 2>&1 | tee "$OUT/baseline/sealing-dir-after.txt"
find "$APPDATA/.sealing_reports" -type f -exec sha256sum {} \; 2>&1 | sort -k2 > "$OUT/sealing/sealing-after.sha256"
find "$APPDATA/.sealing_reports" -type f -printf '%p\t%s\t%TY-%Tm-%TdT%TH:%TM:%TS\n' 2>&1 | sort > "$OUT/sealing/sealing-files-after.tsv"
cat "$OUT/sealing/sealing-after.sha256"
echo "--- sealing sha diff before vs after (pre-existing files must match) ---"
diff "$OUT/baseline/sealing-before.sha256" "$OUT/sealing/sealing-after.sha256" || true
mkdir -p "$OUT/sealing/files"
( cd "$APPDATA/.sealing_reports" && find . -type f | while IFS= read -r f; do
	mkdir -p "$OUT/sealing/files/$(dirname "$f")"
	cp -p "$f" "$OUT/sealing/files/$f"
done )
find "$OUT/sealing/files" -type f -exec sha256sum {} \; 2>&1 | sort -k2 > "$OUT/sealing/sealing-copies.sha256"
echo "--- copies sha ---"
cat "$OUT/sealing/sealing-copies.sha256"
echo "--- new hkr/side files content (read-only copies) ---"
for f in "$OUT/sealing/files"/com_ProjectMoon_LimbusCompany/*; do
	[ -f "$f" ] || continue
	case "$f" in
	*.hkr|*.ro|*.so.hkr|*.ext)
		echo "--- $(basename "$f") ($(wc -c < "$f") B) ---"
		tr -d '\000' < "$f" | head -80
		;;
	esac
done > "$OUT/baseline/sealing-new-contents.txt" 2>&1

echo "--- ps after ---"
ps -eo pid,ppid,uid,comm | awk '$3==10105' > "$OUT/ps-after-uid10105.txt" 2>&1
cat "$OUT/ps-after-uid10105.txt"
$ADB shell "ps -A | grep '[L]imbusCompany'" > "$OUT/ps-after-adb.txt" 2>&1

echo "boot_id_end=$(cat /proc/sys/kernel/random/boot_id 2>&1)" >> "$OUT/launch.txt"
echo "=== E0B end $(date -u +%FT%TZ) ==="
cat "$OUT/launch.txt"
echo "--- appsealing extract ---"
cat "$OUT/logcat/appsealing-extract.txt"
echo "--- sealing new contents ---"
cat "$OUT/baseline/sealing-new-contents.txt"
