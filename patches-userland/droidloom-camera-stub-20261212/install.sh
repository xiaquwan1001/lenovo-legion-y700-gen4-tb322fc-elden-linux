#!/bin/sh
# install.sh — 把 braun 相机枚举桩铺到设备上（三件：桩本体 + D-Bus policy + systemd unit）。
#
# 干什么：
#   1) /usr/local/libexec/droidloom-braun-camera-stub        755 root:root
#   2) /etc/dbus-1/system.d/org.braun.conf                   644 root:root（只授权 STUB_USER 一个 uid）
#   3) /etc/systemd/system/droidloom-braun-camera-stub.service 644 root:root（Before=droidloomd.service）
#   4) systemctl daemon-reload + reload dbus（policy 生效）+ enable --now
#   5) 自检：unit active、名字在 system bus 上、以 STUB_USER 身份 Properties.Get 拿到 1 条记录
#
# 用法（在仓库根跑；需要 root ssh 到设备）：
#   patches-userland/droidloom-camera-stub-20261212/install.sh [--tab root@192.168.7.1]
#                                                             [--user xuqianhui1001] [--dry-run]
#
# 注意：装了桩**不会**立刻改变 cell 读数 —— cell 的相机 provider 只在启动时枚举，
# 要看到 0→1 必须重启 cell（`systemctl --user restart droidloom.service`，属放行动作），
# 本脚本不做那一步（见报告 §4）。
#
# 卸载：uninstall.sh（同目录）。
set -eu

HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
TAB=root@192.168.7.1
STUB_USER=xuqianhui1001
DRY=0

while [ $# -gt 0 ]; do
	case "$1" in
	--tab) TAB=${2:?}; shift 2 ;;
	--user) STUB_USER=${2:?}; shift 2 ;;
	--dry-run) DRY=1; shift ;;
	-h|--help) sed -n '2,22p' "$0"; exit 0 ;;
	*) echo "unknown argument: $1" >&2; exit 2 ;;
	esac
done

STUB_SRC=$HERE/droidloom-braun-camera-stub
CONF_SRC=$HERE/org.braun.conf
UNIT_SRC=$HERE/droidloom-braun-camera-stub.service.in
for f in "$STUB_SRC" "$CONF_SRC" "$UNIT_SRC"; do
	[ -f "$f" ] || { echo "missing $f" >&2; exit 2; }
done

STUB_DST=/usr/local/libexec/droidloom-braun-camera-stub
CONF_DST=/etc/dbus-1/system.d/org.braun.conf
UNIT_DST=/etc/systemd/system/droidloom-braun-camera-stub.service
UNIT=droidloom-braun-camera-stub.service

run() { # 在设备上跑一段 sh
	timeout -k 5 120 ssh "$TAB" "$@"
}

STAGE=$(mktemp -d)
trap 'rm -rf "$STAGE"' EXIT
sed "s/@STUB_USER@/$STUB_USER/g" "$CONF_SRC" >"$STAGE/org.braun.conf"
sed "s/@STUB_USER@/$STUB_USER/g" "$UNIT_SRC" >"$STAGE/$UNIT"

echo "== 渲染后的 unit 差异面（User/Group）："
grep -nE '^(User|Group|BusName|ExecStart|Before|After)=' "$STAGE/$UNIT" | sed 's/^/   /'

if [ "$DRY" = 1 ]; then
	echo "== --dry-run：只打印将要执行的步骤"
	echo "   scp 三件 → $TAB:/tmp；install → $STUB_DST(755) $CONF_DST(644) $UNIT_DST(644)"
	echo "   systemctl daemon-reload；systemctl reload dbus；systemctl enable --now $UNIT"
	exit 0
fi

echo "== 1) 传三件到 /tmp"
timeout -k 5 120 scp -q "$STUB_SRC" "$TAB:/tmp/droidloom-braun-camera-stub.new"
timeout -k 5 120 scp -q "$STAGE/org.braun.conf" "$TAB:/tmp/org.braun.conf.new"
timeout -k 5 120 scp -q "$STAGE/$UNIT" "$TAB:/tmp/$UNIT.new"

echo "== 2) 落位 + reload + enable --now"
run "sh -s" <<EOF
set -eu
install -d -m 755 /usr/local/libexec
install -m 755 -o root -g root /tmp/droidloom-braun-camera-stub.new $STUB_DST
install -m 644 -o root -g root /tmp/org.braun.conf.new $CONF_DST
install -m 644 -o root -g root /tmp/$UNIT.new $UNIT_DST
rm -f /tmp/droidloom-braun-camera-stub.new /tmp/org.braun.conf.new /tmp/$UNIT.new
systemctl daemon-reload
systemctl reload dbus
systemctl enable --now $UNIT
EOF

echo "== 3) 自检"
run "sh -s" <<EOF
set -eu
echo "-- systemctl is-active"
systemctl is-active $UNIT
echo "-- is-enabled"
systemctl is-enabled $UNIT
echo "-- 名字在 system bus 上"
busctl --system list --no-pager | grep -E '^org\.braun' || { echo "org.braun 不在 bus 上" >&2; exit 1; }
echo "-- 以 $STUB_USER 身份做 broker 的那个调用（Properties.Get … Cameras）"
runuser -u $STUB_USER -- busctl --system call org.braun /org/braun \
	org.freedesktop.DBus.Properties Get ss org.braun.Camera1 Cameras
echo "-- Connect() 必须是 NotSupported"
runuser -u $STUB_USER -- busctl --system call org.braun /org/braun org.braun.Camera1 Connect 2>&1 || true
EOF

echo "== 装好。看 0→1 需要重启 cell（本脚本不重启）："
echo "   ssh $TAB 'su $STUB_USER -c \"XDG_RUNTIME_DIR=/run/user/\$(id -u $STUB_USER) systemctl --user restart droidloom.service\"'"
