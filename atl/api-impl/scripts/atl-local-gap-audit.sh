#!/usr/bin/env bash
# atl-local-gap-audit.sh — ATL 本地补丁全集审计 + 回归门 + 常驻并回构建（r138，2026-12-28）
#
# 背景（r138）：r137 重基线发现最新前缀（nits 系，r110 从上游 b87f0455 派生）丢了 r69/r71/r74 本地 gap 补丁。
#   根因 = r98（atl-offset-size）起从前缀「只换 jar」切成「从源树全量重编」，而 r69/r71/r74（以及 r109 的
#   clipboard）当年只装在 jar/一次性前缀里，源树从未常驻 ⇒ 全量重编第一步就把它们冲掉（详见
#   atl/reports/atl-gap-audit-r138-20261228.md）。本脚本把「本地补丁全集」做成可审计清单 + 带牙回归门：
#     · 审计清单（schema）= atl/api-impl/patches/local-gap-manifest.tsv（27 行：delivery/upstream-draft/
#       diagnostic/prefix-install/script；每行给出 tree/dex/native/prefix/repo 检查与 required/apply 标记）
#     · `--gate`：required 项在当前树/前缀缺任一 ⇒ rc=1（任何前缀重建后必须跑；可挂进构建流程）
#     · `--build-prefix`：从基线树复制 → 按清单 apply=yes 依序打补丁（幂等）→ meson/ninja 全量重编 → 装
#       api-impl.jar + libtranslation_layer_main.so + android-translation-layer 到新前缀 → 自动跑 `--gate`
#     · `--self-test`：离线阳性/阴性对照（假树/假前缀/假 jar；缺一项必红），零窗口、零设备动作
#
# 用法：
#   atl/api-impl/scripts/atl-local-gap-audit.sh --audit [--tree DIR] [--prefix DIR]
#   atl/api-impl/scripts/atl-local-gap-audit.sh --gate  [--tree DIR] [--prefix DIR]
#   atl/api-impl/scripts/atl-local-gap-audit.sh --build-prefix [--base-tree DIR] [--base-prefix DIR] [--out DIR]
#   atl/api-impl/scripts/atl-local-gap-audit.sh --self-test
# 默认：--tree = device/out/atl-webview-dialogs-nits-20261222/src/android_translation_layer
#       --prefix = device/out/atl-webview-dialogs-nits-20261222/prefix
#       --out = device/out/atl-coverage-r138-20261228
# 退出码：0 = 通过；1 = gate 失败/自检失败/构建失败；2 = 参数或环境不可用
set -uo pipefail

SELF="$(basename "$0")"
REPO_ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
MANIFEST="$REPO_ROOT/atl/api-impl/patches/local-gap-manifest.tsv"
LATEST_TREE="${ATL_GAP_TREE:-$REPO_ROOT/device/out/atl-webview-dialogs-nits-20261222/src/android_translation_layer}"
LATEST_PREFIX="${ATL_GAP_PREFIX:-$REPO_ROOT/device/out/atl-webview-dialogs-nits-20261222/prefix}"
DEFAULT_OUT="$REPO_ROOT/device/out/atl-coverage-r138-20261228"
ART_OUT="${ATL_ART_OUT:-$REPO_ROOT/device/out/atl-20261204/src/art_standalone/out/host/linux-x86}"
TREE="$LATEST_TREE"
PREFIX="$LATEST_PREFIX"
BASE_TREE="$LATEST_TREE"
BASE_PREFIX="$LATEST_PREFIX"
OUT="$DEFAULT_OUT"
MODE=""

log() { echo "[$SELF] $*" >&2; }
die_env() { echo "[env-unavailable] $*" >&2; exit 2; }
die() { echo "[fail] $*" >&2; exit 1; }
usage() { awk 'NR>1 { if (/^#/) { sub(/^# ?/, ""); print; next } exit }' "$0"; }

while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help) usage; exit 0 ;;
    --audit) MODE=audit; shift ;;
    --gate) MODE=gate; shift ;;
    --build-prefix) MODE=build; shift ;;
    --self-test) MODE=selftest; shift ;;
    --tree) TREE="${2:?--tree 需要值}"; shift 2 ;;
    --prefix) PREFIX="${2:?--prefix 需要值}"; shift 2 ;;
    --base-tree) BASE_TREE="${2:?--base-tree 需要值}"; shift 2 ;;
    --base-prefix) BASE_PREFIX="${2:?--base-prefix 需要值}"; shift 2 ;;
    --out) OUT="${2:?--out 需要值}"; shift 2 ;;
    -*) echo "[usage] 未知选项: $1（--help）" >&2; exit 2 ;;
    *) echo "[usage] 多余参数: $1（--help）" >&2; exit 2 ;;
  esac
