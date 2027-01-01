#!/bin/sh
# g1-22-dpms-test.sh — 在设备上定量测试「熄屏（DPMS off）→ 回归」。
#
# 背景（G1-22 / GAPS Q21-Q22）：post-vk34 增量使 vk40+ 在显示 on/off 提交后出现
#   - DPU `vblank timeout`（`wait for commit done returned -110`）
#   - `UCSI PPM init failed`
#   - 间歇性整机静默硬复位（无 panic）
# vk34recon 基线为 0/0。本脚本用可控的 DPMS off/on 循环做定量计数，供 A/B 对比。
#
# 用法（设备上）：g1-22-dpms-test.sh [cycles | --check-session]
# --check-session 只读 GetActive 与节点，不发 SetActive（包括收尾）。
# 输出：KEY=VALUE 行，便于主机侧解析。
# --d02 仅供同卡采集器调用；未匹配指定启动、面板与亮屏起点时不请求调屏。
set -u
CYCLES=${1-5}
d02=no
if [ "$CYCLES" = --d02 ]; then
	[ "$#" = 5 ] || exit 2
	d02=yes CYCLES=20
	want_uts=$2 want_boot=$3 want_dsi=$4 want_bl=$5
else
	[ "$#" -le 1 ] || exit 2
fi
case $CYCLES in
	--check-session) ;;
	''|0*|*[!0-9]*) exit 2 ;;
	*) [ "$CYCLES" -le 1000 ] || exit 2 ;;
esac
OUT=$(uname -r) || exit 3
BOOT=$(cat /proc/sys/kernel/random/boot_id) || exit 3
echo "UNAME=$OUT"
echo "BOOT_ID=$BOOT"
echo "UPTIME_BEFORE=$(cut -d' ' -f1 /proc/uptime)"

# 沿用最后匹配的 DSI，限 connected；固定完整目录，不能跨卡或临时借别的读数。
DSI='' BL='' panels=0 lights=0
for d in /sys/class/drm/card*-DSI-*; do
	[ "$(cat "$d/status" 2>/dev/null)" = connected ] || continue
	DSI=$d panels=$((panels + 1))
done
for d in /sys/class/backlight/*; do
	[ -d "$d" ] || continue
	[ -n "$BL" ] || BL=$d
	lights=$((lights + 1))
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

# 只认唯一 phoc 的非 root 会话。不要以 SSH 用户连接另一用户的总线，
# 不读取 /proc/<pid>/environ，也不在旧合成器退出后向新会话发请求。
phoc() {
	ps -eo pid=,uid=,gid=,comm= | awk '$4=="phoc" {print $1, $2, $3}'
}
# shellcheck disable=SC2009 # 设备侧 pgrep -x 有假阴性
[ "$(ps -eo comm | grep -cx phoc)" = 1 ] || exit 3
session=$(phoc)
# shellcheck disable=SC2086 # 三列十进制，拒绝多行和 uid/gid 0
set -- $session
[ "$#" = 3 ] && [ "$1" -gt 0 ] && [ "$2" -gt 0 ] && [ "$3" -gt 0 ] || exit 3
PID=$1 uid=$2 gid=$3
run=/run/user/$uid
[ -S "$run/bus" ] && [ -S "$run/wayland-0" ] || exit 3
echo "PHOC_PID=$PID"
echo 'WAYLAND_DISPLAY=wayland-0'
bus() {
	[ "$(phoc)" = "$session" ] || return 3
	setpriv --reuid="$uid" --regid="$gid" --init-groups env -i PATH=/usr/bin:/bin \
		HOME="$run" XDG_RUNTIME_DIR="$run" DBUS_SESSION_BUS_ADDRESS="unix:path=$run/bus" \
		timeout 10 gdbus call --session "$@"
}
# 先向总线查现有唯一名，后续直发唯一名，不自动激活或改投替代服务。
reply=$(bus --dest org.freedesktop.DBus --object-path /org/freedesktop/DBus \
	--method org.freedesktop.DBus.GetNameOwner org.gnome.ScreenSaver) || exit 3
owner=$(printf '%s\n' "$reply" | sed -n "s/^('\(:[0-9][0-9]*\.[0-9][0-9]*\)',)\$/\1/p")
[ -n "$owner" ] || exit 3
saver() {
	method=$1; shift
	bus --dest "$owner" --object-path /org/gnome/ScreenSaver \
		--method "org.gnome.ScreenSaver.$method" "$@"
}
active=$(saver GetActive) || exit 3
case $active in '(true,)'|'(false,)') ;; *) exit 3 ;; esac
[ "$(phoc)" = "$session" ] || exit 3
if [ "$CYCLES" = --check-session ]; then
	case $DPMS/$BL_POWER in On/0|Off/4) ;; *) exit 3 ;; esac
	echo "GET_ACTIVE=$active"
	exit 0
fi
if [ "$d02" = yes ]; then
	[ "$OUT" = "$want_uts" ] && [ "$BOOT" = "$want_boot" ] &&
		[ "$panels/$lights" = 1/1 ] && [ "$connector" = "$want_dsi" ] &&
		[ "${BL##*/}" = "$want_bl" ] && [ "$active" = '(false,)' ] &&
		[ "$DPMS/$BL_POWER" = On/0 ] || exit 3
