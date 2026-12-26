#!/usr/bin/env bash
# atl-webview-bridge.sh — ATL WebView JavaScript 桥（addJavascriptInterface）判据（第 116 轮 lane A）
#
# 缺口（T105 能力矩阵行 9「WebView」在 r110 补齐 JS 求值通路后，r110 §6.1 明确留下的余项）：
#   ATL 的 WebView.addJavascriptInterface(object, name) 只有一条 OctoDroid 专用 HACK（直接调
#   onRenderingDone），没有任何 JS→Java 桥；removeJavascriptInterface 空函数；android.webkit.JavascriptInterface
#   注解类整个不存在（App 编译期引用 Landroid/webkit/JavascriptInterface;）。
#   本轮补上 JS→Java 桥（@JavascriptInterface 注解类 + WebKitGTK script message handler + @Export 回调 +
#   反射派发），用「同 APK、同 profile、只差 ATL 前缀」的单变量 A/B + 阴性对照机判。
#
# 用法：
#   atl/webview/scripts/atl-webview-bridge.sh --build-prefix  # 从基线树 + 补丁重编 api-impl.jar / libtranslation_layer_main.so 成新前缀
#   atl/webview/scripts/atl-webview-bridge.sh --build         # 编两枚探针 APK（probe / blank）
#   atl/webview/scripts/atl-webview-bridge.sh --run           # 跑三臂（bridge-baseline / bridge-fixed / bridge-blank）
#   atl/webview/scripts/atl-webview-bridge.sh --all           # build-prefix + build + run
#   atl/webview/scripts/atl-webview-bridge.sh --self-test     # 全离线自检（判据正/负对照 + 坏值必红 + 臂契约 + 单变量）
#   选项：-o/--out <目录>（默认 device/out/atl-webview-bridge-r116-20261216）
#         --base-prefix <未修前缀>（默认 device/out/atl-webview-js-r110-20261215/prefix，r110 已修前缀只读）
#         --base-tree <基线 ATL 源树>（默认 device/out/atl-webview-js-r110-20261215/src/android_translation_layer）
#         --prefix <已修前缀>（默认 <out>/prefix）
#         -p/--profile <profile>（默认 lob-remake）
#         -t/--timeout <秒>（默认 40）
#         --arms "<臂列表>"（默认 bridge-baseline bridge-fixed bridge-blank）
#   退出码：0 = 三臂契约全符合；1 = 任一臂契约不符（读数照落盘）；2 = 环境不可用
set -uo pipefail

SELF="$(basename "$0")"
REPO_ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
UTC_DATE="$(date -u +%Y%m%d)"
PATCH_DIR="$REPO_ROOT/atl/webview/patches/atl-webview-bridge-r116-20261216"
PATCH="$PATCH_DIR/0001-webview-javascript-bridge.patch"
PROBE_DIR="$PATCH_DIR/probe"
ART_OUT="${ATL_ART_OUT:-$REPO_ROOT/device/out/atl-20261204/src/art_standalone/out/host/linux-x86}"
OUT="${ATL_BRIDGE_OUT:-$REPO_ROOT/device/out/atl-webview-bridge-r116-20261216}"
BASE_PREFIX="${ATL_BRIDGE_BASE_PREFIX:-$REPO_ROOT/device/out/atl-webview-js-r110-20261215/prefix}"
BASE_TREE="${ATL_BRIDGE_BASE_TREE:-$REPO_ROOT/device/out/atl-webview-js-r110-20261215/src/android_translation_layer}"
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
ARMS="bridge-baseline bridge-fixed bridge-blank"
DO_BUILD_PREFIX=0
DO_BUILD=0
DO_RUN=0
DO_SELF_TEST=0

# 探针里写死的期望值（判据按逐字比较，改一边必须改另一边）
# 字符串按 Android 约定是 JSON 序列化 ⇒ 带双引号原文
EXPECT_ECHO="ATL-R116-BRIDGE"
EXPECT_ADD="40+2"
EXPECT_TYPEOF_FIXED='"object"'
EXPECT_TYPEOF_BASELINE='"undefined"'

