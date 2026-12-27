#!/bin/sh
# readback-restore.sh — 设备侧只读快照（exit_restore 基线比对用；POSIX sh）
#
# 经 device-ctl put 整文件上传到 /tmp/fixture-readback-restore.sh 后 `sh` 执行。
# 只读：uname/hostname/boot_id、wlr-randr 几何/变换/输出、ps -eo comm | grep -cx 进程数、
#       /dev/uinput /dev/uhid 存在性，以及屏态字段（drm_dpms / bl_power / actual_brightness /
#       fb_blank / idle_delay / lock_enabled / sleep_inactive_*_type；无值写 na）。
# 禁用 pgrep -x/pkill -x；不写设备文件、不杀进程。
# 输出 KEY=VALUE；**不含时间戳**（exit_restore 逐字段比对；时间戳会让每次比对必红）。
#
# 用法：
#   sh readback-restore.sh            # 输出快照到 stdout
#   sh readback-restore.sh selftest   # host 离线自测（假 sysfs + 假 gsettings，不碰设备）
set -u

DEV_UID=${DEV_UID:-1001}
RUN_DIR=${RUN_DIR:-/run/user/$DEV_UID}
WAYLAND_DISP=${WAYLAND_DISP:-wayland-0}
BUS_ADDR=${BUS_ADDR:-unix:path=$RUN_DIR/bus}
SYS_DRM_DIR=${SYS_DRM_DIR:-/sys/class/drm}
SYS_BL_DIR=${SYS_BL_DIR:-/sys/class/backlight}
FB_BLANK_FILE=${FB_BLANK_FILE:-/sys/class/graphics/fb0/blank}
READBACK_SELFTEST=${READBACK_SELFTEST:-0}

DEV_HOME=${DEV_HOME:-}
if [ -z "$DEV_HOME" ]; then
	DEV_HOME=$(getent passwd "$DEV_UID" 2>/dev/null | cut -d: -f6)
	[ -n "$DEV_HOME" ] || DEV_HOME="$RUN_DIR"
fi

as_user() {
	if [ "$READBACK_SELFTEST" = 1 ]; then
		env XDG_RUNTIME_DIR="$RUN_DIR" WAYLAND_DISPLAY="$WAYLAND_DISP" "$@"
	elif command -v setpriv >/dev/null 2>&1; then
		setpriv --reuid="$DEV_UID" --regid="$DEV_UID" --init-groups \
			env HOME="$DEV_HOME" XDG_RUNTIME_DIR="$RUN_DIR" \
			WAYLAND_DISPLAY="$WAYLAND_DISP" "$@"
	else
		env HOME="$DEV_HOME" XDG_RUNTIME_DIR="$RUN_DIR" \
			WAYLAND_DISPLAY="$WAYLAND_DISP" "$@"
	fi
}

