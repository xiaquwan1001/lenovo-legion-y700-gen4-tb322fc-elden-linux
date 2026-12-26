#!/usr/bin/env bash
# atl-webview-dialogs-real-apk.sh — 真实第三方 APK 卡点判据（WebChromeClient JS 对话框回调）
#
# 真实 APK：Accelerrace（org.asafonov.accelerace v0.12，F-Droid 官方仓库）
#   sha256 fe705a1599e6ce0c86f6a288bc361c9ffb3f6885dcfcc0baacca1921fe7a5a9e
#   来源 https://f-droid.org/repo/org.asafonov.accelerace_12.apk
#   源码 https://github.com/asafonov/accelerace （F-Droid src: org.asafonov.accelerace_12_src.tar.gz）
# 为何命中：MainActivity 装 MyWebChromeClient（覆写 onJsAlert/onJsConfirm/onJsPrompt，弹
#   android.app.AlertDialog），并 loadUrl("file:///android_asset/index.html")；assets/main.js
#   在撞车时调用 confirm('Game over. Start again?')。游戏自动开局、无需点击，撞车即触发 JS confirm。
#   · 未修前缀：WebView 没接 script-dialog ⇒ MyWebChromeClient 回调不被调用，JS 卡在 WebKitGTK 自带
#     的页内默认对话框（"JavaScript - android-asset:///assets/index.html" / "Game over. Start again?"），
#     画面冻结（连续帧逐字节相同）。
#   · 已修前缀：script-dialog → WebView.internalScriptDialog → MyWebChromeClient.onJsConfirm，
#     ATL 的 AlertDialog.Builder 打出 setTitle/setMessage/setPositiveButton/setNegativeButton。
#     （附带边界：该回调之后 App 的 Builder 还调 setOnDismissListener，ATL 无此方法 ⇒
#      NoSuchMethodError/ART abort；是独立缺口，不属本判据。）
#
# 两臂（同 APK、同 profile、同夹具 env，只差 ATL 前缀）：
#   real-baseline = 未修前缀（prefix-base）→ 期望 FAIL / dialog-callbacks-missing
#   real-fixed    = 已修前缀（prefix）      → 期望 PASS / webview-dialogs-ok
#
# 用法：
#   atl/webview/scripts/atl-webview-dialogs-real-apk.sh --run        # 跑两臂 + 抓 baseline 冻结帧
#   atl/webview/scripts/atl-webview-dialogs-real-apk.sh --self-test  # 全离线自检（正/负对照 + 坏值必红 + 臂契约 + 单变量 + 环境阴性）
#   atl/webview/scripts/atl-webview-dialogs-real-apk.sh --check-apk  # 只校验真实 APK sha256
# 选项：
#   -o/--out <目录>（默认 device/out/atl-webview-dialogs-real-apk-20261222）
#   --base-prefix <未修前缀>（默认 device/out/atl-webview-dialogs-20261221/prefix-base）
#   --atl-prefix <已修前缀>（默认 device/out/atl-webview-dialogs-20261221/prefix）
#   --apk <APK 路径>（默认 <out>/apk/org.asafonov.accelerace_12.apk）
#   -p/--profile <profile>（默认 lob-remake）
#   -t/--timeout <秒>（默认 50；baseline 需活到撞车并冻结）
#   --arms "<臂列表>"（默认 real-baseline real-fixed）
# 退出码：0 = 两臂契约全符合；1 = 任一臂契约不符/不达预期（读数照落盘）；2 = 环境不可用
set -uo pipefail

SELF="$(basename "$0")"
REPO_ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
UTC_DATE="$(date -u +%Y%m%d)"
OUT="${ATL_REAL_APK_OUT:-$REPO_ROOT/device/out/atl-webview-dialogs-real-apk-20261222}"
BASE_PREFIX="${ATL_REAL_APK_BASE_PREFIX:-$REPO_ROOT/device/out/atl-webview-dialogs-20261221/prefix-base}"
FIXED_PREFIX="${ATL_REAL_APK_PREFIX:-$REPO_ROOT/device/out/atl-webview-dialogs-20261221/prefix}"
ART_OUT="${ATL_ART_OUT:-$REPO_ROOT/device/out/atl-20261204/src/art_standalone/out/host/linux-x86}"
PROFILE=lob-remake
TIMEOUT=50
ARMS="real-baseline real-fixed"
DO_RUN=0
DO_SELF_TEST=0
DO_CHECK_APK=0
APK_OVERRIDE=""

DATA_APK_NAME="org.asafonov.accelerace_12.apk"
# 真实 APK 在日志里打出的固定文本（判据按逐字比较）
EXPECT_PKG_ACT="org.asafonov.accelerace/.MainActivity"
EXPECT_TITLE="asafonov.org"
EXPECT_MSG="Game over. Start again?"
EXPECT_POSITIVE="OK"
EXPECT_NEGATIVE="Cancel"

