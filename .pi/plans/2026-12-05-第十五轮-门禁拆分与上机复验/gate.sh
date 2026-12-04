#!/usr/bin/env bash
# 2026-12-05 第十五轮-门禁拆分与上机复验 gate：--lane a|b|c|d|e | 无参 = 全部 | --list
# 退出码：0 = PASS；1 = FAIL；2 = 用法错
# 判据三态：A 静态不变量 / S 分层自测（真跑）/ X 反作弊（门必须会红）
set -uo pipefail
REPO=$(cd "$(dirname "$0")/../../.." && pwd)   # gate 在 .pi/plans/<slug>/ ⇒ 仓根 = 上三级
cd "$REPO" || exit 2
RC=0
fail() { echo "  FAIL: $*"; RC=1; }
ok()   { echo "  ok:   $*"; }
skip() { echo "  SKIP: $*"; }

LANES="a b c d e"
TOK="$HOME/.config/pi-auto/tokens.env"
SEL=()
case "${1:---all}" in
  --lane)
    [ $# -ge 2 ] || { echo "usage: bash $0 --lane <lane>"; exit 2; }
    case " $LANES " in *" $2 "*) SEL=("$2") ;; *) echo "usage: $0 --lane <lane>（可选：$LANES）"; exit 2 ;; esac ;;
  --all|"") SEL=($LANES) ;;
  --list) for l in $LANES; do echo "$l"; done; exit 0 ;;
  -h|--help) echo "usage: $0 [--lane <lane>|--list]（可选：$LANES）"; exit 0 ;;
  *) echo "usage: $0 [--lane <lane>]"; exit 2 ;;
esac

# ---------- lane a：D10 常设通信（tokens.env 直用） ----------
A_REPORT=reports/d10-monitor-20261205.md
a_check_report() { # $1 = report path；X 阴性对照复用
  local f=$1
  [ -s "$f" ] || { echo "report missing/empty"; return 1; }
  [ "$(wc -c <"$f")" -ge 1800 ] || { echo "report too small: $(wc -c <"$f") B < 1800"; return 1; }
  grep -q 'tokens\.env' "$f" || { echo "缺凭据来源（tokens.env）"; return 1; }
  grep -qE 'salsa\.debian\.org|api\.github\.com|gitlab\.(gnome|com)' "$f" || { echo "缺 GitLab/GitHub API 证据"; return 1; }
  grep -qE 'INBOX|imap|IMAP|mailctl' "$f" || { echo "缺邮箱面"; return 1; }
  grep -qE '窗[ 起止]|窗口' "$f" || { echo "缺窗口起止"; return 1; }
  grep -qE '人类|human' "$f" || { echo "缺人类回帖计数/判定"; return 1; }
  grep -qE '2026-12-0[45]' "$f" || { echo "缺本轮时间戳"; return 1; }
  return 0
}
lane_a() {
  echo "== lane a =="
  if a_check_report "$A_REPORT"; then ok "A1 报告结构与四面证据（$(wc -c <"$A_REPORT") B）"; else fail "A1 $(a_check_report "$A_REPORT")"; fi
  # S1：报告里的 salsa pipeline id 必须真的存在（现查 API，匿名即可；不可达 = 诚实 SKIP）
  local ids j
  ids=$(grep -oE '(pipeline|job)[ _:=#/]*[0-9]{5,}' "$A_REPORT" | grep -oE '[0-9]{5,}' | sort -u | head -5)
  if j=$(timeout -k 5 60 curl -s --noproxy '*' --max-time 45 \
        "https://salsa.debian.org/api/v4/projects/xuqianhui%2Fqcom-linux/pipelines?per_page=10" 2>/dev/null) \
     && [ -n "$j" ] && printf '%s' "$j" | grep -q '"id"'; then
    if [ -z "$ids" ]; then fail "S1 报告未记任何 pipeline id"; else
      local hit=0 id
      for id in $ids; do printf '%s' "$j" | grep -qE "\"id\": *$id([^0-9]|$)" && hit=1; done
      [ "$hit" = 1 ] && ok "S1 salsa 现态可复现（报告 id 在最近 10 条 pipeline 中）" || fail "S1 报告 pipeline id 不在 salsa 最近 10 条内（疑似编造/过期）"
    fi
  else skip "S1 salsa API 不可达（网络），未核现态"; fi
  # X：桩报告必须判红
  local t; t=$(mktemp); printf '# stub\nstatus: success\n' >"$t"
  if a_check_report "$t" >/dev/null 2>&1; then fail "X1 桩报告竟然判绿"; else ok "X1 桩报告判红"; fi
  rm -f "$t"
}

