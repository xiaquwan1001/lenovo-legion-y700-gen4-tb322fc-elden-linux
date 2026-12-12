#!/usr/bin/env bash
# gate.sh — 第六十九轮（2026-12-09）逐 lane 门禁
# 用法：gate.sh --lane a|b|c|d|e|f | --all | --list
# 退出码：0 = 全绿；1 = 有 FAIL；2 = 用法错
# 口径：每条判据指向「产物 + 原始读数」；拿不到 = SKIP（不计 PASS，也不判 FAIL）。
set -uo pipefail
REPO=$(cd "$(dirname "$0")/../../.." && pwd)
cd "$REPO" || exit 2
FAIL=0; PASS=0; SKIP=0
ok()   { printf '  PASS  %s\n' "$*"; PASS=$((PASS+1)); }
bad()  { printf '  FAIL  %s\n' "$*"; FAIL=$((FAIL+1)); }
skip() { printf '  SKIP  %s\n' "$*"; SKIP=$((SKIP+1)); }

need_file() { if compgen -G "$1" >/dev/null 2>&1; then ok "产物在：$1"; else bad "缺产物：$1"; fi; }
need_grep() { # $1=file $2=ERE $3=描述
	if [ ! -f "$1" ]; then bad "缺文件 $1（判据：$3）"; return; fi
	if grep -Eq "$2" "$1"; then ok "$3（$1 命中 /$2/）"; else bad "$3（$1 未命中 /$2/）"; fi
}
latest() { local pat=$1; ls -1t $pat 2>/dev/null | head -1; }  # 故意不加引号：要 shell 展开 glob

# --- lane a: ATL 缺口收口 -------------------------------------------------
lane_a() {
	echo "== lane a: ATL 缺口（setTransitionGroup / Restarter）=="
	local rep; rep=$(latest 'reports/atl-gap-r69-*.md')
	if [ -z "$rep" ]; then bad "缺 reports/atl-gap-r69-*.md"; return; fi
	ok "报告：$rep"
	need_grep "$rep" 'setTransitionGroup' '覆盖 setTransitionGroup 判词'
	need_grep "$rep" 'Restarter' '覆盖 Restarter 判词'
	need_grep "$rep" '可实现|不可达|架构性' '两处缺口各给出可实现/不可达判词'
	need_grep "$rep" 'verdict\.txt|raw/atl\.log' '改前/改后 APK 原始读数指针'
	need_grep "$rep" 'self-test|self_test|自检' '沙箱自检读数在报告里'
	# 覆盖面分母必须写明（不许只报分子）
	need_grep "$rep" '11/16|/16|分母' '覆盖面读数带分母'
	# 阴性/正控：不许「只看能跑」就宣称修好
	need_grep "$rep" '阴性对照|阴性控制|对照' '有对照（阴性/正控）说明'
	need_file 'patches-userland/atl-gap-r69-20261209/*' 2>/dev/null || true
	# 只跑 2 枚 APK 的纪律（超了要写理由）
	if grep -Eq '只跑|全语料|16 枚' "$rep"; then ok "报告声明跑批范围（2 枚 / 全语料理由）"; else skip "未声明跑批范围（非硬判据）"; fi
}

# --- lane b: phosh/phoc ------------------------------------------------
lane_b() {
	echo "== lane b: phosh/phoc 跟进 + T28 断点 =="
	local rep; rep=$(latest 'reports/phosh-phoc-follow-r69-*.md'); [ -n "$rep" ] || rep=$(latest 'reports/phosh-r69-*.md')
	if [ -z "$rep" ]; then bad "缺 reports/phosh-phoc-follow-r69-*.md（或 phosh-r69-*）"; return; fi
	ok "报告：$rep"
	need_grep "$rep" '!2018|2018' '覆盖 phosh !2018 态势'
	need_grep "$rep" '#1165' '覆盖 phosh #1165'
	need_grep "$rep" 'phoc ?#125|phoc!125' '覆盖 phoc #125'
	need_grep "$rep" '406|IPv6|CERNET' 'GitLab 出口口径（406/IPv6）有记录'
	need_grep "$rep" 'text_input_rectangle|activate_osk|input_method|relay' 'T28 断点落到函数/链路段'
	need_grep "$rep" '行号|:[0-9]{2,4}\b' 'T28 判据带行号'
	need_grep "$rep" 'RESULT: PASS|meson test|未改版' '改版则真构建读数 / 未改版则显式说明'
}

# --- lane c: droidloom -------------------------------------------------
lane_c() {
	echo "== lane c: droidloom 上游跟读 + T110 + 旋转判据脚本 =="
	local rep; rep=$(latest 'reports/droidloom-upstream-follow-r69-*.md')
	local rep2; rep2=$(latest 'reports/droidloom-rotation-criteria-r69-*.md')
	if [ -z "$rep" ] || [ -z "$rep2" ]; then bad "缺 reports/droidloom-{upstream-follow,rotation-criteria}-r69-*.md"; return; fi
	ok "报告：$rep"
	ok "报告：$rep2"
	need_grep "$rep" 'v0\.1\.0-|release|tag' '上游代次现查读数'
	need_grep "$rep" '#106' '覆盖 #106'
	need_grep "$rep" 'keep|retire|unknown' 'T110 台账三类判词'
	need_file 'scripts/droidloom-rotation-check.sh'
	if [ -x scripts/droidloom-rotation-check.sh ]; then
		if bash scripts/droidloom-rotation-check.sh --selftest >/tmp/r69c-selftest.log 2>&1; then
			ok "旋转判据脚本 --selftest rc=0"
			need_grep /tmp/r69c-selftest.log 'FAIL=0|全绿|PASS' 'selftest 读数含 PASS/FAIL 计数'
		else
			bad "脚本 --selftest rc≠0（见 /tmp/r69c-selftest.log）"
		fi
		# 反假绿：造坏样本必须红
		if grep -Eq '造坏|阴性|注入' /tmp/r69c-selftest.log; then ok "selftest 含造坏/阴性样本"; else bad "selftest 缺造坏样本（判据未自证）"; fi
	else bad "scripts/droidloom-rotation-check.sh 不可执行"; fi
}

