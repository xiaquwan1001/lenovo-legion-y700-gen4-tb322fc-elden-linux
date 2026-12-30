#!/usr/bin/env bash
# atl-sdk-int-probe.sh — 最小探针 APK 读取 Build.VERSION.{SDK_INT,RESOURCES_SDK_INT}（r139）
#
# 用途：验证 r74/0002 guarded 形态①minSdk>=14 才抬资源 SDK ②--sdk-int 分支同步 resourcesSdkTmp
#   （修 RESOURCES_SDK_INT 撕裂）。host-only：经 atl-sandbox.sh --run（vscreen headless lob-remake），
#   零设备动作、零外发、不改任何前缀。
#
# 用法：
#   bash atl/api-impl/scripts/atl-sdk-int-probe.sh --build [--out DIR]
#   bash atl/api-impl/scripts/atl-sdk-int-probe.sh --run --prefix P --out DIR [--sdk-int N] [--apk APK] [-t SEC]
#   bash atl/api-impl/scripts/atl-sdk-int-probe.sh --check --prefix P [--baseline B] [--out DIR] [-t SEC]
# 判据（--check 的 guarded 前缀 P）：
#   default      ⇒ sdk_int=14 resources_sdk_int=29
#   --sdk-int 20 ⇒ sdk_int=20 resources_sdk_int=20
#   --sdk-int 9  ⇒ sdk_int=9  resources_sdk_int=9
#   若给 --baseline（r138 unguarded 前缀）额外断言 --sdk-int 20 臂 = 20/9（旧撕裂读数）。
# 退出码：0 = PASS；1 = 判据失败/读数缺失；2 = 环境不可用
set -uo pipefail