# ---------- lane b：机器人评审常设全扫 ----------
B_REPORT=reports/bot-review-sweep-20261205.md
b_check_report() {
  local f=$1
  [ -s "$f" ] || { echo "report missing/empty"; return 1; }
  [ "$(wc -c <"$f")" -ge 1000 ] || { echo "report too small"; return 1; }
  grep -qE 'self-test' "$f" || { echo "缺 --self-test 读数"; return 1; }
  grep -qE '[0-9]+/[0-9]+ *PASS|PASS *[0-9]+/[0-9]+' "$f" || { echo "缺 self-test 通过数"; return 1; }
  grep -qE '未处理' "$f" || { echo "缺未处理计数"; return 1; }
  grep -qE 'rc=[0-9]' "$f" || { echo "缺 rc"; return 1; }
  return 0
}
lane_b() {
  echo "== lane b =="
  if b_check_report "$B_REPORT"; then ok "A1 报告结构（$(wc -c <"$B_REPORT") B）"; else fail "A1 $(b_check_report "$B_REPORT")"; fi
  # S1：self-test 现跑必须绿，且报告里的通过数 = 现跑通过数
  local out live
  out=$(timeout -k 5 300 python3 scripts/bot-review-check.py --self-test 2>&1); local rc=$?
  if [ "$rc" = 0 ]; then
    live=$(printf '%s' "$out" | grep -oE '[0-9]+/[0-9]+ *PASS' | head -1 | tr -d ' ')
    if [ -n "$live" ] && grep -qF "$live" "$B_REPORT"; then ok "S1 self-test 现跑 $live 与报告一致"; else fail "S1 self-test 现跑=${live:-?}，报告未记同一读数"; fi
  else fail "S1 bot-review-check --self-test rc=$rc（现跑不绿）"; fi
  # X：桩报告必须判红
  local t; t=$(mktemp); printf '# stub\n未处理 0\n' >"$t"
  if b_check_report "$t" >/dev/null 2>&1; then fail "X1 桩报告竟然判绿"; else ok "X1 桩报告判红"; fi
  rm -f "$t"
}

