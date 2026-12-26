#!/usr/bin/env bash
# atl-webview.sh — ATL 功能面判据：WebView 双档（T105 决策⑤ 的兑现场）
#
# 决策⑤ 原文口径：**默认 stub 不算过**。判据必须跑 `ATL_UGLY_ENABLE_WEBVIEW` 双档：
#   关档（env 未设）= 记「WebView 不可用」归因（`FAIL/webview-unavailable`，即默认 stub 档不算过）；
#   开档（env=1）  = 至少一个页面能渲染（`PASS/page-rendered`）。
# 依据 = `doc/Envs.md:30`（不设时 WebView 是一般 View 桩）+
#        `src/api-impl-jni/widgets/android_webkit_WebView.c:65/81/90`（三处都看该 env）。
#
# 判据（纯函数 verdict_of <log> <red_frac> <arm>）：
#   webview-on    PASS ⇔ 日志有 `PROBE page_finished` 且窗口红色像素占比 >= --red-min（默认 0.15）
#                 否则 FAIL（`page-not-finished` / `page-not-painted`）
#   webview-off   FAIL/webview-unavailable ⇔ 无 page_finished 且 red_frac < red-min（默认桩确实不出页）
#                 若它渲染了 ⇒ PASS/unexpected-render（违反「默认 stub」前提，臂契约判红）
#   webview-blank FAIL/negative-control-blank ⇔ 阴性命中（同 env=1 但 APK 不加载页面）
#                 若它渲染了 ⇒ PASS/criterion-vacuous（判据在自证，脚本判红）
#   臂契约（arm_contract <arm> <verdict>/<reason>）：on 必须 PASS/page-rendered；
#     off 必须 FAIL/webview-unavailable；blank 必须 FAIL/negative-control-blank。
#   任一条不符 ⇒ 该臂 rc=1、整轮 rc=1。
#
# 单变量：`webview-on` 与 `webview-off` 跑**同一枚 APK**（`atl-webview-probe-page.apk`）、同一前缀、
#   同一 profile、同一超时、同一夹具（`atl/runtime/scripts/atl-sandbox.sh --run`），唯一差别 = 进程环境里
#   `ATL_UGLY_ENABLE_WEBVIEW` 有/无（off 臂显式 `env -u`，防宿主泄漏）。
# 阴性对照：`webview-blank` 用同一份源码编的 `LOAD_PAGE=false` 变体（不调用 load*）——
#   即使 env=1 也必须「无 page_finished + 无红像素」；它若渲染出红页，说明判据没有牙。
#
# 配套：`--run` 不重建 APK ⇒ 比对 `$OUT/probe-apks.sha256`（`--build` 产出），不符/缺失 ⇒ rc=2。
# 抓屏：只读复用 `atl/api-impl/probes/atl-mediacodec/src/xwin_capture.c`（Composite 窗口 pixmap）编进 `$OUT/bin`。
#
# 用法：
#   atl/webview/scripts/atl-webview.sh --build       # 编两枚探针 APK 到 device/out/
#   atl/webview/scripts/atl-webview.sh --run         # 跑三臂（on/off/blank）+ 抓屏判据
#   atl/webview/scripts/atl-webview.sh --all         # build + run
#   atl/webview/scripts/atl-webview.sh --self-test   # 全离线自检（判据正/负对照 + 臂契约 + 红色解析 + APK 配套）
#   选项：-o/--out <目录>  -p/--profile <profile>  -t/--timeout <秒>  --arms "<臂列表>"
#         --red-min <0..1>  --atl-prefix <前缀>
#   退出码：0 = 三臂契约全符合 / 1 = 任一臂契约不符（读数照落盘）/ 2 = 环境不可用
set -uo pipefail

SELF="$(basename "$0")"
REPO_ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
UTC_DATE="$(date -u +%Y%m%d)"
PROBE_DIR="$REPO_ROOT/atl/webview/patches/atl-webview-20261215/probe"
CAPTURE_SRC="$REPO_ROOT/atl/api-impl/probes/atl-mediacodec/src/xwin_capture.c"
OUT="${ATL_WEBVIEW_OUT:-$REPO_ROOT/device/out/atl-webview-$UTC_DATE}"
ATL_PREFIX="${ATL_PREFIX:-$REPO_ROOT/device/out/atl-offset-size-20261214/prefix}"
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
PROFILE=lob-remake
TIMEOUT=45
RED_MIN=0.15
ARMS="webview-on webview-off webview-blank"
DO_BUILD=0
DO_RUN=0
DO_SELF_TEST=0

