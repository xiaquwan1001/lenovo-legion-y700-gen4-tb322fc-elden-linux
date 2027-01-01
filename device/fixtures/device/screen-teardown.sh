#!/bin/sh
# screen-teardown.sh — 夹具收尾统一「屏态终态」设备侧脚本（POSIX sh，只读+可逆熄屏）
#
# 为什么：2026-12-26 夜 fixture-run 收尾后显示器留在亮屏（idle-delay=0 永不自动熄屏），
# 整夜 -0.75A 掉到 5% 并 37 次低电 boot-loop。夹具收尾必须在 restore 之后显式熄屏并读回。
#
# 经 device-ctl put 整文件上传到 /tmp/fixture-screen-teardown.sh 后 `sh` 执行。
# 子命令：
#   probe                      # 只读：会话总线可达性（gdbus/dbus-send + ScreenSaver.GetActive）
#   blank [--timeout N]        # 熄屏：会话总线 org.gnome.ScreenSaver.SetActive(true)，轮询 dpms
#   suspend [--timeout N]      # 挂起分支：记录 suspend_stats/success 前值 → systemctl suspend → 后值
#   status                     # 只读：drm_dpms/bl_power/actual_brightness/fb_blank（无值写 na）
#   selftest                   # host 离线自测（假 sysfs + 假会话总线命令，不碰设备）
#
# 退出码：0 成功（已熄屏/挂起成功增量）；1 未达终态（屏仍亮/无 suspend 增量）；
#         2 用法；4 BLOCKED（会话总线不可达/工具缺失/不可挂起）。
# 输出 KEY=VALUE（不含时间戳）。
# 路径/命令均可用环境变量覆盖（selftest 用）：
#   DEV_UID/RUN_DIR/BUS_ADDR/SYS_DRM_DIR/SYS_BL_DIR/FB_BLANK_FILE/SUSPEND_STATS_DIR/ST_SELFTEST/ST_CMD
set -u

DEV_UID=${DEV_UID:-1001}
RUN_DIR=${RUN_DIR:-/run/user/$DEV_UID}
BUS_ADDR=${BUS_ADDR:-unix:path=$RUN_DIR/bus}
SYS_DRM_DIR=${SYS_DRM_DIR:-/sys/class/drm}
SYS_BL_DIR=${SYS_BL_DIR:-/sys/class/backlight}
FB_BLANK_FILE=${FB_BLANK_FILE:-/sys/class/graphics/fb0/blank}
SUSPEND_STATS_DIR=${SUSPEND_STATS_DIR:-/sys/power/suspend_stats}
ST_SELFTEST=${ST_SELFTEST:-0}
ST_CMD=${ST_CMD:-}

DEV_HOME=${DEV_HOME:-}
if [ -z "$DEV_HOME" ]; then
	DEV_HOME=$(getent passwd "$DEV_UID" 2>/dev/null | cut -d: -f6)
	[ -n "$DEV_HOME" ] || DEV_HOME="$RUN_DIR"
fi

rd() {
	v=""
	[ -r "$1" ] && v=$(head -1 "$1" 2>/dev/null | tr -d '\r')
	[ -n "$v" ] || v=na
	printf '%s' "$v"
}

drm_dir() {
	for d in "$SYS_DRM_DIR"/card*-DSI-1; do
		[ -d "$d" ] && { printf '%s\n' "$d"; return 0; }
	done
	printf '\n'
}

