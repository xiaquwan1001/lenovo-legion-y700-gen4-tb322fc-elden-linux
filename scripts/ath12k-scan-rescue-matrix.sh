#!/bin/sh
# RETIRED 2026-12-20：零活引用/一次性或已取代（见 reports/doc-script-audit-20261220.md）
# ath12k-scan-rescue-matrix.sh — 设备侧：缩小「关联后全频段 scan 救活 5 GHz 热点」的触发面
#
# 背景（reports/ath12k-vht-p40-20261216.md §5）：
#   平板 vk212 关联 P40 Pro 5 GHz 热点（5745/ch149/VHT80）后 `beacon rx` 恒 1、
#   ~6.4 s 后固件 `wmi roam event reason 2`（BEACON_MISS）拆链、无 DHCP。
#   关联后做一次**全频段** `iw dev wlan0 scan`（~14 s）→ 立刻稳定（`beacon rx` 10/s、
#   有 IPv4、无 reason 2）。单频 `scan freq 5745` 无效。根因未定。
#
# 本脚本把「全频段 scan 到底哪一维在起作用」拆成可单变量跑的变体：每次只做一件事，
# 采 `beacon rx` 与 dmesg `reason 2` 计数，输出一行结果。前提：wlan0 未连接时被调用，
# 由调用方/上层（NM 或 wpa_supplicant）负责发起连接；脚本自己等「已 associated」后
# 在 trigger_delay 秒执行本变体的扫描动作。
#
# usage:
#   sh ath12k-scan-rescue-matrix.sh <variant> [trigger_delay_s] [window_s] [iface]
# variants:
#   none       对照：不扫描（预期必败）
#   full       全频段阻塞扫描 `iw dev wlan0 scan`（已实测救活）
#   full_trig  全频段异步 `iw dev wlan0 scan trigger`（验证异步也够）
#   f5745      单频当前信道（已实测无效，复现用）
#   f5180      单频**另一** 5 GHz 信道（测「离频再回」是否就够）
#   s2412      单频 2.4 GHz 信道 2412（最小化离频探针；测最短有效动作）
#   b5         仅 5 GHz 全部非 DFS+DFS 信道（测「5 GHz 全扫」是否就够）
#   b24        仅 2.4 GHz（测「别的频段」是否就够）
#   rep5745    连续 25 次单频 5745 扫描（测「时长/跨过 bmiss 窗口」是否就够）
#   roc        离频 14 s（`iw roc 5180 14000`，不扫描只离频；测「离频」本身）
#   offc100 / offc1000  纯离频 100 ms / 1000 ms（`iw dev wlan0 offchannel 5180 <ms>`，不扫描）
# 环境变量：
#   DBG=1      先写 debug_mask=0x102(WMI|MGMT)（需 root），并计入 mgmt rx 事件数
# 退出码：0 = PASS（无新增 reason 2 且 beacon rx 增长）；1 = FAIL；2 = 用法/前置错误
#
# 判据（每次运行）：
#   PASS ⇔ reason2 增量 = 0 且 beacon rx 末值 − 执行前值 ≥ 3 且链路仍 connected
# 注意：若 trigger_delay ≥ ~5 s，可能已在 reason 2 拆链之后 ⇒ 该次作废（记 VOID）。
set -u

VARIANT="${1:-}"
DELAY="${2:-1}"
WINDOW="${3:-45}"
IFACE="${4:-wlan0}"

case "$VARIANT" in
none | full | full_trig | f5745 | f5180 | s2412 | b5 | b24 | rep5745 | roc | offc100 | offc1000) ;;
*)
	sed -n '2,30p' "$0"
	exit 2
	;;
esac

DHCP5="5180 5200 5220 5240 5260 5280 5300 5320 5500 5520 5540 5560 5580 5600 5620 5640 5660 5680 5700 5720 5745 5765 5785 5805 5825"

brec() {
	iw dev "$IFACE" station dump 2>/dev/null |
		awk '/beacon rx:/{print $3; exit}'
}
r2() {
	dmesg 2>/dev/null | grep -c 'reason 2'
}
mgmtrx() {
	dmesg 2>/dev/null | grep -c 'mgmt rx event status'
}
is_conn() {
	iw dev "$IFACE" link 2>/dev/null | grep -q 'Connected to'
}

# 前置：等 association 出现（最多 25 s）
i=0
while [ "$i" -lt 50 ]; do
	is_conn && break
	sleep 0.5
	i=$((i + 1))
done
if ! is_conn; then
	printf 'variant=%s result=VOID reason=not-associated\n' "$VARIANT"
	exit 2
fi
t0=$(date +%s)
b0=$(brec)
r0=$(r2)

sleep "$DELAY"

# 若还没到触发点就被固件拆链 => 作废，不把「已掉线」算成变体效果
if [ "$VARIANT" != none ] && ! is_conn; then
	printf 'variant=%s delay=%s result=VOID reason=disconnected-before-trigger b0=%s r0=%s\n' \
		"$VARIANT" "$DELAY" "$b0" "$r0"
	exit 1
fi
b1=$(brec)
r1=$(r2)
m1=$(mgmtrx)

rc=0
case "$VARIANT" in
none) : ;;
full) iw dev "$IFACE" scan >/dev/null 2>&1 || rc=$? ;;
full_trig) iw dev "$IFACE" scan trigger >/dev/null 2>&1 || rc=$? ;;
f5745) iw dev "$IFACE" scan freq 5745 >/dev/null 2>&1 || rc=$? ;;
f5180) iw dev "$IFACE" scan freq 5180 >/dev/null 2>&1 || rc=$? ;;
s2412) iw dev "$IFACE" scan freq 2412 >/dev/null 2>&1 || rc=$? ;;
b5) # shellcheck disable=SC2086
	iw dev "$IFACE" scan freq $DHCP5 >/dev/null 2>&1 || rc=$? ;;
b24) iw dev "$IFACE" scan freq 2412 2437 2462 >/dev/null 2>&1 || rc=$? ;;
rep5745)
	n=0
	while [ "$n" -lt 25 ]; do
		iw dev "$IFACE" scan freq 5745 >/dev/null 2>&1 || true
		n=$((n + 1))
	done
	;;
roc) iw dev "$IFACE" roc start 5180 14000 >/dev/null 2>&1 || rc=$? ;;
offc100) iw dev "$IFACE" offchannel 5180 100 >/dev/null 2>&1 || rc=$? ;;
offc1000) iw dev "$IFACE" offchannel 5180 1000 >/dev/null 2>&1 || rc=$? ;;
esac
tcmd=$(date +%s)

# 采样窗：覆盖 reason 2 的 ~6.4 s 判据 + 稳态 20 s
sleep "$WINDOW"
b2=$(brec)
r2n=$(r2)
m2=$(mgmtrx)
link=down
is_conn && link=up

d_r=$((r2n - r1))
d_b=$((b2 - b1))
verdict=FAIL
if [ "$d_r" = 0 ] && [ "$d_b" -ge 3 ] && [ "$link" = up ]; then
	verdict=PASS
fi

printf 'variant=%s delay=%s window=%s rc=%s scan_s=%s link=%s beacon_rx=%s->%s(+%s) reason2=+%s mgmt_rx=+%s verdict=%s\n' \
	"$VARIANT" "$DELAY" "$WINDOW" "$rc" "$((tcmd - t0))" "$link" \
	"${b1:-0}" "${b2:-0}" "$d_b" "$d_r" "$((m2 - m1))" "$verdict"
[ "$verdict" = PASS ]
