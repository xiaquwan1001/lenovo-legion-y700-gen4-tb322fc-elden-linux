#!/usr/bin/env bash
# atl-webview-dialogs.sh — ATL WebChromeClient JS 对话框回调判据（onJsAlert/onJsConfirm/onJsPrompt）
#
# 缺口（r121 §6.1 / r127 §6 余项，WebView 面）：
#   ATL 的 WebChromeClient 只有 onConsoleMessage/onProgressChanged/onReceivedTitle，
#   没有 onJsAlert/onJsConfirm/onJsPrompt；android.webkit.JsResult / JsPromptResult 两个类
#   也不存在；native 侧没有接 WebKitWebView 的 "script-dialog" 信号。
#   本轮把三个回调 + 两个 Result 类 + script-dialog 通路补上，用「同 APK、同 profile、
#   只差 ATL 前缀（补丁构建产物）」的单变量 A/B + 阴性对照机判。
#
# 用法：
#   atl/webview/scripts/atl-webview-dialogs.sh --build-prefix  # 构建未修/已修两套前缀（同树先后构建）
#   atl/webview/scripts/atl-webview-dialogs.sh --build         # 编四枚探针 APK（probe / blank / unhandled / falseclient）
#   atl/webview/scripts/atl-webview-dialogs.sh --run           # 跑五臂（dialog-baseline / fixed / blank / unhandled / falseclient）
#   atl/webview/scripts/atl-webview-dialogs.sh --all           # build-prefix + build + run
#   atl/webview/scripts/atl-webview-dialogs.sh --self-test     # 全离线自检（判据正/负对照 + 坏值必红 + 臂契约 + 单变量）
#   选项：-o/--out <目录>（默认 device/out/atl-webview-dialogs-20261221，历史冻结证据目录）
#         ★ 默认 OUT 是历史目录：未显式 -o/--out 且未设 ATL_DIALOG_OUT 时，非 self-test/help 模式直接 rc=2，
#           避免裸 `--run` 覆盖 12-21 历史四臂证据；显式指定新目录即放行。
#         ★ `--out` 不要放 `/tmp`（bwrap 每臂会把 /tmp bind 成自己的 tmp，prefix 会不可见，环境不可用=rc=2）
#         --base-prefix <未修前缀>（默认 device/out/atl-webview-state-r127-20261217/prefix，只读）
#         --base-tree <基线 ATL 源树>（默认 device/out/atl-webview-state-r127-20261217/src/android_translation_layer）
#         --atl-prefix <已修前缀>（默认 <out>/prefix）
#         -p/--profile <profile>（默认 lob-remake）
#         -t/--timeout <秒>（默认 40）
#         --arms "<臂列表>"（默认 dialog-baseline dialog-fixed dialog-blank dialog-unhandled dialog-falseclient）
#   退出码：0 = 五臂契约全符合；1 = 任一臂契约不符（读数照落盘）；2 = 环境不可用
set -uo pipefail

SELF="$(basename "$0")"
REPO_ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
UTC_DATE="$(date -u +%Y%m%d)"
PATCH_DIR="$REPO_ROOT/atl/webview/patches/atl-webview-dialogs-20261221"
PATCHES=(
  "$PATCH_DIR/0001-webchrome-js-dialogs.patch"
  "$PATCH_DIR/0002-webview-async-jsdialog.patch"
)
PROBE_DIR="$PATCH_DIR/probe"
ART_OUT="${ATL_ART_OUT:-$REPO_ROOT/device/out/atl-20261204/src/art_standalone/out/host/linux-x86}"
HIST_OUT="$REPO_ROOT/device/out/atl-webview-dialogs-20261221"
OUT="${ATL_DIALOG_OUT:-$HIST_OUT}"
OUT_EXPLICIT=0
if [ -n "${ATL_DIALOG_OUT:-}" ]; then OUT_EXPLICIT=1; fi
BASE_PREFIX="${ATL_DIALOG_BASE_PREFIX:-$REPO_ROOT/device/out/atl-webview-state-r127-20261217/prefix}"
BASE_TREE="${ATL_DIALOG_BASE_TREE:-$REPO_ROOT/device/out/atl-webview-state-r127-20261217/src/android_translation_layer}"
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
TIMEOUT=40
ARMS="dialog-baseline dialog-fixed dialog-blank dialog-unhandled dialog-falseclient"
DO_BUILD_PREFIX=0
DO_BUILD=0
DO_RUN=0
DO_SELF_TEST=0

# 探针里写死的期望值（判据按逐字比较，改一边必须改另一边）
EXPECT_URL="about:blank"
EXPECT_ALERT="ATL-R132-ALERT"
EXPECT_YES="ATL-R132-CONFIRM-YES"
EXPECT_NO="ATL-R132-CONFIRM-NO"
EXPECT_PROMPT="ATL-R132-PROMPT"
EXPECT_DEFAULT="ATL-R132-DEFAULT"
EXPECT_PROMPT_CANCEL="ATL-R132-PROMPT-CANCEL"
EXPECT_DEFAULT2="ATL-R132-DEFAULT2"
EXPECT_REPLY="ATL-R132-REPLY"
EXPECT_RESULT="atlprobe://dialog?yes=true&no=false&prompt=$EXPECT_REPLY&prompt_cancel_null=true"
EXPECT_UNHANDLED_RESULT="atlprobe://dialog?yes=false&no=false&prompt=null&prompt_cancel_null=true"

log() { echo "[$SELF] $*" >&2; }
die_env() { echo "[env-unavailable] $*" >&2; exit 2; }
usage() { awk 'NR>1 { if (/^#/) { sub(/^# ?/, ""); print; next } exit }' "$0"; }

PREFIX=""
TREE=""
PC_DIR=""

derive_paths() {
  PREFIX="${ATL_DIALOG_PREFIX:-$OUT/prefix}"
  TREE="${ATL_DIALOG_TREE:-$OUT/src/android_translation_layer}"
  PC_DIR="$OUT/pc"
}

# 五臂共同夹具环境（五臂一致，不是 A/B 变量）：
#   WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS=1 — 外层 bwrap 内 WebKit 嵌套沙箱起不来（r106 定因）
#   ATL_UGLY_ENABLE_WEBVIEW=1 — WebView 走 WebKitGTK 真实现档（T105 决策⑤「默认 stub 不算过」）
WEBKIT_FIXTURE_ENV="WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS=1 ATL_UGLY_ENABLE_WEBVIEW=1"
arm_env() { # $1=arm；stdout=env 前置 token（五臂相同）
  case "$1" in
    dialog-baseline|dialog-fixed|dialog-blank|dialog-unhandled|dialog-falseclient) printf '%s' "$WEBKIT_FIXTURE_ENV" ;;
    *) return 1 ;;
  esac
}

# ---------- 判据（纯函数） ----------
# 取日志里所有 "PROBE " 行（最后一条取用者自己挑）；先剔 NUL。
# 注意剔 NUL：ART 的 `I/Activity(..): - onCreate - yay!` 之后紧跟的那一行 stdout 前面会被塞上
# 一个 \0 字节（r109 实测），整行前缀匹配会漏判。
probe_lines() { # $1=日志；stdout=去 NUL 后的 PROBE 行
  python3 - "$1" <<'PY' 2>/dev/null
import sys
try:
    with open(sys.argv[1], "rb") as f:
        for raw in f:
            line = raw.replace(b"\x00", b"").decode("utf-8", "replace").rstrip("\r\n")
            if line.startswith("PROBE "):
                sys.stdout.write(line + "\n")
except OSError:
    pass
PY
}