SELF="$(basename "$0")"
REPO_ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
PROBE_DIR="$REPO_ROOT/atl/api-impl/probes/atl-sdk-int"
SANDBOX="$REPO_ROOT/atl/runtime/scripts/atl-sandbox.sh"
SDK="${ATL_PROBE_SDK:-$HOME/android-dev/sdk}"
pick_build_tools() {
  local d best=""
  for d in "$SDK"/build-tools/*/; do
    [ -x "${d}d8" ] && [ -x "${d}aapt2" ] || continue
    best="${d%/}"
  done
  printf '%s' "$best"
}
BUILD_TOOLS="${ATL_PROBE_BUILD_TOOLS:-$(pick_build_tools)}"
PLATFORM_JAR="${ATL_PROBE_PLATFORM_JAR:-$SDK/platforms/android-35/android.jar}"

MODE=""
OUT="${ATL_SDKINT_OUT:-$REPO_ROOT/device/out/atl-sdkint-probe-$(date -u +%Y%m%d)}"
PREFIX=""
BASELINE=""
SDK_INT_ARG=""
APK=""
TIMEOUT=25

log() { echo "[$SELF] $*" >&2; }
die_env() { echo "[env-unavailable] $*" >&2; exit 2; }
die() { echo "[fail] $*" >&2; exit 1; }
usage() { awk 'NR>1 { if (/^#/) { sub(/^# ?/, ""); print; next } exit }' "$0"; }

while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help) usage; exit 0 ;;
    --build) MODE=build; shift ;;
    --run) MODE=run; shift ;;
    --check) MODE=check; shift ;;
    --out) OUT="${2:?--out 需要值}"; shift 2 ;;
    --prefix) PREFIX="${2:?--prefix 需要值}"; shift 2 ;;
    --baseline) BASELINE="${2:?--baseline 需要值}"; shift 2 ;;
    --sdk-int) SDK_INT_ARG="${2:?--sdk-int 需要值}"; shift 2 ;;
    --apk) APK="${2:?--apk 需要值}"; shift 2 ;;
    -t|--timeout) TIMEOUT="${2:?-t 需要值}"; shift 2 ;;
    *) echo "[usage] 未知选项: $1（--help）" >&2; exit 2 ;;
  esac
done

build_apk() { # $1=out dir -> stdout apk 路径
  local out="$1" work="$1/build"
  mkdir -p "$work/classes" "$work/dex" || die_env "建不了 $work"
  command -v javac >/dev/null || die_env "缺 javac"
  [ -x "$BUILD_TOOLS/d8" ] || die_env "缺 $BUILD_TOOLS/d8（Android SDK build-tools）"
  [ -x "$BUILD_TOOLS/aapt2" ] || die_env "缺 $BUILD_TOOLS/aapt2"
  [ -f "$PLATFORM_JAR" ] || die_env "缺 $PLATFORM_JAR（android.jar 存根）"
  javac -nowarn -source 8 -target 8 -bootclasspath "$PLATFORM_JAR" -d "$work/classes" \
    "$PROBE_DIR/java/com/example/atlsdkintprobe/SdkIntProbeActivity.java" \
    > "$work/javac.log" 2>&1 || { sed 's/^/  /' "$work/javac.log" >&2; die_env "javac 失败"; }
  "$BUILD_TOOLS/d8" --min-api 14 --lib "$PLATFORM_JAR" --output "$work/dex" \
    $(find "$work/classes" -name '*.class') > "$work/d8.log" 2>&1 \
    || { sed 's/^/  /' "$work/d8.log" >&2; die_env "d8 失败"; }
  [ -s "$work/dex/classes.dex" ] || die_env "d8 没产出 classes.dex"
  "$BUILD_TOOLS/aapt2" link -o "$work/base.apk" --manifest "$PROBE_DIR/AndroidManifest.xml" \
    -I "$PLATFORM_JAR" > "$work/aapt2.log" 2>&1 \
    || { sed 's/^/  /' "$work/aapt2.log" >&2; die_env "aapt2 link 失败"; }
  local apk="$out/atl-sdk-int-probe.apk"
  cp -f "$work/base.apk" "$apk" || die_env "拷 base.apk 失败"
  ( cd "$work/dex" && zip -q -X -f "$apk" classes.dex ) || ( cd "$work/dex" && zip -q -X "$apk" classes.dex ) \
    || die_env "zip 注入 classes.dex 失败"
  printf '%s' "$apk"
}

# run_arm <prefix> <out_dir/arm> <apk> <sdk_int_or_empty> -> stdout "sdk_int=X resources_sdk_int=Y"
run_arm() {
  local prefix="$1" armout="$2" apk="$3" sdk="$4"
  [ -x "$prefix/bin/android-translation-layer" ] || die_env "前缀不可用: $prefix"
  [ -f "$apk" ] || die_env "APK 不存在: $apk"
  mkdir -p "$armout" || die_env "建不了 $armout"
  local args=(--run "$apk" -t "$TIMEOUT")
  if [ -n "$sdk" ]; then
    args+=(--atl-arg --sdk-int --atl-arg "$sdk")
  fi
  ATL_PREFIX="$prefix" ATL_P2_OUT="$armout" bash "$SANDBOX" "${args[@]}" >/dev/null 2>&1 || true
  local stem; stem="$(basename "$apk" .apk)"
  local logf="$armout/$stem/raw/atl.log"
  [ -f "$logf" ] || die "缺日志: $logf"
  local sdk_int res_sdk
  sdk_int="$(tr -d '\000' < "$logf" | grep -a -m1 -E '^PROBE sdk_int=' | sed 's/^PROBE sdk_int=//')"
  res_sdk="$(tr -d '\000' < "$logf" | grep -a -m1 -E '^PROBE resources_sdk_int=' | sed 's/^PROBE resources_sdk_int=//')"
  [ -n "$sdk_int" ] && [ -n "$res_sdk" ] || die "探针未打印读数: $logf"
  printf 'sdk_int=%s resources_sdk_int=%s' "$sdk_int" "$res_sdk"
}

expect_reading() { # <label> <got> <want>
  if [ "$2" = "$3" ]; then echo "  ok:   $1 ⇒ $2"; return 0; fi
  echo "  FAIL: $1 ⇒ got[$2] want[$3]"; return 1
}

do_check() {
  [ -n "$PREFIX" ] || die_env "--check 需要 --prefix"
  mkdir -p "$OUT" || die_env "建不了 $OUT"
  local apk="${APK:-$OUT/atl-sdk-int-probe.apk}"
  [ -f "$apk" ] || apk="$(build_apk "$OUT")" || exit 2
  local fail=0 got
  got="$(run_arm "$PREFIX" "$OUT/check-default" "$apk" "")" || return 1
  expect_reading "guarded default (minSdk14/target29)" "$got" "sdk_int=14 resources_sdk_int=29" || fail=1
  got="$(run_arm "$PREFIX" "$OUT/check-sdk20" "$apk" 20)" || return 1
  expect_reading "guarded --sdk-int 20" "$got" "sdk_int=20 resources_sdk_int=20" || fail=1
  got="$(run_arm "$PREFIX" "$OUT/check-sdk9" "$apk" 9)" || return 1
  expect_reading "guarded --sdk-int 9" "$got" "sdk_int=9 resources_sdk_int=9" || fail=1
  if [ -n "$BASELINE" ]; then
    got="$(run_arm "$BASELINE" "$OUT/baseline-sdk20" "$apk" 20)" || return 1
    expect_reading "unguarded(r138) --sdk-int 20（旧撕裂读数）" "$got" "sdk_int=20 resources_sdk_int=9" || fail=1
  fi
  echo "== sdk-int-probe: FAIL=$fail =="
  [ "$fail" = 0 ]
}

case "$MODE" in
  build)
    mkdir -p "$OUT" || die_env "建不了 $OUT"
    apk="$(build_apk "$OUT")" || exit 2
    log "APK: $apk"
    echo "$apk" ;;
  run)
    [ -n "$PREFIX" ] || die_env "--run 需要 --prefix"
    mkdir -p "$OUT" || die_env "建不了 $OUT"
    apk="${APK:-$OUT/atl-sdk-int-probe.apk}"
    [ -f "$apk" ] || apk="$(build_apk "$OUT")" || exit 2
    arm="$( [ -n "$SDK_INT_ARG" ] && echo "sdk$SDK_INT_ARG" || echo "default" )"
    run_arm "$PREFIX" "$OUT/run-$arm" "$apk" "$SDK_INT_ARG"; echo ;;
  check) do_check; exit $? ;;
  *) echo "[usage] 选一个：--build / --run / --check（--help）" >&2; exit 2 ;;
esac
