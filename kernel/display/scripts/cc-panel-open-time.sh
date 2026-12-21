#!/bin/bash
# cc-panel-open-time.sh — 机器判据：gnome-control-center 每次切面板的**重建耗时**（T76②）
#
# 背景（T76，`device/archive/20261219-reports-old/cc-interaction-deep-20261130.md`）：用户报「点条目切页有明显延迟」。
# 源码直证 = cc 每次激活面板都 `g_type_ensure` + `g_object_new`（`shell/cc-panel-loader.c:213→225`，
# **零实例缓存**），代价每次付一遍；cc 自己在 `shell/cc-window.c:153` 留了 profile 点：
#   g_debug ("Time to open panel '%s': %lfs", name, elapsed_time);
# 但那条 `g_debug` 只在带 `G_MESSAGES_DEBUG` 时出现，且**域按文件**（本例 `cc-window`）；
# 上一轮用 `G_MESSAGES_DEBUG=cc-window` 抓到 0 条就以为「打不开」——实际是域名猜错（`all` 才有）。
#
# 判据（三段，缺一段都不许判 PASS）
#   ① 正控：带 `G_MESSAGES_DEBUG=all` 起 cc，切 N 个面板 ⇒ 必须打出 **N 条** `Time to open panel`
#      且每条耗时 ≤ `CC_BOUND_MS`（默认 1000 ms）；超上限 = 「明显延迟」，本项判 FAIL 并给数字。
#   ② 阴性对照：**同样切面板但不带 `G_MESSAGES_DEBUG`** ⇒ 必须 **0 条**。
#      没有这一条，判据可能在「恰好匹配到别的东西」上假绿。
#   ③ 收尾：只杀**本脚本起的** cc（pid 由本脚本记）；`gnome-control-center` 进程数必须回到起跑值。
#
# 用法
#   kernel/display/scripts/cc-panel-open-time.sh                # 默认 --dry-run：只打印将执行的调用
#   kernel/display/scripts/cc-panel-open-time.sh --go           # 真跑（起/关一个 cc 窗口，**不改任何设置值**）
#   kernel/display/scripts/cc-panel-open-time.sh --go --panels "sound power wifi display"
#   kernel/display/scripts/cc-panel-open-time.sh --selftest     # 纯离线（解析/判定 + 变异测试，不连设备）
#
# 输出：stdout = `KEY=VALUE` 行（`panel_times=` / `items=` / `min_ms=` / `median_ms=` / `max_ms=` /
#       `negative_lines=` / `cleanup=`）；退出码 0 = PASS，1 = FAIL，2 = 用法错，
#       3 = 前置不满足（设备不可达 / 用户正在用 cc / 解锁失败 / 二进制里没有该埋点）。
#
# 前置（不满足一律 rc=3 并说清原因，不盲跑）：设备可达；**当前没有 `gnome-control-center` 进程**
#   （有 ⇒ 可能用户正在用，本脚本不抢窗口）；`/usr/bin/gnome-control-center` 里真有该埋点字符串。
#
# 副作用：起一个 cc 窗口 + 切 N 次面板（只读：不点开关、不改 gsettings）；收尾按 pid 杀自己起的实例；
#   日志落 `device/out/cc-panel-open-time/<ts>/`。cc 48.4 在非 GNOME/Unity 会话直接退出（实测原话
#   `Running gnome-control-center is only supported under GNOME and Unity, exiting`）⇒ 必须给
#   `XDG_CURRENT_DESKTOP=GNOME`。
#
# 设备访问：一律 `device/scripts/device-ctl ssh`（唯一入口、带设备锁与超时；本脚本无裸 ssh）。
set -uo pipefail
SELF=$(cd "$(dirname "$0")" && pwd)/$(basename "$0")
ROOT=$(cd "$(dirname "$0")/../../.." && pwd)
cd "$ROOT" || exit 2

