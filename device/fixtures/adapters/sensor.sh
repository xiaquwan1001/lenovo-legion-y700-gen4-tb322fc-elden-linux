#!/bin/bash
# sensor.sh — 传感器夹具适配器（L1：net.hadess.SensorProxy D-Bus 替身；SSC 硬件通路不覆盖）
#
# 用法：
#   sensor.sh [--dry-run] probe
#   sensor.sh [--dry-run] act orientation <normal|left-up|right-up|bottom-up>
#   sensor.sh [--dry-run] act jitter <±deg> | delay <ms> | silence <on|off>   # 未接线，返回 4 BLOCKED
#   sensor.sh [--dry-run] teardown
#
# 实现：委托 sensors-userspace/scripts/sensorproxy-mock.sh（停真 iio-sensor-proxy → 起同名
#       D-Bus 替身 → 经控制 FIFO 发 orient → teardown 无条件恢复真 daemon 并读回）。
# 输入证据：$FIXTURE_OUT/inputs/sensor-N.json（方向/命令/替身状态/rc）。
# 退出码：0 成功；1 执行失败；2 用法；4 BLOCKED（前置未就绪/动作未接线）。
set -u
. "$(dirname "$0")/_common.sh"

MOCK_SH=${SENSOR_MOCK_WRAPPER:-$ROOT/sensors-userspace/scripts/sensorproxy-mock.sh}

usage() { adapter_usage "$0" 2 15; }
if [ "${1:-}" = "--dry-run" ]; then FIXTURE_DRY=1; shift; fi
SUB=${1:-}
[ -n "$SUB" ] || { usage >&2; exit 2; }
shift || true

write_ev() {
	local prefix=$1
	shift
	adapter_need_out
	local file
	file=$(adapter_next_file "$FIXTURE_SUB" "$prefix" json) || exit 1
	adapter_write_json "$file" "$@"
	echo "evidence=$file"
}

# 替身是否已就绪（读 status 的 mock_ready=1）
mock_ready() {
	local st
	st=$("$MOCK_SH" status 2>/dev/null || true)
	printf '%s\n' "$st" | grep -q '^mock_ready=1$'
}

ensure_up() {
	local out rc=0
	out=$("$MOCK_SH" up 2>&1) || rc=$?
	printf '%s\n' "$out"
	return "$rc"
}

case "$SUB" in
-h|--help|help) usage; exit 0 ;;
probe)
	if adapter_dry; then
		echo "[dry-run] sensor probe: test -x $DEVICE_CTL; test -f $MOCK_SH; $DEVICE_CTL who; $MOCK_SH status"
		exit 0
	fi
	[ -x "$DEVICE_CTL" ] || { echo "sensor: device-ctl 不可执行：$DEVICE_CTL" >&2; exit 4; }
	[ -f "$MOCK_SH" ] || { echo "sensor: 缺 SensorProxy 替身包装：$MOCK_SH" >&2; exit 4; }
	who_rc=0
	"$DEVICE_CTL" who >/dev/null 2>&1 || who_rc=$?
	[ "$who_rc" = 0 ] || { echo "sensor: 设备不可达（device-ctl who rc=$who_rc）" >&2; exit 4; }
	printf 'device_ctl=%s\nmock_wrapper=%s\nwho_rc=%d\n' "$DEVICE_CTL" "$MOCK_SH" "$who_rc"
	echo "probe=ok note=SensorProxy-mock(L1); SSC 硬件通路不覆盖"
	exit 0 ;;
act)
	sub=${1:-}
	[ -n "$sub" ] || { echo "sensor: act 需要 orientation|jitter|delay|silence" >&2; exit 2; }
	shift || true
	case "$sub" in
	orientation)
		v=${1:-}
		case "$v" in normal|left-up|right-up|bottom-up) ;; *)
			echo "sensor: act orientation normal|left-up|right-up|bottom-up" >&2; exit 2 ;;
		esac
		if adapter_dry; then
			echo "[dry-run] $MOCK_SH up (若未就绪); $MOCK_SH emit $v"
			exit 0
		fi
		if ! mock_ready; then
			up_out=$(ensure_up 2>&1); up_rc=$?
			if [ "$up_rc" != 0 ]; then
				write_ev sensor adapter=sensor verb=act action="orientation $v" utc="$(adapter_now)" \
					mode="SensorProxy-mock(L1)" stage="up" rc="$up_rc" output="$up_out"
				printf '%s\n' "$up_out"
				echo "sensor: mock up 失败 rc=$up_rc" >&2
				exit 4
			fi
		fi
		out=$("$MOCK_SH" emit "$v" 2>&1); emit_rc=$?
		adapter_rc=$emit_rc
		blocked_note=""
		if [ "$adapter_rc" = 0 ] && printf '%s\n' "$out" | grep -q 'claimers=0'; then
			# 无任何进程 ClaimAccelerometer：替身发出属性变化但无下游消费者（如 phosh 当前未启加速度计）
			adapter_rc=4
			blocked_note="no-claimer: net.hadess.SensorProxy 无 ClaimAccelerometer 消费者（phosh/当前会话未启用传感器），注入无下游可观测效应"
		fi
		write_ev sensor adapter=sensor verb=act action="orientation $v" utc="$(adapter_now)" \
			mode="SensorProxy-mock(L1)" delivery="sensorproxy-mock.sh emit -> ctl.fifo -> net.hadess.SensorProxy PropertiesChanged" \
			cmd="$MOCK_SH emit $v" emit_rc="$emit_rc" rc="$adapter_rc" blocked="$blocked_note" output="$out"
		[ -n "$out" ] && printf '%s\n' "$out"
		[ -n "$blocked_note" ] && echo "sensor: $blocked_note" >&2
		exit "$adapter_rc" ;;
	jitter|delay|silence)
		if adapter_dry; then
			echo "[dry-run] sensor $sub ${1:-}  # 未接线（P0-4b）：替身支持 --jitter/--delay-ms，适配器未暴露"
			exit 0
		fi
		write_ev sensor adapter=sensor verb=act action="$sub ${1:-}" utc="$(adapter_now)" \
			blocked="jitter/delay/silence 适配器未接线（替身脚本已有对应参数）" rc=4
		echo "sensor: $sub 未接线（BLOCKED）" >&2
		exit 4 ;;
	*)
		echo "sensor: 未知 act 子动作 '$sub'" >&2; exit 2 ;;
	esac ;;
teardown)
	if adapter_dry; then
		echo "[dry-run] $MOCK_SH down  # 杀替身 → systemctl start iio-sensor-proxy → 读回"
		exit 0
	fi
	[ -f "$MOCK_SH" ] || { echo "sensor: 缺 SensorProxy 替身包装：$MOCK_SH" >&2; exit 4; }
	out=$("$MOCK_SH" down 2>&1); rc=$?
	printf '%s\n' "$out"
	if ! printf '%s\n' "$out" | grep -q '^down=OK$'; then
		echo "sensor: teardown 读回未达 OK（rc=$rc）" >&2
		exit 1
	fi
	echo "teardown=ok adapter=sensor note=iio-sensor-proxy restored"
	# 屏态终态钩子：替身自身不代替调用方熄屏；场景在 restore 之后统一跑 screen-teardown blank
	echo "screen_teardown_hint=场景在 restore 之后执行 screen-teardown blank（或调用方调 sensorproxy-mock.sh screen-teardown --out DIR）"
	exit 0 ;;
*)
	echo "sensor: 未知子命令 '$SUB'" >&2; usage >&2; exit 2 ;;
esac