as_user_bus() {
	# 读写在线会话 dconf/gsettings 必须带会话总线地址（否则写到自己的临时总线）。
	if [ "$READBACK_SELFTEST" = 1 ]; then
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

ps_count() {
	# 设备侧进程判定只许 ps -eo comm | grep -cx <comm>（禁 pgrep -x/pkill -x）
	ps -eo comm 2>/dev/null | grep -cx "$1"
}

# 只读小工具：文件不存在/空/读失败统一写 na；不留换行/回车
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

# gsettings 读值 -> 规范化 token（去 uint32 前缀/单引号；失败写 na）
gs_get() {
	command -v gsettings >/dev/null 2>&1 || { printf 'na'; return 0; }
	v=$(as_user_bus timeout 5 gsettings get "$1" "$2" 2>/dev/null | head -1 | tr -d '\r')
	[ -n "$v" ] || { printf 'na'; return 0; }
	v=$(printf '%s' "$v" | sed -e 's/^uint32 //' -e "s/^'//" -e "s/'\$//")
	[ -n "$v" ] || v=na
	printf '%s' "$v"
}

snapshot() {
	echo "# fixture readback snapshot (read-only)"
	echo "uname_r=$(uname -r 2>/dev/null || echo unknown)"
	echo "hostname=$(hostname 2>/dev/null || echo unknown)"
	if [ -r /proc/sys/kernel/random/boot_id ]; then
		echo "boot_id=$(cat /proc/sys/kernel/random/boot_id 2>/dev/null || echo unknown)"
	fi

	if command -v wlr-randr >/dev/null 2>&1; then
		OUT=$(as_user wlr-randr 2>/dev/null)
	else
		OUT=""
	fi

	if [ -n "$OUT" ]; then
		printf '%s\n' "$OUT" | awk '
/^[^[:space:]]/ { n++; name[n] = $1; next }
/Modes:/ { inmodes = 1; next }
inmodes && /current/ {
	if (match($0, /[0-9]+x[0-9]+/)) { geom = substr($0, RSTART, RLENGTH); inmodes = 0 }
	next
}
/Transform:/ { if (n == 1 && tr == "") tr = $2 }
/Scale:/ { if (n == 1 && sc == "") sc = $2 }
END {
	outs = ""
	for (i = 1; i <= n; i++) {
		if (i > 1) outs = outs ","
		outs = outs name[i]
	}
	printf "outputs=%s\n", (outs == "" ? "none" : outs)
	printf "output_count=%d\n", n
	printf "geom=%s\n", (geom == "" ? "unknown" : geom)
	printf "transform=%s\n", (tr == "" ? "unknown" : tr)
	printf "scale=%s\n", (sc == "" ? "unknown" : sc)
}
'
	else
		echo "outputs=none"
		echo "output_count=0"
		echo "geom=unknown"
		echo "transform=unknown"
		echo "scale=unknown"
	fi

	# 屏态字段（只读 sysfs + 会话 gsettings；无值写 na；不含时间戳）
	D=$(drm_dir)
	B=$(bl_dir)
	DPMS=na; BLP=na; ABRI=na
	[ -n "$D" ] && DPMS=$(rd "$D/dpms")
	[ -n "$B" ] && { BLP=$(rd "$B/bl_power"); ABRI=$(rd "$B/actual_brightness"); }
	echo "drm_dpms=$DPMS"
	echo "bl_power=$BLP"
	echo "actual_brightness=$ABRI"
	echo "fb_blank=$(rd "$FB_BLANK_FILE")"
	echo "idle_delay=$(gs_get org.gnome.desktop.session idle-delay)"
	echo "lock_enabled=$(gs_get org.gnome.desktop.screensaver lock-enabled)"
	echo "sleep_inactive_ac_type=$(gs_get org.gnome.settings-daemon.plugins.power sleep-inactive-ac-type)"
	echo "sleep_inactive_battery_type=$(gs_get org.gnome.settings-daemon.plugins.power sleep-inactive-battery-type)"

	# 进程数（comm 截断 15 字符：iio-sensor-proxy -> iio-sensor-prox）
	echo "ps_phoc=$(ps_count phoc)"
	echo "ps_phosh=$(ps_count phosh)"
	echo "ps_iio_sensor_prox=$(ps_count iio-sensor-prox)"
	echo "ps_pipewire=$(ps_count pipewire)"
	echo "ps_wireplumber=$(ps_count wireplumber)"

	if [ -e /dev/uinput ]; then echo "dev_uinput=1"; else echo "dev_uinput=0"; fi
	if [ -e /dev/uhid ]; then echo "dev_uhid=1"; else echo "dev_uhid=0"; fi
}

selftest() {
	fail=0
	T=$(mktemp -d "${TMPDIR:-/tmp}/readback-selftest.XXXXXX") || exit 1
	trap 'rm -rf "$T"' EXIT
	mkdir -p "$T/drm/card0-DSI-1" "$T/bl/aw99706-backlight" "$T/bin" "$T/empty"
	printf 'Off\n' > "$T/drm/card0-DSI-1/dpms"
	printf '4\n' > "$T/bl/aw99706-backlight/bl_power"
	printf '1024\n' > "$T/bl/aw99706-backlight/actual_brightness"
	printf '4\n' > "$T/fb_blank"
	cat > "$T/bin/gsettings" <<'EOS'
#!/bin/sh
[ "$1" = "get" ] || exit 2
case "$2 $3" in
  "org.gnome.desktop.session idle-delay") echo "uint32 0" ;;
  "org.gnome.desktop.screensaver lock-enabled") echo "false" ;;
  "org.gnome.settings-daemon.plugins.power sleep-inactive-ac-type") echo "'nothing'" ;;
  "org.gnome.settings-daemon.plugins.power sleep-inactive-battery-type") echo "'nothing'" ;;
  *) exit 1 ;;
esac
EOS
	chmod +x "$T/bin/gsettings"

	out=$(READBACK_SELFTEST=1 SYS_DRM_DIR="$T/drm" SYS_BL_DIR="$T/bl" \
		FB_BLANK_FILE="$T/fb_blank" PATH="$T/bin:$PATH" \
		sh "$0" 2>/dev/null)

	check_kv() { # check_kv <key> <expected>
		got=$(printf '%s\n' "$out" | sed -n "s/^$1=//p" | head -1)
		if [ "$got" = "$2" ]; then
			echo "PASS  $1=$got"
		else
			echo "FAIL  $1=${got:-<missing>} (expect $2)"
			fail=1
		fi
	}
	check_kv drm_dpms Off
	check_kv bl_power 4
	check_kv actual_brightness 1024
	check_kv fb_blank 4
	check_kv idle_delay 0
	check_kv lock_enabled false
	check_kv sleep_inactive_ac_type nothing
	check_kv sleep_inactive_battery_type nothing
	if printf '%s\n' "$out" | grep -Eq '^(ts|utc|timestamp|date)='; then
		echo "FAIL  快照含时间戳字段（exit_restore 会不稳）"
		fail=1
	else
		echo "PASS  无时间戳字段"
	fi

	# 缺 sysfs/gsettings -> na（不得为空/不得崩）
	out2=$(READBACK_SELFTEST=1 SYS_DRM_DIR="$T/empty" SYS_BL_DIR="$T/empty" \
		FB_BLANK_FILE="$T/empty/none" PATH="$T/bin:$PATH" \
		sh "$0" 2>/dev/null)
	got=$(printf '%s\n' "$out2" | sed -n 's/^drm_dpms=//p' | head -1)
	[ "$got" = na ] && echo "PASS  缺 sysfs -> drm_dpms=na" || { echo "FAIL  缺 sysfs drm_dpms=${got:-<missing>}"; fail=1; }
	got=$(printf '%s\n' "$out2" | sed -n 's/^bl_power=//p' | head -1)
	[ "$got" = na ] && echo "PASS  缺 sysfs -> bl_power=na" || { echo "FAIL  缺 sysfs bl_power=${got:-<missing>}"; fail=1; }

	if [ "$fail" = 0 ]; then echo "== readback-restore selftest PASS =="; else echo "== readback-restore selftest FAIL =="; fi
	return "$fail"
}

case "${1:-}" in
selftest) selftest; exit $? ;;
esac
snapshot
exit 0
