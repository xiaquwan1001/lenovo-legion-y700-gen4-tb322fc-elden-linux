#!/usr/bin/env bash
# atl-gap-reapply.sh — r137 候选推进判据：r69/r71/r74 gap 补丁并回最新前缀树的前后判据
#
# 背景（2026-12-28 第 137 轮，报告 atl/reports/atl-coverage-rebaseline-r137-20261228.md）：
#   用当前最新前缀（device/out/atl-webview-dialogs-nits-20261222/prefix，r127 + dialogs 0001+0002）重跑 16 枚语料，
#   实测严格 ran_ok = **10/16**（推断是 13/16）。差的两枚真实 APK 卡点：
#     · spic-v1.4.0 → 4-framework/java_class（`NoSuchMethodError: setTransitionGroup(Z)V` → JNI DETECTED ERROR → SIGABRT）
#     · views_widgets_samples_flower_finder → 4-framework/system_service（androidx `Restarter must be created only
#       during owner's initialization stage`；r71+r74 后还有 `Resources$NotFoundException`）
#   根因 = 最新树（从上游 master 重派生的 r110 系树）没带上 r69/r71/r74 三处本地 gap 补丁
#   （setTransitionGroup stub、Activity.onPostCreate 里的 fragment 派发、WindowInsets.inset + resources-sdk-from-targetSdk）。
#
# 判据（纯函数 `criterion_of <base-run-dir> <fixed-run-dir>`；每臂 = 一次 `atl-sandbox.sh --run` 的产物根，
# 内含 <stem>/verdict.txt）：
#   PASS ⇔
#     ① spic-v1.4.0                  base **非** ran_ok 且 fixed == 5-window/ran_ok
#     ② views_widgets_samples_flower_finder  base **非** ran_ok 且 fixed == 5-window/ran_ok
#     ③ demo_app（阴性对照）          base ran_ok 且 fixed ran_ok（补丁不得让已跑通的 APK 回归）
#   任一不满足 → FAIL + reason（`base-not-broken:<stem>` / `fixed-not-ran-ok:<stem>` / `control-regressed`）。
#
# 用法：
#   atl/api-impl/scripts/atl-gap-reapply.sh --self-test     离线自检（判据纯函数正/负对照 + 补丁物料在位；零窗口）
#   atl/api-impl/scripts/atl-gap-reapply.sh --judge <base-dir> <fixed-dir>   对已有 A/B 运行目录判（不跑 APK）
#   atl/api-impl/scripts/atl-gap-reapply.sh --run [-o OUTDIR] [-t 秒]       真跑 A/B（3 枚 APK × 2 臂，经 atl-sandbox.sh）
#   选项：--base-prefix <前缀>  --fixed-prefix <前缀>  --only-base|--only-fixed（只跑一臂；两臂齐了再 --judge）
#         --base-dir/--fixed-dir 覆盖 A/B 产物根（默认 <out>/base、<out>/fixed）
#   退出码：0 = 判据 PASS（--self-test：全部对照符合）/ 1 = FAIL / 2 = 环境不可用
#
# 补丁并回入口（建 fixed 前缀）：atl/api-impl/scripts/atl-api-impl-patch.sh（4 个 --patch，见 PATCHES 数组）
set -uo pipefail

SELF="$(basename "$0")"
REPO_ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
SANDBOX="$REPO_ROOT/atl/runtime/scripts/atl-sandbox.sh"
LATEST_PREFIX="$REPO_ROOT/device/out/atl-webview-dialogs-nits-20261222/prefix"
DEFAULT_OUT="$REPO_ROOT/device/out/atl-coverage-r137-20261228/gap-reapply-ab"
BASE_PREFIX="${BASE_PREFIX:-$LATEST_PREFIX}"
FIXED_PREFIX="${FIXED_PREFIX:-$REPO_ROOT/device/out/atl-coverage-r137-20261228/prefix-gapfix}"
APKS_DIR="${ATL_TEST_APKS:-$REPO_ROOT/device/out/atl-20261204/src/atl_test_apks}"
SPIC_APK="${ATL_SPIC_APK:-$REPO_ROOT/device/out/apk/spic-v1.4.0.apk}"
OUT="$DEFAULT_OUT"
TIMEOUT=120
MODE=""
ONLY=""

STRAIN_STEM="spic-v1.4.0"
FLOWER_STEM="views_widgets_samples_flower_finder"
CONTROL_STEM="demo_app"

apk_of() { # <stem> -> APK 路径（spic 在 device/out/apk/，其余两枚在 atl_test_apks）
  case "$1" in
    "$STRAIN_STEM") printf '%s' "$SPIC_APK" ;;
    *) printf '%s' "$APKS_DIR/$1.apk" ;;
  esac
}