bl_dir() {
	for d in "$SYS_BL_DIR"/*; do
		[ -d "$d" ] && { printf '%s\n' "$d"; return 0; }
	done
	printf '\n'
}

# 会话总线命令：ST_CMD 覆盖（selftest 假总线）；否则 setpriv 降权到在线用户并带 BUS_ADDR
bus_run() {
	if [ -n "$ST_CMD" ]; then
		"$ST_CMD" "$@"
	elif [ "$ST_SELFTEST" = 1 ]; then
		env XDG_RUNTIME_DIR="$RUN_DIR" DBUS_SESSION_BUS_ADDRESS="$BUS_ADDR" "$@"
	elif command -v setpriv >/dev/null 2>&1; then
		setpriv --reuid="$DEV_UID" --regid="$DEV_UID" --init-groups \
			env HOME="$DEV_HOME" XDG_RUNTIME_DIR="$RUN_DIR" \
			DBUS_SESSION_BUS_ADDRESS="$BUS_ADDR" "$@"
	else
		env HOME="$DEV_HOME" XDG_RUNTIME_DIR="$RUN_DIR" \
			DBUS_SESSION_BUS_ADDRESS="$BUS_ADDR" "$@"
	fi
}

screensaver_set_active() { # 1=blank  0=wake
	if command -v gdbus >/dev/null 2>&1; then
		bus_run timeout 8 gdbus call --session --dest org.gnome.ScreenSaver \
			--object-path /org/gnome/ScreenSaver \
			--method org.gnome.ScreenSaver.SetActive "$1" >/dev/null 2>&1
	elif command -v dbus-send >/dev/null 2>&1; then
		bus_run timeout 8 dbus-send --session --print-reply \
			--dest=org.gnome.ScreenSaver /org/gnome/ScreenSaver \
			org.gnome.ScreenSaver.SetActive "boolean:$1" >/dev/null 2>&1
	else
		return 127
	fi
}

screensaver_active() {
	if command -v gdbus >/dev/null 2>&1; then
		bus_run timeout 8 gdbus call --session --dest org.gnome.ScreenSaver \
			--object-path /org/gnome/ScreenSaver \
			--method org.gnome.ScreenSaver.GetActive 2>/dev/null | tr -d '\r'
	elif command -v dbus-send >/dev/null 2>&1; then
		bus_run timeout 8 dbus-send --session --print-reply \
			--dest=org.gnome.ScreenSaver /org/gnome/ScreenSaver \
			org.gnome.ScreenSaver.GetActive 2>/dev/null | tr -d '\r'
	else
		return 127
	fi
}

# 屏灭判据：drm_dpms=Off 或 bl_power=4；二者缺失时退而看 fb_blank=4
screen_off_now() {
	D=$(drm_dir); B=$(bl_dir)
	DPMS=na; BLP=na; FBB=na
	[ -n "$D" ] && DPMS=$(rd "$D/dpms")
	[ -n "$B" ] && BLP=$(rd "$B/bl_power")
	FBB=$(rd "$FB_BLANK_FILE")
	echo "drm_dpms=$DPMS"
	echo "bl_power=$BLP"
	echo "fb_blank=$FBB"
	OFF=0
	[ "$DPMS" = Off ] && OFF=1
	[ "$BLP" = 4 ] && OFF=1
	if [ "$DPMS" = na ] && [ "$BLP" = na ] && [ "$FBB" = 4 ]; then OFF=1; fi
	echo "screen_off=$OFF"
	[ "$OFF" = 1 ] && return 0
	return 1
}

# Blank must wait for the documented final state when both controls exist,
# not stop at the first of dpms Off / backlight 4 while the other is transient.
screen_off_both() {
	D=$(drm_dir); B=$(bl_dir)
	if [ -n "$D" ] && [ -n "$B" ]; then
		dpms=$(rd "$D/dpms")
		blp=$(rd "$B/bl_power")
		if [ "$dpms" != na ] && [ "$blp" != na ]; then
			[ "$dpms" = Off ] && [ "$blp" = 4 ]
			return
		fi
	fi
	screen_off_now >/dev/null 2>&1
}

cmd_probe() {
	if ! command -v gdbus >/dev/null 2>&1 && ! command -v dbus-send >/dev/null 2>&1; then
		echo "session_bus=na"
		echo "reason=gdbus_and_dbus_send_missing"
		return 4
	fi
	act=$(screensaver_active 2>/dev/null)
	if [ -n "$act" ]; then
		echo "session_bus=ok"
		echo "screensaver_active=$act"
		return 0
	fi
	echo "session_bus=unavailable"
	echo "reason=screensaver_get_active_failed"
	return 4
}

cmd_blank() {
	timeout_s=5
	while [ $# -gt 0 ]; do
		case "$1" in
		--timeout) timeout_s=${2:-5}; shift 2 ;;
		*) echo "screen-teardown: blank 未知参数 $1" >&2; return 2 ;;
		esac
	done
	if ! screensaver_set_active true; then
		echo "blanked=0"
		echo "method=screensaver"
		echo "reason=session_bus_set_active_failed"
		return 4
	fi
	# 轮询到 dpms Off/bl_power 4（最多 timeout_s 秒，0.25 s 步进）
	n=$((timeout_s * 4))
	i=0
	while [ "$i" -le "$n" ]; do
		if screen_off_both; then
			echo "blanked=1"
			echo "method=screensaver"
			screen_off_now
			return 0
		fi
		i=$((i + 1))
		sleep 0.25 2>/dev/null || sleep 1
	done
	echo "blanked=0"
	echo "method=screensaver"
	echo "reason=screen_still_on_after_${timeout_s}s"
	screen_off_now
	return 1
}

cmd_suspend() {
	timeout_s=20
	while [ $# -gt 0 ]; do
		case "$1" in
		--timeout) timeout_s=${2:-20}; shift 2 ;;
		*) echo "screen-teardown: suspend 未知参数 $1" >&2; return 2 ;;
		esac
	done
	if [ ! -r /sys/power/state ]; then
		echo "suspend=BLOCKED"
		echo "reason=no_sys_power_state"
		return 4
	fi
	state=$(cat /sys/power/state 2>/dev/null | tr '\n' ' ')
	case " $state " in
	*" mem "*|*" freeze "*) : ;;
	*) echo "suspend=BLOCKED"; echo "reason=sys_power_state_no_mem[$state]"; return 4 ;;
	esac
	before=$(rd "$SUSPEND_STATS_DIR/success")
	echo "suspend_ok_before=$before"
	if command -v systemctl >/dev/null 2>&1; then
		systemctl suspend >/dev/null 2>&1 || { echo "suspend=BLOCKED"; echo "reason=systemctl_suspend_failed"; echo "suspend_ok_after=$before"; return 4; }
	elif [ -w /sys/power/state ]; then
		printf 'mem' > /sys/power/state 2>/dev/null || { echo "suspend=BLOCKED"; echo "reason=sys_power_state_write_failed"; echo "suspend_ok_after=$before"; return 4; }
	else
		echo "suspend=BLOCKED"; echo "reason=no_suspend_trigger"; echo "suspend_ok_after=$before"; return 4
	fi
	after=$(rd "$SUSPEND_STATS_DIR/success")
	echo "suspend_ok_after=$after"
	delta=0
	case "$before:$after" in
	*[!0-9:]*|:*|*:) delta=0 ;;
	*) delta=$((after - before)) ;;
	esac
	echo "suspend_success_delta=$delta"
	if [ "$delta" -ge 1 ]; then echo "suspend=PASS"; return 0; fi
	echo "suspend=FAIL"
	echo "reason=no_suspend_stats_increment"
	return 1
}

cmd_status() {
	screen_off_now
	B=$(bl_dir)
	if [ -n "$B" ]; then echo "actual_brightness=$(rd "$B/actual_brightness")"; else echo "actual_brightness=na"; fi
	return 0
}

selftest() {
	fail=0
	T=$(mktemp -d "${TMPDIR:-/tmp}/screen-teardown-selftest.XXXXXX") || exit 1
	trap 'rm -rf "$T"' EXIT
	mkdir -p "$T/drm/card0-DSI-1" "$T/bl/aw99706-backlight" "$T/power"
	printf 'On\n' > "$T/drm/card0-DSI-1/dpms"
	printf '0\n' > "$T/bl/aw99706-backlight/bl_power"
	printf '1024\n' > "$T/bl/aw99706-backlight/actual_brightness"
	printf '4\n' > "$T/fb_blank"
	printf '0\n' > "$T/power/success"
	# 假会话总线：SetActive true -> 把 dpms/bl_power 写成 Off/4；GetActive 回 (false,)
	cat > "$T/fake-bus.sh" <<EOS
#!/bin/sh
# \$*: gdbus call ... SetActive true|false | GetActive
case "\$*" in
  *SetActive*true*) printf 'Off\n' > "$T/drm/card0-DSI-1/dpms"; printf '4\n' > "$T/bl/aw99706-backlight/bl_power"; exit 0 ;;
  *SetActive*false*) printf 'On\n' > "$T/drm/card0-DSI-1/dpms"; printf '0\n' > "$T/bl/aw99706-backlight/bl_power"; exit 0 ;;
  *GetActive*) echo "(false,)"; exit 0 ;;
  *) exit 2 ;;
esac
EOS
	chmod +x "$T/fake-bus.sh"
	run() {
		ST_SELFTEST=1 ST_CMD="$T/fake-bus.sh" SYS_DRM_DIR="$T/drm" SYS_BL_DIR="$T/bl" \
			FB_BLANK_FILE="$T/fb_blank" SUSPEND_STATS_DIR="$T/power" sh "$0" "$@"
	}
	out=$(run probe); rc=$?
	if [ "$rc" = 0 ] && printf '%s\n' "$out" | grep -q '^session_bus=ok$'; then
		echo "PASS  probe session_bus=ok"
	else
		echo "FAIL  probe rc=$rc out=$(printf '%s' "$out" | tr '\n' ' ')"; fail=1
	fi
	out=$(run status); rc=$?
	if [ "$rc" = 0 ] && printf '%s\n' "$out" | grep -q '^screen_off=0$'; then
		echo "PASS  status 亮屏 screen_off=0"
	else
		echo "FAIL  status rc=$rc out=$(printf '%s' "$out" | tr '\n' ' ')"; fail=1
	fi
	out=$(run blank --timeout 2); rc=$?
	if [ "$rc" = 0 ] && printf '%s\n' "$out" | grep -q '^blanked=1$' \
	   && printf '%s\n' "$out" | grep -q '^drm_dpms=Off$' \
	   && printf '%s\n' "$out" | grep -q '^bl_power=4$' \
	   && printf '%s\n' "$out" | grep -q '^screen_off=1$'; then
		echo "PASS  blank 熄屏 dpms=Off bl_power=4"
	else
		echo "FAIL  blank rc=$rc out=$(printf '%s' "$out" | tr '\n' ' ')"; fail=1
	fi
	out=$(run status); rc=$?
	if [ "$rc" = 0 ] && printf '%s\n' "$out" | grep -q '^screen_off=1$'; then
		echo "PASS  status 熄屏后 screen_off=1"
	else
		echo "FAIL  status(after) rc=$rc out=$(printf '%s' "$out" | tr '\n' ' ')"; fail=1
	fi
	# 会话总线不可达 -> rc=4 BLOCKED（不假装熄屏）
	cat > "$T/bad-bus.sh" <<'EOS'
#!/bin/sh
exit 1
EOS
	chmod +x "$T/bad-bus.sh"
	printf 'On\n' > "$T/drm/card0-DSI-1/dpms"
	out=$(ST_SELFTEST=1 ST_CMD="$T/bad-bus.sh" SYS_DRM_DIR="$T/drm" SYS_BL_DIR="$T/bl" \
		FB_BLANK_FILE="$T/fb_blank" sh "$0" blank --timeout 1); rc=$?
	if [ "$rc" = 4 ] && printf '%s\n' "$out" | grep -q '^blanked=0$'; then
		echo "PASS  总线不可达 -> rc=4 blanked=0"
	else
		echo "FAIL  总线不可达 rc=$rc out=$(printf '%s' "$out" | tr '\n' ' ')"; fail=1
	fi
	if [ "$fail" = 0 ]; then echo "== screen-teardown selftest PASS =="; else echo "== screen-teardown selftest FAIL =="; fi
	return "$fail"
}

SUB=${1:-}
[ -n "$SUB" ] || { echo "usage: screen-teardown.sh probe|blank|suspend|status|selftest" >&2; exit 2; }
shift || true
case "$SUB" in
probe) cmd_probe ;;
blank) cmd_blank "$@" ;;
suspend) cmd_suspend "$@" ;;
status) cmd_status ;;
selftest) selftest ;;
*) echo "screen-teardown: 未知子命令 $SUB" >&2; exit 2 ;;
esac
rc=$?
exit $rc
