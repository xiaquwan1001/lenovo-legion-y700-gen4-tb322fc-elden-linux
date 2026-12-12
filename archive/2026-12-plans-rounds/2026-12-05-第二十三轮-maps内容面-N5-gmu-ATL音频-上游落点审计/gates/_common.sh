#!/usr/bin/env bash
# 2026-12-05 第二十三轮 gate 共享库（父代理填写判据；薄调度器见 ../gate.sh）
# 退出码：0 = PASS；1 = FAIL；2 = 用法错
set -uo pipefail
REPO=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../.." && pwd)
cd "$REPO" || exit 2
RC=0
fail() { echo "  FAIL: $*"; RC=1; }
ok()   { echo "  ok:   $*"; }
skip() { echo "  SKIP: $*"; }
LANES="a b c d"
ne_bytes() { [ -s "$1" ] || { echo "missing/empty: $1"; return 1; }; local n; n=$(wc -c <"$1"); [ "$n" -ge "$2" ] || { echo "too small: $1=$n<$2"; return 1; }; return 0; }
has_all() { local f=$1 d=$2; shift 2; local re; for re in "$@"; do grep -qE "$re" "$f" || { echo "缺 $d: $re"; return 1; }; done; return 0; }
body_of() { # 剔掉围栏代码块与缩进的日志行（避免报告里贴的 gate 输出自触发）
	local f=$1 out=$2
	awk '/^```/{inb=!inb; next} inb{next} /^[[:space:]]{2,}/{next} {print}' "$f" >"$out"
}
stub_gate() { # stub_gate <check-fn> <标签>
	local fn=$1 tag=$2 stub; stub=$(mktemp)
	printf '# stub report\n\n什么都没做。\n' >"$stub"
	if "$fn" "$stub" >/dev/null 2>&1; then fail "X 阴性对照（$tag）：桩报告竟然通过"; else ok "X 阴性对照（$tag）：桩报告判红"; fi
	rm -f "$stub"
}

# ================= lane a：limbus maps 内容面（只读） =================
A_REPORT=reports/limbus-maps-content-20261205.md
A_OUT=out/limbus-maps-r23-20261205
a_check() {
	local f=$1
	ne_bytes "$f" 2000 || return 1
	has_all "$f" "抓取对象" '/proc/[^ ]*maps' || return 1
	has_all "$f" "对账 uprobe 读集" 'uprobe' || return 1
	has_all "$f" "静态清单对账" 'appsealing|covault' || return 1
	has_all "$f" "推理边界（不得过度推断）" '推理边界|不能推断|不足以|只是' || return 1
	has_all "$f" "判定或不可判定" '不可判定|不是判据|是判据|未验证' || return 1
	has_all "$f" "设备锁窗" 'device-lock|device-job|设备锁|锁窗' || return 1
	has_all "$f" "零改动或回滚" '零改动|只读|回滚' || return 1
	return 0
}
lane_a() {
	echo "== lane a =="
	local f=$A_REPORT
	if a_check "$f"; then ok "A1 报告契约（maps/对账/边界/判定/锁/只读）"; else fail "A1 $(a_check "$f" | tail -1)"; fi
	# A2 maps 全文原件（不只 grep 计数）
	local ne; ne=$(find "$A_OUT" -name '*maps*' -type f 2>/dev/null | wc -l); ne=${ne:-0}
	[ "$ne" -ge 2 ] && ok "A2 maps 原件 $ne 件（≥2：主进程 + 子进程或两轮）" || fail "A2 maps 原件只 $ne 件"
	# A3 证据件总数
	local nt; nt=$(find "$A_OUT" -type f 2>/dev/null | wc -l); nt=${nt:-0}
	[ "$nt" -ge 5 ] && ok "A3 证据件 $nt（≥5）" || fail "A3 证据件 $nt（<5）"
	# A4 反作弊：若声称「maps 不是判据」必须在正文写出推理边界，且不得把「干净」直接当结论
	local body; body=$(mktemp); body_of "$f" "$body"
	if grep -qE '不是判据|不构成判据' "$body"; then
		if grep -qE '推理边界|不能推断|不足以' "$body"; then ok "A4 结论带推理边界"; else fail "A4 下了「不是判据」但没写推理边界"; fi
	else ok "A4 未下武断结论"; fi
	# A5 若做了单变量实测，必须有阴性对照 + 存活读数；声称已通过需 Root_Detection=0
	if grep -qE '已(经)?(可以)?通过|已可通过' "$body"; then
		if grep -qE 'Root_Detection[^0-9]{0,6}0' "$f" && grep -q '阴性对照' "$f"; then ok "A5 声称通过且有翻 0 + 阴性对照"; else fail "A5 声称通过但缺实证"; fi
	else ok "A5 未声称通过"; fi
	# A6 marker 协议（lane b 在等）
	[ -e /tmp/elden-r23-laneA.done ] && ok "A6 marker /tmp/elden-r23-laneA.done 在位" || fail "A6 缺 marker，lane b 会一直等"
	rm -f "$body"
	stub_gate a_check "a"
}

