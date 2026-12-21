#!/usr/bin/env bash
# 只读巡检队列 gate：--lane q（runner）| --lane t（timer 出口与接线）；无参 = 两条都跑
set -uo pipefail
REPO=/home/xuqianhui/y700-elden
cd "$REPO" || exit 2
SELF=$(basename "$0")
fail() { echo "  FAIL: $*"; RC=1; }
ok() { echo "  ok:   $*"; }
skip() { echo "  SKIP: $*"; }
RC=0
DO_Q=0; DO_T=0
case "${1:---all}" in
--lane) case "${2:-}" in q) DO_Q=1 ;; t) DO_T=1 ;; *) echo "usage: $SELF --lane q|t"; exit 2 ;; esac ;;
--all|"") DO_Q=1; DO_T=1 ;;
*) echo "usage: $SELF [--lane q|t]"; exit 2 ;;
esac
HQ=scripts/host-queue.sh
TMP=$(mktemp -d "${TMPDIR:-/tmp}/host-queue-gate.XXXXXX") || exit 2
trap 'rm -rf "${TMP:-}"' EXIT

lane_q() {
	echo "== lane Q：host-queue runner =="
	bash -n "$HQ" && ok "A1 bash -n $HQ" || fail "A1 bash -n $HQ"
	command -v jq >/dev/null && ok "A1 依赖 jq 在位" || fail "A1 缺 jq"
	for f in --selftest --dry-run --json --list --force --only --install-timer --timer-status; do
		grep -q -- "$f" "$HQ" && ok "A1 支持 $f" || fail "A1 缺 $f"
	done
	local n
	n=$(grep -cE '\b(ssh|fastboot)\b|192\.168\.7\.1' "$HQ" || true)
	[ "$n" = 0 ] && ok "A2 不碰设备（0 处）" || fail "A2 出现 $n 处设备通道"
	n=$(grep -cE '\b(curl|wget|sendmail|git push)\b' "$HQ" || true)
	[ "$n" = 0 ] && ok "A2 不外发（0 处）" || fail "A2 出现 $n 处外发调用"
	n=$(grep -c 'timeout -k' "$HQ" || true)
	[ "$n" -ge 2 ] && ok "A3 timeout -k 包裹 $n 处" || fail "A3 timeout -k 仅 $n 处（外部命令须套截止盒，全局规则 14）"
	grep -q 'nice -n 19' "$HQ" && grep -q 'ionice -c3' "$HQ" && ok "A3 低优先级（nice/ionice）" || fail "A3 缺低优先级"
	grep -q 'flock -n 8' "$HQ" && ok "A4 单实例锁" || fail "A4 缺单实例锁"

	local out rc cnt
	out=$(timeout -k 5 300 bash "$HQ" --selftest 2>&1); rc=$?
	cnt=$(printf '%s' "$out" | sed -n 's/== host-queue selftest \([0-9]*\/[0-9]*\) PASS ==/\1/p')
	[ "$rc" = 0 ] && ok "S1 自检 $cnt" || fail "S1 自检 rc=$rc：$(printf '%s' "$out" | grep '  FAIL' | head -3 | tr '\n' ' ')"

	# S2 真仓真跑过的证据（离线判读）
	if [ -f out/host-queue/latest.md ]; then
		ok "S2 有 digest（$(head -3 out/host-queue/latest.md | tail -1)）"
	else
		skip "S2 无 out/host-queue/latest.md（队列尚未真跑）"
	fi

	# X 非预期 rc ⇒ 1
	printf '%s' '{"jobs":[{"id":"x","argv":["sh","-c","exit 7"],"box":10,"ok_rc":[0]}]}' >"$TMP/q.json"
	rc=0
	HOST_QUEUE_SPEC=$TMP/q.json HOST_QUEUE_OUT=$TMP/out bash "$HQ" >/dev/null 2>&1 || rc=$?
	[ "$rc" = 1 ] && ok "X 非预期 rc ⇒ rc=1（门会红）" || fail "X 非预期 rc=$rc"
	grep -q '需要修' "$TMP/out/latest.md" && ok "X digest 有「需要修」段" || fail "X digest 缺「需要修」段"
}

lane_t() {
	echo "== lane T：timer 出口与接线 =="
	grep -q 'OnCalendar=\*-\*-\* \*:0/15:00' "$HQ" && ok "A1 timer 每 15 min" || fail "A1 timer 周期缺失"
	grep -q 'daemon-reload' "$HQ" && grep -q 'enable --now' "$HQ" && ok "A1 安装含 daemon-reload + enable" || fail "A1 安装逻辑不完整"
	local u=$HOME/.config/systemd/user/elden-host-queue.timer
	[ -f "$u" ] && ok "A1 timer unit 在位（$u）" || skip "A1 timer unit 未安装（--install-timer 后再跑）"
	if [ -f "$u" ]; then
		if timeout -k 5 60 systemctl --user list-timers elden-host-queue.timer --no-pager 2>/dev/null | grep -q elden-host-queue; then
			ok "S1 systemctl 认得该 timer"
		else
			fail "S1 systemctl 未列出该 timer（未 enable？）"
		fi
		local st
		st=$(timeout -k 5 60 systemctl --user show -p Result --value elden-host-queue.service 2>/dev/null)
		case "$st" in
		success) ok "S2 最近一次 service Result=success" ;;
		"") skip "S2 无 service 运行记录" ;;
		*) fail "S2 最近一次 service Result=$st" ;;
		esac
	fi
	grep -q 'scripts/host-queue.sh' .pi/AGENT-OPS.md && ok "A2 AGENT-OPS 指向 host-queue.sh" || fail "A2 AGENT-OPS 缺指针"
	if timeout -k 5 120 python3 scripts/gen-scripts-index.py --check-struct >/dev/null 2>&1; then
		ok "A3 scripts/README.md 结构最新"
	else
		fail "A3 scripts/README.md 过期 → python3 scripts/gen-scripts-index.py"
	fi
	local refs
	refs=$(grep -rl 'host-queue' --include='*.md' --include='*.sh' --include='*.json' . 2>/dev/null | grep -v '^./out/' | grep -v 'scripts/host-queue' | wc -l)
	[ "$refs" -ge 3 ] && ok "A4 被 $refs 个文件引用" || fail "A4 引用者仅 $refs 个"
	[ -f .pi/plans/2026-12-04-只读巡检队列/REPORT.md ] && ok "A5 有 REPORT.md" || fail "A5 缺 REPORT.md"
	local out rc nf
	out=$(timeout -k 5 900 bash scripts/check-doctor.sh 2>&1); rc=$?
	nf=$(printf '%s' "$out" | grep -c '  \[FAIL\]' || true)
	[ "$rc" = 0 ] && [ "$nf" = 0 ] && ok "S3 全量 check-doctor FAIL=0" || fail "S3 check-doctor rc=$rc FAIL=$nf：$(printf '%s' "$out" | grep '  \[FAIL\]' | head -2 | tr '\n' ' ')"
}

[ "$DO_Q" = 1 ] && lane_q
[ "$DO_T" = 1 ] && lane_t
echo "== gate rc=$RC =="
exit "$RC"