# verdict_of <log> <arm> → stdout: "<PASS|FAIL>\t<reason>\t<detail>"
verdict_of() {
  local logf="$1" arm="$2"
  local p; p="$(probe_lines "$logf")"

  local started=0 cv=0 jsn=0 jsd=0
  if [ "$arm" = dialog-blank ]; then
    printf '%s\n' "$p" | grep -qxF 'PROBE onCreate do_dialog=false' && started=1
  else
    printf '%s\n' "$p" | grep -qxF 'PROBE onCreate do_dialog=true' && started=1
  fi
  printf '%s\n' "$p" | grep -qxF 'PROBE content_view_set' && cv=1
  jsn="$(printf '%s\n' "$p" | grep -c '^PROBE js_' || true)"
  jsd="$(printf '%s\n' "$p" | grep -cE '^PROBE js_(alert|confirm|prompt) ' || true)"

  local alert_exact="PROBE js_alert msg=$EXPECT_ALERT url=$EXPECT_URL"
  local yes_exact="PROBE js_confirm msg=$EXPECT_YES action=confirm url=$EXPECT_URL"
  local no_exact="PROBE js_confirm msg=$EXPECT_NO action=cancel url=$EXPECT_URL"
  local prompt_confirm_exact="PROBE js_prompt msg=$EXPECT_PROMPT default=$EXPECT_DEFAULT action=confirm url=$EXPECT_URL"
  local prompt_cancel_exact="PROBE js_prompt msg=$EXPECT_PROMPT_CANCEL default=$EXPECT_DEFAULT2 action=cancel url=$EXPECT_URL"
  local result_exact="PROBE js_result url=$EXPECT_RESULT"
  local unhandled_exact="PROBE js_result url=$EXPECT_UNHANDLED_RESULT"

  has() { printf '%s\n' "$p" | grep -qxF "$1"; }
  has_prefix() { printf '%s\n' "$p" | grep -qF -- "$1"; }  # 前缀/子串命中
  cnt() { printf '%s\n' "$p" | grep -c "^$1" || true; }

  case "$arm" in
    dialog-fixed)
      if [ "$started" != 1 ] || [ "$cv" != 1 ]; then
        printf 'FAIL\tno-probe-output\tmissing onCreate/content_view_set (js_lines=%s)\n' "$jsn"; return 0
      fi
      if [ "$(cnt 'PROBE js_alert ')" -lt 1 ]; then
        printf 'FAIL\talert-not-reported\tno PROBE js_alert line\n'; return 0
      fi
      if [ "$(cnt 'PROBE js_alert ')" -gt 1 ]; then
        printf 'FAIL\tdialog-call-count\tjs_alert count=%s != 1\n' "$(cnt 'PROBE js_alert ')"; return 0
      fi
      if ! has "$alert_exact"; then
        printf 'FAIL\talert-mismatch\texpected: %s\n' "$alert_exact"; return 0
      fi
      if [ "$(cnt 'PROBE js_confirm ')" -gt 2 ]; then
        printf 'FAIL\tdialog-call-count\tjs_confirm count=%s > 2\n' "$(cnt 'PROBE js_confirm ')"; return 0
      fi
      if [ "$(cnt "PROBE js_confirm msg=$EXPECT_YES ")" -lt 1 ]; then
        printf 'FAIL\tconfirm-yes-not-reported\tno PROBE js_confirm msg=%s line\n' "$EXPECT_YES"; return 0
      fi
      if ! has "$yes_exact"; then
        printf 'FAIL\tconfirm-action-mismatch\texpected: %s\n' "$yes_exact"; return 0
      fi
      if [ "$(cnt "PROBE js_confirm msg=$EXPECT_NO ")" -lt 1 ]; then
        printf 'FAIL\tconfirm-no-not-reported\tno PROBE js_confirm msg=%s line\n' "$EXPECT_NO"; return 0
      fi
      if ! has "$no_exact"; then
        printf 'FAIL\tconfirm-cancel-mismatch\texpected: %s\n' "$no_exact"; return 0
      fi
      if [ "$(cnt 'PROBE js_confirm ')" -ne 2 ]; then
        printf 'FAIL\tdialog-call-count\tjs_confirm count=%s != 2\n' "$(cnt 'PROBE js_confirm ')"; return 0
      fi
      if [ "$(cnt 'PROBE js_prompt ')" -lt 2 ]; then
        printf 'FAIL\tprompt-not-reported\texpected 2 PROBE js_prompt lines (confirm + cancel)\n'; return 0
      fi
      if [ "$(cnt 'PROBE js_prompt ')" -gt 2 ]; then
        printf 'FAIL\tdialog-call-count\tjs_prompt count=%s != 2\n' "$(cnt 'PROBE js_prompt ')"; return 0
      fi
      if [ "$(cnt "PROBE js_prompt msg=$EXPECT_PROMPT ")" -lt 1 ]; then
        printf 'FAIL\tprompt-msg-mismatch\texpected msg=%s\n' "$EXPECT_PROMPT"; return 0
      fi
      if [ "$(cnt "PROBE js_prompt msg=$EXPECT_PROMPT_CANCEL ")" -lt 1 ]; then
        printf 'FAIL\tprompt-cancel-not-reported\texpected msg=%s\n' "$EXPECT_PROMPT_CANCEL"; return 0
      fi
      if ! has_prefix "PROBE js_prompt msg=$EXPECT_PROMPT default=$EXPECT_DEFAULT "; then
        printf 'FAIL\tprompt-default-mismatch\texpected default=%s\n' "$EXPECT_DEFAULT"; return 0
      fi
      if ! has_prefix "PROBE js_prompt msg=$EXPECT_PROMPT_CANCEL default=$EXPECT_DEFAULT2 "; then
        printf 'FAIL\tprompt-cancel-default-mismatch\texpected default=%s\n' "$EXPECT_DEFAULT2"; return 0
      fi
      if ! has "$prompt_confirm_exact"; then
        printf 'FAIL\tprompt-mismatch\texpected: %s\n' "$prompt_confirm_exact"; return 0
      fi
      if ! has "$prompt_cancel_exact"; then
        printf 'FAIL\tprompt-cancel-mismatch\texpected: %s\n' "$prompt_cancel_exact"; return 0
      fi
      if ! has "PROBE page_finished url=$EXPECT_URL"; then
        printf 'FAIL\tpage-not-finished\tno PROBE page_finished url=%s\n' "$EXPECT_URL"; return 0
      fi
      if [ "$(cnt 'PROBE js_result ')" -lt 1 ]; then
        printf 'FAIL\tresult-not-reported\tno PROBE js_result line\n'; return 0
      fi
      if [ "$(cnt 'PROBE js_result ')" -gt 1 ]; then
        printf 'FAIL\tdialog-call-count\tjs_result count=%s != 1\n' "$(cnt 'PROBE js_result ')"; return 0
      fi
      if ! has "$result_exact"; then
        printf 'FAIL\tresult-mismatch\texpected: %s\n' "$result_exact"; return 0
      fi
      printf 'PASS\twebview-dialogs-ok\talert+confirm(yes/no)+prompt callbacks and JS return values matched\n'
      ;;
    dialog-baseline)
      if [ "$started" != 1 ] || [ "$cv" != 1 ]; then
        printf 'FAIL\tno-probe-output\tmissing onCreate/content_view_set\n'; return 0
      fi
      if [ "$jsn" -eq 0 ]; then
        printf 'FAIL\tdialog-callbacks-missing\tApp started but no PROBE js_* line (unpatched prefix)\n'; return 0
      fi
      printf 'PASS\tunexpected-dialog-callbacks\tunpatched prefix produced %s js_* lines (single-variable premise broken)\n' "$jsn"
      ;;
    dialog-unhandled)
      if [ "$started" != 1 ] || [ "$cv" != 1 ]; then
        printf 'FAIL\tno-probe-output\tmissing onCreate/content_view_set\n'; return 0
      fi
      if [ "$jsd" -ne 0 ]; then
        printf 'FAIL\tunhandled-callbacks\tno WebChromeClient but saw %s js_* dialog callback line(s)\n' "$jsd"; return 0
      fi
      if ! has "PROBE page_finished url=$EXPECT_URL"; then
        printf 'FAIL\tpage-not-finished\tno PROBE page_finished url=%s\n' "$EXPECT_URL"; return 0
      fi
      if [ "$(cnt 'PROBE js_result ')" -lt 1 ]; then
        printf 'FAIL\tresult-not-reported\tno PROBE js_result line\n'; return 0
      fi
      if [ "$(cnt 'PROBE js_result ')" -gt 1 ]; then
        printf 'FAIL\tdialog-call-count\tjs_result count=%s != 1\n' "$(cnt 'PROBE js_result ')"; return 0
      fi
      if ! has "$unhandled_exact"; then
        printf 'FAIL\tresult-mismatch\texpected: %s\n' "$unhandled_exact"; return 0
      fi
      printf 'PASS\tunhandled-dismissed-ok\tno callback logs; alert dismissed and confirm/prompt cancelled/null\n'
      ;;
    dialog-falseclient)
      if [ "$started" != 1 ] || [ "$cv" != 1 ]; then
        printf 'FAIL\tno-probe-output\tmissing onCreate/content_view_set (js_lines=%s)\n' "$jsn"; return 0
      fi
      if [ "$(cnt 'PROBE js_alert ')" -ne 1 ]; then
        printf 'FAIL\talert-not-reported\tjs_alert count=%s != 1\n' "$(cnt 'PROBE js_alert ')"; return 0
      fi
      if ! has "$alert_exact"; then
        printf 'FAIL\talert-mismatch\texpected: %s\n' "$alert_exact"; return 0
      fi
      if [ "$(cnt 'PROBE js_confirm ')" -ne 2 ]; then
        printf 'FAIL\tdialog-call-count\tjs_confirm count=%s != 2\n' "$(cnt 'PROBE js_confirm ')"; return 0
      fi
      if ! has "$yes_exact"; then
        printf 'FAIL\tconfirm-action-mismatch\texpected: %s\n' "$yes_exact"; return 0
      fi
      if ! has "$no_exact"; then
        printf 'FAIL\tconfirm-cancel-mismatch\texpected: %s\n' "$no_exact"; return 0
      fi
      if [ "$(cnt 'PROBE js_prompt ')" -ne 2 ]; then
        printf 'FAIL\tprompt-not-reported\texpected 2 PROBE js_prompt lines (confirm + cancel), got %s\n' "$(cnt 'PROBE js_prompt ')"; return 0
      fi
      if ! has "$prompt_confirm_exact"; then
        printf 'FAIL\tprompt-mismatch\texpected: %s\n' "$prompt_confirm_exact"; return 0
      fi
      if ! has "$prompt_cancel_exact"; then
        printf 'FAIL\tprompt-cancel-mismatch\texpected: %s\n' "$prompt_cancel_exact"; return 0
      fi
      if [ "$(cnt 'PROBE js_return type=alert return=false')" -ne 1 ]; then
        printf 'FAIL\treturn-false-not-reported\tjs_return alert count=%s != 1\n' "$(cnt 'PROBE js_return type=alert return=false')"; return 0
      fi
      if [ "$(cnt 'PROBE js_return type=confirm return=false')" -ne 2 ]; then
        printf 'FAIL\treturn-false-not-reported\tjs_return confirm count=%s != 2\n' "$(cnt 'PROBE js_return type=confirm return=false')"; return 0
      fi
      if [ "$(cnt 'PROBE js_return type=prompt return=false')" -ne 2 ]; then
        printf 'FAIL\treturn-false-not-reported\tjs_return prompt count=%s != 2\n' "$(cnt 'PROBE js_return type=prompt return=false')"; return 0
      fi
      if ! has "PROBE page_finished url=$EXPECT_URL"; then
        printf 'FAIL\tpage-not-finished\tno PROBE page_finished url=%s\n' "$EXPECT_URL"; return 0
      fi
      if [ "$(cnt 'PROBE js_result ')" -lt 1 ]; then
        printf 'FAIL\tresult-not-reported\tno PROBE js_result line\n'; return 0
      fi
      if [ "$(cnt 'PROBE js_result ')" -gt 1 ]; then
        printf 'FAIL\tdialog-call-count\tjs_result count=%s != 1\n' "$(cnt 'PROBE js_result ')"; return 0
      fi
      if ! has "$unhandled_exact"; then
        printf 'FAIL\tresult-mismatch\texpected: %s\n' "$unhandled_exact"; return 0
      fi
      printf 'PASS\tfalseclient-cancelled-ok\tcallbacks invoked and returned false; alert dismissed and confirm/prompt cancelled/null\n'
      ;;
    dialog-blank)
      if [ "$started" != 1 ] || [ "$cv" != 1 ] || ! has 'PROBE dialog_skipped (negative control)'; then
        printf 'FAIL\tno-probe-output\tmissing negative-control markers\n'; return 0
      fi
      if [ "$jsn" -eq 0 ]; then
        printf 'FAIL\tnegative-control-blank\tno dialogs loaded: js_* lines=0\n'; return 0
      fi
      printf 'PASS\tcriterion-vacuous\tblank negative control produced %s js_* lines\n' "$jsn"
      ;;
    *)
      printf 'FAIL\tunknown-arm\tarm=%s\n' "$arm" ;;
  esac
}

