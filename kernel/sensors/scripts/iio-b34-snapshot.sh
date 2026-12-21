#!/bin/sh
# iio-b34-snapshot.sh — 设备侧 B34 现场快照：忙等时抓 /proc+gdb+strace(+gcore/perf)，崩后抓 journal/coredump 线索
# 用法：iio-b34-snapshot.sh <spin|manual|crash> [pid]
# 产物：$IIO_B34_STATE_DIR/events/<ts>-<mode>-<pid>/（末尾 DONE 标记；缺 DONE = 未完成）
# 纪律：只读观察；不 kill、不改 unit、不重启服务。gdb/strace/gcore 会短暂 ptrace 暂停目标（已在 meta 注明）。
set -u

MODE=${1:-manual}
PID=${2:-0}
STATE_DIR=${IIO_B34_STATE_DIR:-/var/lib/iio-b34}
PROC=${IIO_B34_PROC:-/proc}
GCORE=${IIO_B34_GCORE:-1}
TS=$(date +%Y%m%d-%H%M%S)
OUT="$STATE_DIR/events/${TS}-${MODE}-${PID}"
mkdir -p "$OUT/threads" || exit 1
exec 3>&1
exec >"$OUT/snapshot.log" 2>&1

say() { printf '%s\n' "$*"; }
have() { command -v "$1" >/dev/null 2>&1; }
free_kb_out() { df -Pk "$OUT" 2>/dev/null | awk 'NR==2 {print $4}' || echo 0; }
run() { # run <timeout> <outfile> <cmd...>
	_t=$1; _f=$2; shift 2
	timeout -k 3 "$_t" "$@" >"$_f" 2>&1
	printf 'rc=%s cmd=%s\n' "$?" "$*" >"$_f.rc"
}

say "== B34 snapshot mode=$MODE pid=$PID ts=$TS =="

# ---- 1. 基础元数据（即使工具缺失也保证有内容）----
{
	say "date=$(date -Is 2>/dev/null || date)"
	say "uptime=$(cat /proc/uptime 2>/dev/null)"
	say "boot_id=$(cat /proc/sys/kernel/random/boot_id 2>/dev/null)"
	say "uname=$(uname -a 2>/dev/null)"
	say "free_kb=$(free_kb_out)"
} >"$OUT/meta.txt"
say "# systemctl show iio-sensor-proxy.service" >>"$OUT/meta.txt"
timeout -k 3 10 systemctl show iio-sensor-proxy.service \
	-p Id -p ActiveState -p SubState -p Result -p MainPID -p ExecMainCode -p ExecMainStatus \
	-p ActiveEnterTimestamp -p ExecMainStartTimestamp -p NRestarts -p LimitCORE -p Type >>"$OUT/meta.txt" 2>&1 || true
say "# busctl props" >>"$OUT/meta.txt"
for p in HasAccelerometer HasAmbientLight HasProximity AccelerometerTilt; do
	printf '%s=' "$p" >>"$OUT/meta.txt"
	timeout -k 3 8 busctl --system get-property net.hadess.SensorProxy /net/hadess/SensorProxy \
		net.hadess.SensorProxy "$p" >>"$OUT/meta.txt" 2>&1 || say "(err)" >>"$OUT/meta.txt"
done
say "# packages" >>"$OUT/meta.txt"
(
	dpkg -s iio-sensor-proxy 2>/dev/null | grep -E '^(Package|Version|Architecture):'
	dpkg -s libssc2 2>/dev/null | grep -E '^(Package|Version|Architecture):'
) >>"$OUT/meta.txt" 2>&1 || true
timeout -k 3 8 sha256sum /usr/libexec/iio-sensor-proxy /usr/lib/aarch64-linux-gnu/libssc.so.2 2>/dev/null >>"$OUT/meta.txt" || true

# ---- 2. 日志/健康旁证 ----
timeout -k 3 15 journalctl -b -u iio-sensor-proxy.service --no-pager -n 300 >"$OUT/journal-unit.txt" 2>&1 || true
timeout -k 3 15 journalctl -k -b --no-pager -n 150 >"$OUT/journal-kernel.txt" 2>&1 || true
timeout -k 3 10 dmesg 2>/dev/null | tail -80 >"$OUT/dmesg-tail.txt" 2>&1 || true
timeout -k 3 10 ps -eo pid,ppid,etimes,pcpu,time,comm,args >"$OUT/ps.txt" 2>&1 || true
timeout -k 3 8 ssccli --sensor accelerometer >"$OUT/ssccli-accel.txt" 2>&1 || true
timeout -k 3 8 ls -laR /var/lib/hexagonrpc >"$OUT/overlay.txt" 2>&1 || true