# 两臂共同夹具环境（两臂一致，不是 A/B 变量）；口径与 atl/webview/scripts/atl-webview-dialogs.sh 相同
WEBKIT_FIXTURE_ENV="WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS=1 ATL_UGLY_ENABLE_WEBVIEW=1"
# baseline 截图采样时刻（秒；从拉起 atl-sandbox 起算）
SHOT_TIMES="20 30 40 45"

log() { echo "[$SELF] $*" >&2; }
die_env() { echo "[env-unavailable] $*" >&2; exit 2; }
usage() { awk 'NR>1 { if (/^#/) { sub(/^# ?/, ""); print; next } exit }' "$0"; }

# 臂 → APK（real-baseline 与 real-fixed 用同一枚 APK）
arm_apk() {
  case "$1" in
    real-baseline|real-fixed) printf '%s' "${APK_OVERRIDE:-$OUT/apk/$DATA_APK_NAME}" ;;
    *) return 1 ;;
  esac
}
# 单变量：只差 ATL 前缀
arm_prefix() {
  case "$1" in
    real-baseline) printf '%s' "$BASE_PREFIX" ;;
    real-fixed) printf '%s' "$FIXED_PREFIX" ;;
    *) return 1 ;;
  esac
}
arm_env() {
  case "$1" in
    real-baseline|real-fixed) printf '%s' "$WEBKIT_FIXTURE_ENV" ;;
    *) return 1 ;;
  esac
}

# ---------- 日志清理（去 NUL：ART 会在行前塞 \0，r109 实测） ----------
clean_log() { # $1=原日志 $2=清洗后输出
  python3 - "$1" "$2" <<'PY'
import sys
with open(sys.argv[1], "rb") as f, open(sys.argv[2], "wb") as o:
    for raw in f:
        o.write(raw.replace(b"\x00", b""))
PY
}

# 连续帧冻结判据：shots 目录里最后两张 shot-*.png 逐字节相同 ⇒ frozen
# stdout: "<frozen|unfrozen|unknown>\t<md5列表>"
frames_state() { # $1=shots 目录
  local dir="$1" files md5s last prev
  files="$(ls "$dir"/shot-*.png 2>/dev/null | sort | tr '\n' ' ' || true)"
  if [ -z "${files// /}" ]; then printf 'unknown\tno-frames'; return 0; fi
  # shellcheck disable=SC2086
  md5s="$(md5sum $files 2>/dev/null | awk '{print $1}' | tr '\n' ' ' || true)"
  local -a arr=()
  # shellcheck disable=SC2206
  arr=($md5s)
  if [ "${#arr[@]}" -lt 2 ]; then printf 'unknown\t%s' "$md5s"; return 0; fi
  last="${arr[${#arr[@]}-1]}"; prev="${arr[${#arr[@]}-2]}"
  if [ "$last" = "$prev" ]; then printf 'frozen\t%s' "$md5s"; else printf 'unfrozen\t%s' "$md5s"; fi
}

