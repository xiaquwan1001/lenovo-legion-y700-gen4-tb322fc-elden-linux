#!/bin/bash
# phosh-2018-fixture.sh — phosh !2018 夹具 runner 骨架（批次 1，草案 §5 A6 / §8 P0-5）
#
# 本骨架包含的用例（无设备窗口也能写/验的集合）：
#   F0 前置/基线（只读）：who / /usr/libexec/phosh sha / pids / greetd / divert / hold /
#                        orientation-lock 原值 / wlr-randr Transform+Scale
#   F1 部署+置档：put 被测件 + `phosh-install.sh --install` + `.phoshdebug` + `systemctl restart greetd`
#                 → 新 pid 唯一稳定 + /proc/<pid>/exe sha==$BIN_SHA + debug_env=OK →
#                 `wtype -k space` 解锁 → 在线会话总线写 `orientation-lock false` →
#                 `state-ctl set-mode 2` → `wlr-randr --transform 270` → 基线 state 断言
#   F2 四方向注入（L1）：SensorProxy D-Bus 替身发 left-up/bottom-up/right-up/normal/undefined，
#      断言 journal `Rotation suggestion: <orient>` + gdb SUGG/BUTTON（1/2/3）；阴性：normal/undefined
#      无建议、orientation-lock=true 不 claim/无建议、不注入无建议
#   F3 300 ms / 5 s 时序（L1）：替身 emit epoch 与 journal `Rotation suggestion:` 行 short-unix 时间戳之差；
#      5 s 后 expire（SUGG=(null)/BUTTON=0/journal none）；阴性：不注入 6 s 无 suggestion 行
#   F4 真实 tap 接受（L1）：对 N=1/2/3 三个建议方向各截帧找按钮 bbox → 逻辑坐标 tap → journal
#      `Rotation suggestion N accepted` + `Rotating DSI-1 to N` + wlr-randr Transform + BUTTON=0；
#      阴性：空白点/错误方向/无建议点击均不 accepted
#   F5a 横屏全屏 inhibit（L1）：全屏 app 前台 → journal `Rotation suggestion inhibited: 1 (landscape: 1)`
#      + `Claiming accelerometer: 0`/`Released`；state inhibited=1 claimed=0 desired=0 SUGG=(null) BUTTON=0；
#      关闭 app ⇒ inhibited=0 claimed=1 + 建议可再次出现；竖屏全屏（transform normal）只记录不判 PASS/FAIL
#   F5b maximized（L1）：GTK4 maximize app 前台 ⇒ 不抑制（inhibited=0 claimed=1），注入后建议仍出现；
#      对照 F5a（全屏=1 / 最大化=0）互斥自检
#   F5c overview（L1）：全屏 app 前台进 overview（KEY_LEFTMETA）⇒ `!overview` 使 inhibited=0 claimed=1；
#      退出 overview ⇒ inhibited 回 1；关 app ⇒ 0/claimed=1；overview 内建议出现与否只记录
#   F5d 锁屏 blank/亮屏（L1）：uinput-power 熄屏 ⇒ blanked、claimed=0 desired=0 SUGG=(null) BUTTON=0 +
#      `Claiming accelerometer: 0`/`Released`；亮回 ⇒ claimed=1；锁屏亮屏注入只记录策略实测不判 PASS/FAIL；
#      解锁后 shell=0 claimed=1 Transform 270
#   F5e SENSOR 档（L1）：set-mode 1 注入 ⇒ 自动旋转 Transform: 90、SUGG=(null) BUTTON=0、无 accepted；
#      切回 mode 2 注入另一方向 ⇒ 只出建议、transform 不变（互斥对照）
#   F6 一帧抖动（L1）：全屏 app 前台↔退出窗口的 journal 事件：inhibited 不出现额外翻转
#      （inhibit_flaps<=1）、建议不在 inhibited 期间非 0、无 <1 s 瞬时非 0；静止阴性 0 次跳变；
#      翻转前后各 3 帧落盘（f6-frames/）
#   F7 进程/日志纪律：pids==1、journal CRITICAL/assertion/claim 失败计数==0、无 coredump
#   F8 恢复读回：先 `restore_device`，再 9 项读回（stock sha/pids/greetd/divert/hold/
#                orientation-lock/transform/residual/iio-sensor-proxy）+ dpms/actual_brightness/
#                idle-delay；最后统一屏态终态（熄屏 + 读回 drm_dpms=Off）。
#
# 说明：F2/F3/F4/F5a/F5b/F5c/F5d/F5e/F6 需 SensorProxy 替身（L1）；F5d 另需 uinput-power（默认
#       phosh/out/tools/uinput-power，可 UINPUT_POWER= 覆盖）；F5a/F5b/F5c/F5d/F5e/F6 需同轮 F1
#       部署（或 --no-deploy 复用设备现件/已放测试 app、power 件）。
#
# 用法:
#   bash phosh-2018-fixture.sh --case F0,F1,F2,F3,F4,F5a,F5b,F5c,F5d,F5e,F6,F7,F8 --bin <被测件> --bin-sha <sha> \
#        [--out DIR] [--no-deploy] [--dry-run]
#   --case / CASES        逗号分隔（默认 F0,F1,F2,F3,F4,F5a,F5b,F5c,F5d,F5e,F6,F7,F8；`all` 同默认）
#   --bin  / BIN          被测 phosh 二进制（宿主路径）
#   --bin-sha / BIN_SHA   **必给**（缺 ⇒ rc=2：防拿旧件冒充，草案 §5 A6）
#   --out  / OUT          证据目录（默认 phosh/reports/artifacts/phosh-2018-fixture[-host]-<UTC>）
#   --no-deploy           跳过 F1 的部署（假设设备上已是 $BIN_SHA）
#   --dry-run             只打印将执行的远端命令；不连设备（缺 BIN_SHA 仍 rc=2）
# Env: TAB LOCK_WAIT SSH_TIMEOUT STOCK_SHA OUT_ROOT DEV_UID DEV_USER WAYLAND_DISP UINPUT_POWER
#
# 约定：
#   - **不**自己抢设备锁：调用方 `device/scripts/device-lock.sh -w 7200 bash phosh-2018-fixture.sh …`。
#   - `trap cleanup EXIT`：异常退出也撤件/恢复；cleanup/restore_device 均 idempotent（CLEANED/RESTORED 守卫）。
#   - orientation-lock 走**在线会话总线**读写（草案 §5 A8：`runuser … dbus-run-session` 另起总线写不到在线会话 dconf）。
#   - 证据（<OUT>）：summary.txt / plan.txt / who.txt / pre-state.txt / f1-setup.log /
#     f7-log-clean.txt / restore-verification.log / journal.txt
set -uo pipefail

SELF_DIR=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$SELF_DIR/../../../.." && pwd)
DCTL=${DCTL:-$ROOT/device/scripts/device-ctl}
STATE_CTL=${STATE_CTL:-$SELF_DIR/phosh-2018-state-ctl.sh}
INSTALL_SH=${INSTALL_SH:-$ROOT/phosh/scripts/phosh-install.sh}
DEV_UID=${DEV_UID:-1001}
DEV_USER=${DEV_USER:-xuqianhui1001}
DEV_HOME=${DEV_HOME:-/home/$DEV_USER}
RUN_DIR=${RUN_DIR:-/run/user/$DEV_UID}
WAYLAND_DISP=${WAYLAND_DISP:-wayland-0}
BUS_ADDR=${BUS_ADDR:-unix:path=$RUN_DIR/bus}
STOCK_SHA=${STOCK_SHA:-8f6dc44b86c049c91811f8f21f3b8cff7ef2ef3d05c64e9bdb610f95bbb6a69e}
GLOBAL_SCHEMA=${GLOBAL_SCHEMA:-org.gnome.settings-daemon.peripherals.touchscreen}
DEV_BIN=/tmp/phosh-2018-bin
DEV_STATE_CTL=/tmp/phosh-2018-state-ctl.sh
DEV_INSTALL_SH=/tmp/phosh-install.sh
DEV_APP=/tmp/phosh-2018-fixture-app.py
DEV_POWER=/tmp/phosh-2018-uinput-power
DEV_APP_LOG=/tmp/phosh-2018-fixture-app.log
FIXTURE_APP=${FIXTURE_APP:-$SELF_DIR/phosh-2018-fixture-app.py}
UINPUT_POWER=${UINPUT_POWER:-$ROOT/phosh/out/tools/uinput-power}
MOCK_SH=${SENSOR_MOCK_WRAPPER:-$ROOT/sensors-userspace/scripts/sensorproxy-mock.sh}
MOCK_DIR=${SENSOR_MOCK_DEV_DIR:-/tmp/sensorproxy-mock}
MOCK_FIFO=$MOCK_DIR/ctl.fifo
MOCK_LOG=$MOCK_DIR/emit.log

usage() {
	cat <<'EOF'
usage: phosh-2018-fixture.sh --bin <被测件> --bin-sha <sha256>
                             [--case F0,F1,F2,F3,F4,F5a,F5b,F5c,F5d,F5e,F6,F7,F8] [--out DIR] [--no-deploy] [--dry-run]
  可用 case：F0（基线只读） F1（部署+置档） F2（四方向注入） F3（300ms/5s 时序）
             F4（真实 tap 接受） F5a（横屏全屏 inhibit） F5b（maximized） F5c（overview）
             F5d（锁屏 blank/亮屏） F5e（SENSOR 档） F6（一帧抖动） F7（进程/日志纪律） F8（恢复读回）
  F2-F6 需要 SensorProxy 替身（L1）且需同轮 F1 已部署被测件（或 --no-deploy 复用设备现件）；
  F5d 另需 uinput-power（默认 phosh/out/tools/uinput-power，UINPUT_POWER 可覆盖）
EOF
}

BIN=${BIN:-}
BIN_SHA=${BIN_SHA:-}
NO_DEPLOY=${NO_DEPLOY:-0}
DRY=${DRY_RUN:-0}
OUT=${OUT:-}
CASES_RAW=${CASES:-F0,F1,F2,F3,F4,F5a,F5b,F5c,F5d,F5e,F6,F7,F8}

while [ $# -gt 0 ]; do
	case "$1" in
		--case) CASES_RAW=${2:-}; shift 2 ;;
		--case=*) CASES_RAW=${1#*=}; shift ;;
		--bin) BIN=${2:-}; shift 2 ;;
		--bin=*) BIN=${1#*=}; shift ;;
		--bin-sha) BIN_SHA=${2:-}; shift 2 ;;
		--bin-sha=*) BIN_SHA=${1#*=}; shift ;;
		--out) OUT=${2:-}; shift 2 ;;
		--out=*) OUT=${1#*=}; shift ;;
		--dry-run) DRY=1; shift ;;
		--no-deploy) NO_DEPLOY=1; shift ;;
		-h|--help) usage; exit 0 ;;
		*) echo "phosh-2018-fixture: 未知参数 $1" >&2; usage >&2; exit 2 ;;
	esac
done

# ---- 参数校验（先于任何 mkdir / 设备动作：缺 BIN_SHA 一律 rc=2）----
if [ -z "$BIN_SHA" ]; then
	echo "phosh-2018-fixture: 缺 BIN_SHA（--bin-sha 或 env BIN_SHA）；不指定被测件 sha 拒绝跑 ⇒ rc=2" >&2
	exit 2
fi
case "$BIN_SHA" in
	*[!0-9a-f]*|'') echo "phosh-2018-fixture: BIN_SHA 需为 64 位小写 hex sha256：$BIN_SHA" >&2; exit 2 ;;
esac
[ "${#BIN_SHA}" = 64 ] || { echo "phosh-2018-fixture: BIN_SHA 长度需 64：$BIN_SHA" >&2; exit 2; }

CASES_RAW=${CASES_RAW//all/F0,F1,F2,F3,F4,F5a,F5b,F5c,F5d,F5e,F6,F7,F8}
SELECTED=""
for _c in $(printf '%s' "$CASES_RAW" | tr ',' ' '); do
	case " F0 F1 F2 F3 F4 F5a F5b F5c F5d F5e F6 F7 F8 " in
		*" $_c "*) ;;
		*)
			echo "phosh-2018-fixture: 未知 case：$_c" >&2
			exit 2 ;;
	esac
	case " $SELECTED " in *" $_c "*) ;; *) SELECTED="$SELECTED $_c" ;; esac
done
CASES=""
for _c in F0 F1 F2 F3 F4 F5a F5b F5c F5d F5e F6 F7 F8; do
	case " $SELECTED " in *" $_c "*) CASES="$CASES $_c" ;; esac
done
[ -n "$CASES" ] || { echo "phosh-2018-fixture: case 列表为空" >&2; exit 2; }
NEED_MOCK=0
case " $CASES " in *" F2 "*|*" F3 "*|*" F4 "*|*" F5a "*|*" F5b "*|*" F5c "*|*" F5d "*|*" F5e "*|*" F6 "*) NEED_MOCK=1 ;; esac
NEED_APP=0
case " $CASES " in *" F5a "*|*" F5b "*|*" F5c "*|*" F6 "*) NEED_APP=1 ;; esac
NEED_POWER=0
case " $CASES " in *" F5d "*) NEED_POWER=1 ;; esac

if [ "$DRY" != 1 ]; then
	case " $CASES " in
		*" F1 "*)
			[ -n "$BIN" ] || { echo "phosh-2018-fixture: F1 需要 --bin（被测 phosh 二进制路径）" >&2; exit 2; }
			if [ "$NO_DEPLOY" != 1 ]; then
				[ -f "$BIN" ] || { echo "phosh-2018-fixture: 被测件不存在：$BIN" >&2; exit 2; }
				_got=$(sha256sum "$BIN" | awk '{print $1}')
				[ "$_got" = "$BIN_SHA" ] || { echo "phosh-2018-fixture: 被测件 sha 不符（got=$_got want=$BIN_SHA）" >&2; exit 2; }
			fi ;;
	esac
fi

TS=$(date -u +%Y%m%dT%H%M%SZ)
OUT_ROOT=${OUT_ROOT:-$ROOT/phosh/reports/artifacts}
if [ -z "$OUT" ]; then
	if [ "$DRY" = 1 ]; then OUT="$OUT_ROOT/phosh-2018-fixture-host-$TS"; else OUT="$OUT_ROOT/phosh-2018-fixture-$TS"; fi
