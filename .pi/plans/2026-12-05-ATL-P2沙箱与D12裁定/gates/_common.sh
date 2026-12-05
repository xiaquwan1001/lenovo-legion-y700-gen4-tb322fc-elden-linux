#!/usr/bin/env bash
# 2026-12-05 第十六轮 门共享库 gates/_common.sh
# 退出码：0 = PASS；1 = FAIL；2 = 用法错
# 判据三态：A 静态不变量 / S 分层自测（真跑）/ X 反作弊（门必须会红）
set -uo pipefail
REPO=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../.." && pwd)   # gates/ 在 .pi/plans/<slug>/gates ⇒ 仓根 = 上四级
cd "$REPO" || exit 2
RC=0
fail() { echo "  FAIL: $*"; RC=1; }
ok()   { echo "  ok:   $*"; }
skip() { echo "  SKIP: $*"; }

LANES="a b c d e"
TOK="$HOME/.config/pi-auto/tokens.env"
DATE=2026-12-05

# ---- 通用小工具 ----
ne_bytes() { # ne_bytes <file> <min>
	[ -s "$1" ] || { echo "missing/empty: $1"; return 1; }
	local n; n=$(wc -c <"$1")
	[ "$n" -ge "$2" ] || { echo "too small: $1 = $n B < $2"; return 1; }
	return 0
}
has_all() { # has_all <file> <desc> <regex>...
	local f=$1 desc=$2; shift 2
	local re
	for re in "$@"; do
		grep -qE "$re" "$f" || { echo "缺 $desc: $re"; return 1; }
	done
	return 0
}

# ================= lane a：D10 常设通信（只读） =================
a_check_report() { # $1 = report path；X 阴性对照复用
	local f=$1
	ne_bytes "$f" 1800 || return 1
	has_all "$f" "凭据来源" 'tokens\.env' || return 1
	has_all "$f" "GitLab/GitHub API 证据" 'salsa\.debian\.org|api\.github\.com|gitlab\.(gnome|com)' || return 1
	has_all "$f" "邮箱面" 'INBOX|imap|IMAP|mailctl' || return 1
	has_all "$f" "窗口起止" '窗[ 起止]|窗口' || return 1
	has_all "$f" "人类回帖计数" '人类|human' || return 1
	has_all "$f" "本轮时间戳" '2026-12-0[45]' || return 1
	has_all "$f" "零外发声明" '零外发|未外发|不外发' || return 1
	return 0
}
lane_a() {
	echo "== lane a =="
	local f=reports/d10-monitor-20261205-b.md
	# A1 静态不变量：报告契约
	if a_check_report "$f"; then ok "A1 报告契约（字节/凭据/API/邮箱/窗口/人类/时间/零外发）"; else fail "A1 $(a_check_report "$f" | tail -1)"; fi
	# A2 凭据文件在位（本 lane 不许以 keyring 锁为 SKIP 理由）
	[ -s "$TOK" ] && ok "A2 tokens.env 在位（$(wc -c <"$TOK") B）" || fail "A2 tokens.env 缺失/空：$TOK"
	# S1 真跑：窗口内至少一条真实 API 取证行落盘（报告内带命令与输出）
	grep -qE 'curl[^\n]*https?://' "$f" && ok "S1 报告含可复现 curl 命令" || fail "S1 报告缺可复现 curl 命令"
	# X 阴性对照：桩报告必须红
	local stub; stub=$(mktemp)
	printf '# stub\n人类 0 条\n' >"$stub"
	if a_check_report "$stub" >/dev/null 2>&1; then fail "X 阴性对照：桩报告竟然通过"; else ok "X 阴性对照：桩报告判红"; fi
	rm -f "$stub"
}

