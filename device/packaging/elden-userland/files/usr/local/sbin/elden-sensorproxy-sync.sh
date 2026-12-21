#!/bin/sh
# elden-sensorproxy-sync.sh — 让 iio-sensor-proxy 在「传感器真出数」之后再起（D16 开机竞态）
#
# 为什么需要（2026-11-27 vk197 实测）：`iio-sensor-proxy`（3.9 ssc 版）在开机时先于
# hexagonrpcd 的 SSC attach 起来，于是 `HasAccelerometer` 一直是 false；手工
# `systemctl restart iio-sensor-proxy` 才三属性全 true。本脚本把那次 restart 做成
# 「等到真出数」再执行一次，避免固定 sleep 的假绿/假红。
#
# 判据（可复跑）：
#   - 本脚本输出 `ready after Ns (HasAccelerometer=true)`
#   - `busctl get-property net.hadess.SensorProxy /net/hadess/SensorProxy net.hadess.SensorProxy HasAccelerometer` = true
#
# 注意：2026-12-19 起 unit 已加 After=elden-sensorspd.service（#772 后它是 Type=simple，
# start job 即完成，After= 只排序不拉起 disabled 服务；详见
# reports/sensorproxy-sync-boot-policy-20261219.md §4）。
set -u
BUDGET=${BUDGET:-150}      # 总等待上限（秒）——2026-12-19 起按**挂钟**算
INTERVAL=${INTERVAL:-5}
SSCCLI=${SSCCLI:-ssccli}

getprop() {
	busctl get-property net.hadess.SensorProxy /net/hadess/SensorProxy \
		net.hadess.SensorProxy HasAccelerometer 2>/dev/null | awk '{print $2}'
}

# 2026-12-19：sensorspd 没在跑（disabled 安全态 / 还没手工起）⇒ 本 boot 不会有 SSC 出数，立刻退 0。
#   旧循环 30 轮 ×（ssccli --timeout 3 ≈3 s + sleep 5）= ~240 s ⇒ 吃满 TimeoutStartSec 被 systemd
#   杀成 failed（boot -1 实测），并把 multi-user.target 拖 240 s。判据用 is-active（不是 is-enabled）
#   ——手工 start 后 enabled=disabled 但 active 也要继续等。
if ! systemctl is-active --quiet elden-sensorspd.service 2>/dev/null; then
	echo "elden-sensorproxy-sync: elden-sensorspd not active - nothing to sync"
	exit 0
fi

i=0
start=$(date +%s)
deadline=$((start + BUDGET))
while [ "$(date +%s)" -lt "$deadline" ]; do
	i=$((i + 1))
	if timeout 8 "$SSCCLI" --sensor accelerometer --timeout 3 2>/dev/null \
		| grep -q 'Accelerometer sensor measurement'; then
		if [ "$(getprop)" != "true" ]; then
			systemctl restart iio-sensor-proxy 2>/dev/null || true
			sleep 3
		fi
		echo "elden-sensorproxy-sync: ready after $(( $(date +%s) - start ))s (HasAccelerometer=$(getprop))"
		exit 0
	fi
	sleep "$INTERVAL"
done
echo "elden-sensorproxy-sync: SSC accelerometer not streaming after ${BUDGET}s - leaving iio-sensor-proxy untouched" >&2
exit 0