fi
mkdir -p "$OUT"
SUMMARY="$OUT/summary.txt"
PLAN="$OUT/plan.txt"
JOURNAL="$OUT/journal.txt"
: > "$SUMMARY"
TMP=$(mktemp -d /tmp/phosh2018fixture.XXXXXX)
CLEANED=0
RESTORED=0
RESULT=FAIL
ORIG_LOCK=""
ORIG_DPMS=""
ORIG_BRIGHT=""
ORIG_IDLE=""
START_EPOCH=""
SCREEN_TEARDOWN_SH=${SCREEN_TEARDOWN_SH:-$ROOT/device/scripts/fixture-screen-teardown.sh}

AS_USER="setpriv --reuid=$DEV_UID --regid=$DEV_UID --init-groups env HOME=$DEV_HOME XDG_RUNTIME_DIR=$RUN_DIR DBUS_SESSION_BUS_ADDRESS=$BUS_ADDR"
WL_USER="setpriv --reuid=$DEV_UID --regid=$DEV_UID --init-groups env HOME=$DEV_HOME XDG_RUNTIME_DIR=$RUN_DIR WAYLAND_DISPLAY=$WAYLAND_DISP DBUS_SESSION_BUS_ADDRESS=$BUS_ADDR"

say() { printf '%s\n' "$*" | tee -a "$SUMMARY"; }

dc() {
	if [ "$DRY" = 1 ]; then
		printf '[dry-run] device-ctl %s\n' "$*"
		return 0
	fi
	LOCK_WAIT="${LOCK_WAIT:-120}" timeout -k 5 "${SSH_TIMEOUT:-60}" "$DCTL" "$@"
}
dc_ssh() { dc ssh "$1"; }

phosh_count() { dc_ssh 'ps -eo comm | grep -cx phosh' 2>/dev/null | tail -1 | tr -d '\r'; }
state_field() { printf '%s\n' "$1" | sed -n "s/.*$2=\([^ ]*\).*/\1/p" | head -1; }
gstate() { dc_ssh "sh $DEV_STATE_CTL state" 2>/dev/null | tr -d '\r' | grep -E '^STATE |^SUGG |^BUTTON ' || true; }
orient_lock_get() { dc_ssh "$AS_USER gsettings get $GLOBAL_SCHEMA orientation-lock 2>/dev/null" 2>/dev/null | tail -1 | tr -d '\r'; }
orient_lock_set() { dc_ssh "$AS_USER gsettings set $GLOBAL_SCHEMA orientation-lock $1 >/dev/null 2>&1 || true" >/dev/null 2>&1 || true; }
wlr_transform() { dc_ssh "$WL_USER wlr-randr --output DSI-1 2>/dev/null | grep -i 'Transform:'" 2>/dev/null | tail -1 | tr -d '\r'; }
wlr_scale() { dc_ssh "$WL_USER wlr-randr --output DSI-1 2>/dev/null | grep -i 'Scale:'" 2>/dev/null | tail -1 | tr -d '\r'; }
# 屏态读回（只读）：dpms / actual_brightness / idle-delay
screen_read() {
	case "$1" in
	dpms) dc_ssh 'cat /sys/class/drm/card*-DSI-1/dpms 2>/dev/null' 2>/dev/null | tail -1 | tr -d '\r' ;;
	brightness) dc_ssh 'cat /sys/class/backlight/*/actual_brightness 2>/dev/null' 2>/dev/null | tail -1 | tr -d '\r' ;;
	idle_delay) dc_ssh "$AS_USER gsettings get org.gnome.desktop.session idle-delay 2>/dev/null" 2>/dev/null | tail -1 | tr -d '\r' ;;
	esac
}
# 收尾统一屏态终态（restore 之后）：熄屏 + 读回 drm_dpms=Off（device/fixtures 统一入口）
teardown_screen() {
	if [ "$DRY" = 1 ]; then
		printf '[dry-run] bash %s --out %s\n' "$SCREEN_TEARDOWN_SH" "$OUT"
		return 0
	fi
	if [ ! -x "$SCREEN_TEARDOWN_SH" ]; then
		say "screen_teardown=FAIL reason=missing-helper $SCREEN_TEARDOWN_SH"
		return 4
	fi
	local tout rc=0
	tout=$(bash "$SCREEN_TEARDOWN_SH" --out "$OUT" 2>&1) || rc=$?
	mkdir -p "$OUT/logs" 2>/dev/null || true
	printf '%s\n' "$tout" >> "$OUT/logs/screen-teardown.log" 2>/dev/null || true
	printf '%s\n' "$tout" | grep -E '^(drm_dpms|bl_power|screen_off|screen_teardown|screen_teardown_reason)=' | tee -a "$SUMMARY"
	return "$rc"
}
journal_phosh() { dc_ssh "journalctl -b --since '@$1' --no-pager -o short-precise | grep -E 'phosh\\[[0-9]+\\]'" 2>/dev/null | tr -d '\r'; }
wait_for_log() {
	local pat="$1" timeout_s="${2:-10}" i
	for i in $(seq 1 $((timeout_s * 2))); do
		if journal_phosh "$START_EPOCH" | grep -E "$pat" >/dev/null; then return 0; fi
		sleep 0.5
	done
	return 1
}

# ---- SensorProxy 替身（L1 旋转输入；F2/F3/F4 用）----
MOCK_STARTED=0
mock_ready() {
	local st
	st=$("$MOCK_SH" status 2>/dev/null || true)
	printf '%s\n' "$st" | grep -q '^mock_ready=1$'
}
ensure_mock_up() {
	if [ "$DRY" = 1 ]; then echo "[dry-run] $MOCK_SH up"; return 0; fi
	mock_ready && { MOCK_STARTED=1; return 0; }
	[ -f "$MOCK_SH" ] || { say "mock=FAIL reason=missing-wrapper path=$MOCK_SH"; return 1; }
	local out rc=0
	out=$("$MOCK_SH" up 2>&1) || rc=$?
	printf '%s\n' "$out" | tail -20
	if [ "$rc" != 0 ]; then say "mock_up=FAIL rc=$rc"; return 1; fi
	MOCK_STARTED=1
	say "mock_up=OK"
	return 0
}
mock_down() {
	if [ "$DRY" = 1 ]; then echo "[dry-run] $MOCK_SH down"; return 0; fi
	local out rc=0
	out=$("$MOCK_SH" down 2>&1) || rc=$?
	printf '%s\n' "$out" | tail -12
	return "$rc"
}
mock_emit() {
	local orient=$1
	if [ "$DRY" = 1 ]; then echo "[dry-run] $MOCK_SH emit $orient"; return 0; fi
	"$MOCK_SH" emit "$orient" 2>&1
}
mock_emit_delayed() {
	local orient=$1 ms=${2:-150}
	if [ "$DRY" = 1 ]; then echo "[dry-run] printf 'orient=$orient, delay_ms=$ms' > $MOCK_FIFO"; return 0; fi
	dc_ssh "printf 'orient=$orient, delay_ms=$ms\\n' > $MOCK_FIFO" 2>&1
}

# ---- F5/F6 测试 app / power 件 / 位值 helpers ----
app_alive() { dc_ssh "ps -eo args= | grep -c '[p]hosh-2018-fixture-app.py'" 2>/dev/null | tail -1 | tr -d '\r'; }
stop_app() {
	if [ "$DRY" = 1 ]; then echo "[dry-run] stop_app: pkill -f [p]hosh-2018-fixture-app.py"; return 0; fi
	dc_ssh "pkill -f '[p]hosh-2018-fixture-app.py' >/dev/null 2>&1 || true" >/dev/null 2>&1 || true
	sleep 0.4
}
app_start() {
	local mode=$1
	if [ "$DRY" = 1 ]; then echo "[dry-run] $WL_USER nohup python3 $DEV_APP --mode $mode >$DEV_APP_LOG 2>&1 &"; return 0; fi
	stop_app
	dc_ssh "$WL_USER sh -c 'nohup python3 $DEV_APP --mode $mode >$DEV_APP_LOG 2>&1 & echo app_pid=\$!'" 2>&1 | tail -2
}
enum_vals_get() { dc_ssh "sh $DEV_STATE_CTL enum-vals" 2>/dev/null | tr -d '\r'; }
bitval() { printf '%s\n' "$1" | sed -n "s/^$2=//p" | head -1; }
wait_shell_bit() { # <timeout_s> <enum_name> <want 0|1> → 命中打印 state
	local timeout_s=$1 name=$2 want=$3 i ev bits v st sh
	ev=$(enum_vals_get)
	bits=$(bitval "$ev" "PHOSH_STATE_$name")
	[ -n "$bits" ] || { printf 'enum-missing:%s\n' "$name"; return 1; }
	for i in $(seq 1 $((timeout_s * 4))); do
		st=$(gstate)
		sh=$(state_field "$st" shell)
		if [ -n "$sh" ]; then
			v=$((sh & bits))
			if [ "$want" = 1 ] && [ "$v" -ne 0 ]; then printf '%s\n' "$st"; return 0; fi
			if [ "$want" = 0 ] && [ "$v" -eq 0 ]; then printf '%s\n' "$st"; return 0; fi
		fi
		sleep 0.25
	done
	printf '%s\n' "$st"
	return 1
}
wait_log_pattern() { # <since_epoch> <fixed_pattern> <timeout_s>
	local since=$1 pat=$2 timeout_s=${3:-10} i line
	for i in $(seq 1 $((timeout_s * 2))); do
		line=$(journal_since_unix "$since" "$pat")
		if [ -n "$line" ]; then printf '%s\n' "$line"; return 0; fi
		sleep 0.5
	done
	return 1
}

# wait_state_fields <timeout_s> <field> <want> [<field> <want> ...] → 命中打印 state 并 rc=0
wait_state_fields() {
	local timeout_s=$1; shift
	local i st ok j n args
	args=("$@")
	n=${#args[@]}
	for i in $(seq 1 $((timeout_s * 4))); do
		st=$(gstate)
		ok=1
		j=0
		while [ "$j" -lt "$n" ]; do
			[ "$(state_field "$st" "${args[$j]}")" = "${args[$((j + 1))]}" ] || ok=0
			j=$((j + 2))
		done
		if [ "$ok" = 1 ]; then printf '%s\n' "$st"; return 0; fi
		sleep 0.25
	done
	printf '%s\n' "$st"
	return 1
}

# journal_since_unix <since_epoch> [fixed_pattern] → short-unix 行（可带首匹配过滤）
journal_since_unix() {
	local since=$1 pat=${2:-}
	if [ -n "$pat" ]; then
		dc_ssh "journalctl -b --since '@$since' --no-pager -o short-unix | grep -E 'phosh\\[[0-9]+\\]' | grep -F '$pat' | head -1" 2>/dev/null | tr -d '\r'
	else
		dc_ssh "journalctl -b --since '@$since' --no-pager -o short-unix | grep -E 'phosh\\[[0-9]+\\]'" 2>/dev/null | tr -d '\r'
	fi
}
grab_frame() {
	local out=$1
	if [ "$DRY" = 1 ]; then echo "[dry-run] device-ctl grab $out"; return 0; fi
	dc grab "$out" >/dev/null 2>&1 || return 1
	[ -s "$out" ]
}
# png_diff_bbox <base.png> <frame.png> → "x0 y0 x1 y1 cx cy" 或 "none"（PNG 像素）
png_diff_bbox() {
	python3 - "$1" "$2" <<'PY'
import sys
try:
    import numpy as np
    from PIL import Image
except Exception as exc:
    print("error=%s" % exc); sys.exit(0)
a = np.asarray(Image.open(sys.argv[1]).convert("RGB"), dtype=np.int16)
b = np.asarray(Image.open(sys.argv[2]).convert("RGB"), dtype=np.int16)
if a.shape != b.shape:
    print("error=size_mismatch"); sys.exit(0)
m = (np.abs(a - b).max(axis=2) > 8)
if not m.any():
    print("none"); sys.exit(0)
ys, xs = np.where(m)
print("%d %d %d %d %d %d" % (xs.min(), ys.min(), xs.max(), ys.max(),
                             (xs.min() + xs.max()) // 2, (ys.min() + ys.max()) // 2))
PY
}

# ---- 恢复：撤件 + 还原（idempotent；F8 先调它再读回）----
restore_device() {
	[ "$RESTORED" = 1 ] && return 0
	RESTORED=1
	if [ "$MOCK_STARTED" = 1 ]; then
		mock_down >/dev/null 2>&1 || true
		MOCK_STARTED=0
	fi
	if [ "$DRY" = 1 ]; then
		printf '[dry-run] device-ctl ssh pkill -f [p]hosh-2018-fixture-app.py; rm -f /usr/libexec/phosh %s %s %s %s %s %s %s %s/.phoshdebug /usr/local/share/elden-phosh-build.txt\n' \
			"$DEV_BIN" "$DEV_STATE_CTL" "$DEV_INSTALL_SH" "$DEV_APP" "$DEV_POWER" "$DEV_APP_LOG" "$DEV_HOME"
		printf '[dry-run] device-ctl ssh apt-mark unhold phosh; dpkg-divert --rename --remove /usr/libexec/phosh（如存在）\n'
		printf '[dry-run] device-ctl ssh %s systemctl --user unset-environment G_MESSAGES_DEBUG\n' "$AS_USER"
		printf '[dry-run] device-ctl ssh systemctl restart greetd\n'
		printf '[dry-run] device-ctl ssh %s gsettings set %s orientation-lock %s（在线会话总线）\n' \
			"$AS_USER" "$GLOBAL_SCHEMA" "${ORIG_LOCK:-<原值>}"
		return 0
	fi
	dc_ssh "pkill -f '[p]hosh-2018-fixture-app.py' >/dev/null 2>&1 || true" >/dev/null 2>&1 || true
	dc_ssh "rm -f /usr/libexec/phosh $DEV_BIN $DEV_STATE_CTL $DEV_INSTALL_SH $DEV_APP $DEV_POWER $DEV_APP_LOG $DEV_HOME/.phoshdebug /usr/local/share/elden-phosh-build.txt 2>/dev/null; apt-mark unhold phosh >/dev/null 2>&1 || true; if dpkg-divert --list 2>/dev/null | grep -q elden-phosh-override; then dpkg-divert --package elden-phosh-override --divert /usr/libexec/phosh.dpkg-dist --rename --remove /usr/libexec/phosh >/dev/null 2>&1 || true; fi; rm -f /usr/libexec/phosh.dpkg-dist; $AS_USER systemctl --user unset-environment G_MESSAGES_DEBUG >/dev/null 2>&1 || true; systemctl restart greetd >/dev/null 2>&1 || true" >/dev/null 2>&1 || true
	if [ -n "${ORIG_LOCK:-}" ]; then
		orient_lock_set "$ORIG_LOCK"
		say "orientation_lock_restored=$(orient_lock_get) (original=$ORIG_LOCK)"
	fi
	if [ -n "${START_EPOCH:-}" ]; then
		journal_phosh "$((START_EPOCH - 1))" > "$JOURNAL" 2>/dev/null || true
	fi
}

cleanup() {
	[ "$CLEANED" = 1 ] && return 0
	CLEANED=1
	trap - INT TERM EXIT
	echo
	echo "== 恢复设备（撤件 + 还原）=="
	restore_device
	if ! teardown_screen; then
		[ "$RESULT" = PASS ] && RESULT=FAIL
	fi
	printf 'RESULT=%s\n' "$RESULT" >> "$SUMMARY"
	rm -rf "$TMP" 2>/dev/null || true
	echo "证据目录：$OUT"
	echo "摘要：$SUMMARY"
}

trap cleanup INT TERM EXIT

# ---- dry-run：只打印命令计划 ----
plan_cases() {
	{
		echo "# phosh-2018-fixture.sh --dry-run 计划（不连设备）"
		echo "ts_utc=$TS"
		echo "bin=${BIN:-<未给>}"
		echo "bin_sha=$BIN_SHA"
		echo "stock_sha=$STOCK_SHA"
		echo "cases=$CASES"
		echo "out=$OUT"
		echo "no_deploy=$NO_DEPLOY"
		echo
		for c in $CASES; do
			case "$c" in
				F0) cat <<EOF
== F0 前置/基线（只读）==
device-ctl who                                        # 必须含「在线（Linux）」
device-ctl ssh sha256sum /usr/libexec/phosh           # 须 = STOCK_SHA 或 BIN_SHA，否则拒绝继续
device-ctl ssh ps -eo comm | grep -cx phosh
device-ctl ssh systemctl is-active greetd
device-ctl ssh dpkg-divert --list | grep -c elden-phosh-override
device-ctl ssh apt-mark showhold
device-ctl ssh $AS_USER gsettings get $GLOBAL_SCHEMA orientation-lock   # 记 ORIG_LOCK（在线会话总线）
device-ctl ssh $WL_USER wlr-randr --output DSI-1      # Transform/Scale
EOF
					;;
				F1) cat <<EOF
== F1 部署+置档 ==
device-ctl put ${BIN:-<bin>} $DEV_BIN --mode 755
device-ctl put $STATE_CTL $DEV_STATE_CTL --mode 755
device-ctl put $INSTALL_SH $DEV_INSTALL_SH --mode 755        # --no-deploy 时跳过 install
device-ctl ssh sh $DEV_INSTALL_SH --install $DEV_BIN
device-ctl put <临时 .phoshdebug> $DEV_HOME/.phoshdebug --mode 644 --owner $DEV_UID:$DEV_UID
device-ctl put $FIXTURE_APP $DEV_APP --mode 755        # NEED_APP（F5a/F5b/F5c/F6）
device-ctl put $UINPUT_POWER $DEV_POWER --mode 755    # NEED_POWER（F5d）
device-ctl ssh systemctl restart greetd
轮询 ≤80 s：phosh pid 唯一且 != 旧 pid、/proc/<pid>/exe sha == $BIN_SHA、G_MESSAGES_DEBUG=all 在 environ
device-ctl ssh $WL_USER wtype -k space               # 解锁；journal Removing PHOSH_STATE_LOCKED|Shell state changed: 0
device-ctl ssh $AS_USER gsettings set $GLOBAL_SCHEMA orientation-lock false
device-ctl ssh sh $DEV_STATE_CTL set-mode 2
device-ctl ssh $WL_USER wlr-randr --output DSI-1 --transform 270
device-ctl ssh sh $DEV_STATE_CTL state               # 断言 mode=2 claimed=1 inhibited=0 blanked=0 shell=0 SUGG=(null) BUTTON=0
EOF
					;;
				F2) cat <<EOF
== F2 四方向注入（SensorProxy 替身，L1）==
$MOCK_SH up                          # 停 iio-sensor-proxy → 起替身（须在 F1 重启 greetd 之前）
$MOCK_SH emit left-up; printf 'orient=left-up, delay_ms=150' > $MOCK_FIFO   # 每个方向 ≥2 次，含一次慢发
等 ≤5 s：state SUGG orient=<orient> + BUTTON transform=1|2|3；journal `Rotation suggestion: <orient>`
等 ≤8 s expire：SUGG=(null)/BUTTON=0 + journal `Rotation suggestion: none`
阴性①：不注入 6 s 窗口无 suggestion 行
阴性②：emit normal / undefined → SUGG=(null)/BUTTON=0、无 suggestion 行
阴性③：orientation-lock=true → claimed=0、无建议；解锁后 claimed=1
EOF
					;;
				F3) cat <<EOF
== F3 300 ms / 5 s 时序（L1）==
reset-sugg → $MOCK_SH emit left-up → 取 $MOCK_LOG 末行 epoch= 与 journal short-unix `Rotation suggestion: left-up` 行时间戳差
判据：appear_delay ≤500 ms（>500 记 WARN）；expire_delay ≈5 s（4.0–6.5 s）；SUGG=(null)/BUTTON=0/journal none
阴性：不注入 6 s 窗口无 suggestion 行
EOF
					;;
				F4) cat <<EOF