# 臂契约：每臂期望的 verdict/reason 固定
arm_contract() { # $1=arm $2=verdict $3=reason；stdout=ok|mismatch
  local arm="$1" verdict="$2" reason="$3"
  case "$arm" in
    dialog-baseline)  { [ "$2" = FAIL ] && [ "$3" = dialog-callbacks-missing ]; } && echo ok || echo mismatch ;;
    dialog-fixed)     { [ "$2" = PASS ] && [ "$3" = webview-dialogs-ok ]; } && echo ok || echo mismatch ;;
    dialog-blank)     { [ "$2" = FAIL ] && [ "$3" = negative-control-blank ]; } && echo ok || echo mismatch ;;
    dialog-unhandled) { [ "$2" = PASS ] && [ "$3" = unhandled-dismissed-ok ]; } && echo ok || echo mismatch ;;
    dialog-falseclient) { [ "$2" = PASS ] && [ "$3" = falseclient-cancelled-ok ]; } && echo ok || echo mismatch ;;
    *) echo mismatch ;;
  esac
}

# ---------- 臂 → APK / 前缀 ----------
arm_apk() { # $1=arm；stdout=apk 路径
  case "$1" in
    dialog-baseline) printf '%s' "$OUT/atl-dialog-probe.apk" ;;
    dialog-fixed)    printf '%s' "$OUT/atl-dialog-probe.apk" ;;
    dialog-blank)    printf '%s' "$OUT/atl-dialog-blank.apk" ;;
    dialog-unhandled) printf '%s' "$OUT/atl-dialog-unhandled.apk" ;;
    dialog-falseclient) printf '%s' "$OUT/atl-dialog-falseclient.apk" ;;
    *) return 1 ;;
  esac
}
# 单变量：baseline 与 fixed 同一枚 APK，只差 ATL 前缀（分别由未修/已修树构建出的三个产物）；
# blank 换阴性对照 APK、同已修前缀；unhandled 换无 client 变体 APK、同已修前缀；
# falseclient 换覆写回调但 return false 变体 APK、同已修前缀。
arm_prefix() { # $1=arm；stdout=ATL 前缀路径
  case "$1" in
    dialog-baseline) printf '%s' "$OUT/prefix-base" ;;
    dialog-fixed)    printf '%s' "$PREFIX" ;;
    dialog-blank)    printf '%s' "$PREFIX" ;;
    dialog-unhandled) printf '%s' "$PREFIX" ;;
    dialog-falseclient) printf '%s' "$PREFIX" ;;
    *) return 1 ;;
  esac
}

# ---------- 构建：未修/已修两套前缀 ----------
# 基线前缀里的 .pc 记着早已不存在的 ~/.local/atl-20261204 绝对路径（r96 移树时留下的），
# 直接把前缀当 PKG_CONFIG_PATH 会报 "Include dir …/include does not exist"。把 .pc 复制到 $PC_DIR 并
# 改写 prefix= —— 前缀本体一个字节不动。
rewrite_pc() { # $1=prefix $2=pc目录
  mkdir -p "$2" || die_env "建不了 $2"
  python3 - "$1" "$2" <<'PY' || return 1
import glob, os, sys
prefix, dst = sys.argv[1], sys.argv[2]
needle = os.path.expanduser("~/.local/atl-20261204")
art_pc = os.path.join(prefix, "lib/x86_64-linux-gnu/pkgconfig/art-standalone.pc")
if os.path.exists(art_pc):
    first = open(art_pc).readline().strip()
    if first.startswith("prefix="):
        needle = first.split("=", 1)[1] or needle
pats = ("lib/pkgconfig/*.pc", "lib/x86_64-linux-gnu/pkgconfig/*.pc",
        "pkgroot/usr/lib/x86_64-linux-gnu/pkgconfig/*.pc",
        "pkgroot/usr/lib/pkgconfig/*.pc", "pkgroot/usr/share/pkgconfig/*.pc")
files = []
for pat in pats:
    files += glob.glob(os.path.join(prefix, pat))
n = 0
for src in sorted(files):
    txt = open(src).read()
    if needle and needle != prefix:
        txt = txt.replace(needle, prefix)
    with open(os.path.join(dst, os.path.basename(src)), "w") as f:
        f.write(txt)
    n += 1
print("rewrote %d .pc files (needle=%s)" % (n, needle))
PY
}

build_tree() { # 在 $TREE 里跑 meson setup（首次）+ ninja；日志 $OUT/build-prefix.log（追加）
  local blog="$OUT/build-prefix.log"
  local jvm="$PREFIX/pkgroot/usr/lib/jvm/java-25-openjdk-amd64"
  local tool="$PREFIX/share/atl-java-tools"
  (
    cd "$TREE" || exit 2
    export PATH="$jvm/bin:$ART_OUT/bin:$PREFIX/bin:$PREFIX/pkgroot/usr/bin:$PATH"
    export PKG_CONFIG_PATH="$PC_DIR:/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/share/pkgconfig"
    export LDFLAGS="-L$PREFIX/lib/x86_64-linux-gnu -L$PREFIX/pkgroot/usr/lib/x86_64-linux-gnu"
    if [ ! -f build/build.ninja ]; then
      [ -d build ] && rm -rf build
      meson setup build --prefix="$PREFIX" \
        -Dc_args="-I$PREFIX/pkgroot/usr/include" \
        -Dcpp_args="-I$PREFIX/pkgroot/usr/include" \
        -Dasm_jar_path="$tool/asm-9.8.jar" \
        -Dasm_tree_jar_path="$tool/asm-tree-9.8.jar" \
        -Dgetopt_jar_path="$tool/java-getopt-1.0.13.jar" || exit 2
    fi
    ninja -C build || exit 2
  ) >> "$blog" 2>&1
  local brc=$?
  tail -3 "$blog" | sed 's/^/  /' >&2
  return $brc
}

install_artifacts() { # $1=产物目录 $2=前缀
  local art="$1" pf="$2"
  local jd="$pf/lib/x86_64-linux-gnu/java/dex/android_translation_layer"
  cp -f "$art/api-impl.jar" "$jd/api-impl.jar" || die_env "装 api-impl.jar 失败"
  cp -f "$art/libtranslation_layer_main.so" "$jd/natives/libtranslation_layer_main.so" || die_env "装 .so 失败"
  cp -f "$art/android-translation-layer" "$pf/bin/android-translation-layer" || die_env "装可执行件失败"
}

snapshot_artifacts() { # $1=目标目录
  mkdir -p "$1" || die_env "建不了 $1"
  cp -a "$TREE/build/api-impl.jar" "$TREE/build/libtranslation_layer_main.so" \
        "$TREE/build/android-translation-layer" "$1/" || die_env "快照构建产物失败"
}

do_build_prefix() {
  [ -d "$BASE_PREFIX/lib/x86_64-linux-gnu/java/dex/android_translation_layer" ] \
    || die_env "基线前缀不像 ATL 前缀: $BASE_PREFIX"
  [ -d "$BASE_TREE/src/api-impl" ] || die_env "找不到基线 ATL 源树: $BASE_TREE"
  local p
  for p in "${PATCHES[@]}"; do
    [ -f "$p" ] || die_env "找不到补丁: $p"
  done
  for pf in "$OUT/prefix-base" "$PREFIX"; do
    [ -L "$pf" ] && die_env "拒绝写穿软链前缀: $pf（--build-prefix 不能指向只读历史前缀软链；请用新目录）"
  done
  command -v meson >/dev/null || die_env "缺 meson"
  command -v ninja >/dev/null || die_env "缺 ninja"
  command -v git >/dev/null || die_env "缺 git"
  [ -x "$ART_OUT/bin/dx" ] || die_env "缺 art 的 dx: $ART_OUT/bin/dx"
  mkdir -p "$OUT" || die_env "建不了 $OUT"

  # 1) 源树：从基线树复制一份（基线只读），去掉照抄过来的 build/（里面记着旧绝对路径）
  if [ ! -d "$TREE/src/api-impl" ]; then
    log "复制基线源树 → $TREE"
    mkdir -p "$(dirname "$TREE")" || die_env "建不了 $(dirname "$TREE")"
    cp -a "$BASE_TREE" "$TREE" || die_env "复制源树失败"
    rm -rf "$TREE/build"
  fi
  # 基线树必须是 r127 已修树快照（ConsoleMessage.java 在），且本补丁尚未应用
  [ -f "$TREE/src/api-impl/android/webkit/ConsoleMessage.java" ] \
    || die_env "基线树不像 r127 已修树（缺 ConsoleMessage.java）: $TREE"

  # 2) 前缀：未修/已修两套都从基线前缀复制（基线只读）
  for pf in "$OUT/prefix-base" "$PREFIX"; do
    if [ ! -d "$pf/lib/x86_64-linux-gnu/java/dex/android_translation_layer" ]; then
      log "复制基线前缀 → $pf"
      rm -rf "$pf"
      cp -a "$BASE_PREFIX" "$pf" || die_env "复制前缀失败: $pf"
    fi
  done
  rewrite_pc "$PREFIX" "$PC_DIR" || die_env "改写 .pc 失败"

  # 3) 幂等：确保树处于未打补丁状态（多枚补丁按逆序反打）
  local i
  for ((i = ${#PATCHES[@]} - 1; i >= 0; i--)); do
    p="${PATCHES[$i]}"
    if git -C "$TREE" apply --check --reverse "$p" >/dev/null 2>&1; then
      log "树里已有补丁 $(basename "$p")，先反打以构建未修基线"
      git -C "$TREE" apply --reverse "$p" || die_env "反打补丁失败: $p"
    fi
  done
  for p in "${PATCHES[@]}"; do
    git -C "$TREE" apply --check "$p" >/dev/null 2>&1 \
      || die_env "补丁无法干净应用到基线树（基线不匹配）: $p"
  done

  # 4) 构建未修树 → 快照 → 装进 prefix-base（对照前缀）
  log "构建未修基线树（$TREE）"
  : > "$OUT/build-prefix.log"
  build_tree || { log "未修树构建失败 rc=$?（见 $OUT/build-prefix.log）"; return 1; }
  snapshot_artifacts "$OUT/base-artifacts"
  install_artifacts "$OUT/base-artifacts" "$OUT/prefix-base"

  # 5) 按序打补丁（0001+0002）→ 构建已修树 → 快照 → 装进 prefix
  for p in "${PATCHES[@]}"; do
    log "打补丁: $(basename "$p")"
    git -C "$TREE" apply "$p" || die_env "补丁打不上: $p"
  done
  log "构建已修树（$TREE）"
  build_tree || { log "已修树构建失败 rc=$?（见 $OUT/build-prefix.log）"; return 1; }
  snapshot_artifacts "$OUT/fixed-artifacts"
  install_artifacts "$OUT/fixed-artifacts" "$PREFIX"

  # 6) 产物 sha + 单变量证据
  {
    printf '# 未修/已修前缀产物（%s 构建，sha256）\n' "$UTC_DATE"
    for f in \
      "$OUT/prefix-base/lib/x86_64-linux-gnu/java/dex/android_translation_layer/api-impl.jar" \
      "$OUT/prefix-base/lib/x86_64-linux-gnu/java/dex/android_translation_layer/natives/libtranslation_layer_main.so" \
      "$OUT/prefix-base/bin/android-translation-layer" \
      "$PREFIX/lib/x86_64-linux-gnu/java/dex/android_translation_layer/api-impl.jar" \
      "$PREFIX/lib/x86_64-linux-gnu/java/dex/android_translation_layer/natives/libtranslation_layer_main.so" \
      "$PREFIX/bin/android-translation-layer"; do
      sha256sum "$f"
    done
  } > "$OUT/prefix-artifacts.sha256"
  LC_ALL=C diff -rq --no-dereference "$OUT/prefix-base" "$PREFIX" > "$OUT/prefix-vs-base.diff" 2>&1 || true
  log "已修前缀 = $PREFIX"
  log "base-prefix vs prefix 差异（应只 3 个产物）：$(grep -c ' differ$' "$OUT/prefix-vs-base.diff" 2>/dev/null || true) 个"
  if [ -s "$OUT/prefix-vs-base.diff" ]; then
    sed 's/^/  /' "$OUT/prefix-vs-base.diff" >&2
  fi
  return 0
}

# ---------- 构建：探针 APK ----------
gen_probe_data() { # $1=probe|blank|unhandled|falseclient $2=目录
  local variant="$1" dir="$2" flag=true has_client=true return_false=false
  case "$variant" in
    probe) ;;
    blank) flag=false ;;
    unhandled) has_client=false ;;
    falseclient) return_false=true ;;
    *) die_env "未知探针变体: $variant" ;;
  esac
  mkdir -p "$dir" || die_env "建不了 $dir"
  cat > "$dir/ProbeData.java" <<EOF
