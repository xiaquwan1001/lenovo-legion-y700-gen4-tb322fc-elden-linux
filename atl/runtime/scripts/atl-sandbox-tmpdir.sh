#!/usr/bin/env bash
# atl-sandbox-tmpdir.sh — ATL 功能面判据：沙箱必须固定 TMPDIR=/tmp（宿主 TMPDIR 不得泄漏进 bwrap）
#
# 背景（2026-12-15 第 104 轮 lane A，atl/runtime/reports/atl-func-r104-20261215.md）：
#   `atl/runtime/scripts/atl-sandbox.sh` 把 per-apk 可写区 `SB_TMP` bind 到沙箱 `/tmp`，但没设置 TMPDIR；
#   宿主 TMPDIR 若指向一个未 bind 的目录（本机 agent shell 实测 = `~/.cache/pi-tmp`），
#   继承进沙箱后 GdkPixbuf 解码图片失败 ⇒ `gdk_texture_new_for_pixbuf(NULL)` ⇒
#   `BitmapDrawable.inflate` 抛 `<bitmap> needs a valid 'src' attribute` ⇒
#   `com.leocardz.multitouch.test_19` 从 `5-window/ran_ok` 跌到 `4-framework/system_service`。
#   修法 = bwrap argv 加 `--setenv TMPDIR /tmp`（= SB_TMP），沙箱自洽、不看宿主 TMPDIR。
#
# 判据（`criterion_check <argv.txt> <verdict.txt>`）：
#   PASS ⇔ ① argv 含 `--setenv TMPDIR /tmp`（固定到沙箱可写区）
#            ② verdict 含 `stage=5-window` 且 `attribution=ran_ok`
#   两条缺一即 FAIL，并给出 reason（`no-tmpdir-pin` / `not-ran-ok`）。
#
# 用法：
#   atl/runtime/scripts/atl-sandbox-tmpdir.sh --self-test            # 全离线：判据正/负对照 + argv 契约（零窗口）
#   atl/runtime/scripts/atl-sandbox-tmpdir.sh --run -o <outdir> [--apk <apk>] [--atl-prefix <prefix>] [-t 秒]
#                                                        # 真跑 A/B（基线脚本 vs 当前脚本，同一 APK）
#   选项：--baseline-script <path>（默认 device/out/atl-func-r104-20261215/baseline/scripts/atl-sandbox-prefix-fix.sh，
#         即 104 轮修前的 `git show HEAD:atl/runtime/scripts/atl-sandbox.sh` 副本）、--profile（默认 lob-remake）
#   退出码：0 = 判据 PASS（--run 时 = 阴性对照红 + 修复档绿）/ 1 = FAIL / 2 = 环境不可用
set -uo pipefail

SELF="$(basename "$0")"
REPO_ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
FIXED_SCRIPT="$REPO_ROOT/atl/runtime/scripts/atl-sandbox.sh"
BASELINE_SCRIPT="$REPO_ROOT/device/out/atl-func-r104-20261215/baseline/scripts/atl-sandbox-prefix-fix.sh"
APK="${ATL_TMPDIR_APK:-$REPO_ROOT/device/out/atl-20261204/src/atl_test_apks/com.leocardz.multitouch.test_19.apk}"
ATL_PREFIX="${ATL_PREFIX:-$REPO_ROOT/device/out/atl-offset-size-20261214/prefix}"
OUT="${ATL_FUNC_OUT:-$REPO_ROOT/device/out/atl-func-r104-20261215/tmpdir-check}"
PROFILE=lob-remake
TIMEOUT=50
DO_RUN=0
DO_SELF_TEST=0

log() { echo "[$SELF] $*" >&2; }
usage() { awk 'NR>1 { if (/^#/) { sub(/^# ?/, ""); print; next } exit }' "$0"; }

# 判据纯函数：$1=argv 文本文件（--dry-run 输出或已落盘 argv.txt） $2=verdict.txt
# 输出：PASS|FAIL<TAB>reason
criterion_check() {
  local argvf="$1" verdictf="$2"
  if ! grep -qF -- '--setenv TMPDIR /tmp' "$argvf" 2>/dev/null; then
    printf 'FAIL\tno-tmpdir-pin\n'
    return 0
  fi
  if ! grep -q '^stage=5-window$' "$verdictf" 2>/dev/null \
     || ! grep -q '^attribution=ran_ok$' "$verdictf" 2>/dev/null; then
    printf 'FAIL\tnot-ran-ok\n'
    return 0
  fi
  printf 'PASS\tok\n'
}

