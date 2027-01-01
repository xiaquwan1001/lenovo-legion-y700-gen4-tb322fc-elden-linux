#!/bin/sh
# cell-uprobe-b63.sh — tablet host-side (root) runtime capture for the AppSealing 1.122
# libcovault-appsec.so ErrCode 20063 decision block (0x988c4..0x98e18), executed while the
# E8-F v3 pair is deployed so the cell skips 20059 and enters the 20063 block.
# Zero write wrt config: only temporary tracefs uprobes on internal .so addresses +
# one baseline launch. Never writes/deletes .sealing_reports (read-only hashes/copies).
# usage: sh cell-uprobe-b63.sh <OUT_DIR> [TAG]
set -u
OUT=${1:?outdir}; TAG=${2:-b63}
ADB="adb -s 10.177.0.2:5555"
PKG=com.ProjectMoon.LimbusCompany
APPDATA=/var/lib/droidloom/users/1001/data/data/data/$PKG
T=/sys/kernel/tracing
COV_SHA=ddc0a18a4d33e0de4a287fa2a2fce9359ac8de767cb36cbc2b522ac6e819f2a4
mkdir -p "$OUT" "$OUT/sealing" "$OUT/sealing/files" "$OUT/logcat" "$OUT/baseline"
LOG="$OUT/cell-uprobe-b63-$TAG.log"
exec > "$LOG" 2>&1

B0=$(cat "$T/buffer_size_kb" | awk '{print $1}')
T0=$(cat "$T/tracing_on" 2>/dev/null || echo 1)
K0=$(wc -c < "$T/kprobe_events" 2>/dev/null || echo 0)
U0=$(wc -c < "$T/uprobe_events" 2>/dev/null || echo 0)

# 14 internal instruction-boundary addresses (verified via objdump on the host):
#  0x98078 b63_branch   (cbz w23,0x988c4 — 20063 block guard; w23 = latch[+44]&0x10)
#  0x988c4 b63_enter    (block entry; w23==0 -> enter)
#  0x988ec b63_g12pass  (both globals > 29 passed)
#  0x989e8 b63_cpuabi   (ENV_CPU_ABI gate passed)
#  0x98a04 b63_state    (state[2050]!=1 passed, entering ALL_DEVICE table)
#  0x9f0a4 b63_nl_socket(netlink probe body entry; before f(16,3,0))
#  0x9f0dc b63_nl_cmn   (cmn w0,#-1 after the socket-shaped call returns)
#  0x9f0e4 b63_nl_sockok(socket != -1 -> continue)
#  0x98c4c b63_send_ret (cmp x23,#20 after send/close)
#  0x98c50 b63_sendne   (b.ne 0x98e18 — send != 20 -> skip)
#  0x98c54 b63_send20   (send returned 20)
#  0x98ca8 b63_gate628  (+628 non-zero -> enter report)
#  0x98d04 b63_emit     (ErrCode 20063 emission, mov w2,#0x4e5f)
#  0x98e18 b63_exit     (any skip / block end)
EVENTS="b63_branch b63_enter b63_g12pass b63_g24 b63_g20 b63_cpuabi b63_state \
b63_tbl b63_entry b63_nl_socket b63_nl_cmn b63_nl_sockok b63_send_ret b63_sendne b63_send20 \
b63_gate628 b63_emit b63_exit b63_v34"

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

echo "=== cell-uprobe-b63 ($TAG) start $(date -u +%FT%TZ) ==="
echo "boot_id_start=$(cat /proc/sys/kernel/random/boot_id 2>&1)"
echo "uname=$(uname -a 2>&1)"
echo "droidloomctl=$(timeout -k 5 60 droidloomctl status 2>&1 | tr '\n' ' ')"
echo "usr_bin_shas:"; sha256sum /usr/bin/droidloom-supervisor /usr/bin/droidloomd /usr/bin/droidloom-wayland 2>&1
echo "adb_devices=$($ADB devices 2>&1 | tr '\n' ' ')"
echo "trace_root=$T buffer_before=$B0 tracing_on_before=$T0 kprobe_before_bytes=$K0 uprobe_before_bytes=$U0"

CELL_PID=""
for p in $(ps -eo pid=,comm= 2>/dev/null | awk '$2=="init" && $1 != 1 {print $1}' | sort -rn); do
	if [ -f "/proc/$p/root/apex/com.android.runtime/lib64/bionic/libdl.so" ]; then
		CELL_PID=$p
		break
	fi
done
if [ -z "$CELL_PID" ]; then
	echo "CELL_INIT_MISSING"
	exit 3
fi
COV=""
for c in /proc/$CELL_PID/root/data/app/*/$PKG-*/lib/arm64/libcovault-appsec.so; do
	[ -f "$c" ] && COV=$c
done
if [ -z "$COV" ]; then
	echo "COV_MISSING"
	exit 3
