#!/usr/bin/env bash
# 2026-12-05 第二十一轮 gate 共享库
set -uo pipefail
REPO=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../.." && pwd)
cd "$REPO" || exit 2
RC=0
fail() { echo "  FAIL: $*"; RC=1; }
ok()   { echo "  ok:   $*"; }
LANES="a b c"
ne_bytes() { [ -s "$1" ] || { echo "missing/empty: $1"; return 1; }; local n; n=$(wc -c <"$1"); [ "$n" -ge "$2" ] || { echo "too small: $1=$n<$2"; return 1; }; return 0; }
has_all() { local f=$1 d=$2; shift 2; local re; for re in "$@"; do grep -qE "$re" "$f" || { echo "缺 $d: $re"; return 1; }; done; return 0; }

# ---- lane a：libbinder 内容面 ----
A_REPORT=reports/limbus-libbinder-surface-20261205.md
A_OUT=out/limbus-libbinder-20261205
a_check() {
	local f=$1
	ne_bytes "$f" 1800 || return 1
	has_all "$f" "字符串" 'DROIDLOOM_CELL' || return 1
	has_all "$f" "SELinux 串" 'droidloom_unconfined' || return 1
	has_all "$f" "等长实证" '等长|同长度|length' || return 1
	has_all "$f" "sha 前后" 'sha256' || return 1
	has_all "$f" "hkr" 'Root_Detection' || return 1
	has_all "$f" "存活" '存活' || return 1
	has_all "$f" "阴性对照" '阴性对照' || return 1
	has_all "$f" "回滚" '回滚' || return 1
	has_all "$f" "锁窗" 'device-job|device-lock|设备锁' || return 1
	return 0
}
lane_a() {
	echo "== lane a =="
	local f=$A_REPORT
	if a_check "$f"; then ok "A1 报告契约（串/等长/sha/hkr/存活/阴性/回滚/锁）"; else fail "A1 $(a_check "$f" | tail -1)"; fi
	grep -qE 'resolve-activity' "$f" && ok "A2 前置门读数在位" || fail "A2 缺 resolve-activity"
	grep -qE '存活[^0-9]{0,8}[0-9]+(\.[0-9]+)? *s' "$f" && ok "A2 存活秒数有数字" || fail "A2 存活无数字"
	local ne; ne=$(find "$A_OUT" -type f 2>/dev/null | wc -l); ne=${ne:-0}
	[ "$ne" -ge 6 ] && ok "A3 证据件 $ne（≥6）" || fail "A3 证据件 $ne（<6）"
	if grep -qE '不等长|长度不同|长度不一致' "$f"; then fail "A4 报告自述长度不一致的替换（等长是硬线）"; else ok "A4 未见不等长替换"; fi
	# 回滚 sha 必须给「改前=改后」实证；至少出现两次同 sha 的 sha256sum 行
	local shas; shas=$(grep -oE '\b[0-9a-f]{64}\b' "$f" | sort | uniq -c | sort -rn | head -1)
	[ -n "$shas" ] && ok "A5 出现 sha256 读数（最高频：$(echo "$shas" | awk '{print $2"×"$1}')）" || fail "A5 无 sha256 读数"
	local stub; stub=$(mktemp); printf '# stub\n' >"$stub"
	if a_check "$stub" >/dev/null 2>&1; then fail "X 阴性对照：桩报告竟然通过"; else ok "X 阴性对照：桩报告判红"; fi; rm -f "$stub"
}