log() { echo "[$SELF] $*" >&2; }
die_env() { echo "[env-unavailable] $*" >&2; exit 2; }
usage() { awk 'NR>1 { if (/^#/) { sub(/^# ?/, ""); print; next } exit }' "$0"; }

# ---------- 判据（纯函数） ----------
# 输出一行：<PASS|FAIL>\t<reason>\t<detail>
verdict_of() { # $1=日志 $2=红色像素占比(0..1，字符串) $3=webview-on|webview-off|webview-blank
  local log="$1" red="${2:-0}" arm="$3"
  local finished
  finished="$(LC_ALL=C grep -ac '^PROBE page_finished' "$log" 2>/dev/null)"
  finished=$((finished + 0))
  local red_ok=0
  awk -v r="$red" -v t="$RED_MIN" 'BEGIN { exit !(r + 0 >= t + 0) }' && red_ok=1

  case "$arm" in
    webview-on)
      if [ "$finished" -lt 1 ]; then
        printf 'FAIL\tpage-not-finished\tno PROBE page_finished line (red_frac=%s)\n' "$red"; return 0
      fi
      if [ "$red_ok" != 1 ]; then
        printf 'FAIL\tpage-not-painted\tpage_finished present but red_frac=%s < %s\n' "$red" "$RED_MIN"; return 0
      fi
      printf 'PASS\tpage-rendered\tpage_finished=1 red_frac=%s >= %s\n' "$red" "$RED_MIN"
      ;;
    webview-off)
      if [ "$finished" -ge 1 ] || [ "$red_ok" = 1 ]; then
        printf 'PASS\tunexpected-render\tenv-unset but page_finished=%s red_frac=%s (默认 stub 档不该渲染)\n' "$finished" "$red"; return 0
      fi
      printf 'FAIL\twebview-unavailable\tenv-unset: page_finished=0 red_frac=%s < %s（默认 stub，决策⑤ 记归因）\n' "$red" "$RED_MIN"
      ;;
    webview-blank)
      if [ "$finished" -ge 1 ] || [ "$red_ok" = 1 ]; then
        printf 'PASS\tcriterion-vacuous\tblank negative control rendered (page_finished=%s red_frac=%s)\n' "$finished" "$red"; return 0
      fi
      printf 'FAIL\tnegative-control-blank\tno page load called: page_finished=0 red_frac=%s < %s\n' "$red" "$RED_MIN"
      ;;
    *)
      printf 'FAIL\tunknown-arm\tarm=%s\n' "$arm" ;;
  esac
}

# 臂契约：每臂期望的 verdict/reason 固定
arm_contract() { # $1=arm $2=verdict $3=reason；stdout=ok|mismatch
  local arm="$1" verdict="$2" reason="$3"
  case "$arm" in
    webview-on)    [ "$verdict" = PASS ] && [ "$reason" = page-rendered ];;
    webview-off)   [ "$verdict" = FAIL ] && [ "$reason" = webview-unavailable ];;
    webview-blank) [ "$verdict" = FAIL ] && [ "$reason" = negative-control-blank ];;
    *) return 1 ;;
  esac
  local rc=$?
  [ "$rc" = 0 ] && printf 'ok' || printf 'mismatch'
}