log() { echo "[$SELF] $*" >&2; }
die_env() { echo "[env-unavailable] $*" >&2; exit 2; }
usage() { awk 'NR>1 { if (/^#/) { sub(/^# ?/, ""); print; next } exit }' "$0"; }

# 解析后填的派生路径（--out / --prefix 覆盖后重算）
PREFIX=""
TREE=""
PC_DIR=""

derive_paths() {
  PREFIX="${ATL_BRIDGE_PREFIX:-$OUT/prefix}"
  TREE="${ATL_BRIDGE_TREE:-$OUT/src/android_translation_layer}"
  PC_DIR="$OUT/pc"
}

# 三臂共同夹具环境（三臂一致，不是 A/B 变量）：
#   WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS=1 — 外层 bwrap 内 WebKit 嵌套沙箱起不来（r106 定因）
#   ATL_UGLY_ENABLE_WEBVIEW=1 — WebView 走 WebKitGTK 真实现档（T105 决策⑤「默认 stub 不算过」）
WEBKIT_FIXTURE_ENV="WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS=1 ATL_UGLY_ENABLE_WEBVIEW=1"
arm_env() { # $1=arm；stdout=env 前置 token（三臂相同）
  case "$1" in
    bridge-baseline) printf '%s' "$WEBKIT_FIXTURE_ENV" ;;
    bridge-fixed)    printf '%s' "$WEBKIT_FIXTURE_ENV" ;;
    bridge-blank)    printf '%s' "$WEBKIT_FIXTURE_ENV" ;;
    *) return 1 ;;
  esac
}

