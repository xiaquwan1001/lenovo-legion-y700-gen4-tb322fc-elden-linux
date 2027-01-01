#!/system/bin/sh
# zuxos-b63-probe.sh — ZUXOS (slot a, rooted) device-side tracefs uprobe capture for the
# AppSealing 1.122 libcovault-appsec.so ErrCode 20063 decision block (0x988c4..0x98e18).
# Zero write wrt system config: only /data/local/tmp/zuxos-b63* temp output + temporary
# tracefs uprobes (restored by `finish`). Never writes/deletes .sealing_reports (read-only
# sha256 listings only). Must run as root (`su -c "sh ..."`).
#
# usage: sh zuxos-b63-probe.sh setup  <LIBPATH> <OUTDIR> [probe:1|0]
#        sh zuxos-b63-probe.sh finish <OUTDIR>
set -u
MODE=${1:?mode setup|finish}; shift || true
COV_SHA=ddc0a18a4d33e0de4a287fa2a2fce9359ac8de767cb36cbc2b522ac6e819f2a4
PKG=com.ProjectMoon.LimbusCompany
APPDATA=/data/data/$PKG
EVENTS="b63_branch b63_enter b63_g12pass b63_cpuabi b63_state \
b63_nl_socket b63_nl_cmn b63_nl_sockok b63_send_ret b63_sendne b63_send20 \
b63_gate628 b63_emit b63_exit"

find_trace() {
	T=""
	for c in /sys/kernel/tracing /sys/kernel/debug/tracing; do
		if [ -e "$c/uprobe_events" ]; then T=$c; break; fi
	done
}

trace_state() {
	echo "path=$T uprobe_events=$(wc -c < "$T/uprobe_events" 2>/dev/null || echo NA) kprobe_events=$(wc -c < "$T/kprobe_events" 2>/dev/null || echo NA) buffer_size_kb=$(cat "$T/buffer_size_kb" 2>/dev/null | awk '{print $1}') tracing_on=$(cat "$T/tracing_on" 2>/dev/null) trace_bytes=$(wc -c < "$T/trace" 2>/dev/null || echo NA) uprobe_dirs=$(ls "$T/events/uprobes" 2>/dev/null | wc -l) kprobe_dirs=$(ls "$T/events/kprobes" 2>/dev/null | wc -l)"
}

sealing_list() { # <outfile>
	fout=$1
	if [ -d "$APPDATA/.sealing_reports" ]; then
		find "$APPDATA/.sealing_reports" -type f -exec sha256sum {} \; 2>&1 | sort -k2 > "$fout"
		find "$APPDATA/.sealing_reports" -type f -printf '%p\t%s\n' 2>/dev/null | sort > "$fout.sizes"
	else
		echo "__sealing_reports_missing__" > "$fout"
		echo "__sealing_reports_missing__" > "$fout.sizes"
	fi
}

