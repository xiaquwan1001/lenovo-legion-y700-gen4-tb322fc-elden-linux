#!/bin/sh
# app-grid-jitter-round.sh — App 网格首滑抖动夹具的**设备侧单轮**脚本（草案 §2.2 / §8.2）。
#
# 纪律：POSIX sh（设备侧只有 busybox/dash）；整文件 `device-ctl put ... /tmp/app-grid-jitter-round.sh`
# 再 `sh /tmp/app-grid-jitter-round.sh ...`；进程判断一律 `ps -eo comm | grep -cx <comm>`
# （`pgrep -x`/`pkill -x` 在 busybox 语义相反）；外命令用 `timeout -k` 包住。
#
# 一轮做的四件事（草案 §2.2）：
#   1) 记时钟（/proc/uptime 秒 + wallclock）；
#   2) 开 tracefs（drm/drm_vblank_event，只 enable 这一个事件）；
#   3) 起采集器（jitter-capture，先 ~0.2 s 预热帧）+ 起注入（uinput-touch swipe，后台）+
#      0.45 s 后开 trace（沿用 2026-12-24 口径，保证与既有 12 份 trace 可比）；
#   4) 等窗口走完 → 关 trace + 收 trace 原文 + 等采集器落盘 + 清 enable/tracing_on（**不留脏状态**）。
#
# 时间基准：所有 `*_uptime` 都是 `/proc/uptime` 第 1 字段（= CLOCK_BOOTTIME）。
#   trace 的 `time=` 与采集器 `t_present` 是 CLOCK_MONOTONIC（不含挂起时间）。
#   两者差值由采集器写在 `capture-meta.tsv`（`t_start_mono` / `t_start_uptime` 同进程同一时刻读），
#   analyzer 用该差值把 `t_inject_start_uptime` 换算到 monotonic 轴（本窗口内无挂起时差值为 0）。
#
# 产物（全部落 --out 目录）：
#   inject.log         key=value：时钟、注入坐标/步数、窗口与延迟、trace 状态、进程计数
#   vblank-trace.txt   tracefs `trace` 原文（与既有 trace-*.txt 同格式）
#   frames.tsv / frames-roi.bin / frames/NNNN.pam / capture-meta.tsv   采集器写
#   round.log          本脚本的命令级流水（排查用）
#
# 退出码：0 ok；2 用法；3 tracefs 不可用/写失败；4 注入器缺失或失败；5 收尾断言失败（残留进程）。
set -u

OUT=""
SWIPE_NATIVE=""      # "x1 y1 x2 y2"（面板原生坐标）
SWIPE_LOGICAL=""     # 仅记录（声明值）
STEPS=15
WINDOW_S=1.6
WARMUP_S=0.2
TRACE=on
TRACE_ON_DELAY=0.45
INJECT=on
CAPTURE=/usr/local/bin/jitter-capture
CAPTURE_DURATION=""
CAPTURE_DUMP=""
UID_NUM=1001
CASE=C1
VS_W=1904
VS_H=3040
VS_SPEC=""
TRACE_DIR=""

usage() {
	sed -n '2,30p' "$0" | sed 's/^# \{0,1\}//'
}

say() {
	[ -n "$OUT" ] && printf '%s %s\n' "$(date -u '+%F %T')" "$*" >>"$OUT/round.log" 2>/dev/null
	printf '%s\n' "$*" >&2
}

die() { code=$1; shift; say "FATAL($code): $*"; exit "$code"; }

while [ $# -gt 0 ]; do
	case "$1" in
	--out) OUT=${2:-}; shift ;;
	--swipe) SWIPE_NATIVE=${2:-}; shift ;;
	--logical) SWIPE_LOGICAL=${2:-}; shift ;;
	--steps) STEPS=${2:-15}; shift ;;
	--window) WINDOW_S=${2:-1.6}; shift ;;
	--warmup) WARMUP_S=${2:-0.2}; shift ;;
	--trace) TRACE=${2:-on}; shift ;;
	--trace-on-delay) TRACE_ON_DELAY=${2:-0.45}; shift ;;
	--inject) INJECT=${2:-on}; shift ;;
	--capture) CAPTURE=${2:-}; shift ;;
	--capture-duration) CAPTURE_DURATION=${2:-}; shift ;;
	--capture-dump) CAPTURE_DUMP=${2:-}; shift ;;
	--uid) UID_NUM=${2:-1001}; shift ;;
	--case) CASE=${2:-C1}; shift ;;
	--vs) VS_SPEC=${2:-}; shift ;;
	--trace-dir) TRACE_DIR=${2:-}; shift ;;
	-h|--help) usage; exit 0 ;;
	*) die 2 "未知参数 '$1'" ;;
	esac
	shift
done

