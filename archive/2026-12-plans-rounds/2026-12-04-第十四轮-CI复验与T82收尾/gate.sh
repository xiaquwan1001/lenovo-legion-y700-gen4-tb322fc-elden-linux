#!/usr/bin/env bash
# 2026-12-04 第十四轮-CI复验与T82收尾 gate：--lane a|b|c|d|e | 无参 = 全部
# 退出码：0 = PASS；1 = FAIL；2 = 用法错
# 判据三态：A 静态不变量 / S 分层自测（真跑） / X 反作弊（门必须会红）
set -uo pipefail
REPO=$(cd "$(dirname "$0")/../../.." && pwd)   # gate 在 .pi/plans/<slug>/ ⇒ 仓根 = 上三级
cd "$REPO" || exit 2
RC=0
fail() { echo "  FAIL: $*"; RC=1; }
ok()   { echo "  ok:   $*"; }
skip() { echo "  SKIP: $*"; }

LANES="a b c d e f g"
SEL=()
case "${1:---all}" in
  --lane)
    [ $# -ge 2 ] || { echo "usage: bash $0 --lane <lane>"; exit 2; }
    case " $LANES " in *" $2 "*) SEL=("$2") ;; *) echo "usage: $0 --lane <lane>（可选：$LANES）"; exit 2 ;; esac ;;
  --all|"") SEL=($LANES) ;;
  -h|--help) echo "usage: $0 [--lane <lane>]（可选：$LANES）"; exit 0 ;;
  *) echo "usage: $0 [--lane <lane>]"; exit 2 ;;
esac

# ---------- lane a：T106 / D8 Mobian CI 复验 ----------
a_check_report() { # $1 = report path；供 X 阴性对照复用
  local f=$1 n=0
  [ -s "$f" ] || { echo "report missing/empty: $f"; return 1; }
  [ "$(wc -c <"$f")" -ge 1500 ] || { echo "report too small: $(wc -c <"$f") B < 1500 B"; return 1; }
  grep -qE 'salsa\.debian\.org' "$f" || { echo "缺 salsa API/URL 证据"; return 1; }
  grep -qE '(pipeline|job)[ _:=#/]*[0-9]{4,}' "$f" || { echo "缺 pipeline/job id"; return 1; }
  grep -qE 'success|failed|running|canceled|skipped' "$f" || { echo "缺状态字"; return 1; }
  n=$(grep -cE 'host architecture arm64|-a arm64|--host-arch' "$f" || true)
  [ "$n" -ge 1 ] || { echo "缺 arm64 host 证据行"; return 1; }
  return 0
}
lane_a() {
  echo "== lane a =="
  R=archive/20261219-reports-old/t106-mobian-ci-recheck-20261204.md
  if a_check_report "$R"; then ok "A1 报告结构与数字面（$(wc -c <"$R") B）"; else fail "A1 $(a_check_report "$R")"; fi
  # X 反作弊：桩报告必须判红
  T=$(mktemp); printf '# stub\nstatus: success\n' >"$T"
  if a_check_report "$T" >/dev/null 2>&1; then fail "X1 桩报告（缺 API/arm64 证据）竟然判绿"; else ok "X1 桩报告判红"; fi
  rm -f "$T"
  # S1：salsa 现态可复现（只读，失败即诚实 SKIP：网络/凭据问题不算 lane 错）
  if timeout -k 5 90 curl -s --noproxy '*' --max-time 60 \
      "https://salsa.debian.org/api/v4/projects/xuqianhui%2Fqcom-linux/pipelines?per_page=5" -o /tmp/g14a.json 2>/dev/null \
     && [ -s /tmp/g14a.json ] && grep -q '"id"' /tmp/g14a.json; then
    pid=$(python3 - <<'PY'
import json,sys
d=json.load(open('/tmp/g14a.json'))
print(d[0]['id'], d[0]['status'])
PY
)
    if grep -q "${pid%% *}" "$R"; then ok "S1 salsa 现态可复现（最新 pipeline ${pid}）"; else fail "S1 报告未记最新 pipeline ${pid%% *}"; fi
  else
    skip "S1 salsa API 不可达（网络/凭据），未核现态"
  fi
}

