#!/usr/bin/env bash
# gate.sh — 第七十五轮（2026-12-11）逐 lane 门禁
# 用法：gate.sh --lane m|u|t | --all | --list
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

RPT=reports/mail-triage-20261211-b.md
PRD=out/audioreach-topology-pr-20261211
TRG=reports/aw88461-trigger-r75-20261211.md
TPLGSHA=c6fffdbc86fbc063d609ecbd8adddc232d07d246cbc00d15cfb466166b73eb42

lane_m() {
	echo "== lane m: 邮件复核 =="
	need_file "$RPT"
	need_grep "$RPT" '待回[=＝][0-9]+|零待回' "报告有数字判据行（待回=N）"
	need_grep "$RPT" '179695510556' "r74 Marco 回信 MID 有 lore 复核读数"
	need_grep "$RPT" '179695511008' "r74 Dmitry 回信 MID 有 lore 复核读数"
	if git diff --quiet -- out/mail-r74/ ; then ok "out/mail-r74/ 未被改动（历史记录只读）"; else bad "out/mail-r74/ 被改动"; fi
	if [ -d out/mail-r75 ]; then
		need_nogrep "$RPT" '已实发|--send' "lane m 未实发任何邮件（报告不得声称实发）"
	fi
}

lane_u() {
	echo "== lane u: TPLG PR 备料 =="
	need_file "$PRD/PR-BODY.md"
	need_file "$PRD/README.md"
	need_file "$PRD/BUILD-LOG.txt"
	need_grep "$PRD/PR-BODY.md" "$TPLGSHA" "PR 正文含重建二进制 sha256"
	need_grep "$PRD/BUILD-LOG.txt" "$TPLGSHA" "构建日志含重建二进制 sha256"
	need_grep "$PRD/BUILD-LOG.txt" '18236' "构建日志含字节数 18236"
	if [ -d "$PRD/repo" ]; then
		local m4="$PRD/repo/sm8750/SM8750-Lenovo-Y700-Gen4.m4"
		need_file "$m4"
		need_grep "$PRD/repo/CMakeLists.txt" 'SM8750-Lenovo-Y700-Gen4' "CMakeLists 的 TPLGS 有条目"
		# 相对分支基点 993a17d 判净增 1 行：工作区未提交或已 commit 成树尖都算（2026-12-11 复核修复：
		# 原写法比对 HEAD，PR 分支 commit 后必假红）
		local n; n=$(git -C "$PRD/repo" diff --numstat 993a17d -- CMakeLists.txt | awk '{print $1}')
		[ "${n:-0}" -eq 1 ] && ok "CMakeLists 相对 993a17d 净增 1 行" || bad "CMakeLists 净增 ${n:-0} 行（期望 1）"
	else bad "缺 $PRD/repo（clone 未落盘）"; fi
	if command -v git >/dev/null && [ -d "$PRD/repo" ]; then
		local head; head=$(git -C "$PRD/repo" rev-parse --short HEAD 2>/dev/null)
		[ -n "$head" ] && ok "本地分支 HEAD=$head" || bad "repo 无 HEAD"
	fi
}

lane_t() {
	echo "== lane t: aw88261 trigger 对表+上机 =="
	need_file "$TRG"
	# 八项各出现至少一次
	for k in PWDN I2S PLL AMPPD SYSST feedback unmute start; do
		grep -qi -- "$k" "$TRG" && ok "对表/读数含 $k" || bad "报告缺 $k"
	done
	need_grep "$TRG" 'aplay|speaker-test' "有播放命令的原始读数"
	need_grep "$TRG" '^\s*(结论|VERDICT)[：:]' "有明确结论行"
	need_grep "$TRG" '等价|增量补丁|判别力' "结论落在三种之一"
	if [ -d patches/upstream/aw88461-trigger-split-20261211 ]; then
		local n; n=$(ls -1 patches/upstream/aw88461-trigger-split-20261211/*.patch 2>/dev/null | wc -l)
		[ "$n" -ge 1 ] && ok "增量补丁草案 $n 枚在盘（未发）" || skip "补丁目录存在但无 patch（结论=不需拆分时可接受）"
		[ -f patches/upstream/aw88461-trigger-split-20261211/SENT.md ] && bad "草案目录出现 SENT.md（不该实发）" || ok "草案未实发（无 SENT.md）"
	else skip "无增量补丁目录（结论=等价 或 未需要时可接受）"; fi
}

case "${1:---all}" in
	--list) echo "m u t" ; exit 0 ;;
	--lane) case "${2:-}" in
		m) lane_m ;; u) lane_u ;; t) lane_t ;;
		*) echo "未知 lane：${2:-}（m|u|t）" >&2; exit 2 ;; esac ;;
	--all) lane_m; lane_u; lane_t ;;
	*) echo "用法：$0 --lane m|u|t | --all | --list" >&2; exit 2 ;;
esac
finish