# --- lane d: limbus / G2 完整性 ----------------------------------------
lane_d() {
	echo "== lane d: limbus 路线裁决 + G2 C2 取证面 =="
	local rep; rep=$(latest 'reports/limbus-verdict-r69-*.md')
	local rep2; rep2=$(latest 'reports/limbus-g2-integrity-r69-*.md')
	[ -n "$rep" ] && ok "报告：$rep" || bad "缺 reports/limbus-verdict-r69-*.md"
	[ -n "$rep2" ] && ok "报告：$rep2" || bad "缺 reports/limbus-g2-integrity-r69-*.md"
	[ -n "$rep" ] && need_grep "$rep" '推翻条件' '裁决含推翻条件'
	[ -n "$rep" ] && need_grep "$rep" '推荐|不做' '裁决给出推荐与「不做」各一条'
	[ -n "$rep" ] && need_grep "$rep" 'image|重建|cell' '剩余路线覆盖 image/cell 面'
	[ -n "$rep2" ] && need_grep "$rep2" 'Play Integrity|SafetyNet' '完整性面覆盖 PI/SafetyNet'
	[ -n "$rep2" ] && need_grep "$rep2" 'Widevine' '完整性面覆盖 Widevine'
	[ -n "$rep2" ] && need_grep "$rep2" '命令|cmd|dumpsys' '取证面给到命令级'
	[ -n "$rep2" ] && { need_grep "$rep2" '待.*lane ?e|待设备|占位' '尚未取证的数值显式标「待设备」而非臆测'; }
}

# --- lane e: 设备（旋转复测 + 完整性读数）------------------------------
lane_e() {
	echo "== lane e: 设备 lane（T73 旋转 + 完整性只读）=="
	local rep; rep=$(latest 'reports/droidloom-rotation-r69-*.md')
	if [ -z "$rep" ]; then bad "缺 reports/droidloom-rotation-r69-*.md"; return; fi
	ok "报告：$rep"
	need_grep "$rep" 'release' 'cell release 读数'
	need_grep "$rep" 'wlr-randr' '输出 transform 读数'
	need_grep "$rep" 'dumpsys window displays' 'Android 显示尺寸读数'
	need_grep "$rep" 'mBounds|configure' '窗口 bounds / configure 计数'
	need_grep "$rep" 'grim|截图' '截图证据'
	need_grep "$rep" '阴性对照|对照|复原' '旋转对照/复原步骤'
	need_grep "$rep" 'media\.drm|Widevine|pm list packages' '完整性只读读数（喂 lane d）'
	need_grep "$rep" 'vk200|ga6726a2def8f' '收尾设备在内核读数'
	# 持久面还原判据
	if grep -Eq '已还原|逐字节还原|window-policy.*还原|备份.*还原' "$rep"; then ok "持久面/配置改动已还原"; else bad "未见「配置已还原」判据"; fi
	need_file 'out/dl-rot-r69/*'
}

# --- lane f: D10 -------------------------------------------------------
lane_f() {
	echo "== lane f: D10 通信（零实发）=="
	local rep; rep=$(latest 'reports/d10-monitor-r69-*.md'); [ -n "$rep" ] || rep=$(latest 'reports/comm-lane-r69-*.md')
	if [ -z "$rep" ]; then bad "缺 reports/d10-monitor-r69-*.md（或 comm-lane-r69-*）"; return; fi
	ok "报告：$rep"
	need_grep "$rep" '零实发|零外发|未实发' '显式声明零实发'
	need_grep "$rep" 'bot-review' 'bot-review 一次扫描读数'
	need_grep "$rep" 'High' 'High 计数/处置'
	need_grep "$rep" 'send-rate|send-approval' 'B14 前置复核门读数'
	need_grep "$rep" '#1165|!2018|#125|#61|#106' 'GitLab/GitHub 线程态势'
	# 硬判据：本轮零新增发信
	local n; n=$(awk -F'\t' '$1 ~ /^2026-12-09/ {c++} END{print c+0}' versions/send-log.tsv)
	if [ "$n" -eq 2 ]; then ok "send-log 2026-12-09 事件数 = 2（本轮零新增）"
	else bad "send-log 2026-12-09 事件数 = $n（期望 2；>2 = 本轮有实发，违反本轮纪律）"; fi
}

usage() { echo "用法：$0 --lane a|b|c|d|e|f | --all | --list"; exit 2; }

ALL_LANES=(a b c d e f)
case "${1:-}" in
	--list) printf '%s\n' "${ALL_LANES[@]}"; exit 0 ;;
	--lane)
		case "${2:-}" in
			a|lane_a) lane_a ;; b|lane_b) lane_b ;; c|lane_c) lane_c ;;
			d|lane_d) lane_d ;; e|lane_e) lane_e ;; f|lane_f) lane_f ;;
			*) usage ;;
		esac ;;
	--all) for l in "${ALL_LANES[@]}"; do "lane_$l"; done ;;
	*) usage ;;
esac
printf '\n== 汇总：PASS=%d FAIL=%d SKIP=%d ==\n' "$PASS" "$FAIL" "$SKIP"
[ "$FAIL" -eq 0 ] || exit 1
exit 0
