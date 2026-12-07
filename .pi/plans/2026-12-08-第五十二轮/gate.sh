#!/bin/bash
# 第五十二轮 gate（2026-12-08）：a=H20 回帖稿 / b=droidloom#100 评估。两 lane 均零外发。
set -u
REPO=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../../.." && pwd)
cd "$REPO" || exit 2
rc=0
say() { printf '\n=== %s\n' "$*"; }
ok()  { printf '  [ok]   %s\n' "$*"; }
bad() { printf '  [FAIL] %s\n' "$*"; rc=1; }

A_REPORT=reports/h20-phosh-1165-draft-r52-20261208.md
A_DRAFT=out/gitlab-20261208-r52/comment-1165-draft.body.md
B_REPORT=reports/droidloom-100-assess-r52-20261208.md

lane_a() {
  say "lane a: H20 回帖稿（phosh#1165）"
  [ -s "$A_REPORT" ] && ok "A1 报告在盘" || { bad "A1 缺报告 $A_REPORT"; return; }
  if [ -s "$A_DRAFT" ]; then
    ok "A2 稿在盘 $A_DRAFT"
    local chars; chars=$(wc -m < "$A_DRAFT")
    ok "A3 稿长 $chars 字符"
    [ "$chars" -le 6000 ] && ok "A4 长度在硬线内（≤6000）" || bad "A4 稿过长（$chars > 6000）"
    grep -qE 'orientation-lock|orientation_lock' "$A_DRAFT" && ok "A5 稿里点名 orientation-lock（第一问正面回答）" || bad "A5 稿里没点名 orientation-lock"
    grep -qiE 'coding agent|LLM|AI' "$A_DRAFT" && ok "A6 稿里有 AI 协作披露" || bad "A6 缺 AI 披露"
  else
    bad "A2 缺稿 $A_DRAFT"
  fi
  grep -qE '待放行|未发|不放行就不发' "$A_REPORT" && ok "A7 明写未发/待放行" || bad "A7 缺未发声明"
  grep -qE '2959358|note' "$A_REPORT" && ok "A8 报告引用了 guidog 的 note id" || bad "A8 缺 note id"
  grep -qE '!2018|merge_requests/2018' "$A_REPORT" && ok "A9 报告引用了 !2018" || bad "A9 缺 !2018 指针"
}

lane_b() {
  say "lane b: droidloom#100 评估"
  [ -s "$B_REPORT" ] && ok "B1 报告在盘" || { bad "B1 缺报告 $B_REPORT"; return; }
  grep -qE '#100' "$B_REPORT" && ok "B2 引用 issue #100" || bad "B2 缺 #100"
  grep -qE 'a830|0x44050001' "$B_REPORT" && ok "B3 落地到我方 GPU 现态（a830/chip id）" || bad "B3 未落我方现态"
  grep -qE '影响[^。]{0,12}(有|无|未知)' "$B_REPORT" && ok "B4 给了影响判词" || bad "B4 缺影响判词"
  grep -qE '未发|零外发' "$B_REPORT" && ok "B5 明写未发" || bad "B5 缺未发声明"
  if [ -s out/gitlab-20261208-r52/droidloom-100-draft.md ]; then ok "B6 若需跟进的稿在盘"; fi
}

LANES="a b"
SEL=()
case "${1:---all}" in
  --lane)
    [ $# -ge 2 ] || { echo "usage: $0 --lane a|b" >&2; exit 2; }
    case " $LANES " in *" $2 "*) SEL=("$2") ;; *) echo "usage: $0 --lane a|b" >&2; exit 2 ;; esac ;;
  --all|"") SEL=($LANES) ;;
  --list) for l in $LANES; do echo "$l"; done; exit 0 ;;
  -h|--help) echo "usage: $0 [--lane a|b | --all | --list]"; exit 0 ;;
  *) echo "usage: $0 --lane a|b | --all | --list" >&2; exit 2 ;;
esac
for l in "${SEL[@]}"; do "lane_$l"; done
printf '\n== gate rc=%d\n' "$rc"
exit "$rc"