done

[ -f "$MANIFEST" ] || die_env "找不到清单: $MANIFEST"

# ---------- 审计核心（供 --audit/--gate/--self-test 共用） ----------
# 输入全局 TREE / PREFIX；输出：
#   stdout 每行：id<TAB>class<TAB>required<TAB>tree<TAB>dex<TAB>native<TAB>prefix<TAB>repo<TAB>status<TAB>note
#   末行：summary<TAB>rows=N<TAB>required=R<TAB>missing_required=M<TAB>absent_total=A<TAB>missing_ids=id1,id2
#   并设置全局 AUDIT_ROWS / AUDIT_REQ / AUDIT_MISSING / AUDIT_ABSENT / AUDIT_MISSING_IDS
audit_run() {
  local tree="$1" prefix="$2" emit="${3:-1}"
  local tmp; tmp="$(mktemp -d)" || die_env "mktemp 失败"
  local dexfile="$tmp/dex.txt"
  : > "$dexfile"
  local jar="$prefix/lib/x86_64-linux-gnu/java/dex/android_translation_layer/api-impl.jar"
  if [ -f "$jar" ] && command -v unzip >/dev/null; then
    unzip -p "$jar" classes.dex 2>/dev/null | strings > "$dexfile" 2>/dev/null || true
  fi
  AUDIT_ROWS=0; AUDIT_REQ=0; AUDIT_MISSING=0; AUDIT_ABSENT=0; AUDIT_MISSING_IDS=""
  local id patch cls req apply checks note
  local tree_c dex_c nat_c pre_c repo_c token kind rest f marker lib n status miss
  while IFS=$'\t' read -r id patch cls req apply checks note; do
    case "$id" in ''|\#*) continue ;; esac
    tree_c="-"; dex_c="-"; nat_c="-"; pre_c="-"; repo_c="-"
    miss=0
    while IFS= read -r token; do
      [ -n "$token" ] || continue
      kind="${token%%=*}"; rest="${token#*=}"
      case "$kind" in
        tree)
          f="${rest%%::*}"; marker="${rest#*::}"
          n=0
          [ -f "$tree/$f" ] && n="$(grep -F -c -- "$marker" "$tree/$f" 2>/dev/null || true)"; n=$((n+0))
          [ "$tree_c" = "-" ] && tree_c=0; tree_c=$((tree_c + n)); [ "$n" -gt 0 ] || miss=1 ;;
        dex)
          marker="$rest"; n="$(grep -F -c -- "$marker" "$dexfile" 2>/dev/null || true)"; n=$((n+0))
          [ "$dex_c" = "-" ] && dex_c=0; dex_c=$((dex_c + n)); [ "$n" -gt 0 ] || miss=1 ;;
        native)
          lib="${rest%%:*}"; marker="${rest#*:}"
          f="$prefix/lib/x86_64-linux-gnu/$lib"
          [ -f "$f" ] || f="$prefix/lib/x86_64-linux-gnu/java/dex/android_translation_layer/natives/$lib"
          n=0
          [ -f "$f" ] && n="$(strings -a "$f" 2>/dev/null | grep -F -c -- "$marker" || true)"; n=$((n+0))
          [ "$nat_c" = "-" ] && nat_c=0; nat_c=$((nat_c + n)); [ "$n" -gt 0 ] || miss=1 ;;
        prefix)
          n=0; [ -e "$prefix/$rest" ] && n=1
          [ "$pre_c" = "-" ] && pre_c=0; pre_c=$((pre_c + n)); [ "$n" -gt 0 ] || miss=1 ;;
        repo)
          f="${rest%%::*}"; marker="${rest#*::}"
          n=0
          [ -f "$REPO_ROOT/$f" ] && n="$(grep -F -c -- "$marker" "$REPO_ROOT/$f" 2>/dev/null || true)"; n=$((n+0))
          [ "$repo_c" = "-" ] && repo_c=0; repo_c=$((repo_c + n)); [ "$n" -gt 0 ] || miss=1 ;;
        *) miss=1 ;;
      esac
    done <<< "$(printf '%s' "$checks" | tr ';' '\n')"
    if [ "$miss" = 0 ]; then status=present; else status=absent; fi
    AUDIT_ROWS=$((AUDIT_ROWS + 1))
    if [ "$req" = yes ]; then
      AUDIT_REQ=$((AUDIT_REQ + 1))
      if [ "$status" != present ]; then
        AUDIT_MISSING=$((AUDIT_MISSING + 1))
        AUDIT_MISSING_IDS="${AUDIT_MISSING_IDS:+$AUDIT_MISSING_IDS,}$id"
      fi
    fi
    [ "$status" != present ] && AUDIT_ABSENT=$((AUDIT_ABSENT + 1))
    if [ "$emit" = 1 ]; then
      printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
        "$id" "$cls" "$req" "$tree_c" "$dex_c" "$nat_c" "$pre_c" "$repo_c" "$status" "$note"
    fi
  done < "$MANIFEST"
  if [ "$emit" = 1 ]; then
    printf 'summary\trows=%s\trequired=%s\tmissing_required=%s\tabsent_total=%s\tmissing_ids=%s\n' \
      "$AUDIT_ROWS" "$AUDIT_REQ" "$AUDIT_MISSING" "$AUDIT_ABSENT" "${AUDIT_MISSING_IDS:-none}"
  fi
  rm -rf "$tmp"
}