[ -n "$OUT" ] || { usage >&2; die 2 "--out DIR 必填"; }
# --vs "w h"（一个参数，面板原生分辨率）：device-ctl 的 VS_W/VS_H 同值
if [ -n "$VS_SPEC" ]; then
	set -- $VS_SPEC
	VS_W=${1:-1904}
	VS_H=${2:-3040}
fi
case "$VS_W$VS_H" in
*[!0-9]*|'') die 2 "--vs 需要两个数字（'w h'），收到 '$VS_SPEC'" ;;
esac
mkdir -p "$OUT" || die 2 "建不了 $OUT"
: >"$OUT/round.log" || die 2 "写不了 $OUT/round.log"
rm -f "$OUT/frames.tsv" "$OUT/frames-roi.bin" "$OUT/capture-meta.tsv" "$OUT/vblank-trace.txt"
mkdir -p "$OUT/frames"

# /proc/uptime 第 1 字段 = 单调秒（含挂起）；见文件头时间基准说明
up_now() {
	cut -d' ' -f1 /proc/uptime 2>/dev/null || echo 0
}
nap() { sleep "$1" 2>/dev/null || sleep 1; }

# tracefs 目录：优先 tracefs 挂载点，回退 debugfs 老路径
if [ -z "$TRACE_DIR" ]; then
	if [ -w /sys/kernel/tracing/events ] || [ -d /sys/kernel/tracing/events ]; then
		TRACE_DIR=/sys/kernel/tracing
	elif [ -d /sys/kernel/debug/tracing/events ]; then
		TRACE_DIR=/sys/kernel/debug/tracing
	fi
fi

CAP_PID=""
INJ_PID=""
TRACE_ERR=""

# ---------------------------------------------------------------- 收尾（trap）
cleanup() {
	rc=$?
	# 关 trace（不留 enable 状态；无论成功失败都执行）
	if [ "$TRACE" = on ] && [ -n "$TRACE_DIR" ]; then
		[ -w "$TRACE_DIR/tracing_on" ] && echo 0 >"$TRACE_DIR/tracing_on" 2>/dev/null
		[ -w "$TRACE_DIR/events/drm/drm_vblank_event/enable" ] && \
			echo 0 >"$TRACE_DIR/events/drm/drm_vblank_event/enable" 2>/dev/null
	fi
	# 残留进程清理（TERM 后最多等 3 s；只在确实有残留时动手）
	wait_gone jitter-capture 3 || kill_comm jitter-capture
	wait_gone uinput-touch 5 || kill_comm uinput-touch
	write_log "$rc"
	exit "$rc"
}
trap cleanup EXIT INT TERM

count_comm() { ps -eo comm 2>/dev/null | grep -cx "$1" || true; }
wait_gone() { # wait_gone <comm> <secs>
	i=0
	while [ "$(count_comm "$1")" -gt 0 ] && [ "$i" -lt "$(( $2 * 5 ))" ]; do
		nap 0.2
		i=$((i + 1))
	done
	[ "$(count_comm "$1")" -eq 0 ]
}
kill_comm() { # kill_comm <comm>：按 comm 精确名杀（不用 pkill -x/-f）
	pids=$(ps -eo pid=,comm= 2>/dev/null | awk -v c="$1" '$2 == c { print $1 }')
	[ -n "$pids" ] || return 0
	for p in $pids; do kill "$p" 2>/dev/null || true; done
	sleep 1 2>/dev/null || true
	return 0
}

write_log() {
	rc=$1
	[ -n "$OUT" ] || return 0
	{
		printf 'case=%s\n' "$CASE"
		printf 't_round_start_uptime=%s\n' "$T_ROUND_START"
		printf 't_trace_clear_uptime=%s\n' "$T_TRACE_CLEAR"
		printf 't_cap_start_uptime=%s\n' "$T_CAP_START"
		printf 't_inject_start_uptime=%s\n' "$T_INJECT_START"
		printf 't_trace_on_uptime=%s\n' "$T_TRACE_ON"
		printf 't_cap_stop_uptime=%s\n' "$T_CAP_STOP"
		printf 't_round_end_uptime=%s\n' "$T_ROUND_END"
		printf 't_round_start_wall=%s\n' "$WALL_START"
		printf 'swipe_native=%s\n' "$SWIPE_NATIVE"
		printf 'swipe_logical=%s\n' "$SWIPE_LOGICAL"
		printf 'steps=%s\n' "$STEPS"
		printf 'vs=%s %s\n' "$VS_W" "$VS_H"
		printf 'window_s=%s\n' "$WINDOW_S"
		printf 'warmup_s=%s\n' "$WARMUP_S"
		printf 'trace=%s\n' "$TRACE"
		printf 'trace_on_delay_s=%s\n' "$TRACE_ON_DELAY"
		printf 'inject=%s\n' "$INJECT"
		printf 'capture=%s\n' "${CAPTURE:-none}"
		printf 'tracefs=%s\n' "${TRACE_DIR:-none}"
		printf 'trace_error=%s\n' "${TRACE_ERR:-}"
		printf 'ps_phoc_at_start=%s\n' "$PS_PHOC"
		printf 'ps_phosh_at_start=%s\n' "$PS_PHOSH"
		printf 'ps_phoc_at_end=%s\n' "$(count_comm phoc)"
		printf 'ps_phosh_at_end=%s\n' "$(count_comm phosh)"
		printf 'residue_jitter_capture=%s\n' "$(count_comm jitter-capture)"
		printf 'residue_uinput_touch=%s\n' "$(count_comm uinput-touch)"
		printf 'round_rc=%s\n' "$rc"
	} >"$OUT/inject.log"
}

