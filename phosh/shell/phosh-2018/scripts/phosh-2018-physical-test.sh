#!/bin/bash
# phosh-2018-physical-test.sh — 人工物理旋转 + 旋转建议按钮 tap 真机检测脚本
#
# 做法：部署 phosh !2018 P0 件（sha ff4d7ea6…，commit 563876e6）→ 开启 phosh debug →
# 用 gdb harness 置 mode=SENSOR_SUGGEST / orientation-locked=0 / suggestion-inhibited=0 →
# 轮询 journal 实时打印 Rotation suggestion / Orientation changed / accepted 行。
# 用户把机身转到 normal / left-up / right-up / bottom-up（每个方向 ≥2 次）并点按旋转建议按钮；
# 按 Ctrl-C 结束，脚本自动：
#   - 保存 journal 摘录到 phosh/reports/artifacts/phosh-2018-physical-test-<UTC>/rotation-journal.txt 与 summary.txt
#   - 恢复原版 phosh（撤 divert/hold、删 .phoshdebug、重启 greetd）
#   - 打印计数摘要（Orientation changed / Rotation suggestion / accepted / Claimed/Released/stale）
#
# 用法（宿主侧，在仓根或任意目录执行）：
#   bash phosh/shell/phosh-2018/scripts/phosh-2018-physical-test.sh [--duration SEC]
#   --duration 0（默认）= 按 Ctrl-C 结束；--duration 180 = 最多跑 180 秒后自动结束并清理
#
# 边界：需要设备在线（Linux）；部署/恢复经 device/scripts/device-ctl（device-lock 串行）；
#       不写 boot/GPT/分区；不安装 apt 包；不修改内核。
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/../../../.." && pwd)
cd "$ROOT" || exit 1
DCTL="$ROOT/device/scripts/device-ctl"
BIN="$ROOT/device/out/phosh-2018-20261224/phosh-2018-intent-563876e6"
BIN_SHA="ff4d7ea646f467ff493b177e8287d7c0a859baabc3b8af388266fe310210b224"
STOCK_SHA="8f6dc44b86c049c91811f8f21f3b8cff7ef2ef3d05c64e9bdb610f95bbb6a69e"
DURATION=0
while [ $# -gt 0 ]; do
	case "$1" in
	--duration) DURATION="${2:?--duration 需要秒数}"; shift 2 ;;
	-h|--help) sed -n '2,22p' "$0"; exit 0 ;;
	*) echo "unknown arg: $1" >&2; exit 2 ;;
	esac
done
[ -f "$BIN" ] || { echo "缺少被测件：$BIN" >&2; exit 1; }
[ "$(sha256sum "$BIN" | awk '{print $1}')" = "$BIN_SHA" ] || { echo "被测件 sha 不符：$BIN" >&2; exit 1; }

TS=$(date -u +%Y%m%dT%H%M%SZ)
OUT="$ROOT/phosh/reports/artifacts/phosh-2018-physical-test-$TS"
mkdir -p "$OUT"
LOG="$OUT/rotation-journal.txt"
SUMMARY="$OUT/summary.txt"
TMP=$(mktemp -d /tmp/phosh2018-phys.XXXXXX)
CLEANED=0

dc() { LOCK_WAIT="${LOCK_WAIT:-120}" timeout -k 5 60 "$DCTL" "$@"; }
dc_ssh() { LOCK_WAIT="${LOCK_WAIT:-120}" timeout -k 5 60 "$DCTL" ssh "$@"; }
say() { printf '%s\n' "$*" | tee -a "$SUMMARY"; }
SCREEN_TEARDOWN_SH=${SCREEN_TEARDOWN_SH:-$ROOT/device/scripts/fixture-screen-teardown.sh}
# 收尾统一屏态终态（restore 之后）：熄屏 + 读回 drm_dpms=Off（device/fixtures 统一入口）
teardown_screen() {
	if [ ! -x "$SCREEN_TEARDOWN_SH" ]; then
		say "screen_teardown=FAIL reason=missing-helper $SCREEN_TEARDOWN_SH"
		return 4
	fi
	local tout rc=0
	tout=$(bash "$SCREEN_TEARDOWN_SH" --out "$OUT" 2>&1) || rc=$?
	printf '%s\n' "$tout" >> "$OUT/screen-teardown.log" 2>/dev/null || true
	printf '%s\n' "$tout" | grep -E '^(drm_dpms|bl_power|screen_off|screen_teardown|screen_teardown_reason)=' | tee -a "$SUMMARY"
	return "$rc"
}

