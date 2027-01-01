#!/bin/sh
# dev-jack-probe.sh — jack 只读探针（POSIX sh；只读）
# 部署：device-ctl put <this> /tmp/eld-fx/dev-jack-probe.sh --mode 755
# 执行：S_TIMEOUT=300 device-ctl ssh 'sh /tmp/eld-fx/dev-jack-probe.sh'
# 输出：Headset Jack / Mic Jack 输入设备行 + CARD jack 控件读数（C7 机检；不要求人工插拔）
set -u

CARD=${FX_CARD:-0}

echo "=== JACK CONTROLS (amixer contents) ==="
amixer -c "$CARD" contents 2>/dev/null | grep -iE 'jack' | sed 's/^/  /' || echo "  (none)"

echo "=== JACK INPUT DEVICES ==="
awk 'BEGIN{RS=""} /Headset Jack|Mic Jack/ {gsub(/\n/," | "); print "  " $0}' /proc/bus/input/devices 2>/dev/null || true
echo "headset_jack_input=$(grep -ic 'Headset Jack' /proc/bus/input/devices 2>/dev/null || true)"
echo "mic_jack_input=$(grep -ic 'Mic Jack' /proc/bus/input/devices 2>/dev/null || true)"
echo "jack_control_lines=$(amixer -c "$CARD" contents 2>/dev/null | grep -ic 'jack' || true)"

echo "=== JACK SYSFS ==="
for j in /proc/asound/card"$CARD"/jack*; do
	[ -e "$j" ] && echo "sysfs_jack[$j]=$(cat "$j" 2>/dev/null)"
done
echo "JACK_PROBE_END"