case "$MODE" in
setup)
	LIB=${1:?libpath}; OUTDIR=${2:?outdir}; PROBE=${3:-1}
	mkdir -p "$OUTDIR"
	exec > "$OUTDIR/zuxos-b63-setup.log" 2>&1
	echo "=== zuxos-b63-probe setup start $(date -u +%FT%TZ) ==="
	echo "id=$(id 2>&1 | tr '\n' ' ')"
	echo "boot_id=$(cat /proc/sys/kernel/random/boot_id 2>&1)"
	echo "uname=$(uname -a 2>&1)"
	echo "getenforce=$(getenforce 2>&1)"
	echo "selinux_enforce=$(cat /sys/fs/selinux/enforce 2>&1)"
	echo "lib=$LIB expected_sha=$COV_SHA"
	if [ -f "$LIB" ]; then
		echo "lib_sha256=$(sha256sum "$LIB" 2>&1 | awk '{print $1}') lib_size=$(wc -c < "$LIB" 2>&1) lib_inode=$(stat -c %i "$LIB" 2>&1)"
	else
		echo "LIB_MISSING $LIB"
	fi
	echo "--- trace dirs ---"
	ls -ld /sys/kernel/tracing /sys/kernel/debug/tracing 2>&1
	ls -l /sys/kernel/tracing/uprobe_events /sys/kernel/debug/tracing/uprobe_events 2>&1
	find_trace
	echo "trace_path=${T:-NONE}"
	if [ -n "$T" ]; then
		echo "pre: $(trace_state)"
		echo "$(cat "$T/buffer_size_kb" 2>/dev/null | awk '{print $1}')" > "$OUTDIR/pre-buffer_size_kb"
		echo "$(cat "$T/tracing_on" 2>/dev/null || echo 1)" > "$OUTDIR/pre-tracing_on"
	else
		echo "trace_state=UNAVAILABLE"
		echo "7" > "$OUTDIR/pre-buffer_size_kb"
		echo "1" > "$OUTDIR/pre-tracing_on"
	fi
	echo "--- sealing before (read-only) ---"
	sealing_list "$OUTDIR/sealing-before.sha256"
	echo "sealing_files_before=$(grep -c . "$OUTDIR/sealing-before.sha256")"
	cat "$OUTDIR/sealing-before.sha256"

	if [ -z "$T" ] || [ "$PROBE" != 1 ]; then
		echo "UPROBE_SKIP reason=$( [ -z "$T" ] && echo tracefs_unavailable || echo probe_disabled )"
		echo "0" > "$OUTDIR/uprobe-added-count.txt"
		chmod -R a+rX "$OUTDIR" 2>/dev/null || true
		echo "=== zuxos-b63-probe setup end (skipped) ==="
		exit 0
	fi
	LIB_SHA=$(sha256sum "$LIB" 2>/dev/null | awk '{print $1}')
	if [ "$LIB_SHA" != "$COV_SHA" ]; then
		echo "UPROBE_SKIP reason=sha_mismatch act=$LIB_SHA expect=$COV_SHA"
		echo "0" > "$OUTDIR/uprobe-added-count.txt"
		chmod -R a+rX "$OUTDIR" 2>/dev/null || true
		echo "=== zuxos-b63-probe setup end (sha mismatch) ==="
		exit 0
	fi

	echo 0 > "$T/tracing_on" 2>/dev/null || echo "TRACING_OFF_FAIL"
	echo > "$T/uprobe_events" 2>/dev/null || echo "UPROBE_CLEAR_FAIL"
	echo > "$T/trace" 2>/dev/null || echo "TRACE_CLEAR_FAIL"
	echo 16384 > "$T/buffer_size_kb" 2>/dev/null || echo "BUFFER_SET_FAIL"
	: > "$OUTDIR/uprobe-add-fail.txt"
	for probe in \
		"p:b63_branch $LIB:0x98078" \
		"p:b63_enter $LIB:0x988c4" \
		"p:b63_g12pass $LIB:0x988ec" \
		"p:b63_cpuabi $LIB:0x989e8" \
		"p:b63_state $LIB:0x98a04" \
		"p:b63_nl_socket $LIB:0x9f0a4" \
		"p:b63_nl_cmn $LIB:0x9f0dc" \
		"p:b63_nl_sockok $LIB:0x9f0e4" \
		"p:b63_send_ret $LIB:0x98c4c" \
		"p:b63_sendne $LIB:0x98c50" \
		"p:b63_send20 $LIB:0x98c54" \
		"p:b63_gate628 $LIB:0x98ca8" \
		"p:b63_emit $LIB:0x98d04" \
		"p:b63_exit $LIB:0x98e18"; do
		if printf '%s\n' "$probe" >> "$T/uprobe_events" 2>/dev/null; then
			:
		else
			echo "$probe" | tee -a "$OUTDIR/uprobe-add-fail.txt"
		fi
	done
	cat "$T/uprobe_events" > "$OUTDIR/uprobe-events.txt" 2>&1
	cat "$T/uprobe_events" 2>&1
	ADDED=$(grep -c '^p:' "$T/uprobe_events" 2>/dev/null)
	[ -n "$ADDED" ] || ADDED=0
	echo "$ADDED" > "$OUTDIR/uprobe-added-count.txt"
	echo "uprobe_added_count=$ADDED expected=14 add_fail_lines=$(grep -c . "$OUTDIR/uprobe-add-fail.txt")"
	: > "$OUTDIR/uprobe-enable-fail.txt"
	for e in $EVENTS; do
		if [ -d "$T/events/uprobes/$e" ]; then
			echo 1 > "$T/events/uprobes/$e/enable" 2>/dev/null || echo "$e" >> "$OUTDIR/uprobe-enable-fail.txt"
		else
			echo "$e" >> "$OUTDIR/uprobe-enable-fail.txt"
		fi
	done
	echo "uprobe_enable_fail_lines=$(grep -c . "$OUTDIR/uprobe-enable-fail.txt")"
	echo 1 > "$T/tracing_on" 2>/dev/null || echo "TRACING_ON_FAIL"
	echo "post_setup: $(trace_state)"
	echo "=== zuxos-b63-probe setup end $(date -u +%FT%TZ) ==="
	chmod -R a+rX "$OUTDIR" 2>/dev/null || true
	;;
