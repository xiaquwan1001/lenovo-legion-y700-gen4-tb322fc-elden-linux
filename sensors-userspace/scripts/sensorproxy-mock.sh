#!/bin/sh
# sensorproxy-mock.sh — net.hadess.SensorProxy 替身的宿主包装（phosh !2018 夹具 P0-2）
#
# 用法:
#   sensorproxy-mock.sh up              停真 iio-sensor-proxy → put 替身 → 起替身 → 等就绪
#   sensorproxy-mock.sh emit <orient>   触发一次方向发射（写控制 FIFO）
#                                       orient ∈ undefined|normal|bottom-up|left-up|right-up
#   sensorproxy-mock.sh down            杀替身 → 清空 /tmp/sensorproxy-mock → systemctl start iio-sensor-proxy → 读回
#   sensorproxy-mock.sh screen-teardown [--out DIR]  收尾屏态终态钩子（调 device/scripts/fixture-screen-teardown.sh）
#   sensorproxy-mock.sh status          替身/总线名/真 daemon/属性 现态
#   sensorproxy-mock.sh selftest        离线自测（假 device-ctl；不碰设备）
#   sensorproxy-mock.sh [--dry-run] <子命令>   只打印将执行的远端命令（宿主侧自检，不连设备）
#
# 口径与约束：
#   - 需设备在线 Linux；替身以 root 跑（device-ctl ssh 默认 root；系统总线上 own
#     net.hadess.SensorProxy 的 D-Bus policy 只放行 root / iio-sensor-proxy）。**未上机验证**。
#   - 抢名失败即退（替身 rc=3）：本包装**不** kill -9 真 daemon 绕过，只重试一次
#     `systemctl stop iio-sensor-proxy`（防 D-Bus 激活把真 daemon 又拉起来）。
#   - idempotent：`up` 先停掉已有替身；`down` 无条件 `systemctl start iio-sensor-proxy` 并不
#     固定读回断言：`systemctl is-active iio-sensor-proxy` = active、`HasAccelerometer` = b true、
#     `ps -eo comm | grep -c '^iio-sensor-pro'` ≥ 1、`mock_proc=0`、`/tmp/sensorproxy-mock` 已清空（residue_dir=absent）。
#   - 屏态终态钩子：替身自身**不**代替调用方熄屏；调用方夹具在 `down` 之后统一执行
#     `sensorproxy-mock.sh screen-teardown --out <证据目录>`（封装 device/scripts/fixture-screen-teardown.sh），
#     要求读回 drm_dpms=Off / bl_power=4。
#   - 调用方一般在 `device/scripts/device-lock.sh -w …` 里跑（DEVICE_LOCK_HELD=1 由 device-ctl 继承，不重复抢锁）。
#
# Env（全部可覆盖；路径由 $(dirname "$0")/仓根派生，不写死家目录/序列号）:
#   DC                       device-ctl 路径（默认 <repo>/device/scripts/device-ctl）
#   SENSOR_MOCK_PY           替身源文件（默认 <本目录>/sensorproxy-mock.py）
#   SENSOR_MOCK_DEV_DIR      设备侧运行目录（默认 /tmp/sensorproxy-mock）
#   SENSOR_MOCK_SCRIPT       宿主侧序列文件（给了就 put 到设备并以 --script 传入）
#   SENSOR_MOCK_OPTS         附加给替身的参数（原样拼到 python3 命令行）
#   SENSOR_MOCK_PURGE=1      down 时连 emit.log 一起删（默认保留日志当证据）
#   SENSOR_MOCK_DRY_RUN=1    同 --dry-run
#   TAB / LOCK_WAIT / SSH_TIMEOUT / READY_WAIT / BUS_WAIT / RESTORE_WAIT
set -eu