# ================= lane b：机器人评审常设全扫 =================
b_check_report() {
	local f=$1
	ne_bytes "$f" 1200 || return 1
	has_all "$f" "self-test 读数" 'self[- ]test' || return 1
	has_all "$f" "全扫 rc" 'rc[= ]+[0-9]' || return 1
	has_all "$f" "未处理计数" '未处理' || return 1
	has_all "$f" "High 判真伪" '\[High\]|High' || return 1
	has_all "$f" "本轮时间戳" '2026-12-0[45]' || return 1
	return 0
}
lane_b() {
	echo "== lane b =="
	local f=reports/bot-review-sweep-20261205-b.md
	if b_check_report "$f"; then ok "A1 报告契约（self-test/rc/未处理/High/时间）"; else fail "A1 $(b_check_report "$f" | tail -1)"; fi
	# S1 门自己重跑离线自检（不依赖报告）
	if timeout -k 5 120 python3 scripts/bot-review-check.py --self-test >/tmp/gate-b-selftest.log 2>&1; then
		ok "S1 bot-review-check --self-test rc=0（$(grep -cE '^(ok|PASS)' /tmp/gate-b-selftest.log 2>/dev/null || echo '?') 行）"
	else
		fail "S1 bot-review-check --self-test rc≠0（见 /tmp/gate-b-selftest.log）"
	fi
	# X 阴性对照：桩报告必须红
	local stub; stub=$(mktemp); printf '# stub\n' >"$stub"
	if b_check_report "$stub" >/dev/null 2>&1; then fail "X 阴性对照：桩报告竟然通过"; else ok "X 阴性对照：桩报告判红"; fi
	rm -f "$stub"
}

# ================= lane c：ATL P2 沙箱 + 桌面集成 =================
c_check_report() {
	local f=$1
	ne_bytes "$f" 1500 || return 1
	has_all "$f" "bwrap 沙箱" 'bwrap' || return 1
	has_all "$f" "残留判据" '残留' || return 1
	has_all "$f" "出窗判据" 'window_hit' || return 1
	has_all "$f" "desktop 入口" '\.desktop' || return 1
	has_all "$f" "回滚/卸载" '回滚|卸载' || return 1
	has_all "$f" "本轮时间戳" '2026-12-0[45]' || return 1
	return 0
}
lane_c() {
	echo "== lane c =="
	local s=scripts/atl-sandbox.sh d=scripts/atl-desktop.sh f=reports/atl-p2-sandbox-20261205.md
	# A1 静态：两脚本在位、可执行、语法绿
	local x
	for x in "$s" "$d"; do
		if [ ! -f "$x" ]; then fail "A1 缺脚本 $x"; continue; fi
		bash -n "$x" && ok "A1 bash -n $x" || fail "A1 bash -n $x"
		timeout -k 3 20 bash "$x" --help >/dev/null 2>&1 && ok "A1 --help $x" || fail "A1 --help $x（rc≠0）"
	done
	# A2 报告契约
	if c_check_report "$f"; then ok "A2 报告契约（bwrap/残留/window_hit/.desktop/回滚）"; else fail "A2 $(c_check_report "$f" | tail -1)"; fi
	# S1 两脚本离线自检（必须含 NEG 阴性断言）
	for x in "$s" "$d"; do
		[ -f "$x" ] || continue
		local log=/tmp/gate-c-$(basename "$x").log
		if timeout -k 5 90 bash "$x" --self-test >"$log" 2>&1; then
			grep -q 'NEG' "$log" && ok "S1 $x --self-test rc=0 且含 NEG 断言" || fail "S1 $x --self-test 缺 NEG 阴性断言"
		else
			fail "S1 $x --self-test rc≠0（见 $log）"
		fi
	done
	# S2 残留判据契约：伪造残留目录必须 rc=1
	if [ -f "$d" ]; then
		local tmp; tmp=$(mktemp -d)
		mkdir -p "$tmp/applications" "$tmp/data"
		: >"$tmp/applications/fake.desktop"; : >"$tmp/data/leftover"
		if timeout -k 3 30 bash "$d" --residue "$tmp" >/dev/null 2>&1; then
			fail "S2 --residue 在伪造残留上返回 rc=0（判据失效）"
		else
			ok "S2 --residue 在伪造残留上 rc≠0（会红）"
		fi
		rm -rf "$tmp"
	fi
	# X 阴性对照：桩报告必须红
	local stub; stub=$(mktemp); printf '# stub\n' >"$stub"
	if c_check_report "$stub" >/dev/null 2>&1; then fail "X 阴性对照：桩报告竟然通过"; else ok "X 阴性对照：桩报告判红"; fi
	rm -f "$stub"
}