print_audit_header() {
  printf 'id\tclass\trequired\ttree\tdex\tnative\tprefix\trepo\tstatus\tnote\n'
}

do_audit_or_gate() {
  local mode="$1"
  [ -d "$TREE" ] || die_env "树不存在: $TREE"
  [ -d "$PREFIX" ] || die_env "前缀不存在: $PREFIX"
  local out="$TMP_AUDIT_OUT"
  audit_run "$TREE" "$PREFIX" 1 > "$out"
  if [ "$mode" = audit ]; then
    print_audit_header
    cat "$out"
  else
    print_audit_header
    grep -v '^summary' "$out"
    tail -1 "$out"
  fi
  if [ "$mode" = gate ]; then
    if [ "$AUDIT_MISSING" -gt 0 ]; then
      log "gate FAIL：required 缺 $AUDIT_MISSING 项：$AUDIT_MISSING_IDS"
      return 1
    fi
    log "gate PASS：rows=$AUDIT_ROWS required=$AUDIT_REQ missing_required=0"
  fi
  return 0
}

# ---------- 常驻并回：从基线树全量构建累积前缀 ----------
apply_patch_idempotent() { # <id> <patch_repo_rel> <checks>
  local id="$1" patch="$2" checks="$3"
  local p="$REPO_ROOT/$patch"
  [ -f "$p" ] || die "清单里的补丁不存在: $patch"
  # 幂等：该行第一个 tree= 检查已命中 ⇒ 认为补丁已在该树
  local token kind rest f marker n
  while IFS= read -r token; do
    [ -n "$token" ] || continue
    kind="${token%%=*}"; rest="${token#*=}"
    if [ "$kind" = tree ]; then
      f="${rest%%::*}"; marker="${rest#*::}"
      if [ -f "$TREE/$f" ] && grep -Fq -- "$marker" "$TREE/$f"; then
        log "跳过 $id（tree 检查已命中：$f）"
        return 0
      fi
      break
    fi
  done <<< "$(printf '%s' "$checks" | tr ';' '\n')"
  local strip=""
  local s
  for s in 1 2 3 4 5 6; do
    if patch -p"$s" -d "$TREE" --dry-run --force < "$p" >/dev/null 2>&1; then strip="$s"; break; fi
  done
  [ -n "$strip" ] || die "补丁无法定位到树（-p1..-p6 全失败）: $patch"
  patch -p"$strip" -d "$TREE" < "$p" >/dev/null || die "补丁应用失败: $patch"
  log "已打补丁 $id（-p$strip）"
}

