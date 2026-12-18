#!/bin/sh
# net-up.sh (NM) — bring up WiFi at boot via NetworkManager, with the old
# manual wpa_supplicant+udhcpc path kept as an automatic fallback.
#
# Ordering: NetworkManager needs the system D-Bus, which start-desktop.sh also
# starts; whichever runs first creates it (idempotent). usb0 must stay
# unmanaged (99-unmanaged.conf) so this can never break the USB SSH lifeline.
#
# 2026-09-30: switched from manual wpa_supplicant to NM so phosh's status bar
# and Settings→Network work.  First-time profile creation is done once with
# `nmcli device wifi connect "<ssid>" password "<psk>"` (persisted by NM).
set -u
# 无线接口名**按发行版不同**（2026-10-26 Debian 根实测）：
#   Alpine 无 systemd-udevd 的可预测命名 ⇒ wlan0
#   Debian/systemd 有 net.ifnames ⇒ wlp1s0（本机 ath12k 走 PCIe：wlp1s0）
# 写死 wlan0 的后果：等 90×2 s 后失败、`net-up.service` 报 failed、WiFi 永不自动连。
# 取法按优先级：env 覆盖 → sysfs 里带 wireless 目录的第一块 → iw → rtnl 名里 wlan*/wlp*。
wifi_iface() {
	for d in /sys/class/net/*; do
		[ -d "$d/wireless" ] || continue
		n=${d##*/}
		[ "$n" = "p2p-dev-$(echo "$n" | sed 's/^p2p-dev-//')" ] && continue
		echo "$n"; return 0
	done
	return 1
}
IF=${WIFI_IF:-}          # 显式覆盖优先；否则留空，交给下面的探测循环

CONF=/etc/wpa_supplicant/wpa_supplicant.conf
MANUAL=/usr/local/sbin/net-up-manual.sh
LOG=/run/net-up.log

log() { echo "net-up: $*" >>"$LOG"; echo "net-up: $*" > /dev/kmsg; }
have_addr() { ip -4 addr show "$IF" 2>/dev/null | grep -q "inet "; }

: >"$LOG"

# system D-Bus (started early by /init; here only ensure it exists — socket
# check avoids the boot race that killed the path socket on 2026-09-30)
if [ ! -S /run/dbus/system_bus_socket ]; then
	setsid dbus-daemon --system >>"$LOG" 2>&1
	i=0
	while [ ! -S /run/dbus/system_bus_socket ] && [ "$i" -lt 50 ]; do
		sleep 0.1; i=$((i+1))
	done
fi

# never let NM manage the USB gadget
mkdir -p /etc/NetworkManager/conf.d
cp -f /usr/local/sbin/99-unmanaged.conf /etc/NetworkManager/conf.d/99-unmanaged.conf 2>/dev/null

# wait for the wireless iface (up to 3 min; created by ath12k-retry.sh)
# ⚠️ 接口名**必须在循环里反复探测**，不能在开头只解析一次：ath12k 绑定是异步的
# （本机 ~9–21 s 才出 phy），开头那一刻 /sys/class/net/*/wireless 还不存在 ⇒ 一次失败就
# 永久回落 wlan0 ⇒ Debian 根上打 "wlan0 never appeared"、`net-up.service` failed
# （2026-10-26 实测；WiFi 最终靠 NM 自己的 autoconnect 起来，掩盖了这个 bug）。
i=0
while [ "$i" -lt 90 ]; do
	# 已解析到的名字若消失（重绑定/重命名），作废重探
	if [ -n "$IF" ] && [ ! -e "/sys/class/net/$IF" ]; then IF=; fi
	if [ -z "$IF" ]; then
		IF=$(wifi_iface 2>/dev/null) || IF=
		[ -n "$IF" ] && log "wireless iface detected: $IF"
	fi
	[ -n "$IF" ] && break
	sleep 2; i=$((i+1))
done
[ -n "$IF" ] || { log "no wireless iface after 180 s"; exit 1; }

# start NetworkManager if not already running
if ! ps -eo comm 2>/dev/null | grep -qx NetworkManager; then
	NetworkManager >>"$LOG" 2>&1
	log "NetworkManager started"
fi

# 没有任何已保存的 WiFi 凭据（人项）⇒ 不是失败；配好凭据后 NM 自动建 profile 并自连。
# 2026-12-18：新重建根（Denial trixie）上无凭据，旧行为会白等 200 s 再把 net-up.service 打成 failed。
if ! nmcli -t -f TYPE connection show 2>/dev/null | grep -qx '802-11-wireless'; then
	log "no saved WiFi profile (credentials human-gated) — leaving $IF to NM"
	exit 0
fi

# wait for an IPv4 address (NM auto-connects the saved profile)
i=0
while [ "$i" -lt 100 ]; do
	have_addr && { log "$IF up via NM: $(ip -4 addr show $IF | grep -o 'inet [0-9.]*')"; exit 0; }
	sleep 2; i=$((i+1))
done

# No automatic fallback to the manual wpa_supplicant + udhcpc path anymore.
#
# 2026-10-06 实测：NM 自己的 DHCP 会成功（只是链路在头 ~2 min 抖动时慢），而自动回退起
# 第二套管理器是确定性 bug（PITFALLS #117）：手动脚本先 pkill wpa_supplicant 杀掉 NM 的
# 实例、NM 0.75 s 内又拉起自己的；若手动脚本再按「一个网卡一个管理器」把 wlan0 从 NM
# 摘成 unmanaged，一旦手动路径失败就留下「谁都不管」的死状态（实测出现过）。
#
# net-up-manual.sh 仍保留，供「没有 NetworkManager」的设备单独调用。
log "NM did not bring up $IF in ~200s; leaving it to NM (no manual fallback)"
exit 1
