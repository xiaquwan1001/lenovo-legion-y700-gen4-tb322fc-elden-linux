#!/bin/sh
# cell-uprobe.sh — tablet host-side (root) capture for Limbus 1.122.0 AppSealing
# in-process API calls on the Linux-slot droidloom cell (2026-12-31).
# Zero-write wrt config: temporary tracefs uprobes + one baseline launch.
# Never writes/deletes .sealing_reports (read-only hashes/copies).
set -u
ADB="adb -s 10.177.0.2:5555"
PKG=com.ProjectMoon.LimbusCompany
APPDATA=/var/lib/droidloom/users/1001/data/data/data/$PKG
OUT=/tmp/cell-uprobe-20261230
T=/sys/kernel/tracing
INTER=/usr/lib/droidloom/current/lib64/libdroidloom_selinux_compat.so
mkdir -p "$OUT" "$OUT/sealing" "$OUT/logcat"
LOG="$OUT/cell-uprobe.log"
exec > "$LOG" 2>&1

B0=$(cat "$T/buffer_size_kb" | awk '{print $1}')
T0=$(cat "$T/tracing_on" 2>/dev/null || echo 1)
K0=$(wc -c < "$T/kprobe_events" 2>/dev/null || echo 0)
U0=$(wc -c < "$T/uprobe_events" 2>/dev/null || echo 0)

EVENTS="u_getenv u_pget u_pfind \
u_selin_en u_selin_enf u_selin_con u_selin_prev u_selin_pid u_selin_peer \
u_selin_gfc u_selin_lgfc u_selin_fgfc u_selin_comp u_selin_acc"

cleanup_trace() {
	for e in $EVENTS; do
		echo 0 > "$T/events/uprobes/$e/enable" 2>/dev/null || true
	done
	echo 0 > "$T/tracing_on" 2>/dev/null || true
	echo > "$T/uprobe_events" 2>/dev/null || true
	echo > "$T/kprobe_events" 2>/dev/null || true
	echo > "$T/trace" 2>/dev/null || true
	echo "$B0" > "$T/buffer_size_kb" 2>/dev/null || true
	echo "$T0" > "$T/tracing_on" 2>/dev/null || true
}
trap 'cleanup_trace' EXIT INT TERM

echo "=== cell-uprobe start $(date -u +%FT%TZ) ==="
echo "boot_id_start=$(cat /proc/sys/kernel/random/boot_id 2>&1)"
echo "uname=$(uname -a 2>&1)"
echo "droidloomctl=$(droidloomctl status 2>&1 | tr '\n' ' ')"
echo "adb_devices=$($ADB devices 2>&1 | tr '\n' ' ')"
echo "trace_root=$T buffer_before=$B0 tracing_on_before=$T0 kprobe_before_bytes=$K0 uprobe_before_bytes=$U0"

# discover cell init pid (root owning /apex bionic libc)
CELL_PID=""
for p in $(ps -eo pid=,comm= 2>/dev/null | awk '$2=="init" && $1 != 1 {print $1}' | sort -rn); do
	if [ -f "/proc/$p/root/apex/com.android.runtime/lib64/bionic/libc.so" ]; then
		CELL_PID=$p
		break
	fi
done
if [ -z "$CELL_PID" ]; then
	echo "CELL_INIT_MISSING"
	exit 3
fi
LIBC=/proc/$CELL_PID/root/apex/com.android.runtime/lib64/bionic/libc.so
echo "cell_init_pid=$CELL_PID libc=$LIBC libc_inode=$(stat -c %i "$LIBC" 2>&1) inter_inode=$(stat -c %i "$INTER" 2>&1) inter_size=$(stat -c %s "$INTER" 2>&1)"
echo "inter_sha256=$(sha256sum "$INTER" 2>&1 | awk '{print $1}')"

echo "--- package ---"
$ADB shell "dumpsys package $PKG | grep -E 'versionName|versionCode|primaryCpuAbi|codePath'" 2>&1 | head -10
comp=$($ADB shell "cmd package resolve-activity --brief $PKG" 2>/dev/null | tail -1 | tr -d '\r')
echo "component=$comp"