rewrite_pc() { # $1=prefix $2=pc目录 $3=base_prefix
  mkdir -p "$2" || die "建不了 $2"
  python3 - "$1" "$2" "$3" <<'PY' || die "改写 .pc 失败"
import glob, os, sys
prefix, dst, base = sys.argv[1], sys.argv[2], sys.argv[3]
needles = {os.path.expanduser("~/.local/atl-20261204")}
if base:
    needles.add(base)
art_pc = os.path.join(prefix, "lib/x86_64-linux-gnu/pkgconfig/art-standalone.pc")
if os.path.exists(art_pc):
    first = open(art_pc).readline().strip()
    if first.startswith("prefix="):
        needles.add(first.split("=", 1)[1])
needles.discard(prefix)
pats = ("lib/pkgconfig/*.pc", "lib/x86_64-linux-gnu/pkgconfig/*.pc",
        "pkgroot/usr/lib/x86_64-linux-gnu/pkgconfig/*.pc",
        "pkgroot/usr/lib/pkgconfig/*.pc", "pkgroot/usr/share/pkgconfig/*.pc")
files = []
for pat in pats:
    files += glob.glob(os.path.join(prefix, pat))
n = 0
for src in sorted(files):
    txt = open(src).read()
    for nd in needles:
        if nd:
            txt = txt.replace(nd, prefix)
    with open(os.path.join(dst, os.path.basename(src)), "w") as f:
        f.write(txt)
    n += 1
print("rewrote %d .pc files" % n)
PY
}

do_build_prefix() {
  [ -d "$BASE_TREE/src/api-impl" ] || die_env "基线树不存在: $BASE_TREE"
  [ -d "$BASE_PREFIX/lib/x86_64-linux-gnu/java/dex/android_translation_layer" ] || die_env "基线前缀不可用: $BASE_PREFIX"
  [ -x "$ART_OUT/bin/dx" ] || die_env "缺 art 的 dx: $ART_OUT/bin/dx"
  command -v meson >/dev/null || die_env "缺 meson"
  command -v ninja >/dev/null || die_env "缺 ninja"
  command -v patch >/dev/null || die_env "缺 patch"
  TREE="$OUT/src/android_translation_layer"
  PREFIX="$OUT/prefix-cumulative"
  local pc="$OUT/pc"
  mkdir -p "$OUT" || die "建不了 $OUT"
  if [ ! -d "$TREE/src/api-impl" ]; then
    log "复制基线树 → $TREE"
    mkdir -p "$(dirname "$TREE")" || die "建不了 $(dirname "$TREE")"
    cp -a "$BASE_TREE" "$TREE" || die "复制基线树失败"
    rm -rf "$TREE/build"
  else
    log "复用已有树: $TREE（只增量重编）"
  fi
  if [ ! -d "$PREFIX/lib/x86_64-linux-gnu/java/dex/android_translation_layer" ]; then
    log "复制基线前缀 → $PREFIX"
    cp -a "$BASE_PREFIX" "$PREFIX" || die "复制基线前缀失败"
  else
    log "复用已有前缀: $PREFIX"
  fi
  rewrite_pc "$PREFIX" "$pc" "$BASE_PREFIX" || return 1

  # 依清单顺序打 apply=yes 补丁
  local id patch cls req apply checks note
  while IFS=$'\t' read -r id patch cls req apply checks note; do
    case "$id" in ''|\#*) continue ;; esac
    [ "$apply" = yes ] || continue
    apply_patch_idempotent "$id" "$patch" "$checks" || return 1
  done < "$MANIFEST"

  # 全量构建
  local jvm="$PREFIX/pkgroot/usr/lib/jvm/java-25-openjdk-amd64"
  local tool="$PREFIX/share/atl-java-tools"
  log "meson/ninja 全量构建（日志 $OUT/meson-setup.log / $OUT/ninja.log）"
  (
    cd "$TREE" || exit 2
    export PATH="$jvm/bin:$ART_OUT/bin:$PREFIX/bin:$PREFIX/pkgroot/usr/bin:$PATH"
    export PKG_CONFIG_PATH="$pc:/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/share/pkgconfig"
    export LDFLAGS="-L$PREFIX/lib/x86_64-linux-gnu -L$PREFIX/pkgroot/usr/lib/x86_64-linux-gnu"
    if [ ! -f build/build.ninja ]; then
      [ -d build ] && rm -rf build
      meson setup build --prefix="$PREFIX" \
        -Dc_args="-I$PREFIX/pkgroot/usr/include" -Dcpp_args="-I$PREFIX/pkgroot/usr/include" \
        -Dasm_jar_path="$tool/asm-9.8.jar" \
        -Dasm_tree_jar_path="$tool/asm-tree-9.8.jar" \
        -Dgetopt_jar_path="$tool/java-getopt-1.0.13.jar" > "$OUT/meson-setup.log" 2>&1 || exit 2
    else
      : > "$OUT/meson-setup.log"
    fi
    ninja -C build > "$OUT/ninja.log" 2>&1 || exit 2
  ) || die "构建失败（见 $OUT/meson-setup.log / $OUT/ninja.log）"
  tail -3 "$OUT/ninja.log" | sed 's/^/  /' >&2

  # 装 3 个产物
  local jd="$PREFIX/lib/x86_64-linux-gnu/java/dex/android_translation_layer"
  cp -f "$TREE/build/api-impl.jar" "$jd/api-impl.jar" || die "装 api-impl.jar 失败"
  cp -f "$TREE/build/libtranslation_layer_main.so" "$jd/natives/libtranslation_layer_main.so" || die "装 .so 失败"
  cp -f "$TREE/build/android-translation-layer" "$PREFIX/bin/android-translation-layer" || die "装可执行件失败"
  {
    printf '# %s 构建产物 sha256\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    sha256sum "$jd/api-impl.jar" "$jd/natives/libtranslation_layer_main.so" "$PREFIX/bin/android-translation-layer"
  } > "$OUT/prefix-artifacts.sha256"
  LC_ALL=C diff -rq --no-dereference "$BASE_PREFIX" "$PREFIX" > "$OUT/prefix-vs-base.diff" 2>&1 || true
  log "与基线前缀差异（应仅 3 个产物）：$(grep -c ' differ$' "$OUT/prefix-vs-base.diff" 2>/dev/null || true) 个"

  # 构建后自动过门
  TMP_AUDIT_OUT="$OUT/audit-after-build.tsv"
  do_audit_or_gate gate || return 1
  cat "$OUT/prefix-artifacts.sha256"
  log "新前缀 = $PREFIX"
  return 0
}