# 4 个 gap 补丁（并回入口 = atl-api-impl-patch.sh；顺序固定）
PATCHES=(
  "$REPO_ROOT/atl/api-impl/patches/atl-gap-r69-20261209/0001-ViewGroup-setTransitionGroup-stub.patch"
  "$REPO_ROOT/atl/api-impl/patches/atl-r71-20261209/0001-fragment-lifecycle-dispatch-defer.patch"
  "$REPO_ROOT/atl/api-impl/patches/atl-r74-20261210/0001-windowinsets-inset-stub.patch"
  "$REPO_ROOT/atl/api-impl/patches/atl-r74-20261210/0002-resources-sdk-from-targetSdk.patch"
)

log() { echo "[$SELF] $*" >&2; }
usage() { awk 'NR>1 { if (/^#/) { sub(/^# ?/, ""); print; next } exit }' "$0"; }

attribution_of() { # <verdict.txt> -> stage|attribution 或缺文件时 "missing|missing"
  local vf="$1"
  [ -s "$vf" ] || { printf 'missing|missing\n'; return 0; }
  local st at
  st="$(sed -n 's/^stage=//p' "$vf" | head -1)"
  at="$(sed -n 's/^attribution=//p' "$vf" | head -1)"
  printf '%s|%s\n' "${st:-?}" "${at:-?}"
}

is_ran_ok() { # <run-root> <stem> -> 0/1
  local root="$1" stem="$2" sa st at
  sa="$(attribution_of "$root/$stem/verdict.txt")"
  st="${sa%%|*}"; at="${sa#*|}"
  [ "$st" = "5-window" ] && [ "$at" = "ran_ok" ]
}

# 判据纯函数：打印 "PASS\tok" 或 "FAIL\t<reason>"
criterion_of() {
  local base="$1" fixed="$2"
  if is_ran_ok "$base" "$STRAIN_STEM"; then printf 'FAIL\tbase-not-broken:%s\n' "$STRAIN_STEM"; return 0; fi
  if ! is_ran_ok "$fixed" "$STRAIN_STEM"; then printf 'FAIL\tfixed-not-ran-ok:%s\n' "$STRAIN_STEM"; return 0; fi
  if is_ran_ok "$base" "$FLOWER_STEM"; then printf 'FAIL\tbase-not-broken:%s\n' "$FLOWER_STEM"; return 0; fi
  if ! is_ran_ok "$fixed" "$FLOWER_STEM"; then printf 'FAIL\tfixed-not-ran-ok:%s\n' "$FLOWER_STEM"; return 0; fi
  if ! is_ran_ok "$base" "$CONTROL_STEM" || ! is_ran_ok "$fixed" "$CONTROL_STEM"; then
    printf 'FAIL\tcontrol-regressed:%s\n' "$CONTROL_STEM"; return 0
  fi
  printf 'PASS\tok\n'
}

do_judge() {
  local base="$1" fixed="$2" v
  v="$(criterion_of "$base" "$fixed")"
  printf 'criterion\t%s\t%s\n' "${v%%$'\t'*}" "${v#*$'\t'}"
  [ "${v%%$'\t'*}" = PASS ]
}

mkfake() { # <dir> <stem> <stage> <attribution>
  mkdir -p "$1/$2"
  printf 'apk=%s.apk\nstage=%s\nattribution=%s\ncounters=java=0 fixtures=fake\n' "$2" "$3" "$4" > "$1/$2/verdict.txt"
}

