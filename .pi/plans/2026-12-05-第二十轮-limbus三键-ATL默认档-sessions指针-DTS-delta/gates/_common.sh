#!/usr/bin/env bash
# 2026-12-05 第二十轮 门共享库 gates/_common.sh
# 退出码：0 = PASS；1 = FAIL；2 = 用法错
set -uo pipefail
REPO=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../.." && pwd)
cd "$REPO" || exit 2
RC=0
fail() { echo "  FAIL: $*"; RC=1; }
ok()   { echo "  ok:   $*"; }
skip() { echo "  SKIP: $*"; }

LANES="a b c d"
DATE=2026-12-05

ne_bytes() {
	[ -s "$1" ] || { echo "missing/empty: $1"; return 1; }
	local n; n=$(wc -c <"$1")
	[ "$n" -ge "$2" ] || { echo "too small: $1 = $n B < $2"; return 1; }
	return 0
}
has_all() { local f=$1 desc=$2; shift 2; local re
	for re in "$@"; do grep -qE "$re" "$f" || { echo "缺 $desc: $re"; return 1; }; done
	return 0
}

# ================= lane a：limbus 剩余三键 =================
A_REPORT=reports/limbus-keys3-20261205.md
A_OUT=out/limbus-keys3-20261205
a_check_report() {
	local f=$1
	ne_bytes "$f" 2200 || return 1
	has_all "$f" "三键齐" 'ro\.build\.fingerprint' || return 1
	has_all "$f" "flavor" 'ro\.build\.flavor' || return 1
	has_all "$f" "device 键" 'ro\.product\.device' || return 1
	has_all "$f" "前置门" 'resolve-activity' || return 1
	has_all "$f" "hkr 判据" 'Root_Detection' || return 1
	has_all "$f" "存活" '存活' || return 1
	has_all "$f" "回滚+sha" '回滚' || return 1
	has_all "$f" "锁窗" 'device-job|device-lock|设备锁' || return 1
	has_all "$f" "本轮时间戳" '2026-12-0[56]' || return 1
	return 0
}
lane_a() {
	echo "== lane a =="
	local f=$A_REPORT
	if a_check_report "$f"; then ok "A1 报告契约（三键/前置门/hkr/存活/回滚/锁）"; else fail "A1 $(a_check_report "$f" | tail -1)"; fi
	# A2 三键各至少一条 .hkr 读数（按键分段）
	local n; n=$(grep -cE 'Root_Detection *= *[0-9]' "$f" 2>/dev/null); n=${n:-0}
	[ "$n" -ge 3 ] && ok "A2 三键共 $n 处 Root_Detection 读数（≥3）" || fail "A2 Root_Detection 读数只 $n 处（<3）"
	# A3 单变量：报告不得出现「一次改两个键」的自述
	if grep -qE '同时改|一次改 *[2-9]|多键同改' "$f"; then fail "A3 报告自述多键同改（本轮只许单变量）"; else ok "A3 未见多键同改"; fi
	# A4 每条键都要有存活秒数
	local al; al=$(grep -oE '存活[^0-9]{0,8}[0-9]+(\.[0-9]+)? *s' "$f" | wc -l); al=${al:-0}
	[ "$al" -ge 3 ] && ok "A4 存活秒数 $al 处（≥3）" || fail "A4 存活秒数只 $al 处（<3）"
	# A5 证据落盘
	local ne; ne=$(find "$A_OUT" -type f 2>/dev/null | wc -l); ne=${ne:-0}
	[ "$ne" -ge 9 ] && ok "A5 证据件 $ne（≥9，三键 × 三判据量级）" || fail "A5 证据件 $ne（<9）"
	# X 阴性对照
	local stub; stub=$(mktemp); printf '# stub\n' >"$stub"
	if a_check_report "$stub" >/dev/null 2>&1; then fail "X 阴性对照：桩报告竟然通过"; else ok "X 阴性对照：桩报告判红"; fi
	rm -f "$stub"
	local multi; multi=$(mktemp)
	{ printf '## 结论\n同时改 ro.build.fingerprint 与 ro.build.flavor 两个键。\n'; head -c 2400 /dev/zero | tr '\0' 'x'; } >"$multi"
	if grep -qE '同时改|一次改 *[2-9]|多键同改' "$multi"; then ok "X 阴性对照：多键自述会被 A3 拦（样本确实含该措辞）"; else fail "X 阴性对照样本失效"; fi
	rm -f "$multi"
}

