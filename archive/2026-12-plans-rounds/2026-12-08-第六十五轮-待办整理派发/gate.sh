#!/usr/bin/env bash
# 第六十五轮 gate —— 三态退出码：0 PASS / 1 FAIL / 2 SKIP
# 用法：bash gate.sh [--lane a|b|c|d|e|all] [--full]
# 静态锚点默认开；--full 追加编译/门读数（L0 复核时才用）。
set -uo pipefail
cd "$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)" || exit 1

LANES="a b c d e f"
FULL=0
while [ $# -gt 0 ]; do
  case "$1" in
    --lane) [ $# -ge 2 ] || { echo "usage: gate.sh [--lane a..e|all] [--full]"; exit 1; }; LANES="$2"; shift 2 ;;
    --full) FULL=1; shift ;;
    -h|--help) sed -n '2,6p' "$0"; exit 0 ;;
    *) echo "unknown arg: $1"; exit 1 ;;
  esac
done
[ "$LANES" = all ] && LANES="a b c d e f"

FAILS=0; SKIPS=0
fail() { printf 'FAIL: %s\n' "$*"; FAILS=$((FAILS+1)); }
ok()   { printf 'ok  : %s\n' "$*"; }
skip() { printf 'SKIP: %s\n' "$*"; SKIPS=$((SKIPS+1)); }
need_file() { [ -s "$1" ] && return 0; fail "缺文件或为空: $1"; return 1; }
# patch 格式有效性（不需要目标树）：git apply --stat rc=0
patch_ok() {
  local p="$1" out
  [ -s "$p" ] || { fail "缺补丁: $p"; return 1; }
  if out=$(git apply --stat "$p" 2>&1); then ok "patch 可解析: $p"; else fail "patch 不可解析: $p :: $(echo "$out" | head -2)"; return 1; fi
}

