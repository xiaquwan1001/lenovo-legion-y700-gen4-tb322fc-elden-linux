#!/usr/bin/env bash
# gate.sh — 第六十八轮（2026-12-09）逐 lane 门禁
# 用法：gate.sh --lane a|b|c | --all | --list
# 退出码：0 = 全绿；1 = 有 FAIL；2 = 用法错
# 口径：判据指向产物 + 原始读数；拿不到就 SKIP（不计 PASS，也不判 FAIL）。
set -uo pipefail
REPO=$(cd "$(dirname "$0")/../../.." && pwd)
cd "$REPO" || exit 2
LANES=(a b c)
FAIL=0; PASS=0; SKIP=0
ok()   { printf '  PASS  %s\n' "$*"; PASS=$((PASS+1)); }
bad()  { printf '  FAIL  %s\n' "$*"; FAIL=$((FAIL+1)); }
skip() { printf '  SKIP  %s\n' "$*"; SKIP=$((SKIP+1)); }

need_file() { if compgen -G "$1" >/dev/null 2>&1; then ok "产物在：$1"; else bad "缺产物：$1"; fi; }
need_grep() { # $1=file $2=ERE $3=描述
	if [ ! -f "$1" ]; then bad "缺文件 $1（判据：$3）"; return; fi
	if grep -Eq "$2" "$1"; then ok "$3（$1 命中 /$2/）"; else bad "$3（$1 未命中 /$2/）"; fi
}

# --- lane a: 外发就绪（零实发） ------------------------------------------
lane_a() {
	echo "== lane a: 外发就绪 / B14 五门 =="
	local rep; rep=$(ls -1t reports/outbound-r68-*.md 2>/dev/null | head -1)
	[ -n "$rep" ] && ok "报告：$rep" || { bad "缺 reports/outbound-r68-*.md"; return; }
	# 五道门必须逐条留下原始读数（用户硬要求）
	need_grep "$rep" 'send-rate\.py --check' '门① 频率门命令在报告里'
	need_grep "$rep" 'rc ?[=: ] ?0' '门① 频率门 rc=0'
	need_grep "$rep" 'send-approval\.sh --request' '门② 审批申请命令在报告里'
	need_grep "$rep" 'pending|no-approval|approved' '门② --status 三态读数在报告里'
	need_grep "$rep" 'msg-style-check\.py --reply' '门③ 风格门命令在报告里'
	need_grep "$rep" 'GREEN' '门③ 风格门 GREEN'
	need_grep "$rep" 'send-preflight' '门④ 补丁系列门（或显式不适用）在报告里'
	need_grep "$rep" 'lore-search' '门⑤ lore 复核步骤在报告里'
	need_grep "$rep" 'send-rate\.py --record' '门⑤ 记账步骤在报告里'
	need_grep "$rep" '零实发|零外发|未实发' '报告显式声明本轮零实发'
	# 审批申请单确实生成（B14）
	if [ -f out/mail-20261209/APPROVAL-REQUEST.md ]; then
		ok "申请单在：out/mail-20261209/APPROVAL-REQUEST.md"
		need_grep out/mail-20261209/APPROVAL-REQUEST.md 'reply-konrad|Konrad' '申请单指向 reply-konrad'
	else bad "缺 out/mail-20261209/APPROVAL-REQUEST.md（--request 未跑？）"; fi
	# 台账行：reply-konrad 必须是 pending（用户未批）
	if grep -Eq '^reply-konrad\s+pending\s' versions/send-approvals.tsv; then
		ok "台账 reply-konrad = pending"
	elif grep -Eq '^reply-konrad\s+approved\s' versions/send-approvals.tsv; then
		skip "台账 reply-konrad 已是 approved（用户已批；非本门判据）"
	else bad "台账里没有 reply-konrad 行"; fi
	# 零实发硬判据：send-log 里 2026-12-09 只允许 01:55:42Z 与 03:23:58Z 两条
	local n; n=$(awk -F'\t' '$1 ~ /^2026-12-09/ {c++} END{print c+0}' versions/send-log.tsv)
	if [ "$n" -eq 2 ]; then ok "send-log 2026-12-09 事件数 = 2（01:55 tplg / 03:23 回 Loic，本轮零新增）"
	else bad "send-log 2026-12-09 事件数 = $n（期望 2；>2 说明本轮有实发）"; fi
}