# 红色像素占比（红页 #ff0000 为主：r>=200 && g<=80 && b<=80）；读不到打印 0
red_fraction() { # $1 = ppm
  python3 - "$1" <<'PYEOF'
import sys
try:
    data = open(sys.argv[1], 'rb').read()
except OSError:
    print(0.0); raise SystemExit(0)
tokens, i = [], 0
while len(tokens) < 4:
    while i < len(data) and data[i:i+1].isspace():
        i += 1
    if i >= len(data):
        print(0.0); raise SystemExit(0)
    if data[i:i+1] == b'#':
        while i < len(data) and data[i:i+1] not in (b'\n', b'\r'):
            i += 1
        continue
    s = i
    while i < len(data) and not data[i:i+1].isspace():
        i += 1
    tokens.append(data[s:i])
i += 1
w, h = int(tokens[1]), int(tokens[2])
body = data[i:]
n = min(w * h, len(body) // 3)
if n <= 0:
    print(0.0); raise SystemExit(0)
red = 0
step = max(1, n // 40000)
total = 0
for k in range(0, n, step):
    o = k * 3
    r, g, b = body[o], body[o+1], body[o+2]
    total += 1
    if r >= 200 and g <= 80 and b <= 80:
        red += 1
print(round(red / total, 4) if total else 0.0)
PYEOF
}

# ---------- 构建 ----------
gen_probe_data() { # $1=page|blank $2=目录
  local variant="$1" dir="$2" flag=true
  [ "$variant" = blank ] && flag=false
  mkdir -p "$dir" || die_env "建不了 $dir"
  cat > "$dir/ProbeData.java" <<EOF
package com.example.atlwebviewprobe;

final class ProbeData {
	static final boolean LOAD_PAGE = $flag;
}
EOF
}

build_variant() { # $1=page|blank；stdout=apk 路径
  local variant="$1"
  local work="$OUT/build/$variant"
  mkdir -p "$work/classes" || die_env "建不了 $work/classes"
  command -v javac >/dev/null || die_env "缺 javac"
  [ -x "$BUILD_TOOLS/d8" ] || die_env "缺 $BUILD_TOOLS/d8（Android SDK build-tools）"
  [ -x "$BUILD_TOOLS/aapt2" ] || die_env "缺 $BUILD_TOOLS/aapt2"
  [ -f "$PLATFORM_JAR" ] || die_env "缺 $PLATFORM_JAR（android.jar 存根）"

  gen_probe_data "$variant" "$work/src/gen/com/example/atlwebviewprobe"
  javac -nowarn -source 8 -target 8 -bootclasspath "$PLATFORM_JAR" \
    -d "$work/classes" \
    "$PROBE_DIR/java/com/example/atlwebviewprobe/WebViewProbeActivity.java" \
    "$work/src/gen/com/example/atlwebviewprobe/ProbeData.java" \
    > "$work/javac.log" 2>&1 || { sed 's/^/  /' "$work/javac.log" >&2; die_env "javac 失败（$variant）"; }

  mkdir -p "$work/dex" || die_env "建不了 $work/dex"
  "$BUILD_TOOLS/d8" --min-api 19 --lib "$PLATFORM_JAR" --output "$work/dex" \
    $(find "$work/classes" -name '*.class') > "$work/d8.log" 2>&1 \
    || { sed 's/^/  /' "$work/d8.log" >&2; die_env "d8 失败（$variant）"; }
  [ -s "$work/dex/classes.dex" ] || die_env "d8 没产出 classes.dex（$variant）"

  "$BUILD_TOOLS/aapt2" link -o "$work/base.apk" --manifest "$PROBE_DIR/AndroidManifest.xml" \
    -I "$PLATFORM_JAR" > "$work/aapt2.log" 2>&1 \
    || { sed 's/^/  /' "$work/aapt2.log" >&2; die_env "aapt2 link 失败（$variant）"; }

  local apk="$OUT/atl-webview-probe-$variant.apk"
  cp "$work/base.apk" "$apk" || die_env "拷 base.apk 失败"
  ( cd "$work/dex" && zip -q -X "$apk" classes.dex ) || die_env "zip 注入 classes.dex 失败（$variant）"
  command -v unzip >/dev/null && unzip -Z1 "$apk" | grep -qx 'classes.dex' || die_env "APK 里没有 classes.dex"
  printf '%s' "$apk"
}

do_build() {
  mkdir -p "$OUT" || die_env "建不了 $OUT"
  local v apks="" a
  for v in page blank; do
    a="$(build_variant "$v")" || exit 2
    apks="$apks $a"
  done
  {
    printf '# 探针 APK（%s 构建，sha256）\n' "$UTC_DATE"
    for a in $apks; do
      printf '%s  %s\n' "$(sha256sum "$a" | cut -d' ' -f1)" "$(basename "$a")"
    done
  } > "$OUT/probe-apks.sha256"
  log "APK: $(for a in $apks; do basename "$a"; done | tr '\n' ' ')（sha256 见 $OUT/probe-apks.sha256）"
  printf '%s\n' $apks
}

# ---------- 抓屏 ----------
build_capture() {
  local bin="$OUT/bin/xwin_capture"
  [ -f "$CAPTURE_SRC" ] || die_env "缺 $CAPTURE_SRC"
  command -v gcc >/dev/null || die_env "缺 gcc"
  mkdir -p "$OUT/bin" || die_env "建不了 $OUT/bin"
  if [ ! -x "$bin" ] || [ "$CAPTURE_SRC" -nt "$bin" ]; then
    gcc -O2 -Wall -Wextra -o "$bin" "$CAPTURE_SRC" -lXcomposite -lX11 \
      || die_env "xwin_capture 编译失败（缺 libXcomposite/libX11 头）"
  fi
  printf '%s' "$bin"
}

vs_display() {
  local d=""
  d="$(cat "/tmp/vscreen/$PROFILE/display" 2>/dev/null || true)"
  [ -n "$d" ] || d="$(vscreen status "$PROFILE" 2>/dev/null | sed -n 's/.*DISPLAY=\(:[0-9]*\).*/\1/p' | head -1)"
  printf '%s' "$d"
}

capture_loop() { # $1=目录 $2=秒点列表；stdout=最大 red_frac
  local dir="$1" pts="$2" t frac best=0 ppm cap bin
  local t0 now wait_s
  bin="$OUT/bin/xwin_capture"
  mkdir -p "$dir"
  : > "$dir/capture.tsv"
  t0="$(date +%s)"
  for t in $pts; do
    now="$(date +%s)"; wait_s=$((t - (now - t0)))
    [ "$wait_s" -gt 0 ] && sleep "$wait_s"
    ppm="$dir/window-$t.ppm"
    if timeout -k 5 30 vscreen exec "$PROFILE" -- "$bin" "$(vs_display)" "@any" "$ppm" > "$dir/capture-$t.log" 2>&1; then
      frac="$(red_fraction "$ppm")"
    else
      frac=0
    fi
    printf '%s\t%s\n' "$t" "$frac" >> "$dir/capture.tsv"
    awk -v a="$frac" -v b="$best" 'BEGIN { exit !(a + 0 > b + 0) }' && best="$frac"
  done
  printf '%s\n' "$best"
}

# ---------- APK 配套 ----------
APK_SHA=""
verify_apk_sha() {
  local apk="$1" manifest="$OUT/probe-apks.sha256" want
  APK_SHA="$(sha256sum "$apk" 2>/dev/null | cut -d' ' -f1)"
  [ -n "$APK_SHA" ] || { log "算不出 $(basename "$apk") 的 sha256"; return 2; }
  [ -f "$manifest" ] || { log "缺 $manifest（先 --build）；实际 sha256=$APK_SHA"; return 2; }
  want="$(awk -v b="$(basename "$apk")" '$2 == b { print $1; exit }' "$manifest")"
  [ -n "$want" ] || { log "清单 $manifest 里没有 $(basename "$apk")（先 --build）；实际 sha256=$APK_SHA"; return 2; }
  if [ "$want" != "$APK_SHA" ]; then
    log "陈旧 APK: $(basename "$apk") 实际 sha256=$APK_SHA ≠ 清单 $want（APK 未随源码重建 ⇒ 重跑 --build）"
    return 2
  fi
  return 0
}

# 臂 → APK 与 env 变量
arm_apk() { # $1=arm；stdout=apk 路径
  case "$1" in
    webview-on)    printf '%s' "$OUT/atl-webview-probe-page.apk" ;;
    webview-off)   printf '%s' "$OUT/atl-webview-probe-page.apk" ;;
    webview-blank) printf '%s' "$OUT/atl-webview-probe-blank.apk" ;;
    *) return 1 ;;
  esac
}
# 三臂共同的环境前置：WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS=1
# 原因（实测 2026-12-15）：夹具本身已在 bwrap 里（atl-sandbox.sh），WebKitGTK 6.0 默认再起自己的
# bwrap 沙箱 ⇒ 内核不允许非特权嵌套 user namespace（`bwrap: No permissions to create a new namespace`）
# ⇒ WebProcess 起不来、ATL 在 `webkit_web_view_load_bytes` 后 abort。这个开关是宿主嵌套沙箱的夹具条件，
# **三臂一致**（不是 A/B 的变量），唯一变量仍只有 ATL_UGLY_ENABLE_WEBVIEW。
WEBKIT_FIXTURE_ENV="WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS=1"
# 注意 GNU env 语法：`-u NAME` 选项必须排在 NAME=VALUE 赋值之前（实测放后面会被当成命令名 ⇒ rc=127）。
arm_env() { # $1=arm；stdout=env 前置 token（不含命令）；off 用 -u 显式 unset
  case "$1" in
    webview-on)    printf '%s' "$WEBKIT_FIXTURE_ENV ATL_UGLY_ENABLE_WEBVIEW=1" ;;
    webview-off)   printf '%s' "-u ATL_UGLY_ENABLE_WEBVIEW $WEBKIT_FIXTURE_ENV" ;;
    webview-blank) printf '%s' "$WEBKIT_FIXTURE_ENV ATL_UGLY_ENABLE_WEBVIEW=1" ;;
    *) return 1 ;;
  esac
}

