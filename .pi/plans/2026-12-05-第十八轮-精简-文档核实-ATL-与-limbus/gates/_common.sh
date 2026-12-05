#!/usr/bin/env bash
# 2026-12-05 第十八轮 门共享库 gates/_common.sh
# 退出码：0 = PASS；1 = FAIL；2 = 用法错
set -uo pipefail
REPO=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../.." && pwd)   # gates/ 在 .pi/plans/<slug>/gates ⇒ 仓根 = 上四级
cd "$REPO" || exit 2
RC=0
fail() { echo "  FAIL: $*"; RC=1; }
ok()   { echo "  ok:   $*"; }
skip() { echo "  SKIP: $*"; }

LANES="a b c d"
DATE=2026-12-05
ARCHIVE_ROOT="$HOME/elden-cache/trim/20261205"

ne_bytes() { # ne_bytes <file> <min>
	[ -s "$1" ] || { echo "missing/empty: $1"; return 1; }
	local n; n=$(wc -c <"$1")
	[ "$n" -ge "$2" ] || { echo "too small: $1 = $n B < $2"; return 1; }
	return 0
}
has_all() { local f=$1 desc=$2; shift 2; local re
	for re in "$@"; do grep -qE "$re" "$f" || { echo "缺 $desc: $re"; return 1; }; done
	return 0
}