# ---------- 离线自检（阳性 + 阴性对照） ----------
make_fake_fixture() { # <dir> <skip_dex_marker>
  local dir="$1" skip="${2:-}"
  local tree="$dir/tree" prefix="$dir/prefix"
  mkdir -p "$tree" "$prefix"
  local dexfile="$dir/dex-markers.txt"; : > "$dexfile"
  local id patch cls req apply checks note token kind rest f marker lib
  while IFS=$'\t' read -r id patch cls req apply checks note; do
    case "$id" in ''|\#*) continue ;; esac
    while IFS= read -r token; do
      [ -n "$token" ] || continue
      kind="${token%%=*}"; rest="${token#*=}"
      case "$kind" in
        tree) f="${rest%%::*}"; marker="${rest#*::}"; mkdir -p "$(dirname "$tree/$f")"; printf '%s\n' "$marker" >> "$tree/$f" ;;
        dex) marker="$rest"; [ "$skip" = "$marker" ] || printf '%s\n' "$marker" >> "$dexfile" ;;
        native) lib="${rest%%:*}"; marker="${rest#*:}"; mkdir -p "$prefix/lib/x86_64-linux-gnu"; printf '%s\n' "$marker" >> "$prefix/lib/x86_64-linux-gnu/$lib" ;;
        prefix) mkdir -p "$(dirname "$prefix/$rest")"; : > "$prefix/$rest" ;;
        repo) : ;;
      esac
    done <<< "$(printf '%s' "$checks" | tr ';' '\n')"
  done < "$MANIFEST"
  python3 - "$prefix/lib/x86_64-linux-gnu/java/dex/android_translation_layer/api-impl.jar" "$dexfile" <<'PY'
import sys, zipfile
jar, dex = sys.argv[1], sys.argv[2]
import os
os.makedirs(os.path.dirname(jar), exist_ok=True)
data = open(dex, "rb").read()
with zipfile.ZipFile(jar, "w") as z:
    z.writestr("classes.dex", data)
PY
}