DC=${DEVICE_CTL:-$ROOT/device/scripts/device-ctl}
DEV_UID=${DEV_UID:-1001}
RUN_DIR=${RUN_DIR:-/run/user/$DEV_UID}
WAYLAND_DISP=${WAYLAND_DISP:-wayland-0}
AS_USER="setpriv --reuid=$DEV_UID --regid=$DEV_UID --init-groups env HOME=$RUN_DIR XDG_RUNTIME_DIR=$RUN_DIR DBUS_SESSION_BUS_ADDRESS=unix:path=$RUN_DIR/bus WAYLAND_DISPLAY=${WAYLAND_DISP:-wayland-0} XDG_CURRENT_DESKTOP=GNOME"
BIN=${CC_BIN:-gnome-control-center}
PANELS=${CC_PANELS:-sound power wifi display}
BOUND_MS=${CC_BOUND_MS:-1000}
SETTLE=${CC_SETTLE:-1}
WAIT_WINDOW=${CC_WAIT_WINDOW:-15}
OUT_ROOT=${OUT_ROOT:-$ROOT/device/out/cc-panel-open-time}
WINDOW_PAT=${CC_WINDOW_PAT:-'gnome-control-center\|org\.gnome\.\(Settings\|ControlCenter\)'}
S_TIMEOUT=${S_TIMEOUT:-40}
export S_TIMEOUT

DRY=1
SELFTEST=0
while [ "$#" -gt 0 ]; do
	a=$1
	shift
	case "$a" in
	--go) DRY=0 ;;
	--dry-run) DRY=1 ;;
	--selftest) SELFTEST=1 ;;
	--panels)
		[ "$#" -ge 1 ] || {
			echo "cc-panel-open-time: --panels 需要一个值" >&2
			exit 2
		}
		PANELS=$1
		shift
		;;
	--panels=*) PANELS=${a#--panels=} ;;
	-h | --help)
		sed -n '2,/^set -uo pipefail/p' "$SELF" | grep '^#' | sed 's/^# \{0,1\}//'
		exit 0
		;;
	*)
		echo "cc-panel-open-time: 未知参数 '$a'（--help）" >&2
		exit 2
		;;
	esac
done

# --------------------------------------------------------------------------- 纯函数（离线可测）
# cc_parse_panel_times <日志文本> → 每行 "名字<TAB>毫秒"（按出现顺序）
# 只认**整行末尾**形状 `… Time to open panel '<名>': <秒>s`；秒→毫秒用 awk（bash 没有浮点）。
cc_parse_panel_times() {
	printf '%s\n' "${1:-}" | awk '
		match($0, /Time to open panel .+.: [0-9]+\.[0-9]+s$/) {
			line = substr($0, RSTART, RLENGTH)
			name = line
			sub(/^Time to open panel ./, "", name)
			sub(/.: [0-9]+\.[0-9]+s$/, "", name)
			sec = line
			sub(/.*: /, "", sec)
			sub(/s$/, "", sec)
			printf "%s\t%d\n", name, (sec * 1000) + 0.5
		}'
}
# cc_stat <解析结果> <min|median|max> → 毫秒（无数据 ⇒ rc=1，不输出）
cc_stat() {
	printf '%s\n' "${1:-}" | awk -v want="$2" '
		# 只吃「名字<TAB>毫秒」形状（两列；单列/垃圾行一律不计）
		NF >= 2 { v[n++] = $2 + 0 }
		END {
			if (n == 0) exit 1
			for (i = 0; i < n; i++) for (j = i + 1; j < n; j++) if (v[j] < v[i]) { t = v[i]; v[i] = v[j]; v[j] = t }
			if (want == "min") print v[0]
			else if (want == "max") print v[n - 1]
			else print (n % 2) ? v[(n - 1) / 2] : (v[n / 2 - 1] + v[n / 2]) / 2
		}'
}
# cc_verdict <期望条数> <实得条数> <最大毫秒> <上限毫秒> <阴性条数> → 0 = PASS / 1 = FAIL
# 四个条件全要成立：条数对、有耗时数据、没超上限、阴性对照为 0。
cc_verdict() {
	local want=${1:-} got=${2:-} maxms=${3:-} bound=${4:-} neg=${5:-} v
	for v in "$want" "$got" "$bound" "$neg"; do
		case "$v" in '' | *[!0-9]*) return 1 ;; esac
	done
	case "$maxms" in '' | *[!0-9]*) return 1 ;; esac
	[ "$got" -eq "$want" ] || return 1
	[ "$neg" -eq 0 ] || return 1
	[ "$maxms" -le "$bound" ] || return 1
	return 0
}
# cc_cleanup_verdict <起跑前进程数> <收尾后进程数> <自己起的 pid 是否还在 0|1> → 0 = 干净
cc_cleanup_verdict() {
	local pre=${1:-} post=${2:-} mine=${3:-} v
	for v in "$pre" "$post" "$mine"; do
		case "$v" in '' | *[!0-9]*) return 1 ;; esac
	done
	[ "$mine" -eq 0 ] || return 1
	[ "$post" -eq "$pre" ] || return 1
	return 0
}