SELF_DIR=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
ROOT=$(CDPATH= cd -- "$SELF_DIR/../.." && pwd)
DC=${DC:-$ROOT/device/scripts/device-ctl}
MOCK_PY=${SENSOR_MOCK_PY:-$SELF_DIR/sensorproxy-mock.py}
DEV_DIR=${SENSOR_MOCK_DEV_DIR:-/tmp/sensorproxy-mock}
DEV_PY=$DEV_DIR/sensorproxy-mock.py
DEV_CTL_FIFO=$DEV_DIR/ctl.fifo
DEV_LOG=$DEV_DIR/emit.log
DEV_READY=$DEV_DIR/ready
DEV_PID=$DEV_DIR/mock.pid
DEV_OUT=$DEV_DIR/mock.out
READY_WAIT=${READY_WAIT:-15}
BUS_WAIT=${BUS_WAIT:-15}
RESTORE_WAIT=${RESTORE_WAIT:-15}
SSH_TIMEOUT=${SSH_TIMEOUT:-90}
DRY=${SENSOR_MOCK_DRY_RUN:-0}

say() { printf '%s\n' "$*"; }
die() { say "$*"; exit 1; }

usage() {
	cat <<'EOF'
usage: sensorproxy-mock.sh [--dry-run] up|emit <orient>|down|status|screen-teardown [--out DIR]|selftest
  up              停真 iio-sensor-proxy → put 替身 → 起替身 → 等就绪
  emit <orient>   触发一次方向发射（undefined|normal|bottom-up|left-up|right-up）
  down            杀替身 → 清空 /tmp/sensorproxy-mock → systemctl start iio-sensor-proxy → 读回断言
  screen-teardown [--out DIR]  收尾屏态终态钩子（替身自身不熄屏；调用方在 down 后调它，读回 dpms=Off）
  status          替身/总线名/真 daemon/属性 现态
  selftest        离线自测（假设备-ctl；不碰设备）
EOF
}

# 远端命令统一入口：dry-run 时只把将执行的命令打到 stderr（stdout 留给真实读数）。
dc() {
	if [ "$DRY" = 1 ]; then
		printf '[dry-run] device-ctl %s\n' "$*" >&2
		return 0
	fi
	LOCK_WAIT="${LOCK_WAIT:-120}" timeout -k 5 "$SSH_TIMEOUT" "$DC" "$@"
}
dc_ssh() { dc ssh "$1"; }

wait_until() { # wait_until <秒> <描述> <判断函数…>
	_wait_s=$1; _wait_desc=$2; shift 2
	[ "$DRY" = 1 ] && return 0
	_i=0
	while [ "$_i" -lt $((_wait_s * 2)) ]; do
		if "$@" >/dev/null 2>&1; then return 0; fi
		_i=$((_i + 1)); sleep 0.5
	done
	say "wait_timeout=$_wait_desc"
	return 1
}

bus_owner() { # system bus 上 net.hadess.SensorProxy 的 owner pid（空 / '-' = 无人持有）
	dc_ssh 'busctl --system list --no-pager --no-legend 2>/dev/null | awk "\$1==\"net.hadess.SensorProxy\"{print \$2}" | head -1' | tail -1 | tr -d '\r'
}
bus_name_free() {
	_p=$(bus_owner || true)
	[ -z "$_p" ] || [ "$_p" = "-" ]
}

stop_mock() { # 先按 pidfile 杀，再按 argv 模式兜底（字符组避免自匹配）
	dc_ssh 'if [ -f '"$DEV_PID"' ]; then p=$(cat '"$DEV_PID"' 2>/dev/null || true); [ -n "$p" ] && kill "$p" 2>/dev/null || true; fi
for p in $(ps -eo pid=,args= | awk "/[s]ensorproxy-mock.py/{print \$1}"); do kill "$p" 2>/dev/null || true; done
i=0
while [ $i -lt 25 ]; do
  if ! ps -eo args= | grep -q "[s]ensorproxy-mock.py"; then echo mock_stopped=1; exit 0; fi
  i=$((i + 1)); sleep 0.2
done
echo mock_stopped=0; exit 0' | tr -d '\r'
}