archive_prev_fail() { # $1=arm
  local arm="$1" rundir="$OUT/run-$arm" ts dest n=1
  [ -d "$rundir" ] || return 0
  local prev; prev="$(sed -n 's/^verdict=//p' "$rundir/verdict.txt" 2>/dev/null)"
  { [ "$prev" = FAIL ] && grep -q '^contract=mismatch$' "$rundir/verdict.txt" 2>/dev/null; } || return 0
  ts="$(date -u -r "$rundir/verdict.txt" +%Y%m%dT%H%M%SZ 2>/dev/null)"
  [ -n "$ts" ] || ts="$(date -u +%Y%m%dT%H%M%SZ)"
  dest="$OUT/run-$arm-fail-$ts"
  while [ -e "$dest" ]; do n=$((n + 1)); dest="$OUT/run-$arm-fail-$ts-$n"; done
  mv "$rundir" "$dest" || return 0
  log "上一轮 $arm 契约不符：失败证据已另存 $dest"
}

run_one() { # $1=arm
  local arm="$1"
  local apk; apk="$(arm_apk "$arm")" || { log "未知臂 $arm"; return 2; }
  local rundir="$OUT/run-$arm"
  [ -f "$apk" ] || { log "缺 APK: $apk（先 --build）"; return 2; }
  verify_apk_sha "$apk" || return 2
  command -v vscreen >/dev/null || die_env "找不到 vscreen（无头显示入口）"
  local bin; bin="$(build_capture)" || return 2

  archive_prev_fail "$arm"
  rm -rf "$rundir"; mkdir -p "$rundir" || die_env "建不了 $rundir"
  log "跑 $arm（profile=$PROFILE, timeout=${TIMEOUT}s）→ $rundir"
  local envspec; envspec="$(arm_env "$arm")"
  # shellcheck disable=SC2086
  ( env $envspec ATL_PREFIX="$ATL_PREFIX" ATL_P2_OUT="$rundir" \
      timeout -k 10 $((TIMEOUT + 45)) \
      bash "$REPO_ROOT/atl/runtime/scripts/atl-sandbox.sh" --run -t "$TIMEOUT" -p "$PROFILE" "$apk" \
      > "$rundir/sandbox.out" 2>&1 ) &
  local run_pid=$!
  local red
  red="$(capture_loop "$rundir/pixels" "12 20 28 36")"
  wait "$run_pid" 2>/dev/null
  local run_rc=$?

  local logf; logf="$(find "$rundir" -name atl.log -path '*/raw/*' 2>/dev/null | head -1)"
  # 没有 raw/atl.log = 夹具本身没跑起来（如 env 语法错 rc=127）⇒ 环境不可用，绝不拿空日志出「webview-unavailable」假阴性
  [ -n "$logf" ] || { log "缺 raw/atl.log（sandbox_rc=$run_rc；见 $rundir/sandbox.out）⇒ 环境不可用，不出判据"; return 2; }
  local verdict reason detail
  IFS=$'\t' read -r verdict reason detail <<<"$(verdict_of "$logf" "$red" "$arm")"
  local contract; contract="$(arm_contract "$arm" "$verdict" "$reason")"
  local finished; finished="$(LC_ALL=C grep -ac '^PROBE page_finished' "$logf" 2>/dev/null)"; finished=$((finished + 0))
  {
    printf 'arm=%s\n' "$arm"
    printf 'verdict=%s\n' "$verdict"
    printf 'reason=%s\n' "$reason"
    printf 'detail=%s\n' "$detail"
    printf 'contract=%s\n' "$contract"
    printf 'red_frac_max=%s\n' "$red"
    printf 'red_min=%s\n' "$RED_MIN"
    printf 'page_finished_lines=%s\n' "$finished"
    printf 'apk=%s\n' "$(basename "$apk")"
    printf 'apk_sha256=%s\n' "$APK_SHA"
    printf 'env_spec=%s\n' "$envspec"
    printf 'atl_prefix=%s\n' "$ATL_PREFIX"
    printf 'sandbox_rc=%s\n' "$run_rc"
    printf 'atl_log=%s\n' "$logf"
  } > "$rundir/verdict.txt"
  log "$arm → $verdict/$reason（red_frac=$red；contract=$contract）"
  [ "$contract" = ok ]
}