self_test() {
  local tmp pass=0 fail=0
  tmp="$(mktemp -d)"
  # shellcheck disable=SC2064
  trap "rm -rf '$tmp'" EXIT
  st() { if [ "$1" = ok ]; then pass=$((pass+1)); echo "  ok:   $2"; else fail=$((fail+1)); echo "  FAIL: $2"; fi; }

  # C1 POS：两枚 base 坏、fixed 好 + 对照两臂 ran_ok ⇒ PASS
  mkfake "$tmp/c1/base" "$STRAIN_STEM" 4-framework java_class
  mkfake "$tmp/c1/base" "$FLOWER_STEM" 4-framework system_service
  mkfake "$tmp/c1/base" "$CONTROL_STEM" 5-window ran_ok
  mkfake "$tmp/c1/fixed" "$STRAIN_STEM" 5-window ran_ok
  mkfake "$tmp/c1/fixed" "$FLOWER_STEM" 5-window ran_ok
  mkfake "$tmp/c1/fixed" "$CONTROL_STEM" 5-window ran_ok
  local v; v="$(criterion_of "$tmp/c1/base" "$tmp/c1/fixed")"
  [ "$v" = $'PASS\tok' ] && st ok "C1 POS: spic+flower 非 ran_ok→ran_ok、对照不回归 ⇒ PASS" \
    || st fail "C1 POS 失效：得 [$v]"

  # C2 NEG：fixed 臂 spic 仍 java_class ⇒ 必红（固定后也得有牙）
  mkfake "$tmp/c2/base" "$STRAIN_STEM" 4-framework java_class
  mkfake "$tmp/c2/base" "$FLOWER_STEM" 4-framework system_service
  mkfake "$tmp/c2/base" "$CONTROL_STEM" 5-window ran_ok
  mkfake "$tmp/c2/fixed" "$STRAIN_STEM" 4-framework java_class
  mkfake "$tmp/c2/fixed" "$FLOWER_STEM" 5-window ran_ok
  mkfake "$tmp/c2/fixed" "$CONTROL_STEM" 5-window ran_ok
  v="$(criterion_of "$tmp/c2/base" "$tmp/c2/fixed")"
  [ "$v" = $'FAIL\tfixed-not-ran-ok:'"$STRAIN_STEM" ] && st ok "C2 NEG: fixed 臂 spic 仍坏 ⇒ FAIL/fixed-not-ran-ok" \
    || st fail "C2 NEG 失效：得 [$v]"

  # C3 NEG：fixed 臂 flower 仍 system_service ⇒ 必红
  mkfake "$tmp/c3/base" "$STRAIN_STEM" 4-framework java_class
  mkfake "$tmp/c3/base" "$FLOWER_STEM" 4-framework system_service
  mkfake "$tmp/c3/base" "$CONTROL_STEM" 5-window ran_ok
  mkfake "$tmp/c3/fixed" "$STRAIN_STEM" 5-window ran_ok
  mkfake "$tmp/c3/fixed" "$FLOWER_STEM" 4-framework system_service
  mkfake "$tmp/c3/fixed" "$CONTROL_STEM" 5-window ran_ok
  v="$(criterion_of "$tmp/c3/base" "$tmp/c3/fixed")"
  [ "$v" = $'FAIL\tfixed-not-ran-ok:'"$FLOWER_STEM" ] && st ok "C3 NEG: fixed 臂 flower 仍坏 ⇒ FAIL/fixed-not-ran-ok" \
    || st fail "C3 NEG 失效：得 [$v]"

  # C4 NEG：base 臂 spic 本来就 ran_ok（基线圈定错）⇒ FAIL/base-not-broken（防判据被空跑）
  mkfake "$tmp/c4/base" "$STRAIN_STEM" 5-window ran_ok
  mkfake "$tmp/c4/base" "$FLOWER_STEM" 4-framework system_service
  mkfake "$tmp/c4/base" "$CONTROL_STEM" 5-window ran_ok
  mkfake "$tmp/c4/fixed" "$STRAIN_STEM" 5-window ran_ok
  mkfake "$tmp/c4/fixed" "$FLOWER_STEM" 5-window ran_ok
  mkfake "$tmp/c4/fixed" "$CONTROL_STEM" 5-window ran_ok
  v="$(criterion_of "$tmp/c4/base" "$tmp/c4/fixed")"
  [ "$v" = $'FAIL\tbase-not-broken:'"$STRAIN_STEM" ] && st ok "C4 NEG: base 臂 spic 本来就是 ran_ok ⇒ FAIL/base-not-broken" \
    || st fail "C4 NEG 失效：得 [$v]"

  # C5 NEG：demo_app 阴性对照在 fixed 臂回归（非 ran_ok）⇒ FAIL/control-regressed
  mkfake "$tmp/c5/base" "$STRAIN_STEM" 4-framework java_class
  mkfake "$tmp/c5/base" "$FLOWER_STEM" 4-framework system_service
  mkfake "$tmp/c5/base" "$CONTROL_STEM" 5-window ran_ok
  mkfake "$tmp/c5/fixed" "$STRAIN_STEM" 5-window ran_ok
  mkfake "$tmp/c5/fixed" "$FLOWER_STEM" 5-window ran_ok
  mkfake "$tmp/c5/fixed" "$CONTROL_STEM" 4-framework system_service
  v="$(criterion_of "$tmp/c5/base" "$tmp/c5/fixed")"
  [ "$v" = $'FAIL\tcontrol-regressed:'"$CONTROL_STEM" ] && st ok "C5 NEG: demo_app 对照回归 ⇒ FAIL/control-regressed" \
    || st fail "C5 NEG 失效：得 [$v]"

  # C6 工程契约（离线）：4 个 gap 补丁文件在位
  local miss=0 p
  for p in "${PATCHES[@]}"; do [ -s "$p" ] || { miss=1; st fail "C6 缺补丁：$p"; }; done
  [ "$miss" = 0 ] && st ok "C6 契约：4 个 gap 补丁文件在位（r69/r71/r74 ×2）"

  # C7 工程契约（离线）：两个并回脚本在位
  if [ -x "$REPO_ROOT/atl/api-impl/scripts/atl-api-impl-patch.sh" ] && [ -x "$SANDBOX" ]; then
    st ok "C7 契约：atl-api-impl-patch.sh + atl-sandbox.sh 在位"
  else
    st fail "C7 契约：缺并回/沙箱脚本"
  fi

  echo "== self-test: PASS=$pass FAIL=$fail =="
  [ "$fail" = 0 ]
}