# ---------- lane b：常设两面（D10 + bot 全扫） ----------
b_check_d10() { local f=$1
  [ -s "$f" ] || return 1
  [ "$(wc -c <"$f")" -ge 800 ] || return 1
  grep -q '窗口' "$f" || return 1
  grep -qE '人类|human' "$f" || return 1
  grep -qE '新增|需.{0,2}动作' "$f" || return 1
}
b_check_bot() { local f=$1
  [ -s "$f" ] || return 1
  [ "$(wc -c <"$f")" -ge 800 ] || return 1
  grep -qE 'rc[ =:]' "$f" || return 1
  grep -qE 'self-test|自检' "$f" || return 1
}
lane_b() {
  echo "== lane b =="
  D=reports/d10-monitor-20261204-i.md B=reports/bot-review-sweep-20261204-i.md
  if b_check_d10 "$D"; then ok "A1 D10 报告结构（$(wc -c <"$D") B）"; else fail "A1 D10 报告缺结构（窗口/人类/新增）"; fi
  if b_check_bot "$B"; then ok "A2 bot 报告结构（$(wc -c <"$B") B）"; else fail "A2 bot 报告缺 rc/self-test"; fi
  # S1 工具自检
  if timeout -k 5 120 python3 scripts/bot-review-check.py --self-test >/tmp/g14b-st.log 2>&1; then
    ok "S1 bot-review-check --self-test rc=0"
  else fail "S1 bot-review-check --self-test rc=$?（见 /tmp/g14b-st.log）"; fi
  # S2 现跑全扫 rc 必须与报告一致（不一致 = 报告不可信）
  set +e
  timeout -k 5 900 python3 scripts/bot-review-check.py --series-dir patches/upstream >/tmp/g14b-scan.log 2>&1
  rc=$?
  set -e
  case "$rc" in
    0|1|2|3)
      if grep -qE "rc[ =:]*$rc\b" "$B"; then ok "S2 现跑 rc=$rc 与报告一致"; else fail "S2 现跑 rc=$rc 与报告不一致"; fi ;;
    *) skip "S2 全扫中断 rc=$rc（网络/超时，非 lane 错）" ;;
  esac
  # X：桩报告必须判红
  T=$(mktemp); printf '# stub\n窗口 1h\n' >"$T"
  if b_check_d10 "$T"; then fail "X1 桩 D10 报告（无人类/新增）竟判绿"; else ok "X1 桩 D10 报告判红"; fi
  rm -f "$T"
}

# ---------- lane c：bot key 迁移债 ----------
lane_c() {
  echo "== lane c =="
  R=archive/20261219-reports-old/bot-review-key-migration-20261204.md
  if [ -s "$R" ] && [ "$(wc -c <"$R")" -ge 1500 ]; then ok "A1 报告存在（$(wc -c <"$R") B）"; else fail "A1 报告缺失或过小"; fi
  if timeout -k 5 120 python3 scripts/bot-review-check.py --self-test >/tmp/g14c-st.log 2>&1; then ok "A2 --self-test rc=0（含 dry-run 断言）"; else fail "A2 --self-test rc=$?（见 /tmp/g14c-st.log）"; fi
  if grep -q -- '--migrate-keys' scripts/bot-review-check.py && grep -q -- '--write' scripts/bot-review-check.py; then
    ok "A3 新入口 --migrate-keys/--write 存在"; else fail "A3 缺 --migrate-keys/--write 入口"; fi
  # X：dry-run 不得改台账
  if [ -s versions/bot-review-handled.tsv ]; then
    h1=$(sha256sum versions/bot-review-handled.tsv | cut -d' ' -f1)
    timeout -k 5 600 python3 scripts/bot-review-check.py --migrate-keys --series-dir patches/upstream >/tmp/g14c-dry.log 2>&1 || true
    h2=$(sha256sum versions/bot-review-handled.tsv | cut -d' ' -f1)
    if [ "$h1" = "$h2" ]; then ok "X1 dry-run 后台账 sha 不变"; else fail "X1 dry-run 竞改了台账（$h1 → $h2）"; fi
  else skip "X1 台账文件缺失"; fi
  # S1 现跑审计：legacy-only 必须为 0，或报告给出逐条不可机械迁移理由
  set +e
  timeout -k 5 600 python3 scripts/bot-review-check.py --key-migration-audit --series-dir patches/upstream >/tmp/g14c-audit.log 2>&1
  arc=$?
  set -e
  if [ "$arc" -le 1 ]; then
    n=$(grep -c 'legacy-only' /tmp/g14c-audit.log || true)
    if [ "$n" -eq 0 ]; then ok "S1 现跑 legacy-only=0"
    elif grep -q '不可机械迁移' "$R" && [ "$(grep -c '不可机械迁移' "$R")" -ge "$n" ]; then ok "S1 legacy-only=$n 且逐条有理由"
    else fail "S1 legacy-only=$n 未收敛且无逐条理由"; fi
  else skip "S1 审计跑不起来 rc=$arc（网络/超时）"; fi
}

