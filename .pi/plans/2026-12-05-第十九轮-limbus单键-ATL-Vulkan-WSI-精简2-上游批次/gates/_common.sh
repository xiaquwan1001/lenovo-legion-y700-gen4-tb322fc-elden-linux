#!/usr/bin/env bash
# 2026-12-05 第十九轮 门共享库 gates/_common.sh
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

# ================= lane a：limbus 单键实验 =================
A_REPORT=reports/limbus-single-key-20261205.md
A_OUT=out/limbus-singlekey-20261205
a_check_report() { # $1 = report
	local f=$1
	ne_bytes "$f" 2000 || return 1
	has_all "$f" "前置门" 'resolve-activity' || return 1
	has_all "$f" "单键" 'ro\.product\.name' || return 1
	has_all "$f" "hkr 判据" 'Root_Detection|\.hkr' || return 1
	has_all "$f" "kill 计数/存活" 'Kill Process|存活' || return 1
	has_all "$f" "阴性对照" '阴性对照' || return 1
	has_all "$f" "回滚+sha" '回滚' || return 1
	has_all "$f" "设备锁" 'device-job|device-lock|设备锁' || return 1
	has_all "$f" "本轮时间戳" '2026-12-0[56]' || return 1
	return 0
}
lane_a() {
	echo "== lane a =="
	local f=$A_REPORT
	if a_check_report "$f"; then ok "A1 报告契约（前置门/单键/hkr/kill/阴性/回滚/锁）"; else fail "A1 $(a_check_report "$f" | tail -1)"; fi
	# A2 只许改一个键：报告里 getprop 改前/改后行的「差异键」必须恰好 1 个
	local keys; keys=$(grep -cE '^\[[A-Za-z0-9_.]+\]: \[' "$f" 2>/dev/null); keys=${keys:-0}
	[ "$keys" -ge 2 ] && ok "A2 报告含 $keys 行 getprop 读数（≥2，需覆盖改前/改后）" || fail "A2 getprop 读数 $keys 行（<2）"
	if grep -qE '键数差 *= *[2-9]|共改 *[2-9] *个键|六键' "$f"; then
		fail "A2 报告显示改了多个键（本轮只许 ro.product.name 单键）"
	else
		ok "A2 未见多键改动声明"
	fi
	# A3 前置门必须给读数，不许只写「已过」
	grep -qE 'resolve-activity' "$f" && grep -qE 'eden\.?limbus|limbus.*activity|ActivityInfo' "$f" \
		&& ok "A3 前置门给了具体解析结果" || fail "A3 前置门没有具体 resolve-activity 输出"
	# A4 证据落盘
	local ne; ne=$(find "$A_OUT" -type f 2>/dev/null | wc -l); ne=${ne:-0}
	[ "$ne" -ge 3 ] && ok "A4 证据件 $ne 个（$A_OUT）" || fail "A4 证据件 $ne 个（<3）"
	# A5 存活时长必须给数字（秒）
	grep -qE '存活[^0-9]{0,8}[0-9]+ *s|alive[^0-9]{0,8}[0-9]+' "$f" && ok "A5 存活时长有数字" || fail "A5 存活时长无数字"
	# X 阴性对照：桩报告 + 「前置门未过却写结论」都必须红
	local stub; stub=$(mktemp); printf '# stub\n' >"$stub"
	if a_check_report "$stub" >/dev/null 2>&1; then fail "X 阴性对照：桩报告竟然通过"; else ok "X 阴性对照：桩报告判红"; fi
	rm -f "$stub"
	local bad; bad=$(mktemp)
	{ printf '## 结论\n前置门未过，但仍宣布成功。\n'; head -c 2100 /dev/zero | tr '\0' 'x'; } >"$bad"
	if a_check_report "$bad" >/dev/null 2>&1; then fail "X 阴性对照：无 resolve-activity 读数的报告竟然通过"; else ok "X 阴性对照：缺前置门读数判红"; fi
	rm -f "$bad"
}