finish)
	OUTDIR=${1:?outdir}
	exec > "$OUTDIR/zuxos-b63-finish.log" 2>&1
	echo "=== zuxos-b63-probe finish start $(date -u +%FT%TZ) ==="
	echo "boot_id=$(cat /proc/sys/kernel/random/boot_id 2>&1)"
	find_trace
	ADDED=$(cat "$OUTDIR/uprobe-added-count.txt" 2>/dev/null || echo 0)
	echo "uprobe_added_count=$ADDED"
	if [ -n "$T" ] && [ "${ADDED:-0}" != 0 ]; then
		echo 0 > "$T/tracing_on" 2>/dev/null || true
		for e in $EVENTS; do
			echo 0 > "$T/events/uprobes/$e/enable" 2>/dev/null || true
		done
		cat "$T/trace" > "$OUTDIR/trace-raw.txt" 2>&1
		echo "trace_lines=$(wc -l < "$OUTDIR/trace-raw.txt") trace_bytes=$(wc -c < "$OUTDIR/trace-raw.txt")"
		head -20 "$OUTDIR/trace-raw.txt"
		: > "$OUTDIR/event-counts.txt"
		for e in $EVENTS; do
			c=$(grep -c "$e:" "$OUTDIR/trace-raw.txt" 2>/dev/null)
			[ -n "$c" ] || c=0
			echo "$e=$c" | tee -a "$OUTDIR/event-counts.txt"
		done
		echo "events_total=$(grep -cE 'b63_(branch|enter|g12pass|cpuabi|state|nl_socket|nl_cmn|nl_sockok|send_ret|sendne|send20|gate628|emit|exit):' "$OUTDIR/trace-raw.txt" 2>/dev/null)"
	else
		echo "NO_TRACE_CAPTURED (uprobe_added_count=$ADDED trace_path=${T:-NONE})" > "$OUTDIR/trace-raw.txt"
		echo "trace_lines=0 trace_bytes=0"
		: > "$OUTDIR/event-counts.txt"
		for e in $EVENTS; do echo "$e=NA" >> "$OUTDIR/event-counts.txt"; done
	fi
	echo "--- tracefs restore ---"
	if [ -n "$T" ]; then
		echo 0 > "$T/tracing_on" 2>/dev/null || true
		for e in $EVENTS; do echo 0 > "$T/events/uprobes/$e/enable" 2>/dev/null || true; done
		echo > "$T/uprobe_events" 2>/dev/null || echo "UPROBE_RESTORE_FAIL"
		echo > "$T/trace" 2>/dev/null || true
		B0=$(cat "$OUTDIR/pre-buffer_size_kb" 2>/dev/null || echo 7)
		T0=$(cat "$OUTDIR/pre-tracing_on" 2>/dev/null || echo 1)
		echo "$B0" > "$T/buffer_size_kb" 2>/dev/null || true
		echo "$T0" > "$T/tracing_on" 2>/dev/null || true
		echo "after_cleanup: $(trace_state)"
	else
		echo "trace_path=NONE (nothing to restore)"
	fi
	echo "--- dmesg avc/netlink ---"
	dmesg 2>&1 | grep -iE 'avc.*(netlink|socket)|netlink' | tail -100 > "$OUTDIR/avc-netlink.txt" 2>&1
	dmesg 2>&1 | grep -i 'avc' | tail -200 > "$OUTDIR/avc-all.txt" 2>&1
	dmesg 2>&1 | tail -50 > "$OUTDIR/dmesg-tail.txt" 2>&1
	echo "avc_netlink_lines=$(grep -c . "$OUTDIR/avc-netlink.txt") avc_all_lines=$(grep -c . "$OUTDIR/avc-all.txt")"
	cat "$OUTDIR/avc-netlink.txt"
	echo "--- logcat avc grep (device side) ---"
	logcat -d -v threadtime 2>&1 | grep -iE 'avc: *denied|netlink' | tail -200 > "$OUTDIR/logcat-avc.txt" 2>&1
	echo "logcat_avc_lines=$(grep -c . "$OUTDIR/logcat-avc.txt")"
	cat "$OUTDIR/logcat-avc.txt"
	echo "--- sealing after (read-only) ---"
	sealing_list "$OUTDIR/sealing-after.sha256"
	echo "sealing_files_after=$(grep -c . "$OUTDIR/sealing-after.sha256")"
	cut -d' ' -f3- "$OUTDIR/sealing-before.sha256" | sort > "$OUTDIR/sealing-before.paths"
	cut -d' ' -f3- "$OUTDIR/sealing-after.sha256" | sort > "$OUTDIR/sealing-after.paths"
	comm -13 "$OUTDIR/sealing-before.paths" "$OUTDIR/sealing-after.paths" > "$OUTDIR/sealing-new-paths.txt" 2>/dev/null || true
	comm -23 "$OUTDIR/sealing-before.paths" "$OUTDIR/sealing-after.paths" > "$OUTDIR/sealing-removed-paths.txt" 2>/dev/null || true
	echo "new_sealing_files=$(grep -c . "$OUTDIR/sealing-new-paths.txt" 2>/dev/null || echo 0) removed_sealing_files=$(grep -c . "$OUTDIR/sealing-removed-paths.txt" 2>/dev/null || echo 0)"
	cat "$OUTDIR/sealing-new-paths.txt" 2>/dev/null
	diff "$OUTDIR/sealing-before.sha256" "$OUTDIR/sealing-after.sha256" 2>/dev/null | grep '^[<>]' | head -20 || true
	echo "=== zuxos-b63-probe finish end $(date -u +%FT%TZ) ==="
	chmod -R a+rX "$OUTDIR" 2>/dev/null || true
	;;
*)
	echo "unknown mode $MODE" >&2; exit 2;;
esac
