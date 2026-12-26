#!/bin/sh
# readback-restore.sh — 设备侧只读快照（exit_restore 基线比对用；POSIX sh）
#
# 经 device-ctl put 整文件上传到 /tmp/fixture-readback-restore.sh 后 `sh` 执行。
# 只读：uname/hostname/boot_id、wlr-randr 几何/变换/输出、ps -eo comm | grep -cx 进程数、
#       /dev/uinput /dev/uhid 存在性。禁用 pgrep -x/pkill -x；不写设备文件、不杀进程。
# 输出 KEY=VALUE；不含时间戳（exit_restore 逐字段比对）。
set -u

DEV_UID=${DEV_UID:-1001}
RUN_DIR=${RUN_DIR:-/run/user/$DEV_UID}
WAYLAND_DISP=${WAYLAND_DISP:-wayland-0}

as_user() {
	if command -v setpriv >/dev/null 2>&1; then
		setpriv --reuid="$DEV_UID" --regid="$DEV_UID" --init-groups \
			env HOME="$RUN_DIR" XDG_RUNTIME_DIR="$RUN_DIR" \
			WAYLAND_DISPLAY="$WAYLAND_DISP" "$@"
	else
		env HOME="$RUN_DIR" XDG_RUNTIME_DIR="$RUN_DIR" \
			WAYLAND_DISPLAY="$WAYLAND_DISP" "$@"
	fi
}

ps_count() {
	# 设备侧进程判定只许 ps -eo comm | grep -cx <comm>（禁 pgrep -x/pkill -x）
	ps -eo comm 2>/dev/null | grep -cx "$1"
}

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

# 进程数（comm 截断 15 字符：iio-sensor-proxy -> iio-sensor-prox）
echo "ps_phoc=$(ps_count phoc)"
echo "ps_phosh=$(ps_count phosh)"
echo "ps_iio_sensor_prox=$(ps_count iio-sensor-prox)"
echo "ps_pipewire=$(ps_count pipewire)"
echo "ps_wireplumber=$(ps_count wireplumber)"

if [ -e /dev/uinput ]; then echo "dev_uinput=1"; else echo "dev_uinput=0"; fi
if [ -e /dev/uhid ]; then echo "dev_uhid=1"; else echo "dev_uhid=0"; fi
exit 0