start_mock_once() { # rc 0 就绪；3 替身自己退出；4 超时
	dc_ssh "mkdir -p $DEV_DIR; rm -f $DEV_READY $DEV_PID $DEV_LOG; nohup python3 $DEV_PY --bus system --initial normal --control-fifo $DEV_CTL_FIFO --log $DEV_LOG --ready-file $DEV_READY --pidfile $DEV_PID${SENSOR_MOCK_EXTRA_ARGS:-} > $DEV_OUT 2>&1 < /dev/null & echo mock_started=\$!" >/dev/null
	[ "$DRY" = 1 ] && return 0
	_res=$(dc_ssh "i=0
while [ \$i -lt $((READY_WAIT * 4)) ]; do
  if [ -f $DEV_READY ]; then echo ready; exit 0; fi
  if ! ps -eo args= | grep -q '[s]ensorproxy-mock.py'; then echo exited; exit 3; fi
  i=\$((i + 1)); sleep 0.25
done
echo timeout; exit 4" | tail -1 | tr -d '\r' || true)
	case "$_res" in
		ready) return 0 ;;
		exited) return 3 ;;
		*) return 4 ;;
	esac
}

cmd_up() {
	[ -f "$MOCK_PY" ] || die "up=FAIL reason=missing-mock-py path=$MOCK_PY"
	if [ -n "${SENSOR_MOCK_SCRIPT:-}" ]; then
		[ -f "$SENSOR_MOCK_SCRIPT" ] || die "up=FAIL reason=missing-script path=$SENSOR_MOCK_SCRIPT"
		SENSOR_MOCK_EXTRA_ARGS=" --script $DEV_DIR/script.txt"
	else
		SENSOR_MOCK_EXTRA_ARGS=""
	fi
	[ -n "${SENSOR_MOCK_OPTS:-}" ] && SENSOR_MOCK_EXTRA_ARGS="$SENSOR_MOCK_EXTRA_ARGS $SENSOR_MOCK_OPTS"
	SENSOR_MOCK_EXTRA_ARGS="${SENSOR_MOCK_EXTRA_ARGS:-}"

	if [ "$DRY" != 1 ]; then
		_who=$(dc who 2>&1 | tail -20 || true)
		printf '%s\n' "$_who" | grep -q '在线（Linux）' || die "up=FAIL reason=device-not-linux"
	fi

	stop_mock >/dev/null || true
	# device-ctl put 的原子落点先写 <dst>.dctl-new（同目录），目标目录必须先存在
	dc_ssh "mkdir -p $DEV_DIR" >/dev/null
	dc put "$MOCK_PY" "$DEV_PY" --mode 755 >/dev/null
	if [ -n "${SENSOR_MOCK_SCRIPT:-}" ]; then
		dc put "$SENSOR_MOCK_SCRIPT" "$DEV_DIR/script.txt" --mode 644 >/dev/null
	fi

	dc_ssh 'systemctl stop iio-sensor-proxy >/dev/null 2>&1 || true'
	if ! wait_until "$BUS_WAIT" bus_name_free bus_name_free; then
		die "up=FAIL reason=bus-name-still-owned owner=$(bus_owner || true)"
	fi

	_attempt=1
	while :; do
		_rc=0
		start_mock_once || _rc=$?
		[ "$_rc" = 0 ] && break
		if [ "$_rc" = 3 ] && [ "$_attempt" -lt 2 ]; then
			# 多半是 D-Bus 激活把真 daemon 拉了回来：再停一次服务后重试（不 kill -9）
			say "up_retry=1 reason=mock-exited_before_ready attempt=$_attempt"
			dc_ssh 'systemctl stop iio-sensor-proxy >/dev/null 2>&1 || true'
			wait_until "$BUS_WAIT" bus_name_free bus_name_free || true
			_attempt=$((_attempt + 1))
			continue
		fi
		say "up=FAIL reason=mock-not-ready rc=$_rc"
		dc_ssh "tail -5 $DEV_OUT" 2>/dev/null || true
		exit 1
	done

	say "up=OK mock_py=$DEV_PY ctl_fifo=$DEV_CTL_FIFO log=$DEV_LOG"
	cmd_status
}

