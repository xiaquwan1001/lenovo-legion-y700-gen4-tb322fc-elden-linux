#!/bin/bash
# 第五十四轮 gate（2026-12-08）：a=H20 稿 v2（补 AOSP 旋转建议先例）/ b=H9 稿新鲜度复核。
set -u
REPO=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../../.." && pwd)
cd "$REPO" || exit 2
rc=0
say() { printf '\n=== %s\n' "$*"; }
ok()  { printf '  [ok]   %s\n' "$*"; }
bad() { printf '  [FAIL] %s\n' "$*"; rc=1; }

A_BODY=out/gitlab-20261208-r52/comment-1165-draft.body.md
A_REPORT=reports/h20-phosh-1165-draft-r54-20261208.md
B_REPORT=reports/h9-qcom-61-freshness-r54-20261208.md

lane_a() {
  say "lane a: H20 稿 v2（AOSP 旋转建议先例）"
  [ -s "$A_REPORT" ] && ok "A1 报告在盘" || { bad "A1 缺报告 $A_REPORT"; return; }
  [ -s "$A_BODY" ] && ok "A2 稿在盘" || { bad "A2 缺稿 $A_BODY"; return; }
  local n; n=$(wc -m < "$A_BODY")
  ok "A3 稿长 $n 字符"
  [ "$n" -le 2500 ] && ok "A4 长度 ≤2500" || bad "A4 稿过长（$n）"
  grep -qE 'android\.googlesource\.com|frameworks/base|DisplayRotation|RotationPolicy|RotateSuggestionButton' "$A_BODY" && ok "A5 稿含 AOSP 出处" || bad "A5 稿缺 AOSP 出处"
  grep -qE 'orientation-lock|orientation_lock' "$A_BODY" && ok "A6 仍答 orientation-lock 那一问" || bad "A6 丢了第一问的回答"
  grep -qiE 'coding agent|LLM|AI' "$A_BODY" && ok "A7 仍有 AI 披露" || bad "A7 缺 AI 披露"
  grep -qE 'claim_or_release_accelerometer|match_orientation|RotationSuggestion' "$A_BODY" && ok "A8 自有 !2018 证据仍在" || bad "A8 自有证据丢了"
  grep -qE '未发|待放行' "$A_REPORT" && ok "A9 明写未发" || bad "A9 缺未发声明"
}

lane_b() {
  say "lane b: H9 稿新鲜度复核"
  [ -s "$B_REPORT" ] && ok "B1 报告在盘" || { bad "B1 缺报告 $B_REPORT"; return; }
  local rows; rows=$(grep -c '^|' "$B_REPORT" 2>/dev/null || echo 0)
  [ "$rows" -ge 8 ] && ok "B2 逐条表行数 $rows（≥8）" || bad "B2 逐条表不足（$rows）"
  for k in 一致 漂移 不可核; do grep -q "$k" "$B_REPORT" && ok "B3 含判定词 '$k'" || bad "B3 缺判定词 '$k'"; done
  grep -qE 'go|go 我就' "$B_REPORT" && ok "B4 含「回 go 就做什么」" || bad "B4 缺 go 分支说明"
  grep -qE '未发|只读|不改稿' "$B_REPORT" && ok "B5 明写未发/只读" || bad "B5 缺未发声明"
  grep -qE '2026-12-08T03:18|到点|窗口' "$B_REPORT" && ok "B6 含到点/窗口口径" || bad "B6 缺到点口径"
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