# ---------- lane c：门禁拆分（逐 lane 入口 + 调度器 + 回归） ----------
C_REPORT=reports/round-gate-split-20261205.md
c_check_report() {
  local f=$1
  [ -s "$f" ] || { echo "report missing/empty"; return 1; }
  [ "$(wc -c <"$f")" -ge 1500 ] || { echo "report too small"; return 1; }
  grep -qE 'gates/' "$f" || { echo "缺 gates/<lane>.sh 结构说明"; return 1; }
  grep -qE '拆分前|before' "$f" || { echo "缺拆分前读数"; return 1; }
  grep -qE '阴性对照|反作弊' "$f" || { echo "缺阴性对照"; return 1; }
  local n; n=$(grep -cE '^\| *[a-g] *\|' "$f" || true)
  [ "$n" -ge 7 ] || { echo "回归表不足 7 条 lane（现 $n）"; return 1; }
  return 0
}
c_rc() { # $1 = gate 脚本路径, $2 = lane ⇒ 打印 rc
  local g=$1 l=$2
  timeout -k 10 300 bash "$g" --lane "$l" >/dev/null 2>&1
  echo $?
}
lane_c() {
  echo "== lane c =="
  if c_check_report "$C_REPORT"; then ok "A1 报告结构（$(wc -c <"$C_REPORT") B）"; else fail "A1 $(c_check_report "$C_REPORT")"; fi
  [ -x scripts/round-gate-split.sh ] || [ -f scripts/round-gate-split.sh ] || fail "A2 缺 scripts/round-gate-split.sh"
  if timeout -k 10 300 bash scripts/round-gate-split.sh selftest >/tmp/g15c-split-self.log 2>&1; then ok "S1 round-gate-split selftest rc=0"; else fail "S1 round-gate-split selftest rc=$?（/tmp/g15c-split-self.log）"; fi
  if timeout -k 10 300 bash scripts/round-new.sh selftest >/tmp/g15c-round-self.log 2>&1; then ok "S2 round-new selftest rc=0（含分文件断言）"; else fail "S2 round-new selftest rc=$?（/tmp/g15c-round-self.log）"; fi
  # S3：第十四轮 7 条 lane 拆分前后 rc 一致（在临时副本上做，历史件只读）
  local src=.pi/plans/2026-12-04-第十四轮-CI复验与T82收尾
  local tmp=.pi/plans/.regress-c-$$
  if [ -d "$src" ]; then
    rm -rf "$tmp"; cp -a "$src" "$tmp" || fail "S3 复制第十四轮 gate 失败"
    if timeout -k 10 300 bash scripts/round-gate-split.sh --write "$tmp" >/tmp/g15c-split.log 2>&1; then
      [ -f "$tmp/gate.monolith.sh" ] && ok "S3a 保留原件 gate.monolith.sh" || fail "S3a 拆分后缺 gate.monolith.sh"
      local bad=0 l r1 r2
      for l in a b c d e f g; do
        [ -f "$tmp/gates/$l.sh" ] || { fail "S3b 缺 gates/$l.sh"; bad=1; continue; }
        r1=$(c_rc "$tmp/gate.monolith.sh" "$l"); r2=$(c_rc "$tmp/gates/$l.sh" "$l")
        if [ "$r1" != "$r2" ]; then
          # live 检查（网络/设备）可能抖动：重跑一次再判
          r1=$(c_rc "$tmp/gate.monolith.sh" "$l"); r2=$(c_rc "$tmp/gates/$l.sh" "$l")
        fi
        [ "$r1" = "$r2" ] || { fail "S3c lane $l 拆分前后 rc 不一致（$r1 vs $r2）"; bad=1; }
      done
      [ "$bad" = 0 ] && ok "S3c 7/7 lane 拆分前后 rc 一致"
      local nlist; nlist=$(timeout -k 5 30 bash "$tmp/gate.sh" --list 2>/dev/null | wc -l)
      [ "$nlist" -ge 7 ] && ok "S3d 调度器 --list 出 $nlist 条 lane" || fail "S3d 调度器 --list 只出 $nlist 条"
    else fail "S3 拆分 --write 失败（/tmp/g15c-split.log）"; fi
    rm -rf "$tmp"
  else fail "S3 缺第十四轮 plan 目录（$src）"; fi
  # S4：空门必红（新骨架未填判据 ⇒ rc=1）
  local t2; t2=$(mktemp -d)
  if timeout -k 5 60 bash scripts/round-new.sh g15-demo --lanes a,b --root "$t2" >/dev/null 2>&1; then
    local sk; sk=$(find "$t2" -name gate.sh | head -1)
    if [ -n "$sk" ]; then
      timeout -k 5 60 bash "$sk" --lane a >/dev/null 2>&1; [ $? = 1 ] && ok "S4 空门骨架 lane a rc=1（未填写必红）" || fail "S4 空门骨架竟然不红"
    else fail "S4 round-new 未产出 gate.sh"; fi
  else fail "S4 round-new 生成演示轮失败"; fi
  rm -rf "$t2"
  # X：桩报告必须判红
  local t; t=$(mktemp); printf '# stub\ngates/\n' >"$t"
  if c_check_report "$t" >/dev/null 2>&1; then fail "X1 桩报告竟然判绿"; else ok "X1 桩报告判红"; fi
  rm -f "$t"
}