# ---------- 判据（纯函数） ----------
# verdict_of <log> <arm> <shots-dir> → stdout: "<PASS|FAIL>\t<reason>\t<detail>"
verdict_of() {
  local logf="$1" arm="$2" shots="$3"
  local cl; cl="$(mktemp)" || { printf 'FAIL\tinternal-error\tmktemp failed\n'; return 0; }
  clean_log "$logf" "$cl" 2>/dev/null || : > "$cl"

  has() { grep -qxF -- "$1" "$cl"; }
  has_sub() { grep -qF -- "$1" "$cl"; }
  cnt() { grep -cF -- "$1" "$cl" || true; }

  local started=0
  if has_sub "$EXPECT_PKG_ACT" && has_sub '- onCreate - yay!' && has_sub '- onResume - yay!'; then started=1; fi

  local l_ctor='making an AlertDialog$Builder as we speak, my word!'
  local l_title="AlertDialog.Builder setTitle called with: '$EXPECT_TITLE'"
  local l_bmsg="AlertDialog.Builder setMessage called with: '$EXPECT_MSG'"
  local l_dmsg="AlertDialog setMessage called with: '$EXPECT_MSG'"
  local l_pos="AlertDialog.Builder setPositiveButton called with text: '$EXPECT_POSITIVE'"
  local l_neg="AlertDialog.Builder setNegativeButton called with text: '$EXPECT_NEGATIVE'"
  local f_onjs='org.asafonov.accelerace.MyWebChromeClient.onJsConfirm'
  local f_disp='android.webkit.WebView.internalScriptDialog'

  local dlgn=0
  has "$l_ctor" && dlgn=$((dlgn + 1))
  has "$l_title" && dlgn=$((dlgn + 1))
  has "$l_bmsg" && dlgn=$((dlgn + 1))
  has "$l_dmsg" && dlgn=$((dlgn + 1))
  has "$l_pos" && dlgn=$((dlgn + 1))
  has "$l_neg" && dlgn=$((dlgn + 1))
  has_sub "$f_onjs" && dlgn=$((dlgn + 1))

  local fs frozen fmd5
  fs="$(frames_state "$shots")"; frozen="${fs%%$'\t'*}"; fmd5="${fs#*$'\t'}"

  case "$arm" in
    real-fixed)
      if [ "$started" != 1 ]; then
        printf 'FAIL\tno-app-start\tApp did not reach onCreate/onResume (%s)\n' "$EXPECT_PKG_ACT"; rm -f "$cl"; return 0
      fi
      if ! has "$l_ctor"; then
        printf 'FAIL\tdialog-callbacks-missing\tno AlertDialog.Builder line (onJsConfirm not dispatched)\n'; rm -f "$cl"; return 0
      fi
      if ! has "$l_title"; then
        printf 'FAIL\tdialog-mismatch\texpected: %s\n' "$l_title"; rm -f "$cl"; return 0
      fi
      if ! has "$l_bmsg"; then
        printf 'FAIL\tdialog-mismatch\texpected: %s\n' "$l_bmsg"; rm -f "$cl"; return 0
      fi
      if ! has "$l_dmsg"; then
        printf 'FAIL\tdialog-mismatch\texpected: %s\n' "$l_dmsg"; rm -f "$cl"; return 0
      fi
      if ! has "$l_pos"; then
        printf 'FAIL\tdialog-mismatch\texpected: %s\n' "$l_pos"; rm -f "$cl"; return 0
      fi
      if ! has "$l_neg"; then
        printf 'FAIL\tdialog-mismatch\texpected: %s\n' "$l_neg"; rm -f "$cl"; return 0
      fi
      if ! has_sub "$f_onjs"; then
        printf 'FAIL\tdispatch-frame-missing\tno stack frame %s\n' "$f_onjs"; rm -f "$cl"; return 0
      fi
      if ! has_sub "$f_disp"; then
        printf 'FAIL\tdispatch-frame-missing\tno stack frame %s\n' "$f_disp"; rm -f "$cl"; return 0
      fi
      printf 'PASS\twebview-dialogs-ok\tonJsConfirm dispatched with message="%s" (title=%s positive=%s negative=%s)\n' \
        "$EXPECT_MSG" "$EXPECT_TITLE" "$EXPECT_POSITIVE" "$EXPECT_NEGATIVE"
      ;;
    real-baseline)
      if [ "$started" != 1 ]; then
        printf 'FAIL\tno-app-start\tApp did not reach onCreate/onResume\n'; rm -f "$cl"; return 0
      fi
      if [ "$dlgn" -gt 0 ]; then
        printf 'PASS\tunexpected-dialog-callbacks\tunpatched prefix produced %s dialog markers (single-variable premise broken)\n' "$dlgn"
        rm -f "$cl"; return 0
      fi
      if [ "$frozen" = frozen ]; then
        printf 'FAIL\tdialog-callbacks-missing\tApp started; 0 dialog markers; frames frozen at game-over confirm (md5=%s)\n' "$fmd5"
        rm -f "$cl"; return 0
      fi
      printf 'FAIL\tstall-unconfirmed\tApp started; 0 dialog markers; frames %s (md5=%s) — game-over not observed\n' "$frozen" "$fmd5"
      ;;
    *)
      printf 'FAIL\tunknown-arm\tarm=%s\n' "$arm"
      ;;
  esac
  rm -f "$cl"
}

arm_contract() { # $1=arm $2=verdict $3=reason; stdout=ok|mismatch
  case "$1" in
    real-baseline) { [ "$2" = FAIL ] && [ "$3" = dialog-callbacks-missing ]; } && echo ok || echo mismatch ;;
    real-fixed)    { [ "$2" = PASS ] && [ "$3" = webview-dialogs-ok ]; } && echo ok || echo mismatch ;;
    *) echo mismatch ;;
  esac
}

# ---------- APK sha 校验 ----------
APK_SHA=""
verify_apk_sha() { # $1=apk
  local apk="$1" manifest="$OUT/real-apks.sha256" want
  APK_SHA="$(sha256sum "$apk" 2>/dev/null | cut -d' ' -f1)"
  [ -n "$APK_SHA" ] || { log "算不出 $(basename "$apk") 的 sha256"; return 2; }
  [ -f "$manifest" ] || { log "缺清单 $manifest（真实 APK 清单：sha256 见报告；实际 sha256=$APK_SHA）"; return 2; }
  want="$(awk -v b="$(basename "$apk")" '$2 == b { print $1; exit }' "$manifest")"
  [ -n "$want" ] || { log "清单 $manifest 里没有 $(basename "$apk")；实际 sha256=$APK_SHA"; return 2; }
  if [ "$want" != "$APK_SHA" ]; then
    log "APK sha 不符: $(basename "$apk") 实际=$APK_SHA ≠ 清单=$want"
    return 2
  fi
  return 0
}

