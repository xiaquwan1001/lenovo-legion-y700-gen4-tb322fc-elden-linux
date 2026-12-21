#!/bin/sh
# iio-b34-monitor.sh — 设备侧 B34 采样器：抓 iio-sensor-proxy 单核满载（疑似忙等）/崩后现场
# 设计：由 systemd timer 每 10 s 调 `--once`；只读 /proc 与 systemctl，不重启也不改服务单元。
# 判据：瞬时 CPU 占比 ≥ HIGH_PCT 连续 HIGH_STREAK 次，或新 pid 生命周期均值 ≥ HIGH_PCT（≥30 s）⇒ 调 snapshot。
# 环境（测试接缝）：IIO_B34_STATE_DIR / IIO_B34_UNIT / IIO_B34_PROC / IIO_B34_SNAPSHOT / IIO_B34_NOW
set -u

STATE_DIR=${IIO_B34_STATE_DIR:-/var/lib/iio-b34}
UNIT=${IIO_B34_UNIT:-iio-sensor-proxy.service}
PROC=${IIO_B34_PROC:-/proc}
SNAPSHOT=${IIO_B34_SNAPSHOT:-/usr/local/sbin/iio-b34-snapshot}
HIGH_PCT=${IIO_B34_HIGH_PCT:-70}
HIGH_STREAK=${IIO_B34_HIGH_STREAK:-3}
COOLDOWN=${IIO_B34_COOLDOWN:-600}
MAX_EVENTS=${IIO_B34_MAX_EVENTS:-30}
HEARTBEAT_EVERY=${IIO_B34_HEARTBEAT_EVERY:-60}
MIN_FREE_KB=${IIO_B34_MIN_FREE_KB:-524288}
HZ=${IIO_B34_HZ:-$(getconf CLK_TCK 2>/dev/null || echo 100)}

STATE_FILE="$STATE_DIR/state"
LOG_FILE="$STATE_DIR/monitor.log"
EVENTS_DIR="$STATE_DIR/events"
ONCE=0

[ "${1:-}" = "--once" ] && ONCE=1
if [ "${1:-}" = "-h" ] || [ "${1:-}" = "--help" ]; then
	sed -n '2,9p' "$0" | sed 's/^# \{0,1\}//'
	exit 0
fi

[ "$STATE_DIR" != "$PROC" ] || { echo "iio-b34-monitor: STATE_DIR 与 PROC 不能相同" >&2; exit 2; }
mkdir -p "$STATE_DIR" "$EVENTS_DIR" || exit 1

now() { if [ -n "${IIO_B34_NOW:-}" ]; then printf '%s' "$IIO_B34_NOW"; else date +%s; fi; }
log() { printf '%s %s\n' "$(now)" "$*" >>"$LOG_FILE"; }

# 读 /proc/<pid>/stat 的 utime+stime 与 starttime（字段 14/15/22；去掉 "pid (comm) " 后为 12/13/20）
proc_ticks() { # <statfile> → "ticks starttime"
	[ -f "$1" ] || return 1
	sed 's/^.*) //' "$1" 2>/dev/null | awk '{ if (NF < 20) exit 1; print $12 + $13, $20 }'
}

uptime_s() {
	if [ -f "$PROC/uptime" ]; then awk '{print int($1)}' "$PROC/uptime" 2>/dev/null && return 0; fi
	awk '{print int($1)}' /proc/uptime 2>/dev/null || echo 0
}

free_kb() {
	df -Pk "$STATE_DIR" 2>/dev/null | awk 'NR==2 {print $4}' || echo 0
}

# --- state 读取（key=value 平文件）---
prev_pid=0 prev_ticks=0 prev_time=0 streak=0 last_capture=0 last_hb=0 last_state=""
[ -f "$STATE_FILE" ] && { . "$STATE_FILE" 2>/dev/null || true; }

T=$(now)
pid=$(systemctl show -p MainPID --value "$UNIT" 2>/dev/null | tr -cd '0-9')
[ -n "$pid" ] || pid=0
state=$(systemctl is-active "$UNIT" 2>/dev/null || true)
[ -n "$state" ] || state=unknown

