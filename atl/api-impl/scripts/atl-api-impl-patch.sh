#!/usr/bin/env bash
# atl-api-impl-patch.sh — 把 api-impl 的 Java 补丁重编进 ATL 前缀的 api-impl.jar（第七十四轮立）
#
# 为什么要有这个脚本：r69（ViewGroup.setTransitionGroup）与 r71（fragment 生命周期派发）两次都是
# **手工**跑 javac → jar uf → dx（留痕在 device/out/atl-*/patch-work/，没人能一条命令重放）。本脚本把
# 那条链固化下来，输入只有「补丁文件 + 源树 + 上游 hax.jar + 基线前缀」，输出一个新前缀。
#
# 它做什么：
#   1) 把 ATL 源树的 src/api-impl 复制成 staging 树（源树只读，绝不在原地改）；
#   2) 按给出顺序 `patch -p1` 打每个 --patch；
#   3) 只重编补丁点过名的 .java（从补丁头的 `+++ b/…` 解析），classpath = 上游 hax.jar + art 的
#      core-all/core-junit/junit-runner 中间类目录；
#   4) `jar uf` 进 hax.jar 的副本 → `dx --dex` 出新 api-impl.jar；
#   5) `cp -a` 基线前缀到输出前缀（已存在则只换 jar），装 jar，打印 sha256。
#
# 用法：
#   atl/api-impl/scripts/atl-api-impl-patch.sh --out-prefix ~/.local/atl-r74 \
#     --patch atl/api-impl/patches/atl-gap-r69-20261209/0001-ViewGroup-setTransitionGroup-stub.patch \
#     --patch atl/api-impl/patches/atl-r71-20261209/0001-fragment-lifecycle-dispatch-defer.patch \
#     --patch atl/api-impl/patches/atl-r74-20261210/0001-windowinsets-inset-stub.patch \
#     --patch atl/api-impl/patches/atl-r74-20261210/0002-resources-sdk-from-targetSdk.patch
#   # r138 起：不给 --patch 时默认使用常驻链 atl/api-impl/patches/gap-chain.list
#   # （r69/r71/r74×2/alertdialog），并在打包后校验各补丁的 dex 标记符号
#   atl/api-impl/scripts/atl-api-impl-patch.sh --out-prefix <新前缀>
#   选项：
#     --base-prefix <前缀>   cp -a 的基线（默认 $HOME/.local/atl-20261204）
#     --hax <jar>            上游 api-impl 类 jar（默认为构建树里的
#                            device/out/atl-20261204/src/android_translation_layer/build/src/api-impl/hax.jar）
#     --work <目录>          javac/jar/dx 中间件目录（默认 device/out/atl-api-impl-patch-<UTC日期>）
#     --dry-run              只打印计划（哪些文件会重编、javac/dx 命令），不编译、不写前缀
#
# 退出码：0 = 成功；2 = 环境/参数不可用；1 = 打补丁/编译/打包失败
#
# 纪律：dx 必须用 art 树里那份（`$ATL_ART_OUT/bin/dx`）——前缀自带的 `bin/dx` 缺 framework/dx.jar（r71 实测）。
set -uo pipefail

SELF="$(basename "$0")"
REPO_ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
UTC_DATE="$(date -u +%Y%m%d)"

ATL_TREE="${ATL_TREE:-$REPO_ROOT/device/out/atl-20261204/src/android_translation_layer}"
ATL_ART_OUT="${ATL_ART_OUT:-$REPO_ROOT/device/out/atl-20261204/src/art_standalone/out/host/linux-x86}"
BASE_PREFIX="${ATL_PATCH_BASE_PREFIX:-$HOME/.local/atl-20261204}"
HAX_JAR="$ATL_TREE/build/src/api-impl/hax.jar"
DEFAULT_CHAIN="$REPO_ROOT/atl/api-impl/patches/gap-chain.list"
WORK="$REPO_ROOT/device/out/atl-api-impl-patch-$UTC_DATE"
OUT_PREFIX=""
DRY_RUN=0
PATCHES=()

die_env() { echo "[env-unavailable] $*" >&2; exit 2; }
die()     { echo "[fail] $*" >&2; exit 1; }
log()     { echo "[$SELF] $*"; }

usage() { sed -n '2,/^set -uo pipefail$/p' "$0" | sed '$d' | sed 's/^# \{0,1\}//'; }

while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help) usage; exit 0 ;;
    --patch) PATCHES+=("${2:?--patch 需要值}"); shift 2 ;;
    --out-prefix) OUT_PREFIX="${2:?--out-prefix 需要值}"; shift 2 ;;
    --base-prefix) BASE_PREFIX="${2:?--base-prefix 需要值}"; shift 2 ;;
    --hax) HAX_JAR="${2:?--hax 需要值}"; shift 2 ;;
    --work) WORK="${2:?--work 需要值}"; shift 2 ;;
    --dry-run) DRY_RUN=1; shift ;;
    *) echo "[usage] 未知选项: $1（--help 看用法）" >&2; exit 2 ;;
  esac