# ---------- 单臂 ----------
run_one() { # $1=arm
  local arm="$1"
  local apk; apk="$(arm_apk "$arm")" || { log "未知臂 $arm"; return 2; }
  local prefix; prefix="$(arm_prefix "$arm")" || { log "未知臂 $arm"; return 2; }
  local envspec; envspec="$(arm_env "$arm")" || { log "未知臂 $arm"; return 2; }
  local rundir="$OUT/run-$arm"
  [ -f "$apk" ] || { log "缺真实 APK: $apk（见报告来源 URL + sha256）"; return 2; }
  verify_apk_sha "$apk" || return 2
  [ -d "$prefix/lib/x86_64-linux-gnu/java/dex/android_translation_layer" ] \
    || { log "前缀不像 ATL 前缀: $prefix"; return 2; }
  command -v vscreen >/dev/null || die_env "找不到 vscreen（无头显示入口）"
  command -v grim >/dev/null || die_env "找不到 grim（抓页内默认对话框/冻结帧证据）"

  rm -rf "$rundir"; mkdir -p "$rundir/shots" || die_env "建不了 $rundir"
  local stem="${DATA_APK_NAME%.apk}"
  log "跑 $arm（apk=$(basename "$apk") prefix=$prefix profile=$PROFILE timeout=${TIMEOUT}s env=[$envspec]）→ $rundir"

  # shellcheck disable=SC2086
  env $envspec ATL_PREFIX="$prefix" ATL_P2_OUT="$rundir" \
      timeout -k 10 $((TIMEOUT + 45)) \
      bash "$REPO_ROOT/atl/runtime/scripts/atl-sandbox.sh" --run -t "$TIMEOUT" -p "$PROFILE" "$apk" \
      > "$rundir/sandbox.out" 2>&1 &
  local sand_pid=$!

  # 后台抓帧：只读 vscreen profile 的 wayland socket，与 ATL 并行
  (
    vsrun="/tmp/vscreen/$PROFILE/run"
    start="$(date +%s)"
    for s in $SHOT_TIMES; do
      while [ $(( $(date +%s) - start )) -lt "$s" ]; do sleep 1; done
      ws="$(ls "$vsrun"/wayland-* 2>/dev/null | grep -v '\.lock$' | head -1)"
      [ -n "$ws" ] || continue
      XDG_RUNTIME_DIR="$vsrun" WAYLAND_DISPLAY="$(basename "$ws")" \
        timeout -k 5 10 grim "$rundir/shots/shot-$(printf '%03d' "$s")s.png" >/dev/null 2>&1 || true
    done
  ) &
  local cap_pid=$!

  local run_rc=0
  wait "$sand_pid" || run_rc=$?
  kill "$cap_pid" 2>/dev/null || true
  wait "$cap_pid" 2>/dev/null || true

  local logf; logf="$(find "$rundir" -name atl.log -path '*/raw/*' 2>/dev/null | head -1)"
  [ -n "$logf" ] || { log "缺 raw/atl.log（sandbox_rc=$run_rc；见 $rundir/sandbox.out）⇒ 环境不可用"; return 2; }

  local verdict reason detail
  IFS=$'\t' read -r verdict reason detail <<<"$(verdict_of "$logf" "$arm" "$rundir/shots")"
  local contract; contract="$(arm_contract "$arm" "$verdict" "$reason")"

  # 沙箱回执 + 附带边界（跟进缺口：AlertDialog.Builder.setOnDismissListener 缺方法）
  local stages stage appr win atl_rc followup="none"
  stages="$(find "$rundir" -name stages.tsv 2>/dev/null | head -1)"
  stage="?"; appr="?"; win="?"
  if [ -n "$stages" ]; then
    IFS=$'\t' read -r _ stage appr _ _ _ win _ < <(sed -n '2p' "$stages")
  fi
  atl_rc="$(grep -aoE 'atl_rc=[0-9]+' "$logf" 2>/dev/null | tail -1 | cut -d= -f2 || true)"
  if grep -aq 'setOnDismissListener' "$logf" 2>/dev/null && grep -aq 'NoSuchMethodError' "$logf" 2>/dev/null; then
    followup="alertdialog-builder-missing-setOnDismissListener"
  fi
  local fs frozen fmd5
  fs="$(frames_state "$rundir/shots")"; frozen="${fs%%$'\t'*}"; fmd5="${fs#*$'\t'}"

  {
    printf 'arm=%s\n' "$arm"
    printf 'verdict=%s\n' "$verdict"
    printf 'reason=%s\n' "$reason"
    printf 'detail=%s\n' "$detail"
    printf 'contract=%s\n' "$contract"
    printf 'apk=%s\n' "$(basename "$apk")"
    printf 'apk_sha256=%s\n' "$APK_SHA"
    printf 'env_spec=%s\n' "$envspec"
    printf 'atl_prefix=%s\n' "$prefix"
    printf 'sandbox_rc=%s\n' "$run_rc"
    printf 'sandbox_stage=%s\n' "$stage"
    printf 'sandbox_attribution=%s\n' "$appr"
    printf 'window_hit=%s\n' "$win"
    printf 'atl_rc=%s\n' "${atl_rc:-?}"
    printf 'frames_state=%s\n' "$frozen"
    printf 'frames_md5=%s\n' "$fmd5"
    printf 'followup_gap=%s\n' "$followup"
    printf 'atl_log=%s\n' "$logf"
    printf 'shots=%s\n' "$rundir/shots"
  } > "$rundir/verdict.txt"
  log "$arm → $verdict/$reason（contract=$contract frames=$frozen window_hit=$win followup=$followup）"
  [ "$contract" = ok ]
}