# --------------------------------------------------------------------------- 自检（纯离线 + 变异）
selftest() {
	local ok_n=0 fail=0
	chk() { # chk <名字> <期望rc> <实际rc>
		if [ "$2" = "$3" ]; then
			ok_n=$((ok_n + 1))
			printf '[selftest] %s PASS\n' "$1"
		else
			fail=$((fail + 1))
			printf '[selftest] %s FAIL（rc=%s want=%s）\n' "$1" "$3" "$2"
		fi
	}
	LOG1='14:07:45.5387            cc-window[252626]:   DEBUG: Time to open panel '"'"'Wi-Fi'"'"': 0.012060s
14:07:54.7783            cc-window[252626]:   DEBUG: Time to open panel '"'"'声音'"'"': 0.009854s
14:07:56.1274            cc-window[252626]:   DEBUG: Time to open panel '"'"'电源'"'"': 0.101750s'
	LOG2='14:07:45.3052                  Gdk[252626]:   DEBUG: Using portal setting for org.gnome.fontconfig serial: 0'
	LOG3='14:07:56.1274   cc-window[1]:   DEBUG: Time to open panel '"'"'X'"'"': note 0.5s but 0.75s trailing'

	local p1 p2 p3
	p1=$(cc_parse_panel_times "$LOG1")
	p2=$(cc_parse_panel_times "$LOG2")
	p3=$(cc_parse_panel_times "$LOG3")
	[ "$(printf '%s\n' "$p1" | grep -c .)" = 3 ]
	chk "真实日志解析出 3 条" 0 "$?"
	[ -z "$p2" ]
	chk "无埋点的日志解析为 0 条（不许乱匹配）" 0 "$?"
	[ -z "$p3" ]
	chk "行末有杂质（…0.5s but 0.75s）不解析 —— 宁可漏，不乱取值" 0 "$?"
	[ "$(cc_stat "$p1" min)" = 10 ]
	chk "min = 10 ms" 0 "$?"
	[ "$(cc_stat "$p1" max)" = 102 ]
	chk "max = 102 ms" 0 "$?"
	[ "$(cc_stat "$p1" median)" = 12 ]
	chk "median = 12 ms（偶数/奇数都要能算）" 0 "$?"
	cc_stat '' min >/dev/null 2>&1
	chk "空输入没有统计量" 1 "$?"
	cc_stat 'x' min >/dev/null 2>&1
	chk "非数字行不出统计量" 1 "$?"

	cc_verdict 3 3 102 1000 0
	chk "正控+阴性都对 ⇒ PASS" 0 "$?"
	cc_verdict 3 3 1200 1000 0
	chk "超上限（明显延迟）⇒ FAIL" 1 "$?"
	cc_verdict 3 2 102 1000 0
	chk "条数少一条 ⇒ FAIL" 1 "$?"
	cc_verdict 3 4 102 1000 0
	chk "条数多一条（重复触发）⇒ FAIL" 1 "$?"
	cc_verdict 3 3 102 1000 2
	chk "阴性对照非 0 ⇒ FAIL" 1 "$?"
	cc_verdict 3 3 '' 1000 0
	chk "没有耗时数据 ⇒ FAIL" 1 "$?"
	cc_verdict '' 3 102 1000 0
	chk "空参数 ⇒ FAIL" 1 "$?"

	cc_cleanup_verdict 0 0 0
	chk "收尾干净 ⇒ PASS" 0 "$?"
	cc_cleanup_verdict 0 1 0
	chk "收尾多了进程 ⇒ FAIL" 1 "$?"
	cc_cleanup_verdict 0 0 1
	chk "自己起的还在 ⇒ FAIL" 1 "$?"

	# 变异测试：把判据里的两道门各改坏一次（只改**内存里那份**，生产脚本不动），
	# 同一份「该红的夹具」必须变红；改坏仍判绿 = 那条门是摆设。
	local mut tf f
	tf=$(mktemp /tmp/cc-time-fns.XXXXXX) || {
		echo "selftest: mktemp 失败" >&2
		return 1
	}
	extract_fn() { awk -v fn="$1" 'index($0, fn "() {") == 1 { inn = 1 } inn { print } inn && /^}$/ { exit }' "$SELF"; }
	for f in \
		's/^\t\[ "\$neg" -eq 0 \] || return 1$/\t:/' \
		's/^\t\[ "\$maxms" -le "\$bound" \] || return 1$/\t:/' \
		's/^\t\[ "\$got" -eq "\$want" \] || return 1$/\t:/'; do
		extract_fn cc_verdict >"$tf"
		if ! sed -i -e "$f" "$tf"; then
			fail=$((fail + 1))
			printf '[selftest] 变异（%s）应用失败 FAIL\n' "$f"
			continue
		fi
		if [ "$(grep -c 'return 1' "$tf")" -ge 1 ] && ! diff -q <(extract_fn cc_verdict) "$tf" >/dev/null; then
			# shellcheck source=/dev/null
			( . "$tf" && cc_verdict 3 3 1200 1000 2 ) && {
				fail=$((fail + 1))
				printf '[selftest] 变异（%s）⇒ 仍判绿 FAIL\n' "$f"
			} || {
				ok_n=$((ok_n + 1))
				printf '[selftest] 变异（%s）⇒ 夹具变红 PASS\n' "$f"
			}
		else
			fail=$((fail + 1))
			printf '[selftest] 变异（%s）没改到东西 FAIL（锚点失配）\n' "$f"
		fi
	done
	rm -f "$tf"
	unset -f extract_fn

	echo "== cc-panel-open-time selftest $ok_n/$((ok_n + fail)) PASS =="
	[ "$fail" = 0 ] || return 1
	return 0
}

