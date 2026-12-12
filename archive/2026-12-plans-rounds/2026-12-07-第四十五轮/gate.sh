#!/bin/bash
# 第四十五轮 lane gate（2026-12-07）：a = 键盘设置网格去重落设备；b = ATL P0 链补 step 5（OpenSLES）。
# 用法：gate.sh --lane a|b | --all | --list
set -u
REPO=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../../.." && pwd)
cd "$REPO" || exit 2
REPORT_A=reports/kbd-grid-dedup-r45-20261207.md
REPORT_B=reports/atl-p0-step5-r45-20261207.md
REPO_DESKTOP=packaging/elden-userland/files/usr/share/applications/elden-keyboard-settings.desktop
rc=0
say() { printf '\n=== %s\n' "$*"; }
ok()  { printf '  [ok]   %s\n' "$*"; }
bad() { printf '  [FAIL] %s\n' "$*"; rc=1; }

lane_a() {
  say "lane a: 键盘设置网格去重落设备（T77 留项）"
  local sha_repo sha_dev
  sha_repo=$(sha256sum "$REPO_DESKTOP" | awk '{print $1}')
  sha_dev=$(timeout 120 scripts/device-ctl ssh "sha256sum /usr/share/applications/elden-keyboard-settings.desktop 2>/dev/null | awk '{print \$1}'" 2>/dev/null | tail -1 | tr -d '\r')
  if [ -n "$sha_dev" ] && [ "$sha_dev" = "$sha_repo" ]; then
    ok "A1 设备 v0 .desktop 与仓内同 sha（${sha_repo:0:12}…）"
  else
    bad "A1 设备 v0 .desktop sha 不一致（设备 ${sha_dev:-读不到} / 仓内 ${sha_repo:0:12}…）"
  fi
  if timeout 120 scripts/device-ctl ssh "grep -qx 'NoDisplay=true' /usr/share/applications/elden-keyboard-settings.desktop && echo ND_TRUE" 2>/dev/null | grep -q ND_TRUE; then
    ok "A2 设备 v0 NoDisplay=true"
  else
    bad "A2 设备 v0 不是 NoDisplay=true（网格里还会出现第二个『键盘设置』）"
  fi
  if grep -qx 'NoDisplay=true' "$REPO_DESKTOP"; then ok "A2b 仓内 v0 NoDisplay=true"; else bad "A2b 仓内 v0 未置 NoDisplay=true"; fi
  # A3 现判「可见恰好 1 个且 Name 不撞」：用 deploy §23⑤ 的同一段程序（口径不与门脱钩）
  local prog
  prog=$(sed -n '/^KBD_GRID_PROG=/,/^# kbd_grid_verdict/p' scripts/deploy-desktop-shell.sh | sed -e "1s/^KBD_GRID_PROG='//" -e '$d' -e '$d')
  if [ -z "$prog" ]; then
    bad "A3 取不到 deploy §23⑤ 的 KBD_GRID_PROG"
  else
    local vis
    vis=$(timeout 180 scripts/device-ctl ssh "for d in /usr/share/applications /usr/local/share/applications; do for n in elden-kbd-settings elden-keyboard-settings; do f=\$d/\$n.desktop; [ -f \"\$f\" ] || continue; nd=\$(sed -n 's/^NoDisplay[[:space:]]*=[[:space:]]*//p' \"\$f\" | tail -1); case \"\$nd\" in [Tt]rue) continue ;; esac; nm=\$(sed -n 's/^Name[[:space:]]*=[[:space:]]*//p' \"\$f\" | tail -1); printf 'VISIBLE\t%s\t%s\n' \"\$nm\" \"\$f\"; done; done" 2>/dev/null | grep -c '^VISIBLE')
    if [ "${vis:-0}" = 1 ]; then ok "A3 设备可见的『键盘设置』恰好 1 个"; else bad "A3 设备可见的『键盘设置』= ${vis:-?} 个（要求 1）"; fi
  fi
  if [ -s "$REPORT_A" ]; then
    ok "A4 报告在盘 $REPORT_A"
    local pat
    for pat in 负控 put sha; do
      grep -q -- "$pat" "$REPORT_A" && ok "A4 报告含 '$pat'" || bad "A4 报告缺 '$pat'"
    done
  else
    bad "A4 缺报告 $REPORT_A"
  fi
  grep -q -- 'kbd-grid-dedup-r45-20261207.md' TASKS/next/T77.md \
    && ok "A5 T77.md 指向本轮报告" || bad "A5 T77.md 缺报告指针"
}