# ---- 3. 目标进程 /proc（活进程时）----
if [ "$PID" -gt 0 ] 2>/dev/null && [ -d "$PROC/$PID" ]; then
	for f in stat status limits maps smaps_rollup stack wchan io cgroup cmdline; do
		[ -r "$PROC/$PID/$f" ] && cp "$PROC/$PID/$f" "$OUT/proc-$f" 2>/dev/null || true
	done
	[ -d "$PROC/$PID/fd" ] && timeout -k 2 5 ls -l "$PROC/$PID/fd" >"$OUT/proc-fd.txt" 2>&1 || true
	for t in "$PROC/$PID"/task/*; do
		[ -d "$t" ] || continue
		tid=${t##*/}
		{
			say "## task $tid"
			for f in stat status wchan stack comm; do
				[ -r "$t/$f" ] && { say "--- $f"; cat "$t/$f" 2>/dev/null; }
			done
		} >"$OUT/threads/$tid.txt" 2>&1 || true
	done
	say "threads=$(ls -1 "$OUT/threads" 2>/dev/null | wc -l | tr -d ' ') proc_dump=yes" >>"$OUT/meta.txt"
else
	say "proc_dump=no (pid not alive or absent)" >>"$OUT/meta.txt"
fi

# ---- 4. 活进程忙等现场（仅 spin/manual）----
if [ "$MODE" != "crash" ] && [ "$PID" -gt 0 ] 2>/dev/null && [ -d "$PROC/$PID" ]; then
	if have strace; then
		run 8 "$OUT/strace-summary.txt" strace -f -c -p "$PID" -qq -w -S calls
		say "strace=$(cat "$OUT/strace-summary.txt.rc")" >>"$OUT/meta.txt"
	else
		say "strace=absent" >>"$OUT/meta.txt"
	fi
	if have gdb; then
		run 25 "$OUT/gdb-bt.txt" gdb -batch -p "$PID" \
			-ex "set pagination off" -ex "info threads" -ex "thread apply all bt full" -ex "detach"
		say "gdb=$(cat "$OUT/gdb-bt.txt.rc")" >>"$OUT/meta.txt"
		# gcore：RSS ~18 MB 时通常几十 MB；剩余 ≥1 GiB 且允许时才打
		if [ "$GCORE" = 1 ] && [ "$(free_kb_out)" -ge 1048576 ] 2>/dev/null; then
			run 40 "$OUT/gcore.log" gdb -batch -p "$PID" \
				-ex "set pagination off" -ex "gcore $OUT/live.core" -ex "detach"
			if [ -s "$OUT/live.core" ]; then
				say "gcore=$OUT/live.core bytes=$(stat -c %s "$OUT/live.core" 2>/dev/null || echo 0)" >>"$OUT/meta.txt"
			else
				say "gcore=failed" >>"$OUT/meta.txt"
			fi
		else
			say "gcore=skipped (disabled or free<1GiB)" >>"$OUT/meta.txt"
		fi
	else
		say "gdb=absent" >>"$OUT/meta.txt"
	fi
	if have perf; then
		run 10 "$OUT/perf.log" perf record -e cpu-clock -F 199 -g -p "$PID" -o "$OUT/perf.data" -- sleep 5
		if [ -s "$OUT/perf.data" ]; then
			timeout -k 3 12 perf report -i "$OUT/perf.data" --stdio --no-children --percent-limit 0.5 >"$OUT/perf-report.txt" 2>&1 || true
			say "perf=ok" >>"$OUT/meta.txt"
		else
			say "perf=failed $(cat "$OUT/perf.log.rc" 2>/dev/null)" >>"$OUT/meta.txt"
		fi
	else
		say "perf=absent" >>"$OUT/meta.txt"
	fi
fi

# ---- 5. coredump 线索 ----
if have coredumpctl; then
	timeout -k 3 10 coredumpctl list --no-pager --no-legend >"$OUT/coredump-list.txt" 2>&1 || true
	timeout -k 3 15 coredumpctl info --no-pager iio-sensor-proxy >"$OUT/coredump-info.txt" 2>&1 || true
else
	say "coredumpctl=absent" >"$OUT/coredump-list.txt"
fi
ls -la /var/lib/systemd/coredump >"$OUT/coredump-dir.txt" 2>&1 || true

say "snapshot_dir=$OUT"
date -Is >"$OUT/DONE" 2>/dev/null || date >"$OUT/DONE"
printf '%s\n' "$OUT" >&3
exit 0
