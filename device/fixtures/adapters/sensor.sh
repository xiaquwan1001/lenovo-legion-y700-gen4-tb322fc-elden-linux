#!/bin/bash
# sensor.sh — 传感器夹具适配器骨架（SensorProxy 替身/IIO 假源待 P0-4 实现）
#
# 用法：
#   sensor.sh [--dry-run] probe
#   sensor.sh [--dry-run] act orientation <normal|left-up|right-up|bottom-up>
#   sensor.sh [--dry-run] act jitter <±deg> | delay <ms> | silence <on|off>
#   sensor.sh [--dry-run] teardown
#
# 现状：设备侧 SensorProxy 替身（device/sensor-stub.*）与停/起 iio-sensor-proxy 契约
#       属 P0-4，本骨架只做 --dry-run 计划打印与真实执行的诚实 BLOCKED（rc=4）；
#       SSC 硬件通路不覆盖（physical_residual=unverified/hil=not-executed）。
# 退出码：0 成功（dry-run/noop）；2 用法；4 BLOCKED（替身未实现）。
set -u
. "$(dirname "$0")/_common.sh"

usage() { adapter_usage "$0" 2 14; }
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

STUB=/tmp/fixture-sensor-stub.sh

case "$SUB" in
-h|--help|help) usage; exit 0 ;;
probe)
	if adapter_dry; then
		echo "[dry-run] sensor probe: $DEVICE_CTL put $FIXTURE_ROOT/device/sensor-stub.sh $STUB --mode 755; systemctl is-active iio-sensor-proxy"
		exit 0
	fi
	echo "sensor: SensorProxy 替身未实现（P0-4：设备侧 sensor-stub + 停/起 iio-sensor-proxy）" >&2
	exit 4 ;;
act)
	sub=${1:-}
	shift || true
	case "$sub" in
	orientation)
		v=${1:-}
		case "$v" in normal|left-up|right-up|bottom-up) ;; *)
			echo "sensor: act orientation normal|left-up|right-up|bottom-up" >&2; exit 2 ;;
		esac
		if adapter_dry; then
			echo "[dry-run] gdbus set-property net.hadess.SensorProxy AccelerometerOrientation '$v' (stub, P0-4)"
			exit 0
		fi
		write_ev sensor adapter=sensor verb=act action="orientation $v" utc="$(adapter_now)" \
			blocked="SensorProxy stub 待 P0-4" rc=4
		echo "sensor: orientation 待 P0-4（指令已记录，未投递）" >&2
		exit 4 ;;
	jitter|delay|silence)
		if adapter_dry; then
			echo "[dry-run] sensor $sub ${1:-} (stub, P0-4: Claim/Release + PropertiesChanged)"
			exit 0
		fi
		write_ev sensor adapter=sensor verb=act action="$sub ${1:-}" utc="$(adapter_now)" \
			blocked="SensorProxy stub 待 P0-4" rc=4
		echo "sensor: $sub 待 P0-4" >&2
		exit 4 ;;
	*)
		echo "sensor: 未知 act 子动作 '$sub'" >&2; exit 2 ;;
	esac ;;
teardown)
	if adapter_dry; then echo "[dry-run] sensor teardown: 重启 iio-sensor-proxy / 恢复属性读回（P0-4）"; exit 0; fi
	echo "teardown=ok adapter=sensor note=no stub running"
	exit 0 ;;
*)
	echo "sensor: 未知子命令 '$SUB'" >&2; usage >&2; exit 2 ;;
esac