package com.example.atldialogprobe;

final class ProbeData {
	static final boolean DO_DIALOG = $flag;
	static final boolean HAS_CLIENT = $has_client;
	static final boolean RETURN_FALSE = $return_false;
}
EOF
}

build_variant() { # $1=probe|blank|unhandled|falseclient；stdout=apk 路径
  local variant="$1"
  local work="$OUT/build/$variant"
  mkdir -p "$work/classes" || die_env "建不了 $work/classes"
  command -v javac >/dev/null || die_env "缺 javac"
  [ -x "$BUILD_TOOLS/d8" ] || die_env "缺 $BUILD_TOOLS/d8（Android SDK build-tools）"
  [ -x "$BUILD_TOOLS/aapt2" ] || die_env "缺 $BUILD_TOOLS/aapt2"
  [ -f "$PLATFORM_JAR" ] || die_env "缺 $PLATFORM_JAR（android.jar 存根）"

  gen_probe_data "$variant" "$work/src/gen/com/example/atldialogprobe"
  javac -nowarn -source 8 -target 8 -bootclasspath "$PLATFORM_JAR" \
    -d "$work/classes" \
    "$PROBE_DIR/java/com/example/atldialogprobe/DialogProbeActivity.java" \
    "$work/src/gen/com/example/atldialogprobe/ProbeData.java" \
    > "$work/javac.log" 2>&1 || { sed 's/^/  /' "$work/javac.log" >&2; die_env "javac 失败（$variant）"; }

  mkdir -p "$work/dex" || die_env "建不了 $work/dex"
  "$BUILD_TOOLS/d8" --min-api 19 --lib "$PLATFORM_JAR" --output "$work/dex" \
    $(find "$work/classes" -name '*.class') > "$work/d8.log" 2>&1 \
    || { sed 's/^/  /' "$work/d8.log" >&2; die_env "d8 失败（$variant）"; }
  [ -s "$work/dex/classes.dex" ] || die_env "d8 没产出 classes.dex（$variant）"

  "$BUILD_TOOLS/aapt2" link -o "$work/base.apk" --manifest "$PROBE_DIR/AndroidManifest.xml" \
    -I "$PLATFORM_JAR" > "$work/aapt2.log" 2>&1 \
    || { sed 's/^/  /' "$work/aapt2.log" >&2; die_env "aapt2 link 失败（$variant）"; }

  local apk
  case "$variant" in
    probe) apk="$OUT/atl-dialog-probe.apk" ;;
    blank) apk="$OUT/atl-dialog-blank.apk" ;;
    unhandled) apk="$OUT/atl-dialog-unhandled.apk" ;;
    falseclient) apk="$OUT/atl-dialog-falseclient.apk" ;;
    *) die_env "未知探针变体: $variant" ;;
  esac
  cp -f "$work/base.apk" "$apk" || die_env "拷 base.apk 失败"
  ( cd "$work/dex" && zip -q -X -f "$apk" classes.dex ) || ( cd "$work/dex" && zip -q -X "$apk" classes.dex ) \
    || die_env "zip 注入 classes.dex 失败（$variant）"
  command -v unzip >/dev/null && unzip -Z1 "$apk" | grep -qx 'classes.dex' || die_env "APK 里没有 classes.dex"
  printf '%s' "$apk"
}

do_build() {
  mkdir -p "$OUT" || die_env "建不了 $OUT"
  local v apks="" a
  for v in probe blank unhandled falseclient; do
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

archive_prev_fail() { # $1=arm（上一轮契约不符的整目录另存，不覆盖失败证据）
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
  local prefix; prefix="$(arm_prefix "$arm")" || { log "未知臂 $arm"; return 2; }
  local envspec; envspec="$(arm_env "$arm")" || { log "未知臂 $arm"; return 2; }
  local rundir="$OUT/run-$arm"
  [ -f "$apk" ] || { log "缺 APK: $apk（先 --build）"; return 2; }
  verify_apk_sha "$apk" || return 2
  [ -d "$prefix/lib/x86_64-linux-gnu/java/dex/android_translation_layer" ] \
    || { log "前缀不像 ATL 前缀: $prefix（先 --build-prefix / --base-prefix）"; return 2; }
  command -v vscreen >/dev/null || die_env "找不到 vscreen（无头显示入口）"

  archive_prev_fail "$arm"
  rm -rf "$rundir"; mkdir -p "$rundir" || die_env "建不了 $rundir"
  log "跑 $arm（apk=$(basename "$apk") prefix=$prefix profile=$PROFILE timeout=${TIMEOUT}s env=[$envspec]）→ $rundir"
  local run_rc=0
  # shellcheck disable=SC2086
  env $envspec ATL_PREFIX="$prefix" ATL_P2_OUT="$rundir" \
      timeout -k 10 $((TIMEOUT + 45)) \
      bash "$REPO_ROOT/atl/runtime/scripts/atl-sandbox.sh" --run -t "$TIMEOUT" -p "$PROFILE" "$apk" \
      > "$rundir/sandbox.out" 2>&1 || run_rc=$?

  # 环境门（P2-1，2026-12-22 收敛）：只有「夹具/环境不可用」才 rc=2 且不产出 verdict：
  #   - sandbox.out 缺 stage=/attribution= 字段（夹具没跑起来）
  #   - stage=2-art-boot（未进 App）
  #   - attribution=ran_nowindow（App 起但没出窗，如 --out 在 /tmp 前缀不可见）
  #   - attribution=unclear 且 signal=0（归因不明但无崩溃）
  # 其余（stage=3-native / 4-framework 的 vulkan|gl|native_symbol|java_class|webview|system_service，
  # 或 signal>0 的崩溃）走原 verdict 路径出 FAIL/rc=1 —— 真回归不得被读成「环境不可用」。
  local sout="$rundir/sandbox.out"
  local stage attribution signal why=""
  stage="$(sed -n 's/^stage=//p' "$sout" 2>/dev/null | head -1)"
  attribution="$(sed -n 's/^attribution=//p' "$sout" 2>/dev/null | head -1)"
  signal="$(sed -n 's/.*signal=\([0-9][0-9]*\).*/\1/p' "$sout" 2>/dev/null | head -1)"
  signal="${signal:-0}"
  if [ ! -f "$sout" ] || [ -z "$stage" ] || [ -z "$attribution" ]; then
    why="缺 sandbox.out 或 stage=/attribution= 字段"
  elif [ "$signal" -gt 0 ]; then
    why=""   # 有崩溃信号 ⇒ 走 verdict 路径（真回归判 FAIL，不归环境不可用）
  elif [ "$stage" = "2-art-boot" ]; then
    why="stage=2-art-boot（夹具未进 App）"
  elif [ "$attribution" = "ran_nowindow" ]; then
    why="attribution=ran_nowindow（App 未出窗）"
  elif [ "$attribution" = "unclear" ]; then
    why="attribution=unclear 且 signal=0（无崩溃）"
  fi
  if [ -n "$why" ]; then
    log "$arm 环境不可用：$why（sandbox_rc=$run_rc；见 $sout）⇒ rc=2，不出判据"
    return 2
  fi

  local logf; logf="$(find "$rundir" -name atl.log -path '*/raw/*' 2>/dev/null | head -1)"
  # 没有 raw/atl.log = 夹具本身没跑起来 ⇒ 环境不可用，绝不拿空日志出假阴性
  [ -n "$logf" ] || { log "缺 raw/atl.log（sandbox_rc=$run_rc；见 $rundir/sandbox.out）⇒ 环境不可用，不出判据"; return 2; }
  local verdict reason detail
  IFS=$'\t' read -r verdict reason detail <<<"$(verdict_of "$logf" "$arm")"
  local contract; contract="$(arm_contract "$arm" "$verdict" "$reason")"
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
    printf 'atl_log=%s\n' "$logf"
  } > "$rundir/verdict.txt"
  log "$arm → $verdict/$reason（contract=$contract）"
  [ "$contract" = ok ]
}