write_ctl() {
	cat > "$TMP/phosh2018-ctl.sh" <<'EOF'
#!/bin/sh
# test harness: inject rotation manager state via gdb (2026-12-24)
set -eu
pid=$(ps -eo pid=,comm= | awk '$2=="phosh"{print $1; exit}')
[ -n "$pid" ] || { echo "phosh not running" >&2; exit 1; }
run_gdb() {
  timeout -k 5 30 gdb -q -p "$pid" -batch \
    -ex "set pagination off" -ex "set confirm off" -ex "thread 1" \
    -ex 'set $rm = (PhoshRotationManager*)phosh_shell_get_rotation_manager(phosh_shell_get_default())' \
    "$@" 2>&1 | grep -vE '^\[New LWP|^\[Thread debugging|^Using host libthread|^\[Switching|^#0 |^0x[0-9a-f]+ in '
}
case "${1:-}" in
  state)
    run_gdb -ex 'p $rm->mode' -ex 'p $rm->claimed' -ex 'p $rm->desired_claim' -ex 'p $rm->blanked' -ex 'p $rm->orientation_locked' -ex 'p $rm->suggestion_inhibited' -ex 'p $rm->claim_serial' -ex 'p $rm->suggestion->orientation'
    ;;
  set-mode) run_gdb -ex "call phosh_rotation_manager_set_mode(\$rm, $2)" ;;
  set-inhibit) run_gdb -ex "call phosh_rotation_manager_set_suggestion_inhibited(\$rm, $2)" ;;
  set-lock) run_gdb -ex "call phosh_rotation_manager_set_orientation_locked(\$rm, $2)" ;;
  *) echo "usage: $0 state|set-mode N|set-inhibit 0|1|set-lock 0|1" >&2; exit 2 ;;
esac
EOF
	printf 'export G_MESSAGES_DEBUG=all\n' > "$TMP/.phoshdebug"
}

cleanup() {
	[ "$CLEANED" = 1 ] && return 0
	CLEANED=1
	trap - INT TERM EXIT
	echo
	echo "== 恢复原版 phosh / 清理测试环境 =="
	dc_ssh 'rm -f /usr/libexec/phosh /usr/local/share/elden-phosh-build.txt /home/xuqianhui1001/.phoshdebug /tmp/phosh2018-ctl.sh /tmp/phosh-2018-intent 2>/dev/null; apt-mark unhold phosh >/dev/null 2>&1 || true; if dpkg-divert --list 2>/dev/null | grep -q elden-phosh-override; then dpkg-divert --package elden-phosh-override --divert /usr/libexec/phosh.dpkg-dist --rename --remove /usr/libexec/phosh >/dev/null 2>&1 || true; fi; rm -f /usr/libexec/phosh.dpkg-dist; setpriv --reuid=1001 --regid=1001 --init-groups env HOME=/home/xuqianhui1001 XDG_RUNTIME_DIR=/run/user/1001 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus systemctl --user unset-environment G_MESSAGES_DEBUG >/dev/null 2>&1 || true; systemctl restart greetd >/dev/null 2>&1 || true' >/dev/null 2>&1 || true
	# 等到 stock phosh 起来并核对 sha
	restored=0
	for _ in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15; do
		sleep 2
		sha=$(dc_ssh 'sha256sum /usr/libexec/phosh 2>/dev/null | cut -d" " -f1' 2>/dev/null | tail -1 | tr -d '\r')
		if [ "$sha" = "$STOCK_SHA" ]; then restored=1; break; fi
	done
	if [ "$restored" = 1 ]; then
		say "restore=OK stock_sha=$STOCK_SHA"
	else
		say "restore=CHECK_MANUALLY expected_stock=$STOCK_SHA current=$sha"
	fi
	# 汇总（即使中途退出也尽量落盘）
	if [ -f "$TMP/full-journal.txt" ]; then
		cp -f "$TMP/full-journal.txt" "$LOG"
	elif [ -n "${START_EPOCH:-}" ]; then
		dc_ssh "journalctl -b --since '@$((START_EPOCH-1))' --no-pager -o short-precise | grep -E 'phosh\\[[0-9]+\\]'" 2>/dev/null > "$LOG" || true
	fi
	if [ -n "${ORIG_LOCK:-}" ]; then
		dc_ssh "runuser -u xuqianhui1001 -- dbus-run-session -- gsettings set org.gnome.settings-daemon.peripherals.touchscreen orientation-lock $ORIG_LOCK >/dev/null 2>&1 || true" >/dev/null 2>&1 || true
		say "orientation_lock_restored=$ORIG_LOCK"
	fi
	# 收尾统一屏态终态：restore 之后熄屏并读回 drm_dpms=Off（防亮屏过夜）
	if ! teardown_screen; then
		say "WARN=screen_teardown_not_off（请人工确认屏幕已灭）"
	fi
	if [ -f "$LOG" ]; then
		{
			echo "== phosh !2018 physical rotation/tap summary（$TS）=="
			echo "log=$LOG lines=$(wc -l < "$LOG" | tr -d ' ')"
			echo "-- Orientation changed 计数 --"
			grep -oE 'Orientation changed: [A-Za-z-]+' "$LOG" | sort | uniq -c || true
			echo "-- Rotation suggestion 计数（非 none）--"
			grep -oE 'Rotation suggestion: [A-Za-z-]+' "$LOG" | grep -v 'none' | sort | uniq -c || true
			echo "-- Rotation suggestion accepted --"
			grep -E 'Rotation suggestion [0-9]+ accepted' "$LOG" | tail -20 || true
			echo "accepted_count=$(grep -cE 'Rotation suggestion [0-9]+ accepted' "$LOG" || true)"
			echo "-- claim 计数 --"
			echo "Claiming=$(grep -c 'Claiming accelerometer' "$LOG" || true) Claimed=$(grep -c 'Claimed accelerometer' "$LOG" || true) Released=$(grep -c 'Released accelerometer' "$LOG" || true) stale=$(grep -c 'Ignoring stale claim result' "$LOG" || true) failed_claim=$(grep -c 'Failed to claim accelerometer' "$LOG" || true)"
		} >> "$SUMMARY"
	fi
	rm -f /tmp/elden-phosh-physical-test.active 2>/dev/null || true
	echo "已保存：$LOG"
	echo "摘要：$SUMMARY"
}

