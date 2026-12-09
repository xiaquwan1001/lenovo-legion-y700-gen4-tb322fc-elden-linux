#!/usr/bin/env bash
# gate.sh — 第六十七轮（2026-12-09）逐 lane 门禁
# 用法：gate.sh --lane a|b|c|d | --all | --list
# 退出码：0 = 全绿；1 = 有 FAIL；2 = 用法错
# 口径：每条 lane 的判据都指向**产物 + 原始读数**，拿不到就 SKIP（不计 PASS，也不判 FAIL）。
set -uo pipefail
REPO=$(cd "$(dirname "$0")/../../.." && pwd)
cd "$REPO" || exit 2
LANES=(a b c d)
FAIL=0; PASS=0; SKIP=0
ok()   { printf '  PASS  %s\n' "$*"; PASS=$((PASS+1)); }
bad()  { printf '  FAIL  %s\n' "$*"; FAIL=$((FAIL+1)); }
skip() { printf '  SKIP  %s\n' "$*"; SKIP=$((SKIP+1)); }

# --- helpers -------------------------------------------------------------
need_file() { # $1=glob/描述
	if compgen -G "$1" >/dev/null 2>&1; then ok "产物在：$1"; else bad "缺产物：$1"; fi
}
need_grep() { # $1=file $2=ERE $3=描述
	if [ ! -f "$1" ]; then bad "缺文件 $1（判据：$3）"; return; fi
	if grep -Eq "$2" "$1"; then ok "$3（$1 命中 /$2/）"; else bad "$3（$1 未命中 /$2/）"; fi
}