echo "--- sealing dir before ---"
find "$APPDATA/.sealing_reports" -type f -exec sha256sum {} \; 2>&1 | sort -k2 > "$OUT/sealing-before.sha256"
echo "sealing_files_before=$(wc -l < "$OUT/sealing-before.sha256")"

# fresh trace config
echo 0 > "$T/tracing_on"
echo > "$T/uprobe_events"
echo > "$T/kprobe_events"
echo > "$T/trace"
echo 16384 > "$T/buffer_size_kb"
for probe in \
	"p:u_getenv $LIBC:0x83280 key=+0(%x0):string" \
	"p:u_pget $LIBC:0x9e290 key=+0(%x0):string" \
	"p:u_pfind $LIBC:0x9e230 key=+0(%x0):string" \
	"p:u_selin_en $INTER:0x4014" \
	"p:u_selin_enf $INTER:0x401c" \
	"p:u_selin_con $INTER:0x402c" \
	"p:u_selin_prev $INTER:0x406c" \
	"p:u_selin_pid $INTER:0x40ac" \
	"p:u_selin_peer $INTER:0x40ec" \
	"p:u_selin_gfc $INTER:0x412c" \
	"p:u_selin_lgfc $INTER:0x4170" \
	"p:u_selin_fgfc $INTER:0x41b4" \
	"p:u_selin_comp $INTER:0x41f8" \
	"p:u_selin_acc $INTER:0x4238"; do
	printf '%s\n' "$probe" >> "$T/uprobe_events" || echo "UPROBE_ADD_FAIL $probe"
done
echo "--- uprobe_events ---"
cat "$T/uprobe_events"
for e in $EVENTS; do
	echo 1 > "$T/events/uprobes/$e/enable" || echo "ENABLE_FAIL $e"
done
echo 1 > "$T/tracing_on"

# self-trigger gate: ensure event pipeline actually records before launch
$ADB shell 'getenforce; getprop ro.build.fingerprint' >/dev/null 2>&1
sleep 0.3
sel_lines=$(grep -ac 'u_selin_en:' "$T/trace")
pget_lines=$(grep -acE 'u_(pget|pfind):.*key="ro.build.fingerprint"' "$T/trace")
if [ "$sel_lines" -ge 1 ] && [ "$pget_lines" -ge 1 ]; then
	echo "SELFTRIGGER_OK lines=$(wc -l < "$T/trace") u_selin_en=$sel_lines pget=$pget_lines"
else
	echo "SELFTRIGGER_FAIL lines=$(wc -l < "$T/trace") u_selin_en=$sel_lines pget=$pget_lines"
	head -20 "$T/trace"
	cleanup_trace
	exit 4
fi
echo > "$T/trace"

# collect target uid pids+tids while launching
$ADB logcat -c 2>&1 || true
T0UT=$(date -u +%FT%T.%NZ)
echo "t0_utc=$T0UT" > "$OUT/launch.txt"
echo "t0_uptime=$(awk '{print $1}' /proc/uptime)" >> "$OUT/launch.txt"
date -u +%FT%TZ > "$OUT/launch-t0-utc.txt"
( $ADB shell "am start -n $comp" > "$OUT/am-start.txt" 2>&1; echo "am_rc=$?" >> "$OUT/am-start.txt" ) &
AMP=$!

: > "$OUT/pids.tsv"
T0N=$(date +%s%N)
first_seen_ms=""
dead_ms=""
empty=0
while :; do
	NS=$(date +%s%N)
	EL=$(( (NS - T0N) / 1000000 ))
	pids=$(ps -eo pid,uid 2>/dev/null | awk '$2==10105 {print $1}')
	if [ -n "$pids" ]; then
		empty=0
		[ -z "$first_seen_ms" ] && first_seen_ms=$EL
		allt=""
		for p in $pids; do
			ts=$(ls "/proc/$p/task" 2>/dev/null | tr '\n' ',')
			allt="$allt$ts"
		done
		pids_c=$(printf '%s' "$pids" | tr '\n' ',')
		echo "$EL	$pids_c	$allt" >> "$OUT/pids.tsv"
	else
		empty=$((empty + 1))
		if [ -n "$first_seen_ms" ] && [ -z "$dead_ms" ] && [ "$empty" -ge 3 ]; then
			dead_ms=$EL
			break
		fi
	fi
	if [ "$EL" -gt 12000 ]; then
		echo "monitor_timeout_ms=$EL" >> "$OUT/launch.txt"
		break
	fi
	sleep 0.12