# ================= lane b：ATL Vulkan WSI =================
B_REPORT=reports/atl-vulkan-wsi-20261205.md
B_SCRIPT=scripts/atl-vulkan-wsi.sh
B_OUT=out/atl-t109-20261205
b_check_report() {
	local f=$1
	ne_bytes "$f" 2000 || return 1
	has_all "$f" "WSI 面" 'vkGetPhysicalDeviceSurfaceCapabilitiesKHR|WSI' || return 1
	has_all "$f" "调用栈原文" '调用栈|backtrace|SIGSEGV|abort' || return 1
	has_all "$f" "归因" '归因' || return 1
	has_all "$f" "diff" 'diff --stat|files changed' || return 1
	has_all "$f" "回滚" '回滚' || return 1
	has_all "$f" "vscreen" 'vscreen|lob-remake' || return 1
	has_all "$f" "矩阵" 'sample_unity' || return 1
	has_all "$f" "本轮时间戳" '2026-12-0[56]' || return 1
	return 0
}
lane_b() {
	echo "== lane b =="
	local f=$B_REPORT s=$B_SCRIPT
	if b_check_report "$f"; then ok "B1 报告契约（WSI/栈/归因/diff/回滚/vscreen/矩阵）"; else fail "B1 $(b_check_report "$f" | tail -1)"; fi
	if [ -f "$s" ]; then
		bash -n "$s" && ok "B2 bash -n $s" || fail "B2 bash -n $s"
		timeout -k 3 30 bash "$s" --help >/dev/null 2>&1 && ok "B2 --help $s" || fail "B2 --help $s（rc≠0）"
	else
		fail "B2 缺 $s"
	fi
	# B3 矩阵：5 枚，且 4 枚旧基线不得回归
	local tsv; tsv=$(find "$B_OUT" -name '*.tsv' 2>/dev/null | head -1)
	if [ -n "$tsv" ]; then
		local n; n=$(($(wc -l <"$tsv") - 1))
		[ "$n" -ge 5 ] && ok "B3 矩阵 $n 枚（≥5，含 sample_unity）" || fail "B3 矩阵 $n 枚（<5）"
		grep -qsE 'sample_unity' "$tsv" && ok "B3 矩阵含 sample_unity 行" || fail "B3 矩阵缺 sample_unity"
		local ap
		for ap in demo_app gles3jni sample_sdl2_app ndk_sample_endless_tunnel; do
			grep -qsE "^$ap.*ran_ok" "$tsv" || fail "B3 回归：$ap 不再 ran_ok"
		done
	else
		fail "B3 缺矩阵 tsv（$B_OUT/**/*.tsv）"
	fi
	# B4 前进或定因二选一
	if grep -qE 'sample_unity.*(5-window|ran_ok)' "$f" 2>/dev/null; then
		ok "B4 sample_unity 已前进"
	elif grep -qE '(atl|bionic_vk|libvulkan)[A-Za-z0-9_./-]*\.(c|cc|cpp|h|rs)[: ]+[0-9]+' "$f"; then
		ok "B4 给出 ATL 源码 file:line 级定因"
	else
		fail "B4 既未前进也无源码 file:line 定因"
	fi
	# B5 :0 隔离不削弱
	grep -q 'env -u WAYLAND_DISPLAY' scripts/atl-run.sh 2>/dev/null && ok "B5 atl-run.sh 的 :0 隔离断言在位" || fail "B5 缺 :0 隔离断言"
	local stub; stub=$(mktemp); printf '# stub\n' >"$stub"
	if b_check_report "$stub" >/dev/null 2>&1; then fail "X 阴性对照：桩报告竟然通过"; else ok "X 阴性对照：桩报告判红"; fi
	rm -f "$stub"
}