util_pct=0
sampled=0
if [ "$pid" -gt 0 ] 2>/dev/null; then
	pair=$(proc_ticks "$PROC/$pid/stat" 2>/dev/null || true)
	if [ -n "$pair" ]; then
		ticks=$(printf '%s' "$pair" | awk '{print $1}')
		startt=$(printf '%s' "$pair" | awk '{print $2}')
		sampled=1
		if [ "$pid" = "$prev_pid" ] && [ "$T" -gt "$prev_time" ] 2>/dev/null; then
			dt=$((T - prev_time))
			dticks=$((ticks - prev_ticks))
			[ "$dticks" -lt 0 ] && dticks=0
			util_pct=$((dticks * 100 / (dt * HZ)))
		else
			# 新 pid：先记基线；若已运行 ≥30 s 则用生命周期均值判（此前实测 100% 从启动开始）
			up=$(uptime_s)
			elapsed=$((up - startt / HZ))
			if [ "$elapsed" -ge 30 ]; then
				util_pct=$((ticks * 100 / (elapsed * HZ)))
			fi
			[ "$pid" != "$prev_pid" ] && log "pid-change old=$prev_pid new=$pid state=$state elapsed=${elapsed:-0}s"
		fi
		if [ "$util_pct" -ge "$HIGH_PCT" ]; then streak=$((streak + 1)); else streak=0; fi
		# 生命周期均值单独成判据（首轮即可抓到「从启动就满载」）
		if [ "$pid" != "$prev_pid" ]; then
			up=$(uptime_s); elapsed=$((up - startt / HZ))
			if [ "$elapsed" -ge 30 ]; then
				lpct=$((ticks * 100 / (elapsed * HZ)))
				[ "$lpct" -ge "$HIGH_PCT" ] && streak=$((streak + 1))
			fi
		fi
	else
		ticks=0
	fi
else
	ticks=0
fi

# --- 崩/停转事件：上次 active 且 pid>0，这次不再 active ---
if [ -n "$last_state" ] && [ "$last_state" = "active" ] && [ "$state" != "active" ]; then
	if [ "$(free_kb)" -ge "$MIN_FREE_KB" ]; then
		"$SNAPSHOT" crash "$prev_pid" >>"$LOG_FILE" 2>&1 || log "snapshot-crash-failed rc=$?"
		log "event-crash prev_pid=$prev_pid state=$state"
	else
		log "skip-crash-snapshot lowdisk free_kb=$(free_kb)"
	fi
fi

# --- 忙等触发 ---
n_events=$(ls -1 "$EVENTS_DIR" 2>/dev/null | wc -l | tr -d ' ')
if [ "$sampled" = 1 ] && [ "$streak" -ge "$HIGH_STREAK" ] \
	&& [ "$last_capture" -le $((T - COOLDOWN)) ] 2>/dev/null \
	&& [ "$n_events" -lt "$MAX_EVENTS" ] 2>/dev/null; then
	if [ "$(free_kb)" -ge "$MIN_FREE_KB" ] 2>/dev/null; then
		log "trigger-spin pid=$pid util_pct=${util_pct} streak=$streak"
		"$SNAPSHOT" spin "$pid" >>"$LOG_FILE" 2>&1 || log "snapshot-spin-failed rc=$?"
		last_capture=$T
		streak=0
	else
		log "skip-spin-snapshot lowdisk free_kb=$(free_kb)"
	fi
fi

# --- 心跳（每 HEARTBEAT_EVERY 秒；状态改变立即打）---
if [ "$state" != "$last_state" ]; then
	log "unit-state old=${last_state:-none} new=$state pid=$pid"
	last_hb=$T
elif [ $((T - last_hb)) -ge "$HEARTBEAT_EVERY" ] 2>/dev/null; then
	log "heartbeat state=$state pid=$pid ticks=$ticks util_pct=${util_pct} streak=$streak events=$n_events"
	last_hb=$T
fi

# --- 写回 state（原子替换）---
tmp="$STATE_DIR/.state.$$"
{
	echo "prev_pid=$pid"
	echo "prev_ticks=${ticks:-0}"
	echo "prev_time=$T"
	echo "streak=$streak"
	echo "last_capture=$last_capture"
	echo "last_hb=$last_hb"
	echo "last_state=$state"
} >"$tmp" && mv -f "$tmp" "$STATE_FILE"

[ "$ONCE" = 1 ] && exit 0
# 非常驻模式：循环（timer 运行时传 --once；手工前台调试可不带参数）
while :; do
	sleep "${IIO_B34_SAMPLE_SEC:-10}"
	"$0" --once
done