self_test() {
  local tmp pass=0 fail=0
  tmp="$(mktemp -d)"
  # shellcheck disable=SC2064
  trap "rm -rf '$tmp'" EXIT
  st() { if [ "$1" = ok ]; then pass=$((pass+1)); echo "  ok:   $2"; else fail=$((fail+1)); echo "  FAIL: $2"; fi; }

  # C1 POS：argv 有 pin + verdict 5-window/ran_ok ⇒ PASS
  printf -- '  bwrap ... --setenv TMPDIR /tmp -- /bin/atl app.apk\n' > "$tmp/argv-pos.txt"
  printf 'stage=5-window\nattribution=ran_ok\ncounters=java=0\n' > "$tmp/verdict-pos.txt"
  local v; v="$(criterion_check "$tmp/argv-pos.txt" "$tmp/verdict-pos.txt")"
  [ "$v" = $'PASS\tok' ] && st ok "C1 POS: argv 有 pin + 5-window/ran_ok ⇒ PASS" \
    || st fail "C1 POS 失效：得 [$v]"

  # C2 NEG：verdict 是绿的，但 argv 缺 pin ⇒ 必 FAIL/no-tmpdir-pin（证明 pin 要求有牙）
  printf -- '  bwrap ... --bind /x/tmp /tmp -- /bin/atl app.apk\n' > "$tmp/argv-nopin.txt"
  v="$(criterion_check "$tmp/argv-nopin.txt" "$tmp/verdict-pos.txt")"
  [ "$v" = $'FAIL\tno-tmpdir-pin' ] && st ok "C2 NEG: argv 缺 TMPDIR pin ⇒ FAIL/no-tmpdir-pin" \
    || st fail "C2 NEG 失效：得 [$v]"

  # C3 NEG：argv 有 pin，但 APK 掉在 4-framework/system_service ⇒ 必 FAIL/not-ran-ok
  printf 'stage=4-framework\nattribution=system_service\ncounters=java=0\n' > "$tmp/verdict-bad.txt"
  v="$(criterion_check "$tmp/argv-pos.txt" "$tmp/verdict-bad.txt")"
  [ "$v" = $'FAIL\tnot-ran-ok' ] && st ok "C3 NEG: 4-framework/system_service ⇒ FAIL/not-ran-ok" \
    || st fail "C3 NEG 失效：得 [$v]"

  # C4 工程契约（离线）：当前脚本 --dry-run 的 argv 真的含 pin
  if ATL_PREFIX="$ATL_PREFIX" bash "$FIXED_SCRIPT" --dry-run "$APK" > "$tmp/argv-fixed.txt" 2>&1 \
     && grep -qF -- '--setenv TMPDIR /tmp' "$tmp/argv-fixed.txt"; then
    st ok "C4 FIXED --dry-run argv 含 --setenv TMPDIR /tmp"
  else
    st fail "C4 FIXED --dry-run 缺 pin（前缀/APK 不在？见 $tmp/argv-fixed.txt）"
  fi

  # C5 阴性对照（离线）：修前脚本副本 --dry-run 的 argv 必须缺 pin（否则 A/B 基线不成立）
  if [ -f "$BASELINE_SCRIPT" ]; then
    # 基线副本放在 device/out/ 下，其 REPO_ROOT 推导与 scripts/ 不同 ⇒ 显式给两份物料根（dry-run 只需它们存在）
    if ATL_PREFIX="$ATL_PREFIX" \
       ATL_ART_OUT="$REPO_ROOT/device/out/atl-20261204/src/art_standalone/out/host/linux-x86" \
       ATL_TEST_APKS="$REPO_ROOT/device/out/atl-20261204/src/atl_test_apks" \
       bash "$BASELINE_SCRIPT" --dry-run "$APK" > "$tmp/argv-base.txt" 2>&1 \
       && ! grep -qF -- '--setenv TMPDIR /tmp' "$tmp/argv-base.txt"; then
      st ok "C5 NEG: 基线脚本 argv 不含 TMPDIR pin（A/B 的单变量成立）"
    else
      st fail "C5 NEG 失效：基线脚本也带 pin 或 dry-run 失败"
    fi
  else
    st fail "C5 NEG 缺基线脚本副本：$BASELINE_SCRIPT"
  fi

  echo "== self-test: PASS=$pass FAIL=$fail =="
  [ "$fail" = 0 ]
}

