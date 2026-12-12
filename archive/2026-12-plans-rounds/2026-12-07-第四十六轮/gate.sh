#!/bin/bash
# 第四十六轮 lane gate（2026-12-07）：a = deploy 门期望值对齐设备现态。
set -u
REPO=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../../.." && pwd)
cd "$REPO" || exit 2
REPORT=reports/deploy-gate-expectations-r46-20261207.md
rc=0
say() { printf '\n=== %s\n' "$*"; }
ok()  { printf '  [ok]   %s\n' "$*"; }
bad() { printf '  [FAIL] %s\n' "$*"; rc=1; }

lane_a() {
  say "lane a: deploy 门期望值对齐（osk-stub → stevia / pms 允许集）"
  bash -n scripts/deploy-desktop-shell.sh && ok "A1 语法 rc=0" || bad "A1 语法错"
  # A2 版本谓词自证：函数体从脚本现取（不另写一份口径）
  local fn
  fn=$( { sed -n '/^PMS_VER_OK=/p' scripts/deploy-desktop-shell.sh; sed -n '/^pms_ver_ok()/,/^}/p' scripts/deploy-desktop-shell.sh; } )
  if [ -z "$fn" ]; then
    bad "A2 脚本里没有 pms_ver_ok() 谓词"
  else
    bash -c "$fn
pms_ver_ok 0.59.0-1 || exit 11
pms_ver_ok 0.55.0-elden1 || exit 12
pms_ver_ok 0.46.0-1 && exit 13
pms_ver_ok '' && exit 14
exit 0" && ok "A2 谓词自证：两个允许版本过、0.46/空 被拒" || bad "A2 谓词自证失败（rc=$?）"
  fi
  # A3 PKGS 期望
  if grep -q '^PKGS=' scripts/deploy-desktop-shell.sh; then
    local pkgs n
    pkgs=$(sed -n 's/^PKGS="\(.*\)".*/\1/p' scripts/deploy-desktop-shell.sh | head -1)
    n=$(printf '%s\n' $pkgs | wc -l | tr -d ' ')
    case " $pkgs " in
      *" phosh-osk-stevia "*) ok "A3 PKGS 含 phosh-osk-stevia" ;;
      *) bad "A3 PKGS 不含 phosh-osk-stevia" ;;
    esac
    case " $pkgs " in
      *" phosh-osk-stub "*) bad "A3b PKGS 仍含 phosh-osk-stub（0.59 栈没有这个包）" ;;
      *) ok "A3b PKGS 已无 phosh-osk-stub" ;;
    esac
    [ "$n" = 12 ] && ok "A3c PKGS 条目数 = 12（未丢件）" || bad "A3c PKGS 条目数 = $n（应 12）"
  else
    bad "A3 找不到 PKGS= 行"
  fi
  # A4 报告
  if [ -s "$REPORT" ]; then
    ok "A4 报告在盘 $REPORT"
    local pat
    for pat in 改前 改后 MISS; do
      grep -q -- "$pat" "$REPORT" && ok "A4 报告含 '$pat'" || bad "A4 报告缺 '$pat'"
    done
  else
    bad "A4 缺报告 $REPORT"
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

for l in "${SEL[@]}"; do
  "lane_$l"
done

printf '\n== gate rc=%d\n' "$rc"
exit "$rc"
