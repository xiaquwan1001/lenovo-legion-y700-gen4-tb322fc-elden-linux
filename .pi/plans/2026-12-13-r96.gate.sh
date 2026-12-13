#!/bin/bash
# gate — 第九十六轮（2026-12-13：phosh / 内核 / droidloom / ATL / Limbus 情报）
# 用法:
#   bash .pi/plans/2026-12-13-r96/gate.sh            # 全跑（设备段不可达则 SKIP）
#   bash .pi/plans/2026-12-13-r96/gate.sh --lane ph  # 单 lane（ph|k|d|atl|lb）
#   bash .pi/plans/2026-12-13-r96/gate.sh -s         # 跳过设备段
# 退出码: 0=全绿  1=有 FAIL  3=只有 SKIP（诚实 SKIP，不是绿）
set -uo pipefail
. "${GATEKIT:-$HOME/.pi/agent/bin/gatekit.sh}"
gk_init '2026-12-13-r96 gate'
# 计划件 2026-12-13 起扁平化（.pi/plans/<slug>.gate.sh，doctor §56 A4）⇒ 仓根按 git 求，
# 不再用 dirname 相对层数（目录版/扁平版两种摆法都能跑，见 §56 A4 判据）。
cd "$(git -C "$(dirname "$0")" rev-parse --show-toplevel 2>/dev/null || dirname "$0")/" || exit 4
gk_require_repo_root || exit 4

LANE=""; SKIP_DEV=0
while [ $# -gt 0 ]; do
  case "$1" in
    --lane) LANE="${2:-}"; shift 2 ;;
    -s)     SKIP_DEV=1; shift ;;
    *)      echo "未知参数: $1"; exit 4 ;;
  esac
done
want() { [ -z "$LANE" ] || [ "$LANE" = "$1" ]; }

# ---------- PH：pms #26 上游形态评论 ----------
if want ph; then
  sec 1 "PH phosh-mobile-settings #26（guido 三条评审）"
  R=$(ls -1 reports/pms-26-review-r96-*.md 2>/dev/null | head -1)
  if [ -n "${R:-}" ]; then ok "报告在位" "$R"; else bad "缺 reports/pms-26-review-r96-*.md"; fi
  B=out/pms-26/reply-body.txt
  if [ -f "$B" ]; then ok "回帖正文在" "$(wc -c <"$B") B"; else bad "缺 $B"; fi
  if [ -f "$B" ]; then
    if grep -qE '/home/xuqianhui|TB322FC|Lenovo Legion|elden' "$B"; then bad "回帖正文含本机路径/机型"; else ok "回帖正文无本机路径/机型"; fi
  fi
  if [ -n "${R:-}" ]; then
    # 三条评审必须逐条有落点（四个概念各一条腿，不许用行数凑）
    grep -qE '面板|panel' "$R"   && ok "评审①面板语义有落点" || bad "评审①面板语义无落点"
    grep -qiE 'reset|重置|默认' "$R" && ok "评审② reset 语义有落点" || bad "评审② reset 语义无落点"
    grep -qE '`>`|箭头|chevron|指示可进入' "$R" && ok "评审③行尾指示有落点" || bad "评审③行尾箭头无落点"
    grep -qiE 'portal|notification' "$R" && ok "评审④结构预留位有落点" || bad "评审④ portal/notification 结构位无落点"
    grep -qE 'note[_ ]?id|note_[0-9]+' "$R" && ok "含回帖 note id" || bad "缺回帖 note id（回读必须记）"
    grep -qE '单测|meson test|构建' "$R" && ok "含构建/单测读数" || bad "缺构建/单测读数"
  fi
  S=patches-userland/pms-applications-panel-26/SENT.md
  if [ -f "$S" ]; then ok "SENT.md 在位" "$(grep -cE 'note' "$S" 2>/dev/null) 条 note 行"; else skip "SENT.md 不在"; fi
  D=$(ls -1 reports/stevia-split-kbd-decisions-r96-*.md 2>/dev/null | head -1)
  if [ -n "${D:-}" ]; then
    [ "$(grep -cE '^\|' "$D" 2>/dev/null)" -ge 3 ] && ok "分栏键盘裁决表在位" "$D" || bad "裁决表行数不足"
  else skip "分栏键盘裁决表未出（可选项）"; fi
