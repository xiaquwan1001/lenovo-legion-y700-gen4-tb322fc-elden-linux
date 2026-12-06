#!/bin/bash
# 48-cell-overrides.sh — check-doctor §48：droidloom 升级路径必须合并 `cell.json` 的覆盖项。
#
# 立此节的原因（2026-12-06 第三十三轮，PITFALLS #852）：
#   `cell.json` 的 `android_file_overrides[]` 由 release 的 `packaging/cell-spec-*.json` 生成，
#   supervisor 在 cell 启动前逐条做只读文件 bind。我们的 `droidloom-*-upgrade.sh` 只换文件 + package.json，
#   **从不合并** ⇒ 新版本 recipe 新增的覆盖项永远装不上。61 档的表现就是 b2a：
#   `F linker: CANNOT LINK EXECUTABLE "/system/bin/surfaceflinger" … writeLaneGrant`，每 5 s 一条，
#   而 user journal 里没有错误行（看起来像「静默停」）。静态面完全能提前拦住，所以要有本门。
#
# 判据（全部只读、零设备）：
#   A1 `scripts/check-doctor.sh` 的 ALL 含本门（门写了没人跑 = 没有门）
#   A2 `scripts/droidloom-61-upgrade.sh` 的 apply 流程里必须出现 `merge_cell_overrides`
#      （既有函数定义也有调用；只定义不调用 = 白写）
#   A3 `scripts/droidloom-cell-override.sh` 必须实现 `--merge-recipe` 与 `--diff-recipe`，
#      且 `--selftest` 真跑通过（纯夹具、零设备、~1 s）
#   A4 反作弊：把 apply 分支里的调用摘掉（临时副本）⇒ A2 必须判红（判别力标定）
#   A5 物料清单 `scripts/droidloom-61-stage.sh` 自检通过 + recipe 缺失时 --check 判红（反作弊）
#   A6 61 脚本 rollback 既备份也恢复 `cell.json`（PITFALLS #858）+ 摘掉恢复 ⇒ 判红
#   A7 旧代次 57/58/59 升级脚本必须带退役守卫（`apply|rollback` 分支需 ELDEN_ALLOW_RETIRED）
#      + 摘掉守卫 ⇒ 判红（它们没有 #852/#854/#858 的修，留着会被误用）
#   A8 升级脚本必须防并发与可事后定位（2026-12-06 #859 审计）：设备侧单实例锁（flock `LOCK_FILE`）、
#      阶段标记（`phase` → `PHASE_LOG`，带 boot_id）、`stop_all` 不再吞 `|| true`；
#      摘掉锁 ⇒ 判红（并发 apply/rollback 会互相停/起 cell 与 droidloomd）
#
# 三态：全绿 → [ok]；任一条坏 → [FAIL]；文件缺失 ⇒ FAIL（不是 SKIP：这些文件必须存在）。
set -u
. "$(dirname "$0")/_lib.sh"

section '48. droidloom 升级必须合并 cell.json 覆盖项（PITFALLS #852）'

UP="$HELPERS/droidloom-61-upgrade.sh"
TOOL="$HELPERS/droidloom-cell-override.sh"
CDR="$ROOT/scripts/check-doctor.sh"

# ---- A1 接线 ----
if grep -q 'ALL=.*48-cell-overrides' "$CDR" 2>/dev/null; then
  ok "A1 接线在位（check-doctor ALL 含 48-cell-overrides.sh）"
else
  bad "A1 接 missing：scripts/check-doctor.sh 的 ALL 不含 48-cell-overrides（门写了没人跑）"
fi

# ---- A2 apply 流程真的调用了 merge ----
a2_check() {  # $1 = 被查的升级脚本
  grep -q 'merge_cell_overrides' "$1" 2>/dev/null || return 1
  # 必须既有定义也有调用（调用行不带 `()`，定义行带）
  def=$(grep -c '^merge_cell_overrides()' "$1" 2>/dev/null || true)
  call=$(grep -c '^[[:space:]]*merge_cell_overrides[[:space:]]*$' "$1" 2>/dev/null || true)
  [ "${def:-0}" -ge 1 ] && [ "${call:-0}" -ge 1 ]
}
if [ -f "$UP" ]; then
  if a2_check "$UP"; then
    ok "A2 droidloom-61-upgrade.sh：apply 流程调用 merge_cell_overrides（定义+调用都在）"
  else
    bad "A2 droidloom-61-upgrade.sh 没有在 apply 流程里调用 merge_cell_overrides ⇒ 61 档 b2a 会复发（#852）"
  fi
