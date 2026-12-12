#!/usr/bin/env bash
# 2026-12-05 第二十二轮 gate 共享库（父代理填写判据；薄调度器见 ../gate.sh）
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
stub_gate() { # stub_gate <check-fn> <阴性标签>
	local fn=$1 tag=$2 stub; stub=$(mktemp)
	printf '# stub report\n\n什么都没做。\n' >"$stub"
	if "$fn" "$stub" >/dev/null 2>&1; then fail "X 阴性对照（$tag）：桩报告竟然通过"; else ok "X 阴性对照（$tag）：桩报告判红"; fi
	rm -f "$stub"
}

# ================= lane a：limbus 反作弊「如何通过」 =================
A_REPORT=reports/limbus-appsealing-howto-20261205.md
A_OUT=out/limbus-howto-20261205
a_check() {
	local f=$1
	ne_bytes "$f" 2500 || return 1
	has_all "$f" "静态清单来源（AppSealing 引擎库）" 'covault|AppSealing' || return 1
	has_all "$f" "静态字符串证据" 'strings|readelf|objdump' || return 1
	has_all "$f" "动态读取集（uprobe/属性读）" 'uprobe|__system_property' || return 1
	has_all "$f" "判定链/通过路线" '通过路线|判定链' || return 1
	has_all "$f" "每条带判据" '判据' || return 1
	has_all "$f" "现状判据位" 'Root_Detection' || return 1
	has_all "$f" "诚实口径（未验证/不承诺）" '未验证|不承诺|取证判定' || return 1
	has_all "$f" "回滚或零改动" '回滚|零改动|未改动' || return 1
	has_all "$f" "设备锁窗" 'device-lock|device-job|设备锁|锁窗' || return 1
	return 0
}
lane_a() {
	echo "== lane a =="
	local f=$A_REPORT
	if a_check "$f"; then ok "A1 报告契约（静态/动态/路线/判据/Root_Detection/诚实/回滚/锁）"; else fail "A1 $(a_check "$f" | tail -1)"; fi
	# A2 静态清单必须给真文件/真偏移，不是泛泛而谈
	if [ -f "$A_OUT/appsealing-strings.txt" ] || [ -f "$A_OUT/static-strings.txt" ]; then ok "A2 静态 strings 原件落盘"; else fail "A2 缺 $A_OUT 下 static-strings/appsealing-strings 原件"; fi
	# A3 动态面：要么有 uprobe 日志，要么明确写 SKIP 及原因（诚实 SKIP 允许，但必须点名）
	if ls "$A_OUT"/*uprobe* >/dev/null 2>&1; then
		grep -qE 'ro\.[a-z0-9_.]+' "$A_OUT"/*uprobe* && ok "A3 uprobe 日志含属性键读数" || fail "A3 uprobe 日志无 ro.* 键名"
	elif grep -qE 'uprobe.*(SKIP|不可用|失败)|(不可用|失败).*uprobe' "$f"; then ok "A3 uprobe 诚实 SKIP（报告点名原因）"
	else fail "A3 既无 uprobe 日志也无点名 SKIP"; fi
	# A4 证据件数
	local ne; ne=$(find "$A_OUT" -type f 2>/dev/null | wc -l); ne=${ne:-0}
	[ "$ne" -ge 6 ] && ok "A4 证据件 $ne（≥6）" || fail "A4 证据件 $ne（<6）"
	# A5 反作弊：声称「已通过」必须有实测翻 0 + 阴性对照，否则必须写未验证
	#   ★ 只扫正文：剔掉围栏代码块与缩进的门日志行（否则报告里贴的 gate 输出会自触发）
	local body; body=$(mktemp)
	awk '/^```/{inb=!inb; next} inb{next} /^[[:space:]]{2,}/{next} {print}' "$f" >"$body"
	if grep -qE '已(经)?(可以)?通过|已可通过' "$body"; then
		if grep -qE 'Root_Detection[^0-9]{0,6}0' "$f" && grep -q '阴性对照' "$f" && grep -qE '存活[^0-9]{0,8}([6-9][0-9]|[0-9]{3,})' "$f"; then
			ok "A5 声称通过且带翻 0 + 阴性对照 + 存活>60s"
		else fail "A5 声称「已通过」但缺 Root_Detection=0 / 阴性对照 / 存活>60s 实证"; fi
	else ok "A5 未声称已通过（诚实口径）"; fi
	rm -f "$body"
	# A6 marker 协议
	[ -e /tmp/elden-r22-laneA.done ] && ok "A6 marker /tmp/elden-r22-laneA.done 在位（lane c 可起）" || fail "A6 缺 marker，lane c 会一直等"
	stub_gate a_check "a"
}

# ================= lane b：ATL 能力面 =================
B_REPORT=reports/atl-capability-r22-20261205.md
B_OUT=out/atl-r22-20261205
B_PATCH=patches-userland/atl-20261205-r22
b_check() {
	local f=$1
	ne_bytes "$f" 2500 || return 1
	has_all "$f" "能力面矩阵" '能力面|能力矩阵|capability' || return 1
	has_all "$f" "每条带判据" '判据' || return 1
	has_all "$f" "0xd8 修复说明" 'libpthread|mutex|0xd8' || return 1
	has_all "$f" "A/B 对照" 'A/B|对照' || return 1
	has_all "$f" "回归矩阵" 'ran_ok|5-window' || return 1
	has_all "$f" "回滚" '回滚' || return 1
	return 0
}
lane_b() {
	echo "== lane b =="
	local f=$B_REPORT
	if b_check "$f"; then ok "B1 报告契约（矩阵/判据/0xd8/A-B/回归/回滚）"; else fail "B1 $(b_check "$f" | tail -1)"; fi
	# B2 补丁件：必须真 patch（有 diff 头）且不是空壳
	local np; np=$(find "$B_PATCH" -name '*.patch' 2>/dev/null | wc -l); np=${np:-0}
	if [ "$np" -ge 1 ]; then
		local pk; pk=$(find "$B_PATCH" -name '*.patch' | head -1)
		if grep -qE '^--- ' "$pk" && grep -qE '^\+\+\+ ' "$pk"; then ok "B2 补丁 $np 枚且含 diff 头（$(basename "$pk")）"; else fail "B2 补丁缺 diff 头"; fi
	else fail "B2 缺 $B_PATCH/*.patch"; fi
	# B3 回归矩阵 tsv：≥5 枚，全部 ran_ok（文件可不带表头：首行不是表头就全算数据）
	local tsv; tsv=$(find "$B_OUT" -name '*matrix*.tsv' 2>/dev/null | head -1)
	if [ -n "$tsv" ]; then
		local n bad hdr
		hdr=$(head -1 "$tsv"); n=$(wc -l <"$tsv"); bad=$(grep -vc 'ran_ok' "$tsv")
		if ! printf '%s' "$hdr" | grep -q '\.apk'; then n=$((n-1)); bad=$((bad-1)); fi
		[ "$n" -ge 5 ] && [ "$bad" -le 0 ] && ok "B3 矩阵 $n 枚、全部 ran_ok" || fail "B3 矩阵 $n 枚 / 非 ran_ok $bad"
	else fail "B3 缺矩阵 tsv"; fi
	# B4 阴性对照：未装补丁仍崩（日志里要有 0xd8）
	if ls "$B_OUT"/*abolish* >/dev/null 2>&1; then skip "B4 未装补丁对照日志命名不同，见报告"; 
	elif grep -rq '0xd8' "$B_OUT" 2>/dev/null; then ok "B4 落盘日志里能查到 0xd8（对照可复现）"
	else fail "B4 无 0xd8 对照证据"; fi
	# B5 显示隔离：不得出现 :0/wayland-0 直连（剔掉「已剥离 / 断言 / REFUSE」那类说明行）
	if grep -rhE 'DISPLAY=:0|WAYLAND_DISPLAY=wayland-0' "$B_OUT" 2>/dev/null | grep -vqE '已剥离|剥离|!=|unset|REFUSE|断言|stripped'; then fail "B5 发现 :0/wayland-0 直连证据（违隔离硬线）"; else ok "B5 未见 :0 直连"; fi
	# B6 脚本（可选新增）
	if [ -f scripts/atl-mutex-probe.sh ]; then bash -n scripts/atl-mutex-probe.sh && ok "B6 atl-mutex-probe.sh 语法 OK" || fail "B6 语法错"; else skip "B6 未新增 atl-mutex-probe.sh（可选）"; fi
	stub_gate b_check "b"
}

# ================= lane c：droidloom 61 上机 =================
C_REPORT=reports/droidloom-61-device-20261205.md
C_OUT=out/droidloom-61-r22
C_SCRIPT=scripts/droidloom-61-upgrade.sh
c_check() {
	local f=$1
	ne_bytes "$f" 2500 || return 1
	has_all "$f" "目标版本读数" '0\.1\.0-[0-9]+' || return 1
	has_all "$f" "就绪判据" 'Android is ready|ready' || return 1
	has_all "$f" "上游增量" 'release|issue' || return 1
	has_all "$f" "备份" '备份|backup' || return 1
	has_all "$f" "回滚核实" '回滚' || return 1
	has_all "$f" "设备锁窗" 'device-lock|device-job|设备锁|锁窗' || return 1
	return 0
}
lane_c() {
	echo "== lane c =="
	local f=$C_REPORT
	if c_check "$f"; then ok "C1 报告契约（版本/ready/上游/备份/回滚/锁）"; else fail "C1 $(c_check "$f" | tail -1)"; fi
	# C2 脚本：语法 + --check 可跑（不碰设备）
	if [ -f "$C_SCRIPT" ]; then
		bash -n "$C_SCRIPT" 2>/dev/null || sh -n "$C_SCRIPT" || fail "C2 语法错"
		timeout -k 5 120 bash "$C_SCRIPT" --check >/dev/null 2>&1 && ok "C2 $C_SCRIPT --check rc=0" || fail "C2 --check rc≠0（或超时）"
		grep -q 'wait_cell_ready\|Android is ready' "$C_SCRIPT" && ok "C2 沿用就绪主信号" || fail "C2 脚本里没有就绪主信号"
	else fail "C2 缺 $C_SCRIPT"; fi
	# C3 判据表：≥5 条 PASS/FAIL 行
	local n; n=$(grep -cE '\| *(PASS|FAIL|SKIP) *\|' "$f" 2>/dev/null); n=${n:-0}
	[ "$n" -ge 5 ] && ok "C3 判据表 $n 行（≥5）" || fail "C3 判据表只 $n 行"
	# C4 回滚必须带核实读数（sha 或 ready 或 failed 空）
	if grep -qE '回滚' "$f" && grep -qE '[0-9a-f]{8,}|systemctl --failed|Android is ready' "$f"; then ok "C4 回滚带核实读数"; else fail "C4 回滚无核实读数"; fi
	# C5 上游读数带命令
	grep -qE 'gh (api|release|issue)|/repos/' "$f" && ok "C5 上游读数带 gh 命令" || fail "C5 上游读数缺命令"
	# C6 marker 前置：若动过设备，必须记录等到 marker
	if grep -qE 'ssh |scp |adb ' "$f"; then
		grep -qE 'elden-r22-laneA\.done|marker' "$f" && ok "C6 设备窗前记录了 marker" || fail "C6 动了设备但未记录 marker 等待"
	else skip "C6 未动设备（主机侧件）"; fi
	stub_gate c_check "c"
}

# ================= lane d：上游化全盘 =================
D_REPORT=reports/upstream-status-20261205.md
D_OUT=out/upstream-r22-20261205
d_check() {
	local f=$1
	ne_bytes "$f" 3000 || return 1
	has_all "$f" "M 系列" 'M1' 'M3' 'M6' 'M8' 'M10' 'M12' || return 1
	has_all "$f" "缺口台账" 'G-E1' 'G-E2' 'G-E3' 'N2' 'N6' || return 1
	has_all "$f" "12-09 四项" 'battmgr|A2' 'gamma|P3' 'q6v5_pas|dtbfw' 'camss' || return 1
	has_all "$f" "政策面" '发信频率|暂时不发' || return 1
	has_all "$f" "数字带命令" 'curl|grep -c|ls -d|find patches' || return 1
	has_all "$f" "只读声明" '只读|未回复|不外发' || return 1
	return 0
}
lane_d() {
	echo "== lane d =="
	local f=$D_REPORT
	if d_check "$f"; then ok "D1 报告契约（M 系列/G-E/N/12-09/政策/命令/只读）"; else fail "D1 $(d_check "$f" | tail -1)"; fi
	# D2 独立重算 patches/upstream 计数并与报告比对（防编数）
	local ndir npatch; ndir=$(ls -d patches/upstream/*/ 2>/dev/null | wc -l); npatch=$(find patches/upstream -name '*.patch' 2>/dev/null | wc -l)
	if grep -qE "(^|[^0-9])${ndir}([^0-9]|$)" "$f"; then ok "D2 目录数 ${ndir} 在报告中出现"; else fail "D2 现算目录数 ${ndir} 未在报告出现（数字不符）"; fi
	if grep -qE "(^|[^0-9])${npatch}([^0-9]|$)" "$f"; then ok "D2 补丁数 ${npatch} 在报告中出现"; else fail "D2 现算补丁数 ${npatch} 未在报告出现（数字不符）"; fi
	# D3 命令输出件
	local ne; ne=$(find "$D_OUT" -type f 2>/dev/null | wc -l); ne=${ne:-0}
	[ "$ne" -ge 3 ] && ok "D3 命令输出件 $ne（≥3）" || fail "D3 命令输出件 $ne（<3）"
	# D4 覆盖度：M1..M12 至少 10 个 ID 各现 ≥1
	local hit=0 i; for i in $(seq 1 12); do grep -q "M${i}\b" "$f" && hit=$((hit+1)); done
	[ "$hit" -ge 10 ] && ok "D4 M 系列覆盖 $hit/12" || fail "D4 M 系列只覆盖 $hit/12"
	# D5 必须点明「真进 mainline 的件数」（最容易吹的一条）
	grep -qE '真进|进 ?mainline|torvalds' "$f" && ok "D5 写了 mainline 入树口径" || fail "D5 缺 mainline 入树口径"
	stub_gate d_check "d"
}
