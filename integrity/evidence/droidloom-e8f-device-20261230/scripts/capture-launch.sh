#!/bin/sh
# E8-F v3 window: launch Limbus 1.122.0 once and capture (READ-ONLY on .sealing_reports; never writes/deletes originals):
#   - app process snapshots at +0.2/+0.5/+1.0/+1.5/+2.0 s (/proc/<hostpid>/{environ,mounts,mountstats,maps,status}, app view)
#   - alive check up to 65 s (alive at >=60 s => alive_at_60s=1); force-stop afterwards only if still alive
#   - logcat AppSealing / Kill Process counts, .hkr Root_Detection/ErrCode fields, sealing before/after sha
# usage: sh capture-launch.sh <OUT_DIR> <TAG>
set -u
OUT=${1:?outdir}; TAG=${2:?tag}
ADB="adb -s 10.177.0.2:5555"
PKG=com.ProjectMoon.LimbusCompany
APPDATA=/var/lib/droidloom/users/1001/data/data/data/$PKG
mkdir -p "$OUT/app" "$OUT/baseline" "$OUT/logcat" "$OUT/sealing" "$OUT/shell"
LOG="$OUT/capture-$TAG.log"
exec > "$LOG" 2>&1

echo "=== capture $TAG start $(date -u +%FT%TZ) ==="
echo "boot_id_start=$(cat /proc/sys/kernel/random/boot_id 2>&1)"
echo "droidloomctl=$(timeout -k 5 20 runuser -u xuqianhui1001 -- env XDG_RUNTIME_DIR=/run/user/1001 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus droidloomctl status 2>&1 | tr '\n' ' ')"
echo "usr_bin_shas:"; sha256sum /usr/bin/droidloom-supervisor /usr/bin/droidloomd /usr/bin/droidloom-wayland
echo "--- adb devices ---"; $ADB devices 2>&1

echo "--- sealing dir before ---"
ls -la "$APPDATA/.sealing_reports" "$APPDATA/.sealing_reports/com_ProjectMoon_LimbusCompany" > "$OUT/baseline/sealing-dir-before.txt" 2>&1
cat "$OUT/baseline/sealing-dir-before.txt"
find "$APPDATA/.sealing_reports" -type f -exec sha256sum {} \; 2>/dev/null | sort -k2 > "$OUT/baseline/sealing-before.sha256"
find "$APPDATA/.sealing_reports" -type f -printf '%p\t%s\t%TY-%Tm-%TdT%TH:%TM:%TS\n' 2>/dev/null | sort > "$OUT/baseline/sealing-files-before.tsv"
cat "$OUT/baseline/sealing-before.sha256"

$ADB logcat -c 2>&1
T0N=$(date +%s%N)
date -u +%FT%TZ > "$OUT/launch-t0-utc.txt"
echo "t0_epoch=$(date +%s.%N)" > "$OUT/launch.txt"
echo "t0_monotonic_ns=$T0N" >> "$OUT/launch.txt"
comp=com.ProjectMoon.LimbusCompany/.LimbusCompanyActivity
( $ADB shell "am start -n $comp" > "$OUT/am-start.txt" 2>&1; echo "am_rc=$?" >> "$OUT/am-start.txt" ) &
AMP=$!

snaps_done=""
first_seen_ms=""
dead_ms=""
main_pid=""
empty_streak=0
alive_at_60s=0
alive_samples="$OUT/alive-samples.txt"
: > "$alive_samples"
MAXMS=65000

