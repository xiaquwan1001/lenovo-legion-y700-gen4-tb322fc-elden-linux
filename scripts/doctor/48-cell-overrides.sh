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
