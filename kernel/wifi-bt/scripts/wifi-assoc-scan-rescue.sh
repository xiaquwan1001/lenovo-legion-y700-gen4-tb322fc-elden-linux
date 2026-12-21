#!/bin/sh
# wifi-assoc-scan-rescue.sh — 草案（未上机定稿）：关联后做一次短离频（或全频段 scan trigger），
# 绕开 WCN7850 固件对部分 5 GHz 热点「关联后不上送 beacon / 报 bmiss」的状态（见报告 §6–§10）
#
# 背景（kernel/wifi-bt/reports/ath12k-vht-p40-20261216.md）：
#   平板（WCN7850/ath12k）关联 P40 Pro 5 GHz 热点（5745/ch149/VHT80，无 HE）后
#   `beacon rx` 恒 1、~6.4 s 后固件 `wmi roam event reason 2`（BEACON_MISS）拆链、无 DHCP。
#   **关联后做一次全频段 `iw dev wlan0 scan`（~14 s）即稳定**：`beacon rx` 10/s、
#   有 IPv4、无 reason 2；**每次重新关联都要重扫**。单频 5745 扫描无效。
#   根因未定（phymode 假设已证伪）；本服务是兜底，只在匹配的 SSID 上触发，
#   不碰 ustcnet/vivo 等正常 AP。
#
# usage:
#   wifi-assoc-scan-rescue.sh            # 常驻循环（systemd 服务用法）
#   wifi-assoc-scan-rescue.sh --once     # 只跑一轮检测（调试）
#   wifi-assoc-scan-rescue.sh --check    # 只报状态不扫描
#   wifi-assoc-scan-rescue.sh --quiet
# 环境变量（/etc/conf.d/wifi-assoc-scan-rescue）：
#   RESCUE_SSIDS   空白分隔的 SSID 白名单，必须显式配置（默认空 = 什么都不做，防误扫）
#   RESCUE_IFACE   默认 wlan0
#   RESCUE_DELAY   关联→触发前的等待秒数（默认 0；实测 reason2 在 assoc 后 ~6.4 s，
#                  必须 ≤ ~3 s；脚本会等 authorized: yes 后再等这么长）
#   RESCUE_AUTH_WAIT  等 authorized: yes 的最长秒数（默认 4）
#   RESCUE_FREQ       离频目标（MHz，默认 5180；必需是合法/非当前信道，避免当前信道）
#   RESCUE_DUR_MS     纯离频时长 ms（默认 200；实测 100 ms 即可）
# 触发动作：先 `iw dev <iface> offchannel <freq> <ms>`（纯离频，不扫描；实测 100 ms 即救活）；
# 若该命令失败再退到 `iw dev <iface> scan trigger`（全频段异步）。失败只记日志，不重试。
set -u

IFACE="${RESCUE_IFACE:-wlan0}"
RESCUE_SSIDS="${RESCUE_SSIDS:-}"
DELAY="${RESCUE_DELAY:-0}"
AUTH_WAIT="${RESCUE_AUTH_WAIT:-4}"
RESCUE_FREQ="${RESCUE_FREQ:-5180}"
RESCUE_DUR_MS="${RESCUE_DUR_MS:-200}"
MODE=loop
QUIET=0

for arg in "$@"; do
	case "$arg" in
	--once) MODE=once ;;
	--loop) MODE=loop ;;
	--check) MODE=check ;;
	--quiet) QUIET=1 ;;
	-h | --help)
		sed -n '2,36p' "$0"
		exit 0
		;;
	*)
		printf '[scan-rescue] unknown arg: %s\n' "$arg" >&2
		exit 2
		;;
	esac
done

log() { [ "$QUIET" = 1 ] || printf '[scan-rescue] %s\n' "$*"; }

link_info() {
	iw dev "$IFACE" link 2>/dev/null
}
cur_bssid() {
	link_info | awk '/^Connected to/{print $3; exit}'
}
cur_ssid() {
	link_info | awk '/^\tSSID:/{sub(/^\tSSID: /, ""); print; exit}'
}
auth_yes() {
	iw dev "$IFACE" station dump 2>/dev/null | grep -q 'authorized:[[:space:]]*yes'
}
ssid_allowed() {
	[ -n "$RESCUE_SSIDS" ] || return 1
	printf '%s\n' "$RESCUE_SSIDS" | grep -qxF "$1"
}

# rescue_one <bssid>: 已关联到白名单 SSID，等授权后触发一次全频段 scan trigger
rescue_one() {
	bssid="$1"
	i=0
	limit=$((AUTH_WAIT * 5))
	while [ "$i" -lt "$limit" ]; do
		[ "$(cur_bssid)" = "$bssid" ] || return 1
		auth_yes && break
		sleep 0.2
		i=$((i + 1))
	done
	if ! auth_yes; then
		log "bssid=$bssid authorized 未就绪 (${AUTH_WAIT}s) — 放弃"
		return 1
	fi
	[ "$DELAY" -gt 0 ] 2>/dev/null && sleep "$DELAY"
	if iw dev "$IFACE" offchannel "$RESCUE_FREQ" "$RESCUE_DUR_MS" >/dev/null 2>&1; then
		log "bssid=$bssid authorized → 已做纯离频 ${RESCUE_FREQ}MHz/${RESCUE_DUR_MS}ms"
		return 0
	fi
	if iw dev "$IFACE" scan trigger >/dev/null 2>&1; then
		log "bssid=$bssid authorized → offchannel 失败，已提交全频段 scan trigger"
		return 0
	fi
	log "bssid=$bssid offchannel/scan trigger 均失败"
	return 1
}

do_once() {
	bssid=$(cur_bssid)
	if [ -z "$bssid" ]; then
		log "未连接 — skip"
		return 2
	fi
	ssid=$(cur_ssid)
	if ! ssid_allowed "$ssid"; then
		log "ssid='$ssid' 不在白名单 — skip"
		return 2
	fi
	rescue_one "$bssid"
}

case "$MODE" in
check)
	bssid=$(cur_bssid)
	ssid=$(cur_ssid)
	if [ -z "$bssid" ]; then
		printf 'iface=%s state=disconnected\n' "$IFACE"
	else
		printf 'iface=%s bssid=%s ssid=%s allowed=%s\n' \
			"$IFACE" "$bssid" "$ssid" \
			"$(ssid_allowed "$ssid" && echo yes || echo no)"
	fi
	;;
once)
	do_once
	;;
loop)
	log "start: iface=$IFACE ssids=[$RESCUE_SSIDS] delay=${DELAY}s"
	handled=""
	while :; do
		bssid=$(cur_bssid)
		if [ -z "$bssid" ]; then
			handled=""
			sleep 1
			continue
		fi
		if [ "$bssid" != "$handled" ]; then
			ssid=$(cur_ssid)
			if ssid_allowed "$ssid"; then
				rescue_one "$bssid" || true
			else
				log "ssid='$ssid' 不在白名单 — 本关联跳过"
			fi
			handled="$bssid"
		fi
		sleep 0.3
	done
	;;
esac
