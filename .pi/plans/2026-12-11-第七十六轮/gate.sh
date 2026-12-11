#!/usr/bin/env bash
# gate.sh — 第七十六轮（2026-12-11）逐 lane 门禁
# 用法：gate.sh --lane a|b|c|l0 | --all | --list
# 退出码：0 = 全绿；1 = 有 FAIL；2 = 用法错
set -uo pipefail
REPO=$(cd "$(dirname "$0")/../../.." && pwd)
cd "$REPO" || exit 2
FAIL=0; PASS=0; SKIP=0
ok()   { printf '  PASS  %s\n' "$*"; PASS=$((PASS+1)); }
bad()  { printf '  FAIL  %s\n' "$*"; FAIL=$((FAIL+1)); }
skip() { printf '  SKIP  %s\n' "$*"; SKIP=$((SKIP+1)); }
need_file() { [ -s "$1" ] && ok "产物在且有内容：$1" || bad "缺产物/空文件：$1"; }
need_grep() { [ -f "$1" ] || { bad "缺文件 $1（判据：$3）"; return; }
	grep -Eq "$2" "$1" && ok "$3" || bad "$3（$1 未命中 /$2/）"; }
need_nogrep() { [ -f "$1" ] || { bad "缺文件 $1（判据：$3）"; return; }
	if grep -Eq "$2" "$1"; then bad "$3（$1 命中 /$2/）"; else ok "$3"; fi; }
finish() { printf -- '----\nPASS=%d FAIL=%d SKIP=%d\n' "$PASS" "$FAIL" "$SKIP"
	[ "$FAIL" -eq 0 ] || exit 1; exit 0; }

CAL=reports/mail-calendar-r76-20261211.md
T120=reports/t120-deploy-r76-20261211.md
CAM=reports/camera-frame-r76-20261211.md
CAMS=scripts/camera-frame-gate.sh

lane_a() {
	echo "== lane a: 通信时序件 =="
	need_file "$CAL"
	need_grep "$CAL" '2026-12-12' "有 12-12 行"
	need_grep "$CAL" 'rc=|rc ' "有逐日 rc 读数"
	need_grep "$CAL" 'ping-06' "点名 ping-06"
	need_grep "$CAL" '0011|0012' "覆盖 deferred 0011/0012 的排期"
	# 今日不得实发：报告与 out/mail-r76 不得有 --send 痕迹
	need_nogrep "$CAL" -- '--send' "报告未声称实发"
	if [ -d out/mail-r76 ]; then
		if grep -rq -- '--send' out/mail-r76 2>/dev/null; then bad "out/mail-r76 出现 --send 痕迹"; else ok "out/mail-r76 无 --send"; fi
	else skip "out/mail-r76 未建（只跑门时可不建）"; fi
	# CALENDAR 历史行未被改：与 HEAD 比对只能追加（行数 >= HEAD 且前 N 行相同）
	if git cat-file -e HEAD:out/mail-20261209/CALENDAR.tsv 2>/dev/null; then
		if git diff --quiet HEAD -- out/mail-20261209/CALENDAR.tsv; then ok "CALENDAR 未改（或只留注释时未落盘）"
		elif git diff -U0 HEAD -- out/mail-20261209/CALENDAR.tsv | grep -q '^-[^-]'; then bad "CALENDAR 有删除/改写行（只允许追加）"
		else ok "CALENDAR 仅追加"; fi
	else skip "CALENDAR 不在 git 历史"; fi
}

lane_b() {
	echo "== lane b: T120 上机 =="
	need_file "$T120"
	need_grep "$T120" '部署前' "有部署前读数"
	need_grep "$T120" 'dpkg-query|0\.59\.0-1\+b1\+elden' "有包版本读数"
	need_grep "$T120" 'sha256sum|sha256' "有 /usr/libexec/phosh sha 读数"
	need_grep "$T120" '回滚' "写清回滚路径"
	need_grep "$T120" '^\s*(结论|VERDICT)[：:]' "有明确结论行"
	# 会话存活证据
	need_grep "$T120" 'greetd|phosh.*active|ps -eo comm' "有会话存活机检"
	grep -q 'H38' TASKS/HUMAN.md && ok "HUMAN 有 H38 手指验收" || bad "HUMAN 缺 H38"
}

lane_c() {
	echo "== lane c: 相机取帧门 =="
	[ -x "$CAMS" ] && ok "门脚本在且可执行：$CAMS" || bad "缺可执行 $CAMS"
	if [ -x "$CAMS" ]; then
		bash "$CAMS" --selftest >/tmp/r76-cam-selftest.log 2>&1
		rc=$?
		[ "$rc" -eq 0 ] && ok "--selftest rc=0（$(grep -Eo 'PASS=[0-9]+ *FAIL=[0-9]+' /tmp/r76-cam-selftest.log | tail -1)）" \
			|| bad "--selftest rc=$rc（见 /tmp/r76-cam-selftest.log）"
	fi
	need_file "$CAM"
	need_grep "$CAM" '[0-9a-f]{64}' "报告含真帧 sha256"
	need_grep "$CAM" '字节|bytes|[0-9]{5,} B' "报告含帧字节数"
	need_grep "$CAM" '阴性|NEG|坏样本' "报告含阴性对照行"
	need_grep "$CAM" '^\s*(结论|VERDICT)[：:]' "有明确结论行"
}

lane_l0() {
	echo "== lane l0: 收口 =="
	out=$(timeout -k 30 900 scripts/check-doctor.sh 2>&1 | grep -E '^== 汇总' | tail -1)
	if printf '%s' "$out" | grep -q 'FAIL=0'; then ok "check-doctor：$out"; else bad "check-doctor 非 FAIL=0：$out"; fi
	o=$(timeout -k 5 120 python3 scripts/reports-orphan-check.py --check 2>&1 | tail -1)
	printf '%s' "$o" | grep -q 'CHECK OK' && ok "报告无孤儿" || bad "孤儿报告：$o"
	need_grep TASKS/UPSTREAM.md 'PR #99|pull/99' "UPSTREAM N4 指向 PR #99"
	grep -q '"id": "B22".*"state": "done"\|"state": "done".*"id": "B22"' .pi/pending/ledger.jsonl 2>/dev/null \
		&& ok "台账 B22 done" || bad "台账 B22 未标 done"
}

case "${1:---all}" in
	--list) echo "a b c l0"; exit 0 ;;
	--lane) case "${2:-}" in
		a) lane_a ;; b) lane_b ;; c) lane_c ;; l0) lane_l0 ;;
		*) echo "未知 lane：${2:-}（a|b|c|l0）" >&2; exit 2 ;; esac ;;
	--all) lane_a; lane_b; lane_c; lane_l0 ;;
	*) echo "用法：$0 --lane a|b|c|l0 | --all | --list" >&2; exit 2 ;;
esac
finish