# ================= lane b：ATL 默认档（native_window.c 两 hunk） =================
B_REPORT=reports/atl-default-arch-20261205.md
B_OUT=out/atl-t110-20261205
B_PATCHED="$HOME/.local/atl-20261205-patched"
b_check_report() {
	local f=$1
	ne_bytes "$f" 2200 || return 1
	has_all "$f" "默认档" '默认档|ATL_DIRECT_EGL' || return 1
	has_all "$f" "native_window" 'native_window\.c' || return 1
	has_all "$f" "VK 错误面" 'VK_ERROR_INITIALIZATION_FAILED|vkGetPhysicalDeviceSurfaceCapabilitiesKHR' || return 1
	has_all "$f" "矩阵" 'sample_unity' || return 1
	has_all "$f" "不回归" 'demo_app' || return 1
	has_all "$f" "diff" 'diff --stat|files changed|hunk' || return 1
	has_all "$f" "回滚" '回滚' || return 1
	has_all "$f" "默认档结论" '要不要|结论' || return 1
	has_all "$f" "本轮时间戳" '2026-12-0[56]' || return 1
	return 0
}
lane_b() {
	echo "== lane b =="
	local f=$B_REPORT
	if b_check_report "$f"; then ok "B1 报告契约（默认档/native_window/矩阵/不回归/diff/回滚/结论）"; else fail "B1 $(b_check_report "$f" | tail -1)"; fi
	# B2 新前缀存在且原树未动
	if [ -d "$B_PATCHED/src/src/libandroid" ]; then ok "B2 新前缀在位 $B_PATCHED"; else fail "B2 缺新前缀 $B_PATCHED"; fi
	if grep -qE 'VK_ERROR_INITIALIZATION_FAILED' "$B_PATCHED/src/src/libandroid/native_window.c" 2>/dev/null; then
		ok "B2 补丁确实落进了 native_window.c"
	else
		fail "B2 native_window.c 里没有 VK_ERROR_INITIALIZATION_FAILED（补丁未落？）"
	fi
	# B3 矩阵 5 行，sample_unity 不得 SIGSEGV
	local tsv; tsv=$(find "$B_OUT" -name '*.tsv' 2>/dev/null | head -1)
	if [ -n "$tsv" ]; then
		local n; n=$(($(wc -l <"$tsv") - 1))
		[ "$n" -ge 5 ] && ok "B3 矩阵 $n 枚（≥5）" || fail "B3 矩阵 $n 枚（<5）"
		local u; u=$(grep -m1 'sample_unity' "$tsv")
		[ -n "$u" ] && ok "B3 sample_unity 行：$u" || fail "B3 缺 sample_unity 行"
		printf '%s' "$u" | grep -qiE 'sigsegv|signal=11' && fail "B3 默认档 sample_unity 仍 SIGSEGV" || ok "B3 默认档 sample_unity 不再 SIGSEGV"
		local ap
		for ap in demo_app gles3jni sample_sdl2_app ndk_sample_endless_tunnel; do
			grep -qsE "^$ap.*ran_ok" "$tsv" || fail "B3 回归：$ap 不再 ran_ok"
		done
	else
		fail "B3 缺矩阵 tsv（$B_OUT/**/*.tsv）"
	fi
	# B4 没有削弱 :0 隔离
	grep -q 'env -u WAYLAND_DISPLAY' scripts/atl-run.sh 2>/dev/null && ok "B4 :0 隔离断言在位" || fail "B4 缺 :0 隔离断言"
	local stub; stub=$(mktemp); printf '# stub\n' >"$stub"
	if b_check_report "$stub" >/dev/null 2>&1; then fail "X 阴性对照：桩报告竟然通过"; else ok "X 阴性对照：桩报告判红"; fi
	rm -f "$stub"
}