if [ "$SELFTEST" = 1 ]; then
	selftest
	exit $?
fi

# --------------------------------------------------------------------------- 设备侧小工具
dsh() { "$DC" ssh "$1"; }
# ⚠ comm 只保留 **15 字符**（`gnome-control-center` → `gnome-control-c`）⇒ 不能用整名精确匹配，
# 否则恒得 0（2026-12-01 实测踩到：preflight 说 0 个，实际有一个在跑，于是新实例立刻退出、
# 判据一条都对不上，而面板切换其实打给了**原来那个**实例）。这里按前缀匹配。
cc_count() { dsh "ps -eo comm | grep -c '^${BIN:0:15}'" | tr -dc '0-9'; }
cc_pids() { dsh "ps -eo pid=,comm= | awk '\$2 ~ /^${BIN:0:15}/ {print \$1}'" | tr '\n' ' '; }
# cc_start <日志路径> <带 debug 1|0> → stdout = pid
cc_start() {
	local dbg=""
	[ "$2" = 1 ] && dbg="G_MESSAGES_DEBUG=all"
	dsh "rm -f $1; $AS_USER $dbg setsid $BIN >$1 2>&1 & echo \$!"
}
cc_switch() { dsh "timeout 15 $AS_USER $BIN $1 >/dev/null 2>&1; echo rc=\$?"; }
settle_ms() { dsh "timeout 12 $AS_USER wlrctl toplevel list 2>/dev/null" | grep -ci "$WINDOW_PAT"; }
wait_window() {
	local i=0
	while [ "$i" -lt "$WAIT_WINDOW" ]; do
		[ "$(settle_ms)" -ge 1 ] && return 0
		sleep 1
		i=$((i + 1))
	done
	return 1
}

# --------------------------------------------------------------------------- dry-run
if [ "$DRY" = 1 ]; then
	echo "# cc-panel-open-time --dry-run（默认）：只打印将执行的调用，不连设备、不建日志目录"
	printf '[dry-run] preflight: %s wait-ssh → kernel/power/scripts/wake-screen.sh → %s unlock → ps 数 %s（非 0 ⇒ rc=3 SKIP）\n' "$DC" "$DC" "$BIN"
	printf '[dry-run] gate: strings /usr/bin/%s | grep -c "Time to open panel" ≥ 1（二进制里真有这个埋点）\n' "$BIN"
	printf '[dry-run] 正控: %s %ssetsid %s >/tmp/elden-cct-pos.log 2>&1 & → 等窗口 → 逐面板 `%s <id>`\n' "$AS_USER" "G_MESSAGES_DEBUG=all " "$BIN" "$BIN"
	printf '[dry-run]        面板 = %s（%s 个）；每步间隔 %ss；判据 = 打出 %s 条且每条 ≤ %sms\n' "$PANELS" "$(printf '%s\n' $PANELS | wc -l)" "$SETTLE" "$(printf '%s\n' $PANELS | wc -l)" "$BOUND_MS"
	printf '[dry-run] 阴性对照: 同样起一个 cc 但**不带** G_MESSAGES_DEBUG，切同样面板 ⇒ 必须 0 条\n'
	printf '[dry-run] 收尾: 只 kill 本脚本记的 pid；进程数回到起跑值（cc_cleanup_verdict）\n'
	printf '[dry-run] 输出: panel_times/items/min_ms/median_ms/max_ms/negative_lines/cleanup；日志 device/out/cc-panel-open-time/<ts>/\n'
	exit 0