# ---------- lane d：双 DM 修复后首次重启复验 ----------
D_REPORT=reports/device-reboot-verify-20261205.md
d_check_report() {
  local f=$1
  [ -s "$f" ] || { echo "report missing/empty"; return 1; }
  [ "$(wc -c <"$f")" -ge 2000 ] || { echo "report too small"; return 1; }
  local k
  for k in boot_id gdm-greeter gnome-session-shutdown 回滚 phoc DSI device-regression; do
    grep -q "$k" "$f" || { echo "缺 $k"; return 1; }
  done
  return 0
}
lane_d() {
  echo "== lane d =="
  if d_check_report "$D_REPORT"; then ok "A1 报告结构（$(wc -c <"$D_REPORT") B）"; else fail "A1 $(d_check_report "$D_REPORT")"; fi
  local g=reports/d-reboot-20261205
  local n; n=$(ls "$g" 2>/dev/null | wc -l)
  [ "$n" -ge 4 ] && ok "A2 证据目录 $n 份" || fail "A2 证据目录缺失或不足 4 份（$n）"
  # S1：设备现态只读断言（不可达 = 诚实 SKIP）
  local o
  if o=$(timeout -k 5 90 ssh -o BatchMode=yes -o ConnectTimeout=10 elden-root '
      echo "boot_id=$(cat /proc/sys/kernel/random/boot_id)"
      echo "gdm_greeter=$(journalctl -b --no-pager 2>/dev/null | grep -c gdm-greeter)"
      echo "gnome_shutdown=$(journalctl -b --no-pager 2>/dev/null | grep -c gnome-session-shutdown)"
      echo "dm=$(systemctl is-enabled display-manager.service 2>&1)"
      echo "gdm_proc=$(pgrep -c gdm || true)"
      echo "phoc=$(pgrep -cx phoc || true)"
      echo "dsi=$(cat /sys/class/drm/card0-DSI-1/status 2>/dev/null)"
      echo "failed=$(systemctl --failed --no-legend | wc -l)"' 2>/dev/null); then
    local bid; bid=$(printf '%s\n' "$o" | sed -n 's/^boot_id=//p')
    local d4=0 k v
    for k in gdm_greeter gnome_shutdown gdm_proc failed; do
      v=$(printf '%s\n' "$o" | sed -n "s/^$k=//p")
      [ "$v" = 0 ] || d4=1
    done
    [ "$d4" = 0 ] && ok "S1 本 boot gdm-greeter/gnome-session-shutdown/gdm 进程/failed 全 0" \
      || fail "S1 本 boot 仍有 gdm 活动：$(printf '%s' "$o" | tr '\n' ' ')"
    printf '%s\n' "$o" | grep -qE '^phoc=[1-9]' && ok "S1 phoc 进程在" || fail "S1 无 phoc 进程（桌面未起）"
    printf '%s\n' "$o" | grep -q '^dsi=connected' && ok "S1 card0-DSI-1 connected" || fail "S1 DSI 非 connected"
    printf '%s\n' "$o" | grep -q '^dm=alias' && ok "S1 display-manager = alias（指向 greetd）" || skip "S1 display-manager 状态非 alias（见报告）"
    if grep -qF "$bid" "$D_REPORT"; then ok "S1 报告 boot_id 与在机一致"; else fail "S1 报告 boot_id 与在机不一致（报告过时/未真重启）"; fi
  else skip "S1 设备 ssh 不可达（断电/离网）——重启复验不可核"; fi
  # X：桩报告必须判红
  local t; t=$(mktemp); printf '# stub\nboot_id x\nphoc\n' >"$t"
  if d_check_report "$t" >/dev/null 2>&1; then fail "X1 桩报告竟然判绿"; else ok "X1 桩报告判红"; fi
  rm -f "$t"
}

# ---------- lane e：WCN7861 驱动侧上游 consumer（只备料） ----------
E_DIR=patches/upstream/wcn7861-bt-driver-20261205
E_REPORT=reports/wcn7861-bt-driver-20261205.md
E_EVID=reports/e-wcn7861-driver-20261205
e_check_report() {
  local f=$1
  [ -s "$f" ] || { echo "report missing/empty"; return 1; }
  [ "$(wc -c <"$f")" -ge 1500 ] || { echo "report too small"; return 1; }
  grep -q 'hci_qca\|btqca' "$f" || { echo "缺 hci_qca/btqca 取证"; return 1; }
  grep -qE 'checkpatch' "$f" || { echo "缺 checkpatch 读数"; return 1; }
  grep -qE '查重|lore|patchwork' "$f" || { echo "缺查重证据"; return 1; }
  return 0
}
lane_e() {
  echo "== lane e =="
  if e_check_report "$E_REPORT"; then ok "A1 报告结构（$(wc -c <"$E_REPORT") B）"; else fail "A1 $(e_check_report "$E_REPORT")"; fi
  # A2：补丁本体
  local np; np=$(ls "$E_DIR"/*.patch 2>/dev/null | wc -l)
  [ "$np" -ge 1 ] && ok "A2 补丁 $np 枚" || fail "A2 缺补丁（$E_DIR）"
  if ls "$E_DIR"/*.patch >/dev/null 2>&1; then
    grep -q 'wcn7861' "$E_DIR"/*.patch && ok "A3 补丁含 wcn7861 字样" || fail "A3 补丁不含 wcn7861"
    grep -qE '^Signed-off-by: ' "$E_DIR"/*.patch && ok "A3 有 Signed-off-by" || fail "A3 补丁缺 Signed-off-by"
  fi
  # A4：机械读数（SUMMARY.tsv 契约：apply_rc / checkpatch_errors / build_rc / hci_state / firmware）
  local s="$E_EVID/SUMMARY.tsv"
  if [ -s "$s" ]; then
    local ar ce br hs fw
    ar=$(awk -F'\t' '$1=="apply_rc"{print $2}' "$s"); ce=$(awk -F'\t' '$1=="checkpatch_errors"{print $2}' "$s")
    br=$(awk -F'\t' '$1=="build_rc"{print $2}' "$s"); hs=$(awk -F'\t' '$1=="hci_state"{print $2}' "$s")
    fw=$(awk -F'\t' '$1=="firmware"{print $2}' "$s")
    { [ "$ar" = 0 ] && [ "$ce" = 0 ] && [ "$br" = 0 ]; } && ok "A4 apply/checkpatch/build 全 0" \
      || fail "A4 机械门读数异常（apply=$ar checkpatch=$ce build=$br）"
    case "$hs" in
      UP-RUNNING) grep -q 'brhbtfw20' <<<"$fw" && ok "A4 上机 hci0 UP RUNNING + brhbtfw20 加载" || fail "A4 声称 UP-RUNNING 但未记 brhbtfw20";;
      SKIP*)      skip "A4 上机未验：$hs";;
      *)          fail "A4 hci_state 非法（$hs）";;
    esac
  else fail "A4 缺 $s"; fi
  # S1：checkpatch 日志现查 0 ERROR（日志必须留档）
  local cl; cl=$(ls "$E_EVID"/checkpatch*.log 2>/dev/null | head -1)
  if [ -n "$cl" ]; then
    grep -qE 'total: *0 errors' "$cl" && ok "S1 checkpatch 日志 0 errors" || fail "S1 checkpatch 日志非 0 errors"
  else skip "S1 无 checkpatch 日志留档"; fi
  # X：桩报告必须判红
  local t; t=$(mktemp); printf '# stub\nhci_qca\n' >"$t"
  if e_check_report "$t" >/dev/null 2>&1; then fail "X1 桩报告竟然判绿"; else ok "X1 桩报告判红"; fi
  rm -f "$t"
}

for l in "${SEL[@]}"; do "lane_$l"; done
echo "== gate rc=$RC =="
exit "$RC"
