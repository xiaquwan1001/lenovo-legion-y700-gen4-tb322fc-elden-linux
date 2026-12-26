#!/bin/sh
# screen-geom.sh — 设备侧只读脚本：wlr-randr 输出列表/几何/transform/scale（POSIX sh）
#
# 经 device-ctl put 整文件上传到 /tmp/fixture-screen-geom.sh 后 `sh` 执行；
# 不写设备文件、不改状态；不硬编码个人路径/序列号。
# 环境：DEV_UID（默认 1001）、WAYLAND_DISP（默认 wayland-0）、RUN_DIR。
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

if ! command -v wlr-randr >/dev/null 2>&1; then
	echo "geom=unknown"
	echo "transform=unknown"
	echo "scale=unknown"
	echo "outputs=none"
	echo "output_count=0"
	echo "note=wlr-randr_missing"
	exit 4
fi

OUT=$(as_user wlr-randr 2>&1)
rc=$?
if [ "$rc" != 0 ] || [ -z "$OUT" ]; then
	echo "geom=unknown"
	echo "transform=unknown"
	echo "scale=unknown"
	echo "outputs=none"
	echo "output_count=0"
	echo "note=wlr-randr_failed_rc=$rc"
	exit 1
fi

printf '%s\n' "$OUT" | awk '
/^[^[:space:]]/ {
	n++
	name[n] = $1
	next
}
/Modes:/ { inmodes = 1; next }
inmodes && /current/ {
	if (match($0, /[0-9]+x[0-9]+/)) {
		geom = substr($0, RSTART, RLENGTH)
		inmodes = 0
	}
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
exit 0