# ================= lane b：N5 gmu 节点形态取证 =================
B_REPORT=reports/n5-gmu-dt-20261205.md
B_OUT=out/n5-gmu-20261205
b_check() {
	local f=$1
	ne_bytes "$f" 2000 || return 1
	has_all "$f" "两个地址都点到" '0x6c000' '0x68000|3d37000' || return 1
	has_all "$f" "四态结论" 'DT 差异|vendor 地址正确|驱动 quirk|不可判定' || return 1
	has_all "$f" "判据命令/读数" 'grep|curl|dmesg|devfreq|opp' || return 1
	has_all "$f" "设备锁窗或零写盘" 'device-lock|device-job|设备锁|锁窗|零写盘' || return 1
	return 0
}
lane_b() {
	echo "== lane b =="
	local f=$B_REPORT
	if b_check "$f"; then ok "B1 报告契约（gmu/四态/读数/锁）"; else fail "B1 $(b_check "$f" | tail -1)"; fi
	local ne; ne=$(find "$B_OUT" -type f 2>/dev/null | wc -l); ne=${ne:-0}
	[ "$ne" -ge 4 ] && ok "B2 证据件 $ne（≥4）" || fail "B2 证据件 $ne（<4）"
	# B3 四态只能有一个主结论，且必须给依据
	local n; n=$(grep -cE '^(结论|判定)[^\n]*(DT 差异|vendor 地址正确|驱动 quirk|不可判定)' "$f" 2>/dev/null); n=${n:-0}
	[ "$n" -ge 1 ] && ok "B3 给出了显式主结论行" || fail "B3 缺显式主结论行（结论：<四态之一>）"
	# B4 若用了 fastboot boot，必须写「零写盘」证据；没有用则允许
	if grep -qE 'fastboot boot' "$f"; then
		grep -qE '零写盘|未写槽位|0 次写入' "$f" && ok "B4 fastboot boot 带零写盘声明" || fail "B4 用了 fastboot boot 但没写零写盘证据"
	else ok "B4 未用 fastboot boot（只读取证）"; fi
	# B5 marker 依赖
	grep -qE 'elden-r23-laneA\.done|marker' "$f" && ok "B5 记录了 marker 等待" || fail "B5 未记录 marker 等待（设备窗串行协议）"
	stub_gate b_check "b"
}