done

# r138 起：未显式给 --patch 时使用常驻 gap 补丁链（gap-chain.list）
if [ "${#PATCHES[@]}" -eq 0 ]; then
  [ -f "$DEFAULT_CHAIN" ] || die_env "缺默认补丁链: $DEFAULT_CHAIN"
  while IFS= read -r p; do
    case "$p" in ''|\#*) continue ;; esac
    PATCHES+=("$REPO_ROOT/$p")
  done < "$DEFAULT_CHAIN"
  log "未给 --patch：使用默认 gap 补丁链（${#PATCHES[@]} 枚，$DEFAULT_CHAIN）"
fi
[ "${#PATCHES[@]}" -gt 0 ] || die_env "至少给一个 --patch（或提供非空 gap-chain.list）"
[ -n "$OUT_PREFIX" ] || die_env "缺 --out-prefix（新前缀路径）"
[ -d "$ATL_TREE/src/api-impl" ] || die_env "找不到 ATL 源树: $ATL_TREE/src/api-impl"
[ -f "$HAX_JAR" ] || die_env "找不到上游 hax.jar: $HAX_JAR"
[ -x "$ATL_ART_OUT/bin/dx" ] || die_env "找不到 dx: $ATL_ART_OUT/bin/dx"
[ -x "$ATL_ART_OUT/bin/dex2oat" ] || log "WARN: dex2oat 不在 $ATL_ART_OUT/bin（编译期不需要，运行时才需要）"
[ -d "$BASE_PREFIX/lib/x86_64-linux-gnu/java/dex/android_translation_layer" ] \
  || die_env "基线前缀不像 ATL 前缀: $BASE_PREFIX"
command -v javac >/dev/null || die_env "缺 javac（JDK 21+：--release 8 仍支持）"
command -v jar   >/dev/null || die_env "缺 jar"
command -v patch >/dev/null || die_env "缺 patch"

for p in "${PATCHES[@]}"; do [ -f "$p" ] || die_env "补丁不存在: $p"; done

# art 的 libcore 中间类目录（host/common/obj/JAVA_LIBRARIES/<lib>-hostdex_intermediates/classes）：
# core-all 提供 java.*、org.xmlpull、org.json 等 api-impl 编译期要用的那套。
CLASSES_DIR="$ATL_ART_OUT/../common/obj/JAVA_LIBRARIES"
JAVAC_CP="$HAX_JAR"
for lib in core-all core-junit junit-runner; do
  p="$(cd "$CLASSES_DIR" 2>/dev/null && ls -d "${lib}"-hostdex_intermediates/classes 2>/dev/null | head -1)"
  [ -n "$p" ] && JAVAC_CP="$JAVAC_CP:$CLASSES_DIR/$p"
done

WORK="$(mkdir -p "$WORK" && cd "$WORK" && pwd)" || die_env "建不了工作目录"
STAGE="$WORK/src-tree"
mkdir -p "$STAGE" "$WORK/out" || die_env "建不了 staging 目录"

# ---- 1) staging 源树 + 2) 打补丁 ----
rm -rf "${STAGE:?}/api-impl"
cp -a "$ATL_TREE/src/api-impl" "$STAGE/api-impl" || die "复制源树失败"
CHANGED=()
for p in "${PATCHES[@]}"; do
  # -p 级别不写死：r69 的补丁头是 `device/out/atl-20261204/src/…/src/api-impl/…`（要 -p5），
  # r71/r74 的是 `a/src/api-impl/…`（-p1）。逐个试，第一个能 --dry-run 通过的就用它。
  strip=""
  for s in 1 2 3 4 5 6 0; do
    if patch -p"$s" -d "$STAGE" --dry-run --force < "$p" >/dev/null 2>&1; then strip="$s"; break; fi
  done
  [ -n "$strip" ] || die "补丁无法定位到 staging 树（-p1..-p6/-p0 全失败）: $p"
  log "打补丁：$(basename "$p")（-p$strip）"
  if [ "$DRY_RUN" = 1 ]; then
    patch -p"$strip" -d "$STAGE" --dry-run --force < "$p" >/dev/null || die "补丁检查失败（dry-run）: $p"
  else
    patch -p"$strip" -d "$STAGE" < "$p" >/dev/null || die "补丁应用失败: $p"
  fi
  # 补丁点名的源文件 ⇒ 取最长的、在 staging 树里存在的路径后缀（自动吃掉 -p 前缀）
  while IFS= read -r f; do
    abs=""; path="$f"
    while [ -n "$path" ]; do
      if [ -f "$STAGE/$path" ]; then abs="$STAGE/$path"; break; fi
      case "$path" in */*) path="${path#*/}" ;; *) break ;; esac
    done
    [ -n "$abs" ] || die "补丁里的文件在 staging 树里不存在: $f"
    case " ${CHANGED[*]-} " in *" $abs "*) ;; *) CHANGED+=("$abs") ;; esac
  # 用 `--- ` 侧取文件名：r69 的补丁 `+++ ` 侧是 patch-work 里的**产物路径**（不是源树路径）。
  done < <(sed -n 's|^--- \([^[:space:]]*\).*|\1|p' "$p" | grep -v '^/dev/null$')