== F4 真实 tap 接受（L1，uinput → libinput → phoc → GTK）==
对 N=1/2/3（left-up/bottom-up/right-up）：reset-sugg → transform 270 → grab pre → emit → 等 BUTTON=N
 → grab post → PNG diff 找按钮 bbox → PNG/scale = 逻辑坐标 → device-ctl tap
判据：journal `Rotation suggestion N accepted` + `Rotating DSI-1 to N` + wlr-randr Transform: 90|180|270 + BUTTON=0
阴性：空白点（无建议时点按钮位置）/ 错误方向（left-up 建议下点 right-up 按钮位置）/ 无建议点击 → 均不 accepted
EOF
					;;
				F5a) cat <<EOF
== F5a 横屏全屏 inhibit（L1）==
transform 270 + 全屏 app（$DEV_APP --mode fullscreen）前台
判据：journal inhibited: 1 (landscape: 1) + Claiming accelerometer: 0/Released；state inhibited=1 claimed=0 desired=0 SUGG=(null) BUTTON=0
关闭 app ⇒ inhibited=0 claimed=1 + 注入 left-up 建议再次出现
记录项（不判 PASS/FAIL）：transform normal 竖屏全屏的 inhibited/landscape
EOF
					;;
				F5b) cat <<EOF
== F5b maximized（L1）==
transform 270 + maximize app（$DEV_APP --mode maximize）前台
判据：inhibited=0 claimed=1；注入 left-up 建议出现（SUGG=left-up BUTTON=1，Transform 仍 270）
互斥自检：F5a 全屏=1 vs F5b 最大化=0
EOF
					;;
				F5c) cat <<EOF
== F5c overview（L1）==
全屏 app 前台（inhibited=1）→ device-ctl key 125 进 overview ⇒ shell OVERVIEW 位 + inhibited=0 claimed=1
overview 内注入 left-up 只记录（代码现状 overview 不抑制建议）
再 key 125 退出 overview ⇒ inhibited 回 1；关 app ⇒ inhibited=0 claimed=1
EOF
					;;
				F5d) cat <<EOF
== F5d 锁屏 blank/亮屏（L1）==
阴性/链路：亮屏未锁注入 left-up 出建议 → reset-sugg
uinput-power（$DEV_POWER --hold-ms 200）熄屏 ⇒ shell BLANKED 位 + claimed=0 desired=0 SUGG=(null) BUTTON=0 + journal Claiming accelerometer: 0/Released
屏灭注入 left-up 无建议；再 uinput-power 亮回 ⇒ claimed=1
锁屏亮屏注入只记录（策略 A/B/C 未裁决）；wtype space 解锁回 shell locked=0 claimed=1
EOF
					;;
				F5e) cat <<EOF
== F5e SENSOR 档（L1）==
set-mode 1 + 注入 left-up ⇒ wlr Transform: 90，SUGG=(null) BUTTON=0，无 accepted/suggestion 行
切回 set-mode 2 + transform 270 + 注入 bottom-up ⇒ SUGG=bottom-up BUTTON=2，Transform 仍 270
EOF
					;;
				F6) cat <<EOF
== F6 一帧抖动（L1 + 帧）==
建议 left-up 可见 → t0 启动全屏 app（inhibited 1，抓 3 帧）→ 关闭 app（inhibited 0，建议恢复，抓 3 帧）
journal 窗口事件解析：inhibit_flaps<=1、inhibited 期间无非零建议、无 <1 s 瞬时非零
阴性：静止窗口 3 s ⇒ neg_control_flaps=0
EOF
					;;
				F7) cat <<EOF
== F7 进程/日志纪律 ==
device-ctl ssh ps -eo comm | grep -cx phosh          # 须 1
device-ctl ssh journalctl -b --since @\$START_EPOCH | grep -E 'phosh\\[[0-9]+\\]' > journal.txt
计数：CRITICAL / assertion / Failed to claim accelerometer / Ignoring stale claim result 均须 0
device-ctl ssh coredumpctl list --since @\$START_EPOCH | grep -c phosh   # 须 0
EOF
					;;
				F8) cat <<EOF
== F8 恢复读回（9 项）==
先 restore_device（撤件 / divert / unhold / rm .phoshdebug / unset G_MESSAGES_DEBUG / restart greetd
 / 在线会话总线写回 orientation-lock=\${ORIG_LOCK}）
1) sha256sum /usr/libexec/phosh == $STOCK_SHA
2) ps -eo comm | grep -cx phosh == 1（轮询 ≤60 s）
3) systemctl is-active greetd == active
4) dpkg-divert --list | grep -c elden-phosh-override == 0
5) apt-mark showhold：无 phosh 且仍含 iio-sensor-proxy / libssc-bin / libssc2
6) gsettings get … orientation-lock == 原值（在线会话总线）
7) wlr-randr：Transform: 270 + Scale 行在
8) /tmp/{$DEV_BIN,$DEV_STATE_CTL,$DEV_INSTALL_SH} 与 $DEV_HOME/.phoshdebug 均不在、phosh environ 无 G_MESSAGES_DEBUG
9) systemctl is-active iio-sensor-proxy == active 且 HasAccelerometer == b true
EOF
					;;
			esac
			echo
		done
	} > "$PLAN"
	cat "$PLAN"
	say "dry_run=1 cases=$CASES bin_sha=$BIN_SHA out=$OUT"
	say "RESULT=DRY_RUN"
	printf 'RESULT=%s\n' "DRY_RUN" >> "$SUMMARY"
}

# ---- 用例实现 ----
case_f0() {
	say "== F0 前置/基线（只读）=="
	local who sha pids greetd divert holds tr scale
	if [ "$DRY" = 1 ]; then
		dc who
		dc_ssh 'sha256sum /usr/libexec/phosh 2>/dev/null | cut -d" " -f1'
		dc_ssh 'ps -eo comm | grep -cx phosh'
		dc_ssh 'systemctl is-active greetd'
		dc_ssh 'dpkg-divert --list 2>/dev/null | grep -c elden-phosh-override || true'
		dc_ssh 'apt-mark showhold 2>/dev/null'
		dc_ssh "$AS_USER gsettings get $GLOBAL_SCHEMA orientation-lock"
		dc_ssh "$WL_USER wlr-randr --output DSI-1"
		return 0
	fi
	who=$(dc who 2>&1 | tail -20)
	printf '%s\n' "$who" > "$OUT/who.txt"
	printf '%s\n' "$who" | grep -q '在线（Linux）' || { say "f0=FAIL reason=device-not-linux"; return 1; }
	sha=$(dc_ssh 'sha256sum /usr/libexec/phosh 2>/dev/null | cut -d" " -f1' | tail -1 | tr -d '\r')
	pids=$(phosh_count)
	greetd=$(dc_ssh 'systemctl is-active greetd 2>/dev/null' | tail -1 | tr -d '\r')
	divert=$(dc_ssh 'dpkg-divert --list 2>/dev/null | grep -c elden-phosh-override || true' | tail -1 | tr -d '\r')
	holds=$(dc_ssh 'apt-mark showhold 2>/dev/null' | tr -d '\r')
	ORIG_LOCK=$(orient_lock_get)
	ORIG_DPMS=$(screen_read dpms)
	ORIG_BRIGHT=$(screen_read brightness)
	ORIG_IDLE=$(screen_read idle_delay)
	tr=$(wlr_transform)
	scale=$(wlr_scale)
	START_EPOCH=$(dc_ssh 'date +%s' | tail -1 | tr -d '\r')
	[ -n "$START_EPOCH" ] && START_EPOCH=$((START_EPOCH - 1))
	{
		echo "when_utc=$TS"
		echo "phosh_sha=$sha"
		echo "phosh_pids=$pids"
		echo "greetd=$greetd"
		echo "divert_elden_phosh_override=$divert"
		echo "orientation_lock=$ORIG_LOCK"
		echo "drm_dpms=$ORIG_DPMS"
		echo "actual_brightness=$ORIG_BRIGHT"
		echo "idle_delay=$ORIG_IDLE"
		echo "wlr_$tr"
		echo "wlr_$scale"
		echo "-- apt-mark showhold --"
		printf '%s\n' "$holds"
	} > "$OUT/pre-state.txt"
	say "pre_phosh_sha=$sha stock_sha=$STOCK_SHA bin_sha=$BIN_SHA"
	say "pre_pids=$pids greetd=$greetd divert=$divert orientation_lock=${ORIG_LOCK:-none}"
	say "pre_$tr"
	say "pre_$scale"
	local ok=0
	if [ "$sha" = "$STOCK_SHA" ] || [ "$sha" = "$BIN_SHA" ]; then
		ok=1
	else
		say "f0=FAIL reason=phosh-sha-neither-stock-nor-bin got=$sha"
	fi
	[ "$ok" = 1 ] || return 1
	[ "$greetd" = active ] || { say "f0=FAIL reason=greetd-not-active status=$greetd"; return 1; }
	[ "${pids:-0}" -ge 1 ] 2>/dev/null || { say "f0=FAIL reason=no-phosh-pid pids=$pids"; return 1; }
	if printf '%s\n' "$holds" | grep -qx phosh; then say "f0=FAIL reason=phosh-unexpectedly-held"; return 1; fi
	say "f0=PASS"
	return 0
}

