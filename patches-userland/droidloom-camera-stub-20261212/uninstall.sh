#!/bin/sh
# uninstall.sh — 撤掉 braun 相机枚举桩（三件全删 + disable）。
#
# 用法：
#   patches-userland/droidloom-camera-stub-20261212/uninstall.sh [--tab root@192.168.7.1] [--dry-run]
#
# 语义：桩是本轮新装的件（落位前设备上不存在这三件），所以回滚 = 停 + 删 + reload。
# 删完**不会**立刻把 cell 读数改回 0 —— cell 的枚举在 provider 启动时发生，
# 停桩后要重启 cell（`systemctl --user restart droidloom.service`）才回到 0 台。
set -eu

TAB=root@192.168.7.1
DRY=0

while [ $# -gt 0 ]; do
	case "$1" in
	--tab) TAB=${2:?}; shift 2 ;;
	--dry-run) DRY=1; shift ;;
	-h|--help) sed -n '2,12p' "$0"; exit 0 ;;
	*) echo "unknown argument: $1" >&2; exit 2 ;;
	esac
done

STUB_DST=/usr/local/libexec/droidloom-braun-camera-stub
CONF_DST=/etc/dbus-1/system.d/org.braun.conf
UNIT_DST=/etc/systemd/system/droidloom-braun-camera-stub.service
UNIT=droidloom-braun-camera-stub.service

if [ "$DRY" = 1 ]; then
	echo "== --dry-run：将要执行"
	echo "   systemctl disable --now $UNIT"
	echo "   rm -f $STUB_DST $CONF_DST $UNIT_DST"
	echo "   systemctl daemon-reload；systemctl reload dbus"
	exit 0
fi

timeout -k 5 180 ssh "$TAB" "sh -s" <<EOF
set -eu
systemctl disable --now $UNIT || true
rm -f $STUB_DST $CONF_DST $UNIT_DST
systemctl daemon-reload
systemctl reload dbus
echo "-- 残留检查（都应为空）"
ls -l $STUB_DST $CONF_DST $UNIT_DST 2>&1 || true
busctl --system list --no-pager | grep -E '^org\.braun' || echo "(org.braun 不在 bus 上 = 已撤干净)"
EOF
echo "== 已撤。要让 cell 读数回 0 需重启 cell（本脚本不做）。"