done
[ "${#CHANGED[@]}" -gt 0 ] || die "补丁没有点名任何文件（+++ b/… 行缺失）"

log "要重编的 Java 文件（${#CHANGED[@]}）："
printf '  %s\n' "${CHANGED[@]#$STAGE/}"

JAVAC_CMD=(javac --release 8 -nowarn -encoding UTF-8 -cp "$JAVAC_CP" -d "$WORK/out" "${CHANGED[@]}")
JAR_CMD=(jar uf "$WORK/hax.jar" -C "$WORK/out" .)
DX_CMD=("$ATL_ART_OUT/bin/dx" --dex --output="$WORK/api-impl.jar" "$WORK/hax.jar")

if [ "$DRY_RUN" = 1 ]; then
  log "javac：${JAVAC_CMD[*]}"
  log "jar  ：${JAR_CMD[*]}"
  log "dx   ：${DX_CMD[*]}"
  log "装   ：cp -a $BASE_PREFIX $OUT_PREFIX && cp $WORK/api-impl.jar $OUT_PREFIX/lib/x86_64-linux-gnu/java/dex/android_translation_layer/api-impl.jar"
  log "（--dry-run：未编译、未写任何前缀）"
  exit 0
fi

# ---- 3) 编译 ----
rm -rf "${WORK:?}/out"; mkdir -p "$WORK/out"
"${JAVAC_CMD[@]}" || die "javac 失败"
n_cls="$(find "$WORK/out" -name '*.class' | wc -l)"
[ "$n_cls" -gt 0 ] || die "javac 没产出 class"

# ---- 4) 打包 ----
cp "$HAX_JAR" "$WORK/hax.jar" || die "复制 hax.jar 失败"
"${JAR_CMD[@]}" || die "jar uf 失败"
"${DX_CMD[@]}" || die "dx --dex 失败"
[ -s "$WORK/api-impl.jar" ] || die "dx 没产出 api-impl.jar"

# ---- 5) 装进输出前缀 ----
if [ -d "$OUT_PREFIX" ]; then
  log "输出前缀已存在，只替换 api-impl.jar：$OUT_PREFIX"
else
  log "cp -a $BASE_PREFIX → $OUT_PREFIX"
  cp -a "$BASE_PREFIX" "$OUT_PREFIX" || die "复制基线前缀失败"
fi
DEST="$OUT_PREFIX/lib/x86_64-linux-gnu/java/dex/android_translation_layer/api-impl.jar"
cp "$WORK/api-impl.jar" "$DEST" || die "安装 api-impl.jar 失败"

# 判据：dex 里确实带上了补丁引入的符号（共用类/方法名，来自补丁首行之外的上下文）
dex_symbols="$(unzip -p "$DEST" classes.dex | strings | sort -u)"
printf '%s\n' "$dex_symbols" > "$WORK/dex-symbols.txt"
# r138 防回归：打了已知 gap 补丁的 jar 必须带对应 dex 标记符号（缺=打包/补丁未生效即失败）
verify_dex_marker() { # <patch路径> -> 固定标记串（空=不查）
  case "$(basename "$1")" in
    0001-ViewGroup-setTransitionGroup-stub.patch) printf 'setTransitionGroup' ;;
    0001-fragment-lifecycle-dispatch-defer.patch) printf 'ATL_LIFECYCLE_PROBE' ;;
    0002-resources-sdk-from-targetSdk.patch) printf 'parseTargetSdkInt' ;;
    0001-alertdialog-builder-setondismiss.patch) printf 'AlertDialog.Builder setOnDismissListener called' ;;
    *) printf '' ;;
  esac
}
missing_marker=0
for p in "${PATCHES[@]}"; do
  m="$(verify_dex_marker "$p")"
  [ -n "$m" ] || continue
  if ! grep -Fq -- "$m" <<< "$dex_symbols"; then
    echo "[fail] dex 缺补丁标记符号（$m），来自 $p" >&2
    missing_marker=1
  fi
done
[ "$missing_marker" = 0 ] || die "api-impl.jar 缺 gap 补丁标记符号（构建/打包未生效）"
log "class 数=$n_cls  dex 符号表=$(wc -l < "$WORK/dex-symbols.txt") 行"
log "api-impl.jar sha256 = $(sha256sum "$DEST" | cut -d' ' -f1)"
log "中间件：$WORK（src-tree/ device/out/ hax.jar api-impl.jar dex-symbols.txt）"
log "回退：rm -rf $OUT_PREFIX（基线 $BASE_PREFIX 只读未动）"