# ------------------------------------------------------------------ 1) 时钟
T_ROUND_START=$(up_now)
WALL_START=$(date -u '+%F %T')
PS_PHOC=$(count_comm phoc)
PS_PHOSH=$(count_comm phosh)
T_TRACE_CLEAR=""
T_CAP_START=""
T_INJECT_START=""
T_TRACE_ON=""
T_CAP_STOP=""
T_ROUND_END=""
say "round start case=$CASE out=$OUT uptime=$T_ROUND_START phoc=$PS_PHOC phosh=$PS_PHOSH"

# ------------------------------------------------------- 2) tracefs 准备（草案 §2.2 步骤 2）
if [ "$TRACE" = on ]; then
	[ -n "$TRACE_DIR" ] || die 3 "找不到 tracefs（/sys/kernel/tracing 或 /sys/kernel/debug/tracing）"
	TRACE_ON_PATH="$TRACE_DIR/tracing_on"
	EV_DIR="$TRACE_DIR/events/drm/drm_vblank_event"
	[ -d "$EV_DIR" ] || die 3 "缺事件目录 $EV_DIR（drm 事件未编入或模块未加载）"
	[ -w "$EV_DIR/enable" ] || die 3 "$EV_DIR/enable 不可写（需 root）"
	[ -w "$TRACE_ON_PATH" ] || die 3 "$TRACE_ON_PATH 不可写（需 root）"
	echo 0 >"$TRACE_ON_PATH" || die 3 "写 $TRACE_ON_PATH=0 失败"
	echo 0 >"$EV_DIR/enable" || die 3 "写 $EV_DIR/enable=0 失败"
	# 清空 trace 缓冲（`: >` 在 tracefs 上可能被拒绝 ⇒ 退 `echo >`）
	: >"$TRACE_DIR/trace" 2>/dev/null || echo >"$TRACE_DIR/trace" 2>/dev/null || true
	echo 1 >"$EV_DIR/enable" || die 3 "写 $EV_DIR/enable=1 失败"
	T_TRACE_CLEAR=$(up_now)
	say "tracefs armed: $EV_DIR/enable=1 tracing_on=0 at $T_TRACE_CLEAR"
fi

# -------------------------------------------------------------- 3) 起采集器
if [ -n "$CAPTURE" ]; then
	[ -x "$CAPTURE" ] || die 4 "采集器不存在或不可执行：$CAPTURE"
	# 采集必须覆盖 预热 + trace_on_delay + 完整观察窗（否则 trace 后半段无帧可对）
	CAP_DUR=${CAPTURE_DURATION:-$(awk -v w="$WINDOW_S" -v a="$WARMUP_S" -v d="$TRACE_ON_DELAY" 'BEGIN { printf "%.3f", w + a + d }')}
	set -- "$CAPTURE" --out-dir "$OUT" --duration "$CAP_DUR" --depth 1
	[ -n "$CAPTURE_DUMP" ] && set -- "$@" --dump "$CAPTURE_DUMP"
	timeout -k 5 "$(awk -v w="$CAP_DUR" 'BEGIN { printf "%d", w + 10 }')" \
		env XDG_RUNTIME_DIR="/run/user/$UID_NUM" WAYLAND_DISPLAY=wayland-0 "$@" >"$OUT/capture.log" 2>&1 &
	CAP_PID=$!
	T_CAP_START=$(up_now)
	say "capture started pid=$CAP_PID at $T_CAP_START duration=$CAP_DUR"
	# 预热帧（草案 §2.2 步骤 3：先跑 ≥0.2 s 预热）
	nap "$WARMUP_S"
else
	say "capture disabled (--capture '')"
fi