fi

# --------------------------------------------------------------------------- 真跑
mkdir -p "$OUT_ROOT"
TS=$(date +%Y%m%d-%H%M%S)
LOGDIR=$OUT_ROOT/$TS
mkdir -p "$LOGDIR" || exit 3
LOG=$LOGDIR/main.log
: >"$LOG"
# diag 只进日志 + stderr：**不能进 stdout**（run_phase 的 stdout 是设备日志原文，混进诊断行会把解析喂坏）
diag() {
	printf '%s\n' "$*" >>"$LOG"
	printf '%s\n' "$*" >&2
}

echo "== 1) 前置"
if ! "$DC" wait-ssh 20 >>"$LOG" 2>&1; then
	echo "cc-panel-open-time: 设备不可达" >&2
	exit 3
fi
PRE_CC=$(cc_count)
[ -n "${PRE_CC:-}" ] || {
	echo "cc-panel-open-time: 读不到进程列表" >&2
	exit 3
}
diag "起跑时 $BIN 进程数 = $PRE_CC"
if [ "$PRE_CC" != 0 ]; then
	echo "SKIP：设备上已经有 $PRE_CC 个 $BIN 进程（pid=$(cc_pids))（可能用户正在用）⇒ 本脚本不抢它的窗口。" >&2
	echo "      要自己跑就先关掉它；注意 cc 是单实例：有实例在跑时新起的那个会**静默退出**（rc=0），面板切换会打给老实例。" >&2
	exit 3
fi
if [ "$(dsh "strings /usr/bin/$BIN | grep -c 'Time to open panel'" | tr -dc '0-9')" = 0 ]; then
	echo "SKIP：/usr/bin/$BIN 里没有 'Time to open panel' 埋点 ⇒ 判据不成立" >&2
	exit 3
fi
# 叫醒屏：`kernel/power/scripts/wake-screen.sh` 是**设备侧**脚本，宿主机直接 `bash` 它只会静默失败（2026-12-01 实测）
# ⇒ 远程跑设备上的 `/usr/local/bin/elden-wake`，并显式给 XDG_RUNTIME_DIR（ssh 继承 /run/user/0 会找不到合成器）。
dsh "XDG_RUNTIME_DIR=$RUN_DIR WAYLAND_DISPLAY=$WAYLAND_DISP sh /usr/local/bin/elden-wake --quiet" >>"$LOG" 2>&1 ||
	diag "警告：设备侧 elden-wake 缺失/失败（继续）"
"$DC" unlock >>"$LOG" 2>&1 || diag "警告：unlock 失败（cc 在锁屏下也能起，但切页可能被挡住）"

# run_phase <标签> <带 debug 1|0> <面板…> → stdout = 该实例日志（含 Time to open panel 行）
run_phase() {
	local label=$1 dbg=$2 pid i logf
	shift 2
	logf=/tmp/elden-cct-$label.log
	if ! pid=$(cc_start "$logf" "$dbg" | grep -E '^[0-9]+$' | tail -1) || [ -z "${pid:-}" ]; then
		diag "phase=$label 起不来 cc"
		return 1
	fi
	diag "phase=$label pid=$pid dbg=$dbg log=$logf"
	if ! wait_window; then
		diag "phase=$label：${WAIT_WINDOW}s 内没等到 cc 窗口（继续，判据看日志条数）"
	fi
	# 窗口起来时 cc 自己已经激活过**初始面板**（也打一行 Time to open panel）⇒ 从这之后
	# 开始记行号，只数**我们请求的那几次**。否则判据的「期望条数」会随「是否恢复上次面板」漂移。
	sleep "$SETTLE"
	OFF=$(dsh "wc -l < $logf 2>/dev/null" | tr -dc '0-9')
	case "${OFF:-}" in '' | *[!0-9]*) OFF=0 ;; esac
	diag "phase=$label 初始激活行数 OFF=$OFF（之后只数本次切换）"
	for i in "$@"; do
		sleep "$SETTLE"
		diag "phase=$label switch=$i → $(cc_switch "$i")"
	done
	sleep "$SETTLE"
	dsh "kill -TERM $pid 2>/dev/null; sleep 1; kill -KILL $pid 2>/dev/null; true" >>"$LOG" 2>&1
	PHASE_PID=$pid
	# 设备侧日志留一份到宿主机（排障用），stdout 只留**切换之后**那一段原文
	dsh "cat $logf 2>/dev/null" >"$LOGDIR/device-$label.log"
	dsh "tail -n +$((OFF + 1)) $logf 2>/dev/null" | tee "$LOGDIR/device-$label-after.log"
}