run_ab() {
  command -v vscreen >/dev/null || { echo "[env-unavailable] 缺 vscreen" >&2; exit 2; }
  [ -x "$ATL_PREFIX/bin/android-translation-layer" ] || { echo "[env-unavailable] ATL_PREFIX 不可用: $ATL_PREFIX" >&2; exit 2; }
  [ -f "$APK" ] || { echo "[env-unavailable] APK 不存在: $APK" >&2; exit 2; }
  [ -f "$BASELINE_SCRIPT" ] || { echo "[env-unavailable] 缺基线脚本: $BASELINE_SCRIPT" >&2; exit 2; }
  mkdir -p "$OUT"
  local arm script rc v argv verdict row
  printf 'arm\tscript\trc\tverdict\treason\n' > "$OUT/summary.tsv"
  local overall=0
  for arm in baseline fixed; do
    if [ "$arm" = baseline ]; then script="$BASELINE_SCRIPT"; else script="$FIXED_SCRIPT"; fi
    log "run $arm：$(basename "$script")（APK=$(basename "$APK") profile=$PROFILE t=${TIMEOUT}s）"
    ATL_PREFIX="$ATL_PREFIX" ATL_P2_OUT="$OUT/$arm" \
      ATL_ART_OUT="$REPO_ROOT/device/out/atl-20261204/src/art_standalone/out/host/linux-x86" \
      ATL_TEST_APKS="$REPO_ROOT/device/out/atl-20261204/src/atl_test_apks" \
      timeout -k 10 $((TIMEOUT + 120)) bash "$script" --run "$APK" -p "$PROFILE" -t "$TIMEOUT" \
      > "$OUT/$arm.log" 2>&1
    rc=$?
    local stem; stem="$(basename "$APK" .apk)"
    verdict="$OUT/$arm/$stem/verdict.txt"
    printf -- '  bwrap %s\n' "$(cat "$OUT/$arm/$stem/bwrap-argv.txt" 2>/dev/null | tr '\n' ' ')" > "$OUT/$arm.argv.txt"
    if [ -f "$verdict" ]; then
      v="$(criterion_check "$OUT/$arm.argv.txt" "$verdict")"
    else
      v=$'FAIL\tno-verdict'
    fi
    row="$arm\t$(basename "$script")\t$rc\t${v%%$'\t'*}\t${v#*$'\t'}"
    printf '%b\n' "$row" >> "$OUT/summary.tsv"
    log "  $arm: rc=$rc verdict=$v"
    if [ "$arm" = baseline ] && [ "${v%%$'\t'*}" = FAIL ]; then :; else
      [ "$arm" = fixed ] && [ "${v%%$'\t'*}" = PASS ] && continue
      overall=1
    fi
  done
  cat "$OUT/summary.tsv"
  return "$overall"
}

while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help) usage; exit 0 ;;
    --self-test) DO_SELF_TEST=1; shift ;;
    --run) DO_RUN=1; shift ;;
    -o|--out) OUT="${2:?--out 需要值}"; shift 2 ;;
    --apk) APK="${2:?--apk 需要值}"; shift 2 ;;
    --atl-prefix) ATL_PREFIX="${2:?--atl-prefix 需要值}"; shift 2 ;;
    --baseline-script) BASELINE_SCRIPT="${2:?--baseline-script 需要值}"; shift 2 ;;
    -p|--profile) PROFILE="${2:?--profile 需要值}"; shift 2 ;;
    -t|--timeout) TIMEOUT="${2:?--timeout 需要值}"; shift 2 ;;
    -*) echo "[usage] 未知选项: $1（--help）" >&2; exit 2 ;;
    *) echo "[usage] 多余参数: $1（--help）" >&2; exit 2 ;;
  esac
done

if [ "$DO_SELF_TEST" = 1 ]; then self_test; exit $?; fi
if [ "$DO_RUN" = 1 ]; then run_ab; exit $?; fi
echo "[usage] 什么都没有做（--self-test / --run 选一个）" >&2
exit 2
