#!/bin/bash
# 第六十一轮 gate。用法：gate.sh [--lane g|h|i | --all | --list]
set -u
REPO=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../../.." && pwd); cd "$REPO" || exit 2
rc=0; say(){ printf '\n=== %s\n' "$*"; }; ok(){ printf '  [ok]   %s\n' "$*"; }; bad(){ printf '  [FAIL] %s\n' "$*"; rc=1; }
GR=reports/t82-dwc3-upstream-r61-20261208.md
HR=reports/t86-reset-optional-r61-20261208.md
IR=reports/msg-style-r246-r61-20261208.md
lane_g(){ say "lane g: dwc3 5 条差集上游化备料"
  [ -s "$GR" ] && ok "G1 报告在盘" || { bad "G1 缺报告"; return; }
  grep -qE 'qcom,snps-dwc3|unevaluatedProperties' "$GR" && ok "G2 点名 schema 机制" || bad "G2 缺机制"
  n=$(grep -cE '^\| *[0-9]+ ' "$GR"); [ "$n" -ge 5 ] && ok "G3 逐条结论 $n ≥5" || bad "G3 逐条结论不足（$n）"
  grep -qE '不投递|未投' "$GR" && ok "G4 明写不投递" || bad "G4 缺不投递声明"
  ls patches/upstream/dwc3-dt-*/ >/dev/null 2>&1 && ok "G5 补丁目录在盘" || bad "G5 无补丁目录"
}
lane_h(){ say "lane h: T86 reset-gpios 可选化"
  [ -s "$HR" ] && ok "H1 报告在盘" || { bad "H1 缺报告"; return; }
  ls patches/upstream/nt36536-*/ >/dev/null 2>&1 && ok "H2 补丁目录在盘" || bad "H2 无补丁目录"
  grep -qE 'evtest|probe' "$HR" && ok "H3 有上机判据" || bad "H3 无上机判据"
  grep -qE '不投递|未投' "$HR" && ok "H4 明写不投递" || bad "H4 缺不投递声明"
  grep -qE 'W=1|Werror|-Werror' "$HR" && ok "H5 有编译判据" || bad "H5 无编译判据"
}
lane_i(){ say "lane i: R2/R4/R6 规则化"
  [ -s "$IR" ] && ok "I1 报告在盘" || { bad "I1 缺报告"; return; }
  python3 -c "import ast;ast.parse(open('scripts/msg-style-check.py').read())" && ok "I2 语法 OK" || bad "I2 语法错"
  for r in R2 R4 R6; do grep -q "$r" scripts/msg-style-check.py && ok "I3 规则 $r 已实现" || bad "I3 缺规则 $r"; done
  timeout -k 10 180 python3 scripts/msg-style-check.py --selftest >/tmp/r61-i-selftest.log 2>&1 && ok "I4 selftest 全绿" || bad "I4 selftest 红（/tmp/r61-i-selftest.log）"
  grep -qE 'RED 集合|RED 集合相同|baseline' "$IR" && ok "I5 有全量双跑比对" || bad "I5 无双跑比对"
}
LANES="g h i"; SEL=()
case "${1:---all}" in
  --lane) [ $# -ge 2 ] || { echo "usage: $0 --lane g|h|i" >&2; exit 2; }
          case " $LANES " in *" $2 "*) SEL=("$2");; *) echo "usage: $0 --lane g|h|i" >&2; exit 2;; esac;;
  --all|"") SEL=($LANES);; --list) for l in $LANES; do echo $l; done; exit 0;;
  -h|--help) echo "usage: $0 [--lane g|h|i | --all]"; exit 0;;
  *) echo "usage: $0 --lane g|h|i | --all" >&2; exit 2;;
esac
for l in "${SEL[@]}"; do "lane_$l"; done
printf '\n== gate rc=%d\n' "$rc"; exit "$rc"
