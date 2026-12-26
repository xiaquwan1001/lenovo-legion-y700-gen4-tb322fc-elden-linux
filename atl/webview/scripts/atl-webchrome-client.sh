#!/usr/bin/env bash
# atl-webchrome-client.sh — ATL WebView WebChromeClient 回调判据（第 121 轮 lane A）
#
# 缺口（r116 §6.1 明列的头号余项，WebView 面）：
#   ATL 的 WebChromeClient 是空类（4 行，无任何方法）、WebView.setWebChromeClient 是空函数、
#   android.webkit.ConsoleMessage 整个类不存在（App 编译期引用 Landroid/webkit/ConsoleMessage;）。
#   本轮补上三个回调（onConsoleMessage / onProgressChanged / onReceivedTitle）与 ConsoleMessage 类，
#   用「同 APK、同 profile、只差 ATL 前缀」的单变量 A/B + 阴性对照机判。
#
# 用法：
#   atl/webview/scripts/atl-webchrome-client.sh --build-prefix  # 从基线树 + 补丁重编（api-impl.jar / libtranslation_layer_main.so / 可执行件）
#                                                   # 装进新前缀，并造出对照前缀 <out>/base-prefix（见 arm_prefix 注释）
#   atl/webview/scripts/atl-webchrome-client.sh --build         # 编两枚探针 APK（probe / blank）
#   atl/webview/scripts/atl-webchrome-client.sh --run           # 跑三臂（chrome-baseline / chrome-fixed / chrome-blank）
#   atl/webview/scripts/atl-webchrome-client.sh --all           # build-prefix + build + run
#   atl/webview/scripts/atl-webchrome-client.sh --self-test     # 全离线自检（判据正/负对照 + 坏值必红 + 臂契约 + 单变量）
#   选项：-o/--out <目录>（默认 device/out/atl-webchrome-client-r121-20261217）
#         --base-prefix <未修前缀>（默认 device/out/atl-webview-bridge-r116-20261216/prefix，r116 已修前缀只读；
#                                      只用来生成对照前缀 <out>/base-prefix，基线臂跑的是对照前缀）
#         --base-tree <基线 ATL 源树>（默认 device/out/atl-webview-bridge-r116-20261216/src/android_translation_layer）
#         --prefix <已修前缀>（默认 <out>/prefix）
#         -p/--profile <profile>（默认 lob-remake）
#         -t/--timeout <秒>（默认 40）
#         --arms "<臂列表>"（默认 chrome-baseline chrome-fixed chrome-blank）
#   退出码：0 = 三臂契约全符合；1 = 任一臂契约不符（读数照落盘）；2 = 环境不可用
set -uo pipefail

SELF="$(basename "$0")"
REPO_ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
UTC_DATE="$(date -u +%Y%m%d)"
PATCH_DIR="$REPO_ROOT/atl/webview/patches/atl-webchrome-client-r121-20261217"
PATCH="$PATCH_DIR/0001-webchrome-client-callbacks.patch"
PROBE_DIR="$PATCH_DIR/probe"
ART_OUT="${ATL_ART_OUT:-$REPO_ROOT/device/out/atl-20261204/src/art_standalone/out/host/linux-x86}"
OUT="${ATL_CHROME_OUT:-$REPO_ROOT/device/out/atl-webchrome-client-r121-20261217}"
BASE_PREFIX="${ATL_CHROME_BASE_PREFIX:-$REPO_ROOT/device/out/atl-webview-bridge-r116-20261216/prefix}"
BASE_TREE="${ATL_CHROME_BASE_TREE:-$REPO_ROOT/device/out/atl-webview-bridge-r116-20261216/src/android_translation_layer}"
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
ARMS="chrome-baseline chrome-fixed chrome-blank"
DO_BUILD_PREFIX=0
DO_BUILD=0
DO_RUN=0
DO_SELF_TEST=0

# 探针里写死的期望值（判据按逐字比较，改一边必须改另一边）
EXPECT_TITLE="ATL-R121-TITLE"
EXPECT_CONSOLE="ATL-R121-CONSOLE"
EXPECT_ERROR="ATL-R121-ERROR"
EXPECT_LEVEL_LOG="LOG"
EXPECT_LEVEL_ERROR="ERROR"
# 进度回调至少要两次（0 之后还有中间值与终值 100）——只看「最后一条 = 100」会放过恒定 100 的假实现
PROGRESS_MIN_COUNT=2

log() { echo "[$SELF] $*" >&2; }
die_env() { echo "[env-unavailable] $*" >&2; exit 2; }
usage() { awk 'NR>1 { if (/^#/) { sub(/^# ?/, ""); print; next } exit }' "$0"; }

# 解析后填的派生路径（--out / --prefix 覆盖后重算）
PREFIX=""
TREE=""
PC_DIR=""
CONTROL_PREFIX=""

derive_paths() {
  PREFIX="${ATL_CHROME_PREFIX:-$OUT/prefix}"
  TREE="${ATL_CHROME_TREE:-$OUT/src/android_translation_layer}"
  PC_DIR="$OUT/pc"
  CONTROL_PREFIX="${ATL_CHROME_CONTROL_PREFIX:-$OUT/base-prefix}"
}

# 三臂共同夹具环境（三臂一致，不是 A/B 变量）：
#   WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS=1 — 外层 bwrap 内 WebKit 嵌套沙箱起不来（r106 定因）
#   ATL_UGLY_ENABLE_WEBVIEW=1 — WebView 走 WebKitGTK 真实现档（T105 决策⑤「默认 stub 不算过」）
WEBKIT_FIXTURE_ENV="WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS=1 ATL_UGLY_ENABLE_WEBVIEW=1"
arm_env() { # $1=arm；stdout=env 前置 token（三臂相同）
  case "$1" in
    chrome-baseline) printf '%s' "$WEBKIT_FIXTURE_ENV" ;;
    chrome-fixed)    printf '%s' "$WEBKIT_FIXTURE_ENV" ;;
    chrome-blank)    printf '%s' "$WEBKIT_FIXTURE_ENV" ;;
    *) return 1 ;;
  esac
}

