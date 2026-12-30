#!/bin/sh
# 设备侧只读查询脚本（POSIX sh；整文件上传 /tmp 后 `sh` 执行）。
# 边界：只发 SUID 发现 + GET_ATTRIBUTES；不 enable(513/514)、不 open、不改服务/配置/包、
# 不重启、不唤屏；不写 /usr，只读本脚本所在 tmpfs 目录。
set -u
DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
echo "=== date ==="
date -Is
echo "=== identity ==="
echo "hostname=$(hostname) kernel=$(uname -r)"
echo "=== pre-state ==="
systemctl is-active iio-sensor-proxy.service ssc-udp-relay.service
echo "pre_dpms=$(head -n1 /sys/class/drm/card*-DSI-*/dpms 2>/dev/null | tr '\n' ' ')"
echo "=== sha256 ==="
sha256sum "$DIR/libssc.so.2" "$DIR/probe-orient" "$DIR/device-run.sh"

run_probe() {
	label=$1
	dt=$2
	tmo=$3
	echo "=== probe [$label] data_type='$dt' timeout=${tmo}s ==="
	G_MESSAGES_DEBUG=all LD_LIBRARY_PATH="$DIR" timeout -k 2 "$tmo" "$DIR/probe-orient" "$dt" 2>&1
	echo "PROBE_RC[$label]=$?"
}

# 1) 阳性对照：accel（12-27 基线应复现 continuous / 25..400Hz / version 514）
run_probe accel-positive "accel" 15
# 2) 全量 SUID 枚举（patched libssc 打印所有 SUIDRESP；外部 timeout 结束，rc=124 为预期）
run_probe wildcard-all "" 10
# 3) 阴性对照：不存在的 data_type 应报 unavailable
run_probe negative-nonexistent "no_such_data_type_zz" 15
# 4) 候选 data_type 定向查询（逐个独立连接）
for dt in device_orientation device_orient dev_orient orientation device_rotation rotation; do
	run_probe "cand-$dt" "$dt" 15
done

echo "=== post-state ==="
systemctl is-active iio-sensor-proxy.service ssc-udp-relay.service
echo "post_dpms=$(head -n1 /sys/class/drm/card*-DSI-*/dpms 2>/dev/null | tr '\n' ' ')"
echo "=== procs ==="
printf 'probe-orient=%s\n' "$(ps -eo comm | grep -cx probe-orient || true)"
echo "=== enabling-line-count ==="
echo "enabling=0-checked-by-host-parser"
echo "DEVICE_RUN_DONE=1"