lane_a() {
  local r; r=$(ls reports/t82-r65-*.md 2>/dev/null | head -1)
  need_file "${r:-/nonexistent}" || return
  local n=0
  for p in patches/local/binding-r65-20261208/*.patch; do [ -e "$p" ] || continue; patch_ok "$p" || n=$((n+1)); done
  [ "$n" -eq 0 ] || return
  # 至少 2 枚草案（qcom.yaml enum + sound widgets），不足即 FAIL（诚实：不达标就是没做完）
  local cnt; cnt=$(ls patches/local/binding-r65-20261208/*.patch 2>/dev/null | wc -l)
  [ "$cnt" -ge 2 ] && ok "binding 草案枚数=$cnt" || fail "binding 草案枚数=$cnt (<2)"
  # 台账完整性：9 列 + id 唯一 + 依据非空
  awk -F'\t' 'NF!=9 {print "行"NR" 列数="NF; bad=1} END{exit bad}' versions/dt-conformance-ledger.tsv \
    && ok "台账列数=9" || fail "台账列数不是 9"
  local dup; dup=$(awk -F'\t' 'NR>1{print $1}' versions/dt-conformance-ledger.tsv | sort | uniq -d)
  [ -z "$dup" ] && ok "台账 id 唯一" || fail "台账 id 重复: $dup"
  awk -F'\t' 'NR>1 && ($9=="" ){print "行"NR" 依据空"; bad=1} END{exit bad}' versions/dt-conformance-ledger.tsv \
    && ok "台账依据非空" || fail "台账有行依据为空"
  # 5 条 wontfix-binding 每行必须带「已登记」说明（风险列非空且不是单字）
  awk -F'\t' 'NR>1 && $5=="wontfix-binding" && length($8)<4 {print "行"NR" 风险列过短"; bad=1} END{exit bad}' versions/dt-conformance-ledger.tsv \
    && ok "wontfix 行有登记理由" || fail "wontfix 行风险列过短"
  if [ "$FULL" = 1 ]; then
    build-slot run elden:gate-r65a --jobs 6 -- bash scripts/gate-board-dts-pure-upstream.sh --whitelist > "/tmp/gate-r65a.log" 2>&1 \
      && ok "full: 纯上游门 rc=0（读数见 /tmp/gate-r65a.log）" || fail "full: 纯上游门 rc!=0（见 /tmp/gate-r65a.log）"
  fi
}

lane_b() {
  local r; r=$(ls reports/phoc-stack-r65-*.md 2>/dev/null | head -1)
  need_file "${r:-/nonexistent}" || return
  local n=0
  for p in patches-userland/phoc-ime-popup-20261129/000*.patch patches/phoc-osk-versiongate-20261111/000*.patch; do
    [ -e "$p" ] || continue; patch_ok "$p" || n=$((n+1))
  done
  [ "$n" -eq 0 ] || return
  if grep -q '^SKIP:' "$r"; then skip "报告自标 SKIP（编译未做，理由须在报告里）"; else
    grep -qi 'ninja' "$r" && grep -qE 'rc[=: ]0|0 错误|build ok|BUILD OK' "$r" \
      && ok "报告记录编译 rc=0" || fail "报告缺编译 rc=0 读数"
  fi
  grep -q 'sha256' "$r" && ok "报告含 sha256" || fail "报告缺 sha256（上机件清单）"
  grep -q '需上机' "$r" && ok "报告标了需上机" || fail "报告未标「需上机」判据"
}

lane_c() {
  local r; r=$(ls reports/stevia-draft-r65-*.md 2>/dev/null | head -1)
  need_file "${r:-/nonexistent}" || return
  local n=0
  for p in patches-userland/stevia-059-20261129/*r65*.patch; do [ -e "$p" ] || continue; patch_ok "$p" || n=$((n+1)); done
  [ "$n" -eq 0 ] || return
  local u; u=$(grep -c 'https\?://' "$r")
  [ "$u" -ge 2 ] && ok "查重记录含 $u 条 URL" || fail "查重记录 URL 数=$u (<2)"
  grep -qE '#57|#96|#62|0006' "$r" && ok "报告指到目标 issue/补丁" || fail "报告未指到 #57/layout 0006"
  grep -q '投递' "$r" && ok "报告含投递说明" || fail "报告缺投递说明"
}

lane_d() {
  local f; f=$(ls reports/n4-tplg-r65-*.md 2>/dev/null | head -1); need_file "${f:-/nonexistent}" || return
  f=$(ls reports/n2-patchwork-r65-*.md 2>/dev/null | head -1); need_file "${f:-/nonexistent}" || return
  f=$(ls reports/d10-monitor-r65-*.md 2>/dev/null | head -1); need_file "${f:-/nonexistent}" || return
  # N4：清单 + 许可证表
  [ -s patches/upstream/linux-firmware-sm8750-tplg-20261208/MANIFEST.tsv ] \
    && ok "N4 MANIFEST.tsv 存在" || fail "N4 缺 MANIFEST.tsv"
  grep -qE 'LICENSE|许可证' patches/upstream/linux-firmware-sm8750-tplg-20261208/*.md 2>/dev/null \
    && ok "N4 许可证判据表存在" || fail "N4 缺许可证判据"
  # N2：4 枚面板补丁都有结论行
  awk '/^\|/{c++} END{exit (c>=4?0:1)}' "$(ls reports/n2-patchwork-r65-*.md | head -1)" \
    && ok "N2 复核表 >=4 行" || fail "N2 复核表行数不足"
  # D10：六面名都要出现
  local miss=""
  for s in M系列 GitLab 内核 bot droidloom 设备; do
    grep -q "$s" "$(ls reports/d10-monitor-r65-*.md | head -1)" || miss="$miss $s"
  done
  [ -z "$miss" ] && ok "D10 六面齐" || fail "D10 缺面:$miss"
}

lane_e() {
  local r; r=$(ls reports/backlog-consistency-r65-*.md 2>/dev/null | head -1); need_file "${r:-/nonexistent}" || return
  local t; t=$(ls reports/backlog-inventory-r65-*.tsv 2>/dev/null | head -1); need_file "${t:-/nonexistent}" || return
  awk -F'\t' 'NF!=7{print "行"NR" 列数="NF; bad=1} END{exit bad}' "$t" && ok "新盘点表 7 列" || fail "新盘点表列数不是 7"
  python3 -c "import json,sys
for l in open('.pi/pending/ledger.jsonl'):
    l=l.strip()
    if not l: continue
    json.loads(l)" && ok "ledger 每行 JSON 合法" || fail "ledger 有坏行"
  # 旧口径必须清零
  local stale=0
  grep -q '12-08 发 v4 ping' TASKS/UPSTREAM.md && { fail "UPSTREAM 仍有「12-08 发 v4 ping」旧口径"; stale=1; }
  grep -q '未排期 ping' TASKS/UPSTREAM.md && { fail "UPSTREAM 仍有「未排期 ping」"; stale=1; }
  [ "$stale" -eq 0 ] && ok "UPSTREAM 旧口径已清"
  # CALENDAR 真源对齐：M2/H13 不得再写 12-09/12-15 单日
  grep -qE '12-09 发|ping 12-09' TASKS/UPSTREAM.md TASKS/HUMAN.md && fail "仍有 12-09 当日口径" || ok "12-09 口径已改期"
  grep -q 'not-needed' versions/mail-subscriptions.tsv && ok "coresight 订阅已标 not-needed" || fail "coresight 订阅未标 not-needed"
  # ledger 状态与决策一致
  python3 - <<'PY' && ok "ledger B10 done / B13 cancelled" || fail "ledger B10/B13 状态未按裁定更新"
import json
st={}
for l in open('.pi/pending/ledger.jsonl'):
    l=l.strip()
    if not l: continue
    d=json.loads(l); st[d['id']]=d['state']
raise SystemExit(0 if st.get('B10')=='done' and st.get('B13')=='cancelled' else 1)
PY
  # 文档门
  bash scripts/check-doc-assets.sh >/tmp/gate-r65e-docassets.log 2>&1 \
    && ok "check-doc-assets rc=0" || fail "check-doc-assets rc!=0（见 /tmp/gate-r65e-docassets.log）"
  # check-doctor 的 --only 只接受单个选择器（无逗号列表）⇒ 分两次跑
  local o15 o39
  o15=$(bash scripts/check-doctor.sh --only 15 2>&1); o39=$(bash scripts/check-doctor.sh --only 39 2>&1)
  if echo "$o15" | grep -q 'FAIL=0' && echo "$o39" | grep -q 'FAIL=0'; then
    ok "doctor --only 15 / --only 39 各 FAIL=0"
  else
    fail "doctor --only 15 或 --only 39 有 FAIL"
  fi
}

lane_f() {
  local r; r=$(ls reports/ath12k-vht-only-r65-*.md 2>/dev/null | head -1)
  need_file "${r:-/nonexistent}" || return
  local cnt=0
  for p in patches/local/ath12k-vht-only-20261208/*.patch; do
    [ -e "$p" ] || continue; patch_ok "$p" || return; cnt=$((cnt+1))
  done
  [ "$cnt" -ge 1 ] && ok "ath12k 草案枚数=$cnt" || fail "ath12k 草案枚数=0"
  local refs; refs=$(grep -c 'mac\.c:[0-9]' "$r")
  [ "$refs" -ge 2 ] && ok "代码取证行号 $refs 处" || fail "代码取证行号 $refs 处 (<2)"
  grep -qE '上游(侧)?(已|未|无)' "$r" && ok "含上游现状结论" || fail "缺上游是否已修的结论"
  grep -q '需上机' "$r" && ok "标了需上机" || fail "未标「需上机」"
  grep -qE '需人|旁路验证' "$r" && ok "标了需人/旁路验证" || fail "未标需人/旁路验证"
  if grep -q '^SKIP:' "$r"; then skip "报告自标 SKIP（编译未做）"; else
    grep -qE 'rc[=: ]0|0 warning|0 错误' "$r" && ok "含编译 rc=0 读数" || fail "缺编译 rc=0 读数"
  fi
}

for l in $LANES; do
  case "$l" in
    a|b|c|d|e|f) echo "— lane $l"; "lane_$l" ;;
    *) echo "unknown lane: $l"; FAILS=$((FAILS+1)) ;;
  esac
done

echo
echo "== RESULT: FAIL=$FAILS SKIP=$SKIPS =="
[ "$FAILS" -gt 0 ] && exit 1
[ "$SKIPS" -gt 0 ] && exit 2
exit 0