# ================= lane c：ATL 音频出声判据 =================
C_REPORT=reports/atl-audio-r23-20261205.md
C_OUT=out/atl-audio-r23-20261205
C_SCRIPT=scripts/atl-audio-probe.sh
c_check() {
	local f=$1
	ne_bytes "$f" 1500 || return 1
	has_all "$f" "采集/判据手段" 'pw-record|parec|RMS' || return 1
	has_all "$f" "三态" 'audible' 'silent' || return 1
	has_all "$f" "自检/反例" '自检|--self-test|反例' || return 1
	has_all "$f" "隔离硬线" 'vscreen|lob-remake' || return 1
	return 0
}
lane_c() {
	echo "== lane c =="
	local f=$C_REPORT
	if c_check "$f"; then ok "C1 报告契约（采集/三态/自检/隔离）"; else fail "C1 $(c_check "$f" | tail -1)"; fi
	if [ -f "$C_SCRIPT" ]; then
		bash -n "$C_SCRIPT" && ok "C2 语法 OK" || fail "C2 语法错"
		timeout -k 5 120 bash "$C_SCRIPT" --help >/dev/null 2>&1 && ok "C2 --help rc=0" || fail "C2 --help rc≠0"
		timeout -k 5 300 bash "$C_SCRIPT" --self-test >/dev/null 2>&1 && ok "C2 --self-test rc=0（含静音反例）" || fail "C2 --self-test rc≠0"
	else fail "C2 缺 $C_SCRIPT"; fi
	# C3 真跑产物：pcm/wav 或 md5 + RMS 表
	local nw; nw=$(find "$C_OUT" \( -name '*.wav' -o -name '*.pcm' -o -name '*rms*' \) 2>/dev/null | wc -l); nw=${nw:-0}
	[ "$nw" -ge 1 ] && ok "C3 采集/读数件 $nw 件" || fail "C3 无采集件（wav/pcm/rms 表）"
	# C4 不得直连 :0
	if grep -rhE 'DISPLAY=:0|WAYLAND_DISPLAY=wayland-0' "$C_OUT" 2>/dev/null | grep -vqE '已剥离|剥离|!=|unset|REFUSE|断言|stripped'; then fail "C4 发现 :0 直连证据"; else ok "C4 未见 :0 直连"; fi
	stub_gate c_check "c"
}

# ================= lane d：上游落点审计 =================
D_REPORT=reports/upstream-target-audit-20261205.md
D_OUT=out/upstream-targets-20261205
d_check() {
	local f=$1
	ne_bytes "$f" 3000 || return 1
	has_all "$f" "四态词表" '还在' '投错|落点错' '转移' '已被做掉|被别人做掉' || return 1
	has_all "$f" "树/列表现查命令" 'curl|get_maintainer' || return 1
	has_all "$f" "HTTP 状态读数" '20[0-9]|40[0-9]' || return 1
	has_all "$f" "只读声明" '只读|不外发|未发送' || return 1
	has_all "$f" "明日动作建议" '重发|改投|撤回|等' || return 1
	return 0
}
lane_d() {
	echo "== lane d =="
	local f=$D_REPORT
	if d_check "$f"; then ok "D1 报告契约（四态/命令/状态码/只读/建议）"; else fail "D1 $(d_check "$f" | tail -1)"; fi
	# D2 覆盖度：至少 8 个在飞项各现一次（按 ID/关键词）
	local hit=0 k; for k in 'battmgr|A2' 'gamma|P3' 'q6v5_pas|dtbfw' 'camss' 'dwc3' 'elden' 'aw88461|G-E1' 'aw8693|G-E2' 'nt36536|G-E3' 'mdss|M8'; do grep -qE "$k" "$f" && hit=$((hit+1)); done
	[ "$hit" -ge 8 ] && ok "D2 覆盖 $hit/10 项" || fail "D2 覆盖只 $hit/10"
	# D3 每项要有状态码类证据（206/200/404/301）与判定词
	local n; n=$(grep -cE '\b(200|206|301|302|403|404|410)\b' "$f"); n=${n:-0}
	[ "$n" -ge 8 ] && ok "D3 HTTP 状态读数 $n 处（≥8）" || fail "D3 HTTP 状态读数只 $n 处"
	# D4 输出件
	local ne; ne=$(find "$D_OUT" -type f 2>/dev/null | wc -l); ne=${ne:-0}
	[ "$ne" -ge 4 ] && ok "D4 命令输出件 $ne（≥4）" || fail "D4 命令输出件 $ne（<4）"
	# D5 反作弊：正文不许出现含糊判定（大概/应该/可能）+ 四态必须有依据
	local body; body=$(mktemp); body_of "$f" "$body"
	if grep -qE '大概|应该是|可能会' "$body"; then fail "D5 出现含糊判定（要求四态 + 命令依据）"; else ok "D5 无含糊判定"; fi
	# D6 必须点明「明天重发前的阻塞」（政策 + 落点）
	grep -qE '发信频率|政策|审批' "$f" && ok "D6 写了政策阻塞" || fail "D6 缺政策阻塞说明"
	rm -f "$body"
	stub_gate d_check "d"
}