# ================= lane c：精简第二轮（文档层） =================
C_REPORT=reports/trim2-20261205.md
C_TSV=versions/trim2-20261205.tsv
C_ROLLBACK=scripts/trim2-20261205-rollback.sh
C_ARCHIVE="$HOME/elden-cache/trim2/20261205"
C_PITFALLS_ROWS=469   # 第十八轮后现查值（gate 内现算优先，见 S1）
c_check_report() {
	local f=$1
	ne_bytes "$f" 1800 || return 1
	has_all "$f" "TASKS/sessions 孤儿" 'TASKS/sessions' || return 1
	has_all "$f" "PITFALLS 索引" 'PITFALLS/README\.md' || return 1
	has_all "$f" "reports 合并" 'reports/' || return 1
	has_all "$f" "前后读数" '前后|before|after' || return 1
	has_all "$f" "回滚" '回滚' || return 1
	has_all "$f" "门读数" 'check-doctor|check-doc-assets|docs-health' || return 1
	has_all "$f" "本轮时间戳" '2026-12-0[56]' || return 1
	return 0
}
c_check_tsv() {
	local f=$1 bad=0 n=0 p b s m ap ab
	[ -s "$f" ] || { echo "missing/empty: $f"; return 1; }
	while IFS=$'\t' read -r p b s m; do
		case "$p" in ''|\#*) continue ;; esac
		n=$((n+1)); ap="$C_ARCHIVE/$p"
		[ -e "$ap" ] || { echo "  归档件缺失: $p"; bad=1; continue; }
		if [ -d "$ap" ]; then ab=$(du -sb "$ap" | cut -f1); else ab=$(stat -c %s "$ap"); fi
		[ "$ab" = "$b" ] || { echo "  字节不符: $p tsv=$b 实=$ab"; bad=1; }
	done <"$f"
	[ "$n" -ge 3 ] || { echo "tsv 只有 $n 行（<3）"; return 1; }
	[ "$bad" = 0 ] || return 1
	echo "  tsv $n 行全部吻合"
	return 0
}
lane_c() {
	echo "== lane c =="
	local f=$C_REPORT
	if c_check_report "$f"; then ok "C1 报告契约（sessions/PITFALLS/reports/前后/回滚/门）"; else fail "C1 $(c_check_report "$f" | tail -1)"; fi
	if c_check_tsv "$C_TSV" >/tmp/gate19-c.tsv.log 2>&1; then ok "C2 $(tail -1 /tmp/gate19-c.tsv.log | sed 's/^ *//')"; else fail "C2 $(tail -1 /tmp/gate19-c.tsv.log | sed 's/^ *//')"; fi
	[ -f "$C_ROLLBACK" ] && bash -n "$C_ROLLBACK" && ok "C3 回滚脚本 bash -n" || fail "C3 缺回滚脚本或语法错"
	# S1 台账行数不得减少（现算，写死值只作下限）
	local rows; rows=$(grep -c '^| [0-9]' PITFALLS/README.md 2>/dev/null); rows=${rows:-0}
	[ "$rows" -ge "$C_PITFALLS_ROWS" ] && ok "S1 PITFALLS 台账行 $rows（≥$C_PITFALLS_ROWS，未减）" || fail "S1 PITFALLS 台账行掉到 $rows（<$C_PITFALLS_ROWS）"
	# S2 索引行 ≤800 B（doctor §8 同判据）
	local long; long=$(awk 'length($0)>800 && /^\| [0-9]/ {c++} END{print c+0}' PITFALLS/README.md)
	[ "$long" = 0 ] && ok "S2 索引行无 >800 B" || fail "S2 有 $long 行 >800 B"
	# S3 三条门真跑
	timeout -k 5 240 bash scripts/check-progress-counts.sh --selftest >/tmp/gate19-c-cpc.log 2>&1 \
		&& ok "S3 check-progress-counts --selftest rc=0" || fail "S3 check-progress-counts rc≠0"
	timeout -k 5 300 bash scripts/check-doc-assets.sh >/tmp/gate19-c-cda.log 2>&1 \
		&& ok "S3 check-doc-assets rc=0" || fail "S3 check-doc-assets rc≠0"
	timeout -k 10 900 bash scripts/check-doctor.sh >/tmp/gate19-c-doc.log 2>&1 \
		&& ok "S3 check-doctor rc=0" || fail "S3 check-doctor rc≠0（见 /tmp/gate19-c-doc.log）"
	# X 阴性对照：桩 + 伪造 tsv 行
	local stub; stub=$(mktemp); printf '# stub\n' >"$stub"
	if c_check_report "$stub" >/dev/null 2>&1; then fail "X 阴性对照：桩报告竟然通过"; else ok "X 阴性对照：桩报告判红"; fi
	rm -f "$stub"
	local ft; ft=$(mktemp); printf 'TASKS/sessions/definitely-not-here.md\t12\t00\t0\n' >"$ft"
	if c_check_tsv "$ft" >/dev/null 2>&1; then fail "X 阴性对照：伪造 tsv 行竟然通过"; else ok "X 阴性对照：伪造 tsv 行判红"; fi
	rm -f "$ft"
}