do_run() {
  mkdir -p "$OUT" || die_env "建不了 $OUT"
  local arm rc_arm envfail=0 anyfail=0
  {
    printf 'arm\tverdict\treason\tcontract\tapk\tapk_sha256\tenv_spec\n'
  } > "$OUT/summary.tsv"
  for arm in $ARMS; do
    run_one "$arm"; rc_arm=$?
    [ "$rc_arm" -ge 2 ] && envfail=1
    [ "$rc_arm" = 1 ] && anyfail=1
    printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
      "$arm" \
      "$(sed -n 's/^verdict=//p' "$OUT/run-$arm/verdict.txt" 2>/dev/null)" \
      "$(sed -n 's/^reason=//p' "$OUT/run-$arm/verdict.txt" 2>/dev/null)" \
      "$(sed -n 's/^contract=//p' "$OUT/run-$arm/verdict.txt" 2>/dev/null)" \
      "$(sed -n 's/^apk=//p' "$OUT/run-$arm/verdict.txt" 2>/dev/null)" \
      "$(sed -n 's/^apk_sha256=//p' "$OUT/run-$arm/verdict.txt" 2>/dev/null)" \
      "$(sed -n 's/^env_spec=//p' "$OUT/run-$arm/verdict.txt" 2>/dev/null)" \
      >> "$OUT/summary.tsv"
  done
  cat "$OUT/summary.tsv"
  if [ "$envfail" = 1 ]; then
    log "环境不可用（臂 $ARMS；APK/前缀缺件或陈旧，未产出完整判据）"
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
mklog() { # $1=文件 $2..=PROBE 行（不含 "PROBE "）
  local f="$1"; shift
  : > "$f"
  local l
  for l in "$@"; do printf 'PROBE %s\n' "$l" >> "$f"; done
}

self_test() {
  local tmp n_pass=0 n_fail=0 fails=""
  tmp="$(mktemp -d)" || die_env "建不了临时目录"
  chk() { # $1=名字 $2=期望 $3=实际
    if [ "$2" = "$3" ]; then n_pass=$((n_pass + 1)); printf '  PASS  %-44s %s\n' "$1" "$3"
    else n_fail=$((n_fail + 1)); fails="$fails $1"; printf '  FAIL  %-44s 期望=%s 实际=%s\n' "$1" "$2" "$3"; fi
  }
  # 构造一份 fixed 臂日志；参数：文件，随后 KEY=VALUE（KEY ∈ alert yes no prompt prompt_cancel page result），
  # 未给 KEY 用标准行，给 VALUE=- 表示省略该行。
  mkfixed_log() {
    local f="$1"; shift
    local -A ov=()
    local kv key line
    for kv in "$@"; do ov["${kv%%=*}"]="${kv#*=}"; done
    local -a lines=("onCreate do_dialog=true" "content_view_set")
    for key in alert yes no prompt prompt_cancel page result; do
      case "$key" in
        alert) line="js_alert msg=$EXPECT_ALERT url=$EXPECT_URL" ;;
        yes) line="js_confirm msg=$EXPECT_YES action=confirm url=$EXPECT_URL" ;;
        no) line="js_confirm msg=$EXPECT_NO action=cancel url=$EXPECT_URL" ;;
        prompt) line="js_prompt msg=$EXPECT_PROMPT default=$EXPECT_DEFAULT action=confirm url=$EXPECT_URL" ;;
        prompt_cancel) line="js_prompt msg=$EXPECT_PROMPT_CANCEL default=$EXPECT_DEFAULT2 action=cancel url=$EXPECT_URL" ;;
        page) line="page_finished url=$EXPECT_URL" ;;
        result) line="js_result url=$EXPECT_RESULT" ;;
      esac
      if [ -n "${ov[$key]+x}" ]; then
        line="${ov[$key]}"
        [ "$line" = "-" ] && continue
      fi
      lines+=("$line")
    done
    mklog "$f" "${lines[@]}"
  }
  local common_fixed=(
    "onCreate do_dialog=true"
    "content_view_set"
    "js_alert msg=$EXPECT_ALERT url=$EXPECT_URL"
    "js_confirm msg=$EXPECT_YES action=confirm url=$EXPECT_URL"
    "js_confirm msg=$EXPECT_NO action=cancel url=$EXPECT_URL"
    "js_prompt msg=$EXPECT_PROMPT default=$EXPECT_DEFAULT action=confirm url=$EXPECT_URL"
    "js_prompt msg=$EXPECT_PROMPT_CANCEL default=$EXPECT_DEFAULT2 action=cancel url=$EXPECT_URL"
    "page_finished url=$EXPECT_URL"
    "js_result url=$EXPECT_RESULT"
  )
  mklog "$tmp/fixed.log" "${common_fixed[@]}"
  mklog "$tmp/base.log" \
    "onCreate do_dialog=true" \
    "content_view_set"
  mklog "$tmp/blank.log" \
    "onCreate do_dialog=false" \
    "content_view_set" \
    "dialog_skipped (negative control)"
  : > "$tmp/empty.log"

  # --- 判据正例 ---
  chk "fixed 正例⇒PASS webview-dialogs-ok" "PASS	webview-dialogs-ok" "$(verdict_of "$tmp/fixed.log" dialog-fixed | cut -f1-2)"
  # ART 会给紧跟 onCreate 的下一行前置 NUL（r109 实测）——判据必须仍能解析
  {
    printf '\0PROBE onCreate do_dialog=true\nPROBE content_view_set\n'
    for l in "${common_fixed[@]:2}"; do printf '\0PROBE %s\n' "$l"; done
  } > "$tmp/nul.log"
  chk "NUL 前缀行仍可解析⇒PASS" "PASS	webview-dialogs-ok" "$(verdict_of "$tmp/nul.log" dialog-fixed | cut -f1-2)"
  chk "baseline 桩态⇒FAIL callbacks-missing" "FAIL	dialog-callbacks-missing" "$(verdict_of "$tmp/base.log" dialog-baseline | cut -f1-2)"
  chk "blank 阴性⇒FAIL neg-ctl" "FAIL	negative-control-blank" "$(verdict_of "$tmp/blank.log" dialog-blank | cut -f1-2)"

  # --- fixed 臂坏值必红 ---
  mkfixed_log "$tmp/f-alert-wrong.log" "alert=js_alert msg=WRONG url=$EXPECT_URL"
  chk "fixed alert 错值⇒alert-mismatch" "FAIL	alert-mismatch" "$(verdict_of "$tmp/f-alert-wrong.log" dialog-fixed | cut -f1-2)"
  mkfixed_log "$tmp/f-alert-missing.log" "alert=-"
  chk "fixed 缺 alert⇒alert-not-reported" "FAIL	alert-not-reported" "$(verdict_of "$tmp/f-alert-missing.log" dialog-fixed | cut -f1-2)"
  mkfixed_log "$tmp/f-yes-action.log" "yes=js_confirm msg=$EXPECT_YES action=cancel url=$EXPECT_URL"
  chk "fixed confirm-yes 动作错⇒action-mismatch" "FAIL	confirm-action-mismatch" "$(verdict_of "$tmp/f-yes-action.log" dialog-fixed | cut -f1-2)"
  mkfixed_log "$tmp/f-yes-missing.log" "yes=-"
  chk "fixed 缺 confirm-yes⇒not-reported" "FAIL	confirm-yes-not-reported" "$(verdict_of "$tmp/f-yes-missing.log" dialog-fixed | cut -f1-2)"
  mkfixed_log "$tmp/f-no-action.log" "no=js_confirm msg=$EXPECT_NO action=confirm url=$EXPECT_URL"
  chk "fixed confirm-no 动作错⇒cancel-mismatch" "FAIL	confirm-cancel-mismatch" "$(verdict_of "$tmp/f-no-action.log" dialog-fixed | cut -f1-2)"
  mkfixed_log "$tmp/f-no-missing.log" "no=-"
  chk "fixed 缺 confirm-no⇒not-reported" "FAIL	confirm-no-not-reported" "$(verdict_of "$tmp/f-no-missing.log" dialog-fixed | cut -f1-2)"
  mkfixed_log "$tmp/f-prompt-default.log" "prompt=js_prompt msg=$EXPECT_PROMPT default=WRONG action=confirm url=$EXPECT_URL"
  chk "fixed prompt default 错⇒default-mismatch" "FAIL	prompt-default-mismatch" "$(verdict_of "$tmp/f-prompt-default.log" dialog-fixed | cut -f1-2)"
  mkfixed_log "$tmp/f-prompt-missing.log" "prompt=-"
  chk "fixed 缺 prompt⇒prompt-not-reported" "FAIL	prompt-not-reported" "$(verdict_of "$tmp/f-prompt-missing.log" dialog-fixed | cut -f1-2)"
  mkfixed_log "$tmp/f-prompt-cancel-missing.log" "prompt_cancel=js_prompt msg=ATL-R132-OTHER default=$EXPECT_DEFAULT2 action=cancel url=$EXPECT_URL"
  chk "fixed 缺 prompt-cancel⇒prompt-cancel-not-reported" "FAIL	prompt-cancel-not-reported" "$(verdict_of "$tmp/f-prompt-cancel-missing.log" dialog-fixed | cut -f1-2)"
  mkfixed_log "$tmp/f-prompt-cancel-default.log" "prompt_cancel=js_prompt msg=$EXPECT_PROMPT_CANCEL default=WRONG action=cancel url=$EXPECT_URL"
  chk "fixed prompt-cancel default 错⇒prompt-cancel-default-mismatch" "FAIL	prompt-cancel-default-mismatch" "$(verdict_of "$tmp/f-prompt-cancel-default.log" dialog-fixed | cut -f1-2)"
  mkfixed_log "$tmp/f-prompt-cancel-action.log" "prompt_cancel=js_prompt msg=$EXPECT_PROMPT_CANCEL default=$EXPECT_DEFAULT2 action=confirm url=$EXPECT_URL"
  chk "fixed prompt-cancel action 错⇒prompt-cancel-mismatch" "FAIL	prompt-cancel-mismatch" "$(verdict_of "$tmp/f-prompt-cancel-action.log" dialog-fixed | cut -f1-2)"
  mkfixed_log "$tmp/f-prompt-url.log" "prompt=js_prompt msg=$EXPECT_PROMPT default=$EXPECT_DEFAULT action=confirm url=https://wrong"
  chk "fixed prompt url 错⇒prompt-mismatch" "FAIL	prompt-mismatch" "$(verdict_of "$tmp/f-prompt-url.log" dialog-fixed | cut -f1-2)"
  mkfixed_log "$tmp/f-nopage.log" "page=-"
  chk "fixed 无 page_finished⇒page-not-finished" "FAIL	page-not-finished" "$(verdict_of "$tmp/f-nopage.log" dialog-fixed | cut -f1-2)"
  mkfixed_log "$tmp/f-noresult.log" "result=-"
  chk "fixed 缺 js_result⇒result-not-reported" "FAIL	result-not-reported" "$(verdict_of "$tmp/f-noresult.log" dialog-fixed | cut -f1-2)"
  mkfixed_log "$tmp/f-result-wrong.log" "result=js_result url=atlprobe://dialog?yes=true&no=false&prompt=WRONG&prompt_cancel_null=true"
  chk "fixed 返回值错⇒result-mismatch" "FAIL	result-mismatch" "$(verdict_of "$tmp/f-result-wrong.log" dialog-fixed | cut -f1-2)"
  mkfixed_log "$tmp/f-result-yesfalse.log" "result=js_result url=atlprobe://dialog?yes=false&no=false&prompt=$EXPECT_REPLY&prompt_cancel_null=true"
  chk "fixed confirm 返回错⇒result-mismatch" "FAIL	result-mismatch" "$(verdict_of "$tmp/f-result-yesfalse.log" dialog-fixed | cut -f1-2)"
  mkfixed_log "$tmp/f-result-cancel-null-false.log" "result=js_result url=atlprobe://dialog?yes=true&no=false&prompt=$EXPECT_REPLY&prompt_cancel_null=false"
  chk "fixed prompt-cancel 非 null⇒result-mismatch" "FAIL	result-mismatch" "$(verdict_of "$tmp/f-result-cancel-null-false.log" dialog-fixed | cut -f1-2)"
  mkfixed_log "$tmp/f-dup.log"
  printf 'PROBE js_alert msg=%s url=%s\n' "$EXPECT_ALERT" "$EXPECT_URL" >> "$tmp/f-dup.log"
  chk "fixed alert 重复⇒dialog-call-count" "FAIL	dialog-call-count" "$(verdict_of "$tmp/f-dup.log" dialog-fixed | cut -f1-2)"
  chk "fixed 空日志⇒no-probe-output" "FAIL	no-probe-output" "$(verdict_of "$tmp/empty.log" dialog-fixed | cut -f1-2)"
  mklog "$tmp/f-nocv.log" "onCreate do_dialog=true" \
    "js_alert msg=$EXPECT_ALERT url=$EXPECT_URL" \
    "js_confirm msg=$EXPECT_YES action=confirm url=$EXPECT_URL" \
    "js_confirm msg=$EXPECT_NO action=cancel url=$EXPECT_URL" \
    "js_prompt msg=$EXPECT_PROMPT default=$EXPECT_DEFAULT action=confirm url=$EXPECT_URL" \
    "js_prompt msg=$EXPECT_PROMPT_CANCEL default=$EXPECT_DEFAULT2 action=cancel url=$EXPECT_URL" \
    "page_finished url=$EXPECT_URL" "js_result url=$EXPECT_RESULT"
  chk "fixed 缺 content_view_set⇒no-probe-output" "FAIL	no-probe-output" "$(verdict_of "$tmp/f-nocv.log" dialog-fixed | cut -f1-2)"

  # --- unhandled 臂：无 WebChromeClient 时不得有 js_* 回调日志；页面不阻塞、返回值按取消/null ---
  mklog "$tmp/unhandled.log" \
    "onCreate do_dialog=true" "content_view_set" \
    "page_finished url=$EXPECT_URL" \
    "js_result url=$EXPECT_UNHANDLED_RESULT"
  chk "unhandled 正例⇒PASS unhandled-dismissed-ok" "PASS	unhandled-dismissed-ok" "$(verdict_of "$tmp/unhandled.log" dialog-unhandled | cut -f1-2)"
  mklog "$tmp/unhandled-js.log" \
    "onCreate do_dialog=true" "content_view_set" \
    "js_alert msg=$EXPECT_ALERT url=$EXPECT_URL" \
    "page_finished url=$EXPECT_URL" \
    "js_result url=$EXPECT_UNHANDLED_RESULT"
  chk "unhandled 竟有回调⇒unhandled-callbacks" "FAIL	unhandled-callbacks" "$(verdict_of "$tmp/unhandled-js.log" dialog-unhandled | cut -f1-2)"
  mklog "$tmp/unhandled-nopage.log" \
    "onCreate do_dialog=true" "content_view_set" \
    "js_result url=$EXPECT_UNHANDLED_RESULT"
  chk "unhandled 无 page_finished⇒page-not-finished" "FAIL	page-not-finished" "$(verdict_of "$tmp/unhandled-nopage.log" dialog-unhandled | cut -f1-2)"
  mklog "$tmp/unhandled-nostart.log" "content_view_set" \
    "page_finished url=$EXPECT_URL" \
    "js_result url=$EXPECT_UNHANDLED_RESULT"
  chk "unhandled 无启动行⇒no-probe-output" "FAIL	no-probe-output" "$(verdict_of "$tmp/unhandled-nostart.log" dialog-unhandled | cut -f1-2)"
  mklog "$tmp/unhandled-noresult.log" \
    "onCreate do_dialog=true" "content_view_set" \
    "page_finished url=$EXPECT_URL"
  chk "unhandled 缺 js_result⇒result-not-reported" "FAIL	result-not-reported" "$(verdict_of "$tmp/unhandled-noresult.log" dialog-unhandled | cut -f1-2)"
  mklog "$tmp/unhandled-result-wrong.log" \
    "onCreate do_dialog=true" "content_view_set" \
    "page_finished url=$EXPECT_URL" \
    "js_result url=atlprobe://dialog?yes=true&no=false&prompt=null&prompt_cancel_null=true"
  chk "unhandled yes 应为 false⇒result-mismatch" "FAIL	result-mismatch" "$(verdict_of "$tmp/unhandled-result-wrong.log" dialog-unhandled | cut -f1-2)"
  mklog "$tmp/unhandled-cancel-not-null.log" \
    "onCreate do_dialog=true" "content_view_set" \
    "page_finished url=$EXPECT_URL" \
    "js_result url=atlprobe://dialog?yes=false&no=false&prompt=null&prompt_cancel_null=false"
  chk "unhandled prompt-cancel 非 null⇒result-mismatch" "FAIL	result-mismatch" "$(verdict_of "$tmp/unhandled-cancel-not-null.log" dialog-unhandled | cut -f1-2)"

  # --- falseclient 臂：覆写回调但返回 false ⇒ 回调日志（含 return=false ×5）照出，结果同取消/null ---
  local -a fc_lines=(
    "onCreate do_dialog=true"
    "content_view_set"
    "js_alert msg=$EXPECT_ALERT url=$EXPECT_URL"
    "js_return type=alert return=false"
    "js_confirm msg=$EXPECT_YES action=confirm url=$EXPECT_URL"
    "js_return type=confirm return=false"
    "js_confirm msg=$EXPECT_NO action=cancel url=$EXPECT_URL"
    "js_return type=confirm return=false"
    "js_prompt msg=$EXPECT_PROMPT default=$EXPECT_DEFAULT action=confirm url=$EXPECT_URL"
    "js_return type=prompt return=false"
    "js_prompt msg=$EXPECT_PROMPT_CANCEL default=$EXPECT_DEFAULT2 action=cancel url=$EXPECT_URL"
    "js_return type=prompt return=false"
    "page_finished url=$EXPECT_URL"
    "js_result url=$EXPECT_UNHANDLED_RESULT"
  )
  mklog "$tmp/falseclient.log" "${fc_lines[@]}"
  chk "falseclient 正例⇒PASS falseclient-cancelled-ok" "PASS	falseclient-cancelled-ok" "$(verdict_of "$tmp/falseclient.log" dialog-falseclient | cut -f1-2)"
  # 去掉 js_return 行 ⇒ 判红（不能靠 unhandled 日志冒充返回 false 分支）
  mklog "$tmp/fc-no-return.log" \
    "onCreate do_dialog=true" "content_view_set" \
    "js_alert msg=$EXPECT_ALERT url=$EXPECT_URL" \
    "js_confirm msg=$EXPECT_YES action=confirm url=$EXPECT_URL" \
    "js_confirm msg=$EXPECT_NO action=cancel url=$EXPECT_URL" \
    "js_prompt msg=$EXPECT_PROMPT default=$EXPECT_DEFAULT action=confirm url=$EXPECT_URL" \
    "js_prompt msg=$EXPECT_PROMPT_CANCEL default=$EXPECT_DEFAULT2 action=cancel url=$EXPECT_URL" \
    "page_finished url=$EXPECT_URL" \
    "js_result url=$EXPECT_UNHANDLED_RESULT"
  chk "falseclient 缺 js_return⇒return-false-not-reported" "FAIL	return-false-not-reported" "$(verdict_of "$tmp/fc-no-return.log" dialog-falseclient | cut -f1-2)"
  # 回调日志缺失（无 client 日志）⇒ 判红
  mklog "$tmp/fc-no-callbacks.log" \
    "onCreate do_dialog=true" "content_view_set" \
    "page_finished url=$EXPECT_URL" \
    "js_result url=$EXPECT_UNHANDLED_RESULT"
  chk "falseclient 无回调日志⇒alert-not-reported" "FAIL	alert-not-reported" "$(verdict_of "$tmp/fc-no-callbacks.log" dialog-falseclient | cut -f1-2)"
  # 结果带 confirm 值 ⇒ 判红（返回 false 必须按取消/null）
  mklog "$tmp/fc-yes-true.log" \
    "onCreate do_dialog=true" "content_view_set" \
    "js_alert msg=$EXPECT_ALERT url=$EXPECT_URL" "js_return type=alert return=false" \
    "js_confirm msg=$EXPECT_YES action=confirm url=$EXPECT_URL" "js_return type=confirm return=false" \
    "js_confirm msg=$EXPECT_NO action=cancel url=$EXPECT_URL" "js_return type=confirm return=false" \
    "js_prompt msg=$EXPECT_PROMPT default=$EXPECT_DEFAULT action=confirm url=$EXPECT_URL" "js_return type=prompt return=false" \
    "js_prompt msg=$EXPECT_PROMPT_CANCEL default=$EXPECT_DEFAULT2 action=cancel url=$EXPECT_URL" "js_return type=prompt return=false" \
    "page_finished url=$EXPECT_URL" \
    "js_result url=atlprobe://dialog?yes=true&no=false&prompt=null&prompt_cancel_null=true"
  chk "falseclient 结果非取消/null⇒result-mismatch" "FAIL	result-mismatch" "$(verdict_of "$tmp/fc-yes-true.log" dialog-falseclient | cut -f1-2)"
  # 只有 1 条 js_return confirm（少一条）⇒ 判红
  mklog "$tmp/fc-short-return.log" \
    "onCreate do_dialog=true" "content_view_set" \
    "js_alert msg=$EXPECT_ALERT url=$EXPECT_URL" "js_return type=alert return=false" \
    "js_confirm msg=$EXPECT_YES action=confirm url=$EXPECT_URL" "js_return type=confirm return=false" \
    "js_confirm msg=$EXPECT_NO action=cancel url=$EXPECT_URL" \
    "js_prompt msg=$EXPECT_PROMPT default=$EXPECT_DEFAULT action=confirm url=$EXPECT_URL" "js_return type=prompt return=false" \
    "js_prompt msg=$EXPECT_PROMPT_CANCEL default=$EXPECT_DEFAULT2 action=cancel url=$EXPECT_URL" "js_return type=prompt return=false" \
    "page_finished url=$EXPECT_URL" \
    "js_result url=$EXPECT_UNHANDLED_RESULT"
  chk "falseclient 缺一条 return=false⇒return-false-not-reported" "FAIL	return-false-not-reported" "$(verdict_of "$tmp/fc-short-return.log" dialog-falseclient | cut -f1-2)"
  mklog "$tmp/fc-nopage.log" \
    "onCreate do_dialog=true" "content_view_set" \
    "js_alert msg=$EXPECT_ALERT url=$EXPECT_URL" "js_return type=alert return=false" \
    "js_confirm msg=$EXPECT_YES action=confirm url=$EXPECT_URL" "js_return type=confirm return=false" \
    "js_confirm msg=$EXPECT_NO action=cancel url=$EXPECT_URL" "js_return type=confirm return=false" \
    "js_prompt msg=$EXPECT_PROMPT default=$EXPECT_DEFAULT action=confirm url=$EXPECT_URL" "js_return type=prompt return=false" \
    "js_prompt msg=$EXPECT_PROMPT_CANCEL default=$EXPECT_DEFAULT2 action=cancel url=$EXPECT_URL" "js_return type=prompt return=false" \
    "js_result url=$EXPECT_UNHANDLED_RESULT"
  chk "falseclient 无 page_finished⇒page-not-finished" "FAIL	page-not-finished" "$(verdict_of "$tmp/fc-nopage.log" dialog-falseclient | cut -f1-2)"

  # --- baseline 臂：未修前缀若竟有 js_* 行 ⇒ 单变量前提破了（判红给证据，不是当成 PASS）---
  mklog "$tmp/base-js.log" "onCreate do_dialog=true" "content_view_set" \
    "js_alert msg=$EXPECT_ALERT url=$EXPECT_URL"
  chk "baseline 竟有回调⇒unexpected-callbacks" "PASS	unexpected-dialog-callbacks" "$(verdict_of "$tmp/base-js.log" dialog-baseline | cut -f1-2)"
  mklog "$tmp/base-nostart.log" "content_view_set"
  chk "baseline 无启动行⇒no-probe-output" "FAIL	no-probe-output" "$(verdict_of "$tmp/base-nostart.log" dialog-baseline | cut -f1-2)"

  # --- blank 臂：若出现 js_* 标记 ⇒ 判据可被非回调路径满足（无牙）---
  mklog "$tmp/blank-js.log" "onCreate do_dialog=false" "content_view_set" \
    "dialog_skipped (negative control)" "js_alert msg=$EXPECT_ALERT url=$EXPECT_URL"
  chk "blank 竟有回调⇒criterion-vacuous" "PASS	criterion-vacuous" "$(verdict_of "$tmp/blank-js.log" dialog-blank | cut -f1-2)"
  mklog "$tmp/blank-noskip.log" "onCreate do_dialog=false" "content_view_set"
  chk "blank 缺 skipped 标记⇒no-probe-output" "FAIL	no-probe-output" "$(verdict_of "$tmp/blank-noskip.log" dialog-blank | cut -f1-2)"

  # --- 臂契约：符合 = ok，错配 = mismatch ---
  chk "契约 fixed PASS/webview-dialogs-ok" "ok" "$(arm_contract dialog-fixed PASS webview-dialogs-ok)"
  chk "契约 fixed FAIL 错配" "mismatch" "$(arm_contract dialog-fixed FAIL alert-mismatch)"
  chk "契约 baseline FAIL/dialog-callbacks-missing" "ok" "$(arm_contract dialog-baseline FAIL dialog-callbacks-missing)"
  chk "契约 baseline PASS 错配" "mismatch" "$(arm_contract dialog-baseline PASS unexpected-dialog-callbacks)"
  chk "契约 blank FAIL/neg-ctl" "ok" "$(arm_contract dialog-blank FAIL negative-control-blank)"
  chk "契约 blank PASS 错配" "mismatch" "$(arm_contract dialog-blank PASS criterion-vacuous)"
  chk "契约 unhandled PASS/unhandled-dismissed-ok" "ok" "$(arm_contract dialog-unhandled PASS unhandled-dismissed-ok)"
  chk "契约 unhandled FAIL 错配" "mismatch" "$(arm_contract dialog-unhandled FAIL result-mismatch)"
  chk "契约 falseclient PASS/falseclient-cancelled-ok" "ok" "$(arm_contract dialog-falseclient PASS falseclient-cancelled-ok)"
  chk "契约 falseclient FAIL 错配" "mismatch" "$(arm_contract dialog-falseclient FAIL result-mismatch)"
  chk "契约 未知臂" "mismatch" "$(arm_contract bogus PASS webview-dialogs-ok)"
  chk "契约 fixed PASS/alert-mismatch 错配" "mismatch" "$(arm_contract dialog-fixed PASS alert-mismatch)"

  # --- 单变量结构：baseline 与 fixed 同一枚 APK、前缀不同；blank/unhandled/falseclient 同已修前缀、APK 不同；五臂 env 相同 ---
  chk "baseline/fixed 同一枚 APK" "$(basename "$(arm_apk dialog-baseline)")" "$(basename "$(arm_apk dialog-fixed)")"
  a="$(basename "$(arm_apk dialog-baseline)")"; b="$(basename "$(arm_apk dialog-blank)")"
  [ "$a" != "$b" ] && d=ok || d=bad
  chk "blank 与 probe 是不同 APK" "ok" "$d"
  a="$(arm_prefix dialog-baseline)"; b="$(arm_prefix dialog-fixed)"
  [ "$a" != "$b" ] && d=ok || d=bad
  chk "baseline/fixed 前缀不同" "ok" "$d"
  case "$a" in */prefix-base) d=ok ;; *) d=bad ;; esac
  chk "baseline 用未修对照前缀（*/prefix-base）" "ok" "$d"
  chk "fixed/blank 同一已修前缀" "$(arm_prefix dialog-fixed)" "$(arm_prefix dialog-blank)"
  chk "fixed/unhandled 同一已修前缀" "$(arm_prefix dialog-fixed)" "$(arm_prefix dialog-unhandled)"
  chk "fixed/falseclient 同一已修前缀" "$(arm_prefix dialog-fixed)" "$(arm_prefix dialog-falseclient)"
  a="$(basename "$(arm_apk dialog-baseline)")"; b="$(basename "$(arm_apk dialog-unhandled)")"
  [ "$a" != "$b" ] && d=ok || d=bad
  chk "unhandled 与 probe 是不同 APK" "ok" "$d"
  a="$(basename "$(arm_apk dialog-baseline)")"; b="$(basename "$(arm_apk dialog-falseclient)")"
  [ "$a" != "$b" ] && d=ok || d=bad
  chk "falseclient 与 probe 是不同 APK" "ok" "$d"
  chk "五臂夹具 env 完全相同" "ok" "$( [ "$(arm_env dialog-baseline)" = "$(arm_env dialog-fixed)" ] && [ "$(arm_env dialog-fixed)" = "$(arm_env dialog-blank)" ] && [ "$(arm_env dialog-blank)" = "$(arm_env dialog-unhandled)" ] && [ "$(arm_env dialog-unhandled)" = "$(arm_env dialog-falseclient)" ] && echo ok || echo bad )"
  case "$(arm_env dialog-fixed)" in
    *WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS=1*ATL_UGLY_ENABLE_WEBVIEW=1*) d=ok ;;
    *) d=bad ;;
  esac
  chk "夹具 env 含 WebKit 沙箱关+WebView 开档" "ok" "$d"

  # --- --build-prefix 必须打完整系列（0001+0002），不得漏掉第二枚 commit ---
  d=ok
  for p in "${PATCHES[@]}"; do [ -f "$p" ] || d=bad; done
  chk "PATCHES 每枚补丁文件存在" "ok" "$d"
  case " ${PATCHES[*]} " in
    *0002-webview-async-jsdialog.patch*) d=ok ;;
    *) d=bad ;;
  esac
  chk "PATCHES 含 0002（--build-prefix 不漏第二枚 commit）" "ok" "$d"
  chk "PATCHES 顺序 0001→0002" "ok" "$( case "${PATCHES[0]} ${PATCHES[1]}" in *0001-webchrome-js-dialogs.patch*0002-webview-async-jsdialog.patch*) echo ok ;; *) echo bad ;; esac )"

  # --- 环境阴性：APK sha 不符 / 缺 APK / 缺前缀 / 未知臂 ⇒ rc=2（不得当成判 FAIL）---
  local rc=0 sub="$tmp/runsb"
  mkdir -p "$sub"
  printf 'not-an-apk\n' > "$sub/atl-dialog-probe.apk"
  printf 'deadbeef  atl-dialog-probe.apk\n' > "$sub/probe-apks.sha256"
  ( OUT="$sub"; run_one dialog-fixed ) > "$tmp/run_one_sha.log" 2>&1 || rc=$?
  chk "APK sha 不符⇒rc=2" "2" "$rc"
  rm -f "$sub/atl-dialog-probe.apk" "$sub/probe-apks.sha256"
  rc=0
  ( OUT="$sub"; run_one dialog-fixed ) > "$tmp/run_one_missing.log" 2>&1 || rc=$?
  chk "APK 缺失⇒rc=2" "2" "$rc"
  rc=0
  ( OUT="$sub"; run_one bogus-arm ) > "$tmp/run_one_badarm.log" 2>&1 || rc=$?
  chk "未知臂⇒rc=2" "2" "$rc"
  printf 'x\n' > "$sub/atl-dialog-probe.apk"
  printf '%s  atl-dialog-probe.apk\n' "$(sha256sum "$sub/atl-dialog-probe.apk" | cut -d' ' -f1)" > "$sub/probe-apks.sha256"
  rc=0
  ( OUT="$sub"; PREFIX="$tmp/no-such-prefix"; run_one dialog-fixed ) \
    > "$tmp/run_one_noprefix.log" 2>&1 || rc=$?
  chk "前缀缺件⇒rc=2" "2" "$rc"

  # --- P2-1 环境门：raw/atl.log 存在但 sandbox.out 未到窗口阶段 / 归因不明 ⇒ rc=2，不得产出 FAIL verdict ---
  local gate="$tmp/sbgate"
  mkdir -p "$gate/atl/scripts" "$gate/atl/runtime/scripts" "$gate/bin" "$gate/out" \
    "$gate/out/prefix/lib/x86_64-linux-gnu/java/dex/android_translation_layer"
  printf '#!/bin/sh\nexit 0\n' > "$gate/bin/vscreen" && chmod +x "$gate/bin/vscreen"
  printf 'x\n' > "$gate/out/atl-dialog-probe.apk"
  printf '%s  atl-dialog-probe.apk\n' "$(sha256sum "$gate/out/atl-dialog-probe.apk" | cut -d' ' -f1)" > "$gate/out/probe-apks.sha256"
  cat > "$gate/atl/runtime/scripts/atl-sandbox.sh" <<'MOCK'