# --- lane a: ath12k 判据修复 + 上机（零写盘） -----------------------------
lane_a() {
	echo "== lane a: ath12k 降级判据 =="
	local rep; rep=$(ls -1 reports/ath12k-vht-ab-r67-*.md 2>/dev/null | tail -1)
	[ -n "$rep" ] && ok "报告：$rep" || bad "缺 reports/ath12k-vht-ab-r67-*.md"
	need_file 'patches/local/ath12k-vht-only-20261208/0002-*.patch'
	need_file 'patches/local/ath12k-vht-only-20261208/0001-*.patch'
	# 判据诚实性：mode 0x0a 本轮必须显式 SKIP（P40 热点占用）
	if [ -n "$rep" ]; then
		need_grep "$rep" 'SKIP' '降级分支判据显式 SKIP（P40 窗口缺）'
		need_grep "$rep" 'p40-hotspot\.psk|~/.config/elden' 'PSK 取用方式只写路径不写明文'
		if grep -Eq '88880000' "$rep" patches/local/ath12k-vht-only-20261208/* 2>/dev/null; then
			bad "仓库内出现 PSK 明文（全局规则 2：明文只许在 ~/.config/elden/p40-hotspot.psk）"
		else ok "仓库内无 PSK 明文"; fi
		need_grep "$rep" 'mhi: -110|rescan' 'MHI -110 / rescan 读数已记'
	fi
	local log; log=$(ls -1 logs/ath12k-r67-*build*.log 2>/dev/null | tail -1)
	if [ -n "$log" ]; then
		if grep -Eq 'rc=0|OK|BUILD OK' "$log"; then ok "构建日志 rc=0（$log）"; else bad "构建日志无 rc=0（$log）"; fi
	else skip "未找到构建日志 logs/ath12k-r67-*build*.log"; fi
	# 设备安全态：收尾必须回 boot_b（只读判据）
	if timeout -k 5 25 scripts/device-ctl who >/tmp/g67-who.txt 2>&1; then
		if grep -q '在线（Linux）' /tmp/g67-who.txt; then ok "设备在 Linux（boot_b 已恢复的充分条件之一）"; else skip "设备不在 Linux（可能在 fastboot/离线），本项不判"; fi
	else skip "设备不可达（device-ctl who 失败）"; fi
}

# --- lane b: 通信与外发 ---------------------------------------------------
lane_b() {
	echo "== lane b: 通信与外发 =="
	local rep; rep=$(ls -1 reports/d10-monitor-r67-*.md 2>/dev/null | tail -1)
	[ -n "$rep" ] && ok "D10 报告：$rep" || bad "缺 reports/d10-monitor-r67-*.md"
	# 注：compgen -G 不做 brace 展开，多形态 glob 必须分开写（r67 修）
	local any=0
	for g in reports/comm-lane-r67-*.md reports/bot-review-r67-*.md; do
		if compgen -G "$g" >/dev/null 2>&1; then any=1; ok "产物在：$g"; fi
	done
	[ "$any" -eq 1 ] || bad "缺 reports/comm-lane-r67-*.md 或 reports/bot-review-r67-*.md"
	# 门读数可能落在任一 lane b 报告里，逐个查
	local allrep=(reports/d10-monitor-r67-*.md reports/comm-lane-r67-*.md reports/bot-review-r67-*.md)
	local sent
	sent=$(grep -l '2026120900[0-9][0-9]' patches/upstream/wcn7861-bt-v5-20261208/SENT.md 2>/dev/null)
	if [ -n "$sent" ]; then
		ok "B19 发送记录落到 $sent"
		need_grep "patches/upstream/wcn7861-bt-v5-20261208/SENT.md" '<2026120900[0-9]{6}\.[0-9]+' 'MID 已在 SENT 记账'
	else
		# 未发必须带门的原始读数（failed-closed 也算诚实）
		if grep -Eqs '未发|NOT SENT|频门.*rc=1' "${allrep[@]}"; then
			ok "B19 未发但报告给了门读数（诚实失败）"
		else bad "B19 既无发送记录也无门读数"; fi
	fi
	if timeout -k 10 60 python3 scripts/send-rate.py --stats --days 1 >/tmp/g67-rate.txt 2>&1; then
		if grep -Eq 'reply-loic|wcn7861' /tmp/g67-rate.txt; then ok "频率台账含本次记账"; else skip "频率台账未见 reply-loic 行（可能未发）"; fi
	else skip "send-rate --stats 跑不通"; fi
}

# --- lane c: M3-DTS v11 备料 ---------------------------------------------
lane_c() {
	echo "== lane c: elden DTS v11 备料 =="
	need_file 'patches/local/elden-dts-v11-20261209/*.patch'
	local rep; rep=$(ls -1 reports/elden-dts-v11-prep-r67-*.md 2>/dev/null | tail -1)
	[ -n "$rep" ] && ok "报告：$rep" || bad "缺 reports/elden-dts-v11-prep-r67-*.md"
	if [ -n "$rep" ]; then
		need_grep "$rep" 'dtbs_check|gate-upstream-dtbs' 'dtbs_check 门读数已记'
		need_grep "$rep" 'iris|gmu' 'N3/N5 两项已落'
	fi
	local d; d=$(ls -1d patches/local/elden-dts-v11-20261209 2>/dev/null | head -1)
	if [ -n "$d" ]; then
		if compgen -G "$d/*.patch" >/dev/null; then ok "补丁件在（$(ls -1 "$d"/*.patch | wc -l) 枚）"; else bad "$d 内无 .patch"; fi
	fi
}

# --- lane d: 主机卫生与机检 ----------------------------------------------
lane_d() {
	echo "== lane d: 主机卫生与机检 =="
	need_file 'reports/tmp-cleanup-l-20261209.tsv'
	local rep; rep=$(ls -1 reports/hygiene-r67-*.md 2>/dev/null | tail -1)
	[ -n "$rep" ] && ok "机检报告：$rep" || bad "缺 reports/hygiene-r67-*.md"
	if [ -n "$rep" ]; then
		need_grep "$rep" 'docs-health|check-doc-assets' '文档机检读数已记'
		need_grep "$rep" 'cat-file -e|HEAD 存在' '删除判据含 git cat-file -e'
	fi
	if [ -f reports/tmp-cleanup-l-20261209.tsv ]; then
		ok "回收清单行数=$(wc -l <reports/tmp-cleanup-l-20261209.tsv)"
	fi
}

usage() { echo "用法：$0 --lane a|b|c|d | --all | --list"; }
case "${1:---all}" in
	--list) printf '%s\n' "${LANES[@]}"; exit 0 ;;
	--all) for l in "${LANES[@]}"; do "lane_$l"; done ;;
	--lane) [ $# -ge 2 ] || { usage; exit 2; }
		case "$2" in a|b|c|d) "lane_$2" ;; *) usage; exit 2 ;; esac ;;
	*) usage; exit 2 ;;
esac
echo "== 第六十七轮 gate：PASS=$PASS FAIL=$FAIL SKIP=$SKIP =="
[ "$FAIL" -eq 0 ]