cmd_emit() {
	_orient=${1:-}
	[ -n "$_orient" ] || { usage >&2; exit 2; }
	case "$_orient" in
		undefined|normal|bottom-up|left-up|right-up) ;;
		*) say "emit=FAIL reason=bad-orient value=$_orient"; exit 2 ;;
	esac
	dc_ssh "[ -p $DEV_CTL_FIFO ] || { echo no-fifo >&2; exit 1; }; printf 'orient=%s\\n' '$_orient' > $DEV_CTL_FIFO" >/dev/null
	_last=""
	if [ "$DRY" != 1 ]; then
		_last=$(dc_ssh "tail -1 $DEV_LOG 2>/dev/null || true" 2>/dev/null | tail -1 | tr -d '\r' || true)
	fi
	say "emit=OK orient=$_orient log_line=${_last:-none}"
}

cmd_down() {
	stop_mock || true
	# 保留 emit.log 尾部当证据，然后固定清空 /tmp/sensorproxy-mock（down/teardown 口径：目录清空）
	if [ "$DRY" != 1 ]; then
		_tail=$(dc_ssh "tail -5 $DEV_LOG 2>/dev/null || true" 2>/dev/null | tail -5 | tr -d '\r' || true)
		[ -n "$_tail" ] && say "emit_log_tail=$(printf '%s' "$_tail" | tr '\n' '|')"
	fi
	dc_ssh "rm -rf $DEV_DIR" >/dev/null || true
	# 无条件恢复真 daemon（idempotent：本来就在跑也无妨），再读回
	dc_ssh 'systemctl start iio-sensor-proxy >/dev/null 2>&1 || systemctl restart iio-sensor-proxy >/dev/null 2>&1 || true'
	if [ "$DRY" = 1 ]; then
		dc_ssh 'systemctl is-active iio-sensor-proxy; busctl --system get-property net.hadess.SensorProxy /net/hadess/SensorProxy net.hadess.SensorProxy HasAccelerometer'
		say "down=OK (dry-run)"
		say "screen_teardown_hint=调用方在 down 后执行 device/scripts/fixture-screen-teardown.sh --out <证据目录>（替身不代替调用方熄屏）"
		return 0
	fi
	_readback=$(dc_ssh 'st=none; prop=none; i=0
while [ $i -lt '"$((RESTORE_WAIT * 2))"' ]; do
  st=$(systemctl is-active iio-sensor-proxy 2>/dev/null || true)
  prop=$(busctl --system get-property net.hadess.SensorProxy /net/hadess/SensorProxy net.hadess.SensorProxy HasAccelerometer 2>/dev/null || true)
  [ "$st" = active ] && [ "$prop" = "b true" ] && break
  i=$((i + 1)); sleep 0.5
done
printf "restore_active=%s\n" "${st:-none}"
printf "restore_has_accel=%s\n" "${prop:-none}"
printf "restore_proc=%s\n" "$(ps -eo comm | grep -c "^iio-sensor-pro" || true)"
printf "mock_proc=%s\n" "$(ps -eo args= | grep -c "[s]ensorproxy-mock.py" || true)"
printf "residue_dir=%s\n" "$([ -e '"$DEV_DIR"' ] && echo present || echo absent)"' 2>/dev/null | tr -d '\r')
	printf '%s\n' "$_readback"
	_ra=$(printf '%s\n' "$_readback" | sed -n 's/^restore_active=//p' | head -1)
	_rh=$(printf '%s\n' "$_readback" | sed -n 's/^restore_has_accel=//p' | head -1)
	_rp=$(printf '%s\n' "$_readback" | sed -n 's/^restore_proc=//p' | head -1)
	_mp=$(printf '%s\n' "$_readback" | sed -n 's/^mock_proc=//p' | head -1)
	_res=$(printf '%s\n' "$_readback" | sed -n 's/^residue_dir=//p' | head -1)
	if [ "$_ra" = active ] && [ "$_rh" = "b true" ] && [ "${_rp:-0}" -ge 1 ] && [ "${_mp:-1}" = 0 ] && [ "$_res" = absent ]; then
		say "down=OK"
	else
		say "down=FAIL active=$_ra has_accel=$_rh proc=${_rp:-?} mock_proc=${_mp:-?} residue_dir=${_res:-?}"
		exit 1
	fi
	say "screen_teardown_hint=调用方在 down 后执行 device/scripts/fixture-screen-teardown.sh --out <证据目录>（替身不代替调用方熄屏）"
}

# 统一屏态终态钩子：调用方夹具在 `down` 之后使用（替身自己不在 down 里熄屏）
cmd_screen_teardown() {
	_out=""
	while [ $# -gt 0 ]; do
		case "$1" in
		--out) _out=${2:-}; shift 2 ;;
		*) say "screen-teardown: 未知参数 $1"; return 2 ;;
		esac
	done
	[ -n "$_out" ] || _out=$ROOT/device/out/sensorproxy-mock-teardown-$(date -u +%Y%m%dT%H%M%SZ)
	_sh=${SCREEN_TEARDOWN_SH:-$ROOT/device/scripts/fixture-screen-teardown.sh}
	if [ "$DRY" = 1 ]; then
		say "[dry-run] $_sh --out $_out"
		return 0
	fi
	if [ ! -x "$_sh" ]; then say "screen_teardown=FAIL reason=missing-helper $_sh"; return 4; fi
	_tout=$(bash "$_sh" --out "$_out" 2>&1) || _rc=$?
	printf '%s\n' "$_tout" | grep -E '^(drm_dpms|bl_power|screen_off|screen_teardown|screen_teardown_reason)=' || true
	return "${_rc:-0}"
}