case_f1() {
	say "== F1 部署+置档 =="
	if [ "$DRY" = 1 ]; then
		dc put "$BIN" "$DEV_BIN" --mode 755
		dc put "$STATE_CTL" "$DEV_STATE_CTL" --mode 755
		[ "$NO_DEPLOY" = 1 ] || dc put "$INSTALL_SH" "$DEV_INSTALL_SH" --mode 755
		[ "$NO_DEPLOY" = 1 ] || dc_ssh "sh $DEV_INSTALL_SH --install $DEV_BIN"
		dc_ssh "$WL_USER wtype -k space"
		dc_ssh "$AS_USER gsettings set $GLOBAL_SCHEMA orientation-lock false"
		dc_ssh "sh $DEV_STATE_CTL set-mode 2"
		dc_ssh "$WL_USER wlr-randr --output DSI-1 --transform 270"
		dc_ssh "sh $DEV_STATE_CTL state"
		return 0
	fi
	printf 'export G_MESSAGES_DEBUG=all\n' > "$TMP/.phoshdebug"
	if [ "$NEED_MOCK" = 1 ]; then
		ensure_mock_up || { say "f1=FAIL reason=mock-up-failed"; return 1; }
	fi
	dc put "$STATE_CTL" "$DEV_STATE_CTL" --mode 755 >/dev/null || { say "f1=FAIL reason=put-state-ctl"; return 1; }
	if [ "$NO_DEPLOY" != 1 ]; then
		dc put "$BIN" "$DEV_BIN" --mode 755 >/dev/null || { say "f1=FAIL reason=put-bin"; return 1; }
		dc put "$INSTALL_SH" "$DEV_INSTALL_SH" --mode 755 >/dev/null || { say "f1=FAIL reason=put-install-sh"; return 1; }
		dc_ssh "sh $DEV_INSTALL_SH --install $DEV_BIN" 2>&1 | tee -a "$OUT/f1-setup.log" | tail -12
	fi
	dc put "$TMP/.phoshdebug" "$DEV_HOME/.phoshdebug" --mode 644 --owner "$DEV_UID:$DEV_UID" >/dev/null \
		|| { say "f1=FAIL reason=put-phoshdebug"; return 1; }
	if [ "$NEED_APP" = 1 ]; then
		[ -f "$FIXTURE_APP" ] || { say "f1=FAIL reason=missing-fixture-app $FIXTURE_APP"; return 1; }
		dc put "$FIXTURE_APP" "$DEV_APP" --mode 755 >/dev/null || { say "f1=FAIL reason=put-fixture-app"; return 1; }
	fi
	if [ "$NEED_POWER" = 1 ]; then
		[ -x "$UINPUT_POWER" ] || { say "f1=FAIL reason=missing-uinput-power $UINPUT_POWER"; return 1; }
		dc put "$UINPUT_POWER" "$DEV_POWER" --mode 755 >/dev/null || { say "f1=FAIL reason=put-uinput-power"; return 1; }
	fi
	local old_pid new_pid pids pids2 exe_sha try
	old_pid=$(dc_ssh 'pid=$(ps -eo pid=,comm= | awk "\$2==\"phosh\"{print \$1; exit}"); echo "${pid:-none}"' | tail -1 | tr -d '\r')
	dc_ssh 'systemctl restart greetd >/dev/null 2>&1; echo restart_issued=1' >/dev/null
	local phosh_pid=""
	for try in $(seq 1 40); do
		sleep 2
		pids=$(dc_ssh 'ps -eo pid=,comm= | awk "\$2==\"phosh\"{print \$1}"' 2>/dev/null | tr -d '\r' | tr '\n' ' ' | xargs 2>/dev/null || true)
		if [ "$(printf '%s\n' "$pids" | wc -w)" = 1 ] && [ -n "$pids" ] && [ "$pids" != "${old_pid:-none}" ]; then
			sleep 2
			pids2=$(dc_ssh 'ps -eo pid=,comm= | awk "\$2==\"phosh\"{print \$1}"' 2>/dev/null | tr -d '\r' | tr '\n' ' ' | xargs 2>/dev/null || true)
			if [ "$pids2" = "$pids" ]; then phosh_pid=$pids; break; fi
		fi
	done
	[ -n "$phosh_pid" ] || { say "f1=FAIL reason=phosh-pid-unstable old=$old_pid"; return 1; }
	new_pid=$phosh_pid
	exe_sha=$(dc_ssh "sha256sum /proc/$new_pid/exe 2>/dev/null | cut -d' ' -f1" | tail -1 | tr -d '\r')
	say "new_phosh_pid=$new_pid old=${old_pid:-none} exe_sha=$exe_sha"
	dc_ssh "tr '\\0' '\\n' < /proc/$new_pid/environ | grep -q '^G_MESSAGES_DEBUG=all$' && echo debug_env=OK || echo debug_env=MISSING" | tail -1 | tee -a "$SUMMARY"
	if [ "$NO_DEPLOY" != 1 ] && [ "$exe_sha" != "$BIN_SHA" ]; then
		say "f1=FAIL reason=exe-sha-mismatch got=$exe_sha want=$BIN_SHA"
		return 1
	fi
	START_EPOCH=$(dc_ssh 'date +%s' | tail -1 | tr -d '\r')
	[ -n "$START_EPOCH" ] && START_EPOCH=$((START_EPOCH - 1))

	# 解锁（无密码 ⇒ wtype 空格；不依赖 loginctl 的 LockedHint，看 journal 行）
	local unlocked=0
	for try in 1 2 3 4 5 6; do
		dc_ssh "$WL_USER wtype -k space" >/dev/null 2>&1 || true
		sleep 0.5
		if journal_phosh "$START_EPOCH" | grep -E 'Removing PHOSH_STATE_LOCKED|Shell state changed: 0$' >/dev/null; then unlocked=1; break; fi
	done
	say "unlock_via_wtype=$unlocked"
	# 在线会话总线写 orientation-lock（草案 §5 A8 坑）
	orient_lock_set false
	say "orientation_lock_now=$(orient_lock_get)"
	dc_ssh "sh $DEV_STATE_CTL set-mode 2" 2>&1 | tee -a "$SUMMARY" | tail -6
	sleep 1
	dc_ssh "$WL_USER wlr-randr --output DSI-1 --transform 270" 2>&1 | tee -a "$SUMMARY" | tail -5
	sleep 1
	wait_for_log 'Setting mode: 2' 5 || say "set_mode_log=MISSING"
	wait_for_log 'Claimed accelerometer' 10 || true

	local base st b_mode b_claimed b_inh b_blanked b_shell b_sugg b_btn
	base=$(gstate)
	printf '%s\n' "$base" | tee -a "$SUMMARY"
	b_mode=$(state_field "$base" mode); b_claimed=$(state_field "$base" claimed)
	b_inh=$(state_field "$base" inhibited); b_blanked=$(state_field "$base" blanked)
	b_shell=$(state_field "$base" shell); b_sugg=$(state_field "$base" orient)
	b_btn=$(state_field "$base" transform)
	say "baseline_vals mode=$b_mode claimed=$b_claimed inhibited=$b_inh blanked=$b_blanked shell=$b_shell sugg=$b_sugg button=$b_btn pids=$(phosh_count)"
	if [ "$b_mode" = 2 ] && [ "$b_claimed" = 1 ] && [ "$b_inh" = 0 ] && [ "$b_blanked" = 0 ] \
	   && [ "$b_shell" = 0 ] && [ "$b_sugg" = "(null)" ] && [ "$b_btn" = 0 ]; then
		say "baseline=PASS"
		say "f1=PASS"
		return 0
	fi
	say "baseline=FAIL"
	say "f1=FAIL reason=baseline-state-mismatch"
	return 1
}


F5A_INHIBITED=""
case_f5a() {
	say "== F5a 横屏全屏 inhibit（L1）=="
	local logf="$OUT/f5a-inhibit.log" ok=1 st stp base t0 j_on j_rel j_portrait tr dirs
	: > "$logf"
	if [ "$DRY" = 1 ]; then
		ensure_mock_up; app_start fullscreen
		dc_ssh "sh $DEV_STATE_CTL state"
		dc grab "$OUT/f5a-dry.png"; stop_app
		return 0
	fi
	ensure_mock_up || { say "f5a=FAIL reason=mock-up-failed"; return 1; }
	stop_app
	dc_ssh "sh $DEV_STATE_CTL reset-sugg" >/dev/null 2>&1 || true
	dc_ssh "$WL_USER wlr-randr --output DSI-1 --transform 270" >/dev/null 2>&1 || true
	dc_ssh "sh $DEV_STATE_CTL set-mode 2" >/dev/null 2>&1 || true
	st=$(wait_state_fields 8 mode 2 claimed 1 inhibited 0)
	printf 'baseline: %s\n' "$(printf '%s' "$st" | tr '\n' ' ')" >> "$logf"
	if [ "$(state_field "$st" claimed)" != 1 ] || [ "$(state_field "$st" inhibited)" != 0 ]; then
		printf 'baseline: FAIL (want claimed=1 inhibited=0)\n' >> "$logf"
		say "f5a=FAIL reason=baseline"
		return 1
	fi
	t0=$(dc_ssh 'date +%s.%N' | tail -1 | tr -d '\r')
	app_start fullscreen >> "$logf"
	st=$(wait_state_fields 8 inhibited 1 claimed 0 desired 0)
	printf 'fullscreen_state: %s\n' "$(printf '%s' "$st" | tr '\n' ' ')" >> "$logf"
	j_on=$(wait_log_pattern "$t0" 'Rotation suggestion inhibited: 1 (landscape: 1)' 12 || true)
	j_rel=$(wait_log_pattern "$t0" 'Claiming accelerometer: 0' 4 || true)
	[ -n "$j_rel" ] || j_rel=$(wait_log_pattern "$t0" 'Released accelerometer' 4 || true)
	tr=$(wlr_transform)
	printf 'fullscreen_log_on=%s log_release=%s transform=%s\n' "${j_on:-missing}" "${j_rel:+present}" "$tr" >> "$logf"
	if [ "$(state_field "$st" inhibited)" = 1 ] && [ "$(state_field "$st" claimed)" = 0 ] \
	   && [ "$(state_field "$st" desired)" = 0 ] && [ "$(state_field "$st" orient)" = "(null)" ] \
	   && [ "$(state_field "$st" transform)" = 0 ] && [ -n "$j_on" ] && [ -n "$j_rel" ]; then
		F5A_INHIBITED=1
		printf 'landscape_fullscreen: PASS\n' >> "$logf"
	else
		F5A_INHIBITED=0
		printf 'landscape_fullscreen: FAIL state=%s on=%s rel=%s\n' "$(printf '%s' "$st" | tr '\n' ' ')" "${j_on:+present}" "${j_rel:+present}" >> "$logf"
		ok=0
	fi

	# 记录项：竖屏全屏（transform normal）— 代码 landscape=FALSE ⇒ 期望 inhibited=0，不判 PASS/FAIL（草案 §7 未解 2）
	dc_ssh "$WL_USER wlr-randr --output DSI-1 --transform normal" >/dev/null 2>&1 || true
	sleep 1.2
	stp=$(gstate)
	j_portrait=$(journal_since_unix "$t0" 'Rotation suggestion inhibited: 0 (landscape: 0)')
	printf 'portrait_fullscreen_record: state=%s journal_landscape0=%s (only recorded)\n' \
		"$(printf '%s' "$stp" | tr '\n' ' ')" "${j_portrait:+present}" >> "$logf"

	# 回横屏确认抑制恢复，再关闭 app 验证恢复
	dc_ssh "$WL_USER wlr-randr --output DSI-1 --transform 270" >/dev/null 2>&1 || true
	wait_state_fields 6 inhibited 1 >/dev/null 2>&1 || true
	stop_app
	st=$(wait_state_fields 8 inhibited 0 claimed 1)
	printf 'after_close_state: %s\n' "$(printf '%s' "$st" | tr '\n' ' ')" >> "$logf"
	if [ "$(state_field "$st" inhibited)" != 0 ] || [ "$(state_field "$st" claimed)" != 1 ]; then
		printf 'after_close: FAIL (want inhibited=0 claimed=1)\n' >> "$logf"
		ok=0
	fi
	dc_ssh "sh $DEV_STATE_CTL reset-sugg" >/dev/null 2>&1 || true
	sleep 0.5
	mock_emit left-up >/dev/null 2>&1
	st=$(wait_state_fields 5 orient left-up transform 1)
	printf 'after_close_suggestion: %s\n' "$(printf '%s' "$st" | tr '\n' ' ')" >> "$logf"
	if [ "$(state_field "$st" orient)" = left-up ] && [ "$(state_field "$st" transform)" = 1 ]; then
		printf 'after_close_suggestion: PASS\n' >> "$logf"
	else
		printf 'after_close_suggestion: FAIL\n' >> "$logf"
		ok=0
	fi
	dc_ssh "sh $DEV_STATE_CTL reset-sugg" >/dev/null 2>&1 || true
	dc_ssh "$WL_USER wlr-randr --output DSI-1 --transform 270" >/dev/null 2>&1 || true
	stop_app
	if [ "$ok" = 1 ]; then say "f5a=PASS"; return 0; fi
	say "f5a=FAIL"
	return 1
}

case_f5b() {
	say "== F5b maximized 不抑制（L1）=="
	local logf="$OUT/f5b-maximized.log" ok=1 st base t0 tr alive rule
	: > "$logf"
	if [ "$DRY" = 1 ]; then
		ensure_mock_up; app_start maximize; dc_ssh "sh $DEV_STATE_CTL state"; stop_app; return 0
	fi
	ensure_mock_up || { say "f5b=FAIL reason=mock-up-failed"; return 1; }
	stop_app
	dc_ssh "sh $DEV_STATE_CTL reset-sugg" >/dev/null 2>&1 || true
	dc_ssh "$WL_USER wlr-randr --output DSI-1 --transform 270" >/dev/null 2>&1 || true
	st=$(wait_state_fields 8 mode 2 claimed 1 inhibited 0)
	printf 'baseline: %s\n' "$(printf '%s' "$st" | tr '\n' ' ')" >> "$logf"
	app_start maximize >> "$logf"
	sleep 2.0
	alive=$(app_alive)
	st=$(gstate)
	printf 'maximized_state: %s app_alive=%s\n' "$(printf '%s' "$st" | tr '\n' ' ')" "$alive" >> "$logf"
	if [ "${alive:-0}" -ge 1 ] 2>/dev/null && [ "$(state_field "$st" inhibited)" = 0 ] && [ "$(state_field "$st" claimed)" = 1 ]; then
		printf 'maximized_no_inhibit: PASS\n' >> "$logf"
	else
		printf 'maximized_no_inhibit: FAIL\n' >> "$logf"
		ok=0
	fi
	dc_ssh "sh $DEV_STATE_CTL reset-sugg" >/dev/null 2>&1 || true
	sleep 0.4
	mock_emit left-up >/dev/null 2>&1
	st=$(wait_state_fields 5 orient left-up transform 1)
	tr=$(wlr_transform)
	printf 'maximized_suggestion: state=%s transform=%s\n' "$(printf '%s' "$st" | tr '\n' ' ')" "$tr" >> "$logf"
	if [ "$(state_field "$st" orient)" = left-up ] && [ "$(state_field "$st" transform)" = 1 ] && printf '%s' "$tr" | grep -q 270; then
		printf 'maximized_suggestion: PASS\n' >> "$logf"
	else
		printf 'maximized_suggestion: FAIL\n' >> "$logf"
		ok=0
	fi
	if [ "${F5A_INHIBITED:-}" = 1 ]; then
		rule=PASS
	elif [ -z "${F5A_INHIBITED:-}" ]; then
		rule="SKIP(f5a-not-run)"
	else
		rule=FAIL
		ok=0
	fi
	printf 'inhibit_rule=%s (fullscreen=%s maximized=0)\n' "$rule" "${F5A_INHIBITED:-unset}" >> "$logf"
	dc_ssh "sh $DEV_STATE_CTL reset-sugg" >/dev/null 2>&1 || true
	stop_app
	dc_ssh "$WL_USER wlr-randr --output DSI-1 --transform 270" >/dev/null 2>&1 || true
	wait_state_fields 6 inhibited 0 claimed 1 >/dev/null 2>&1 || true
	if [ "$ok" = 1 ]; then say "f5b=PASS"; return 0; fi
	say "f5b=FAIL"
	return 1
}