else
  bad "A2 缺 $UP"
fi

# ---- A3 工具接口 + 自检 ----
if [ -f "$TOOL" ]; then
  miss=""
  grep -q -- '--merge-recipe' "$TOOL" || miss="$miss --merge-recipe"
  grep -q -- '--diff-recipe' "$TOOL" || miss="$miss --diff-recipe"
  grep -q -- 'mergerecipe)' "$TOOL" || miss="$miss mergerecipe-case"
  if [ -z "$miss" ]; then
    ok "A3 工具接口在位（--merge-recipe / --diff-recipe / case 分派）"
  else
    bad "A3 工具缺接口：${miss# }"
  fi
  if out=$(sh "$TOOL" --selftest 2>&1) && printf '%s' "$out" | grep -q 'SELFTEST PASS'; then
    ok "A3 工具自检通过（$(printf '%s' "$out" | grep -c . ) 行输出，SELFTEST PASS）"
  else
    bad "A3 工具自检失败：$(printf '%s' "$out" | tail -1)"
  fi
else
  bad "A3 缺 $TOOL"
fi

# ---- A4 反作弊：摘掉调用后 A2 必须红 ----
tmpd=$(mktemp -d)
trap 'rm -rf "$tmpd"' EXIT INT TERM
if [ -f "$UP" ]; then
  sed 's/^[[:space:]]*merge_cell_overrides[[:space:]]*$/# removed by selftest/' "$UP" > "$tmpd/up.sh"
  if a2_check "$tmpd/up.sh"; then
    bad "A4 反作弊失败：摘掉 apply 里的调用后 A2 仍判绿（本门没判别力）"
  else
    ok "A4 反作弊通过（摘掉调用 ⇒ A2 判红）"
  fi
fi

# ---- A5 物料清单必须含 recipe 与合并工具（第三十四轮）----
# 缺口：升级脚本自己只是「有 recipe 就合并、没有就 WARN」。recipe 不在 image 包里，
# 靠人手拷 ⇒ 迟早漏。物料入口 = scripts/droidloom-61-stage.sh（--check/--mirror/--push）。
STAGE="$HELPERS/droidloom-61-stage.sh"
if [ -f "$STAGE" ]; then
  if out=$(bash "$STAGE" --selftest 2>&1) && printf '%s' "$out" | grep -q '1 正路全绿'; then
    ok "A5 物料脚本自检通过（recipe 缺 / 缺 b2a 覆盖项 / host-bins 被改 三条负路 + 正路）"
  else
    bad "A5 物料脚本 --selftest 失败：$(printf '%s' "$out" | tail -2 | tr '\n' ' ')"
  fi
  # 反作弊：recipe 不可用时 --check 必须判红（证明 recipe 是硬要求，不是装饰）
  if RECIPE=/nonexistent/cell-spec-arm64.json bash "$STAGE" --check >"$(mktemp -d)/o.log" 2>&1; then
    bad "A5 反作弊失败：RECIPE=/nonexistent 时 --check 仍判绿（recipe 不是硬要求）"
  else
    ok "A5 反作弊通过（recipe 缺 ⇒ --check 判红）"
  fi
else
  bad "A5 缺 $STAGE（recipe/工具没进物料清单，#852 的复发口子又开了）"
fi

# ---- A6 回滚必须同时恢复 cell.json（第三十四轮，PITFALLS #858）----
# 事故：61→55 回滚只恢复 runtime/宿主件，cell.json 仍留着 61 的 53 条覆盖项 ⇒ supervisor 启动前校验
# 「source 必须存在」失败（55 runtime 没有 libgui.so/installd）⇒ cell start-limit-hit、整机没有 Android。
a6_check() {  # $1 = 升级脚本；要求既备份（CELL_JSON -> BACKUP）也恢复（BACKUP -> CELL_JSON）
  grep -qF 'cp -a "$CELL_JSON" "$BACKUP/cell.json"' "$1" 2>/dev/null || return 1
  grep -qF 'cp -a "$BACKUP/cell.json" "$CELL_JSON"' "$1" 2>/dev/null || return 1
}
if [ -f "$UP" ]; then
  if a6_check "$UP"; then
    ok "A6 rollback 备份并恢复 cell.json（否则 61→55 回滚后 cell 起不来）"
  else
    bad "A6 $UP 的 rollback 没有恢复 cell.json（#858：61 覆盖项指向 55 不存在的源件 ⇒ cell 起不来）"
  fi
  sed 's|cp -a "\$BACKUP/cell\.json" "\$CELL_JSON"|# removed by selftest|' "$UP" > "$tmpd/up-rollback.sh"
  if a6_check "$tmpd/up-rollback.sh"; then
    bad "A6 反作弊失败：摘掉 rollback 里的 cell.json 恢复仍判绿"
  else
    ok "A6 反作弊通过（摘掉恢复 ⇒ 判红）"
  fi
