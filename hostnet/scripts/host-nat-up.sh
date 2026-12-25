#!/bin/bash
# host-nat-up.sh — 给 USB-NCM 平板（192.168.7.0/24）开宿主 NAT 出口（幂等，需 sudo）。
#
# 背景：平板 usb0=192.168.7.1，宿主 enx021e5eede102 由设备 udhcpd 租到 192.168.7.x；
# 平板侧 `usb0-host-route.sh` 已自动发现宿主 IP 并加 default via（metric 700 兜底）。
# 但宿主默认 `ip_forward=0` 且无 MASQUERADE ⇒ 设备 curl 得 000（WiFi 连上时 metric 600 优先无影响）。
#
# 用法：
#   sudo hostnet/scripts/host-nat-up.sh            # 开 ip_forward + NAT（MASQUERADE + FORWARD）
#   sudo hostnet/scripts/host-nat-up.sh --check    # 只读检查（缺项 rc=1）
#   sudo hostnet/scripts/host-nat-up.sh --down     # 撤规则并关 ip_forward
#   UPLINK=eno1 sudo hostnet/scripts/host-nat-up.sh   # 指定出口网卡（默认取默认路由网卡，排除 USB）
set -euo pipefail

USB_MAC=${USB_MAC:-02:1e:5e:ed:e1:02}
MODE=up
case "${1:-}" in
	--check) MODE=check ;;
	--down)  MODE=down ;;
	""|up)   MODE=up ;;
	-h|--help) sed -n '2,18p' "$0"; exit 0 ;;
	*) echo "用法: $0 [--check|--down]" >&2; exit 2 ;;
esac

if [ "$(id -u)" != 0 ]; then
	echo "需要 root：sudo $0 ${1:-}" >&2
	exit 1
fi

find_usb_if() {
	if [ -n "${USB_IF:-}" ]; then printf '%s\n' "$USB_IF"; return 0; fi
	for d in /sys/class/net/*; do
		n=${d##*/}
		[ "$n" = lo ] && continue
		[ "$(cat "$d/address" 2>/dev/null)" = "$USB_MAC" ] && { printf '%s\n' "$n"; return 0; }
	done
	return 1
}

USB_IF=$(find_usb_if) || { echo "MISS: 找不到 MAC=$USB_MAC 的 USB-NCM 网卡（设备枚举了吗？）" >&2; exit 1; }

if [ -n "${UPLINK:-}" ]; then
	UP=$UPLINK
else
	UP=""
	# 默认路由网卡（按 metric 顺序，排除 USB 网卡自身）
	while read -r dev; do
		[ -n "$dev" ] && [ "$dev" != "$USB_IF" ] && { UP=$dev; break; }
	done < <(ip route show default 2>/dev/null | awk '{for(i=1;i<=NF;i++) if($i=="dev") print $(i+1)}' | awk '!seen[$0]++')
fi
[ -n "$UP" ] && ip link show "$UP" >/dev/null 2>&1 || { echo "MISS: 没有可用出口网卡（UPLINK=$UP）" >&2; exit 1; }

have_rule() { "$@" >/dev/null 2>&1; }
NAT_RULE=(-t nat POSTROUTING -s 192.168.7.0/24 -o "$UP" -j MASQUERADE)
FWD_OUT=(-s 192.168.7.0/24 -o "$UP" -j ACCEPT)
FWD_IN=(-d 192.168.7.0/24 -i "$UP" -m conntrack --ctstate RELATED,ESTABLISHED -j ACCEPT)

fwd=$(sysctl -n net.ipv4.ip_forward 2>/dev/null || echo 0)
nat_ok=0; out_ok=0; in_ok=0
iptables -t nat -C "${NAT_RULE[@]}" 2>/dev/null && nat_ok=1 || true
iptables -C "${FWD_OUT[@]}" 2>/dev/null && out_ok=1 || true
iptables -C "${FWD_IN[@]}" 2>/dev/null && in_ok=1 || true

echo "USB_IF=$USB_IF  UPLINK=$UP  ip_forward=$fwd  masq=$nat_ok fwd_out=$out_ok fwd_in=$in_ok"

if [ "$MODE" = check ]; then
	if [ "$fwd" = 1 ] && [ "$nat_ok$out_ok$in_ok" = 111 ]; then
		echo "OK: USB-NCM NAT 已就绪"
		exit 0
	fi
	echo "MISS: NAT 未就绪 → 跑 sudo $0"
	exit 1
fi

if [ "$MODE" = down ]; then
	iptables -t nat -D "${NAT_RULE[@]}" 2>/dev/null || true
	iptables -D "${FWD_OUT[@]}" 2>/dev/null || true
	iptables -D "${FWD_IN[@]}" 2>/dev/null || true
	sysctl -q -w net.ipv4.ip_forward=0 || true
	echo "DOWN: 已撤 USB-NCM NAT 规则与 ip_forward"
	exit 0
fi

sysctl -q -w net.ipv4.ip_forward=1
nat_ok=0; out_ok=0; in_ok=0
iptables -t nat -C "${NAT_RULE[@]}" 2>/dev/null && nat_ok=1 || { iptables -t nat -A "${NAT_RULE[@]}"; nat_ok=1; }
iptables -C "${FWD_OUT[@]}" 2>/dev/null && out_ok=1 || { iptables -A "${FWD_OUT[@]}"; out_ok=1; }
iptables -C "${FWD_IN[@]}" 2>/dev/null && in_ok=1 || { iptables -A "${FWD_IN[@]}"; in_ok=1; }
echo "UP: ip_forward=$(sysctl -n net.ipv4.ip_forward) NAT via $UP 已就绪"
echo "验证（设备侧）: curl -s -o /dev/null -w '%{http_code}\\n' http://deb.debian.org/debian/  # 期望 200（WiFi 断开/USB 优先时）"