# ---------- 判据（纯函数） ----------
# 取某条 "PROBE <前缀>…" 行去掉前缀后的余下部分（最后一条）；无该行 → 空串
# 注意剔 NUL：ART 的 `I/Activity(..): - onCreate - yay!` 之后紧跟的那一行 stdout 前面会被塞上
# 一个 \0 字节（r109 实测：`^@PROBE onCreate do_clip=true`），拿 ^PROBE 直接 grep/awk 会漏判。
probe_rest() { # $1=日志 $2=字面前缀（不含 "PROBE "）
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

# 输出一行：<PASS|FAIL>\t<reason>\t<detail>
verdict_of() { # $1=日志 $2=arm
  local logf="$1" arm="$2"
  local finished typeof echo_v add_v bad skip any_t any_e any_a
  case "$arm" in
    bridge-fixed|bridge-baseline)
      finished="$(probe_rest "$logf" 'page_finished url=')"
      typeof="$(probe_rest "$logf" 'bridge_typeof value=')"
      echo_v="$(probe_rest "$logf" 'bridge_called method=echo arg=')"
      add_v="$(probe_rest "$logf" 'bridge_called method=add arg=')"
      # 探针根本没跑到 page_finished / 没读出 typeof ⇒ 不出「桥是桩」的假阴性
      if [ -z "$finished" ]; then
        printf 'FAIL\tpage-not-finished\tno PROBE page_finished line in %s\n' "$(basename "$logf")"
        return 0
      fi
      if [ -z "$typeof" ]; then
        printf 'FAIL\ttypeof-not-reported\tpage_finished but no PROBE bridge_typeof line in %s\n' "$(basename "$logf")"
        return 0
      fi
      if [ "$arm" = bridge-baseline ]; then
        # 未修前缀的已知态：addJavascriptInterface 只有 OctoDroid HACK ⇒ window.ATLAndroid 未定义、零桥调用
        if [ "$typeof" = "$EXPECT_TYPEOF_BASELINE" ] && [ -z "$echo_v" ] && [ -z "$add_v" ]; then
          printf 'FAIL\tbridge-unavailable\ttypeof=%s echo=<empty> add=<empty> on unpatched prefix\n' "$typeof"
        else
          printf 'PASS\tunexpected-bridge\tunpatched prefix exposed a bridge: typeof=%s echo=%s add=%s\n' \
            "$typeof" "${echo_v:-<empty>}" "${add_v:-<empty>}"
        fi
        return 0
      fi
      # bridge-fixed：对象必须注入（typeof=object）、两个带注解方法逐字对上、未注解方法绝不被调
      if [ "$typeof" != "$EXPECT_TYPEOF_FIXED" ]; then
        printf 'FAIL\tbridge-not-injected\tbridge_typeof=%s want=%s\n' "$typeof" "$EXPECT_TYPEOF_FIXED"
        return 0
      fi
      if [ "$echo_v" != "$EXPECT_ECHO" ]; then
        printf 'FAIL\techo-mismatch\tbridge_called echo=%s want=%s\n' "${echo_v:-<empty>}" "$EXPECT_ECHO"
        return 0
      fi
      if [ "$add_v" != "$EXPECT_ADD" ]; then
        printf 'FAIL\tadd-mismatch\tbridge_called add=%s want=%s\n' "${add_v:-<empty>}" "$EXPECT_ADD"
        return 0
      fi
      bad="$(probe_rest "$logf" 'bridge_called method=notExposed')"
      if [ -n "$bad" ]; then
        printf 'FAIL\tannotation-not-enforced\tunannotated method was invoked (%s)\n' "$bad"
        return 0
      fi
      printf 'PASS\tjs-bridge-ok\ttypeof=%s echo=%s add=%s\n' "$typeof" "$echo_v" "$add_v"
      ;;
    bridge-blank)
      # 阴性对照：不注册任何桥的探针必须一条 bridge 标记都没有；有 ⇒ 判据可被非桥路径满足（无牙）
      any_t="$(probe_rest "$logf" 'bridge_typeof value=')"
      any_e="$(probe_rest "$logf" 'bridge_called method=echo arg=')"
      any_a="$(probe_rest "$logf" 'bridge_called method=add arg=')"
      skip="$(probe_rest "$logf" 'bridge_skipped')"
      if [ -n "$any_t" ] || [ -n "$any_e" ] || [ -n "$any_a" ]; then
        printf 'PASS\tcriterion-vacuous\tblank arm produced bridge markers (typeof=%s echo=%s add=%s)\n' \
          "${any_t:-<empty>}" "${any_e:-<empty>}" "${any_a:-<empty>}"
      elif [ -n "$skip" ]; then
        printf 'FAIL\tnegative-control-blank\tbridge_skipped, no bridge markers\n'
      else
        printf 'FAIL\tno-probe-output\tno PROBE bridge lines\n'
      fi
      ;;
    *) printf 'FAIL\tunknown-arm\t%s\n' "$arm" ;;
  esac
}

# 三臂契约：符合 = ok，错配 = mismatch（任一 mismatch 整轮 rc=1）
arm_contract() { # $1=arm $2=verdict $3=reason
  case "$1" in
    bridge-fixed)    { [ "$2" = PASS ] && [ "$3" = js-bridge-ok ]; } && echo ok || echo mismatch ;;
    bridge-baseline) { [ "$2" = FAIL ] && [ "$3" = bridge-unavailable ]; } && echo ok || echo mismatch ;;
    bridge-blank)    { [ "$2" = FAIL ] && [ "$3" = negative-control-blank ]; } && echo ok || echo mismatch ;;
    *) echo mismatch ;;
  esac
}