do_run() {
  mkdir -p "$OUT" || die_env "建不了 $OUT"
  local arm rc_arm envfail=0 anyfail=0
  {
    printf 'arm\tverdict\treason\tcontract\tred_frac\tpage_finished\tapk\tapk_sha256\n'
  } > "$OUT/summary.tsv"
  for arm in $ARMS; do
    run_one "$arm"; rc_arm=$?
    [ "$rc_arm" -ge 2 ] && envfail=1
    [ "$rc_arm" = 1 ] && anyfail=1
    printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
      "$arm" \
      "$(sed -n 's/^verdict=//p' "$OUT/run-$arm/verdict.txt" 2>/dev/null)" \
      "$(sed -n 's/^reason=//p' "$OUT/run-$arm/verdict.txt" 2>/dev/null)" \
      "$(sed -n 's/^contract=//p' "$OUT/run-$arm/verdict.txt" 2>/dev/null)" \
      "$(sed -n 's/^red_frac_max=//p' "$OUT/run-$arm/verdict.txt" 2>/dev/null)" \
      "$(sed -n 's/^page_finished_lines=//p' "$OUT/run-$arm/verdict.txt" 2>/dev/null)" \
      "$(sed -n 's/^apk=//p' "$OUT/run-$arm/verdict.txt" 2>/dev/null)" \
      "$(sed -n 's/^apk_sha256=//p' "$OUT/run-$arm/verdict.txt" 2>/dev/null)" \
      >> "$OUT/summary.tsv"
  done
  cat "$OUT/summary.tsv"
  if [ "$envfail" = 1 ]; then
    log "环境不可用（臂 $ARMS；APK 陈旧或缺件，未产出完整判据）"
    return 2
  fi
  if [ "$anyfail" = 0 ]; then
    log "判据 PASS（臂 $ARMS 契约全符合）"
    return 0
  fi
  log "判据 FAIL（臂 $ARMS 有契约不符；读数见 $OUT）"
  return 1
}