# ---------- 双臂 ----------
do_run() {
  [ -d "$ART_OUT/lib64" ] || die_env "art 产物目录不存在: $ART_OUT（export ATL_ART_OUT=…）"
  [ -d "$BASE_PREFIX/lib/x86_64-linux-gnu/java/dex/android_translation_layer" ] \
    || die_env "未修前缀不可用: $BASE_PREFIX"
  [ -d "$FIXED_PREFIX/lib/x86_64-linux-gnu/java/dex/android_translation_layer" ] \
    || die_env "已修前缀不可用: $FIXED_PREFIX"
  mkdir -p "$OUT" || die_env "建不了 $OUT"

  # APK 单变量 + 前缀单变量证据落盘
  local apk; apk="$(arm_apk real-fixed)"
  [ -f "$apk" ] || die_env "缺真实 APK: $apk"
  verify_apk_sha "$apk" || exit 2
  {
    printf '# 真实 APK（%s，sha256）\n' "$UTC_DATE"
    printf '%s  %s\n' "$APK_SHA" "$(basename "$apk")"
    printf '# 未修/已修前缀的 3 个产物（%s，sha256）\n' "$UTC_DATE"
    for f in \
      "$BASE_PREFIX/lib/x86_64-linux-gnu/java/dex/android_translation_layer/api-impl.jar" \
      "$BASE_PREFIX/lib/x86_64-linux-gnu/java/dex/android_translation_layer/natives/libtranslation_layer_main.so" \
      "$BASE_PREFIX/bin/android-translation-layer" \
      "$FIXED_PREFIX/lib/x86_64-linux-gnu/java/dex/android_translation_layer/api-impl.jar" \
      "$FIXED_PREFIX/lib/x86_64-linux-gnu/java/dex/android_translation_layer/natives/libtranslation_layer_main.so" \
      "$FIXED_PREFIX/bin/android-translation-layer"; do
      sha256sum "$f"
    done
  } > "$OUT/real-apk-artifacts.sha256"
  LC_ALL=C diff -rq --no-dereference "$BASE_PREFIX" "$FIXED_PREFIX" > "$OUT/prefix-vs-base.diff" 2>&1 || true
  log "prefix-base vs prefix 差异文件数（应只 3 个产物）：$(grep -c ' differ$' "$OUT/prefix-vs-base.diff" 2>/dev/null || true)"

  local arm rc_arm envfail=0 anyfail=0
  {
    printf 'arm\tverdict\treason\tcontract\tapk\tapk_sha256\tenv_spec\tframes_state\twindow_hit\tfollowup_gap\n'
  } > "$OUT/summary.tsv"
  for arm in $ARMS; do
    run_one "$arm"; rc_arm=$?
    [ "$rc_arm" -ge 2 ] && envfail=1
    [ "$rc_arm" = 1 ] && anyfail=1
    local vf="$OUT/run-$arm/verdict.txt"
    printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
      "$arm" \
      "$(sed -n 's/^verdict=//p' "$vf" 2>/dev/null)" \
      "$(sed -n 's/^reason=//p' "$vf" 2>/dev/null)" \
      "$(sed -n 's/^contract=//p' "$vf" 2>/dev/null)" \
      "$(sed -n 's/^apk=//p' "$vf" 2>/dev/null)" \
      "$(sed -n 's/^apk_sha256=//p' "$vf" 2>/dev/null)" \
      "$(sed -n 's/^env_spec=//p' "$vf" 2>/dev/null)" \
      "$(sed -n 's/^frames_state=//p' "$vf" 2>/dev/null)" \
      "$(sed -n 's/^window_hit=//p' "$vf" 2>/dev/null)" \
      "$(sed -n 's/^followup_gap=//p' "$vf" 2>/dev/null)" \
      >> "$OUT/summary.tsv"
  done
  cat "$OUT/summary.tsv"
  if [ "$envfail" = 1 ]; then
    log "环境不可用（臂 $ARMS；APK/前缀缺件或陈旧，未产出完整判据）"
    return 2
  fi
  if [ "$anyfail" = 0 ]; then
    log "判据 PASS（臂 $ARMS 契约全符合：real-baseline FAIL/dialog-callbacks-missing ↔ real-fixed PASS/webview-dialogs-ok）"
    return 0
  fi
  log "判据 FAIL（臂 $ARMS 有契约不符；读数见 $OUT）"
  return 1
}