# ---------- 判据（纯函数） ----------
# 取某条 "PROBE <前缀>…" 行去掉前缀后的余下部分（最后一条）；无该行 → 空串
# 注意剔 NUL：ART 的 `I/Activity(..): - onCreate - yay!` 之后紧跟的那一行 stdout 前面会被塞上
# 一个 \0 字节（r109 实测：`^@PROBE onCreate do_clip=true`），拿 ^PROBE 直接 grep/awk 会漏判。
probe_last() { # $1=日志 $2=字面前缀（不含 "PROBE "）
  python3 - "$1" "PROBE $2" <<'PY' 2>/dev/null
import sys
path, prefix = sys.argv[1], sys.argv[2]
val, found = "", False
try:
    with open(path, "rb") as f:
        for raw in f:
            line = raw.replace(b"\x00", b"").decode("utf-8", "replace").rstrip("\r\n")
            if line.startswith(prefix):
                val, found = line[len(prefix):], True
except OSError:
    pass
if found:
    sys.stdout.write(val)
PY
}

# 取所有匹配行的余下部分（每行一条，按出现顺序）
probe_all() { # $1=日志 $2=字面前缀（不含 "PROBE "）
  python3 - "$1" "PROBE $2" <<'PY' 2>/dev/null
import sys
path, prefix = sys.argv[1], sys.argv[2]
try:
    with open(path, "rb") as f:
        for raw in f:
            line = raw.replace(b"\x00", b"").decode("utf-8", "replace").rstrip("\r\n")
            if line.startswith(prefix):
                sys.stdout.write(line[len(prefix):] + "\n")
except OSError:
    pass
PY
}

# 输出一行：<PASS|FAIL>\t<reason>\t<detail>
verdict_of() { # $1=日志 $2=arm
  local logf="$1" arm="$2"
  local finished title con_all prog_all con_log con_err
  case "$arm" in
    chrome-fixed|chrome-baseline)
      finished="$(probe_last "$logf" 'page_finished url=')"
      title="$(probe_last "$logf" 'chrome_title value=')"
      con_all="$(probe_all "$logf" 'chrome_console msg=')"
      prog_all="$(probe_all "$logf" 'chrome_progress value=')"
      # 探针根本没跑到 page_finished ⇒ 不出「回调是桩」的假阴性
      if [ -z "$finished" ]; then
        printf 'FAIL\tpage-not-finished\tno PROBE page_finished line in %s\n' "$(basename "$logf")"
        return 0
      fi
      if [ "$arm" = chrome-baseline ]; then
        # 未修前缀的已知态：WebChromeClient 空类 + setWebChromeClient 空函数 ⇒ 三个回调一条都不来
        if [ -z "$title" ] && [ -z "$con_all" ] && [ -z "$prog_all" ]; then
          printf 'FAIL\tchrome-client-noop\tno title/console/progress callbacks on unpatched prefix\n'
        else
          printf 'PASS\tunexpected-chrome\tunpatched prefix delivered callbacks: title=%s console=%s progress=%s\n' \
            "${title:-<empty>}" "$(printf '%s' "$con_all" | tr '\n' '|')" "$(printf '%s' "$prog_all" | tr '\n' '|')"
        fi
        return 0
      fi
      # chrome-fixed：三个回调都必须到，值逐字对上
      if [ -z "$title" ]; then
        printf 'FAIL\ttitle-not-reported\tno PROBE chrome_title line (console=%s progress=%s)\n' \
          "$(printf '%s' "$con_all" | tr '\n' '|')" "$(printf '%s' "$prog_all" | tr '\n' '|')"
        return 0
      fi
      if [ "$title" != "$EXPECT_TITLE" ]; then
        printf 'FAIL\ttitle-mismatch\tchrome_title=%s want=%s\n' "$title" "$EXPECT_TITLE"
        return 0
      fi
      con_log="$(printf '%s\n' "$con_all" | awk -v m="$EXPECT_CONSOLE" 'index($0, m " level=") == 1 { print; exit }')"
      con_err="$(printf '%s\n' "$con_all" | awk -v m="$EXPECT_ERROR" 'index($0, m " level=") == 1 { print; exit }')"
      if [ -n "$con_log" ]; then
        case "$con_log" in
          "$EXPECT_CONSOLE level=$EXPECT_LEVEL_LOG "*) ;;
          *) printf 'FAIL\tconsole-level-mismatch\tline=%s want level=%s\n' "$con_log" "$EXPECT_LEVEL_LOG"; return 0 ;;
        esac
      else
        printf 'FAIL\tconsole-missing\tno PROBE chrome_console line for msg=%s (got=%s)\n' \
          "$EXPECT_CONSOLE" "$(printf '%s' "$con_all" | tr '\n' '|')"
        return 0
      fi
      if [ -n "$con_err" ]; then
        case "$con_err" in
          "$EXPECT_ERROR level=$EXPECT_LEVEL_ERROR "*) ;;
          *) printf 'FAIL\tconsole-level-mismatch\tline=%s want level=%s\n' "$con_err" "$EXPECT_LEVEL_ERROR"; return 0 ;;
        esac
      else
        printf 'FAIL\tconsole-missing\tno PROBE chrome_console line for msg=%s (got=%s)\n' \
          "$EXPECT_ERROR" "$(printf '%s' "$con_all" | tr '\n' '|')"
        return 0
      fi
      # 进度：必须单调不减、全在 0..100、末值 = 100、且至少 PROGRESS_MIN_COUNT 条回调
      local n=0 prev=-1 last="" v bad="" acc=""
      while IFS= read -r v; do
        [ -n "$v" ] || continue
        case "$v" in
          *[!0-9]*) bad="non-numeric:$v"; break ;;
        esac
        if [ "$v" -gt 100 ]; then bad="out-of-range:$v"; break; fi
        if [ "$v" -lt "$prev" ]; then bad="not-monotonic:$prev->$v"; break; fi
        prev="$v"; n=$((n + 1)); last="$v"; acc="$acc$v,"
      done <<< "$prog_all"
      if [ -z "$bad" ] && [ "$n" -eq 0 ]; then
        printf 'FAIL\tprogress-not-reported\tno PROBE chrome_progress line (title=%s console_ok=1)\n' "$title"
        return 0
      fi
      case "$bad" in
        out-of-range:*)   printf 'FAIL\tprogress-out-of-range\t%s (values=%s)\n' "$bad" "$acc"; return 0 ;;
        not-monotonic:*)  printf 'FAIL\tprogress-not-monotonic\t%s (values=%s)\n' "$bad" "$acc"; return 0 ;;
        non-numeric:*)    printf 'FAIL\tprogress-not-reported\t%s (values=%s)\n' "$bad" "$acc"; return 0 ;;
      esac
      if [ "$last" != "100" ]; then
        printf 'FAIL\tprogress-final-not-100\tlast=%s values=%s\n' "$last" "$acc"
        return 0
      fi
      if [ "$n" -lt "$PROGRESS_MIN_COUNT" ]; then
        printf 'FAIL\tprogress-too-few\tcount=%s want>=%s values=%s\n' "$n" "$PROGRESS_MIN_COUNT" "$acc"
        return 0
      fi
      printf 'PASS\twebchrome-client-ok\ttitle=%s console=%s,level=%s progress_n=%s last=%s values=%s\n' \
        "$title" "$EXPECT_CONSOLE/$EXPECT_LEVEL_LOG" "$EXPECT_ERROR/$EXPECT_LEVEL_ERROR" "$n" "$last" "$acc"
      ;;
    chrome-blank)
      # 阴性对照：不设 client、不加载页面的探针必须一条 chrome 标记都没有；有 ⇒ 判据可被非回调路径满足（无牙）
      local any_t any_c any_p skip
      any_t="$(probe_last "$logf" 'chrome_title value=')"
      any_c="$(probe_all "$logf" 'chrome_console msg=')"
      any_p="$(probe_all "$logf" 'chrome_progress value=')"
      skip="$(probe_last "$logf" 'chrome_skipped')"
      if [ -n "$any_t" ] || [ -n "$any_c" ] || [ -n "$any_p" ]; then
        printf 'PASS\tcriterion-vacuous\tblank arm produced chrome markers (title=%s console=%s progress=%s)\n' \
          "${any_t:-<empty>}" "$(printf '%s' "$any_c" | tr '\n' '|')" "$(printf '%s' "$any_p" | tr '\n' '|')"
      elif [ -n "$skip" ]; then
        printf 'FAIL\tnegative-control-blank\tchrome_skipped, no chrome markers\n'
      else
        printf 'FAIL\tno-probe-output\tno PROBE chrome lines\n'
      fi
      ;;
    *) printf 'FAIL\tunknown-arm\t%s\n' "$arm" ;;
  esac
}