fi

# ---- A7 旧代次升级脚本必须显式退役（第三十四轮收口）----
# 决定：57/58/59 三脚本不再回植 #852/#854/#858（目标代次已无升级场景：设备在 55，下一个是 61），
# 改为**写入路径默认拒绝**。留白的风险是后人直接拿 59 脚本升级 ⇒ 重演 b2a/假绿；
# 所以把「守卫在位」做成机检，并做一次摘守卫的反作弊。
a7_check() {  # $1 = 脚本；要求 apply/rollback 分支有 ELDEN_ALLOW_RETIRED 硬拦
  grep -q 'ELDEN_ALLOW_RETIRED' "$1" 2>/dev/null || return 1
  grep -q '已退役' "$1" 2>/dev/null || return 1
  # 守卫必须落在写入模式分支里（不是只有注释）
  grep -qE '^[[:space:]]*apply\|rollback\)' "$1" 2>/dev/null
}
for r in 57 58 59; do
  s="$HELPERS/droidloom-$r-upgrade.sh"
  if [ ! -f "$s" ]; then bad "A7 缺 $s"; continue; fi
  if a7_check "$s"; then
    ok "A7 droidloom-$r-upgrade.sh 已退役（apply/rollback 需 ELDEN_ALLOW_RETIRED=1）"
  else
    bad "A7 droidloom-$r-upgrade.sh 没有退役守卫 ⇒ 用它升级会重演 #852/#854/#858"
  fi
  sed '/退役守卫/,$d' "$s" > "$tmpd/up-ret-$r.sh"
  if a7_check "$tmpd/up-ret-$r.sh"; then
    bad "A7 反作弊失败：摘掉守卫后对 droidloom-$r-upgrade.sh 仍判绿"
  fi
done
ok "A7 反作弊通过（摘掉守卫 ⇒ 判红）"

# ---- A8 并发/事后定位防线（第三十五轮，#859 审计）----
# 缺口：窗口 cleanup 的 rollback 与下一次 apply 可能同时在设备侧跑（SSH 超时只杀本地 ssh，不保证远端退出）；
# 两个脚本各自 stop/start cell+droidloomd ⇒ 行为不可预测，且没有阶段标记时复位后不知道死在哪。
a8_check() {  # $1 = 升级脚本
  grep -q 'flock -n 8' "$1" 2>/dev/null || return 1
  # 必须是**调用**（定义行带 `()`，不计）
  [ "$(grep -cE '^[[:space:]]*acquire_upgrade_lock[[:space:]]*$' "$1" 2>/dev/null)" -ge 1 ] || return 1
  grep -q 'PHASE_LOG' "$1" 2>/dev/null || return 1
  grep -qE '^phase\(\)' "$1" 2>/dev/null || return 1
  # stop_all 不得再用「命令 || true」吞错
  ! sed -n '/^stop_all()/,/^}/p' "$1" | grep -q '|| true'
}
if [ -f "$UP" ]; then
  if a8_check "$UP"; then
    ok "A8 单实例锁 + 阶段标记在位，stop_all 不吞错（#859）"
  else
    bad "A8 $UP 缺并发/定位防线：需要 flock LOCK_FILE、phase/PHASE_LOG、stop_all 不吞错（#859）"
  fi
  sed 's/^    acquire_upgrade_lock$/# removed/' "$UP" > "$tmpd/up-lock.sh"
  if a8_check "$tmpd/up-lock.sh"; then
    bad "A8 反作弊失败：摘掉 acquire_upgrade_lock 仍判绿"
  else
    ok "A8 反作弊通过（摘掉单实例锁 ⇒ 判红）"
  fi
fi