done
wait "$AMP" 2>/dev/null || true
ENDMS=$(( ($(date +%s%N) - T0N) / 1000000 ))
echo "first_seen_ms=$first_seen_ms" >> "$OUT/launch.txt"
echo "dead_ms=$dead_ms" >> "$OUT/launch.txt"
echo "loop_end_ms=$ENDMS" >> "$OUT/launch.txt"
if [ -n "$dead_ms" ]; then echo "alive_at_end=0" >> "$OUT/launch.txt"; else echo "alive_at_end=1" >> "$OUT/launch.txt"; fi

echo 0 > "$T/tracing_on"
for e in $EVENTS; do echo 0 > "$T/events/uprobes/$e/enable" 2>/dev/null || true; done
cat "$T/trace" > "$OUT/trace-raw.txt"
echo "trace_lines=$(wc -l < "$OUT/trace-raw.txt") trace_bytes=$(wc -c < "$OUT/trace-raw.txt")"

$ADB logcat -d -v threadtime > "$OUT/logcat/logcat-dump.txt" 2>&1
grep -aE 'AppSealing|Kill Process|Root_Detection|ErrCode|20059|Process: Sending signal|has died|Zygote.*exited|Start proc .*LimbusCompany' "$OUT/logcat/logcat-dump.txt" | head -120 > "$OUT/logcat/appsealing-extract.txt" 2>&1
{
	echo "appsealing_lines=$(grep -ac 'AppSealing' "$OUT/logcat/logcat-dump.txt")"
	echo "kill_process_lines=$(grep -ac 'Kill Process' "$OUT/logcat/logcat-dump.txt")"
	echo "kill_20059_lines=$(grep -ac 'Kill Process.*20059\|20059.*Kill Process' "$OUT/logcat/logcat-dump.txt")"
} >> "$OUT/logcat/appsealing-extract.txt"

echo "--- sealing dir after ---"
find "$APPDATA/.sealing_reports" -type f -exec sha256sum {} \; 2>&1 | sort -k2 > "$OUT/sealing-after.sha256"
comm -13 "$OUT/sealing-before.sha256" "$OUT/sealing-after.sha256" > "$OUT/sealing/new-files.sha256" 2>/dev/null || true
comm -23 "$OUT/sealing-before.sha256" "$OUT/sealing-after.sha256" > "$OUT/sealing/removed-files.sha256" 2>/dev/null || true
echo "new_sealing_files=$(wc -l < "$OUT/sealing/new-files.sha256") removed_sealing_files=$(wc -l < "$OUT/sealing/removed-files.sha256")"
: > "$OUT/sealing/new-contents.txt"
if [ -s "$OUT/sealing/new-files.sha256" ]; then
	awk '{print $2}' "$OUT/sealing/new-files.sha256" | while IFS= read -r f; do
		echo "--- $f ($(wc -c < "$f") B) ---" >> "$OUT/sealing/new-contents.txt"
		tr -d '\000' < "$f" | head -80 >> "$OUT/sealing/new-contents.txt"
	done
fi

echo "--- cleanup tracefs ---"
cleanup_trace
trap - EXIT INT TERM
echo "after cleanup: buffer_size_kb=$(cat "$T/buffer_size_kb") tracing_on=$(cat "$T/tracing_on") kprobe_bytes=$(wc -c < "$T/kprobe_events") uprobe_bytes=$(wc -c < "$T/uprobe_events")"
for e in $EVENTS; do printf '%s=%s ' "$e" "$(cat "$T/events/uprobes/$e/enable" 2>/dev/null)"; done; echo
echo "boot_id_end=$(cat /proc/sys/kernel/random/boot_id 2>&1)"
echo "=== cell-uprobe end $(date -u +%FT%TZ) ==="