fi

# ---------- K：内核差量 + 7.5 清件 ----------
if want k; then
  sec 2 "K 内核差量/清件"
  R1=$(ls -1 reports/kernel-delta-r96-*.md 2>/dev/null | head -1)
  R2=$(ls -1 reports/kernel-local-cleanup-r96-*.md 2>/dev/null | head -1)
  [ -n "${R1:-}" ] && ok "差量报告在位" "$R1" || bad "缺 reports/kernel-delta-r96-*.md"
  [ -n "${R2:-}" ] && ok "清件报告在位" "$R2" || bad "缺 reports/kernel-local-cleanup-r96-*.md"
  if [ -n "${R1:-}" ]; then
    grep -q 'dtbs_check' "$R1" && ok "差量报告含 dtbs_check 门读数" || bad "差量报告缺 dtbs_check 读数"
    grep -qE '阴性对照|负例' "$R1" && ok "含阴性对照" || bad "缺阴性对照"
    grep -qE 'g06781135f|v7\.4' "$R1" && ok "基线可指认（g06781135f/v7.4）" || bad "报告未指认基线"
  fi
  if [ -n "${R2:-}" ]; then
    n=$(grep -cE '^\|.*(等|删|换)' "$R2" 2>/dev/null || echo 0)
    [ "${n:-0}" -ge 3 ] && ok "清件表行数 = $n（≥3）" || bad "清件表行数 = ${n:-0}（应 ≥3）"
    grep -qE '替代' "$R2" && ok "含「替代」列/说明" || bad "清件表无替代口径（不许无替代删）"
  fi
  if [ -d out/kernel-r96 ]; then ok "出件目录在" "$(du -sh out/kernel-r96 2>/dev/null | cut -f1)"; else skip "out/kernel-r96 无出件（本 lane 允许只出报告）"; fi
fi