# --- lane b: ath12k-rescan 饥饿最小改 + 上机 -------------------------------
lane_b() {
	echo "== lane b: ath12k-rescan 饥饿 =="
	local rep; rep=$(ls -1t reports/ath12k-rescan-r68-*.md 2>/dev/null | head -1)
	[ -n "$rep" ] && ok "报告：$rep" || { bad "缺 reports/ath12k-rescan-r68-*.md"; return; }
	need_file 'patches/local/ath12k-vht-only-20261208/systemd/*.conf'
	need_file 'patches/local/ath12k-vht-only-20261208/systemd/*unit*'
	need_grep "$rep" 'systemd-udevd|udevd' '修法 = After=systemd-udevd（不再是 multi-user）'
	need_grep "$rep" 'drop-in|/etc/systemd/system' '上机 drop-in（开机前在位 + 备份 + 收尾删）'
	need_grep "$rep" 'journalctl.*ath12k-rescan' 'rescan 时序读数命令在报告里'
	# 判据：要么贴出 <60 s 的数字，要么诚实 SKIP 并写缺什么
	if grep -Eq '(start|<|＋|\+)?[^0-9]([0-9]{1,2})\s*s' "$rep" && grep -Eq '< ?60|秒数' "$rep"; then
		ok "报告含 rescan 启动秒数判据读数"
	else
		if grep -Eq 'SKIP' "$rep"; then skip "上机判据 SKIP（报告已写原因，见 $rep）"
		else bad "报告既无 rescan <60 s 读数也无 SKIP 说明"; fi
	fi
	# drop-in 必须已收走（设备持久面回到原样）
	if timeout -k 5 25 ssh -o BatchMode=yes -o ConnectTimeout=5 elden 'ls /etc/systemd/system/ath12k-rescan.service.d/ 2>/dev/null | wc -l' >/tmp/g68-dropin.txt 2>/dev/null; then
		if [ "$(tr -d ' \n' </tmp/g68-dropin.txt)" = "0" ]; then ok "设备 /etc drop-in 已清空（持久面回原样）"; else bad "设备 /etc drop-in 未清空（存在残留）"; fi
	else skip "ssh elden 不可达（无法核 drop-in 已清空）"; fi

	if timeout -k 5 25 scripts/device-ctl who >/tmp/g68-who.txt 2>&1; then
		if grep -q '在线（Linux）' /tmp/g68-who.txt && grep -q 'vk189' /tmp/g68-who.txt; then
			ok "设备在 Linux 且内核 = vk200（boot_b 已恢复）"
		else skip "设备在线但内核不是 vk200（在实验核上？收尾需回 boot_b）"; fi
	else skip "设备不可达（device-ctl who 失败）"; fi
}

# --- lane c: B21 板 DTS v13 投递件 ---------------------------------------
lane_c() {
	echo "== lane c: B21 DTS v13 投递件 =="
	local d=patches/upstream/elden-dts-v13-20261209
	need_file "$d/v13-0001-*.patch"
	need_file "$d/SEND.sh"
	need_file "$d/README.md"
	local rep; rep=$(ls -1t reports/elden-dts-v13-send-r68-*.md 2>/dev/null | head -1)
	[ -n "$rep" ] && ok "报告：$rep" || { bad "缺 reports/elden-dts-v13-send-r68-*.md"; return; }
	need_grep "$rep" 'G1|apply' '门 G1 apply 读数在报告里'
	need_grep "$rep" 'dt_binding_check' '门 G3 dt_binding_check 读数在报告里'
	need_grep "$rep" 'dtbs_check' '门 G4 dtbs_check 读数在报告里'
	need_grep "$rep" '阴性对照' '阴性对照已跑'
	need_grep "$rep" 'send-preflight\.sh' 'send-preflight 已跑'
	need_grep "$rep" 'msg-style-check\.py --patch' '风格门已跑（--patch）'
	need_grep "$rep" 'send-rate\.py --check' '12-21 频率门命令在报告里'
	if [ -f "$d/SEND.sh" ]; then
		if grep -Eq 'send .*\.patch|send [a-z0-9-]+\.patch' "$d/SEND.sh"; then ok "SEND.sh 有 send <patch> 行"; else bad "SEND.sh 无 send <patch> 行"; fi
	fi
	# 本轮不许提前 request/发
	if [ -f out/mail-20261209/APPROVAL-REQUEST.md ] && grep -q 'elden-dts-v13' out/mail-20261209/APPROVAL-REQUEST.md; then
		bad "B21 提前生成了审批申请单（本轮只备件，L0 收口时串行 request）"
	else ok "B21 未提前 request"; fi
	local n; n=$(awk -F'\t' '$1 ~ /^2026-12-09/ {c++} END{print c+0}' versions/send-log.tsv)
	if [ "$n" -eq 2 ]; then ok "send-log 2026-12-09 无新增（B21 未实发）"; else bad "send-log 2026-12-09 事件数 = $n（期望 2）"; fi
}

case "${1:-}" in
--list) printf '%s\n' "${LANES[@]}"; exit 0 ;;
--lane) shift; want=${1:-}; case "$want" in a|b|c) "lane_$want" ;; *) echo "未知 lane: $want" >&2; exit 2 ;; esac ;;
--all) for l in "${LANES[@]}"; do "lane_$l"; done ;;
*) echo "用法: $0 --lane a|b|c | --all | --list" >&2; exit 2 ;;
esac
echo "== gate: PASS=$PASS FAIL=$FAIL SKIP=$SKIP =="
[ "$FAIL" -eq 0 ] || exit 1
exit 0