# ================= lane c：sessions 指针迁移 =================
C_REPORT=reports/trim3-pointer-20261205.md
C_TSV=versions/trim3-20261205.tsv
C_ROLLBACK=scripts/trim3-20261205-rollback.sh
C_ARCHIVE="$HOME/elden-cache/trim3/20261205"
C_PITFALLS_ROWS=469
c_check_report() {
	local f=$1
	ne_bytes "$f" 1800 || return 1
	has_all "$f" "指针迁移" '指针' || return 1
	has_all "$f" "孤儿门" 'reports-orphan-check' || return 1
	has_all "$f" "迁移前后" '前后|before|after' || return 1
	has_all "$f" "回滚" '回滚' || return 1
	has_all "$f" "门读数" 'check-doctor|check-doc-assets' || return 1
	has_all "$f" "本轮时间戳" '2026-12-0[56]' || return 1
	return 0
}
lane_c() {
	echo "== lane c =="
	local f=$C_REPORT
	if c_check_report "$f"; then ok "C1 报告契约（指针/孤儿门/前后/回滚/门）"; else fail "C1 $(c_check_report "$f" | tail -1)"; fi
	# C2 现算：孤儿必须 0
	# 判据刻度 = all（与 check-doctor §13 同口径）：只取「[all   ]」那一行，别取 readme/top 刻度
	local orph; orph=$(timeout -k 5 180 python3 scripts/reports-orphan-check.py --check 2>&1 \
		| sed -n 's/.*\[all *\].*ORPHAN=\([0-9]\+\).*/\1/p' | head -1); orph=${orph:-999}
	[ "$orph" = 0 ] && ok "C2 reports 孤儿 = 0" || fail "C2 reports 孤儿 = $orph（须 0）"
	# C3 台账行数不减
	local rows; rows=$(grep -c '^| [0-9]' PITFALLS/README.md); rows=${rows:-0}
	[ "$rows" -ge "$C_PITFALLS_ROWS" ] && ok "C3 PITFALLS 台账行 $rows（≥$C_PITFALLS_ROWS）" || fail "C3 台账行掉到 $rows"
	# C4 门真跑
	timeout -k 5 300 bash scripts/check-doc-assets.sh >/tmp/gate20-c-cda.log 2>&1 && ok "C4 check-doc-assets rc=0" || fail "C4 check-doc-assets rc≠0"
	timeout -k 10 900 bash scripts/check-doctor.sh >/tmp/gate20-c-doc.log 2>&1 && ok "C4 check-doctor rc=0" || fail "C4 check-doctor rc≠0"
	# C5 账/回滚
	if [ -s "$C_TSV" ]; then
		local n; n=$(grep -vc '^#' "$C_TSV"); ok "C5 账 $n 行"; else fail "C5 缺账 $C_TSV"; fi
	[ -f "$C_ROLLBACK" ] && bash -n "$C_ROLLBACK" && ok "C5 回滚脚本 bash -n" || fail "C5 缺回滚脚本或语法错"
	# C6 指针不得指向不存在件（抽查报告里写的归档路径实存）
	local bad=0 p
	for p in $(grep -oE '~/elden-cache/trim3/20261205/[^ `）)]+' "$f" 2>/dev/null | head -5); do
		[ -e "$(eval echo "$p")" ] || { fail "C6 指针指向不存在的归档件: $p"; bad=1; }
	done
	[ "$bad" = 0 ] && ok "C6 抽到的归档指针全部实存"
	local stub; stub=$(mktemp); printf '# stub\n' >"$stub"
	if c_check_report "$stub" >/dev/null 2>&1; then fail "X 阴性对照：桩报告竟然通过"; else ok "X 阴性对照：桩报告判红"; fi
	rm -f "$stub"
}

# ================= lane d：DTS v10 delta 备料（不发） =================
D_DIR=patches/upstream/elden-dts-v10-delta-20261205
D_REPORT=reports/dts-delta-prep-20261205.md
d_check_report() {
	local f=$1
	ne_bytes "$f" 1800 || return 1
	has_all "$f" "applied 基线" '65f5541efa94|ca0eb21c2777' || return 1
	has_all "$f" "checkpatch" 'checkpatch' || return 1
	has_all "$f" "msg-style" 'msg-style|VERDICT' || return 1
	has_all "$f" "dtb 门" 'dtbs_check|dt_binding_check' || return 1
	has_all "$f" "dry-run" 'dry-run|dry_run' || return 1
	has_all "$f" "diff" 'diff --stat|files changed' || return 1
	has_all "$f" "回滚" '回滚|撤目录' || return 1
	has_all "$f" "不发声明" '未发|不发|未投' || return 1
	has_all "$f" "本轮时间戳" '2026-12-0[56]' || return 1
	return 0
}
lane_d() {
	echo "== lane d =="
	local f=$D_REPORT d=$D_DIR
	if d_check_report "$f"; then ok "D1 报告契约（基线/四门/dry-run/diff/回滚/不发）"; else fail "D1 $(d_check_report "$f" | tail -1)"; fi
	[ -d "$d" ] && ok "D2 系列目录在位 $d" || fail "D2 缺系列目录 $d"
	local np; np=$(compgen -G "$d/*.patch" | wc -l); np=${np:-0}
	[ "$np" -ge 1 ] && ok "D2 补丁 $np 枚（≥1）" || fail "D2 补丁 0 枚"
	compgen -G "$d/*cover*" >/dev/null && ok "D2 cover 在位" || fail "D2 缺 cover-letter"
	compgen -G "$d/*SENT*" >/dev/null && fail "D2 出现 SENT 件（本轮不许发）" || ok "D2 无 SENT 件（未发）"
	# D3 checkpatch 真跑（逐枚，0 ERROR）
	local p e=0 out
	for p in "$d"/*.patch; do
		case "$p" in *cover*) continue ;; esac
		out=$(timeout -k 5 120 perl linux/scripts/checkpatch.pl --strict --no-tree --no-signoff - <"$p" 2>&1)
		printf '%s\n' "$out" | grep -qE '^total: [0-9]+ errors, [0-9]+ warnings' || { fail "D3 $(basename "$p") checkpatch 无 total 行"; e=1; continue; }
		printf '%s\n' "$out" | grep -qE '^total: [1-9][0-9]* errors' && { fail "D3 $(basename "$p") 有 ERROR"; e=1; }
	done
	[ "$e" = 0 ] && ok "D3 checkpatch 0 ERROR（$np 枚）"
	local stub; stub=$(mktemp); printf '# stub\n' >"$stub"
	if d_check_report "$stub" >/dev/null 2>&1; then fail "X 阴性对照：桩报告竟然通过"; else ok "X 阴性对照：桩报告判红"; fi
	rm -f "$stub"
}