write_ctl
MARKER=/tmp/elden-phosh-physical-test.active
: > "$MARKER"
trap cleanup INT TERM EXIT

echo "== 1/5 部署 phosh !2018 P0 件（commit 563876e6，sha ${BIN_SHA:0:12}…）并开启 debug =="
say "start_utc=$TS target_bin=$BIN_SHA stock_sha=$STOCK_SHA"
# 设备现态：必须在线且是 Linux
who=$(dc who 2>&1 | tee -a "$SUMMARY" | tail -20)
echo "$who" | grep -q '在线（Linux）' || { echo "设备不在线/不是 Linux，先看 device-ctl who" >&2; exit 1; }
cur=$(dc_ssh 'sha256sum /usr/libexec/phosh 2>/dev/null | cut -d" " -f1' | tail -1 | tr -d '\r')
if [ "$cur" != "$STOCK_SHA" ] && [ "$cur" != "$BIN_SHA" ]; then
	echo "当前 /usr/libexec/phosh sha=$cur 既非 stock 也非测试件，拒绝继续（先人工核对）" >&2
	exit 1
fi
ORIG_LOCK=$(dc_ssh 'runuser -u xuqianhui1001 -- dbus-run-session -- gsettings get org.gnome.settings-daemon.peripherals.touchscreen orientation-lock 2>/dev/null' 2>/dev/null | tail -1 | tr -d '\r')
[ "$ORIG_LOCK" = true ] || ORIG_LOCK=false
say "original_orientation_lock=$ORIG_LOCK"
dc put "$BIN" /tmp/phosh-2018-intent --mode 755 >/dev/null
dc put "$ROOT/phosh/scripts/phosh-install.sh" /tmp/phosh-install.sh --mode 755 >/dev/null
if [ "$cur" != "$BIN_SHA" ]; then
	dc_ssh 'sh /tmp/phosh-install.sh --install /tmp/phosh-2018-intent' | tee -a "$SUMMARY" | tail -12
fi
dc put "$TMP/.phoshdebug" /home/xuqianhui1001/.phoshdebug --mode 644 --owner 1001:1001 >/dev/null
dc put "$TMP/phosh2018-ctl.sh" /tmp/phosh2018-ctl.sh --mode 755 >/dev/null
# 重启 greetd 使 custom phosh + debug 生效
dc_ssh 'systemctl restart greetd >/dev/null 2>&1; echo restart_issued=1' >/dev/null
echo "等待 greetd/phosh 启动…"
phosh_pid=""
for _ in $(seq 1 40); do
	sleep 2
	phosh_pid=$(dc_ssh 'pid=$(ps -eo pid=,comm= | awk "\$2==\"phosh\"{print \$1; exit}"); [ -n "$pid" ] && echo "$pid"' 2>/dev/null | tail -1 | tr -d '\r')
	[ -n "$phosh_pid" ] && break
done
[ -n "$phosh_pid" ] || { echo "phosh 未起（检查 systemctl status greetd）" >&2; exit 1; }
echo "phosh pid=$phosh_pid"
dc_ssh "tr '\\0' '\\n' < /proc/$phosh_pid/environ | grep -q '^G_MESSAGES_DEBUG=all$' && echo debug_env=OK || echo debug_env=MISSING" | tail -1 | tee -a "$SUMMARY"