do_check_apk() {
  local apk; apk="$(arm_apk real-fixed)"
  [ -f "$apk" ] || die_env "缺真实 APK: $apk（https://f-droid.org/repo/$DATA_APK_NAME）"
  verify_apk_sha "$apk" || exit 2
  printf 'apk=%s\nsha256=%s\nmanifest=%s\n' "$apk" "$APK_SHA" "$OUT/real-apks.sha256"
  return 0
}

# ---------- 自检（全离线） ----------
self_test() {
  local tmp n_pass=0 n_fail=0 fails=""
  tmp="$(mktemp -d)" || die_env "建不了临时目录"
  chk() { # $1=名字 $2=期望 $3=实际
    if [ "$2" = "$3" ]; then n_pass=$((n_pass + 1)); printf '  PASS  %-46s %s\n' "$1" "$3"
    else n_fail=$((n_fail + 1)); fails="$fails $1"; printf '  FAIL  %-46s 期望=%s 实际=%s\n' "$1" "$2" "$3"; fi
  }
  y() { printf 'PASS\t%s' "$1"; }   # 取 verdict_of 前两列
  v12() { verdict_of "$@" | cut -f1-2; }

  local start_lines=(
    "I/Activity(    2): ActivityIntentInfo{54e274 $EXPECT_PKG_ACT}"
    "I/Activity(    2): - onCreate - yay!"
    "I/Activity(    2): - setContentView - yay!"
    "I/Activity(    2): - onResume - yay!"
  )
  local dlg_lines=(
    'making an AlertDialog$Builder as we speak, my word!'
    "AlertDialog.Builder setTitle called with: '$EXPECT_TITLE'"
    "AlertDialog.Builder setMessage called with: '$EXPECT_MSG'"
    "AlertDialog setMessage called with: '$EXPECT_MSG'"
    "AlertDialog.Builder setPositiveButton called with text: '$EXPECT_POSITIVE'"
    "AlertDialog.Builder setNegativeButton called with text: '$EXPECT_NEGATIVE'"
    $'W/PackageParser(    2): \tat org.asafonov.accelerace.MyWebChromeClient.onJsConfirm(MyWebChromeClient.java:44)'
    $'W/PackageParser(    2): \tat android.webkit.WebView.internalScriptDialog(WebView.java:264)'
  )
  # 冻结帧/未冻结帧的合成截图
  mkdir -p "$tmp/shots-frozen" "$tmp/shots-moving" "$tmp/shots-one"
  printf 'F1' > "$tmp/shots-frozen/shot-020s.png"; printf 'F2' > "$tmp/shots-frozen/shot-030s.png"
  printf 'SAME' > "$tmp/shots-frozen/shot-040s.png"; printf 'SAME' > "$tmp/shots-frozen/shot-045s.png"
  printf 'A' > "$tmp/shots-moving/shot-020s.png"; printf 'B' > "$tmp/shots-moving/shot-030s.png"
  printf 'C' > "$tmp/shots-moving/shot-040s.png"; printf 'D' > "$tmp/shots-moving/shot-045s.png"
  printf 'ONLY' > "$tmp/shots-one/shot-020s.png"

  mklog() { local f="$1"; shift; : > "$f"; local l; for l in "$@"; do printf '%s\n' "$l" >> "$f"; done; }

  mklog "$tmp/fixed.log" "${start_lines[@]}" "${dlg_lines[@]}"
  mklog "$tmp/base.log" "${start_lines[@]}"
  # NUL 前缀行（ART 行前 \0）仍可解析
  python3 - "$tmp/fixed.log" "$tmp/fixed-nul.log" <<'PY'
import sys
out = open(sys.argv[2], "wb")
for i, line in enumerate(open(sys.argv[1], "rb").read().splitlines()):
    out.write((b"\x00" if i % 2 == 0 else b"") + line + b"\n")
PY
  mklog "$tmp/empty.log"

  # --- 正例 ---
  chk "fixed 正例⇒PASS webview-dialogs-ok" "PASS	webview-dialogs-ok" "$(v12 "$tmp/fixed.log" real-fixed "$tmp/shots-frozen")"
  chk "NUL 前缀行仍可解析⇒PASS" "PASS	webview-dialogs-ok" "$(v12 "$tmp/fixed-nul.log" real-fixed "$tmp/shots-frozen")"
  chk "baseline 冻结无回调⇒FAIL callbacks-missing" "FAIL	dialog-callbacks-missing" "$(v12 "$tmp/base.log" real-baseline "$tmp/shots-frozen")"

  # --- fixed 坏值必红 ---
  drop() { local out="$1" pat="$2"; grep -vF -- "$pat" "$tmp/fixed.log" > "$out" || true; }
  drop "$tmp/f-empty.log" 'making an AlertDialog$Builder as we speak, my word!'
  chk "fixed 缺 Builder 行⇒callbacks-missing" "FAIL	dialog-callbacks-missing" "$(v12 "$tmp/f-empty.log" real-fixed "$tmp/shots-frozen")"
  drop "$tmp/f-title.log" "setTitle called with: '$EXPECT_TITLE'"
  chk "fixed 缺 setTitle⇒dialog-mismatch" "FAIL	dialog-mismatch" "$(v12 "$tmp/f-title.log" real-fixed "$tmp/shots-frozen")"
  sed "s/Game over. Start again?/Game over. WRONG?/" "$tmp/fixed.log" > "$tmp/f-msg.log"
  chk "fixed message 错⇒dialog-mismatch" "FAIL	dialog-mismatch" "$(v12 "$tmp/f-msg.log" real-fixed "$tmp/shots-frozen")"
  grep -vF 'AlertDialog setMessage called' "$tmp/fixed.log" > "$tmp/f-dmsg.log" || true
  chk "fixed 缺 AlertDialog setMessage⇒dialog-mismatch" "FAIL	dialog-mismatch" "$(v12 "$tmp/f-dmsg.log" real-fixed "$tmp/shots-frozen")"
  drop "$tmp/f-pos.log" "setPositiveButton called with text: '$EXPECT_POSITIVE'"
  chk "fixed 缺 positive OK⇒dialog-mismatch" "FAIL	dialog-mismatch" "$(v12 "$tmp/f-pos.log" real-fixed "$tmp/shots-frozen")"
  drop "$tmp/f-neg.log" "setNegativeButton called with text: '$EXPECT_NEGATIVE'"
  chk "fixed 缺 negative Cancel⇒dialog-mismatch" "FAIL	dialog-mismatch" "$(v12 "$tmp/f-neg.log" real-fixed "$tmp/shots-frozen")"
  drop "$tmp/f-onjs.log" 'org.asafonov.accelerace.MyWebChromeClient.onJsConfirm'
  chk "fixed 缺 onJsConfirm 栈帧⇒dispatch-frame-missing" "FAIL	dispatch-frame-missing" "$(v12 "$tmp/f-onjs.log" real-fixed "$tmp/shots-frozen")"
  drop "$tmp/f-disp.log" 'android.webkit.WebView.internalScriptDialog'
  chk "fixed 缺 internalScriptDialog 栈帧⇒frame-missing" "FAIL	dispatch-frame-missing" "$(v12 "$tmp/f-disp.log" real-fixed "$tmp/shots-frozen")"
  mklog "$tmp/f-nostart.log" "${dlg_lines[@]}"
  chk "fixed 无 onCreate/onResume⇒no-app-start" "FAIL	no-app-start" "$(v12 "$tmp/f-nostart.log" real-fixed "$tmp/shots-frozen")"

  # --- baseline 变异必红 ---
  mklog "$tmp/b-js.log" "${start_lines[@]}" "AlertDialog.Builder setTitle called with: '$EXPECT_TITLE'"
  chk "baseline 竟有回调⇒unexpected-callbacks" "PASS	unexpected-dialog-callbacks" "$(v12 "$tmp/b-js.log" real-baseline "$tmp/shots-frozen")"
  chk "baseline 帧未冻结⇒stall-unconfirmed" "FAIL	stall-unconfirmed" "$(v12 "$tmp/base.log" real-baseline "$tmp/shots-moving")"
  chk "baseline 只有一帧⇒stall-unconfirmed" "FAIL	stall-unconfirmed" "$(v12 "$tmp/base.log" real-baseline "$tmp/shots-one")"
  mklog "$tmp/b-nostart.log" "I/Activity(    2): - onCreate - yay!"
  chk "baseline 无启动行⇒no-app-start" "FAIL	no-app-start" "$(v12 "$tmp/b-nostart.log" real-baseline "$tmp/shots-frozen")"
  chk "空日志 fixed⇒no-app-start" "FAIL	no-app-start" "$(v12 "$tmp/empty.log" real-fixed "$tmp/shots-frozen")"

  # --- 臂契约 ---
  chk "契约 fixed PASS/webview-dialogs-ok" "ok" "$(arm_contract real-fixed PASS webview-dialogs-ok)"
  chk "契约 fixed FAIL 错配" "mismatch" "$(arm_contract real-fixed FAIL dialog-mismatch)"
  chk "契约 baseline FAIL/dialog-callbacks-missing" "ok" "$(arm_contract real-baseline FAIL dialog-callbacks-missing)"
  chk "契约 baseline PASS 错配" "mismatch" "$(arm_contract real-baseline PASS unexpected-dialog-callbacks)"
  chk "契约 fixed PASS/stall-unconfirmed 错配" "mismatch" "$(arm_contract real-fixed PASS stall-unconfirmed)"
  chk "契约 未知臂" "mismatch" "$(arm_contract bogus PASS webview-dialogs-ok)"

  # --- 单变量结构 ---
  chk "两臂同一枚 APK" "$(basename "$(arm_apk real-baseline)")" "$(basename "$(arm_apk real-fixed)")"
  local a b
  a="$(arm_prefix real-baseline)"; b="$(arm_prefix real-fixed)"
  [ "$a" != "$b" ] && d=ok || d=bad
  chk "两臂前缀不同" "ok" "$d"
  chk "两臂夹具 env 相同" "ok" "$( [ "$(arm_env real-baseline)" = "$(arm_env real-fixed)" ] && echo ok || echo bad )"
  case "$(arm_env real-fixed)" in
    *WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS=1*ATL_UGLY_ENABLE_WEBVIEW=1*) d=ok ;;
    *) d=bad ;;
  esac
  chk "夹具 env 含 WebKit 沙箱关+WebView 开档" "ok" "$d"

  # --- 环境阴性：APK 缺失 / sha 不符 / 前缀缺件 / 未知臂 ⇒ rc=2 ---
  local rc=0 sub="$tmp/envsub" apkfile="$tmp/envsub/apk/$DATA_APK_NAME"
  mkdir -p "$sub/apk"
  ( OUT="$sub"; run_one real-fixed ) > "$tmp/run_missing.log" 2>&1 || rc=$?
  chk "APK 缺失⇒rc=2" "2" "$rc"
  rc=0
  printf 'not-an-apk\n' > "$apkfile"
  printf 'deadbeef  %s\n' "$DATA_APK_NAME" > "$sub/real-apks.sha256"
  ( OUT="$sub"; run_one real-fixed ) > "$tmp/run_sha.log" 2>&1 || rc=$?
  chk "APK sha 不符⇒rc=2" "2" "$rc"
  rc=0
  printf '%s  %s\n' "$(sha256sum "$apkfile" | cut -d' ' -f1)" "$DATA_APK_NAME" > "$sub/real-apks.sha256"
  ( OUT="$sub"; FIXED_PREFIX="$tmp/no-such-prefix"; run_one real-fixed ) > "$tmp/run_noprefix.log" 2>&1 || rc=$?
  chk "前缀缺件⇒rc=2" "2" "$rc"
  rc=0
  ( OUT="$sub"; run_one bogus-arm ) > "$tmp/run_badarm.log" 2>&1 || rc=$?
  chk "未知臂⇒rc=2" "2" "$rc"

  # --- 判据纯度 ---
  chk "verdict_of 幂等" "$(verdict_of "$tmp/fixed.log" real-fixed "$tmp/shots-frozen")" \
                         "$(verdict_of "$tmp/fixed.log" real-fixed "$tmp/shots-frozen")"

  rm -rf "$tmp"
  local total=$((n_pass + n_fail))
  if [ "$n_fail" -eq 0 ]; then
    echo "SELF-TEST PASS: $n_pass/$total 对照符合契约（含判红阴性对照）"
    return 0
  fi
  echo "SELF-TEST FAIL: $n_pass/$total 通过；不符:$fails（rc=1）"
  return 1
}

