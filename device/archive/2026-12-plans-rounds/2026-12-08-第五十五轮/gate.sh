#!/bin/bash
# 第五十五轮 gate（2026-12-08）：a=Konrad 回信稿+啰嗦注释清单 / b=两处口径修。
set -u
REPO=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../../.." && pwd)
cd "$REPO" || exit 2
rc=0
say() { printf '\n=== %s\n' "$*"; }
ok()  { printf '  [ok]   %s\n' "$*"; }
bad() { printf '  [FAIL] %s\n' "$*"; rc=1; }
A_REPORT=reports/konrad-style-feedback-r55-20261208.md
A_DRAFT=out/mail-20261208-r55/konrad-style-reply-draft.md
B_REPORT=reports/comm-monitor-bot-count-fix-r55-20261208.md

lane_a() {
  say "lane a: Konrad 回信稿 + chatty comments 自查"
  [ -s "$A_REPORT" ] && ok "A1 报告在盘" || { bad "A1 缺报告"; return; }
  if [ -s "$A_DRAFT" ]; then
    ok "A2 回信稿在盘"
    local n; n=$(wc -m < "$A_DRAFT"); ok "A3 稿长 $n 字符"
    [ "$n" -le 900 ] && ok "A4 ≤900 字符" || bad "A4 稿过长（$n）"
    grep -qiE 'coding agent|LLM|AI' "$A_DRAFT" && ok "A5 含 AI 披露" || bad "A5 缺 AI 披露"
  else bad "A2 缺回信稿 $A_DRAFT"; fi
  local rows; rows=$(grep -cE '^[|*-].*:[0-9]+' "$A_REPORT" 2>/dev/null || echo 0)
  [ "$rows" -ge 6 ] && ok "A6 自查清单 ≥6 条（$rows）" || bad "A6 清单不足（$rows）"
  grep -qE '未发|不外发|零外发' "$A_REPORT" && ok "A7 明写未发" || bad "A7 缺未发声明"
}

lane_b() {
  say "lane b: 两处口径修（comm-monitor / bot-review 计数）"
  [ -s "$B_REPORT" ] && ok "B1 报告在盘" || { bad "B1 缺报告"; return; }
  bash -n scripts/comm-monitor.py 2>/dev/null || python3 -c "import ast,sys;ast.parse(open('scripts/comm-monitor.py').read())" 2>/dev/null && ok "B2 comm-monitor 语法 OK" || bad "B2 comm-monitor 语法错"
  python3 -c "import ast;ast.parse(open('scripts/bot-review-check.py').read())" 2>/dev/null && ok "B3 bot-review 语法 OK" || bad "B3 bot-review 语法错"
  grep -qE 'NEG|阴性对照' "$B_REPORT" && ok "B4 含阴性对照" || bad "B4 缺阴性对照"
  grep -qE 'selftest|self-test' "$B_REPORT" && ok "B5 含自检读数" || bad "B5 缺自检读数"
}

LANES="a b"; SEL=()
case "${1:---all}" in
  --lane) [ $# -ge 2 ] || { echo "usage: $0 --lane a|b" >&2; exit 2; }
    case " $LANES " in *" $2 "*) SEL=("$2") ;; *) echo "usage: $0 --lane a|b" >&2; exit 2 ;; esac ;;
  --all|"") SEL=($LANES) ;;
  --list) for l in $LANES; do echo "$l"; done; exit 0 ;;
  -h|--help) echo "usage: $0 [--lane a|b | --all | --list]"; exit 0 ;;
  *) echo "usage: $0 --lane a|b | --all | --list" >&2; exit 2 ;;
esac
for l in "${SEL[@]}"; do "lane_$l"; done
printf '\n== gate rc=%d\n' "$rc"
exit "$rc"
