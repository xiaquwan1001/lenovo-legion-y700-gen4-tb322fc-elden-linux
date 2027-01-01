#!/bin/sh
# g1-22-dpms-test.sh — 在设备上定量测试「熄屏（DPMS off）→ 回归」。
#
# 背景（G1-22 / GAPS Q21-Q22）：post-vk34 增量使 vk40+ 在显示 on/off 提交后出现
#   - DPU `vblank timeout`（`wait for commit done returned -110`）
#   - `UCSI PPM init failed`
#   - 间歇性整机静默硬复位（无 panic）
# vk34recon 基线为 0/0。本脚本用可控的 DPMS off/on 循环做定量计数，供 A/B 对比。
#
# 用法（设备上）：g1-22-dpms-test.sh [cycles]
# 输出：KEY=VALUE 行，便于主机侧解析。
set -u
CYCLES=${1:-5}
OUT=$(uname -r)
echo "UNAME=$OUT"
echo "UPTIME_BEFORE=$(cut -d' ' -f1 /proc/uptime)"

# 沿用最后匹配的 DSI，限 connected；固定完整目录，不能跨卡或临时借别的读数。
DSI='' BL=''
for d in /sys/class/drm/card*-DSI-*; do
	[ "$(cat "$d/status" 2>/dev/null)" = connected ] && DSI=$d
done
for d in /sys/class/backlight/*; do
	[ -d "$d" ] && { BL=$d; break; }
done
connector=${DSI##*/}
echo "CONN=${connector#card*-}"
echo "DRM_CONNECTOR=${connector:-na}"
echo "BACKLIGHT=${BL##*/}"

sample() {
	DPMS=na BL_POWER=na
	if [ -n "$DSI" ]; then DPMS=$(cat "$DSI/dpms" 2>/dev/null) || DPMS=na; fi
	if [ -n "$BL" ]; then BL_POWER=$(cat "$BL/bl_power" 2>/dev/null) || BL_POWER=na; fi
	DPMS=${DPMS:-na} BL_POWER=${BL_POWER:-na}
}
sample
echo "DPMS_BEFORE=$DPMS"
echo "BL_POWER_BEFORE=$BL_POWER"

# 会话环境（phoc 的 wayland/session bus）。2026-10-07: 实测 wlr-randr --off 与
# modetest -w 36:DPMS:3 在本机都是空操作（dpms 仍 On）——真实熄屏路径是
# org.gnome.ScreenSaver.SetActive（gsd-screensaver），本脚本改用后触发。
export XDG_RUNTIME_DIR=/run/user/0
PID=$(pidof phoc 2>/dev/null || pidof phosh 2>/dev/null || true)
if [ -n "$PID" ]; then
	export DBUS_SESSION_BUS_ADDRESS=$(tr '\0' '\n' < /proc/"$PID"/environ | sed -n 's/^DBUS_SESSION_BUS_ADDRESS=//p')
fi
for w in /run/user/0/wayland-*; do case "$w" in *.lock) continue;; esac; export WAYLAND_DISPLAY=$(basename "$w"); break; done
echo "PHOC_PID=${PID:-none}"
echo "WAYLAND_DISPLAY=${WAYLAND_DISPLAY:-none}"

# 真实熄屏/唤醒（返回 rc）
ss() {
	timeout 10 gdbus call --session --dest org.gnome.ScreenSaver \
		--object-path /org/gnome/ScreenSaver --method org.gnome.ScreenSaver.SetActive "$1" \
		>/dev/null 2>&1
}
# 首个失败保留到收尾之后；请求 rc 与读回分别判断。
result=0
fail() { [ "$result" -ne 0 ] || result=$1; }
off_now() { [ "$DPMS" = Off ] && [ "$BL_POWER" = 4 ]; }

cnt() { dmesg 2>/dev/null | grep -cE "$1"; }
echo "BASE_VBLANK=$(cnt 'vblank timeout')"
echo "BASE_PPM=$(cnt 'PPM init failed')"
echo "BASE_DPU_WAIT=$(cnt 'wait for commit done returned -110')"

# 缺基线不做循环；已开始的一对采完两端，失败不再开下一轮。
[ "$DPMS" != na ] && [ "$BL_POWER" != na ] || fail 1
i=1
while [ "$result" -eq 0 ] && [ "$i" -le "$CYCLES" ]; do
	ss true; off_rc=$?
	[ "$off_rc" -eq 0 ] || fail "$off_rc"
	sleep 5 || fail "$?"
	sample
	echo "CYCLE_${i}_OFF_RC=$off_rc OFF_DPMS=$DPMS OFF_BL_POWER=$BL_POWER"
	off_now || fail 1
	ss false; on_rc=$?
	[ "$on_rc" -eq 0 ] || fail "$on_rc"
	sleep 3 || fail "$?"
	sample
	echo "CYCLE_${i}_ON_RC=$on_rc ON_DPMS=$DPMS ON_BL_POWER=$BL_POWER"
	[ "$DPMS" = On ] && [ "$BL_POWER" = 0 ] || fail 1
	i=$((i + 1))
done

echo "AFTER_VBLANK=$(cnt 'vblank timeout')"
echo "AFTER_PPM=$(cnt 'PPM init failed')"
echo "AFTER_DPU_WAIT=$(cnt 'wait for commit done returned -110')"
# 收尾统一屏态终态：DPMS 实验后不得把面板留在亮屏（restore On→Off 基线并读回断言）
ss true; FINAL_OFF_RC=$?
[ "$FINAL_OFF_RC" -eq 0 ] || fail "$FINAL_OFF_RC"
sample
i=1
while ! off_now && [ "$i" -le 20 ]; do
	sleep 0.25 2>/dev/null || sleep 1 || fail "$?"
	sample
	i=$((i + 1))
done
echo "FINAL_OFF_RC=$FINAL_OFF_RC"
echo "FINAL_DPMS=$DPMS"
echo "FINAL_BL_POWER=$BL_POWER"
if [ "$FINAL_OFF_RC" -eq 0 ] && off_now; then
	echo "SCREEN_TEARDOWN=PASS"
else
	echo "SCREEN_TEARDOWN=FAIL"
	fail 1
fi
echo "UPTIME_AFTER=$(cut -d' ' -f1 /proc/uptime)"
echo "DONE"
exit "$result"