cmd_selftest() {
	fail=0
	T=$(mktemp -d "${TMPDIR:-/tmp}/sensorproxy-mock-wrapper-selftest.XXXXXX") || exit 1
	trap 'rm -rf "$T"' EXIT
	cat > "$T/fake-dc" <<'EOS'
#!/bin/sh
[ "$1" = "ssh" ] || exit 0
case "$2" in
  *"restore_active="*)
    printf 'restore_active=active\nrestore_has_accel=b true\nrestore_proc=1\nmock_proc=0\nresidue_dir=%s\n' "${FAKE_RESIDUE:-absent}" ;;
  *"iio-sensor-proxy"*) echo active ;;
  *)
    case "$2" in *"tail -5"*) echo "orient=left-up" ;; *) echo "mock_stopped=1" ;; esac
    ;;
esac
EOS
	chmod +x "$T/fake-dc"
	cat > "$T/fake-screen-teardown" <<'EOS'
#!/bin/sh
echo "drm_dpms=Off"
echo "bl_power=4"
echo "screen_teardown=PASS"
exit 0
EOS
	chmod +x "$T/fake-screen-teardown"
	check() { if printf '%s' "$2" | grep -q -- "$3"; then echo "PASS  $1"; else echo "FAIL  $1（got: $(printf '%s' "$2" | tr '\n' ' ' | cut -c1-120)）"; fail=1; fi; }

	rc=0; out=$(DC="$T/fake-dc" SENSOR_MOCK_DRY_RUN=1 sh "$0" down 2>&1) || rc=$?
	check "down dry-run rd=0" "$rc" "0"
	check "down dry-run down=OK" "$out" "down=OK (dry-run)"
	check "down dry-run 屏态钩子提示" "$out" "screen_teardown_hint="

	rc=0; out=$(DC="$T/fake-dc" sh "$0" down 2>&1) || rc=$?
	check "down 读回 asserts rd=0" "$rc" "0"
	check "down 固定断言 restore_active=active" "$out" "restore_active=active"
	check "down 固定断言 restore_has_accel=b true" "$out" "restore_has_accel=b true"
	check "down 固定断言 mock_proc=0" "$out" "mock_proc=0"
	check "down 固定断言 residue_dir=absent（目录已清空）" "$out" "residue_dir=absent"
	check "down=OK" "$out" "^down=OK$"

	rc=0; out=$(DC="$T/fake-dc" FAKE_RESIDUE=present sh "$0" down 2>&1) || rc=$?
	check "残留目录 ⇒ down=FAIL rd=1" "$rc" "1"
	check "残留目录 ⇒ 提示 residue_dir=present" "$out" "residue_dir=present"

	rc=0
	out=$(DC="$T/fake-dc" SCREEN_TEARDOWN_SH="$T/fake-screen-teardown" sh "$0" screen-teardown --out "$T/ev" 2>&1) || rc=$?
	check "screen-teardown 钩子 rd=0" "$rc" "0"
	check "screen-teardown 钩子读回 dpms=Off" "$out" "drm_dpms=Off"
	check "screen-teardown 钩子 PASS" "$out" "screen_teardown=PASS"

	if [ "$fail" = 0 ]; then echo "== sensorproxy-mock.sh selftest PASS =="; else echo "== sensorproxy-mock.sh selftest FAIL =="; fi
	return "$fail"
}