# 三臂契约：符合 = ok，错配 = mismatch（任一 mismatch 整轮 rc=1）
arm_contract() { # $1=arm $2=verdict $3=reason
  case "$1" in
    chrome-fixed)    { [ "$2" = PASS ] && [ "$3" = webchrome-client-ok ]; } && echo ok || echo mismatch ;;
    chrome-baseline) { [ "$2" = FAIL ] && [ "$3" = chrome-client-noop ]; } && echo ok || echo mismatch ;;
    chrome-blank)    { [ "$2" = FAIL ] && [ "$3" = negative-control-blank ]; } && echo ok || echo mismatch ;;
    *) echo mismatch ;;
  esac
}

# ---------- 臂 → APK / 前缀 ----------
arm_apk() { # $1=arm；stdout=apk 路径
  case "$1" in
    chrome-baseline) printf '%s' "$OUT/atl-chrome-probe.apk" ;;
    chrome-fixed)    printf '%s' "$OUT/atl-chrome-probe.apk" ;;
    chrome-blank)    printf '%s' "$OUT/atl-chrome-blank.apk" ;;
    *) return 1 ;;
  esac
}
# 单变量：baseline 与 fixed 同一枚 APK，只差 ATL 前缀的两个产物（未修 r116 的 jar/.so vs 已修 r121 的）；
# blank 换阴性对照 APK、同已修前缀。
# 为什么 baseline 用 CONTROL_PREFIX（= r116 前缀 + 已修构建出的 android-translation-layer 可执行件）：
#   ATL 的 `handle_cache`（@Export 派生的 upcall 缓存）定义在可执行件与 libtranslation_layer_main.so 两处，
#   由动态链接器统一按**可执行件**的符号存储；r116 前缀里的可执行件是 2026-12-07 构建（`nm -S` 大小 0x770=1904 B），
#   而本补丁给 WebView 加了 3 个 @Export 方法 ⇒ 新 .so 要 0x798=1944 B。不换可执行件时
#   `handle_cache.WebView.internalReceivedTitle`（偏移 1920）正好压到可执行件 BSS 里的 `stderr` 上
#   ⇒ 拿到 FILE* 当 jmethodID（实测崩溃 `invalid jmethodID`，见报告 §4）。
#   把已修构建的可执行件同时装进两个前缀 ⇒ 两臂的唯一差异仍只是 api-impl.jar 与 libtranslation_layer_main.so。
arm_prefix() { # $1=arm；stdout=ATL 前缀路径
  case "$1" in
    chrome-baseline) printf '%s' "$CONTROL_PREFIX" ;;
    chrome-fixed)    printf '%s' "$PREFIX" ;;
    chrome-blank)    printf '%s' "$PREFIX" ;;
    *) return 1 ;;
  esac
}