# ---------- 臂 → APK / 前缀 ----------
arm_apk() { # $1=arm；stdout=apk 路径
  case "$1" in
    bridge-baseline) printf '%s' "$OUT/atl-bridge-probe.apk" ;;
    bridge-fixed)    printf '%s' "$OUT/atl-bridge-probe.apk" ;;
    bridge-blank)    printf '%s' "$OUT/atl-bridge-blank.apk" ;;
    *) return 1 ;;
  esac
}
# 单变量：baseline 与 fixed 同一枚 APK，只差 ATL 前缀（未修 vs 已修）；blank 换阴性对照 APK、同已修前缀
arm_prefix() { # $1=arm；stdout=ATL 前缀路径
  case "$1" in
    bridge-baseline) printf '%s' "$BASE_PREFIX" ;;
    bridge-fixed)    printf '%s' "$PREFIX" ;;
    bridge-blank)    printf '%s' "$PREFIX" ;;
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
  {
    printf '# 已修前缀产物（%s 构建，sha256）\n' "$UTC_DATE"
    sha256sum "$jd/api-impl.jar" "$jd/natives/libtranslation_layer_main.so"
  } > "$OUT/prefix-artifacts.sha256"

  # 7) 单变量证据：新前缀 vs 基线前缀的逐文件差异（预期只有两个产物）
  LC_ALL=C diff -rq --no-dereference "$BASE_PREFIX" "$PREFIX" > "$OUT/prefix-vs-base.diff" 2>&1 || true
  log "已修前缀 = $PREFIX"
  log "与前缀基线差异（应为 2 个产物）：$(grep -c ' differ$' "$OUT/prefix-vs-base.diff" 2>/dev/null || true) 个"
  if [ -s "$OUT/prefix-vs-base.diff" ]; then
    sed 's/^/  /' "$OUT/prefix-vs-base.diff" >&2
  fi
  return 0
}