# ================= lane a：仓库精简 =================
A_REPORT=reports/trim-20261205.md
A_TSV=versions/trim-20261205.tsv
A_ROLLBACK=scripts/trim-20261205-rollback.sh
a_check_report() { # $1 = report
	local f=$1
	ne_bytes "$f" 2000 || return 1
	has_all "$f" "MANIFEST 口径" 'MANIFEST' || return 1
	has_all "$f" "前后 du 读数" 'du -sh' || return 1
	has_all "$f" "回滚" '回滚' || return 1
	has_all "$f" "门读数" 'check-doc-assets|check-progress-counts|docs-health' || return 1
	has_all "$f" "没做什么" '没做|未做|不动' || return 1
	has_all "$f" "本轮时间戳" '2026-12-0[56]' || return 1
	return 0
}
# MANIFEST 行契约：<relpath>\t<bytes>\t<sha256>\t<mtime>；relpath 必须在归档根下实存且字节吻合
a_check_tsv() { # $1 = tsv
	local f=$1 bad=0 n=0 p b s m ap ab
	[ -s "$f" ] || { echo "missing/empty: $f"; return 1; }
	while IFS=$'\t' read -r p b s m; do
		case "$p" in ''|\#*) continue ;; esac
		n=$((n+1))
		ap="$ARCHIVE_ROOT/$p"
		if [ ! -e "$ap" ]; then echo "  tsv 行指向不存在的归档件: $p"; bad=1; continue; fi
		if [ -d "$ap" ]; then ab=$(du -sb "$ap" 2>/dev/null | cut -f1); else ab=$(stat -c %s "$ap" 2>/dev/null || echo 0); fi
		[ "$ab" = "$b" ] || { echo "  字节不符: $p tsv=$b 实=$ab"; bad=1; }
	done <"$f"
	[ "$n" -ge 3 ] || { echo "tsv 只有 $n 行（<3）"; return 1; }
	[ "$bad" = 0 ] || return 1
	echo "  tsv $n 行，归档件与字节全部吻合"
	return 0
}
lane_a() {
	echo "== lane a =="
	local f=$A_REPORT t=$A_TSV r=$A_ROLLBACK
	if a_check_report "$f"; then ok "A1 报告契约（MANIFEST/du/回滚/门读数/没做什么）"; else fail "A1 $(a_check_report "$f" | tail -1)"; fi
	if a_check_tsv "$t" >/tmp/gate18-a.tsv.log 2>&1; then ok "A2 $(tail -1 /tmp/gate18-a.tsv.log | sed 's/^ *//')"; else fail "A2 $(tail -1 /tmp/gate18-a.tsv.log | sed 's/^ *//')"; fi
	[ -f "$r" ] && bash -n "$r" && ok "A3 回滚脚本 bash -n" || fail "A3 缺回滚脚本或语法错 $r"
	# 移出件不得残留在仓内
	local left=0
	# SESSIONS/archive 允许留仓（父代理复核：移出后 doctor §41 归档索引↔磁盘判红，已回滚）
	for x in runs/laneBootAnalyze runs/laneDeviceV3; do
		[ -e "$x" ] && { fail "A4 仍在仓内: $x"; left=1; }
	done
	[ "$left" = 0 ] && ok "A4 runs 两 lane 已移出仓（SESSIONS/archive 留仓，§41 门要求现场）"
	# 外部归档根实存且体量达标（≥700 MB：492 + 127）
	if [ -d "$ARCHIVE_ROOT" ]; then
		local mb; mb=$(du -sm "$ARCHIVE_ROOT" 2>/dev/null | cut -f1)
		[ "${mb:-0}" -ge 400 ] && ok "A5 归档根实存 ${mb} MB（$ARCHIVE_ROOT）" || fail "A5 归档根只有 ${mb} MB（<400）"
	else
		fail "A5 缺归档根 $ARCHIVE_ROOT"
	fi
	# S1 PITFALLS 死链清零
	local dead
	dead=$(grep -o '(sessions/[^)]*)' PITFALLS/README.md 2>/dev/null | tr -d '()' | sort -u | while read -r p; do
		[ -e "PITFALLS/$p" ] || echo "$p"; done | head -5)
	[ -z "$dead" ] && ok "S1 PITFALLS 索引死链 0" || fail "S1 PITFALLS 死链仍在: $dead"
	# S2 文档门真跑（现算，不看报告自述）
	timeout -k 5 240 bash scripts/check-progress-counts.sh --selftest >/tmp/gate18-a-cpc.log 2>&1 \
		&& ok "S2 check-progress-counts --selftest rc=0" || fail "S2 check-progress-counts --selftest rc≠0"
	timeout -k 5 300 bash scripts/check-doc-assets.sh >/tmp/gate18-a-cda.log 2>&1 \
		&& ok "S2 check-doc-assets rc=0" || fail "S2 check-doc-assets rc≠0（详见 /tmp/gate18-a-cda.log）"
	local dh_fail; dh_fail=$(timeout -k 5 120 "$HOME/.pi/agent/bin/docs-health" --brief 2>/dev/null | head -1 | sed -n 's/.*: \([0-9]\+\) FAIL.*/\1/p')
	[ "${dh_fail:-9}" -le 1 ] && ok "S2 docs-health FAIL=$dh_fail（≤1）" || fail "S2 docs-health FAIL=$dh_fail（>1，不得变差）"
	# X 阴性对照：桩报告 + 伪造 MANIFEST 行都必须判红
	local stub; stub=$(mktemp); printf '# stub\n' >"$stub"
	if a_check_report "$stub" >/dev/null 2>&1; then fail "X 阴性对照：桩报告竟然通过"; else ok "X 阴性对照：桩报告判红"; fi
	rm -f "$stub"
	local ft; ft=$(mktemp); printf 'runs/definitely-not-here\t123\t00\t0\n' >"$ft"
	if a_check_tsv "$ft" >/dev/null 2>&1; then fail "X 阴性对照：伪造 MANIFEST 行竟然通过"; else ok "X 阴性对照：伪造 MANIFEST 行判红"; fi
	rm -f "$ft"
}