#!/usr/bin/env bash
mkdir -p "$ATL_P2_OUT/atl-dialog-probe/raw"
cp "$MOCK_ATL_LOG" "$ATL_P2_OUT/atl-dialog-probe/raw/atl.log"
cat "$MOCK_SANDBOX_OUT"
MOCK
  mklog "$tmp/gate_atl.log" "onCreate do_dialog=true" "content_view_set"
  printf 'stage=2-art-boot\nattribution=unclear\ncounters=java=0 native=0 gl=0 vulkan=0 webview=0 service=0 lifecycle=0 signal=0\natl_rc=1 inner_rc=1 window_hit=0\n' > "$tmp/gate_nostage.out"
  printf 'stage=4-framework\nattribution=unclear\ncounters=java=0 native=0 gl=0 vulkan=0 webview=0 service=0 lifecycle=0 signal=0\natl_rc=1 inner_rc=1 window_hit=0\n' > "$tmp/gate_unclear.out"
  printf 'stage=4-framework\nattribution=ran_nowindow\ncounters=java=0 native=0 gl=0 vulkan=0 webview=0 service=0 lifecycle=1 signal=0\natl_rc=124 inner_rc=124 window_hit=0\n' > "$tmp/gate_nowindow.out"
  printf 'stage=3-native\nattribution=native_symbol\ncounters=java=0 native=1 gl=0 vulkan=0 webview=0 service=0 lifecycle=0 signal=0\natl_rc=1 inner_rc=1 window_hit=0\n' > "$tmp/gate_native.out"
  printf 'stage=4-framework\nattribution=unclear\ncounters=java=0 native=0 gl=0 vulkan=0 webview=0 service=0 lifecycle=0 signal=1\natl_rc=1 inner_rc=1 window_hit=0\n' > "$tmp/gate_signal.out"
  rc=0
  ( OUT="$gate/out"; PREFIX="$gate/out/prefix"; REPO_ROOT="$gate"; PATH="$gate/bin:$PATH"; \
    export MOCK_ATL_LOG="$tmp/gate_atl.log" MOCK_SANDBOX_OUT="$tmp/gate_nostage.out"; \
    run_one dialog-fixed ) > "$tmp/run_one_nostage.log" 2>&1 || rc=$?
  chk "stage=2-art-boot⇒rc=2（夹具未进 App）" "2" "$rc"
  chk "stage=2-art-boot 不产出 verdict.txt" "absent" "$( [ -e "$gate/out/run-dialog-fixed/verdict.txt" ] && echo present || echo absent )"
  rc=0
  ( OUT="$gate/out"; PREFIX="$gate/out/prefix"; REPO_ROOT="$gate"; PATH="$gate/bin:$PATH"; \
    export MOCK_ATL_LOG="$tmp/gate_atl.log" MOCK_SANDBOX_OUT="$tmp/gate_unclear.out"; \
    run_one dialog-fixed ) > "$tmp/run_one_unclear.log" 2>&1 || rc=$?
  chk "attribution=unclear 且 signal=0⇒rc=2" "2" "$rc"
  rc=0
  ( OUT="$gate/out"; PREFIX="$gate/out/prefix"; REPO_ROOT="$gate"; PATH="$gate/bin:$PATH"; \
    export MOCK_ATL_LOG="$tmp/gate_atl.log" MOCK_SANDBOX_OUT="$tmp/gate_nowindow.out"; \
    run_one dialog-fixed ) > "$tmp/run_one_nowindow.log" 2>&1 || rc=$?
  chk "attribution=ran_nowindow⇒rc=2" "2" "$rc"
  # 真回归不得读成环境不可用：stage=3-native 崩溃 / signal>0 ⇒ 走 verdict 路径 FAIL（rc=1），不是 rc=2
  rc=0
  rm -f "$gate/out/run-dialog-fixed/verdict.txt"
  ( OUT="$gate/out"; PREFIX="$gate/out/prefix"; REPO_ROOT="$gate"; PATH="$gate/bin:$PATH"; \
    export MOCK_ATL_LOG="$tmp/gate_atl.log" MOCK_SANDBOX_OUT="$tmp/gate_native.out"; \
    run_one dialog-fixed ) > "$tmp/run_one_native.log" 2>&1 || rc=$?
  chk "stage=3-native⇒不是 rc=2，按 verdict 出 FAIL（rc=1）" "1" "$rc"
  chk "stage=3-native verdict=FAIL" "FAIL" "$(sed -n 's/^verdict=//p' "$gate/out/run-dialog-fixed/verdict.txt" 2>/dev/null)"
  rc=0
  rm -f "$gate/out/run-dialog-fixed/verdict.txt"
  ( OUT="$gate/out"; PREFIX="$gate/out/prefix"; REPO_ROOT="$gate"; PATH="$gate/bin:$PATH"; \
    export MOCK_ATL_LOG="$tmp/gate_atl.log" MOCK_SANDBOX_OUT="$tmp/gate_signal.out"; \
    run_one dialog-fixed ) > "$tmp/run_one_signal.log" 2>&1 || rc=$?
  chk "signal>0（崩溃）⇒不是 rc=2，按 verdict 出 FAIL（rc=1）" "1" "$rc"
  # 正对照：sandbox.out 到窗口阶段且归因清晰 ⇒ 正常产出 verdict（rc=0），门不误伤
  mkfixed_log "$tmp/gate_fixed.log"
  printf 'stage=5-window\nattribution=ran_ok\ncounters=java=0 native=0 gl=0 vulkan=0 webview=0 service=0 lifecycle=3 signal=0\natl_rc=124 inner_rc=124 window_hit=1\n' > "$tmp/gate_ok.out"
  rc=0
  ( OUT="$gate/out"; PREFIX="$gate/out/prefix"; REPO_ROOT="$gate"; PATH="$gate/bin:$PATH"; \
    export MOCK_ATL_LOG="$tmp/gate_fixed.log" MOCK_SANDBOX_OUT="$tmp/gate_ok.out"; \
    run_one dialog-fixed ) > "$tmp/run_one_gate_ok.log" 2>&1 || rc=$?
  chk "sandbox.out 到 stage=5-window⇒rc=0（门不误伤）" "0" "$rc"
  chk "正对照 verdict=PASS" "PASS" "$(sed -n 's/^verdict=//p' "$gate/out/run-dialog-fixed/verdict.txt" 2>/dev/null)"

  # --- 判据纯函数不依赖环境：同一日志两次调用同结果 ---
  chk "verdict_of 幂等" "$(verdict_of "$tmp/fixed.log" dialog-fixed)" "$(verdict_of "$tmp/fixed.log" dialog-fixed)"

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
    -o|--out) OUT="${2:?--out 需要值}"; OUT_EXPLICIT=1; shift 2 ;;
    --base-prefix) BASE_PREFIX="${2:?--base-prefix 需要值}"; shift 2 ;;
    --base-tree) BASE_TREE="${2:?--base-tree 需要值}"; shift 2 ;;
    --atl-prefix) ATL_DIALOG_PREFIX="${2:?--atl-prefix 需要值}"; shift 2 ;;
    -p|--profile) PROFILE="${2:?--profile 需要值}"; shift 2 ;;
    -t|--timeout) TIMEOUT="${2:?--timeout 需要值}"; shift 2 ;;
    --arms) ARMS="${2:?--arms 需要值}"; shift 2 ;;
    --build-prefix) DO_BUILD_PREFIX=1; shift ;;
    --build) DO_BUILD=1; shift ;;
    --run) DO_RUN=1; shift ;;
    --all) DO_BUILD_PREFIX=1; DO_BUILD=1; DO_RUN=1; shift ;;
    --self-test) DO_SELF_TEST=1; shift ;;
    *) echo "[usage] 未知选项: $1（--help 看用法）" >&2; exit 2 ;;
  esac