echo "== 2/5 设置 mode=SENSOR_SUGGEST(2) / orientation-locked=0 / suggestion-inhibited=0（gdb 注入）=="
dc_ssh 'sh /tmp/phosh2018-ctl.sh set-mode 2; sh /tmp/phosh2018-ctl.sh set-lock 0; sh /tmp/phosh2018-ctl.sh set-inhibit 0; sleep 1; sh /tmp/phosh2018-ctl.sh state' | tee -a "$SUMMARY" | tail -30
# 记录起始时间（逻辑设备时间减 1 s 容错）
START_EPOCH=$(dc_ssh 'date +%s' | tail -1 | tr -d '\r')
START_EPOCH=$((START_EPOCH - 1))

echo "== 3/5 开始监视 journal（实时打印旋转/建议事件）=="
echo
echo "请现在开始操作设备（建议先把屏幕点亮并解锁；按钮在左上角，5 秒后自动消失）："
echo "  ⚠ 当前注入的是 SENSOR_SUGGEST 档：屏幕不会自动旋转，只会显示旋转建议按钮；"
echo "  请停留在桌面或普通 app（不要在概览/快速设置里按按钮），并保持【旋屏锁定开关关闭】。"
echo "  1) 竖直 normal：转到竖直方向，等界面出现旋转提示/按钮 → 点按按钮（如需）→ 保持/回正"
echo "  2) 横屏 left-up：机身横放一侧，看到提示/按钮后点按按钮"
echo "  3) 倒置 bottom-up：机身倒转，看到提示/按钮后点按按钮"
echo "  4) 横屏 right-up：机身横放另一侧，看到提示/按钮后点按按钮"
echo "  每个方向至少做 2 次；保持页面不在锁屏（锁屏会遮住按钮）。"
echo "  若补测按钮 tap：看到按钮时点按，日志应出现 'Rotation suggestion N accepted'。"
echo "  观察终端里出现 'Orientation changed: …' / 'Rotation suggestion: …' / 'Rotation suggestion N accepted'。"
echo "  完成后按 Ctrl-C（或等待 ${DURATION}s 自动结束），脚本会自动恢复原版 phosh。"
echo
seen=0
t0=$(date +%s)
while :; do
	now=$(date +%s)
	if [ "$DURATION" -gt 0 ] && [ $((now - t0)) -ge "$DURATION" ]; then break; fi
	# 轮询 journal（只读；拿锁失败就跳过本轮，避免打断别的设备操作）
	tmpj="$TMP/poll-journal.txt"
	if LOCK_WAIT=5 timeout -k 3 15 "$DCTL" ssh "journalctl -b --since '@$START_EPOCH' --no-pager -o short-precise | grep -E 'phosh\\[[0-9]+\\]'" > "$tmpj" 2>/dev/null; then
		total=$(wc -l < "$tmpj" | tr -d ' ')
		if [ "$total" -gt "$seen" ]; then
			sed -n "$((seen + 1)),${total}p" "$tmpj" > "$TMP/new-lines.txt"
			cat "$TMP/new-lines.txt"
			if grep -q 'change_notify: .*orientation-lock' "$TMP/new-lines.txt"; then
				echo "  ⚠ 检测到旋屏锁定开关变化：若开关被打开，传感器会被释放、不会产生新建议；请保持开关关闭。" | tee -a "$SUMMARY"
			fi
			seen=$total
		fi
	fi
	sleep 1
done

echo
echo "== 4/5 抓取完整 journal 并汇总 =="
dc_ssh "journalctl -b --since '@$START_EPOCH' --no-pager -o short-precise | grep -E 'phosh\\[[0-9]+\\]'" > "$TMP/full-journal.txt" 2>/dev/null || true
cp -f "$TMP/full-journal.txt" "$LOG"
echo "== 5/5 恢复原版 phosh / 清理测试环境 =="
cleanup
trap - INT TERM EXIT
# 追加人工判定提示
{
	echo
	echo "-- 判据提醒（对照 task t-20261224-3ffa1c）--"
	echo "PASS 需：left-up/right-up/bottom-up 各 ≥2 次一致出现 Rotation suggestion（normal/undefined 按设计不产生建议），"
	echo "        且至少一次 'Rotation suggestion N accepted'（按钮 tap），无 'Failed to claim accelerometer'/coredump/phosh 崩溃。"
	echo "注：claim 计数为监视窗口内的日志行；初始 Claim 发生在窗口开始前。"
	echo "若某方向未出现或抖动翻转结果不一致，标未证实/未解，勿写已修复。"
} >> "$SUMMARY"
cat "$SUMMARY"
