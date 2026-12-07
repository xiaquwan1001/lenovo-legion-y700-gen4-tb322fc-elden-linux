#!/bin/bash
# 第五十一轮 gate（2026-12-08）：a=ATL 覆盖面重基线 / b=通信+外部动作。
set -u
REPO=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../../.." && pwd)
cd "$REPO" || exit 2
rc=0
say() { printf '\n=== %s\n' "$*"; }
ok()  { printf '  [ok]   %s\n' "$*"; }
bad() { printf '  [FAIL] %s\n' "$*"; rc=1; }

A_REPORT=reports/atl-coverage-rebaseline-r51-20261208.md
A_OUT=out/atl-coverage-r51-20261208
B_REPORT=reports/comm-lane-r51-20261208.md

lane_a() {
  say "lane a: ATL 覆盖面重基线（修后全语料）"
  [ -s "$A_REPORT" ] && ok "A1 报告在盘" || { bad "A1 缺报告 $A_REPORT"; return; }
  local m="$A_OUT/matrix-r51.tsv"
  if [ -s "$m" ]; then
    ok "A2 新矩阵在盘"
    local rows; rows=$(grep -vc '^#' "$m")
    [ "$rows" -ge 12 ] && ok "A3 数据行 $rows（≥12）" || bad "A3 行数不足（$rows）"
    for c in apk stage attribution; do head -5 "$m" | grep -q "$c" && ok "A4 含列 $c" || bad "A4 缺列 $c"; done
  else
    bad "A2 缺新矩阵 $m"
  fi
  grep -qE '11 ?/ ?16' "$A_REPORT" && ok "A5 报告引用了 r49 旧值 11/16" || bad "A5 未引用 r49 旧值"
  grep -qE '#[0-9]{3}|865' "$A_REPORT" && ok "A6 报告把变化归因到 #865（或其它编号）" || bad "A6 缺归因编号"
  grep -q 'self-test\|selftest' "$A_REPORT" && ok "A7 含夹具自检读数" || bad "A7 缺自检读数"
  # 与 r49 的逐枚对照必须存在
  ls "$A_OUT" | grep -qE 'diff|对照|compare' && ok "A8 有逐枚对照件" || bad "A8 缺逐枚对照件"
}

lane_b() {
  say "lane b: 通信 + 外部动作"
  [ -s "$B_REPORT" ] && ok "B1 报告在盘" || { bad "B1 缺报告 $B_REPORT"; return; }
  grep -qE 'INBOX' "$B_REPORT" && ok "B2 含 INBOX 读数" || bad "B2 缺 INBOX"
  grep -q 'bot-review' "$B_REPORT" && ok "B3 含机器人评审复扫" || bad "B3 缺复扫"
  if grep -qE '外发 1|已发|Result: 250|comment posted|note ' "$B_REPORT"; then
    ok "B4 有外发记录（需人工看 SENT 报备）"
    grep -qE 'MID|note=|评论链接|网页链接' "$B_REPORT" && ok "B5 外发带可核标识" || bad "B5 外发缺 MID/链接"
  else
    grep -qE '零外发|本轮未发|未外发' "$B_REPORT" && ok "B4 明写零外发" || bad "B4 既未写外发也未写零外发"
  fi
  grep -qE 'rc=[0-9]|退出码' "$B_REPORT" && ok "B6 含复扫退出码" || bad "B6 缺退出码"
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