fi
COV_SHA_ACT=$(sha256sum "$COV" 2>&1 | awk '{print $1}')
echo "cell_init_pid=$CELL_PID cov_path=$COV cov_inode=$(stat -c %i "$COV" 2>&1) cov_size=$(stat -c %s "$COV" 2>&1) cov_sha256=$COV_SHA_ACT expect=$COV_SHA"
if [ "$COV_SHA_ACT" != "$COV_SHA" ]; then
	echo "COV_SHA_MISMATCH"
	exit 3
fi

echo "--- package ---"
$ADB shell "dumpsys package $PKG | grep -E 'versionName|versionCode|primaryCpuAbi|codePath'" 2>&1 | head -10
comp=$($ADB shell "cmd package resolve-activity --brief $PKG" 2>/dev/null | tail -1 | tr -d '\r')
echo "component=$comp"

echo "--- sealing dir before ---"
find "$APPDATA/.sealing_reports" -type f -exec sha256sum {} \; 2>&1 | sort -k2 > "$OUT/baseline/sealing-before.sha256"
find "$APPDATA/.sealing_reports" -type f -printf '%p\t%s\t%TY-%Tm-%TdT%TH:%TM:%TS\n' 2>/dev/null | sort > "$OUT/baseline/sealing-files-before.tsv"
echo "sealing_files_before=$(wc -l < "$OUT/baseline/sealing-before.sha256")"
cat "$OUT/baseline/sealing-before.sha256"

# fresh trace config
echo 0 > "$T/tracing_on"
echo > "$T/uprobe_events"
echo > "$T/kprobe_events"
echo > "$T/trace"
echo 16384 > "$T/buffer_size_kb"
for probe in \
	"p:b63_branch $COV:0x98078" \
	"p:b63_enter $COV:0x988c4" \
	"p:b63_g12pass $COV:0x988ec" \
	"p:b63_g24 $COV:0x988d0 v24=+0(%x0):s32" \
	"p:b63_g20 $COV:0x988e4 v20=+0(%x0):s32" \
	"p:b63_cpuabi $COV:0x989e8" \
	"p:b63_state $COV:0x98a04" \
	"p:b63_tbl $COV:0x98a58 x26=%x26 begin=+96(%x26):x64 end=+104(%x26):x64" \
	"p:b63_entry $COV:0x98ac4 name=+0(%x0):string v8=%x7:u32 v12=%x6:u32 model=+0(%x20):string" \
	"p:b63_nl_socket $COV:0x9f0a4" \
	"p:b63_nl_cmn $COV:0x9f0dc" \
	"p:b63_nl_sockok $COV:0x9f0e4" \
	"p:b63_send_ret $COV:0x98c4c" \
	"p:b63_sendne $COV:0x98c50" \
	"p:b63_send20 $COV:0x98c54" \
	"p:b63_gate628 $COV:0x98ca8" \
	"p:b63_emit $COV:0x98d04" \
	"p:b63_exit $COV:0x98e18" \
	"p:b63_v34 $COV:0x94fa0 v34=+0(%x0):s32"; do
	printf '%s\n' "$probe" >> "$T/uprobe_events" || echo "UPROBE_ADD_FAIL $probe"
done
echo "--- uprobe_events ---"
cat "$T/uprobe_events"
cat "$T/uprobe_events" > "$OUT/uprobe-events.txt"
ADDED=$(grep -c '^p:' "$T/uprobe_events" 2>/dev/null)
echo "uprobe_added_count=$ADDED expected=19"
for e in $EVENTS; do
	echo 1 > "$T/events/uprobes/$e/enable" || echo "ENABLE_FAIL $e"
done
echo 1 > "$T/tracing_on"

# No self-trigger possible without an app process (probes are internal .so addresses);
# the baseline launch itself is the trigger and must hit the branch events.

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
head -15 "$OUT/trace-raw.txt"

echo "--- event counts ---"
: > "$OUT/event-counts.txt"
for e in $EVENTS; do
	c=$(grep -ac "$e:" "$OUT/trace-raw.txt")
	echo "$e=$c" | tee -a "$OUT/event-counts.txt"
done
echo "events_total=$(grep -acE 'b63_(branch|enter|g12pass|g24|g20|cpuabi|state|tbl|entry|nl_socket|nl_cmn|nl_sockok|send_ret|sendne|send20|gate628|emit|exit|v34):' "$OUT/trace-raw.txt")"

$ADB logcat -d -v threadtime > "$OUT/logcat/logcat-dump.txt" 2>&1
grep -aE 'AppSealing|Kill Process|Root_Detection|ErrCode|20059|20063|Process: Sending signal|has died|Zygote.*exited|Start proc .*LimbusCompany' "$OUT/logcat/logcat-dump.txt" | head -200 > "$OUT/logcat/appsealing-extract.txt" 2>&1
{
	echo "appsealing_lines=$(grep -ac 'AppSealing' "$OUT/logcat/logcat-dump.txt")"
	echo "kill_process_lines=$(grep -ac 'Kill Process' "$OUT/logcat/logcat-dump.txt")"
	echo "kill_20059_lines=$(grep -acE 'Kill Process.*20059|20059.*Kill Process' "$OUT/logcat/logcat-dump.txt")"
	echo "kill_20063_lines=$(grep -acE 'Kill Process.*20063|20063.*Kill Process' "$OUT/logcat/logcat-dump.txt")"
	echo "limbus_died_lines=$(grep -ac 'com.ProjectMoon.LimbusCompany.*has died' "$OUT/logcat/logcat-dump.txt")"
} >> "$OUT/logcat/appsealing-extract.txt"