# ================= lane d：上游 12-09 批次备料（只读） =================
D_REPORT=reports/upstream-batch-20261209-20261205.md
d_check_report() {
	local f=$1
	ne_bytes "$f" 2500 || return 1
	has_all "$f" "A2/P3/pas/camss" 'battmgr|A2' || return 1
	has_all "$f" "P3" 'gamma|P3' || return 1
	has_all "$f" "pas" 'q6v5_pas|dtbfw' || return 1
	has_all "$f" "DTS" 'elden|M3-DTS' || return 1
	has_all "$f" "到期日" '12-09|12-10|12-14' || return 1
	has_all "$f" "动作清单" 'ping|不动作|判废' || return 1
	has_all "$f" "外发声明" '不发|未发|只出草案' || return 1
	has_all "$f" "本轮时间戳" '2026-12-0[56]' || return 1
	return 0
}
lane_d() {
	echo "== lane d =="
	local f=$D_REPORT
	if d_check_report "$f"; then ok "D1 报告契约（六项/到期日/动作/不发声明）"; else fail "D1 $(d_check_report "$f" | tail -1)"; fi
	# D2 每条要有可核锚点：MID 与 patchwork/lore 命令
	# MID 形状不止一种：git send-email = <epoch.pid-N-…>，ping/回信 = <epoch.rand.rand@…>，b4 = <…b4-ty>
	local mids; mids=$(grep -oE '<[0-9]{8,}\.[0-9]+[0-9.]*(-[0-9]+)?[^>]*@[^>]*>' "$f" 2>/dev/null | wc -l); mids=${mids:-0}
	[ "$mids" -ge 3 ] && ok "D2 报告含 $mids 个 MID（≥3）" || fail "D2 MID 只 $mids 个（<3）"
	grep -qE 'patchwork|/api/1\.2|lore\.kernel\.org' "$f" && ok "D2 含现查命令/接口" || fail "D2 缺 patchwork/lore 现查证据"
	# D3 静默天数必须是数字
	local days; days=$(grep -oE '静默[^0-9]{0,6}[0-9]+(\.[0-9]+)? *天' "$f" | wc -l); days=${days:-0}
	[ "$days" -ge 3 ] && ok "D3 有 $days 处「静默 N 天」数字（≥3）" || fail "D3 静默天数只 $days 处（<3）"
	# D4 外发零动作：报告必须明说没发
	grep -qE '不发|未发|只出草案' "$f" && ok "D4 有「不发」声明" || fail "D4 缺不发声明"
	local stub; stub=$(mktemp); printf '# stub\n' >"$stub"
	if d_check_report "$stub" >/dev/null 2>&1; then fail "X 阴性对照：桩报告竟然通过"; else ok "X 阴性对照：桩报告判红"; fi
	rm -f "$stub"
}