take_snap() {
	_pid=$1; _tag=$2; _ms=$3
	_d="$OUT/app/$_pid-$_tag"
	mkdir -p "$_d"
	echo "elapsed_ms=$_ms" > "$_d/meta.txt"
	echo "utc=$(date -u +%FT%TZ)" >> "$_d/meta.txt"
	for f in environ mounts mountstats maps status cmdline; do
		if cat "/proc/$_pid/$f" > "$_d/$f" 2> "$_d/$f.err"; then :; else echo "READ_FAIL $f rc=$?" >> "$_d/meta.txt"; fi
	done
	if [ -s "$_d/environ" ]; then
		tr '\0' '\n' < "$_d/environ" > "$_d/environ.txt"
		tr '\0' '\n' < "$_d/environ" | grep -c '^[A-Za-z_][A-Za-z0-9_]*=' > "$_d/environ.count"
		tr '\0' '\n' < "$_d/environ" | sed 's/=.*//' | grep . | sort > "$_d/environ.vars"
	fi
	echo "task_count=$(ls /proc/$_pid/task 2>/dev/null | wc -l)" >> "$_d/meta.txt"
	grep '^NSpid:' "/proc/$_pid/status" 2>/dev/null >> "$_d/meta.txt"
	echo "maps_lines=$(wc -l < "$_d/maps" 2>/dev/null)" >> "$_d/meta.txt"
	echo "maps_hwasan_lines=$(grep -c 'libclang_rt.hwasan' "$_d/maps" 2>/dev/null)" >> "$_d/meta.txt"
	echo "maps_libbinder_lines=$(grep -c 'libbinder' "$_d/maps" 2>/dev/null)" >> "$_d/meta.txt"
	{
		echo "== /proc/$_pid/root/sys/fs/selinux (E8-F app view) =="
		stat "/proc/$_pid/root/sys/fs/selinux" 2>&1; echo "selinux_dir_stat_rc=$?"
		for _n in load enforce; do
			echo "-- /proc/$_pid/root/sys/fs/selinux/$_n --"
			stat "/proc/$_pid/root/sys/fs/selinux/$_n" 2>&1; echo "${_n}_stat_rc=$?"
		done
		ls -l "/proc/$_pid/root/sys/fs/selinux" 2>&1; echo "ls_rc=$?"
		echo "== /proc/$_pid/root/selinux_version =="
		ls -l "/proc/$_pid/root/selinux_version" 2>&1; echo "selinux_version_stat_rc=$?"
		echo "== /proc/$_pid/root/sys =="
		ls "/proc/$_pid/root/sys" 2>&1 | tr '\n' ' '; echo
		echo "== /proc/$_pid/root/sys/fs =="
		ls "/proc/$_pid/root/sys/fs" 2>/dev/null | tr '\n' ' '; echo
		echo "== /proc/$_pid/root/sys/class =="
		ls "/proc/$_pid/root/sys/class" 2>/dev/null | tr '\n' ' '; echo
		echo "== app namespace mounts =="
		echo "mounts_lines=$(wc -l < "$OUT/app/$_pid-$_tag/mounts" 2>/dev/null)"
		grep ' /sys ' "$OUT/app/$_pid-$_tag/mounts" 2>&1
	} > "$_d/app-view.txt" 2>&1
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
		if [ "$EL" -ge 60000 ] && [ "$alive_at_60s" = 0 ]; then
			alive_at_60s=1
			echo "alive_at_60s_marker_ms=$EL" >> "$OUT/launch.txt"
		fi
		if [ -n "$main_pid" ] && [ -d "/proc/$main_pid" ]; then
			for off in 200 500 1000 1500 2000; do
				case " $snaps_done " in
				*" $off "*) : ;;
				*)
					if [ "$EL" -ge "$off" ]; then
						take_snap "$main_pid" "$off" "$EL"
						snaps_done="$snaps_done $off"
					fi ;;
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
		if [ -n "$dead_ms" ]; then break; fi
	fi
	if [ "$EL" -gt "$MAXMS" ]; then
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
	echo "survival_since_t0_s_approx=$(( dead_ms / 1000 ))" >> "$OUT/launch.txt"
	echo "survival_since_first_seen_s_approx=$(( (dead_ms - first_seen_ms) / 1000 ))" >> "$OUT/launch.txt"