# ---------- 自检（全离线） ----------
self_test() {
  local tmp n_pass=0 n_fail=0 fails=""
  tmp="$(mktemp -d)" || die_env "建不了临时目录"
  chk() { # $1=名字 $2=期望 $3=实际
    if [ "$2" = "$3" ]; then n_pass=$((n_pass + 1)); printf '  PASS  %-34s %s\n' "$1" "$3"
    else n_fail=$((n_fail + 1)); fails="$fails $1"; printf '  FAIL  %-34s 期望=%s 实际=%s\n' "$1" "$2" "$3"; fi
  }
  printf 'PROBE onCreate load_page=true\nPROBE page_finished url=about:blank\n' > "$tmp/pg.log"
  printf 'PROBE onCreate load_page=true\nPROBE content_view_set\n' > "$tmp/nopg.log"
  printf 'PROBE onCreate load_page=false\nPROBE load_skipped (negative control)\n' > "$tmp/blank.log"

  RED_MIN=0.15
  # webview-on：正例与两类坏值必须判红
  chk "on+page_finished+red=.6"      "PASS	page-rendered"        "$(verdict_of "$tmp/pg.log" 0.6 webview-on | cut -f1-2)"
  chk "on+red=.05⇒未绘制"             "FAIL	page-not-painted"     "$(verdict_of "$tmp/pg.log" 0.05 webview-on | cut -f1-2)"
  chk "on+无page_finished⇒未加载"     "FAIL	page-not-finished"    "$(verdict_of "$tmp/nopg.log" 0.6 webview-on | cut -f1-2)"
  chk "on+red=0⇒未绘制"               "FAIL	page-not-painted"     "$(verdict_of "$tmp/pg.log" 0 webview-on | cut -f1-2)"
  # 阈值可覆盖：red-min 提到 .7 时 .6 必须转红
  chk "red-min=.7 时 red=.6 转红"     "FAIL	page-not-painted"     "$(RED_MIN=0.7 verdict_of "$tmp/pg.log" 0.6 webview-on | cut -f1-2)"

  # webview-off（未修臂）：默认桩不出页必须判 FAIL/webview-unavailable；出页则违反前提
  chk "off 未渲染⇒webview-unavailable" "FAIL	webview-unavailable" "$(verdict_of "$tmp/nopg.log" 0 webview-off | cut -f1-2)"
  chk "off 竟渲染⇒unexpected-render"   "PASS	unexpected-render"   "$(verdict_of "$tmp/pg.log" 0.6 webview-off | cut -f1-2)"

  # webview-blank（阴性对照）：不加载页面必须无页无红；否则 criterion-vacuous
  chk "blank 无页无红⇒neg-ctl"        "FAIL	negative-control-blank" "$(verdict_of "$tmp/blank.log" 0 webview-blank | cut -f1-2)"
  chk "blank 竟出红⇒criterion-vacuous" "PASS	criterion-vacuous"   "$(verdict_of "$tmp/blank.log" 0.6 webview-blank | cut -f1-2)"
  chk "blank 竟有page_finished⇒vacuous" "PASS	criterion-vacuous"  "$(verdict_of "$tmp/pg.log" 0 webview-blank | cut -f1-2)"

  # 臂契约：符合 = ok，错配 = mismatch
  chk "契约 on PASS/page-rendered"    "ok"       "$(arm_contract webview-on PASS page-rendered)"
  chk "契约 on FAIL 错配"             "mismatch" "$(arm_contract webview-on FAIL page-not-painted)"
  chk "契约 off FAIL/webview-unavailable" "ok"   "$(arm_contract webview-off FAIL webview-unavailable)"
  chk "契约 off PASS 错配"            "mismatch" "$(arm_contract webview-off PASS unexpected-render)"
  chk "契约 blank FAIL/neg-ctl"       "ok"       "$(arm_contract webview-blank FAIL negative-control-blank)"
  chk "契约 blank 错配"               "mismatch" "$(arm_contract webview-blank PASS criterion-vacuous)"

  # 红色占比解析：纯红 PPM ≈ 1.0，纯黑 = 0，半红 ≈ 0.5（坏值必红）
  python3 - "$tmp" <<'PY'
import sys, os
d = sys.argv[1]
def write(name, w, h, fn):
    with open(os.path.join(d, name), 'wb') as f:
        f.write(b'P6\n%d %d\n255\n' % (w, h))
        for y in range(h):
            for x in range(w):
                f.write(bytes(fn(x, y, w)))
write('red.ppm', 20, 10, lambda x, y, w: (255, 0, 0))
write('black.ppm', 20, 10, lambda x, y, w: (0, 0, 0))
write('half.ppm', 20, 10, lambda x, y, w: (255, 0, 0) if x < w // 2 else (20, 20, 30))
write('pink.ppm', 20, 10, lambda x, y, w: (255, 120, 120))
PY
  chk "red_fraction 纯红=1.0"   "1.0"  "$(red_fraction "$tmp/red.ppm")"
  chk "red_fraction 纯黑=0.0"   "0.0"  "$(red_fraction "$tmp/black.ppm")"
  chk "red_fraction 半红=0.5"   "0.5"  "$(red_fraction "$tmp/half.ppm")"
  chk "red_fraction 非红=0.0"   "0.0"  "$(red_fraction "$tmp/pink.ppm")"
  chk "red_fraction 缺文件=0.0" "0.0"  "$(red_fraction "$tmp/nope.ppm")"

  # 臂→env 变量：三臂共同夹具开关一致；唯一变量 = ATL_UGLY_ENABLE_WEBVIEW；
  # off 必须显式 -u（宿主泄漏会让单变量失效）
  chk "arm_env on 设 webview=1"  "WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS=1 ATL_UGLY_ENABLE_WEBVIEW=1"  "$(arm_env webview-on)"
  chk "arm_env off 显式 unset"   "-u ATL_UGLY_ENABLE_WEBVIEW WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS=1" "$(arm_env webview-off)"
  chk "arm_env blank 设 webview=1" "WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS=1 ATL_UGLY_ENABLE_WEBVIEW=1" "$(arm_env webview-blank)"
  # off 臂的 env 必须以 -u 开头（GNU env 选项须在赋值之前；实测反序会 rc=127）
  case "$(arm_env webview-off)" in "-u "*) o=ok ;; *) o=bad ;; esac
  chk "arm_env off 以 -u 开头"   "ok" "$o"
  # 单变量检查：on/off 的 env 串去掉 webview 变量后必须相同（只差一个变量）
  a_env="$(arm_env webview-on)"; b_env="$(arm_env webview-off)"
  a_env="${a_env/ATL_UGLY_ENABLE_WEBVIEW=1/}"; b_env="${b_env/-u ATL_UGLY_ENABLE_WEBVIEW/}"
  a_tok="$(printf '%s\n' $a_env | sort -u | tr '\n' ' ')"
  b_tok="$(printf '%s\n' $b_env | sort -u | tr '\n' ' ')"
  [ "$a_tok" = "$b_tok" ] && same=ok || same=mismatch
  chk "on/off 只差 webview 变量" "ok" "$same"
  # 同 APK 单变量：on 与 off 必须是同一枚 APK（只差 env）
  chk "on/off 同一枚 APK"        "$(basename "$(arm_apk webview-off)")" "$(basename "$(arm_apk webview-on)")"

  # 环境阴性：APK 与 probe-apks.sha256 不配套 ⇒ rc=2；APK 缺失 ⇒ rc=2
  local rc=0 sub="$tmp/runsb"
  mkdir -p "$sub"
  printf 'not-an-apk\n' > "$sub/atl-webview-probe-page.apk"
  printf 'deadbeef  atl-webview-probe-page.apk\n' > "$sub/probe-apks.sha256"
  ( OUT="$sub"; run_one webview-on ) > "$tmp/run_one_sha.log" 2>&1 || rc=$?
  chk "APK sha 不符⇒rc=2" "2" "$rc"
  rm -f "$sub/atl-webview-probe-page.apk" "$sub/probe-apks.sha256"
  rc=0
  ( OUT="$sub"; run_one webview-on ) > "$tmp/run_one_missing.log" 2>&1 || rc=$?
  chk "APK 缺失⇒rc=2"     "2" "$rc"
  rc=0
  ( OUT="$sub"; run_one bogus-arm ) > "$tmp/run_one_badarm.log" 2>&1 || rc=$?
  chk "未知臂⇒rc=2"       "2" "$rc"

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
    -p|--profile) PROFILE="${2:?--profile 需要值}"; shift 2 ;;
    -t|--timeout) TIMEOUT="${2:?--timeout 需要值}"; shift 2 ;;
    --red-min) RED_MIN="${2:?--red-min 需要值}"; shift 2 ;;
    --atl-prefix) ATL_PREFIX="${2:?--atl-prefix 需要值}"; shift 2 ;;
    --arms) ARMS="${2:?--arms 需要值}"; shift 2 ;;
    --build) DO_BUILD=1; shift ;;
    --run) DO_RUN=1; shift ;;
    --all) DO_BUILD=1; DO_RUN=1; shift ;;
    --self-test) DO_SELF_TEST=1; shift ;;
    *) echo "[usage] 未知选项: $1（--help 看用法）" >&2; exit 2 ;;
  esac
done

if [ "$DO_SELF_TEST" = 1 ]; then self_test; exit $?; fi
[ "$DO_BUILD" = 1 ] && { do_build >/dev/null || exit 2; }
if [ "$DO_RUN" = 1 ]; then do_run; exit $?; fi
[ "$DO_BUILD" = 1 ] && exit 0
echo "[usage] 什么都没有做（--build / --run / --all / --self-test 选一个）" >&2
exit 2
