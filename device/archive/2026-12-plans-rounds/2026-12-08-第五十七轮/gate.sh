#!/bin/bash
set -u
REPO=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../../.." && pwd)
cd "$REPO" || exit 2
rc=0
say(){ printf '\n=== %s\n' "$*"; }; ok(){ printf '  [ok]   %s\n' "$*"; }; bad(){ printf '  [FAIL] %s\n' "$*"; rc=1; }
R=reports/konrad-style-p1-apply-r57-20261208.md
W=patches/upstream/wcn7861-bt-v5-prep-20261208/0001-dt-bindings-bluetooth-qcom-wcn7850-bt-add-WCN7861-fallback.patch
A5=patches/upstream/aw86927-v5-prep-20261207/v5-0005-Input-aw86927-handle-the-AW8693X-play-and-boost-regi.patch
A6=patches/upstream/aw86927-v5-prep-20261207/v5-0006-Input-aw86927-stop-playback-over-suspend-close-and-s.patch
lane_a(){ say "lane a: P1 三处（#4/#5/#6）"
  [ -s "$R" ] && ok "A1 报告在盘" || { bad "A1 缺报告"; return; }
  for f in "$W" "$A5" "$A6"; do [ -s "$f" ] && ok "A2 件在盘 $(basename "$f" | cut -c1-24)" || bad "A2 缺 $f"; done
  grep -qF 'btqca.c prepends the directory prefix' "$W" && bad "A3 wcn 仍解释 btqca.c 内幕" || ok "A3 wcn 已删跨文件内幕句"
  grep -qE '寄存器|register' "$A5" && ok "A4 aw86927-0005 仍保留寄存器事实" || bad "A4 寄存器事实被删光（过度）"
  grep -qE 'msg-style|GREEN' "$R" && ok "A5 含风格门读数" || bad "A5 缺风格门读数"
  ls out/konrad-p1-r57/*.patch >/dev/null 2>&1 && ok "A6 备份在盘" || bad "A6 缺备份"
  grep -qE '零外发|未发|不外发' "$R" && ok "A7 明写零外发" || bad "A7 缺零外发声明"
  grep -qE 'dry-run|dry_run' "$R" && ok "A8 含 dry-run 读数" || bad "A8 缺 dry-run 读数"
}
LANES="a"; SEL=()
case "${1:---all}" in
  --lane) [ $# -ge 2 ] || { echo "usage: $0 --lane a" >&2; exit 2; }; [ "$2" = a ] && SEL=(a) || { echo "usage: $0 --lane a" >&2; exit 2; };;
  --all|"") SEL=(a) ;;
  --list) echo a; exit 0 ;;
  -h|--help) echo "usage: $0 [--lane a | --all]"; exit 0 ;;
  *) echo "usage: $0 --lane a | --all" >&2; exit 2 ;;
esac
for l in "${SEL[@]}"; do "lane_$l"; done
printf '\n== gate rc=%d\n' "$rc"; exit "$rc"