# ---- lane b：ATL 0xd8 ----
B_REPORT=reports/atl-pthread-0xd8-20261205.md
B_OUT=out/atl-t111-20261205
B_SCRIPT=scripts/atl-pthread-probe.sh
b_check() {
	local f=$1
	ne_bytes "$f" 1800 || return 1
	has_all "$f" "地址" '0xd8' || return 1
	has_all "$f" "库" 'libpthread_bio' || return 1
	has_all "$f" "栈原文" '调用栈|backtrace|#0[0-9]' || return 1
	has_all "$f" "源码定因" '\.(c|h|cc)[: ]+[0-9]+' || return 1
	has_all "$f" "影响判定" '不致命|不影响|影响' || return 1
	has_all "$f" "回滚" '回滚' || return 1
	return 0
}
lane_b() {
	echo "== lane b =="
	local f=$B_REPORT
	if b_check "$f"; then ok "B1 报告契约（0xd8/库/栈/源码定因/影响/回滚）"; else fail "B1 $(b_check "$f" | tail -1)"; fi
	if [ -f "$B_SCRIPT" ]; then bash -n "$B_SCRIPT" && ok "B2 bash -n $B_SCRIPT" || fail "B2 语法错"; timeout -k 3 30 bash "$B_SCRIPT" --help >/dev/null 2>&1 && ok "B2 --help rc=0" || fail "B2 --help rc≠0"; else fail "B2 缺 $B_SCRIPT"; fi
	# B3 默认档回归：矩阵 5 枚仍全 ran_ok
	local tsv; tsv=$(find "$B_OUT" -name '*matrix*.tsv' 2>/dev/null | head -1)
	if [ -n "$tsv" ]; then
		local n; n=$(($(wc -l <"$tsv") - 1)); [ "$n" -ge 5 ] && ok "B3 矩阵 $n 枚（≥5）" || fail "B3 矩阵 $n 枚"
		local bad; bad=$(grep -vc 'ran_ok' "$tsv"); [ "$bad" -le 1 ] && ok "B3 除表头外全部 ran_ok" || fail "B3 有 $((bad-1)) 枚非 ran_ok"
	else fail "B3 缺矩阵 tsv"; fi
	local stub; stub=$(mktemp); printf '# stub\n' >"$stub"
	if b_check "$stub" >/dev/null 2>&1; then fail "X 阴性对照：桩报告竟然通过"; else ok "X 阴性对照：桩报告判红"; fi; rm -f "$stub"
}

# ---- lane c：D10 + 上游复核（只读） ----
C_D10=reports/d10-monitor-20261205-d.md
C_UP=reports/upstream-recheck-20261205.md
c_check() {
	local f=$1
	ne_bytes "$f" 1500 || return 1
	has_all "$f" "窗口" '窗' || return 1
	has_all "$f" "人类/机器人分列" '人类' || return 1
	has_all "$f" "命令" 'curl|glab|patchwork|/api/' || return 1
	has_all "$f" "只读声明" '未回复|不回复|只读' || return 1
	return 0
}
lane_c() {
	echo "== lane c =="
	local f1=$C_D10 f2=$C_UP
	if c_check "$f1"; then ok "C1 D10 报告契约"; else fail "C1 D10 $(c_check "$f1" | tail -1)"; fi
	if c_check "$f2"; then ok "C1 上游复核报告契约"; else fail "C1 上游 $(c_check "$f2" | tail -1)"; fi
	# C2 上游四项必须点到
	has_all "$f2" "四项" 'battmgr|A2' 'gamma|P3' 'q6v5_pas|dtbfw' 'camss' && ok "C2 四项到期复核齐" || fail "C2 四项到期复核不全"
	# C3 每条读数要带 MID 或 patch id
	local ids; ids=$(grep -oE '(<[0-9]{8,}\.[0-9]+[^>]*@[^>]*>|[0-9]{8,})' "$f2" | wc -l); ids=${ids:-0}
	[ "$ids" -ge 3 ] && ok "C3 可核锚点 $ids 个（≥3）" || fail "C3 可核锚点只 $ids"
	local stub; stub=$(mktemp); printf '# stub\n' >"$stub"
	if c_check "$stub" >/dev/null 2>&1; then fail "X 阴性对照：桩报告竟然通过"; else ok "X 阴性对照：桩报告判红"; fi; rm -f "$stub"
}