# ---------- 主 ----------
while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help) usage; exit 0 ;;
    -o|--out) OUT="${2:?--out 需要值}"; shift 2 ;;
    --base-prefix) BASE_PREFIX="${2:?--base-prefix 需要值}"; shift 2 ;;
    --atl-prefix) FIXED_PREFIX="${2:?--atl-prefix 需要值}"; shift 2 ;;
    --apk) APK_OVERRIDE="${2:?--apk 需要值}"; shift 2 ;;
    -p|--profile) PROFILE="${2:?--profile 需要值}"; shift 2 ;;
    -t|--timeout) TIMEOUT="${2:?--timeout 需要值}"; shift 2 ;;
    --arms) ARMS="${2:?--arms 需要值}"; shift 2 ;;
    --run) DO_RUN=1; shift ;;
    --check-apk) DO_CHECK_APK=1; shift ;;
    --self-test) DO_SELF_TEST=1; shift ;;
    *) echo "[usage] 未知选项: $1（--help 看用法）" >&2; exit 2 ;;
  esac
done

case "$OUT" in /*) ;; *) OUT="$PWD/$OUT" ;; esac
case "$BASE_PREFIX" in /*) ;; *) BASE_PREFIX="$PWD/$BASE_PREFIX" ;; esac
case "$FIXED_PREFIX" in /*) ;; *) FIXED_PREFIX="$PWD/$FIXED_PREFIX" ;; esac

if [ "$DO_SELF_TEST" = 1 ]; then self_test; exit $?; fi
if [ "$DO_CHECK_APK" = 1 ]; then do_check_apk; exit $?; fi
if [ "$DO_RUN" = 0 ]; then
  echo "[usage] 缺模式：--help / --run / --check-apk / --self-test" >&2
  exit 2
fi
do_run; exit $?