# ---------- D：droidloom 64→66（设备串行） ----------
if want d; then
  sec 3 "D droidloom 升级"
  R=$(ls -1 reports/droidloom-66-land-r96-*.md 2>/dev/null | head -1)
  [ -n "${R:-}" ] && ok "报告在位" "$R" || bad "缺 reports/droidloom-66-land-r96-*.md"
  if [ -n "${R:-}" ]; then
    grep -qE '回滚' "$R" && ok "含回滚记录" || bad "报告无回滚记录（失败路径必须留痕）"
    grep -qE '五项基线|基线' "$R" && ok "含升级前后基线" || bad "报告缺升级前后基线"
  fi
  if [ "$SKIP_DEV" = 1 ]; then sk "设备段被 -s 跳过"
  elif ! timeout -k 5 20 scripts/device-ctl who >/dev/null 2>&1; then sk "设备不可达"
  else
    OUT=$(timeout -k 10 180 scripts/device-lock.sh -w 120 ssh -o ConnectTimeout=8 root@192.168.7.1 '
      grep -o "\"release\": [0-9]*" /usr/share/droidloom/package.json 2>/dev/null
      systemctl --failed --no-legend 2>/dev/null | wc -l
      for f in /usr/bin/droidloom*; do s=$(stat -c%s "$f" 2>/dev/null || echo 0); [ "$s" -gt 0 ] || echo "ZERO $f"; done
      adb -s 10.177.0.2:5555 shell dumpsys media.camera 2>/dev/null | grep -m1 "Number of camera devices"
    ' 2>/dev/null | grep -v '^\[lock\]' | grep -v '^[[:space:]]*$')
    REL=$(echo "$OUT" | grep -o '"release": [0-9]*' | head -1 | grep -oE '[0-9]+$')
    FAILED=$(echo "$OUT" | grep -E '^[0-9]+$' | head -1)
    ZERO=$(echo "$OUT" | grep -c '^ZERO ')
    N=$(echo "$OUT" | grep 'Number of camera devices' | grep -oE '[0-9]+$')
    [ "${REL:-}" = "66" ] && ok "droidloom release = 66" || bad "release = ${REL:-未取到}（期望 66）"
    [ "${FAILED:-}" = "0" ] && ok "systemctl --failed = 0" || bad "systemctl --failed = ${FAILED:-未取到}"
    [ "${ZERO:-1}" = "0" ] && ok "droidloom 可执行件无 0 字节" || bad "有 ${ZERO:-?} 个 0 字节 droidloom 件（PITFALLS #913 复发）"
    [ "${N:-}" = "1" ] && ok "相机设备数 = 1" || bad "相机设备数 = ${N:-未取到}（升级后应仍为 1）"
  fi
fi

# ---------- ATL ----------
if want atl; then
  sec 4 "ATL 回流 + 真墙"
  R=$(ls -1 reports/atl-*-r96-*.md 2>/dev/null | head -1)
  [ -n "${R:-}" ] && ok "报告在位" "$R" || bad "缺 reports/atl-*-r96-*.md"
  if [ -n "${R:-}" ]; then
    grep -qE '可提|上游已含|自留' "$R" && ok "回流逐件三判" || bad "回流报告缺三判（可提/已含/自留）"
    grep -qE 'ran_ok|coverage|覆盖' "$R" && ok "含覆盖率/归因读数" || bad "报告缺覆盖率读数"
  fi
  if [ -x scripts/atl-run.sh ] || [ -f scripts/atl-run.sh ]; then
    chk "atl-run --self-test" bash scripts/atl-run.sh --self-test
  else sk "scripts/atl-run.sh 不在"; fi
  if ls -1 out/atl-r96 2>/dev/null | head -1 >/dev/null && [ -n "$(ls -A out/atl-r96 2>/dev/null)" ]; then
    ok "产物在" "out/atl-r96（$(ls -1 out/atl-r96 | wc -l) 项）"
  else skip "out/atl-r96 空（本 lane 允许只出报告）"; fi
fi

# ---------- LB：Limbus 反作弊情报 ----------
if want lb; then
  sec 5 "LB Limbus 情报台账"
  T=out/limbus-intel-r96/intel.tsv
  R=$(ls -1 reports/limbus-intel-r96-*.md 2>/dev/null | head -1)
  [ -n "${R:-}" ] && ok "报告在位" "$R" || bad "缺 reports/limbus-intel-r96-*.md"
  if [ -f "$T" ]; then
    rows=$(( $(wc -l <"$T") - 1 )); [ "$rows" -ge 0 ] 2>/dev/null || rows=0
    [ "${rows:-0}" -ge 10 ] && ok "情报条数 = $rows（≥10）" || bad "情报条数 = ${rows:-0}（应 ≥10）"
    # 每行必须带来源指针（url 或 feed id）
    bad_rows=$(awk -F'\t' 'NR>1 && $2 !~ /(http|feed|[0-9]{6,})/ {c++} END{print c+0}' "$T")
    [ "${bad_rows:-1}" = "0" ] && ok "每行有 url/feed id" || bad "$bad_rows 行缺来源指针"
  else bad "缺 $T"; fi
  if [ -n "${R:-}" ]; then
    grep -qE '已排除' "$R" && ok "含与 T57 的排除对账" || bad "报告缺「已排除」对账"
    grep -qE '单变量' "$R" && ok "新线索给了单变量实验" || bad "报告缺单变量实验设计"
    if grep -qE '上机|已刷|fastboot flash' "$R" && ! grep -qE '零设备写|未上机' "$R"; then
      bad "报告出现上机/刷写字样而无「零设备写」声明（本 lane 禁止设备写）"
    else ok "零设备写声明在位"; fi
  fi
fi

dirty=$(git status --porcelain 2>/dev/null | wc -l)
gk_summary lane="${LANE:-all}" skip_dev="$SKIP_DEV" git_dirty="$dirty"
rc=$?
[ "$rc" -ne 0 ] && exit "$rc"
[ "$SKIP" -eq 0 ] || exit 3
exit 0