# ---------- 构建：探针 APK ----------
gen_probe_data() { # $1=probe|blank $2=目录
  local variant="$1" dir="$2" flag=true
  [ "$variant" = blank ] && flag=false
  mkdir -p "$dir" || die_env "建不了 $dir"
  cat > "$dir/ProbeData.java" <<EOF
package com.example.atlbridgeprobe;

final class ProbeData {
	static final boolean DO_BRIDGE = $flag;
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

  gen_probe_data "$variant" "$work/src/gen/com/example/atlbridgeprobe"
  javac -nowarn -source 8 -target 8 -bootclasspath "$PLATFORM_JAR" \
    -d "$work/classes" \
    "$PROBE_DIR/java/com/example/atlbridgeprobe/BridgeProbeActivity.java" \
    "$work/src/gen/com/example/atlbridgeprobe/ProbeData.java" \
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
    probe) apk="$OUT/atl-bridge-probe.apk" ;;
    blank) apk="$OUT/atl-bridge-blank.apk" ;;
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
    || { log "前缀不像 ATL 前缀: $prefix（bridge-fixed/bridge-blank 先 --build-prefix）"; return 2; }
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
  # 没有 raw/atl.log = 夹具本身没跑起来 ⇒ 环境不可用，绝不拿空日志出「bridge-unavailable」假阴性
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
    "onCreate do_bridge=true"
    "content_view_set"
    "bridge_added name=ATLAndroid"
    "page_finished url=about:blank"
    "bridge_typeof value=$EXPECT_TYPEOF_FIXED"
    "bridge_called method=echo arg=$EXPECT_ECHO"
    "bridge_called method=add arg=$EXPECT_ADD"
  )
  mklog "$tmp/fixed.log" "${common_fixed[@]}"
  mklog "$tmp/base.log" \
    "onCreate do_bridge=true" \
    "content_view_set" \
    "bridge_added name=ATLAndroid" \
    "page_finished url=about:blank" \
    "bridge_typeof value=$EXPECT_TYPEOF_BASELINE"
  mklog "$tmp/blank.log" "onCreate do_bridge=false" "content_view_set" "bridge_skipped (negative control)"
  : > "$tmp/empty.log"

  # --- 判据正例 ---
  chk "fixed 正例⇒PASS js-bridge-ok" "PASS	js-bridge-ok" "$(verdict_of "$tmp/fixed.log" bridge-fixed | cut -f1-2)"
  # ART 会把紧跟 `I/Activity(..): - onCreate - yay!` 的那一行 stdout 前置一个 NUL 字节（r109 实测）——
  # 判据必须仍能逐条解析，否则会把「已修」误判成 page-not-finished / typeof-not-reported。
  {
    printf '\0PROBE onCreate do_bridge=true\nPROBE content_view_set\n'
    printf '\0PROBE bridge_added name=ATLAndroid\n\0PROBE page_finished url=about:blank\n'
    printf 'PROBE bridge_typeof value=%s\n' "$EXPECT_TYPEOF_FIXED"
    printf '\0PROBE bridge_called method=echo arg=%s\n' "$EXPECT_ECHO"
    printf 'PROBE bridge_called method=add arg=%s\n' "$EXPECT_ADD"
  } > "$tmp/nul.log"
  chk "NUL 前缀行仍可解析⇒PASS" "PASS	js-bridge-ok" "$(verdict_of "$tmp/nul.log" bridge-fixed | cut -f1-2)"
  chk "baseline 桩态⇒FAIL bridge-unavailable" "FAIL	bridge-unavailable" "$(verdict_of "$tmp/base.log" bridge-baseline | cut -f1-2)"
  chk "blank 阴性⇒FAIL neg-ctl" "FAIL	negative-control-blank" "$(verdict_of "$tmp/blank.log" bridge-blank | cut -f1-2)"

  # --- fixed 臂坏值必红（每一条都是「只剩一半修好」的形态）---
  mklog "$tmp/fixed-undef.log" "page_finished url=about:blank" "bridge_typeof value=\"undefined\""
  chk "fixed typeof=undefined⇒bridge-not-injected" "FAIL	bridge-not-injected" "$(verdict_of "$tmp/fixed-undef.log" bridge-fixed | cut -f1-2)"
  mklog "$tmp/fixed-noecho.log" "page_finished url=about:blank" "bridge_typeof value=$EXPECT_TYPEOF_FIXED" \
    "bridge_called method=add arg=$EXPECT_ADD"
  chk "fixed 缺 echo⇒echo-mismatch" "FAIL	echo-mismatch" "$(verdict_of "$tmp/fixed-noecho.log" bridge-fixed | cut -f1-2)"
  mklog "$tmp/fixed-wrongecho.log" "page_finished url=about:blank" "bridge_typeof value=$EXPECT_TYPEOF_FIXED" \
    "bridge_called method=echo arg=ATL-R116-WRONG" "bridge_called method=add arg=$EXPECT_ADD"
  chk "fixed echo 错值⇒echo-mismatch" "FAIL	echo-mismatch" "$(verdict_of "$tmp/fixed-wrongecho.log" bridge-fixed | cut -f1-2)"
  mklog "$tmp/fixed-noadd.log" "page_finished url=about:blank" "bridge_typeof value=$EXPECT_TYPEOF_FIXED" \
    "bridge_called method=echo arg=$EXPECT_ECHO"
  chk "fixed 缺 add⇒add-mismatch" "FAIL	add-mismatch" "$(verdict_of "$tmp/fixed-noadd.log" bridge-fixed | cut -f1-2)"
  mklog "$tmp/fixed-wrongadd.log" "page_finished url=about:blank" "bridge_typeof value=$EXPECT_TYPEOF_FIXED" \
    "bridge_called method=echo arg=$EXPECT_ECHO" "bridge_called method=add arg=40+3"
  chk "fixed add 错值（int 强转错）⇒add-mismatch" "FAIL	add-mismatch" "$(verdict_of "$tmp/fixed-wrongadd.log" bridge-fixed | cut -f1-2)"
  mklog "$tmp/fixed-notexposed.log" "${common_fixed[@]}" "bridge_called method=notExposed msg=BAD"
  chk "fixed 未注解方法被调⇒annotation-not-enforced" "FAIL	annotation-not-enforced" "$(verdict_of "$tmp/fixed-notexposed.log" bridge-fixed | cut -f1-2)"
  mklog "$tmp/fixed-notypeof.log" "page_finished url=about:blank" \
    "bridge_called method=echo arg=$EXPECT_ECHO" "bridge_called method=add arg=$EXPECT_ADD"
  chk "fixed 缺 typeof 行⇒typeof-not-reported" "FAIL	typeof-not-reported" "$(verdict_of "$tmp/fixed-notypeof.log" bridge-fixed | cut -f1-2)"
  chk "fixed 空日志⇒page-not-finished" "FAIL	page-not-finished" "$(verdict_of "$tmp/empty.log" bridge-fixed | cut -f1-2)"

  # --- baseline 臂：未修前缀若竟有桥 ⇒ 单变量前提破了（判红给证据，不是当成 PASS）---
  mklog "$tmp/base-bridge.log" "${common_fixed[@]}"
  chk "baseline 竟有桥⇒unexpected-bridge" "PASS	unexpected-bridge" "$(verdict_of "$tmp/base-bridge.log" bridge-baseline | cut -f1-2)"
  mklog "$tmp/base-nopage.log" "bridge_typeof value=$EXPECT_TYPEOF_BASELINE"
  chk "baseline 无 page_finished⇒page-not-finished" "FAIL	page-not-finished" "$(verdict_of "$tmp/base-nopage.log" bridge-baseline | cut -f1-2)"
  mklog "$tmp/base-echoonly.log" "page_finished url=about:blank" "bridge_typeof value=$EXPECT_TYPEOF_BASELINE" \
    "bridge_called method=echo arg=$EXPECT_ECHO"
  chk "baseline typeof 正常但冒出 echo⇒unexpected-bridge" "PASS	unexpected-bridge" "$(verdict_of "$tmp/base-echoonly.log" bridge-baseline | cut -f1-2)"

  # --- blank 臂：若出现桥标记 ⇒ 判据可被非桥路径满足（无牙）---
  mklog "$tmp/blank-reads.log" "onCreate do_bridge=false" "bridge_skipped (negative control)" \
    "bridge_called method=echo arg=$EXPECT_ECHO"
  chk "blank 竟有桥标记⇒criterion-vacuous" "PASS	criterion-vacuous" "$(verdict_of "$tmp/blank-reads.log" bridge-blank | cut -f1-2)"
  mklog "$tmp/blank-typeof.log" "onCreate do_bridge=false" "bridge_skipped (negative control)" \
    "bridge_typeof value=$EXPECT_TYPEOF_FIXED"
  chk "blank 竟有 typeof 行⇒criterion-vacuous" "PASS	criterion-vacuous" "$(verdict_of "$tmp/blank-typeof.log" bridge-blank | cut -f1-2)"
  chk "blank 空日志⇒no-probe-output" "FAIL	no-probe-output" "$(verdict_of "$tmp/empty.log" bridge-blank | cut -f1-2)"

  # --- 臂契约：符合 = ok，错配 = mismatch ---
  chk "契约 fixed PASS/js-bridge-ok" "ok" "$(arm_contract bridge-fixed PASS js-bridge-ok)"
  chk "契约 fixed FAIL 错配" "mismatch" "$(arm_contract bridge-fixed FAIL echo-mismatch)"
  chk "契约 baseline FAIL/bridge-unavailable" "ok" "$(arm_contract bridge-baseline FAIL bridge-unavailable)"
  chk "契约 baseline PASS 错配" "mismatch" "$(arm_contract bridge-baseline PASS unexpected-bridge)"
  chk "契约 blank FAIL/neg-ctl" "ok" "$(arm_contract bridge-blank FAIL negative-control-blank)"
  chk "契约 blank PASS 错配" "mismatch" "$(arm_contract bridge-blank PASS criterion-vacuous)"
  chk "契约 未知臂" "mismatch" "$(arm_contract bogus PASS js-bridge-ok)"
  chk "契约 fixed PASS/no-probe-output" "mismatch" "$(arm_contract bridge-fixed PASS no-probe-output)"

  # --- 单变量结构：baseline 与 fixed 同一枚 APK、前缀不同；blank 同已修前缀、APK 不同；三臂 env 相同 ---
  chk "baseline/fixed 同一枚 APK" "$(basename "$(arm_apk bridge-baseline)")" "$(basename "$(arm_apk bridge-fixed)")"
  a="$(basename "$(arm_apk bridge-baseline)")"; b="$(basename "$(arm_apk bridge-blank)")"
  [ "$a" != "$b" ] && d=ok || d=bad
  chk "blank 与 probe 是不同 APK" "ok" "$d"
  a="$(arm_prefix bridge-baseline)"; b="$(arm_prefix bridge-fixed)"
  [ "$a" != "$b" ] && d=ok || d=bad
  chk "baseline/fixed 前缀不同" "ok" "$d"
  chk "fixed/blank 同一已修前缀" "$(arm_prefix bridge-fixed)" "$(arm_prefix bridge-blank)"
  chk "三臂夹具 env 完全相同" "ok" "$( [ "$(arm_env bridge-baseline)" = "$(arm_env bridge-fixed)" ] && [ "$(arm_env bridge-fixed)" = "$(arm_env bridge-blank)" ] && echo ok || echo bad )"
  case "$(arm_env bridge-fixed)" in
    *WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS=1*ATL_UGLY_ENABLE_WEBVIEW=1*) d=ok ;;
    *) d=bad ;;
  esac
  chk "夹具 env 含 WebKit 沙箱关+WebView 开档" "ok" "$d"

  # --- 环境阴性：APK sha 不符 / 缺 APK / 缺前缀 / 未知臂 ⇒ rc=2（不得当成判 FAIL）---
  local rc=0 sub="$tmp/runsb"
  mkdir -p "$sub"
  printf 'not-an-apk\n' > "$sub/atl-bridge-probe.apk"
  printf 'deadbeef  atl-bridge-probe.apk\n' > "$sub/probe-apks.sha256"
  ( OUT="$sub"; run_one bridge-fixed ) > "$tmp/run_one_sha.log" 2>&1 || rc=$?
  chk "APK sha 不符⇒rc=2" "2" "$rc"
  rm -f "$sub/atl-bridge-probe.apk" "$sub/probe-apks.sha256"
  rc=0
  ( OUT="$sub"; run_one bridge-fixed ) > "$tmp/run_one_missing.log" 2>&1 || rc=$?
  chk "APK 缺失⇒rc=2" "2" "$rc"
  rc=0
  ( OUT="$sub"; run_one bogus-arm ) > "$tmp/run_one_badarm.log" 2>&1 || rc=$?
  chk "未知臂⇒rc=2" "2" "$rc"
  # 前缀缺件：APK 先过 sha，再查前缀（用一个临时 APK 与清单配套）
  printf 'x\n' > "$sub/atl-bridge-probe.apk"
  printf '%s  atl-bridge-probe.apk\n' "$(sha256sum "$sub/atl-bridge-probe.apk" | cut -d' ' -f1)" > "$sub/probe-apks.sha256"
  rc=0
  ( OUT="$sub"; PREFIX="$tmp/no-such-prefix"; BASE_PREFIX="$tmp/no-such-prefix"; run_one bridge-fixed ) \
    > "$tmp/run_one_noprefix.log" 2>&1 || rc=$?
  chk "前缀缺件⇒rc=2" "2" "$rc"

  # --- 判据纯函数不依赖环境：同一日志两次调用同结果 ---
  chk "verdict_of 幂等" "$(verdict_of "$tmp/fixed.log" bridge-fixed)" "$(verdict_of "$tmp/fixed.log" bridge-fixed)"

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
    --atl-prefix) ATL_BRIDGE_PREFIX="${2:?--atl-prefix 需要值}"; shift 2 ;;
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