echo "--- sealing dir after ---"
find "$APPDATA/.sealing_reports" -type f -exec sha256sum {} \; 2>&1 | sort -k2 > "$OUT/sealing/sealing-after.sha256"
cut -d' ' -f3- "$OUT/baseline/sealing-before.sha256" | sort > "$OUT/sealing/before.paths"
cut -d' ' -f3- "$OUT/sealing/sealing-after.sha256" | sort > "$OUT/sealing/after.paths"
comm -13 "$OUT/sealing/before.paths" "$OUT/sealing/after.paths" > "$OUT/sealing/new-paths.txt"
comm -23 "$OUT/sealing/before.paths" "$OUT/sealing/after.paths" > "$OUT/sealing/removed-paths.txt"
echo "new_sealing_files=$(grep -c . "$OUT/sealing/new-paths.txt") removed_sealing_files=$(grep -c . "$OUT/sealing/removed-paths.txt")"
diff "$OUT/baseline/sealing-before.sha256" "$OUT/sealing/sealing-after.sha256" | grep '^[<>]' | head -20 || true
# read-only copies of the NEW files only (App-created this launch)
while IFS= read -r f; do
	[ -n "$f" ] || continue
	[ -f "$f" ] || continue
	mkdir -p "$OUT/sealing/files/$(dirname "$f")"
	cp -p "$f" "$OUT/sealing/files/$f"
done < "$OUT/sealing/new-paths.txt"
echo "copied_new_sealing_files=$(find "$OUT/sealing/files" -type f 2>/dev/null | wc -l)"

{
	echo "--- hkr/ro fields of NEW sealing files (read-only) ---"
	while IFS= read -r f; do
		[ -n "$f" ] || continue
		[ -f "$f" ] || continue
		case "$f" in
		*.hkr|*.ro|*.so.hkr)
			echo "== $(basename "$f") size=$(wc -c < "$f") sha=$(sha256sum "$f" | cut -c1-64)"
			tr -d '\000' < "$f" | grep -aE 'Root_Detection|ErrCode|hackingDetected|KERNEL_VER|Emulator_Detection' || true
			;;
		*.str)
			echo "== $(basename "$f") size=$(wc -c < "$f") sha=$(sha256sum "$f" | cut -c1-64)"
			tr -d '\000' < "$f" | head -20 || true
			;;
		esac
	done < "$OUT/sealing/new-paths.txt"
} > "$OUT/baseline/hkr-ro-fields.txt" 2>&1
cat "$OUT/baseline/hkr-ro-fields.txt"

echo "--- cleanup tracefs ---"
cleanup_trace
trap - EXIT INT TERM
echo "after cleanup: buffer_size_kb=$(cat "$T/buffer_size_kb") tracing_on=$(cat "$T/tracing_on") kprobe_bytes=$(wc -c < "$T/kprobe_events") uprobe_bytes=$(wc -c < "$T/uprobe_events")"
for e in $EVENTS; do printf '%s=%s ' "$e" "$(cat "$T/events/uprobes/$e/enable" 2>/dev/null)"; done; echo
echo "uprobe_dirs=$(ls "$T/events/uprobes" 2>/dev/null | wc -l) kprobe_dirs=$(ls "$T/events/kprobes" 2>/dev/null | wc -l)"

{
	echo "=== summary $TAG ==="
	echo "tag=$TAG"
	echo "utc_done=$(date -u +%FT%TZ)"
	echo "am_rc=$(grep -o 'am_rc=[0-9]*' "$OUT/am-start.txt" 2>/dev/null | tail -1)"
	echo "uprobe_added_count=$ADDED expected=19"
	grep -E '^(t0_utc|first_seen_ms|dead_ms|loop_end_ms|alive_at_end|monitor_timeout_ms)' "$OUT/launch.txt"
	echo "trace_lines=$(wc -l < "$OUT/trace-raw.txt") trace_bytes=$(wc -c < "$OUT/trace-raw.txt")"
	cat "$OUT/event-counts.txt"
	grep -E 'appsealing_lines|kill_process_lines|kill_20059_lines|kill_20063_lines|limbus_died_lines' "$OUT/logcat/appsealing-extract.txt" 2>/dev/null
	echo "new_sealing_files=$(grep -c . "$OUT/sealing/new-paths.txt")"
	echo "removed_sealing_files=$(grep -c . "$OUT/sealing/removed-paths.txt")"
	echo "boot_id_end=$(cat /proc/sys/kernel/random/boot_id 2>&1)"
	cat "$OUT/baseline/hkr-ro-fields.txt" 2>/dev/null
} > "$OUT/summary.txt" 2>&1
cat "$OUT/summary.txt"
echo "=== cell-uprobe-b63 ($TAG) end $(date -u +%FT%TZ) ==="
