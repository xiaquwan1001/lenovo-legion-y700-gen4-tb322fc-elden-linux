#!/bin/bash
# 第四十九轮 gate（2026-12-08）：a=limbus 静态取证 / b=ATL 能力覆盖面 / c=droidloom 上游跟进 / d=通信 lane。
# 只读检查：报告与产物在盘 + 关键判据计数。不改任何文件。
set -u
REPO=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../../.." && pwd)
cd "$REPO" || exit 2
rc=0
say() { printf '\n=== %s\n' "$*"; }
ok()  { printf '  [ok]   %s\n' "$*"; }
bad() { printf '  [FAIL] %s\n' "$*"; rc=1; }
warn(){ printf '  [warn] %s\n' "$*"; }

A_REPORT=reports/limbus-appsealing-static-r49-20261208.md
A_OUT=out/limbus-static-r49-20261208
B_REPORT=reports/atl-capability-coverage-r49-20261208.md
B_OUT=out/atl-coverage-r49-20261208
C_REPORT=reports/droidloom-upstream-follow-r49-20261208.md
D_REPORT=reports/comm-lane-r49-20261208.md

lane_a() {
  say "lane a: Limbus 反作弊静态取证（libcovault-appsec.so → 可达性四分类）"
  [ -s "$A_REPORT" ] && ok "A1 报告在盘 $A_REPORT" || { bad "A1 缺报告 $A_REPORT"; return; }
  [ -d "$A_OUT" ] && ok "A2 证据目录在盘 $A_OUT" || bad "A2 缺证据目录 $A_OUT"
  local n
  n=$(grep -c '^|' "$A_REPORT" 2>/dev/null || echo 0)
  [ "$n" -ge 20 ] && ok "A3 表格行数 $n（≥20，含四分类表 ≥8 行 + 表头）" || bad "A3 表格行数不足（$n < 20）"
  local k
  for k in 已阴性 免重编 重建 不可达; do
    grep -q -- "$k" "$A_REPORT" && ok "A4 含可达性分类词 '$k'" || bad "A4 缺分类词 '$k'"
  done
  local files
  files=$(find "$A_OUT" -maxdepth 2 -type f 2>/dev/null | wc -l)
  [ "$files" -ge 2 ] && ok "A5 原始证据件 $files（≥2）" || bad "A5 原始证据件不足（$files < 2）"
  grep -qiE 'sha256|sha ' "$A_REPORT" && ok "A6 报告记录 .so sha" || bad "A6 报告没记 .so sha"
  grep -qE '未触碰设备|不触碰设备|零设备写入|未上机' "$A_REPORT" && ok "A7 明写零设备动作" || bad "A7 缺「零设备写入」声明"
}

lane_b() {
  say "lane b: ATL 能力覆盖面（语料矩阵 + 静态符号三分 + 交叉缺口）"
  [ -s "$B_REPORT" ] && ok "B1 报告在盘 $B_REPORT" || { bad "B1 缺报告 $B_REPORT"; return; }
  local m="$B_OUT/matrix.tsv"
  if [ -s "$m" ]; then
    ok "B2 矩阵在盘 $m"
    local rows
    rows=$(grep -vc '^#' "$m" 2>/dev/null || echo 0)
    [ "$rows" -ge 12 ] && ok "B3 矩阵数据行 $rows（≥12）" || bad "B3 矩阵行不足（$rows < 12）"
    for col in apk stage attribution; do
      head -40 "$m" | grep -q "$col" && ok "B4 矩阵含列 '$col'" || bad "B4 矩阵缺列 '$col'"
    done
    # ran_ok 计数必须能在报告里对上（防手写数字漂移）
    local ran
    ran=$(grep -c 'ran_ok' "$m" 2>/dev/null || echo 0)
    grep -q "$ran" "$B_REPORT" && ok "B5 报告里的 ran_ok 计数与矩阵同值（$ran）" || warn "B5 报告未见与矩阵同值的 ran_ok 计数（$ran）"
  else
    bad "B2 缺矩阵 $m"
  fi
  for k in implemented stub missing; do
    grep -qi -- "$k" "$B_REPORT" && ok "B6 符号三分含 '$k'" || bad "B6 符号三分缺 '$k'"
  done
  grep -q 'self-test\|selftest' "$B_REPORT" && ok "B7 报告含夹具自检读数" || bad "B7 缺夹具自检读数"
}

lane_c() {
  say "lane c: droidloom 跟进上游（>63 代次 + issue 状态 + T110 keep 复核）"
  [ -s "$C_REPORT" ] && ok "C1 报告在盘 $C_REPORT" || { bad "C1 缺报告 $C_REPORT"; return; }
  grep -qE 'v0\.1\.0-[0-9]+' "$C_REPORT" && ok "C2 报告引用了 tag 形态代次" || bad "C2 报告未引用 tag 代次"
  grep -qE 'rev-list|提交数|commits' "$C_REPORT" && ok "C3 含提交计数口径" || bad "C3 缺提交计数口径"
  for k in '#106' '#74' '#79' '#65'; do
    grep -q -- "$k" "$C_REPORT" && ok "C4 覆盖 issue $k" || bad "C4 缺 issue $k"
  done
  # T110 只追加：必须还能看到首行标题与轮次记录段
  if [ -s TASKS/next/T110.md ]; then
    head -1 TASKS/next/T110.md | grep -q 'T110' && ok "C5 T110 首行标题未破" || bad "C5 T110 首行被改"
    grep -q '第四十九轮' TASKS/next/T110.md && ok "C6 T110 已追加第四十九轮记录" || bad "C6 T110 未追加第四十九轮记录"
  else
    bad "C5 缺 TASKS/next/T110.md"
  fi
  local verdicts
  verdicts=$(grep -cE '\b(retire|keep|unknown)\b' "$C_REPORT" 2>/dev/null || echo 0)
  [ "$verdicts" -ge 7 ] && ok "C7 逐条判词 $verdicts（≥7）" || bad "C7 逐条判词不足（$verdicts < 7）"
}

lane_d() {
  say "lane d: 通信 lane（只读）"
  [ -s "$D_REPORT" ] && ok "D1 报告在盘 $D_REPORT" || { bad "D1 缺报告 $D_REPORT"; return; }
  grep -qE 'INBOX|收件' "$D_REPORT" && ok "D2 含 INBOX 读数" || bad "D2 缺 INBOX 读数"
  grep -qE 'bot-review' "$D_REPORT" && ok "D3 含机器人评审复扫读数" || bad "D3 缺机器人评审复扫"
  grep -qE 'rc=[0-9]|退出码' "$D_REPORT" && ok "D4 含复扫退出码" || bad "D4 缺复扫退出码"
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