case_f5c() {
	say "== F5c overview（L1）=="
	local logf="$OUT/f5c-overview.log" ok=1 st base t0 j_on ev ov_bits sh st_ov st_out tr i
	: > "$logf"
	if [ "$DRY" = 1 ]; then
		ensure_mock_up; app_start fullscreen; dc key 125; dc_ssh "sh $DEV_STATE_CTL state"; dc key 125; stop_app; return 0
	fi
	ensure_mock_up || { say "f5c=FAIL reason=mock-up-failed"; return 1; }
	ev=$(enum_vals_get)
	ov_bits=$(bitval "$ev" PHOSH_STATE_OVERVIEW)
	[ -n "$ov_bits" ] || { say "f5c=FAIL reason=no-OVERVIEW-enum"; return 1; }
	stop_app
	dc_ssh "sh $DEV_STATE_CTL reset-sugg" >/dev/null 2>&1 || true
	dc_ssh "$WL_USER wlr-randr --output DSI-1 --transform 270" >/dev/null 2>&1 || true
	st=$(wait_state_fields 8 mode 2 claimed 1 inhibited 0)
	printf 'baseline: %s\n' "$(printf '%s' "$st" | tr '\n' ' ')" >> "$logf"
	t0=$(dc_ssh 'date +%s.%N' | tail -1 | tr -d '\r')
	app_start fullscreen >> "$logf"
	st=$(wait_state_fields 8 inhibited 1 claimed 0)
	j_on=$(wait_log_pattern "$t0" 'Rotation suggestion inhibited: 1 (landscape: 1)' 8 || true)
	printf 'fullscreen_state: %s log_on=%s\n' "$(printf '%s' "$st" | tr '\n' ' ')" "${j_on:+present}" >> "$logf"
	dc key 125 >/dev/null 2>&1 || true
	local ov_seen=0
	for i in $(seq 1 24); do
		st=$(gstate)
		sh=$(state_field "$st" shell)
		if [ -n "$sh" ] && [ $((sh & ov_bits)) -ne 0 ]; then ov_seen=1; break; fi
		sleep 0.25
	done
	st_ov=$(wait_state_fields 6 inhibited 0 claimed 1 || true)
	printf 'overview_state: %s overview_bit=%s\n' "$(printf '%s' "$st_ov" | tr '\n' ' ')" "$ov_seen" >> "$logf"
	if [ "$ov_seen" = 1 ] && [ "$(state_field "$st_ov" inhibited)" = 0 ] && [ "$(state_field "$st_ov" claimed)" = 1 ]; then
		printf 'overview_overrides_inhibit: PASS\n' >> "$logf"
	else
		printf 'overview_overrides_inhibit: FAIL\n' >> "$logf"
		ok=0
	fi
	# overview 内注入：按代码现状（overview 不抑制建议）只记录，不判 PASS/FAIL
	dc_ssh "sh $DEV_STATE_CTL reset-sugg" >/dev/null 2>&1 || true
	sleep 0.4
	mock_emit left-up >/dev/null 2>&1
	sleep 1.2
	st=$(gstate)
	printf 'overview_suggestion_record: state=%s (only recorded; default policy overview does not inhibit suggestion)\n' \
		"$(printf '%s' "$st" | tr '\n' ' ')" >> "$logf"
	dc_ssh "sh $DEV_STATE_CTL reset-sugg" >/dev/null 2>&1 || true
	dc key 125 >/dev/null 2>&1 || true
	local ov_off=0
	for i in $(seq 1 24); do
		st=$(gstate)
		sh=$(state_field "$st" shell)
		if [ -n "$sh" ] && [ $((sh & ov_bits)) -eq 0 ]; then ov_off=1; break; fi
		sleep 0.25
	done
	st_out=$(wait_state_fields 6 inhibited 1 || true)
	printf 'overview_exit_state: %s overview_cleared=%s\n' "$(printf '%s' "$st_out" | tr '\n' ' ')" "$ov_off" >> "$logf"
	if [ "$ov_off" = 1 ] && [ "$(state_field "$st_out" inhibited)" = 1 ]; then
		printf 'overview_exit_restores_inhibit: PASS\n' >> "$logf"
	else
		printf 'overview_exit_restores_inhibit: FAIL\n' >> "$logf"
		ok=0
	fi
	stop_app
	st=$(wait_state_fields 8 inhibited 0 claimed 1 || true)
	printf 'after_close_state: %s\n' "$(printf '%s' "$st" | tr '\n' ' ')" >> "$logf"
	if [ "$(state_field "$st" inhibited)" = 0 ] && [ "$(state_field "$st" claimed)" = 1 ]; then
		printf 'after_close_restore: PASS\n' >> "$logf"
	else
		printf 'after_close_restore: FAIL\n' >> "$logf"
		ok=0
	fi
	dc_ssh "sh $DEV_STATE_CTL reset-sugg" >/dev/null 2>&1 || true
	dc_ssh "$WL_USER wlr-randr --output DSI-1 --transform 270" >/dev/null 2>&1 || true
	if [ "$ok" = 1 ]; then say "f5c=PASS"; return 0; fi
	say "f5c=FAIL"
	return 1
}

case_f5d() {
	say "== F5d 锁屏 blank/亮屏（L1）=="
	local logf="$OUT/f5d-lockscreen.log" ok=1 st ev lock_bits blank_bits t0 j_rel i sh blanked unblanked locked_now unlocked
	: > "$logf"
	if [ "$DRY" = 1 ]; then
		ensure_mock_up; dc_ssh "$DEV_POWER --hold-ms 200"; dc_ssh "$DEV_POWER --hold-ms 200"; return 0
	fi
	ensure_mock_up || { say "f5d=FAIL reason=mock-up-failed"; return 1; }
	[ -x "$UINPUT_POWER" ] || { say "f5d=FAIL reason=missing-uinput-power $UINPUT_POWER"; return 1; }
	ev=$(enum_vals_get)
	lock_bits=$(bitval "$ev" PHOSH_STATE_LOCKED)
	blank_bits=$(bitval "$ev" PHOSH_STATE_BLANKED)
	[ -n "$lock_bits" ] && [ -n "$blank_bits" ] || { say "f5d=FAIL reason=no-LOCKED/BLANKED-enum"; return 1; }
	stop_app
	dc_ssh "sh $DEV_STATE_CTL reset-sugg" >/dev/null 2>&1 || true
	dc_ssh "$WL_USER wlr-randr --output DSI-1 --transform 270" >/dev/null 2>&1 || true
	dc_ssh "sh $DEV_STATE_CTL set-mode 2" >/dev/null 2>&1 || true
	st=$(wait_state_fields 8 mode 2 claimed 1 inhibited 0)
	printf 'baseline: %s\n' "$(printf '%s' "$st" | tr '\n' ' ')" >> "$logf"
	mock_emit left-up >/dev/null 2>&1
	st=$(wait_state_fields 5 orient left-up transform 1 || true)
	printf 'pre_blank_suggestion: %s\n' "$(printf '%s' "$st" | tr '\n' ' ')" >> "$logf"
	if [ "$(state_field "$st" orient)" = left-up ] && [ "$(state_field "$st" transform)" = 1 ]; then
		printf 'pre_blank_suggestion: PASS\n' >> "$logf"
	else
		printf 'pre_blank_suggestion: FAIL\n' >> "$logf"
		ok=0
	fi
	dc_ssh "sh $DEV_STATE_CTL reset-sugg" >/dev/null 2>&1 || true
	sleep 0.5
	t0=$(dc_ssh 'date +%s.%N' | tail -1 | tr -d '\r')
	dc_ssh "$DEV_POWER --hold-ms 200" >/dev/null 2>&1 || true
	blanked=0
	for i in $(seq 1 32); do
		st=$(gstate)
		sh=$(state_field "$st" shell)
		if [ -n "$sh" ] && [ $((sh & blank_bits)) -ne 0 ]; then blanked=1; break; fi
		sleep 0.25
	done
	printf 'after_power_off: blanked=%s state=%s\n' "$blanked" "$(printf '%s' "$st" | tr '\n' ' ')" >> "$logf"
	st=$(wait_state_fields 6 claimed 0 desired 0 orient "(null)" || true)
	printf 'blanked_state: %s\n' "$(printf '%s' "$st" | tr '\n' ' ')" >> "$logf"
	j_rel=$(wait_log_pattern "$t0" 'Claiming accelerometer: 0' 5 || true)
	[ -n "$j_rel" ] || j_rel=$(wait_log_pattern "$t0" 'Released accelerometer' 5 || true)
	printf 'blanked_log_release=%s\n' "${j_rel:+present}" >> "$logf"
	if [ "$blanked" = 1 ] && [ "$(state_field "$st" claimed)" = 0 ] && [ "$(state_field "$st" desired)" = 0 ] \
	   && [ "$(state_field "$st" orient)" = "(null)" ] && [ "$(state_field "$st" transform)" = 0 ] && [ -n "$j_rel" ]; then
		printf 'blanked_hard: PASS\n' >> "$logf"
	else
		printf 'blanked_hard: FAIL\n' >> "$logf"
		ok=0
	fi
	mock_emit left-up >/dev/null 2>&1
	sleep 1.2
	st=$(gstate)
	printf 'blanked_inject_record: state=%s\n' "$(printf '%s' "$st" | tr '\n' ' ')" >> "$logf"
	if [ "$(state_field "$st" orient)" = "(null)" ] && [ "$(state_field "$st" transform)" = 0 ]; then
		printf 'blanked_inject_no_suggestion: PASS\n' >> "$logf"
	else
		printf 'blanked_inject_no_suggestion: FAIL\n' >> "$logf"
		ok=0
	fi
	dc_ssh "$DEV_POWER --hold-ms 200" >/dev/null 2>&1 || true
	unblanked=0
	for i in $(seq 1 32); do
		st=$(gstate)
		sh=$(state_field "$st" shell)
		if [ -n "$sh" ] && [ $((sh & blank_bits)) -eq 0 ]; then unblanked=1; break; fi
		sleep 0.25
	done
	printf 'after_power_on: unblanked=%s state=%s\n' "$unblanked" "$(printf '%s' "$st" | tr '\n' ' ')" >> "$logf"
	st=$(wait_state_fields 8 claimed 1 || true)
	sh=$(state_field "$st" shell)
	locked_now=0
	if [ -n "$sh" ] && [ $((sh & lock_bits)) -ne 0 ]; then locked_now=1; fi
	printf 'after_wake_record: locked_bit=%s state=%s\n' "$locked_now" "$(printf '%s' "$st" | tr '\n' ' ')" >> "$logf"
	dc_ssh "sh $DEV_STATE_CTL reset-sugg" >/dev/null 2>&1 || true
	sleep 0.4
	mock_emit left-up >/dev/null 2>&1
	sleep 1.2
	st=$(gstate)
	printf 'after_wake_suggestion_record: locked_bit=%s state=%s (only recorded; policy A/B/C undecided; locked_bit=0 means wake did not lock)\n' \
		"$locked_now" "$(printf '%s' "$st" | tr '\n' ' ')" >> "$logf"
	dc_ssh "sh $DEV_STATE_CTL reset-sugg" >/dev/null 2>&1 || true
	unlocked=0
	for i in 1 2 3 4 5 6; do
		dc_ssh "$WL_USER wtype -k space" >/dev/null 2>&1 || true
		sleep 0.5
		st=$(gstate)
		sh=$(state_field "$st" shell)
		if [ -n "$sh" ] && [ $((sh & lock_bits)) -eq 0 ]; then unlocked=1; break; fi
	done
	printf 'unlock_via_wtype=%s state=%s\n' "$unlocked" "$(printf '%s' "$st" | tr '\n' ' ')" >> "$logf"
	st=$(wait_state_fields 8 claimed 1 || true)
	if [ "$unlocked" = 1 ] && [ "$(state_field "$st" claimed)" = 1 ]; then
		printf 'wake_unlock_restore: PASS\n' >> "$logf"
	else
		printf 'wake_unlock_restore: FAIL unlocked=%s claimed=%s\n' "$unlocked" "$(state_field "$st" claimed)" >> "$logf"
		ok=0
	fi
	dc_ssh "sh $DEV_STATE_CTL reset-sugg" >/dev/null 2>&1 || true
	dc_ssh "$WL_USER wlr-randr --output DSI-1 --transform 270" >/dev/null 2>&1 || true
	if [ "$unblanked" != 1 ]; then ok=0; fi
	dc_ssh "sh $DEV_STATE_CTL set-mode 2" >/dev/null 2>&1 || true
	if [ "$ok" = 1 ]; then say "f5d=PASS"; return 0; fi
	say "f5d=FAIL"
	return 1
}