do_run() {
  local base="${BASE_DIR:-$OUT/base}" fixed="${FIXED_DIR:-$OUT/fixed}"
  local arm prefix root apk stem
  mkdir -p "$OUT"
  if [ "$ONLY" != fixed ]; then
    arm=base; prefix="$BASE_PREFIX"; root="$base"
    for apk in "$STRAIN_STEM" "$FLOWER_STEM" "$CONTROL_STEM"; do
      stem="$apk"
      [ -f "$(apk_of "$stem")" ] || { echo "[env-unavailable] 缺 APK: $(apk_of "$stem")" >&2; exit 2; }
      [ -s "$root/$stem/verdict.txt" ] && { log "skip base/$stem（已有 verdict）"; continue; }
      log "run base/$stem（prefix=$(basename "$prefix") t=${TIMEOUT}s）"
      ATL_PREFIX="$prefix" ATL_P2_OUT="$root" timeout -k 10 $((TIMEOUT + 120)) \
        bash "$SANDBOX" --run "$(apk_of "$stem")" -t "$TIMEOUT" > "$OUT/base-$stem.log" 2>&1 || true
    done
  fi
  if [ "$ONLY" != base ]; then
    arm=fixed; prefix="$FIXED_PREFIX"; root="$fixed"
    [ -x "$prefix/bin/android-translation-layer" ] || { echo "[env-unavailable] FIXED_PREFIX 不可用: $prefix" >&2; exit 2; }
    for apk in "$STRAIN_STEM" "$FLOWER_STEM" "$CONTROL_STEM"; do
      stem="$apk"
      [ -f "$(apk_of "$stem")" ] || { echo "[env-unavailable] 缺 APK: $(apk_of "$stem")" >&2; exit 2; }
      [ -s "$root/$stem/verdict.txt" ] && { log "skip fixed/$stem（已有 verdict）"; continue; }
      log "run fixed/$stem（prefix=$(basename "$prefix") t=${TIMEOUT}s）"
      ATL_PREFIX="$prefix" ATL_P2_OUT="$root" timeout -k 10 $((TIMEOUT + 120)) \
        bash "$SANDBOX" --run "$(apk_of "$stem")" -t "$TIMEOUT" > "$OUT/fixed-$stem.log" 2>&1 || true
    done
  fi
  do_judge "$base" "$fixed"
}

while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help) usage; exit 0 ;;
    --self-test) MODE=selftest; shift ;;
    --judge) MODE=judge; shift ;;
    --run) MODE=run; shift ;;
    --only-base) ONLY=base; shift ;;
    --only-fixed) ONLY=fixed; shift ;;
    -o|--out) OUT="${2:?--out 需要值}"; shift 2 ;;
    -t|--timeout) TIMEOUT="${2:?--timeout 需要值}"; shift 2 ;;
    --base-prefix) BASE_PREFIX="${2:?--base-prefix 需要值}"; shift 2 ;;
    --fixed-prefix) FIXED_PREFIX="${2:?--fixed-prefix 需要值}"; shift 2 ;;
    --base-dir) BASE_DIR="${2:?--base-dir 需要值}"; shift 2 ;;
    --fixed-dir) FIXED_DIR="${2:?--fixed-dir 需要值}"; shift 2 ;;
    -*) echo "[usage] 未知选项: $1（--help）" >&2; exit 2 ;;
    *)
      if [ -z "${BASE_DIR:-}" ]; then BASE_DIR="$1"; shift
      elif [ -z "${FIXED_DIR:-}" ]; then FIXED_DIR="$1"; shift
      else echo "[usage] 多余参数: $1（--help）" >&2; exit 2; fi ;;
  esac
done

case "${MODE:-}" in
  selftest) self_test; exit $? ;;
  judge)
    [ -n "${BASE_DIR:-}" ] && [ -n "${FIXED_DIR:-}" ] || { echo "[usage] --judge 需要两个目录: <base-dir> <fixed-dir>" >&2; exit 2; }
    do_judge "$BASE_DIR" "$FIXED_DIR"; exit $? ;;
  run) do_run; exit $? ;;
  *) echo "[usage] 什么都没有做（--self-test / --judge / --run 选一个）" >&2; exit 2 ;;
esac