fi
ss() { saver SetActive "$1" >/dev/null 2>&1; }
# 首个失败保留到收尾之后；请求 rc 与读回分别判断。
result=0
fail() { [ "$result" -ne 0 ] || result=$1; }
off_now() { [ "$DPMS" = Off ] && [ "$BL_POWER" = 4 ]; }

# POSIX sh 没有 pipefail。先核 dmesg 本身的返回码，再从同一份非空快照计三项。
counts() {
	ring=$(dmesg --color=never) || return "$?"
	[ -n "$ring" ] || return 4
	printf '%s\n' "$ring" | awk -v tag="$1" '
		/vblank timeout/ { v++ }
		/PPM init failed/ { p++ }
		/wait for commit done returned -110/ { w++ }
		END {
			print tag "_VBLANK=" v+0
			print tag "_PPM=" p+0
			print tag "_DPU_WAIT=" w+0
		}'
}
counts BASE || exit "$?"
if [ "$d02" = yes ]; then
	sample
	[ "$DPMS/$BL_POWER" = On/0 ] && [ "$(cat "$DSI/status")" = connected ] || exit 3
fi

# 中断后不再唤醒或开下一轮，只走同一会话的一次收尾。保留更早的请求错误。
cancelled=0
trap 'cancelled=1; fail 129' HUP
trap 'cancelled=1; fail 130' INT
trap 'cancelled=1; fail 143' TERM

# 缺基线不做循环；已开始的一对采完两端，失败不再开下一轮。
[ "$DPMS" != na ] && [ "$BL_POWER" != na ] || fail 1
i=1
while [ "$result" -eq 0 ] && [ "$i" -le "$CYCLES" ]; do
	ss true; off_rc=$?
	[ "$off_rc" -eq 0 ] || fail "$off_rc"
	[ "$cancelled" = 0 ] || break
	sleep 5 || fail "$?"
	sample
	echo "CYCLE_${i}_OFF_RC=$off_rc OFF_DPMS=$DPMS OFF_BL_POWER=$BL_POWER"
	off_now || fail 1
	[ "$cancelled" = 0 ] || break
	ss false; on_rc=$?
	[ "$on_rc" -eq 0 ] || fail "$on_rc"
	[ "$cancelled" = 0 ] || break
	sleep 3 || fail "$?"
	sample
	# 唤醒偶尔晚于 3 秒。两量等齐再采信，不补发请求。
	j=0
	while [ "$cancelled" = 0 ] && [ "$on_rc" = 0 ] && [ "$DPMS/$BL_POWER" != On/0 ] && [ "$j" -lt 8 ]; do
		sleep 0.25 || { fail "$?"; break; }
		sample
		j=$((j + 1))
	done
	echo "CYCLE_${i}_ON_RC=$on_rc ON_DPMS=$DPMS ON_BL_POWER=$BL_POWER"
	[ "$DPMS" = On ] && [ "$BL_POWER" = 0 ] || fail 1
	i=$((i + 1))
done

if [ "$cancelled" = 0 ]; then counts AFTER || fail "$?"; fi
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
[ "$(phoc)" = "$session" ] || fail 3
echo "UPTIME_AFTER=$(cut -d' ' -f1 /proc/uptime)"
echo "DONE"
exit "$result"
