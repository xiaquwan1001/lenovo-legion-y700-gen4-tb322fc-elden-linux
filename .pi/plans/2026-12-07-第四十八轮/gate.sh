#!/bin/bash
# 第四十八轮 lane gate（2026-12-07）：a = 语音输入 selftest 第 8 条「缺就现造」⇒ deploy 门转全绿。
set -u
REPO=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../../.." && pwd)
cd "$REPO" || exit 2
REPORT=reports/deploy-check-green-r48-20261207.md
VOICE=packaging/elden-userland/extra/usr/local/bin/elden-voice-input
rc=0
say() { printf '\n=== %s\n' "$*"; }
ok()  { printf '  [ok]   %s\n' "$*"; }
bad() { printf '  [FAIL] %s\n' "$*"; rc=1; }

lane_a() {
  say "lane a: 语音输入 selftest 第 8 条（缺就现造）⇒ deploy 门全绿"
  sh -n "$VOICE" && ok "A1 脚本 POSIX 语法 rc=0" || bad "A1 脚本语法错"
  if grep -q 'elden-voice-fixture.wav' "$VOICE"; then ok "A2 脚本里有「现造 fixture」分支"; else bad "A2 脚本里没有现造分支"; fi
  local sha_repo sha_dev
  sha_repo=$(sha256sum "$VOICE" | awk '{print $1}')
  sha_dev=$(timeout 120 scripts/device-ctl ssh "sha256sum /usr/local/bin/elden-voice-input 2>/dev/null | awk '{print \$1}'" 2>/dev/null | tail -1 | tr -d '\r')
  if [ -n "$sha_dev" ] && [ "$sha_dev" = "$sha_repo" ]; then
    ok "A3 设备件与仓内同 sha（${sha_repo:0:12}…）"
  else
    bad "A3 设备件 sha 不一致（设备 ${sha_dev:-读不到}/仓内 ${sha_repo:0:12}…）"
  fi
  local out
  out=$(timeout 180 scripts/device-ctl ssh 'su -l xuqianhui1001 -c "/usr/local/bin/elden-voice-input --selftest"' 2>/dev/null | tail -1)
  case "$out" in
    *"RESULT PASS (13 checks)"*) ok "A4 设备 --selftest 13/13 PASS" ;;
    *) bad "A4 设备 --selftest 不是 13/13（末行：${out:-空}）" ;;
  esac
  if [ -s "$REPORT" ]; then
    ok "A5 报告在盘 $REPORT"
    local pat
    for pat in 阴性对照 MISS rc=; do
      grep -q -- "$pat" "$REPORT" && ok "A5 报告含 '$pat'" || bad "A5 报告缺 '$pat'"
    done
  else
    bad "A5 缺报告 $REPORT"
  fi
}

LANES="a"
SEL=()
case "${1:---all}" in
  --lane)
    [ $# -ge 2 ] || { echo "usage: $0 --lane a" >&2; exit 2; }
    case " $LANES " in
      *" $2 "*) SEL=("$2") ;;
      *) echo "usage: $0 --lane a（可选：$LANES）" >&2; exit 2 ;;
    esac ;;
  --all|"") SEL=($LANES) ;;
  --list) for l in $LANES; do echo "$l"; done; exit 0 ;;
  -h|--help) echo "usage: $0 [--lane a | --all | --list]"; exit 0 ;;
  *) echo "usage: $0 --lane a | --all | --list" >&2; exit 2 ;;
esac
for l in "${SEL[@]}"; do "lane_$l"; done
printf '\n== gate rc=%d\n' "$rc"
exit "$rc"