# ---------- 构建：已修前缀 ----------
# 基线前缀里的 .pc 记着早已不存在的 /home/xuqianhui/.local/atl-20261204 绝对路径（r96 移树时留下的），
# 直接拿它做 meson setup 会报 "Include dir …/include does not exist"。把 .pc 复制到 $PC_DIR 并改写
# prefix=，用 PKG_CONFIG_PATH 置顶生效 —— 前缀本体一个字节不动，「前缀只差两个产物」的单变量证据才成立。
rewrite_pc() { # $1=prefix $2=pc目录
  mkdir -p "$2" || die_env "建不了 $2"
  python3 - "$1" "$2" <<'PY' || return 1
import glob, os, sys
prefix, dst = sys.argv[1], sys.argv[2]
needle = "/home/xuqianhui/.local/atl-20261204"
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

do_build_prefix() {
  [ -d "$BASE_PREFIX/lib/x86_64-linux-gnu/java/dex/android_translation_layer" ] \
    || die_env "基线前缀不像 ATL 前缀: $BASE_PREFIX"
  [ -d "$BASE_TREE/src/api-impl" ] || die_env "找不到基线 ATL 源树: $BASE_TREE"
  [ -f "$PATCH" ] || die_env "找不到补丁: $PATCH"
  command -v meson >/dev/null || die_env "缺 meson"
  command -v ninja >/dev/null || die_env "缺 ninja"
  command -v git >/dev/null || die_env "缺 git"
  [ -x "$ART_OUT/bin/dx" ] || die_env "缺 art 的 dx: $ART_OUT/bin/dx"
  mkdir -p "$OUT" || die_env "建不了 $OUT"

  # 1) 源树：从基线树复制一份（基线只读），去掉照抄过来的 kernel/cache/build/（里面记着旧绝对路径）
  if [ ! -d "$TREE/src/api-impl" ]; then
    log "复制基线源树 → $TREE"
    mkdir -p "$(dirname "$TREE")" || die_env "建不了 $(dirname "$TREE")"
    cp -a "$BASE_TREE" "$TREE" || die_env "复制源树失败"
    rm -rf "$TREE/build"
  fi
  # 基线树带着 r116 的未提交改动 ⇒ 补丁基线是不可变的工作树快照：先确认 r116 已落树（JavascriptInterface.java 在）
  [ -f "$TREE/src/api-impl/android/webkit/JavascriptInterface.java" ] \
    || die_env "基线树不像 r116 已修树（缺 JavascriptInterface.java）: $TREE"
  # 2) 补丁（幂等：git apply --check --reverse 成功 = 已应用）
  if git -C "$TREE" apply --check --reverse "$PATCH" >/dev/null 2>&1; then
    log "补丁已在树里（跳过）"
  else
    git -C "$TREE" apply "$PATCH" || die_env "补丁打不上: $PATCH"
    log "已打补丁: $(basename "$PATCH")"
  fi
  # 3) 前缀副本：从基线前缀复制（基线只读）
  if [ ! -d "$PREFIX/lib/x86_64-linux-gnu/java/dex/android_translation_layer" ]; then
    log "复制基线前缀 → $PREFIX"
    rm -rf "$PREFIX"
    cp -a "$BASE_PREFIX" "$PREFIX" || die_env "复制前缀失败"
  fi
  # 4) pkgconfig 归一（不改前缀本体）
  rewrite_pc "$PREFIX" "$PC_DIR" || die_env "改写 .pc 失败"

  # 5) meson setup（首次）+ ninja
  local jvm="$PREFIX/pkgroot/usr/lib/jvm/java-25-openjdk-amd64"
  local tool="$PREFIX/share/atl-java-tools"
  local blog="$OUT/build-prefix.log"
  (
    cd "$TREE" || exit 2
    # 注意 PATH 顺序：art 的 dx 必须在前缀的 bin/dx 前面 —— 前缀自带的 bin/dx 找的是
    # $PREFIX/framework/dx.jar（不存在），r71 实测过；meson 会把找到的那个 dx 的绝对路径写进
    # build.ninja，所以配置时就得分对。
    export PATH="$jvm/bin:$ART_OUT/bin:$PREFIX/bin:$PREFIX/pkgroot/usr/bin:$PATH"
    export PKG_CONFIG_PATH="$PC_DIR:/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/share/pkgconfig"
    export LDFLAGS="-L$PREFIX/lib/x86_64-linux-gnu -L$PREFIX/pkgroot/usr/lib/x86_64-linux-gnu"
    if [ ! -f kernel/cache/build/build.ninja ]; then
      # 没配完的 kernel/cache/build/（例如先前的 meson setup 中途失败）直接清掉重配
      [ -d build ] && rm -rf build
      meson setup build --prefix="$PREFIX" \
        -Dc_args="-I$PREFIX/pkgroot/usr/include" \
        -Dcpp_args="-I$PREFIX/pkgroot/usr/include" \
        -Dasm_jar_path="$tool/asm-9.8.jar" \
        -Dasm_tree_jar_path="$tool/asm-tree-9.8.jar" \
        -Dgetopt_jar_path="$tool/java-getopt-1.0.13.jar"
    fi
    ninja -C build
  ) >> "$blog" 2>&1
  local brc=$?
  tail -3 "$blog" | sed 's/^/  /' >&2
  [ "$brc" = 0 ] || { log "build-prefix 失败 rc=$brc（见 $blog）"; return 1; }

  # 6) 只装两个产物到新前缀（jar + JNI 库）；前缀别处一个字节不动
  local jd="$PREFIX/lib/x86_64-linux-gnu/java/dex/android_translation_layer"
  cp -f "$TREE/build/api-impl.jar" "$jd/api-impl.jar" || die_env "装 api-impl.jar 失败"
  cp -f "$TREE/build/libtranslation_layer_main.so" "$jd/natives/libtranslation_layer_main.so" \
    || die_env "装 libtranslation_layer_main.so 失败"
  # 可执行件也必须同批换：handle_cache 的存储按可执行件的 BSS 大小走（见 arm_prefix 上方注释）
  [ -x "$TREE/build/android-translation-layer" ] || die_env "缺构建出的可执行件: $TREE/build/android-translation-layer"
  cp -f "$TREE/build/android-translation-layer" "$PREFIX/bin/android-translation-layer" \
    || die_env "装 android-translation-layer 失败"
  {
    printf '# 已修前缀产物（%s 构建，sha256）\n' "$UTC_DATE"
    sha256sum "$jd/api-impl.jar" "$jd/natives/libtranslation_layer_main.so" "$PREFIX/bin/android-translation-layer"
  } > "$OUT/prefix-artifacts.sha256"

  # 7) 对照前缀 = 只读基线前缀（r116）+ 同一个已修可执行件（见 arm_prefix 上方注释）；
  #    两前缀的唯一差异因此只是 jar 与 .so 两个产物。
  if [ ! -d "$CONTROL_PREFIX/lib/x86_64-linux-gnu/java/dex/android_translation_layer" ]; then
    log "复制基线前缀 → 对照前缀 $CONTROL_PREFIX"
    rm -rf "$CONTROL_PREFIX"
    cp -a "$BASE_PREFIX" "$CONTROL_PREFIX" || die_env "复制对照前缀失败"
  fi
  cp -f "$TREE/build/android-translation-layer" "$CONTROL_PREFIX/bin/android-translation-layer" \
    || die_env "装对照前缀可执行件失败"

  # 8) 单变量证据：已修前缀 vs 对照前缀的逐文件差异（预期只有两个产物）
  LC_ALL=C diff -rq --no-dereference "$CONTROL_PREFIX" "$PREFIX" > "$OUT/prefix-vs-base.diff" 2>&1 || true
  LC_ALL=C diff -rq --no-dereference "$BASE_PREFIX" "$PREFIX" > "$OUT/prefix-vs-r116-prefix.diff" 2>&1 || true
  log "已修前缀 = $PREFIX"
  log "与对照前缀差异（应为 2 个产物）：$(grep -c ' differ$' "$OUT/prefix-vs-base.diff" 2>/dev/null || true) 个"
  if [ -s "$OUT/prefix-vs-base.diff" ]; then
    sed 's/^/  /' "$OUT/prefix-vs-base.diff" >&2
  fi
  log "与 r116 公布前缀差异（应为 3 个产物，含可执行件）：$(grep -c ' differ$' "$OUT/prefix-vs-r116-prefix.diff" 2>/dev/null || true) 个"
  return 0
}

# ---------- 构建：探针 APK ----------
gen_probe_data() { # $1=probe|blank $2=目录
  local variant="$1" dir="$2" flag=true
  [ "$variant" = blank ] && flag=false
  mkdir -p "$dir" || die_env "建不了 $dir"
  cat > "$dir/ProbeData.java" <<EOF
package com.example.atlchromeprobe;

final class ProbeData {
	static final boolean DO_CHROME = $flag;
}
EOF
}

build_variant() { # $1=probe|blank；stdout=apk 路径
  local variant="$1"
  local work="$OUT/build/$variant"
  mkdir -p "$work/classes" || die_env "建不了 $work/classes"
  command -v javac >/dev/null || die_env "缺 javac"
  [ -x "$BUILD_TOOLS/d8" ] || die_env "缺 $BUILD_TOOLS/d8（Android SDK build-tools）"
  [ -x "$BUILD_TOOLS/aapt2" ] || die_env "缺 $BUILD_TOOLS/aapt2"
  [ -f "$PLATFORM_JAR" ] || die_env "缺 $PLATFORM_JAR（android.jar 存根）"

  gen_probe_data "$variant" "$work/src/gen/com/example/atlchromeprobe"
  javac -nowarn -source 8 -target 8 -bootclasspath "$PLATFORM_JAR" \
    -d "$work/classes" \
    "$PROBE_DIR/java/com/example/atlchromeprobe/ChromeProbeActivity.java" \
    "$work/src/gen/com/example/atlchromeprobe/ProbeData.java" \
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
    probe) apk="$OUT/atl-chrome-probe.apk" ;;
    blank) apk="$OUT/atl-chrome-blank.apk" ;;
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
  for v in probe blank; do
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
    || { log "前缀不像 ATL 前缀: $prefix（chrome-fixed/chrome-blank 先 --build-prefix）"; return 2; }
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

  local logf; logf="$(find "$rundir" -name atl.log -path '*/raw/*' 2>/dev/null | head -1)"
  # 没有 raw/atl.log = 夹具本身没跑起来 ⇒ 环境不可用，绝不拿空日志出「chrome-client-noop」假阴性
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
    if [ "$2" = "$3" ]; then n_pass=$((n_pass + 1)); printf '  PASS  %-40s %s\n' "$1" "$3"
    else n_fail=$((n_fail + 1)); fails="$fails $1"; printf '  FAIL  %-40s 期望=%s 实际=%s\n' "$1" "$2" "$3"; fi
  }
  local common_fixed=(
    "onCreate do_chrome=true"
    "content_view_set"
    "chrome_client_set"
    "page_finished url=about:blank"
    "chrome_title value=$EXPECT_TITLE"
    "chrome_console msg=$EXPECT_CONSOLE level=$EXPECT_LEVEL_LOG line=4 source=about:blank"
    "chrome_console msg=$EXPECT_ERROR level=$EXPECT_LEVEL_ERROR line=5 source=about:blank"
    "chrome_progress value=0"
    "chrome_progress value=50"
    "chrome_progress value=100"
  )
  mklog "$tmp/fixed.log" "${common_fixed[@]}"
  mklog "$tmp/base.log" \
    "onCreate do_chrome=true" \
    "content_view_set" \
    "chrome_client_set" \
    "page_finished url=about:blank"
  mklog "$tmp/blank.log" "onCreate do_chrome=false" "content_view_set" "chrome_skipped (negative control)"
  : > "$tmp/empty.log"

  # --- 判据正例 ---
  chk "fixed 正例⇒PASS webchrome-client-ok" "PASS	webchrome-client-ok" "$(verdict_of "$tmp/fixed.log" chrome-fixed | cut -f1-2)"
  # ART 会把紧跟 `I/Activity(..): - onCreate - yay!` 的那一行 stdout 前置一个 NUL 字节（r109 实测）——
  # 判据必须仍能逐条解析，否则会把「已修」误判成 page-not-finished / title-not-reported。
  {
    printf '\0PROBE onCreate do_chrome=true\nPROBE content_view_set\n'
    printf '\0PROBE chrome_client_set\n\0PROBE page_finished url=about:blank\n'
    printf '\0PROBE chrome_title value=%s\n' "$EXPECT_TITLE"
    printf '\0PROBE chrome_console msg=%s level=%s line=4 source=about:blank\n' "$EXPECT_CONSOLE" "$EXPECT_LEVEL_LOG"
    printf 'PROBE chrome_console msg=%s level=%s line=5 source=about:blank\n' "$EXPECT_ERROR" "$EXPECT_LEVEL_ERROR"
    printf '\0PROBE chrome_progress value=0\nPROBE chrome_progress value=50\n\0PROBE chrome_progress value=100\n'
  } > "$tmp/nul.log"
  chk "NUL 前缀行仍可解析⇒PASS" "PASS	webchrome-client-ok" "$(verdict_of "$tmp/nul.log" chrome-fixed | cut -f1-2)"
  chk "baseline 桩态⇒FAIL chrome-client-noop" "FAIL	chrome-client-noop" "$(verdict_of "$tmp/base.log" chrome-baseline | cut -f1-2)"
  chk "blank 阴性⇒FAIL neg-ctl" "FAIL	negative-control-blank" "$(verdict_of "$tmp/blank.log" chrome-blank | cut -f1-2)"

  # --- fixed 臂坏值必红（每一条都是「只剩一半修好」的形态）---
  mklog "$tmp/fixed-notitle.log" "page_finished url=about:blank" \
    "chrome_console msg=$EXPECT_CONSOLE level=$EXPECT_LEVEL_LOG line=4 source=about:blank" \
    "chrome_console msg=$EXPECT_ERROR level=$EXPECT_LEVEL_ERROR line=5 source=about:blank" \
    "chrome_progress value=0" "chrome_progress value=100"
  chk "fixed 缺 title⇒title-not-reported" "FAIL	title-not-reported" "$(verdict_of "$tmp/fixed-notitle.log" chrome-fixed | cut -f1-2)"
  mklog "$tmp/fixed-badtitle.log" "page_finished url=about:blank" "chrome_title value=ATL-R121-WRONG" \
    "chrome_console msg=$EXPECT_CONSOLE level=$EXPECT_LEVEL_LOG line=4 source=about:blank" \
    "chrome_console msg=$EXPECT_ERROR level=$EXPECT_LEVEL_ERROR line=5 source=about:blank" \
    "chrome_progress value=0" "chrome_progress value=100"
  chk "fixed title 错值⇒title-mismatch" "FAIL	title-mismatch" "$(verdict_of "$tmp/fixed-badtitle.log" chrome-fixed | cut -f1-2)"
  mklog "$tmp/fixed-noconsole.log" "page_finished url=about:blank" "chrome_title value=$EXPECT_TITLE" \
    "chrome_progress value=0" "chrome_progress value=100"
  chk "fixed 缺 console⇒console-missing" "FAIL	console-missing" "$(verdict_of "$tmp/fixed-noconsole.log" chrome-fixed | cut -f1-2)"
  mklog "$tmp/fixed-badlvl.log" "page_finished url=about:blank" "chrome_title value=$EXPECT_TITLE" \
    "chrome_console msg=$EXPECT_CONSOLE level=ERROR line=4 source=about:blank" \
    "chrome_console msg=$EXPECT_ERROR level=$EXPECT_LEVEL_ERROR line=5 source=about:blank" \
    "chrome_progress value=0" "chrome_progress value=100"
  chk "fixed console level 错⇒console-level-mismatch" "FAIL	console-level-mismatch" "$(verdict_of "$tmp/fixed-badlvl.log" chrome-fixed | cut -f1-2)"
  mklog "$tmp/fixed-noerr.log" "page_finished url=about:blank" "chrome_title value=$EXPECT_TITLE" \
    "chrome_console msg=$EXPECT_CONSOLE level=$EXPECT_LEVEL_LOG line=4 source=about:blank" \
    "chrome_progress value=0" "chrome_progress value=100"
  chk "fixed 缺 console.error⇒console-missing" "FAIL	console-missing" "$(verdict_of "$tmp/fixed-noerr.log" chrome-fixed | cut -f1-2)"
  mklog "$tmp/fixed-noprog.log" "page_finished url=about:blank" "chrome_title value=$EXPECT_TITLE" \
    "chrome_console msg=$EXPECT_CONSOLE level=$EXPECT_LEVEL_LOG line=4 source=about:blank" \
    "chrome_console msg=$EXPECT_ERROR level=$EXPECT_LEVEL_ERROR line=5 source=about:blank"
  chk "fixed 缺 progress⇒progress-not-reported" "FAIL	progress-not-reported" "$(verdict_of "$tmp/fixed-noprog.log" chrome-fixed | cut -f1-2)"
  mklog "$tmp/fixed-prog-range.log" "page_finished url=about:blank" "chrome_title value=$EXPECT_TITLE" \
    "chrome_console msg=$EXPECT_CONSOLE level=$EXPECT_LEVEL_LOG line=4 source=about:blank" \
    "chrome_console msg=$EXPECT_ERROR level=$EXPECT_LEVEL_ERROR line=5 source=about:blank" \
    "chrome_progress value=0" "chrome_progress value=120"
  chk "fixed progress 越界⇒progress-out-of-range" "FAIL	progress-out-of-range" "$(verdict_of "$tmp/fixed-prog-range.log" chrome-fixed | cut -f1-2)"
  mklog "$tmp/fixed-prog-back.log" "page_finished url=about:blank" "chrome_title value=$EXPECT_TITLE" \
    "chrome_console msg=$EXPECT_CONSOLE level=$EXPECT_LEVEL_LOG line=4 source=about:blank" \
    "chrome_console msg=$EXPECT_ERROR level=$EXPECT_LEVEL_ERROR line=5 source=about:blank" \
    "chrome_progress value=0" "chrome_progress value=70" "chrome_progress value=40" "chrome_progress value=100"
  chk "fixed progress 回退⇒progress-not-monotonic" "FAIL	progress-not-monotonic" "$(verdict_of "$tmp/fixed-prog-back.log" chrome-fixed | cut -f1-2)"
  mklog "$tmp/fixed-prog-final.log" "page_finished url=about:blank" "chrome_title value=$EXPECT_TITLE" \
    "chrome_console msg=$EXPECT_CONSOLE level=$EXPECT_LEVEL_LOG line=4 source=about:blank" \
    "chrome_console msg=$EXPECT_ERROR level=$EXPECT_LEVEL_ERROR line=5 source=about:blank" \
    "chrome_progress value=0" "chrome_progress value=80"
  chk "fixed progress 末值≠100⇒progress-final-not-100" "FAIL	progress-final-not-100" "$(verdict_of "$tmp/fixed-prog-final.log" chrome-fixed | cut -f1-2)"
  mklog "$tmp/fixed-prog-one.log" "page_finished url=about:blank" "chrome_title value=$EXPECT_TITLE" \
    "chrome_console msg=$EXPECT_CONSOLE level=$EXPECT_LEVEL_LOG line=4 source=about:blank" \
    "chrome_console msg=$EXPECT_ERROR level=$EXPECT_LEVEL_ERROR line=5 source=about:blank" \
    "chrome_progress value=100"
  chk "fixed 只有一条 progress=100⇒progress-too-few" "FAIL	progress-too-few" "$(verdict_of "$tmp/fixed-prog-one.log" chrome-fixed | cut -f1-2)"
  chk "fixed 空日志⇒page-not-finished" "FAIL	page-not-finished" "$(verdict_of "$tmp/empty.log" chrome-fixed | cut -f1-2)"
  mklog "$tmp/nopage.log" "chrome_title value=$EXPECT_TITLE" "chrome_progress value=0" "chrome_progress value=100"
  chk "fixed 无 page_finished⇒page-not-finished" "FAIL	page-not-finished" "$(verdict_of "$tmp/nopage.log" chrome-fixed | cut -f1-2)"

  # --- baseline 臂：未修前缀若竟有回调 ⇒ 单变量前提破了（判红给证据，不是当成 PASS）---
  mklog "$tmp/base-title.log" "page_finished url=about:blank" "chrome_title value=$EXPECT_TITLE"
  chk "baseline 竟有 title⇒unexpected-chrome" "PASS	unexpected-chrome" "$(verdict_of "$tmp/base-title.log" chrome-baseline | cut -f1-2)"
  mklog "$tmp/base-console.log" "page_finished url=about:blank" \
    "chrome_console msg=$EXPECT_CONSOLE level=$EXPECT_LEVEL_LOG line=4 source=about:blank"
  chk "baseline 竟有 console⇒unexpected-chrome" "PASS	unexpected-chrome" "$(verdict_of "$tmp/base-console.log" chrome-baseline | cut -f1-2)"
  mklog "$tmp/base-prog.log" "page_finished url=about:blank" "chrome_progress value=100"
  chk "baseline 竟有 progress⇒unexpected-chrome" "PASS	unexpected-chrome" "$(verdict_of "$tmp/base-prog.log" chrome-baseline | cut -f1-2)"
  mklog "$tmp/base-nopage.log" "chrome_client_set"
  chk "baseline 无 page_finished⇒page-not-finished" "FAIL	page-not-finished" "$(verdict_of "$tmp/base-nopage.log" chrome-baseline | cut -f1-2)"

  # --- blank 臂：若出现回调标记 ⇒ 判据可被非回调路径满足（无牙）---
  mklog "$tmp/blank-title.log" "onCreate do_chrome=false" "chrome_skipped (negative control)" \
    "chrome_title value=$EXPECT_TITLE"
  chk "blank 竟有 title 标记⇒criterion-vacuous" "PASS	criterion-vacuous" "$(verdict_of "$tmp/blank-title.log" chrome-blank | cut -f1-2)"
  mklog "$tmp/blank-prog.log" "onCreate do_chrome=false" "chrome_skipped (negative control)" \
    "chrome_progress value=100"
  chk "blank 竟有 progress 标记⇒criterion-vacuous" "PASS	criterion-vacuous" "$(verdict_of "$tmp/blank-prog.log" chrome-blank | cut -f1-2)"
  mklog "$tmp/blank-console.log" "onCreate do_chrome=false" "chrome_skipped (negative control)" \
    "chrome_console msg=$EXPECT_CONSOLE level=$EXPECT_LEVEL_LOG line=4 source=about:blank"
  chk "blank 竟有 console 标记⇒criterion-vacuous" "PASS	criterion-vacuous" "$(verdict_of "$tmp/blank-console.log" chrome-blank | cut -f1-2)"
  chk "blank 空日志⇒no-probe-output" "FAIL	no-probe-output" "$(verdict_of "$tmp/empty.log" chrome-blank | cut -f1-2)"

  # --- 臂契约：符合 = ok，错配 = mismatch ---
  chk "契约 fixed PASS/webchrome-client-ok" "ok" "$(arm_contract chrome-fixed PASS webchrome-client-ok)"
  chk "契约 fixed FAIL 错配" "mismatch" "$(arm_contract chrome-fixed FAIL title-mismatch)"
  chk "契约 baseline FAIL/chrome-client-noop" "ok" "$(arm_contract chrome-baseline FAIL chrome-client-noop)"
  chk "契约 baseline PASS 错配" "mismatch" "$(arm_contract chrome-baseline PASS unexpected-chrome)"
  chk "契约 blank FAIL/neg-ctl" "ok" "$(arm_contract chrome-blank FAIL negative-control-blank)"
  chk "契约 blank PASS 错配" "mismatch" "$(arm_contract chrome-blank PASS criterion-vacuous)"
  chk "契约 未知臂" "mismatch" "$(arm_contract bogus PASS webchrome-client-ok)"
  chk "契约 fixed PASS/console-missing" "mismatch" "$(arm_contract chrome-fixed PASS console-missing)"

  # --- 单变量结构：baseline 与 fixed 同一枚 APK、前缀不同；blank 同已修前缀、APK 不同；三臂 env 相同 ---
  chk "baseline/fixed 同一枚 APK" "$(basename "$(arm_apk chrome-baseline)")" "$(basename "$(arm_apk chrome-fixed)")"
  a="$(basename "$(arm_apk chrome-baseline)")"; b="$(basename "$(arm_apk chrome-blank)")"
  [ "$a" != "$b" ] && d=ok || d=bad
  chk "blank 与 probe 是不同 APK" "ok" "$d"
  a="$(arm_prefix chrome-baseline)"; b="$(arm_prefix chrome-fixed)"
  [ "$a" != "$b" ] && d=ok || d=bad
  chk "baseline/fixed 前缀不同" "ok" "$d"
  case "$a" in */base-prefix) d=ok ;; *) d=bad ;; esac
  chk "baseline 用对照前缀（base-prefix）" "ok" "$d"
  chk "fixed/blank 同一已修前缀" "$(arm_prefix chrome-fixed)" "$(arm_prefix chrome-blank)"
  chk "三臂夹具 env 完全相同" "ok" "$( [ "$(arm_env chrome-baseline)" = "$(arm_env chrome-fixed)" ] && [ "$(arm_env chrome-fixed)" = "$(arm_env chrome-blank)" ] && echo ok || echo bad )"
  case "$(arm_env chrome-fixed)" in
    *WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS=1*ATL_UGLY_ENABLE_WEBVIEW=1*) d=ok ;;
    *) d=bad ;;
  esac
  chk "夹具 env 含 WebKit 沙箱关+WebView 开档" "ok" "$d"

  # --- 环境阴性：APK sha 不符 / 缺 APK / 缺前缀 / 未知臂 ⇒ rc=2（不得当成判 FAIL）---
  local rc=0 sub="$tmp/runsb"
  mkdir -p "$sub"
  printf 'not-an-apk\n' > "$sub/atl-chrome-probe.apk"
  printf 'deadbeef  atl-chrome-probe.apk\n' > "$sub/probe-apks.sha256"
  ( OUT="$sub"; run_one chrome-fixed ) > "$tmp/run_one_sha.log" 2>&1 || rc=$?
  chk "APK sha 不符⇒rc=2" "2" "$rc"
  rm -f "$sub/atl-chrome-probe.apk" "$sub/probe-apks.sha256"
  rc=0
  ( OUT="$sub"; run_one chrome-fixed ) > "$tmp/run_one_missing.log" 2>&1 || rc=$?
  chk "APK 缺失⇒rc=2" "2" "$rc"
  rc=0
  ( OUT="$sub"; run_one bogus-arm ) > "$tmp/run_one_badarm.log" 2>&1 || rc=$?
  chk "未知臂⇒rc=2" "2" "$rc"
  # 前缀缺件：APK 先过 sha，再查前缀（用一个临时 APK 与清单配套）
  printf 'x\n' > "$sub/atl-chrome-probe.apk"
  printf '%s  atl-chrome-probe.apk\n' "$(sha256sum "$sub/atl-chrome-probe.apk" | cut -d' ' -f1)" > "$sub/probe-apks.sha256"
  rc=0
  ( OUT="$sub"; PREFIX="$tmp/no-such-prefix"; BASE_PREFIX="$tmp/no-such-prefix"; run_one chrome-fixed ) \
    > "$tmp/run_one_noprefix.log" 2>&1 || rc=$?
  chk "前缀缺件⇒rc=2" "2" "$rc"

  # --- 判据纯函数不依赖环境：同一日志两次调用同结果 ---
  chk "verdict_of 幂等" "$(verdict_of "$tmp/fixed.log" chrome-fixed)" "$(verdict_of "$tmp/fixed.log" chrome-fixed)"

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
    --base-tree) BASE_TREE="${2:?--base-tree 需要值}"; shift 2 ;;
    --atl-prefix) ATL_CHROME_PREFIX="${2:?--atl-prefix 需要值}"; shift 2 ;;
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
[ "$DO_BUILD_PREFIX" = 1 ] && { do_build_prefix || exit $?; }
[ "$DO_BUILD" = 1 ] && { do_build || exit 2; }
if [ "$DO_RUN" = 1 ]; then do_run; exit $?; fi
exit 0