case_f5e() {
	say "== F5e SENSOR 档（L1）=="
	local logf="$OUT/f5e-sensor-mode.log" ok=1 st t0 tr j_acc j_sugg neg_st rot i
	: > "$logf"
	if [ "$DRY" = 1 ]; then
		ensure_mock_up; dc_ssh "sh $DEV_STATE_CTL set-mode 1"; mock_emit left-up
		dc_ssh "$WL_USER wlr-randr --output DSI-1"; dc_ssh "sh $DEV_STATE_CTL set-mode 2"; return 0
	fi
	ensure_mock_up || { say "f5e=FAIL reason=mock-up-failed"; return 1; }
	stop_app
	dc_ssh "sh $DEV_STATE_CTL reset-sugg" >/dev/null 2>&1 || true
	dc_ssh "$WL_USER wlr-randr --output DSI-1 --transform 270" >/dev/null 2>&1 || true
	dc_ssh "sh $DEV_STATE_CTL set-mode 1" >/dev/null 2>&1 || true
	st=$(wait_state_fields 8 mode 1 claimed 1 || true)
	printf 'sensor_mode_baseline: %s\n' "$(printf '%s' "$st" | tr '\n' ' ')" >> "$logf"
	sleep 0.6
	t0=$(dc_ssh 'date +%s.%N' | tail -1 | tr -d '\r')
	mock_emit left-up >/dev/null 2>&1
	rot=0
	for i in $(seq 1 24); do
		tr=$(wlr_transform)
		if printf '%s' "$tr" | grep -q 'Transform: 90'; then rot=1; break; fi
		sleep 0.25
	done
	sleep 0.4
	st=$(gstate)
	j_acc=$(journal_since_unix "$t0" 'Rotation suggestion 1 accepted')
	j_sugg=$(journal_since_unix "$t0" 'Rotation suggestion: left-up')
	printf 'sensor_mode_action: rot90=%s transform=%s state=%s accepted=%s suggestion_line=%s\n' \
		"$rot" "$tr" "$(printf '%s' "$st" | tr '\n' ' ')" "${j_acc:+present}" "${j_sugg:+present}" >> "$logf"
	if [ "$rot" = 1 ] && [ "$(state_field "$st" orient)" = "(null)" ] && [ "$(state_field "$st" transform)" = 0 ] \
	   && [ -z "$j_acc" ] && [ -z "$j_sugg" ]; then
		printf 'sensor_mode_auto_rotate: PASS\n' >> "$logf"
	else
		printf 'sensor_mode_auto_rotate: FAIL\n' >> "$logf"
		ok=0
	fi
	dc_ssh "sh $DEV_STATE_CTL set-mode 2" >/dev/null 2>&1 || true
	dc_ssh "$WL_USER wlr-randr --output DSI-1 --transform 270" >/dev/null 2>&1 || true
	dc_ssh "sh $DEV_STATE_CTL reset-sugg" >/dev/null 2>&1 || true
	wait_state_fields 8 mode 2 claimed 1 inhibited 0 >/dev/null 2>&1 || true
	sleep 0.5
	mock_emit bottom-up >/dev/null 2>&1
	neg_st=$(wait_state_fields 5 orient bottom-up transform 2 || true)
	tr=$(wlr_transform)
	printf 'suggest_mode_contrast: state=%s transform=%s\n' "$(printf '%s' "$neg_st" | tr '\n' ' ')" "$tr" >> "$logf"
	if [ "$(state_field "$neg_st" orient)" = bottom-up ] && [ "$(state_field "$neg_st" transform)" = 2 ] \
	   && printf '%s' "$tr" | grep -q 270; then
		printf 'suggest_mode_contrast: PASS\n' >> "$logf"
	else
		printf 'suggest_mode_contrast: FAIL\n' >> "$logf"
		ok=0
	fi
	dc_ssh "sh $DEV_STATE_CTL reset-sugg" >/dev/null 2>&1 || true
	dc_ssh "sh $DEV_STATE_CTL set-mode 2" >/dev/null 2>&1 || true
	dc_ssh "$WL_USER wlr-randr --output DSI-1 --transform 270" >/dev/null 2>&1 || true
	if [ "$ok" = 1 ]; then say "f5e=PASS"; return 0; fi
	say "f5e=FAIL"
	return 1
}

case_f6() {
	say "== F6 一帧抖动（L1 + 帧）=="
	local logf="$OUT/f6-jitter.log" jsonf="$OUT/f6-jitter.json" ok=1 st t0 t1 tneg frames i neg_ev
	: > "$logf"
	mkdir -p "$OUT/f6-frames"
	if [ "$DRY" = 1 ]; then
		ensure_mock_up; app_start fullscreen; dc grab "$OUT/f6-frames/dry.png"; stop_app; return 0
	fi
	ensure_mock_up || { say "f6=FAIL reason=mock-up-failed"; return 1; }
	stop_app
	dc_ssh "sh $DEV_STATE_CTL reset-sugg" >/dev/null 2>&1 || true
	dc_ssh "$WL_USER wlr-randr --output DSI-1 --transform 270" >/dev/null 2>&1 || true
	st=$(wait_state_fields 8 mode 2 claimed 1 inhibited 0)
	mock_emit left-up >/dev/null 2>&1
	st=$(wait_state_fields 5 orient left-up transform 1)
	printf 'pre_toggle_state: %s\n' "$(printf '%s' "$st" | tr '\n' ' ')" >> "$logf"
	t0=$(dc_ssh 'date +%s.%N' | tail -1 | tr -d '\r')
	app_start fullscreen >> "$logf"
	wait_state_fields 8 inhibited 1 claimed 0 orient "(null)" >/dev/null 2>&1 || true
	wait_log_pattern "$t0" 'Rotation suggestion inhibited: 1 (landscape: 1)' 8 >/dev/null 2>&1 || true
	frames=0
	for i in 1 2 3; do
		grab_frame "$OUT/f6-frames/inhibited-$i.png" && frames=$((frames + 1))
	done
	sleep 0.5
	stop_app
	wait_state_fields 8 inhibited 0 claimed 1 >/dev/null 2>&1 || true
	wait_state_fields 5 orient left-up transform 1 >/dev/null 2>&1 || true
	wait_log_pattern "$t0" 'Rotation suggestion inhibited: 0' 8 >/dev/null 2>&1 || true
	sleep 0.8
	for i in 1 2 3; do
		grab_frame "$OUT/f6-frames/after-$i.png" && frames=$((frames + 1))
	done
	t1=$(dc_ssh 'date +%s.%N' | tail -1 | tr -d '\r')
	journal_since_unix "$t0" > "$TMP/f6-events.txt" 2>/dev/null || true
	python3 - "$TMP/f6-events.txt" "$t0" "$t1" "$jsonf" "$logf" <<'PY' || ok=0
import json, re, sys
path, t0, t1, jsonf, logf = sys.argv[1:6]
t0, t1 = float(t0), float(t1)
events = []
for line in open(path, errors="replace"):
    m = re.match(r"^([0-9]+\.[0-9]+)\s+.*phosh\[[0-9]+\]:\s+(.*)$", line)
    if not m:
        continue
    ts = float(m.group(1)); msg = m.group(2)
    if ts < t0 or ts > t1:
        continue
    mi = re.match(r"Rotation suggestion inhibited: ([01])", msg)
    ms = re.match(r"Rotation suggestion: (none|[a-z-]+)$", msg)
    if mi:
        events.append((ts, "inhibit", int(mi.group(1))))
    elif ms:
        events.append((ts, "sugg", ms.group(1)))
inh = [e for e in events if e[1] == "inhibit"]
seq = [0] + [e[2] for e in inh]
ons = sum(1 for a, b in zip(seq, seq[1:]) if a == 0 and b == 1)
offs = sum(1 for a, b in zip(seq, seq[1:]) if a == 1 and b == 0)
flaps = max(0, ons - 1) + max(0, offs - 1)
inhib = 0
nonzero_while_inhib = 0
for ts, kind, val in events:
    if kind == "inhibit":
        inhib = val
    elif kind == "sugg" and val != "none" and inhib:
        nonzero_while_inhib += 1
transient = 0
cur = None
for ts, kind, val in events:
    if kind != "sugg":
        continue
    if val != "none":
        if cur is None:
            cur = ts
    else:
        if cur is not None and ts - cur < 1.0:
            transient += 1
        cur = None
ok = (flaps <= 1 and nonzero_while_inhib == 0 and transient == 0 and ons >= 1 and offs >= 1)
d = {
    "inhibit_flaps": flaps,
    "inhibit_on_events": ons,
    "inhibit_off_events": offs,
    "suggestion_nonzero_while_inhibited": nonzero_while_inhib,
    "suggestion_transient_lt_1s": transient,
    "events": [{"t": e[0], "kind": e[1], "value": e[2]} for e in events],
    "pass": ok,
}
open(jsonf, "w").write(json.dumps(d, ensure_ascii=False, indent=2) + "\n")
with open(logf, "a") as f:
    f.write("toggle_events=%d inhibit_events=%d(on=%d off=%d) inhibit_flaps=%d nonzero_while_inhib=%d transient=%d toggle=%s\n" % (
        len(events), len(inh), ons, offs, flaps, nonzero_while_inhib, transient, "PASS" if ok else "FAIL"))
sys.exit(0 if ok else 1)
PY
	dc_ssh "sh $DEV_STATE_CTL reset-sugg" >/dev/null 2>&1 || true
	sleep 0.4
	tneg=$(dc_ssh 'date +%s.%N' | tail -1 | tr -d '\r')
	sleep 3
	journal_since_unix "$tneg" > "$TMP/f6-neg.txt" 2>/dev/null || true
	neg_ev=$(grep -E 'phosh\[[0-9]+\]: Rotation suggestion inhibited:' "$TMP/f6-neg.txt" | wc -l | tr -d ' ')
	neg_ev=${neg_ev:-0}
	printf 'neg_control_inhibit_events=%s neg_control_flaps=%s\n' "$neg_ev" "$neg_ev" >> "$logf"
	if [ "$neg_ev" = 0 ]; then
		printf 'neg_control: PASS (0 flaps)\n' >> "$logf"
	else
		printf 'neg_control: FAIL\n' >> "$logf"
		ok=0
	fi
	printf 'frames=%s (expect 6)\n' "$frames" >> "$logf"
	if [ "$frames" != 6 ]; then ok=0; fi
	if [ -f "$jsonf" ]; then
		python3 - "$jsonf" "$neg_ev" "$ok" <<'PY'
import json, sys
p, neg, ok = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
d = json.load(open(p))
d["neg_control_flaps"] = neg
d["all_pass"] = bool(ok and d.get("pass"))
open(p, "w").write(json.dumps(d, ensure_ascii=False, indent=2) + "\n")
PY
	fi
	dc_ssh "sh $DEV_STATE_CTL reset-sugg" >/dev/null 2>&1 || true
	stop_app
	dc_ssh "$WL_USER wlr-randr --output DSI-1 --transform 270" >/dev/null 2>&1 || true
	if [ "$ok" = 1 ]; then say "f6=PASS"; return 0; fi
	say "f6=FAIL"
	return 1
}

case_f7() {
	say "== F7 进程/日志纪律 =="
	local pids crit assertion failed_claim stale coredump jt
	if [ "$DRY" = 1 ]; then
		dc_ssh 'ps -eo comm | grep -cx phosh'
		dc_ssh "journalctl -b --since '@\$START_EPOCH' --no-pager -o short-precise | grep -E 'phosh\\[[0-9]+\\]'"
		dc_ssh "coredumpctl list --no-pager --since '@\$START_EPOCH' 2>/dev/null | grep -c phosh || true"
		return 0
	fi
	[ -n "$START_EPOCH" ] || { say "f7=FAIL reason=no-start-epoch（F0/F1 未跑过 ⇒ 无法取 journal 窗口）"; return 1; }
	pids=$(phosh_count)
	jt="$TMP/f7-journal.txt"
	journal_phosh "$START_EPOCH" > "$jt" 2>/dev/null || true
	crit=$(grep -c 'CRITICAL' "$jt" || true)
	assertion=$(grep -c 'assertion' "$jt" || true)
	failed_claim=$(grep -c 'Failed to claim accelerometer' "$jt" || true)
	stale=$(grep -c 'Ignoring stale claim result' "$jt" || true)
	coredump=$(dc_ssh "command -v coredumpctl >/dev/null 2>&1 && coredumpctl list --no-pager --since '@$START_EPOCH' 2>/dev/null | grep -c phosh || echo 0" 2>/dev/null | tail -1 | tr -d '\r')
	{
		echo "phosh_pids=$pids"
		echo "journal_critical=$crit"
		echo "journal_assertion=$assertion"
		echo "journal_failed_claim=$failed_claim"
		echo "journal_ignoring_stale_claim=$stale"
		echo "coredump_phosh=${coredump:-0}"
		echo "journal_lines=$(wc -l < "$jt" | tr -d ' ')"
	} | tee -a "$SUMMARY" | tee "$OUT/f7-log-clean.txt"
	if [ "${pids:-0}" = 1 ] && [ "${crit:-1}" = 0 ] && [ "${assertion:-1}" = 0 ] \
	   && [ "${failed_claim:-1}" = 0 ] && [ "${stale:-1}" = 0 ] && [ "${coredump:-1}" = 0 ]; then
		say "f7=PASS"
		return 0
	fi
	say "f7=FAIL"
	return 1
}

