#!/bin/bash
set -u
REPO=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../../.." && pwd)
cd "$REPO" || exit 2
rc=0
say(){ printf '\n=== %s\n' "$*"; }; ok(){ printf '  [ok]   %s\n' "$*"; }; bad(){ printf '  [FAIL] %s\n' "$*"; rc=1; }
R=reports/konrad-style-p0-apply-r56-20261208.md
E=patches/upstream/elden-dts-delta-v2-prep-20261206/0001-arm64-dts-qcom-sm8750-lenovo-elden-describe-camera-PM.patch
W=patches/upstream/wcn7861-bt-v5-prep-20261208/0001-dt-bindings-bluetooth-qcom-wcn7850-bt-add-WCN7861-fallback.patch
lane_a(){ say "lane a: P0 三处删改"
  [ -s "$R" ] && ok "A1 报告在盘" || { bad "A1 缺报告"; return; }
  [ -s "$E" ] && ok "A2 elden 补丁在盘" || bad "A2 缺 elden 补丁"
  [ -s "$W" ] && ok "A3 wcn7861 补丁在盘" || bad "A3 缺 wcn 补丁"
  grep -q 'dt_binding_check passes' "$W" && bad "A4 wcn 补丁仍有测试叙述句" || ok "A4 wcn 补丁已删测试叙述句"
  local n; n=$(grep -c 'Always-on input rail of the camera PMIC' "$E" 2>/dev/null); n=${n:-0}
  [ "$n" -eq 0 ] && ok "A5 elden 6 行注释块已压掉" || bad "A5 elden 注释块仍在"
  grep -qE 'msg-style|GREEN' "$R" && ok "A6 报告含风格门读数" || bad "A6 缺风格门读数"
  ls out/konrad-p0-r56/*.patch >/dev/null 2>&1 && ok "A7 备份在盘" || bad "A7 缺备份"
  grep -qE '零外发|未发|不外发' "$R" && ok "A8 明写零外发" || bad "A8 缺零外发声明"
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