fi
if [ -z "$dead_ms" ]; then echo "alive_at_end=1" >> "$OUT/launch.txt"; else echo "alive_at_end=0" >> "$OUT/launch.txt"; fi
# alive at >=60s: dead_ms absent (survived whole window) OR marker was set
if [ -z "$dead_ms" ] && [ -n "$first_seen_ms" ]; then alive_at_60s=1; fi
echo "alive_at_60s=$alive_at_60s" >> "$OUT/launch.txt"

FORCE_STOPPED=0
if [ -z "$dead_ms" ]; then
	$ADB shell "am force-stop $PKG" > "$OUT/force-stop.txt" 2>&1
	echo "force_stop_rc=$?" >> "$OUT/force-stop.txt"
	sleep 1
	ps -eo pid,uid,comm | awk '$2==10105' > "$OUT/ps-after-force-stop.txt" 2>&1
	if [ "$(ps -eo uid,comm | awk '$1==10105' | wc -l)" = 0 ]; then FORCE_STOPPED=1; fi
	echo "force_stopped=$FORCE_STOPPED" >> "$OUT/launch.txt"
fi

$ADB logcat -d -v threadtime > "$OUT/logcat/logcat-dump.txt" 2>&1
{
	echo "== AppSealing / Kill Process / Limbus death lines =="
	grep -aE 'AppSealing|Kill Process|Root_Detection|ErrCode|20059|Process: Sending signal|has died|Zygote.*exited|Start proc .*LimbusCompany' "$OUT/logcat/logcat-dump.txt" | head -200
	echo "== counts =="
	echo "appsealing_lines=$(grep -ac 'AppSealing' "$OUT/logcat/logcat-dump.txt")"
	echo "kill_process_lines=$(grep -ac 'Kill Process' "$OUT/logcat/logcat-dump.txt")"
	echo "kill_20059_lines=$(grep -acE 'Kill Process.*20059|20059.*Kill Process' "$OUT/logcat/logcat-dump.txt")"
	echo "limbus_died_lines=$(grep -ac 'com.ProjectMoon.LimbusCompany.*has died' "$OUT/logcat/logcat-dump.txt")"
} > "$OUT/logcat/appsealing-extract.txt" 2>&1

echo "--- sealing dir after ---"
ls -la "$APPDATA/.sealing_reports" "$APPDATA/.sealing_reports/com_ProjectMoon_LimbusCompany" > "$OUT/sealing/sealing-dir-after.txt" 2>&1
find "$APPDATA/.sealing_reports" -type f -exec sha256sum {} \; 2>/dev/null | sort -k2 > "$OUT/sealing/sealing-after.sha256"
find "$APPDATA/.sealing_reports" -type f -printf '%p\t%s\t%TY-%Tm-%TdT%TH:%TM:%TS\n' 2>/dev/null | sort > "$OUT/sealing/sealing-files-after.tsv"
cat "$OUT/sealing/sealing-after.sha256"
echo "--- sealing sha diff before vs after (pre-existing files must match) ---"
diff "$OUT/baseline/sealing-before.sha256" "$OUT/sealing/sealing-after.sha256" || true
cut -d' ' -f3- "$OUT/baseline/sealing-before.sha256" | sort > "$OUT/sealing/before.paths"
cut -d' ' -f3- "$OUT/sealing/sealing-after.sha256" | sort > "$OUT/sealing/after.paths"
comm -13 "$OUT/sealing/before.paths" "$OUT/sealing/after.paths" > "$OUT/sealing/new-paths.txt"
comm -23 "$OUT/sealing/before.paths" "$OUT/sealing/after.paths" > "$OUT/sealing/removed-paths.txt"
echo "new_sealing_files=$(grep -c . "$OUT/sealing/new-paths.txt")"
echo "removed_sealing_files=$(grep -c . "$OUT/sealing/removed-paths.txt")"
cat "$OUT/sealing/new-paths.txt"
mkdir -p "$OUT/sealing/files"
( cd "$APPDATA/.sealing_reports" && find . -type f | while IFS= read -r f; do
	mkdir -p "$OUT/sealing/files/$(dirname "$f")"
	cp -p "$f" "$OUT/sealing/files/$f"
done )
find "$OUT/sealing/files" -type f -exec sha256sum {} \; 2>&1 | sort -k2 > "$OUT/sealing/sealing-copies.sha256"