cmd_status() {
	if [ "$DRY" = 1 ]; then
		dc_ssh "status 读数：mock_proc/mock_pid/mock_ready/bus_owner/iio_sensor_proxy/has_accelerometer/orientation + tail -5 $DEV_LOG"
		return 0
	fi
	_out=$(dc_ssh 'printf "mock_proc=%s\n" "$(ps -eo args= | grep -c "[s]ensorproxy-mock.py" || true)"
printf "mock_pid=%s\n" "$(cat '"$DEV_PID"' 2>/dev/null || echo -)"
printf "mock_ready=%s\n" "$([ -f '"$DEV_READY"' ] && echo 1 || echo 0)"
printf "bus_owner=%s\n" "$(busctl --system list --no-pager --no-legend 2>/dev/null | awk "\$1==\"net.hadess.SensorProxy\"{print \$2}" | head -1)"
printf "iio_sensor_proxy=%s\n" "$(systemctl is-active iio-sensor-proxy 2>/dev/null || true)"
printf "has_accelerometer=%s\n" "$(busctl --system get-property net.hadess.SensorProxy /net/hadess/SensorProxy net.hadess.SensorProxy HasAccelerometer 2>/dev/null || true)"
printf "orientation=%s\n" "$(busctl --system get-property net.hadess.SensorProxy /net/hadess/SensorProxy net.hadess.SensorProxy AccelerometerOrientation 2>/dev/null || true)"
echo "-- emit.log tail --"
tail -5 '"$DEV_LOG"' 2>/dev/null || true' 2>/dev/null | tr -d '\r')
	printf '%s\n' "$_out"
}

case "${1:-}" in
	--dry-run) DRY=1; shift ;;
esac
_cmd=${1:-}
[ $# -gt 0 ] && shift
case "$_cmd" in
	up) cmd_up ;;
	emit) cmd_emit "${1:-}" ;;
	down) cmd_down ;;
	screen-teardown) cmd_screen_teardown "$@" ;;
	status) cmd_status ;;
	selftest) cmd_selftest ;;
	help|-h|--help) usage ;;
	*) usage >&2; exit 2 ;;
esac