# ------------------------------------------------------------------ 4) 起注入
if [ "$INJECT" = on ]; then
	[ -n "$SWIPE_NATIVE" ] || die 4 "--inject on 需要 --swipe \"x1 y1 x2 y2\""
	# shellcheck disable=SC2086
	set -- $SWIPE_NATIVE
	[ $# -eq 4 ] || die 2 "--swipe 需要 4 个数字，收到 '$SWIPE_NATIVE'"
	command -v uinput-touch >/dev/null 2>&1 || die 4 "设备端缺 uinput-touch（/usr/local/bin/uinput-touch）"
	T_INJECT_START=$(up_now)
	# 后台起注入（uinput-touch 自己要先等 400 ms UI_DEV_CREATE；0.45 s 后才开 trace，同 2026-12-24 口径）
	VS_W=$VS_W VS_H=$VS_H timeout -k 5 30 uinput-touch swipe "$1" "$2" "$3" "$4" "$STEPS" \
		>"$OUT/inject-cmd.log" 2>&1 &
	INJ_PID=$!
	say "inject started pid=$INJ_PID at $T_INJECT_START: VS_W=$VS_W VS_H=$VS_H uinput-touch swipe $1 $2 $3 $4 $STEPS"
	nap "$TRACE_ON_DELAY"
else
	say "inject disabled (--inject off, 静置对照 N0)"
fi

# ------------------------------------------------------------- 5) 开 trace / 收窗
if [ "$TRACE" = on ]; then
	echo 1 >"$TRACE_DIR/tracing_on" || die 3 "写 tracing_on=1 失败"
	T_TRACE_ON=$(up_now)
	say "tracing_on=1 at $T_TRACE_ON"
fi

# 等采集窗口走完（采集器自带 --duration；这里只兜底等它退出）
if [ -n "$CAP_PID" ]; then
	# 等 CAP 进程消失（最长 window + 6 s）；`wait` 对 timeout 包住的子进程可靠，但也容错
	i=0
	max=$(( $(awk -v w="$WINDOW_S" 'BEGIN { printf "%d", w + 8 }') * 5 ))
	while kill -0 "$CAP_PID" 2>/dev/null && [ "$i" -lt "$max" ]; do
		nap 0.2
		i=$((i + 1))
	done
	wait "$CAP_PID" 2>/dev/null || true
	T_CAP_STOP=$(up_now)
	say "capture exited at $T_CAP_STOP"
fi
if [ -n "$INJ_PID" ]; then
	i=0
	while kill -0 "$INJ_PID" 2>/dev/null && [ "$i" -lt 150 ]; do
		nap 0.2
		i=$((i + 1))
	done
	wait "$INJ_PID" 2>/dev/null || true
fi
# 保证观测窗至少走满 WINDOW_S（capture off 时只等注入进程会提前关 trace）
if [ "$TRACE" = on ] && [ -n "$T_TRACE_ON" ]; then
	while :; do
		now_up=$(up_now)
		el=$(awk -v a="$T_TRACE_ON" -v b="$now_up" 'BEGIN { printf "%.3f", b - a }')
		awk -v e="$el" -v w="$WINDOW_S" 'BEGIN { exit !(e >= w) }' && break
		nap 0.1
	done
fi

# ---------------------------------------------------------- 6) 关 trace / 收原文
if [ "$TRACE" = on ]; then
	echo 0 >"$TRACE_DIR/tracing_on" || say "warn: tracing_on=0 失败"
	[ -r "$TRACE_DIR/trace" ] || die 3 "$TRACE_DIR/trace 不可读"
	cat "$TRACE_DIR/trace" >"$OUT/vblank-trace.txt" || die 3 "dump trace 失败"
	n=$(grep -c 'drm_vblank_event:' "$OUT/vblank-trace.txt" 2>/dev/null || true)
	echo 0 >"$EV_DIR/enable" 2>/dev/null || say "warn: enable=0 失败"
	echo 0 >"$TRACE_ON_PATH" 2>/dev/null || say "warn: tracing_on=0 失败"
	say "trace dumped: $n drm_vblank_event lines → $OUT/vblank-trace.txt"
fi

# ------------------------------------------------- 7) 收尾断言（不许留残留）
T_ROUND_END=$(up_now)
res_cap=$(count_comm jitter-capture)
res_touch=$(count_comm uinput-touch)
if [ "$res_cap" -ne 0 ] || [ "$res_touch" -ne 0 ]; then
	die 5 "残留进程：jitter-capture=$res_cap uinput-touch=$res_touch"
fi
[ -f "$OUT/capture-meta.tsv" ] || say "note: 无 capture-meta.tsv（未启用采集或采集器失败）"
say "round done uptime=$T_ROUND_END rc=0"
# 屏态终态：本件是设备侧单轮 worker（无 restore 阶段）；宿主 app-grid-jitter-fixture.sh 在全部轮次
# 结束后统一调 device/scripts/fixture-screen-teardown.sh 熄屏并读回 drm_dpms=Off。
say "screen_teardown=N/A（device-side per-round worker: 无 restore 阶段，由宿主 fixture 统一收尾）"
exit 0
