#!/bin/bash
# 第五十三轮 gate（2026-12-08）：a=WCN7861 v5 备料 / b=通信 lane。
set -u
REPO=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../../.." && pwd)
cd "$REPO" || exit 2
rc=0
say() { printf '\n=== %s\n' "$*"; }
ok()  { printf '  [ok]   %s\n' "$*"; }
bad() { printf '  [FAIL] %s\n' "$*"; rc=1; }

V5=patches/upstream/wcn7861-bt-v5-prep-20261208
A_REPORT=reports/wcn7861-v5-prep-r53-20261208.md
B_REPORT=reports/comm-lane-r53-20261208.md

lane_a() {
  say "lane a: WCN7861 v5 备料（两条机械修，设计层留 H19）"
  [ -s "$A_REPORT" ] && ok "A1 报告在盘" || { bad "A1 缺报告 $A_REPORT"; return; }
  [ -d "$V5" ] && ok "A2 v5 目录在盘" || { bad "A2 缺 $V5"; return; }
  for f in README.md SEND.sh gate.sh BASELINE.tsv; do
    [ -e "$V5/$f" ] && ok "A3 有 $f" || bad "A3 缺 $f"
  done
  # 机械修 ①：examples 段不许再有 qca/ 前缀
  local n
  n=$(grep -rc 'qca/' "$V5"/*.patch 2>/dev/null | awk -F: '{s+=$2} END{print s+0}')
  [ "$n" -eq 0 ] && ok "A4 补丁里 examples 无 'qca/' 前缀（命中 0）" || bad "A4 补丁里仍出现 'qca/'（$n 处）"
  # 机械修 ②：minItems: 2
  grep -q 'minItems:[[:space:]]*2' "$V5"/*.patch 2>/dev/null && ok "A5 补丁含 firmware-name: minItems: 2" || bad "A5 缺 minItems: 2"
  # 自检用例（只写 1 条必红）
  grep -qE 'minItems|只写 1 条|selftest' "$V5/gate.sh" 2>/dev/null && ok "A6 v5 gate.sh 含对应自检" || bad "A6 v5 gate.sh 未加自检"
  grep -qE '未外发|未发送|不外发' "$A_REPORT" && ok "A7 明写未外发" || bad "A7 缺未外发声明"
  grep -qE 'H19' "$A_REPORT" && ok "A8 明写设计层留 H19" || bad "A8 缺 H19 说明"
  grep -qE 'SEND\.sh --dry-run|dry-run' "$A_REPORT" && ok "A9 含发送 dry-run 读数" || bad "A9 缺 dry-run 读数"
}

lane_b() {
  say "lane b: 通信 lane"
  [ -s "$B_REPORT" ] && ok "B1 报告在盘" || { bad "B1 缺报告"; return; }
  grep -q 'INBOX' "$B_REPORT" && ok "B2 含 INBOX 读数" || bad "B2 缺 INBOX"
  grep -q 'bot-review' "$B_REPORT" && ok "B3 含复扫" || bad "B3 缺复扫"
  grep -qE 'rc=[0-9]|退出码' "$B_REPORT" && ok "B4 含复扫退出码" || bad "B4 缺退出码"
  grep -qE '未外发|零外发|未发' "$B_REPORT" && ok "B5 明写零外发" || bad "B5 缺零外发声明"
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