case_f8() {
	say "== F8 恢复读回（9 项）=="
	if [ "$DRY" = 1 ]; then
		restore_device
		dc_ssh "journalctl -b --since '@\$START_EPOCH' --no-pager -o short-precise | grep -E 'phosh\\[[0-9]+\\]'" > "$JOURNAL"
		return 0
	fi
	restore_device
	[ -n "$START_EPOCH" ] || START_EPOCH=$(dc_ssh 'date +%s' | tail -1 | tr -d '\r')
	journal_phosh "$((START_EPOCH - 1))" > "$JOURNAL" 2>/dev/null || true

	local r="$OUT/restore-verification.log" sha pids greetd divert holds lock tr scale badtmpenv hasexists
	local active accel dpms bright idle td_dpms
	: > "$r"
	# 1) stock sha（轮询 ≤60 s：greetd 重启后 phosh 才起来）
	sha=""
	local i
	for i in $(seq 1 30); do
		sleep 2
		sha=$(dc_ssh 'sha256sum /usr/libexec/phosh 2>/dev/null | cut -d" " -f1' | tail -1 | tr -d '\r')
		[ "$sha" = "$STOCK_SHA" ] && break
	done
	# 2) pids==1
	pids=""
	for i in $(seq 1 30); do
		pids=$(phosh_count)
		[ "$pids" = 1 ] && break
		sleep 2
	done
	greetd=$(dc_ssh 'systemctl is-active greetd 2>/dev/null' | tail -1 | tr -d '\r')
	divert=$(dc_ssh 'dpkg-divert --list 2>/dev/null | grep -c elden-phosh-override || true' | tail -1 | tr -d '\r')
	holds=$(dc_ssh 'apt-mark showhold 2>/dev/null' | tr -d '\r')
	lock=$(orient_lock_get)
	tr=$(wlr_transform)
	scale=$(wlr_scale)
	bad=$(dc_ssh "for f in $DEV_BIN $DEV_STATE_CTL $DEV_INSTALL_SH $DEV_APP $DEV_POWER $DEV_APP_LOG $DEV_HOME/.phoshdebug; do [ -e \"\$f\" ] && echo \$f; done; true" 2>/dev/null | tr -d '\r' | tr '\n' ' ' | xargs 2>/dev/null || true)
	hasexists=$(dc_ssh 'pid=$(ps -eo pid=,comm= | awk "\$2==\"phosh\"{print \$1; exit}"); [ -n "$pid" ] && (tr "\0" "\n" < /proc/$pid/environ | grep -c "^G_MESSAGES_DEBUG=" || true) || echo none' 2>/dev/null | tail -1 | tr -d '\r')
	active=$(dc_ssh 'systemctl is-active iio-sensor-proxy 2>/dev/null || true' | tail -1 | tr -d '\r')
	accel=$(dc_ssh 'busctl --system get-property net.hadess.SensorProxy /net/hadess/SensorProxy net.hadess.SensorProxy HasAccelerometer 2>/dev/null || true' | tail -1 | tr -d '\r')
	dpms=$(screen_read dpms)
	bright=$(screen_read brightness)
	idle=$(screen_read idle_delay)

	local ok=0 fail_items=""
	{
		echo "when_utc=$TS"
		echo "1_phosh_sha=$sha (expect $STOCK_SHA)"
		echo "2_phosh_pids=$pids (expect 1)"
		echo "3_greetd=$greetd (expect active)"
		echo "4_divert_elden_phosh_override=$divert (expect 0)"
		echo "5_apt_hold_has_phosh=$(printf '%s\n' "$holds" | grep -cx phosh || true) (expect 0)"
		echo "5_apt_hold_has_iio=$(printf '%s\n' "$holds" | grep -cx iio-sensor-proxy || true) (expect >=1)"
		echo "5_apt_hold_has_libssc_bin=$(printf '%s\n' "$holds" | grep -cx libssc-bin || true) (expect >=1)"
		echo "5_apt_hold_has_libssc2=$(printf '%s\n' "$holds" | grep -cx libssc2 || true) (expect >=1)"
		echo "6_orientation_lock=$lock (expect ${ORIG_LOCK:-<F0 原值>})"
		echo "7_wlr_transform=$tr (expect Transform: 270) / scale=$scale"
		echo "8_residual_tmp=[$bad] (expect empty)"
		echo "8_phosh_environ_G_MESSAGES_DEBUG=$hasexists (expect 0)"
		echo "9_iio_sensor_proxy=$active (expect active)"
		echo "9_has_accelerometer=$accel (expect b true)"
		echo "10_drm_dpms=$dpms (expect ${ORIG_DPMS:-On})"
		echo "11_actual_brightness=$bright (expect ${ORIG_BRIGHT:-<F0 原值>})"
		echo "12_idle_delay=$idle (expect ${ORIG_IDLE:-<F0 原值>})"
	} | tee "$r"
	[ "$sha" = "$STOCK_SHA" ] || fail_items="$fail_items phosh_sha"
	[ "$pids" = 1 ] || fail_items="$fail_items phosh_pids"
	[ "$greetd" = active ] || fail_items="$fail_items greetd"
	[ "${divert:-1}" = 0 ] || fail_items="$fail_items divert"
	[ "$(printf '%s\n' "$holds" | grep -cx phosh || true)" = 0 ] || fail_items="$fail_items hold_phosh"
	[ "$(printf '%s\n' "$holds" | grep -cx iio-sensor-proxy || true)" -ge 1 ] || fail_items="$fail_items hold_iio"
	[ "$(printf '%s\n' "$holds" | grep -cx libssc-bin || true)" -ge 1 ] || fail_items="$fail_items hold_libssc_bin"
	[ "$(printf '%s\n' "$holds" | grep -cx libssc2 || true)" -ge 1 ] || fail_items="$fail_items hold_libssc2"
	if [ -n "${ORIG_LOCK:-}" ]; then [ "$lock" = "$ORIG_LOCK" ] || fail_items="$fail_items orientation_lock"; fi
	printf '%s' "$tr" | grep -q '270' || fail_items="$fail_items wlr_transform"
	[ -n "$scale" ] || fail_items="$fail_items wlr_scale"
	[ -z "$bad" ] || fail_items="$fail_items residual_tmp"
	[ "$hasexists" = 0 ] || fail_items="$fail_items phosh_env_debug"
	[ "$active" = active ] || fail_items="$fail_items iio_sensor_proxy"
	[ "$accel" = "b true" ] || fail_items="$fail_items has_accelerometer"
	[ "$dpms" = "${ORIG_DPMS:-On}" ] || fail_items="$fail_items drm_dpms"
	if [ -n "$ORIG_BRIGHT" ]; then [ "$bright" = "$ORIG_BRIGHT" ] || fail_items="$fail_items actual_brightness"; fi
	if [ -n "$ORIG_IDLE" ]; then [ "$idle" = "$ORIG_IDLE" ] || fail_items="$fail_items idle_delay"; fi
	# 统一屏态终态：restore 之后熄屏并读回 drm_dpms=Off
	if ! teardown_screen; then
		fail_items="$fail_items screen_teardown"
	fi
	td_dpms=$(screen_read dpms)
	echo "13_screen_teardown_dpms=$td_dpms (expect Off)" >> "$r"
	[ "$td_dpms" = Off ] || fail_items="$fail_items screen_teardown_dpms"
	if [ -z "$fail_items" ]; then
		ok=1
		say "f8=PASS restore_verification=12/12 screen_teardown=PASS(dpms=Off)"
		return 0
	fi
	say "f8=FAIL failed_items=$fail_items"
	echo "failed_items=$fail_items" >> "$r"
	return 1
}

