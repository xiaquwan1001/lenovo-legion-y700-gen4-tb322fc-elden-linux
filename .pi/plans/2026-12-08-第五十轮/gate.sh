#!/bin/bash
# 第五十轮 gate（2026-12-08）：a=ATL GL 判据噪声 / b=jsoncpp 缺口 / c=limbus hosts 内容面 / d=通信 lane。
set -u
REPO=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../../.." && pwd)
cd "$REPO" || exit 2
rc=0
say() { printf '\n=== %s\n' "$*"; }
ok()  { printf '  [ok]   %s\n' "$*"; }
bad() { printf '  [FAIL] %s\n' "$*"; rc=1; }

A_REPORT=reports/atl-gl-noise-r50-20261208.md
A_OUT=out/atl-gl-noise-r50-20261208
B_REPORT=reports/atl-jsoncpp-r50-20261208.md
B_OUT=out/atl-jsoncpp-r50-20261208
C_REPORT=reports/limbus-hosts-r50-20261208.md
C_OUT=out/limbus-hosts-r50-20261208
D_REPORT=reports/comm-lane-r50-20261208.md

lane_a() {
  say "lane a: ATL GL 判据噪声（eglGetError 子串 + GSK 自打行）"
  [ -s "$A_REPORT" ] && ok "A1 报告在盘" || { bad "A1 缺报告 $A_REPORT"; return; }
  # 两个脚本必须同步：同一 NEG 样本两边都不许再算 gl
  local s1 s2
  s1=$(grep -c 'eglGetError' scripts/atl-run.sh 2>/dev/null || echo 0)
  s2=$(grep -c 'eglGetError' scripts/atl-sandbox.sh 2>/dev/null || echo 0)
  [ "$s1" -ge 1 ] && [ "$s2" -ge 1 ] && ok "A2 两脚本都处理了 eglGetError（run=$s1 sandbox=$s2）" || bad "A2 两脚本未同步处理 eglGetError（run=$s1 sandbox=$s2）"
  bash -n scripts/atl-run.sh && bash -n scripts/atl-sandbox.sh && ok "A3 两脚本语法 rc=0" || bad "A3 脚本语法错"
  grep -q '自检\|self-test\|SELFTEST' "$A_REPORT" && ok "A4 报告含自检读数" || bad "A4 缺自检读数"
  for k in NEG POS; do grep -q "$k" "$A_REPORT" && ok "A5 自检含 $k 用例" || bad "A5 自检缺 $k 用例"; done
  local m="$A_OUT/matrix-after.tsv"
  if [ -s "$m" ]; then
    ok "A6 改后矩阵在盘"
    for apk in sample_sdl2_app Moonlight; do
      grep -q "$apk" "$m" && grep -- "$apk" "$m" | grep -q 'ran_ok' && ok "A7 $apk 改后归 ran_ok" || bad "A7 $apk 未归 ran_ok"
    done
    grep -q 'sample_unity_app' "$m" && grep -- 'sample_unity_app' "$m" | grep -q 'vulkan' && ok "A8 unity 仍 vulkan（没洗掉真失败）" || bad "A8 unity 读数变了"
    grep -q 'oculus' "$m" && grep -- 'oculus' "$m" | grep -q 'native_symbol' && ok "A9 oculus 仍 native_symbol" || bad "A9 oculus 读数变了"
  else
    bad "A6 缺改后矩阵 $m"
  fi
  [ -s "$A_OUT/matrix-before.tsv" ] && ok "A10 改前矩阵在盘（对照可查）" || bad "A10 缺改前矩阵"
}

lane_b() {
  say "lane b: jsoncpp 缺口"
  [ -s "$B_REPORT" ] && ok "B1 报告在盘" || { bad "B1 缺报告 $B_REPORT"; return; }
  for k in 三条路 回退; do grep -q "$k" "$B_REPORT" && ok "B2 报告含 '$k'" || bad "B2 报告缺 '$k'"; done
  grep -q 'wrap-repro' "$B_REPORT" && ok "B3 含 wrap-repro 对照" || bad "B3 缺 wrap-repro 对照"
  grep -qE 'oculus.*(ran_ok|native_symbol|gl |java_class)' "$B_REPORT" && ok "B4 含 oculus 改后阶段" || bad "B4 缺 oculus 改后阶段"
  grep -qE '缺项[^0-9]*[0-9]+|missing[^0-9]*[0-9]+' "$B_REPORT" && ok "B5 含缺项数字" || bad "B5 缺缺项数字"
  [ -d "$B_OUT" ] && ok "B6 证据目录在盘" || bad "B6 缺证据目录"
}

lane_c() {
  say "lane c: limbus /system/etc/hosts 内容面（只读）"
  [ -s "$C_REPORT" ] && ok "C1 报告在盘" || { bad "C1 缺报告 $C_REPORT"; return; }
  local n
  n=$(grep -cE '[0-9a-f]{64}' "$C_REPORT" 2>/dev/null || echo 0)
  [ "$n" -ge 2 ] && ok "C2 报告含两侧 sha256（$n 处）" || bad "C2 报告 sha256 不足（$n < 2）"
  grep -qE '零写盘|未写盘|未 launch|未launch' "$C_REPORT" && ok "C3 明写零写盘/未 launch" || bad "C3 缺零写声明"
  grep -qE '差异行|逐字节|diff' "$C_REPORT" && ok "C4 含逐字节/差异判据" || bad "C4 缺逐字节判据"
}

lane_d() {
  say "lane d: 通信 lane"
  [ -s "$D_REPORT" ] && ok "D1 报告在盘" || { bad "D1 缺报告"; return; }
  grep -qE 'INBOX' "$D_REPORT" && ok "D2 含 INBOX 读数" || bad "D2 缺 INBOX"
  grep -qE 'bot-review' "$D_REPORT" && ok "D3 含机器人评审复扫" || bad "D3 缺复扫"
  grep -qE 'Medium' "$D_REPORT" && ok "D4 含 Medium 判读" || bad "D4 缺 Medium 判读"
  grep -qE '未外发|不回复|零外发' "$D_REPORT" && ok "D5 明写零外发" || bad "D5 缺零外发声明"
}

LANES="a b c d"
SEL=()
case "${1:---all}" in
  --lane)
    [ $# -ge 2 ] || { echo "usage: $0 --lane a|b|c|d" >&2; exit 2; }
    case " $LANES " in *" $2 "*) SEL=("$2") ;; *) echo "usage: $0 --lane a|b|c|d（可选：$LANES）" >&2; exit 2 ;; esac ;;
  --all|"") SEL=($LANES) ;;
  --list) for l in $LANES; do echo "$l"; done; exit 0 ;;
  -h|--help) echo "usage: $0 [--lane a|b|c|d | --all | --list]"; exit 0 ;;
  *) echo "usage: $0 --lane a|b|c|d | --all | --list" >&2; exit 2 ;;
esac
for l in "${SEL[@]}"; do "lane_$l"; done
printf '\n== gate rc=%d\n' "$rc"
exit "$rc"
