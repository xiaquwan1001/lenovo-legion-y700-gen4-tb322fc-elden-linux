#!/bin/bash
set -u
REPO=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../../.." && pwd)
cd "$REPO" || exit 2
rc=0
say(){ printf '\n=== %s\n' "$*"; }; ok(){ printf '  [ok]   %s\n' "$*"; }; bad(){ printf '  [FAIL] %s\n' "$*"; rc=1; }
A_R=reports/aw86927-v5-segments-r58-20261208.md
B_R=reports/msg-style-rules-r58-20261208.md
P5=patches/upstream/aw86927-v5-prep-20261207/v5-0005-Input-aw86927-handle-the-AW8693X-play-and-boost-regi.patch
P6=patches/upstream/aw86927-v5-prep-20261207/v5-0006-Input-aw86927-stop-playback-over-suspend-close-and-s.patch
lane_a(){ say "lane a: aw86927 v5 段落压缩"
  [ -s "$A_R" ] && ok "A1 报告在盘" || { bad "A1 缺报告"; return; }
  local v5 v6
  v5=$(python3 scripts/msg-style-check.py "$P5" 2>&1 | grep -c 'VERDICT: GREEN')
  v6=$(python3 scripts/msg-style-check.py "$P6" 2>&1 | grep -c 'VERDICT: GREEN')
  [ "$v5" -ge 1 ] && ok "A2 v5-0005 GREEN" || bad "A2 v5-0005 仍非 GREEN"
  [ "$v6" -ge 1 ] && ok "A3 v5-0006 GREEN" || bad "A3 v5-0006 仍非 GREEN"
  grep -q 'BRK_BST_MD' "$P5" && ok "A4 v5-0005 寄存器事实仍在" || bad "A4 寄存器事实丢了"
  grep -qE 'close\(\)|restart' "$P6" && ok "A5 v5-0006 后果说明仍在" || bad "A5 后果说明丢了"
  ls out/konrad-p1-r58/*.patch >/dev/null 2>&1 && ok "A6 备份在盘" || bad "A6 缺备份"
  grep -qE '零外发|未发' "$A_R" && ok "A7 明写零外发" || bad "A7 缺零外发声明"
}
lane_b(){ say "lane b: R1/R3/R5 规则化"
  [ -s "$B_R" ] && ok "B1 报告在盘" || { bad "B1 缺报告"; return; }
  python3 -c "import ast;ast.parse(open('scripts/msg-style-check.py').read())" && ok "B2 语法 OK" || bad "B2 语法错"
  for r in R1 R3 R5; do grep -q "$r" scripts/msg-style-check.py && ok "B3 规则 $r 已实现" || bad "B3 缺规则 $r"; done
  grep -qE 'NEG|阴性对照' "$B_R" && ok "B4 含阴性对照" || bad "B4 缺阴性对照"
  grep -qE '不改.*BLOCK|BLOCK.*不变|warn 级' "$B_R" && ok "B5 明写不变 BLOCK 语义" || bad "B5 缺语义声明"
}
LANES="a b"; SEL=()
case "${1:---all}" in
  --lane) [ $# -ge 2 ] || { echo "usage: $0 --lane a|b" >&2; exit 2; }; case " $LANES " in *" $2 "*) SEL=("$2");; *) echo "usage: $0 --lane a|b" >&2; exit 2;; esac;;
  --all|"") SEL=($LANES) ;;
  --list) for l in $LANES; do echo $l; done; exit 0 ;;
  -h|--help) echo "usage: $0 [--lane a|b | --all]"; exit 0 ;;
  *) echo "usage: $0 --lane a|b | --all" >&2; exit 2 ;;
esac
for l in "${SEL[@]}"; do "lane_$l"; done
printf '\n== gate rc=%d\n' "$rc"; exit "$rc"