echo "== 2) 正控（带 G_MESSAGES_DEBUG=all）"
POS_RAW=$(run_phase pos 1 $PANELS)
POS_PID=${PHASE_PID:-}
printf '%s\n' "$POS_RAW" >"$LOGDIR/positive-full.log"
POS_TIMES=$(cc_parse_panel_times "$POS_RAW")
printf '%s\n' "$POS_TIMES" >"$LOGDIR/positive-times.tsv"

echo "== 3) 阴性对照（不带 G_MESSAGES_DEBUG）"
# 阴性对照只要前两个面板就够（%s 是空格分隔的一行，不能用 cut -f 取列）
NEG_PANELS=$(printf '%s\n' $PANELS | awk 'NR <= 2')
NEG_RAW=$(run_phase neg 0 $NEG_PANELS)
NEG_PID=${PHASE_PID:-}
printf '%s\n' "$NEG_RAW" >"$LOGDIR/negative.log"
NEG_TIMES=$(cc_parse_panel_times "$NEG_RAW")

echo "== 4) 判定 + 收尾"
N_WANT=$(printf '%s\n' $PANELS | grep -c .)
N_GOT=$(printf '%s\n' "$POS_TIMES" | grep -c . || true)
N_NEG=$(printf '%s\n' "$NEG_TIMES" | grep -c . || true)
MIN=$(cc_stat "$POS_TIMES" min || echo '')
MED=$(cc_stat "$POS_TIMES" median || echo '')
MAX=$(cc_stat "$POS_TIMES" max || echo '')
ITEMS=$(printf '%s\n' "$POS_TIMES" | awk -F'\t' 'NF{printf "%s:%s,", $1, $2}' | sed 's/,$//')
POST_CC=$(cc_count)
MINE=0
for p in "${POS_PID:-}" "${NEG_PID:-}"; do
	[ -n "$p" ] && dsh "kill -0 $p 2>/dev/null" >/dev/null 2>&1 && MINE=1
done
dsh "rm -f /tmp/elden-cct-pos.log /tmp/elden-cct-neg.log 2>/dev/null; true" >>"$LOG" 2>&1
CLEAN=ok
cc_cleanup_verdict "${PRE_CC:-}" "${POST_CC:-}" "$MINE" || CLEAN=partial

printf 'panel_times=%s\nitems=%s\nmin_ms=%s\nmedian_ms=%s\nmax_ms=%s\nnegative_lines=%s\ncleanup=%s\n' \
	"$N_GOT" "${ITEMS:-}" "${MIN:-}" "${MED:-}" "${MAX:-}" "$N_NEG" "$CLEAN"
diag "正控条数=$N_GOT（期望 $N_WANT）阴性条数=$N_NEG max=${MAX:-?}ms 上限 ${BOUND_MS}ms 收尾=$CLEAN（pre=$PRE_CC post=${POST_CC:-?} mine=$MINE）"

rc=1
if cc_verdict "$N_WANT" "$N_GOT" "${MAX:-}" "$BOUND_MS" "$N_NEG"; then
	if [ "$CLEAN" = ok ]; then
		echo "结论：PASS —— $N_GOT/$N_WANT 次切面板都拿到耗时，min/median/max = ${MIN}/${MED}/${MAX} ms（上限 ${BOUND_MS} ms），阴性对照 ${N_NEG} 条（应为 0）"
		rc=0
	else
		echo "结论：FAIL —— 判据过了但收尾不干净（cc 进程 pre=$PRE_CC post=${POST_CC:-?}，自己起的还在=$MINE）"
	fi
else
	echo "结论：FAIL —— 判据不成立：条数 $N_GOT/$N_WANT、max=${MAX:-?}ms（上限 ${BOUND_MS}）、阴性 ${N_NEG} 条（应为 0）；逐条看 $LOGDIR/"
fi
echo "日志：$LOGDIR/（positive-full.log / positive-times.tsv / negative.log / main.log）"
exit "$rc"