case_f2() {
	say "== F2 四方向注入（SensorProxy 替身，L1）=="
	local logf="$OUT/f2-inject.log"
	: > "$logf"
	if [ "$DRY" = 1 ]; then
		ensure_mock_up
		dc_ssh "sh $DEV_STATE_CTL state"
		mock_emit left-up
		mock_emit_delayed bottom-up 150
		dc_ssh "journalctl -b --since '@\$START_EPOCH' --no-pager -o short-unix | grep -E 'phosh\\[[0-9]+\\]' | grep -F 'Rotation suggestion'"
		return 0
	fi
	ensure_mock_up || { say "f2=FAIL reason=mock-up-failed"; return 1; }
	local base ok=1 pair orient want t0 t0f out out2 st jt rc got_orient got_btn ex_orient ex_btn ex_j tneg neg_st neg_sugg neg_btn neg_j neg_claimed
	base=$(gstate)
	printf 'baseline: %s\n' "$(printf '%s' "$base" | tr '\n' ' ')" >> "$logf"
	if [ "$(state_field "$base" claimed)" != 1 ]; then
		say "f2=FAIL reason=not-claimed baseline=$(printf '%s' "$base" | tr '\n' ' ')"
		return 1
	fi

	for pair in left-up:1 bottom-up:2 right-up:3; do
		orient=${pair%%:*}; want=${pair##*:}
		dc_ssh "sh $DEV_STATE_CTL reset-sugg" >/dev/null 2>&1 || true
		sleep 0.6
		t0=$(dc_ssh 'date +%s' | tail -1 | tr -d '\r')
		t0f=$(dc_ssh 'date +%s.%N' | tail -1 | tr -d '\r')
		out=$(mock_emit "$orient" 2>&1); rc=$?
		out2=$(mock_emit_delayed "$orient" 150 2>&1)
		printf '== %s (expect BUTTON=%s) emit_rc=%s ==\n%s\n%s\n' "$orient" "$want" "$rc" "$out" "$out2" >> "$logf"
		if printf '%s\n%s\n' "$out" "$out2" | grep -q 'claimers=0'; then
			printf '%s: FAIL reason=no-claimer (mock emit claimers=0)\n' "$orient" >> "$logf"
			ok=0
		fi
		st=$(wait_state_fields 5 orient "$orient" transform "$want")
		got_orient=$(state_field "$st" orient); got_btn=$(state_field "$st" transform)
		jt=$(journal_since_unix "$t0f" "Rotation suggestion: $orient")
		printf 'state: %s | journal=%s\n' "$(printf '%s' "$st" | tr '\n' ' ')" "${jt:+present}" >> "$logf"
		if [ "$got_orient" = "$orient" ] && [ "$got_btn" = "$want" ] && [ -n "$jt" ]; then
			printf '%s: PASS (SUGG=%s BUTTON=%s journal=present)\n' "$orient" "$got_orient" "$got_btn" >> "$logf"
		else
			printf '%s: FAIL (SUGG=%s want=%s BUTTON=%s want=%s journal=%s)\n' "$orient" "$got_orient" "$orient" "$got_btn" "$want" "${jt:-missing}" >> "$logf"
			ok=0
		fi
		st=$(wait_state_fields 8 orient "(null)" transform 0)
		ex_orient=$(state_field "$st" orient); ex_btn=$(state_field "$st" transform)
		ex_j=$(journal_since_unix "$t0f" "Rotation suggestion: none")
		if [ "$ex_orient" = "(null)" ] && [ "$ex_btn" = 0 ] && [ -n "$ex_j" ]; then
			printf '%s: expire PASS\n' "$orient" >> "$logf"
		else
			printf '%s: expire FAIL (SUGG=%s BUTTON=%s journal_none=%s)\n' "$orient" "$ex_orient" "$ex_btn" "${ex_j:+present}" >> "$logf"
			ok=0
		fi
	done

	# 阴性①：不注入 6 s 窗口内无 suggestion 行
	dc_ssh "sh $DEV_STATE_CTL reset-sugg" >/dev/null 2>&1 || true
	sleep 0.6
	tneg=$(dc_ssh 'date +%s.%N' | tail -1 | tr -d '\r')
	sleep 6
	neg_st=$(gstate)
	neg_sugg=$(state_field "$neg_st" orient); neg_btn=$(state_field "$neg_st" transform)
	neg_j=$(journal_since_unix "$tneg" "Rotation suggestion:")
	if [ "$neg_sugg" = "(null)" ] && [ "$neg_btn" = 0 ] && [ -z "$neg_j" ]; then
		printf 'neg-no-inject: PASS\n' >> "$logf"
	else
		printf 'neg-no-inject: FAIL (SUGG=%s BUTTON=%s journal=%s)\n' "$neg_sugg" "$neg_btn" "${neg_j:+present}" >> "$logf"
		ok=0
	fi

	# 阴性②：错误方向 normal/undefined 不产生建议
	for orient in normal undefined; do
		dc_ssh "sh $DEV_STATE_CTL reset-sugg" >/dev/null 2>&1 || true
		sleep 0.4
		tneg=$(dc_ssh 'date +%s.%N' | tail -1 | tr -d '\r')
		out=$(mock_emit "$orient" 2>&1)
		sleep 1.5
		neg_st=$(gstate)
		neg_sugg=$(state_field "$neg_st" orient); neg_btn=$(state_field "$neg_st" transform)
		neg_j=$(journal_since_unix "$tneg" "Rotation suggestion:")
		if [ "$neg_sugg" = "(null)" ] && [ "$neg_btn" = 0 ] && [ -z "$neg_j" ]; then
			printf 'neg-%s: PASS (no suggestion)\n' "$orient" >> "$logf"
		else
			printf 'neg-%s: FAIL (SUGG=%s BUTTON=%s journal=%s)\n' "$orient" "$neg_sugg" "$neg_btn" "${neg_j:+present}" >> "$logf"
			ok=0
		fi
	done

	# 阴性③：orientation-lock=true ⇒ should_hint 假 ⇒ claimed=0、无建议
	tneg=$(dc_ssh 'date +%s.%N' | tail -1 | tr -d '\r')
	orient_lock_set true
	sleep 1.5
	neg_st=$(gstate)
	neg_sugg=$(state_field "$neg_st" orient); neg_btn=$(state_field "$neg_st" transform)
	neg_claimed=$(state_field "$neg_st" claimed)
	neg_j=$(journal_since_unix "$tneg" "Claiming accelerometer: 0")
	[ -n "$neg_j" ] || neg_j=$(journal_since_unix "$tneg" "Released accelerometer")
	if [ "$neg_claimed" = 0 ] && [ "$neg_sugg" = "(null)" ] && [ "$neg_btn" = 0 ]; then
		printf 'neg-lock: PASS claimed=0 SUGG=(null) BUTTON=0 journal_release=%s\n' "${neg_j:+present}" >> "$logf"
	else
		printf 'neg-lock: FAIL claimed=%s SUGG=%s BUTTON=%s\n' "$neg_claimed" "$neg_sugg" "$neg_btn" >> "$logf"
		ok=0
	fi
	tneg=$(dc_ssh 'date +%s.%N' | tail -1 | tr -d '\r')
	mock_emit left-up >/dev/null 2>&1
	sleep 1.5
	neg_st=$(gstate)
	neg_sugg=$(state_field "$neg_st" orient)
	neg_j=$(journal_since_unix "$tneg" "Rotation suggestion:")
	if [ "$neg_sugg" = "(null)" ] && [ -z "$neg_j" ]; then
		printf 'neg-lock-emit: PASS (no suggestion while locked)\n' >> "$logf"
	else
		printf 'neg-lock-emit: FAIL SUGG=%s journal=%s\n' "$neg_sugg" "${neg_j:+present}" >> "$logf"
		ok=0
	fi
	orient_lock_set false
	st=$(wait_state_fields 6 claimed 1)
	if [ "$(state_field "$st" claimed)" = 1 ]; then
		printf 'neg-lock-unlock: PASS claimed=1\n' >> "$logf"
	else
		printf 'neg-lock-unlock: FAIL claimed=%s\n' "$(state_field "$st" claimed)" >> "$logf"
		ok=0
	fi
	dc_ssh "sh $DEV_STATE_CTL reset-sugg" >/dev/null 2>&1 || true
	if [ "$ok" = 1 ]; then say "f2=PASS"; return 0; fi
	say "f2=FAIL"
	return 1
}

case_f3() {
	say "== F3 300 ms / 5 s 时序（L1）=="
	local tsv="$OUT/f3-timing.tsv"
	: > "$tsv"
	if [ "$DRY" = 1 ]; then
		ensure_mock_up
		dc_ssh "sh $DEV_STATE_CTL reset-sugg"
		mock_emit left-up
		dc_ssh "tail -1 $MOCK_LOG; journalctl -b --since '@\$START_EPOCH' --no-pager -o short-unix | grep -E 'phosh\\[[0-9]+\\]' | grep -F 'Rotation suggestion'"
		return 0
	fi
	ensure_mock_up || { say "f3=FAIL reason=mock-up-failed"; return 1; }
	local ok=1 t0f out mock_epoch line ts_sugg ts_none appear_ms expire_ms st i tneg neg_j verdict_a verdict_e
	dc_ssh "sh $DEV_STATE_CTL reset-sugg" >/dev/null 2>&1 || true
	sleep 0.6
	t0f=$(dc_ssh 'date +%s.%N' | tail -1 | tr -d '\r')
	out=$(mock_emit left-up 2>&1)
	mock_epoch=$(dc_ssh "tail -1 $MOCK_LOG 2>/dev/null" | sed -n 's/.*epoch=\([0-9.]*\).*/\1/p' | tail -1 | tr -d '\r')
	line=""
	for i in $(seq 1 40); do
		line=$(journal_since_unix "$t0f" "Rotation suggestion: left-up")
		[ -n "$line" ] && break
		sleep 0.1
	done
	{
		printf 'metric\tvalue\tunit\tverdict\n'
	} > "$tsv"
	if [ -z "$line" ] || [ -z "$mock_epoch" ]; then
		printf 'appear\tNA\tms\tFAIL\n' >> "$tsv"
		printf 'mock_epoch=%s line=%s\n' "${mock_epoch:-none}" "${line:-none}" >> "$tsv"
		say "f3=FAIL reason=no-suggestion-or-no-epoch"
		return 1
	fi
	ts_sugg=$(printf '%s\n' "$line" | awk '{print $1}')
	appear_ms=$(awk -v a="$ts_sugg" -v b="$mock_epoch" 'BEGIN{printf "%.1f", (a-b)*1000}')
	verdict_a=PASS
	awk -v v="$appear_ms" 'BEGIN{exit !(v>500)}' && verdict_a=WARN
	awk -v v="$appear_ms" 'BEGIN{exit !(v>1500)}' && { verdict_a=FAIL; ok=0; }
	ts_none=""
	for i in $(seq 1 80); do
		line=$(journal_since_unix "$t0f" "Rotation suggestion: none")
		[ -n "$line" ] && { ts_none=$(printf '%s\n' "$line" | awk '{print $1}'); break; }
		sleep 0.1
	done
	if [ -n "$ts_none" ]; then
		expire_ms=$(awk -v a="$ts_none" -v b="$ts_sugg" 'BEGIN{printf "%.1f", (a-b)*1000}')
		verdict_e=PASS
		awk -v v="$expire_ms" 'BEGIN{exit !(v<4000 || v>6500)}' && { verdict_e=FAIL; ok=0; }
	else
		expire_ms=NA; verdict_e=FAIL; ok=0
	fi
	st=$(gstate)
	local ex_orient ex_btn
	ex_orient=$(state_field "$st" orient); ex_btn=$(state_field "$st" transform)
	printf 'appear_delay\t%s\tms\t%s\n' "$appear_ms" "$verdict_a" >> "$tsv"
	printf 'expire_delay\t%s\tms\t%s\n' "$expire_ms" "$verdict_e" >> "$tsv"
	if [ "$ex_orient" = "(null)" ] && [ "$ex_btn" = 0 ]; then
		printf 'expire_state\tSUGG=%s BUTTON=%s\t-\tPASS\n' "$ex_orient" "$ex_btn" >> "$tsv"
	else
		printf 'expire_state\tSUGG=%s BUTTON=%s\t-\tFAIL\n' "$ex_orient" "$ex_btn" >> "$tsv"
		ok=0
	fi
	# 阴性：不注入 6 s 窗口无 suggestion 行
	dc_ssh "sh $DEV_STATE_CTL reset-sugg" >/dev/null 2>&1 || true
	sleep 0.6
	tneg=$(dc_ssh 'date +%s.%N' | tail -1 | tr -d '\r')
	sleep 6
	neg_j=$(journal_since_unix "$tneg" "Rotation suggestion:")
	if [ -z "$neg_j" ]; then
		printf 'neg_no_inject\t0\tlines\tPASS\n' >> "$tsv"
	else
		printf 'neg_no_inject\t1\tlines\tFAIL\n' >> "$tsv"
		ok=0
	fi
	if [ "$ok" = 1 ]; then say "f3=PASS appear_ms=$appear_ms expire_ms=$expire_ms"; return 0; fi
	say "f3=FAIL appear_ms=$appear_ms expire_ms=$expire_ms"
	return 1
}

case_f4() {
	say "== F4 真实 tap 接受（L1，uinput → libinput → phoc → GTK）=="
	local logf="$OUT/f4-tap.log"
	: > "$logf"
	mkdir -p "$OUT/f4-screenshots"
	if [ "$DRY" = 1 ]; then
		ensure_mock_up
		dc_ssh "sh $DEV_STATE_CTL state"
		dc grab "$OUT/f4-screenshots/dry.png"
		dc tap 100 100
		dc_ssh "sh $DEV_STATE_CTL button-anchor 1"
		return 0
	fi
	ensure_mock_up || { say "f4=FAIL reason=mock-up-failed"; return 1; }
	local ok=1 pair orient rest want deg pre post bbox st center scale_s scale t0 tneg neg_j
	local -A btn_center=()
	scale_s=$(wlr_scale)
	scale=$(printf '%s' "$scale_s" | sed -n 's/.*Scale: *\([0-9.]*\).*/\1/p' | head -1)
	if [ -z "$scale" ]; then say "f4=FAIL reason=no-scale (wlr-randr Scale)"; return 1; fi
	printf 'scale=%s\n' "$scale" >> "$logf"
	for pair in left-up:1:90 bottom-up:2:180 right-up:3:270; do
		orient=${pair%%:*}; rest=${pair#*:}; want=${rest%%:*}; deg=${rest##*:}
		dc_ssh "sh $DEV_STATE_CTL reset-sugg" >/dev/null 2>&1 || true
		dc_ssh "$WL_USER wlr-randr --output DSI-1 --transform normal" >/dev/null 2>&1 || true
		sleep 1.0
		pre="$OUT/f4-screenshots/pre-$want.png"
		post="$OUT/f4-screenshots/post-$want.png"
		grab_frame "$pre" || { printf 'N=%s: FAIL reason=grab-pre\n' "$want" >> "$logf"; ok=0; continue; }
		mock_emit "$orient" >/dev/null 2>&1
		st=$(wait_state_fields 5 orient "$orient" transform "$want")
		printf 'N=%s orient=%s state: %s\n' "$want" "$orient" "$(printf '%s' "$st" | tr '\n' ' ')" >> "$logf"
		if [ "$(state_field "$st" transform)" != "$want" ]; then
			printf 'N=%s: FAIL reason=button-not-visible (BUTTON=%s want=%s)\n' "$want" "$(state_field "$st" transform)" "$want" >> "$logf"
			ok=0; continue
		fi
		sleep 0.3
		grab_frame "$post" || { printf 'N=%s: FAIL reason=grab-post\n' "$want" >> "$logf"; ok=0; continue; }
		bbox=$(png_diff_bbox "$pre" "$post")
		printf 'N=%s: diff_bbox(png)=%s\n' "$want" "$bbox" >> "$logf"
		if [ "$bbox" = "none" ] || printf '%s' "$bbox" | grep -q '^error='; then
			printf 'N=%s: FAIL reason=button-not-in-screenshot bbox=%s\n' "$want" "$bbox" >> "$logf"
			ok=0; continue
		fi
		local bx0 by0 bx1 by1 bcx bcy lx ly
		read -r bx0 by0 bx1 by1 bcx bcy <<<"$bbox"
		lx=$(awk -v cx="$bcx" -v s="$scale" 'BEGIN{printf "%d", cx/s + 0.5}')
		ly=$(awk -v cy="$bcy" -v s="$scale" 'BEGIN{printf "%d", cy/s + 0.5}')
		btn_center[$want]="$lx $ly"
		printf 'N=%s: png_bbox=%s,%s,%s,%s logical_tap=(%s,%s)\n' "$want" "$bx0" "$by0" "$bx1" "$by1" "$lx" "$ly" >> "$logf"
		t0=$(dc_ssh 'date +%s.%N' | tail -1 | tr -d '\r')
		dc tap "$lx" "$ly" >/dev/null 2>&1; local tap_rc=$?
		sleep 1.2
		local j_acc j_rot tr_now st2
		j_acc=$(journal_since_unix "$t0" "Rotation suggestion $want accepted")
		j_rot=$(journal_since_unix "$t0" "Rotating DSI-1 to $want")
		tr_now=$(wlr_transform)
		st2=$(gstate)
		printf 'N=%s: tap_rc=%s accepted=%s rotating=%s transform=%s button=%s\n' "$want" "$tap_rc" "${j_acc:+present}" "${j_rot:+present}" "$tr_now" "$(state_field "$st2" transform)" >> "$logf"
		if [ -n "$j_acc" ] && [ -n "$j_rot" ] && printf '%s' "$tr_now" | grep -q "$deg" && [ "$(state_field "$st2" transform)" = 0 ]; then
			printf 'N=%s: accept PASS\n' "$want" >> "$logf"
		else
			printf 'N=%s: accept FAIL\n' "$want" >> "$logf"
			ok=0
		fi
		local anchor_line
		anchor_line=$(dc_ssh "sh $DEV_STATE_CTL button-anchor $want" 2>/dev/null | grep -E 'x =|x=' | tail -1 | tr -d '\r')
		printf 'N=%s: geometry_anchor=%s\n' "$want" "${anchor_line:-none}" >> "$logf"
		dc_ssh "$WL_USER wlr-randr --output DSI-1 --transform normal" >/dev/null 2>&1 || true
		dc_ssh "sh $DEV_STATE_CTL reset-sugg" >/dev/null 2>&1 || true
		sleep 0.8
	done

	# 阴性①：空白点（无建议时点按钮位置）→ 无 accepted、transform 不变
	dc_ssh "sh $DEV_STATE_CTL reset-sugg" >/dev/null 2>&1 || true
	dc_ssh "$WL_USER wlr-randr --output DSI-1 --transform normal" >/dev/null 2>&1 || true
	sleep 1.0
	local negc=${btn_center[1]:-}
	if [ -n "$negc" ]; then
		local nx ny tr_neg
		read -r nx ny <<<"$negc"
		t0=$(dc_ssh 'date +%s.%N' | tail -1 | tr -d '\r')
		dc tap "$nx" "$ny" >/dev/null 2>&1
		sleep 1.0
		neg_j=$(journal_since_unix "$t0" "accepted")
		tr_neg=$(wlr_transform)
		if [ -z "$neg_j" ] && printf '%s' "$tr_neg" | grep -q 'Transform: normal'; then
			printf 'neg-blank-tap: PASS (no accepted, transform normal)\n' >> "$logf"
		else
			printf 'neg-blank-tap: FAIL accepted=%s transform=%s\n' "${neg_j:+present}" "$tr_neg" >> "$logf"
			ok=0
		fi
	fi

	# 阴性②：错误方向（left-up 建议下点 right-up 按钮位置；位置重合则回落远角）
	dc_ssh "sh $DEV_STATE_CTL reset-sugg" >/dev/null 2>&1 || true
	dc_ssh "$WL_USER wlr-randr --output DSI-1 --transform normal" >/dev/null 2>&1 || true
	sleep 0.4
	mock_emit left-up >/dev/null 2>&1
	st=$(wait_state_fields 5 orient left-up transform 1)
	local cur=${btn_center[1]:-} other=${btn_center[3]:-} wx wy
	if [ -n "$other" ] && [ "$other" != "$cur" ]; then
		read -r wx wy <<<"$other"
		printf 'neg-wrong-dir: using right-up center (%s,%s)\n' "$wx" "$wy" >> "$logf"
	else
		wx=40; wy=40
		printf 'neg-wrong-dir: positions coincide; fallback far point (%s,%s)\n' "$wx" "$wy" >> "$logf"
	fi
	t0=$(dc_ssh 'date +%s.%N' | tail -1 | tr -d '\r')
	dc tap "$wx" "$wy" >/dev/null 2>&1
	sleep 1.0
	neg_j=$(journal_since_unix "$t0" "accepted")
	local tr_neg2
	tr_neg2=$(wlr_transform)
	if [ -z "$neg_j" ] && printf '%s' "$tr_neg2" | grep -q 'Transform: normal'; then
		printf 'neg-wrong-dir: PASS (no accepted, transform normal)\n' >> "$logf"
	else
		printf 'neg-wrong-dir: FAIL accepted=%s transform=%s\n' "${neg_j:+present}" "$tr_neg2" >> "$logf"
		ok=0
	fi
	dc_ssh "sh $DEV_STATE_CTL reset-sugg" >/dev/null 2>&1 || true
	dc_ssh "$WL_USER wlr-randr --output DSI-1 --transform 270" >/dev/null 2>&1 || true
	sleep 0.6
	if [ "$ok" = 1 ]; then say "f4=PASS"; return 0; fi
	say "f4=FAIL"
	return 1
}

# ---- 主流程 ----
say "start_utc=$TS target_bin_sha=$BIN_SHA stock_sha=$STOCK_SHA cases=$CASES out=$OUT dry_run=$DRY no_deploy=$NO_DEPLOY"

if [ "$DRY" = 1 ]; then
	plan_cases
	exit 0
fi

ALLCASES_OK=1
for c in $CASES; do
	case "$c" in
		F0) case_f0 || ALLCASES_OK=0 ;;
		F1) case_f1 || ALLCASES_OK=0 ;;
		F2) case_f2 || ALLCASES_OK=0 ;;
		F3) case_f3 || ALLCASES_OK=0 ;;
		F4) case_f4 || ALLCASES_OK=0 ;;
		F5a) case_f5a || ALLCASES_OK=0 ;;
		F5b) case_f5b || ALLCASES_OK=0 ;;
		F5c) case_f5c || ALLCASES_OK=0 ;;
		F5d) case_f5d || ALLCASES_OK=0 ;;
		F5e) case_f5e || ALLCASES_OK=0 ;;
		F6) case_f6 || ALLCASES_OK=0 ;;
		F7) case_f7 || ALLCASES_OK=0 ;;
		F8) case_f8 || ALLCASES_OK=0 ;;
	esac
done

if [ "$ALLCASES_OK" = 1 ]; then RESULT=PASS; else RESULT=FAIL; fi
say "cases=$CASES result=$RESULT"
cleanup
trap - INT TERM EXIT
cat "$SUMMARY"
[ "$RESULT" = PASS ]