# ================= lane d：ATL 原生库 wrap 真墙 =================
d_check_report() {
	local f=$1
	ne_bytes "$f" 1500 || return 1
	has_all "$f" "linker 报错原文" 'failed to link|undefined symbol|cannot locate symbol|dlopen failed' || return 1
	has_all "$f" "符号级取证" 'nm -D|nm -D|readelf' || return 1
	has_all "$f" "复跑阶段读数" 'stage|stages\.tsv' || return 1
	has_all "$f" "不回归三件" 'gles3jni|sdl2|demo_app' || return 1
	has_all "$f" "本轮时间戳" '2026-12-0[45]' || return 1
	return 0
}
lane_d() {
	echo "== lane d =="
	local f=reports/atl-native-wrap-20261205.md
	if d_check_report "$f"; then ok "A1 报告契约（报错原文/符号取证/阶段读数/不回归）"; else fail "A1 $(d_check_report "$f" | tail -1)"; fi
	# S1 复跑产物在位：每枚 APK 一份 stages.tsv
	local a miss=0
	for a in ndk_sample_endless_tunnel gles3jni sample_sdl2_app demo_app; do
		if compgen -G "out/atl-wrap-20261205/*$a*/stages.tsv" >/dev/null; then
			ok "S1 stages.tsv 在位：$a"
		else
			fail "S1 缺 stages.tsv：$a"; miss=1
		fi
	done
	# S2 复现脚本（若有）语法绿；补丁（若声明可修）必须是真 diff，或报告明确写「不可修 + 下一实验」
	if [ -f scripts/atl-wrap-repro.sh ]; then
		bash -n scripts/atl-wrap-repro.sh && ok "S2 bash -n scripts/atl-wrap-repro.sh" || fail "S2 bash -n scripts/atl-wrap-repro.sh"
	else
		fail "S2 缺可复现脚本 scripts/atl-wrap-repro.sh"
	fi
	if [ -d patches-userland/atl-20261205 ] && compgen -G "patches-userland/atl-20261205/*.patch" >/dev/null; then
		local p bad=0
		for p in patches-userland/atl-20261205/*.patch; do
			grep -qE '^(---|\+\+\+) [ab]/' "$p" || { fail "S2 $p 不是可应用 diff"; bad=1; }
		done
		[ "$bad" = 0 ] && ok "S2 补丁目录 $(ls patches-userland/atl-20261205/*.patch | wc -l) 枚均为真 diff"
	elif grep -qE '不可修|下一最小实验' "$f" 2>/dev/null; then
		ok "S2 无补丁，报告已给「不可修 + 下一最小实验」"
	else
		fail "S2 既无补丁也无「不可修 + 下一最小实验」结论"
	fi
	# X 阴性对照：桩报告必须红
	local stub; stub=$(mktemp); printf '# stub\n' >"$stub"
	if d_check_report "$stub" >/dev/null 2>&1; then fail "X 阴性对照：桩报告竟然通过"; else ok "X 阴性对照：桩报告判红"; fi
	rm -f "$stub"
}

# ================= lane e：D12 v7 vs v10 逐 hunk 裁定 =================
e_check_report() {
	local f=$1
	ne_bytes "$f" 1200 || return 1
	has_all "$f" "v7 已合入 commit" 'ca0eb21c' || return 1
	has_all "$f" "v10 输入" 'v10' || return 1
	has_all "$f" "逐 hunk 裁定" 'hunk' || return 1
	has_all "$f" "裁定二元（发 delta / 不做）" 'delta|不做' || return 1
	has_all "$f" "本轮时间戳" '2026-12-0[45]' || return 1
	return 0
}
lane_e() {
	echo "== lane e =="
	local f=reports/d12-dts-v7-v10-20261205.md
	if e_check_report "$f"; then ok "A1 报告契约（ca0eb21c/v10/hunk/裁定/时间）"; else fail "A1 $(e_check_report "$f" | tail -1)"; fi
	# S1 输入物料在位（只读比对的两侧都要能指回文件）
	local v10=archive/topics/patches-upstream/elden-dts-v10-20261126
	[ -d "$v10" ] && ok "S1 v10 系列目录在位：$v10" || fail "S1 缺 v10 系列目录：$v10"
	compgen -G "$v10/*.patch" >/dev/null && ok "S1 v10 patch 文件 $(ls "$v10"/*.patch | wc -l) 枚" || fail "S1 $v10 下无 *.patch"
	# S2 报告必须给出 hunk 计数（数字可指回命令）
	grep -qE 'hunk[^\n]*[0-9]+|[0-9]+[^\n]*hunk' "$f" && ok "S2 报告含 hunk 计数" || fail "S2 报告缺 hunk 计数"
	# X 阴性对照：桩报告必须红
	local stub; stub=$(mktemp); printf '# stub\n' >"$stub"
	if e_check_report "$stub" >/dev/null 2>&1; then fail "X 阴性对照：桩报告竟然通过"; else ok "X 阴性对照：桩报告判红"; fi
	rm -f "$stub"
}