# ================= lane b：文档核实（只读） =================
B_REPORT=reports/doc-verify-20261205.md
b_check_report() { # $1 = report
	local f=$1
	ne_bytes "$f" 2500 || return 1
	has_all "$f" "docs-health/AGENTS" 'AGENTS\.md|docs-health' || return 1
	has_all "$f" "会话核实" 'recent-sessions|会话' || return 1
	has_all "$f" "死链" '死链' || return 1
	has_all "$f" "数字对账" 'check-progress-counts|36/38|10/13' || return 1
	has_all "$f" "超长行/重复段" 'PITFALLS/README\.md|INDEX\.md' || return 1
	has_all "$f" "事实抽样" 'T107|T57|C9' || return 1
	has_all "$f" "只读声明" '只读|未改动|零改动' || return 1
	return 0
}
lane_b() {
	echo "== lane b =="
	local f=$B_REPORT
	if b_check_report "$f"; then ok "A1 报告契约（六项 + 只读声明）"; else fail "A1 $(b_check_report "$f" | tail -1)"; fi
	# A2 每条结论必须带 file:line（≥8 处），不许「大致/应该」
	local nl; nl=$(grep -oE '[A-Za-z0-9_.§/-]+\.md:[0-9]+' "$f" 2>/dev/null | wc -l); nl=${nl:-0}
	[ "$nl" -ge 8 ] && ok "A2 file:line 证据 $nl 处（≥8）" || fail "A2 file:line 证据只 $nl 处（<8）"
	if grep -qE '大致|应该是|可能吧' "$f"; then fail "A3 出现「大致/应该是」等不可核措辞"; else ok "A3 无可疑措辞"; fi
	# S1 数字对账自证：门亲自重跑 --selftest
	timeout -k 5 240 bash scripts/check-progress-counts.sh --selftest >/tmp/gate18-b.log 2>&1 \
		&& ok "S1 check-progress-counts --selftest rc=0（与报告对账一致）" || fail "S1 check-progress-counts --selftest rc≠0"
	# S2 docs-health 现查数字必须与报告一致（报告写了 FAIL 数）
	local dh; dh=$(timeout -k 5 120 "$HOME/.pi/agent/bin/docs-health" --brief 2>/dev/null | head -1)
	printf '%s\n' "$dh" | grep -qE '[0-9]+ FAIL' && ok "S2 docs-health 现查：$(printf '%s' "$dh" | head -c 60)" || fail "S2 docs-health 无输出"
	# X 阴性对照
	local stub; stub=$(mktemp); printf '# stub\n' >"$stub"
	if b_check_report "$stub" >/dev/null 2>&1; then fail "X 阴性对照：桩报告竟然通过"; else ok "X 阴性对照：桩报告判红"; fi
	rm -f "$stub"
}

# ================= lane c：ATL 真墙② GLES/SurfaceView =================
C_REPORT=reports/atl-gles-surface-20261205.md
C_SCRIPT=scripts/atl-gles-surface.sh
C_OUT=out/atl-t108-20261205
c_check_report() { # $1 = report
	local f=$1
	ne_bytes "$f" 2000 || return 1
	has_all "$f" "EGL/SurfaceView" 'EGL|SurfaceView' || return 1
	has_all "$f" "归因" '归因' || return 1
	has_all "$f" "改动 diff" 'diff --stat|files changed' || return 1
	has_all "$f" "回滚" '回滚' || return 1
	has_all "$f" "vscreen 隔离" 'vscreen|lob-remake' || return 1
	has_all "$f" "矩阵读数" 'gles3jni' || return 1
	has_all "$f" "本轮时间戳" '2026-12-0[56]' || return 1
	return 0
}
lane_c() {
	echo "== lane c =="
	local f=$C_REPORT s=$C_SCRIPT
	if c_check_report "$f"; then ok "A1 报告契约（EGL/归因/diff/回滚/vscreen/矩阵）"; else fail "A1 $(c_check_report "$f" | tail -1)"; fi
	if [ -f "$s" ]; then
		bash -n "$s" && ok "A2 bash -n $s" || fail "A2 bash -n $s"
		timeout -k 3 30 bash "$s" --help >/dev/null 2>&1 && ok "A2 --help $s" || fail "A2 --help $s（rc≠0）"
	else
		fail "A2 缺 $s"
	fi
	# A3 主目标判据：gles3jni 前进，或给出 ATL 侧 file:line 级定因
	local tsv g_row
	tsv=$(find "$C_OUT" -name '*.tsv' 2>/dev/null | head -1)
	if [ -n "$tsv" ]; then
		g_row=$(grep -m1 'gles3jni' "$tsv")
		[ -n "$g_row" ] && ok "A3 矩阵含 gles3jni 行：$g_row" || fail "A3 矩阵缺 gles3jni 行（$tsv）"
		local n; n=$(($(wc -l <"$tsv") - 1))
		[ "$n" -ge 4 ] && ok "A3 矩阵 $n 枚 APK（≥4）" || fail "A3 矩阵只 $n 枚（<4）"
		grep -qsE 'demo_app.*ran_ok' "$tsv" || fail "A3 demo_app 不再 ran_ok（回归）"
		grep -qsE 'tunnel.*ran_ok' "$tsv" || fail "A3 tunnel 不再 ran_ok（回归）"
	else
		fail "A3 缺矩阵 tsv（$C_OUT/**/*.tsv）"
	fi
	if grep -qE 'gles3jni.*(5-window|ran_ok)' "$f" 2>/dev/null; then
		ok "A4 gles3jni 已前进到 5-window/ran_ok"
	elif grep -qE '(atl|bionic_translation|libEGL|libGLESv2)[A-Za-z0-9_./-]*\.(c|cc|cpp|h|rs)[: ]+[0-9]+' "$f"; then
		ok "A4 给出 ATL 侧 file:line 级定因（未跨过但有结论）"
	else
		fail "A4 既未前进也无 ATL 源码 file:line 定因"
	fi
	# A5 :0 隔离不得削弱
	if grep -q 'env -u WAYLAND_DISPLAY' scripts/atl-run.sh 2>/dev/null; then ok "A5 atl-run.sh 的 :0 隔离断言在位"; else fail "A5 atl-run.sh 缺 env -u WAYLAND_DISPLAY"; fi
	# X 阴性对照
	local stub; stub=$(mktemp); printf '# stub\n' >"$stub"
	if c_check_report "$stub" >/dev/null 2>&1; then fail "X 阴性对照：桩报告竟然通过"; else ok "X 阴性对照：桩报告判红"; fi
	rm -f "$stub"
}