self_test() {
  local tmp; tmp="$(mktemp -d)" || die_env "mktemp 失败"
  # shellcheck disable=SC2064
  trap "rm -rf '$tmp'" EXIT
  local pass=0 fail=0
  st() { if [ "$1" = ok ]; then pass=$((pass+1)); echo "  ok:   $2"; else fail=$((fail+1)); echo "  FAIL: $2"; fi; }

  # C1 POS：假树/假前缀/假 jar 带全清单检查标记 ⇒ gate 通过
  make_fake_fixture "$tmp/pos" ""
  TREE="$tmp/pos/tree"; PREFIX="$tmp/pos/prefix"
  local out="$tmp/pos.out"
  audit_run "$TREE" "$PREFIX" 1 > "$out"
  local miss; miss="$(awk -F'\t' '$1=="summary" { for(i=1;i<=NF;i++) if($i ~ /^missing_required=/) { sub(/missing_required=/,"",$i); print $i } }' "$out")"
  [ "$miss" = 0 ] && st ok "C1 POS：阳性夹具（全 required 检查命中）missing_required=0" \
    || st fail "C1 POS 失灵：missing_required=${miss:-?}"

  # C2 NEG：假树缺 r69 tree 标记 ⇒ gate 必红且点名该 id
  cp -a "$tmp/pos" "$tmp/neg1"
  rm -f "$tmp/neg1/tree/src/api-impl/android/view/ViewGroup.java"
  TREE="$tmp/neg1/tree"; PREFIX="$tmp/neg1/prefix"
  audit_run "$TREE" "$PREFIX" 1 > "$tmp/neg1.out"
  if grep -q '^atl-gap-r69-20261209' <(grep -v '^summary' "$tmp/neg1.out" | awk -F'\t' '$9=="absent" {print $1}') \
     && [ "$AUDIT_MISSING" -ge 1 ]; then
    st ok "C2 NEG：树缺 r69 标记 ⇒ absent 且 missing_required=$AUDIT_MISSING（含 atl-gap-r69-20261209）"
  else
    st fail "C2 NEG 失灵：missing_required=$AUDIT_MISSING ids=$AUDIT_MISSING_IDS"
  fi

  # C3 NEG：假 jar 缺 parseTargetSdkInt（dex 检查）⇒ 必红
  make_fake_fixture "$tmp/neg2" "parseTargetSdkInt"
  TREE="$tmp/neg2/tree"; PREFIX="$tmp/neg2/prefix"
  audit_run "$TREE" "$PREFIX" 1 > "$tmp/neg2.out"
  if printf '%s' "$AUDIT_MISSING_IDS" | grep -q 'atl-r74-20261210-0002'; then
    st ok "C3 NEG：dex 缺 parseTargetSdkInt ⇒ 点名 atl-r74-20261210-0002（missing=$AUDIT_MISSING）"
  else
    st fail "C3 NEG 失灵：ids=$AUDIT_MISSING_IDS"
  fi

  # C4 NEG：前缀缺 r86 cfg 文件（prefix 检查）⇒ 必红
  cp -a "$tmp/pos" "$tmp/neg3"
  rm -f "$tmp/neg3/prefix/share/bionic_translation/cfg.d/zlib-r86.cfg"
  TREE="$tmp/neg3/tree"; PREFIX="$tmp/neg3/prefix"
  audit_run "$TREE" "$PREFIX" 1 > "$tmp/neg3.out"
  if printf '%s' "$AUDIT_MISSING_IDS" | grep -q 'atl-runtime-r86-cfg'; then
    st ok "C4 NEG：前缀缺 zlib-r86.cfg ⇒ 点名 atl-runtime-r86-cfg（missing=$AUDIT_MISSING）"
  else
    st fail "C4 NEG 失灵：ids=$AUDIT_MISSING_IDS"
  fi

  # C5 契约：清单 27 行 / required 18 / apply 6 / 且 apply 项 patch 文件全在位
  local rows req apply missf=0 p
  rows="$(awk -F'\t' '!/^#/ && NF' "$MANIFEST" | wc -l)"
  req="$(awk -F'\t' '!/^#/ && NF && $4=="yes"' "$MANIFEST" | wc -l)"
  apply="$(awk -F'\t' '!/^#/ && NF && $5=="yes"' "$MANIFEST" | wc -l)"
  while IFS=$'\t' read -r vid vpatch vcls vreq vapply vchecks vnote; do
    case "$vid" in ''|\#*) continue ;; esac
    [ -f "$REPO_ROOT/$vpatch" ] || { missf=1; st fail "C5 缺补丁文件：$vpatch"; }
  done < "$MANIFEST"
  if [ "$rows" = 27 ] && [ "$req" = 18 ] && [ "$apply" = 6 ] && [ "$missf" = 0 ]; then
    st ok "C5 契约：清单 rows=27 required=18 apply=6，所有 patch 文件在位"
  else
    st fail "C5 契约失灵：rows=$rows required=$req apply=$apply missf=$missf"
  fi

  # C6 契约：apply=yes 的 6 枚集合 = r69/r71/r74×2/clipboard/alertdialog
  local apply_ids
  apply_ids="$(awk -F'\t' '!/^#/ && NF && $5=="yes" {print $1}' "$MANIFEST" | sort | paste -sd, -)"
  if [ "$apply_ids" = "atl-alertdialog-dismiss-20261222,atl-clipboard-read-20261215,atl-gap-r69-20261209,atl-r71-20261209,atl-r74-20261210-0001,atl-r74-20261210-0002" ]; then
    st ok "C6 契约：apply=yes 集合 = r69/r71/r74×2 + clipboard + alertdialog"
  else
    st fail "C6 契约失灵：$apply_ids"
  fi

  # C7 契约：gap-chain.list（atl-api-impl-patch.sh 默认链）5 枚全在位，且 0002 链文件为 guarded 形态
  local chain_n=0 cf="$REPO_ROOT/atl/api-impl/patches/gap-chain.list"
  local guard_in_chain=0
  if [ -f "$cf" ]; then
    while IFS= read -r p; do
      case "$p" in ''|\#*) continue ;; esac
      chain_n=$((chain_n + 1))
      [ -f "$REPO_ROOT/$p" ] || { st fail "C7 缺链补丁：$p"; }
      case "$p" in
        *0002-resources-sdk-from-targetSdk.patch)
          grep -Fq 'if (SDK_INT_tmp >= Build.VERSION_CODES.ICE_CREAM_SANDWICH)' "$REPO_ROOT/$p" && guard_in_chain=1 ;;
      esac
    done < "$cf"
  fi
  if [ "$chain_n" = 5 ] && [ "$guard_in_chain" = 1 ]; then
    st ok "C7 契约：gap-chain.list 5 枚 Java 补丁在位，0002 链文件为 guarded 形态"
  else
    st fail "C7 契约失灵：chain_n=$chain_n guard_in_chain=$guard_in_chain"
  fi

  # C8 真实基线读数（只读；缺件时跳过不判 FAIL）
  if [ -d "$LATEST_TREE" ] && [ -d "$LATEST_PREFIX" ]; then
    TREE="$LATEST_TREE"; PREFIX="$LATEST_PREFIX"
    audit_run "$TREE" "$PREFIX" 0 >/dev/null
    echo "  info: 真实 nits 基线 missing_required=$AUDIT_MISSING ids=${AUDIT_MISSING_IDS:-none}"
    [ "$AUDIT_MISSING" -ge 1 ] && st ok "C8 真实基线：nits 前缀确有 required 缺口（missing=$AUDIT_MISSING = 本轮并回对象）" \
      || st fail "C8 真实基线：nits 前缀竟无缺口？（判据前提失效）"
  else
    echo "  skip: 真实 nits 基线不在盘（C8）"
  fi

  # C9 NEG（r139）：假树有 0002 的 parseTargetSdkInt 但缺 guarded Build.java 标记（unpatched-0002 形态）⇒ 必红
  cp -a "$tmp/pos" "$tmp/neg4"
  printf 'parseTargetSdkInt\n' > "$tmp/neg4/tree/src/api-impl/android/os/Build.java"
  TREE="$tmp/neg4/tree"; PREFIX="$tmp/neg4/prefix"
  audit_run "$TREE" "$PREFIX" 1 > "$tmp/neg4.out"
  if printf '%s' "$AUDIT_MISSING_IDS" | grep -q 'atl-r74-20261210-0002'; then
    st ok "C9 NEG：树缺 guarded Build.java 标记（只有 unguarded 0002）⇒ 点名 atl-r74-20261210-0002（missing=$AUDIT_MISSING）"
  else
    st fail "C9 NEG 失灵：ids=$AUDIT_MISSING_IDS"
  fi

  echo "== self-test: PASS=$pass FAIL=$fail =="
  [ "$fail" = 0 ]
}

TMP_AUDIT_OUT="$(mktemp)" || die_env "mktemp 失败"
trap 'rm -f "$TMP_AUDIT_OUT"' EXIT

case "$MODE" in
  audit) do_audit_or_gate audit; exit $? ;;
  gate)  do_audit_or_gate gate; exit $? ;;
  build) do_build_prefix; exit $? ;;
  selftest) self_test; exit $? ;;
  *) echo "[usage] 选一个：--audit / --gate / --build-prefix / --self-test（--help）" >&2; exit 2 ;;
esac