{
	echo "--- NEW sealing file contents (read-only copies) ---"
	while IFS= read -r f; do
		[ -n "$f" ] || continue
		[ -f "$f" ] || continue
		echo "--- NEW $f ($(wc -c < "$f") B) ---"
		case "$f" in
		*.hkr|*.ro|*.so.hkr|*.ext|*str) tr -d '\000' < "$f" | head -80 ;;
		esac
	done < "$OUT/sealing/new-paths.txt"
} > "$OUT/baseline/sealing-new-contents.txt" 2>&1

{
	for f in "$OUT/sealing/files/com_ProjectMoon_LimbusCompany"/*; do
		[ -f "$f" ] || continue
		case "$f" in
		*.hkr|*.ro) ;;
		*) continue ;;
		esac
		echo "== $(basename "$f") size=$(wc -c < "$f") sha=$(sha256sum "$f" | cut -c1-64)"
		tr -d '\000' < "$f" | grep -aE 'Root_Detection|ErrCode|hackingDetected|KERNEL_VER|Emulator_Detection|createdTime|GUID' || true
	done
} > "$OUT/baseline/hkr-ro-fields.txt" 2>&1

{
	echo "=== summary $TAG ==="
	echo "tag=$TAG"
	echo "utc_done=$(date -u +%FT%TZ)"
	echo "am_rc=$(grep -o 'am_rc=[0-9]*' "$OUT/am-start.txt" 2>/dev/null | tail -1)"
	grep -E '^(first_seen_ms|main_host_pid|dead_ms|alive_at_60s|alive_at_end|survival_|monitor_timeout_ms|force_stopped|t0_epoch)' "$OUT/launch.txt"
	echo "environ_count_2000ms=$(cat "$OUT/app/"*-2000/environ.count 2>/dev/null | head -1)"
	echo "environ_sha_2000ms=$(sha256sum "$OUT/app/"*-2000/environ 2>/dev/null | cut -c1-64 | head -1)"
	echo "maps_hwasan_lines_2000ms=$(grep -c 'libclang_rt.hwasan' "$OUT/app/"*-2000/maps 2>/dev/null | head -1)"
	echo "app_selinux_dir_stat_rc=$(grep -m1 'selinux_dir_stat_rc=' "$OUT/app/"*-2000/app-view.txt 2>/dev/null)"
	echo "app_selinux_load_stat_rc=$(grep -m1 'load_stat_rc=' "$OUT/app/"*-2000/app-view.txt 2>/dev/null)"
	echo "app_selinux_enforce_stat_rc=$(grep -m1 'enforce_stat_rc=' "$OUT/app/"*-2000/app-view.txt 2>/dev/null)"
	echo "app_selinux_version_stat_rc=$(grep -m1 'selinux_version_stat_rc=' "$OUT/app/"*-2000/app-view.txt 2>/dev/null)"
	echo "mounts_lines_app=$(grep -m1 'mounts_lines=' "$OUT/app/"*-2000/app-view.txt 2>/dev/null)"
	grep -E 'appsealing_lines|kill_process_lines|kill_20059_lines|limbus_died_lines' "$OUT/logcat/appsealing-extract.txt" 2>/dev/null
	echo "new_sealing_files=$(grep -c . "$OUT/sealing/new-paths.txt" 2>/dev/null)"
	echo "boot_id_end=$(cat /proc/sys/kernel/random/boot_id 2>&1)"
	cat "$OUT/baseline/hkr-ro-fields.txt" 2>/dev/null
} > "$OUT/summary.txt" 2>&1
cat "$OUT/summary.txt"
echo "=== capture $TAG end $(date -u +%FT%TZ) ==="