lane_b() {
  say "lane b: ATL P0 链补 step 5（OpenSLES）"
  bash -n scripts/atl-p0-build.sh && ok "B1 atl-p0-build.sh 语法 rc=0" || bad "B1 atl-p0-build.sh 语法错"
  if grep -q 'step5' scripts/atl-p0-build.sh; then ok "B2 脚本里有 step5 实现"; else bad "B2 脚本里没有 step5"; fi
  if grep -q 'ATL_P0_DRYRUN' scripts/atl-p0-build.sh; then ok "B2b 有 ATL_P0_DRYRUN 离线接缝"; else bad "B2b 缺 ATL_P0_DRYRUN"; fi
  local out rcv
  out=$(ATL_P0_DRYRUN=1 bash scripts/atl-p0-build.sh --step 5 2>&1); rcv=$?
  if [ "$rcv" = 0 ] && printf '%s\n' "$out" | grep -q 'opensles'; then
    ok "B3 ATL_P0_DRYRUN=1 --step 5 rc=0 且打印 opensles 计划"
  else
    bad "B3 ATL_P0_DRYRUN=1 --step 5 rc=$rcv（见下）"
    printf '%s\n' "$out" | tail -5 | sed 's/^/       /'
  fi
  out=$(ATL_P0_DRYRUN=1 bash scripts/atl-p0-build.sh --step 6 2>&1); rcv=$?
  if [ "$rcv" = 90 ]; then ok "B4 未知 step ⇒ rc=90（不静默通过）"; else bad "B4 未知 step rc=$rcv（应 90）"; fi
  if bash scripts/atl-opensles-install.sh --prefix "$HOME/.local/atl-20261204" --check >/tmp/gate45-opensles.log 2>&1; then
    ok "B5 P0 前缀 --check rc=0（$(tail -1 /tmp/gate45-opensles.log)）"
  else
    bad "B5 P0 前缀 --check 非 0（见 /tmp/gate45-opensles.log）"
  fi
  if [ -s "$REPORT_B" ]; then
    ok "B6 报告在盘 $REPORT_B"
    grep -q -- '--step 5' "$REPORT_B" && ok "B6 报告含 '--step 5'" || bad "B6 报告缺 '--step 5'"
    grep -q -- 'rc=' "$REPORT_B" && ok "B6 报告含 rc 原始读数" || bad "B6 报告缺 rc 原始读数"
  else
    bad "B6 缺报告 $REPORT_B"
  fi
}

LANES="a b"
SEL=()
case "${1:---all}" in
  --lane)
    [ $# -ge 2 ] || { echo "usage: $0 --lane a|b" >&2; exit 2; }
    case " $LANES " in
      *" $2 "*) SEL=("$2") ;;
      *) echo "usage: $0 --lane a|b（可选：$LANES）" >&2; exit 2 ;;
    esac ;;
  --all|"") SEL=($LANES) ;;
  --list) for l in $LANES; do echo "$l"; done; exit 0 ;;
  -h|--help) echo "usage: $0 [--lane a|b | --all | --list]"; exit 0 ;;
  *) echo "usage: $0 --lane a|b | --all | --list" >&2; exit 2 ;;
esac

for l in "${SEL[@]}"; do
  "lane_$l"
done

printf '\n== gate rc=%d\n' "$rc"
exit "$rc"