# ================= lane d：limbus 反作弊启动调查（只读） =================
D_REPORT=reports/limbus-t57-next-20261205.md
D_OUT=out/limbus-t57-20261205
d_check_report() { # $1 = report
	local f=$1
	ne_bytes "$f" 2000 || return 1
	has_all "$f" "属性面" '__properties__|getprop' || return 1
	has_all "$f" "maps 面" '/proc/.*maps|maps' || return 1
	has_all "$f" "子进程面" 'kprobe|fork|execve|popen' || return 1
	has_all "$f" "实验设计" '单变量|矩阵|前置门' || return 1
	has_all "$f" "零写盘" '零写盘|未写盘|只读' || return 1
	has_all "$f" "设备锁" 'device-job|设备锁' || return 1
	has_all "$f" "本轮时间戳" '2026-12-0[56]' || return 1
	return 0
}
lane_d() {
	echo "== lane d =="
	local f=$D_REPORT
	if d_check_report "$f"; then ok "A1 报告契约（属性/maps/子进程/设计/零写盘/设备锁）"; else fail "A1 $(d_check_report "$f" | tail -1)"; fi
	# A2 读数必须是真命令读出来的：getprop 键行 ≥3，且带 cell 入口命令
	local keys; keys=$(grep -cE '^\[[A-Za-z0-9_.]+\]: \[' "$f" 2>/dev/null); keys=${keys:-0}
	[ "$keys" -ge 3 ] && ok "A2 报告含 $keys 行真实 getprop 键值（≥3）" || fail "A2 getprop 键值行只 $keys（<3，疑似编造）"
	grep -qE 'adb -s |ssh elden|droidloomctl' "$f" && ok "A2 含设备侧入口命令" || fail "A2 缺设备侧入口命令"
	# A3 证据落盘
	local ne; ne=$(find "$D_OUT" -type f 2>/dev/null | wc -l)
	[ "$ne" -ge 2 ] && ok "A3 证据件 $ne 个（$D_OUT）" || fail "A3 证据件只 $ne 个（<2）"
	# A4 明确「下一步只做一条」
	grep -qE '下一步.*(只做|唯一|一条)' "$f" && ok "A4 已给单条下一步" || fail "A4 未明确「下一步只做一条」"
	# X 阴性对照
	local stub; stub=$(mktemp); printf '# stub\n' >"$stub"
	if d_check_report "$stub" >/dev/null 2>&1; then fail "X 阴性对照：桩报告竟然通过"; else ok "X 阴性对照：桩报告判红"; fi
	rm -f "$stub"
}