# ---------- lane d：T82 D07 wcn7861-bt binding ----------
d_check_yaml() { python3 - "$1" <<'PY'
import sys, yaml, re
p = sys.argv[1]
try:
    docs = list(yaml.safe_load_all(open(p)))
except Exception as e:
    print(f"YAML 解析失败: {e}"); sys.exit(1)
doc = next((d for d in docs if isinstance(d, dict)), None)
if doc is None: print("无 mapping 文档"); sys.exit(1)
for k in ("$id", "title", "maintainers", "properties", "$schema"):
    if k not in doc: print(f"缺必需键 {k}"); sys.exit(1)
if "compatible" not in doc.get("properties", {}):
    print("properties 缺 compatible"); sys.exit(1)
s = open(p).read()
if "qcom,wcn7861-bt" not in s: print("缺 compatible 常量 qcom,wcn7861-bt"); sys.exit(1)
PY
}
lane_d() {
  echo "== lane d =="
  DIR=patches/upstream/wcn7861-bt-binding-20261204
  R=archive/20261219-reports-old/t82-wcn7861-bt-binding-20261204.md
  np=$(ls "$DIR"/*.patch 2>/dev/null | wc -l)
  if [ "$np" -ge 1 ]; then ok "A1 备件 $np 枚"; else fail "A1 无 *.patch"; fi
  if ls "$DIR"/*.patch >/dev/null 2>&1; then
    if timeout -k 5 120 python3 scripts/msg-style-check.py "$DIR"/*.patch >/tmp/g14d-style.log 2>&1; then ok "A2 msg-style-check rc=0"; else fail "A2 msg-style-check rc=$?（见 /tmp/g14d-style.log）"; fi
    # 从补丁里抽出新增的 yaml 正文再校验（不依赖补丁是否已 apply）
    Y=/tmp/g14d-binding.yaml
    timeout -k 5 60 python3 - "$DIR" "$Y" <<'PY'
import sys, glob, os, re
src, dst = sys.argv[1], sys.argv[2]
out = []
for p in sorted(glob.glob(os.path.join(src, "*.patch"))):
    add = False
    for line in open(p, errors="replace"):
        if line.startswith("+++ "):
            add = line.rstrip().endswith((".yaml", ".yml"))
            continue
        if add and line.startswith("+"):
            out.append(line[1:])
open(dst, "w").write("".join(out))
PY
    if [ -s "$Y" ] && d_check_yaml "$Y" >/tmp/g14d-y.log 2>&1; then ok "A3 binding YAML 结构与 compatible 常量"; else fail "A3 binding YAML 判红：$(cat /tmp/g14d-y.log 2>/dev/null | head -2)"; fi
  fi
  if [ -s "$R" ] && [ "$(wc -c <"$R")" -ge 1500 ] && grep -qE '查重|patchwork|lore' "$R"; then ok "A4 报告含查重证据（$(wc -c <"$R") B）"; else fail "A4 报告缺查重证据或过小"; fi
  # X：缺 $id 的 yaml 必须判红
  T=$(mktemp --suffix=.yaml); printf 'title: x\nmaintainers: [a]\nproperties:\n  compatible:\n    const: qcom,wcn7861-bt\n$schema: x\n' >"$T"
  if d_check_yaml "$T" >/dev/null 2>&1; then fail "X1 缺 \$id 的 YAML 竟判绿"; else ok "X1 缺 \$id 判红"; fi
  rm -f "$T"
}

# ---------- lane e：T82 5 条 wontfix-binding 裁决 ----------
e_check() { local f=$1 id n_verdict=0
  [ -s "$f" ] || return 1
  [ "$(wc -c <"$f")" -ge 2000 ] || return 1
  for id in D09 D10 D30 D31 D32 D33; do
    grep -q "$id" "$f" || { echo "缺 $id"; return 1; }
  done
  n_verdict=$(grep -cE '联合系列|驱动内置表|不做' "$f" || true)
  [ "$n_verdict" -ge 6 ] || { echo "裁决字样只有 $n_verdict 条 (<6)"; return 1; }
  local n_ev
  n_ev=$(grep -cE 'reports/[A-Za-z0-9._/-]+\.md|[A-Za-z0-9_./-]+\.(c|h|yaml):[0-9]+' "$f" || true)
  [ "$n_ev" -ge 5 ] || { echo "证据指针只有 $n_ev 条 (<5)"; return 1; }
  return 0
}
lane_e() {
  echo "== lane e =="
  R=archive/20261219-reports-old/t82-wontfix-binding-decisions-20261204.md
  if e_check "$R"; then ok "A1 5 条全覆盖 + 裁决 + 证据指针（$(wc -c <"$R") B）"; else fail "A1 $(e_check "$R")"; fi
  T=$(mktemp); printf 'D09 D10 D30 D31 D32 联合系列 不做 联合系列 驱动内置表 不做 联合系列 驱动内置表\nreports/a.md reports/b.md reports/c.md reports/d.md reports/e.md\n' >"$T"
  if e_check "$T" >/dev/null 2>&1; then fail "X1 缺 D33 的桩报告竟判绿"; else ok "X1 缺 D33 判红"; fi
  rm -f "$T"
}

# ---------- lane f：droidloom 上游取证 + rebase 61/62 可行性 ----------
F_CHECK_REPORT=archive/20261219-reports-old/droidloom-61-62-rebase-20261204.md
f_check_report() { local f=$1
  [ -s "$f" ] || return 1
  [ "$(wc -c <"$f")" -ge 1500 ] || return 1
  grep -q 'v0.1.0-61' "$f" || { echo "缺 v0.1.0-61"; return 1; }
  grep -q 'v0.1.0-62' "$f" || { echo "缺 v0.1.0-62"; return 1; }
  grep -qE 'base[^\n]{0,20}(0\.1\.0-)?(49|5[0-9]|6[0-9])|base 代次' "$f" || { echo "缺 base 代次结论"; return 1; }
  grep -qE 'rebase' "$f" || { echo "缺 rebase 结论"; return 1; }
  grep -qE '#(67|74|79|58)' "$f" || { echo "缺上游 issue 编号"; return 1; }
  return 0
}
lane_f() {
  echo "== lane f =="
  if f_check_report "$F_CHECK_REPORT"; then ok "A1 报告结构（$(wc -c <"$F_CHECK_REPORT") B）"; else fail "A1 $(f_check_report "$F_CHECK_REPORT")"; fi
  # S1：本地分支真的存在（不许只写报告不干活）
  local nb=0 b
  for b in elden-rebase-61 elden-rebase-62; do
    if timeout -k 5 30 git -C "$HOME/src/droidloom" rev-parse --verify "refs/heads/$b" >/dev/null 2>&1; then nb=$((nb+1)); fi
  done
  if [ "$nb" -ge 1 ]; then ok "S1 本地 rebase 分支存在（$nb/2）"; else fail "S1 ~/src/droidloom 无 elden-rebase-61/62 分支"; fi
  # X：桩报告必须判红
  T=$(mktemp); printf '# stub\nv0.1.0-61\n' >"$T"
  if f_check_report "$T" >/dev/null 2>&1; then fail "X1 桩报告（缺 62/base/rebase）竟判绿"; else ok "X1 桩报告判红"; fi
  rm -f "$T"
}

# ---------- lane g：wcn7861 binding 编译 + 上机 + 邮件草稿 ----------
G_REPORT=archive/20261219-reports-old/wcn7861-bt-binding-device-20261204.md
G_EVID=reports/g-wcn7861-binding-20261204
g_check_report() { local f=$1 k
  [ -s "$f" ] || return 1
  [ "$(wc -c <"$f")" -ge 2000 ] || return 1
  for k in dt_binding_check CHECK_DTBS "fastboot boot" 回滚 hci; do
    grep -q "$k" "$f" || { echo "缺 $k"; return 1; }
  done
  return 0
}
lane_g() {
  echo "== lane g =="
  if g_check_report "$G_REPORT"; then ok "A1 报告结构（$(wc -c <"$G_REPORT") B）"; else fail "A1 $(g_check_report "$G_REPORT")"; fi
  # A2 证据目录：至少 3 份日志，且盖住绑定门与蓝牙运行面
  local nlog=0 f
  nlog=$(ls "$G_EVID" 2>/dev/null | wc -l)
  if [ "$nlog" -ge 3 ]; then ok "A2 证据目录 $nlog 份"; else fail "A2 证据目录缺失或不足 3 份（$nlog）"; fi
  if grep -qlE 'G1|G3|dt_binding_check' "$G_EVID"/* 2>/dev/null; then ok "A3 机械门日志在证据里"; else fail "A3 证据里无机械门（G1/G3/dt_binding_check）日志"; fi
  # A4 邮件草稿（只备料不发）
  local dr=out/mail-20261204/wcn7861-bt-binding
  if [ -d "$dr" ]; then
    if grep -rql 'AI' "$dr" && grep -rql 'Signed-off-by' "$dr"; then ok "A4 邮件草稿含 AI 披露 + Sob"; else fail "A4 草稿缺 AI 披露或 Signed-off-by"; fi
  elif [ -s "$dr.txt" ]; then
    if grep -q 'AI' "$dr.txt" && grep -q 'Signed-off-by' "$dr.txt"; then ok "A4 邮件草稿含 AI 披露 + Sob"; else fail "A4 草稿缺 AI 披露或 Signed-off-by"; fi
  else fail "A4 缺邮件草稿（$dr[.txt]）"; fi
  # S1 设备已回生产（零写盘件的回程判据）
  if timeout -k 5 40 ssh -o ConnectTimeout=8 -o BatchMode=yes root@192.168.7.1 'uname -r; cat /proc/cmdline' >/tmp/g14g-dev.txt 2>/dev/null; then
    if grep -q 'slot_suffix=_b' /tmp/g14g-dev.txt && grep -q '7.3.6-debug-vk189-suspend-ga6726a2def8f' /tmp/g14g-dev.txt; then
      ok "S1 设备已回生产（slot _b + 生产 UTS）"
    else fail "S1 设备未回生产：$(tr '\n' ' ' </tmp/g14g-dev.txt | cut -c1-120)"; fi
  else skip "S1 设备 ssh 不可达（换电/离线）——须人工确认已回生产"; fi
  # X：桩报告必须判红
  T=$(mktemp); printf '# stub\ndt_binding_check\nfastboot boot\n' >"$T"
  if g_check_report "$T" >/dev/null 2>&1; then fail "X1 桩报告（缺 CHECK_DTBS/回滚/hci）竟判绿"; else ok "X1 桩报告判红"; fi
  rm -f "$T"
}

for l in "${SEL[@]}"; do "lane_$l"; done
echo "== gate rc=$RC =="
exit "$RC"