done

derive_paths
case "$BASE_PREFIX" in /*) ;; *) BASE_PREFIX="$PWD/$BASE_PREFIX" ;; esac
case "$BASE_TREE" in /*) ;; *) BASE_TREE="$PWD/$BASE_TREE" ;; esac

if [ "$DO_SELF_TEST" = 1 ]; then self_test; exit $?; fi
if [ "$DO_BUILD_PREFIX" = 0 ] && [ "$DO_BUILD" = 0 ] && [ "$DO_RUN" = 0 ]; then
  echo "[usage] 缺模式：--help / --build-prefix / --build / --run / --all / --self-test" >&2
  exit 2
fi
# P2-4 护栏：默认 OUT 是 12-21 历史冻结证据目录；未显式指定新目录时拒绝写历史证据。
if [ "$OUT_EXPLICIT" = 0 ] && [ "$OUT" = "$HIST_OUT" ]; then
  die_env "默认 OUT=$OUT 指向已冻结的历史证据目录；请用 --out <新目录>（或 ATL_DIALOG_OUT）显式指定，避免覆盖历史证据"
fi
[ "$DO_BUILD_PREFIX" = 1 ] && { do_build_prefix || exit $?; }
[ "$DO_BUILD" = 1 ] && { do_build || exit 2; }
if [ "$DO_RUN" = 1 ]; then do_run; exit $?; fi
