#!/bin/sh
# RETIRED 2026-12-20：零活引用/一次性或已取代（见 reports/doc-script-audit-20261220.md）
# droidloom runtime/bin ↔ runtime/lib64 的按名符号矩阵（第三十二轮定因工具）
#
# 背景：composer3-service.droidloom 是**独立二进制**，用 DT_NEEDED 动态链接
#   libdroidloom_{surface_bridge,composer,composer_aidl,syncobj,task_control,denial_ipc}.dylib.so；
#   因此「bin 与 lib64 是否同一代编译」会表现为**加载期的 undefined symbol**，而不是运行期错位。
#   一代混装（bin=55, lib64=61）⇒ composer3 HAL 进程 exec 失败 ⇒ SurfaceFlinger 等 composer3
#   ⇒ 卡在 `Android boot phase`，且**没有日志**（Android 侧 HAL 启动失败不进 user journal）。
#
# 用法：
#   sh scripts/droidloom-symbol-matrix.sh --tree <A 树根> --tree <B 树根>
#   树根 = 含 usr/lib/droidloom/runtime/{bin,lib64} 的目录（例如 /tmp/droidloom-55/image、
#          ~/.cache/pi-tmp/dl61/pkg/image）
#   sh scripts/droidloom-symbol-matrix.sh --selftest   # 纯合成夹具，零设备
#
# 退出码：0 = 矩阵打印完成；1 = 用法/输入错误；2 = selftest 失败
# 判据纪律：只统计 `droidloom` 命名空间的 Rust 符号（v0 mangling），Android 平台符号
#   （libbinder_rs 等）由 cell 的 vendor/system 分区提供，不参与本矩阵。
set -eu

BINS="android.hardware.graphics.composer3-service.droidloom surfaceflinger servicemanager"

undef_droidloom() {  # $1 = elf ; 输出排序后的 undefined droidloom 符号
  nm -D --undefined-only "$1" 2>/dev/null | awk 'NF>1{print $2}' | grep droidloom | LC_ALL=C sort -u
}
defs_droidloom() {   # $1 = lib64 目录 ; 输出排序后的 defined droidloom 符号
  for f in "$1"/*.so; do nm -D --defined-only "$f" 2>/dev/null; done |
    awk 'NF>2{print $3}' | grep droidloom | LC_ALL=C sort -u
}

matrix() {  # $1,$2 = 两棵树根
  a=$1; b=$2
  for side in "$a:$(basename "$(dirname "$a")")" "$b:$(basename "$(dirname "$b")")"; do
    root=${side%%:*}; label=${side##*:}
    [ -d "$root/usr/lib/droidloom/runtime/bin" ] || { echo "缺 $root/usr/lib/droidloom/runtime/bin" >&2; exit 1; }
    [ -d "$root/usr/lib/droidloom/runtime/lib64" ] || { echo "缺 $root/usr/lib/droidloom/runtime/lib64" >&2; exit 1; }
  done
  defs_a=$(defs_droidloom "$a/usr/lib/droidloom/runtime/lib64")
  defs_b=$(defs_droidloom "$b/usr/lib/droidloom/runtime/lib64")
  # comm 需要可 seek 的普通文件（/dev/stdin 是管道 ⇒ comm 会静默算错），因此落临时件。
  t=$(mktemp -d)
  printf '%s\n' "$defs_a" | grep -v '^$' > "$t/da" || true
  printf '%s\n' "$defs_b" | grep -v '^$' > "$t/db" || true
  for root in "$a" "$b"; do
    label=$(echo "$root" | sed 's#.*/\([^/]*/[^/]*\)$#\1#')
    for bin in $BINS; do
      [ -f "$root/usr/lib/droidloom/runtime/bin/$bin" ] || continue
      u=$(undef_droidloom "$root/usr/lib/droidloom/runtime/bin/$bin")
      [ -n "$u" ] || continue
      printf '%s\n' "$u" | grep -v '^$' > "$t/u" || true
      ma=$(LC_ALL=C comm -23 "$t/u" "$t/da")
      mb=$(LC_ALL=C comm -23 "$t/u" "$t/db")
      na=$(printf '%s\n' "$ma" | grep -c . || true)
      nb=$(printf '%s\n' "$mb" | grep -c . || true)
      printf '%s :: %s\n  undef(droidloom)=%s  缺@%s=%s  缺@%s=%s\n' \
        "$label" "$bin" "$(printf '%s\n' "$u" | grep -c .)" \
        "$(basename "$a")" "$na" "$(basename "$b")" "$nb"
      [ "$na" -gt 0 ] && printf '%s\n' "$ma" | sed 's/^/    - /'
      [ "$nb" -gt 0 ] && printf '%s\n' "$mb" | sed 's/^/    - /'
    done
  done
  rm -rf "$t"
}

selftest() {
  d=$(mktemp -d); trap 'rm -rf "$d"' EXIT INT TERM
  for side in A B; do mkdir -p "$d/$side/usr/lib/droidloom/runtime/bin" "$d/$side/usr/lib/droidloom/runtime/lib64"; done
  # 合成夹具：bin 用 -shared 生成（shared 保留未解析的 undefined 符号，正是本工具要看的面），
  # 不依赖可执行文件链接器能否找到定义。
  printf 'void droidloom_sym_keep(void){}\n' > "$d/k.c"
  cc -shared -fPIC -o "$d/A/usr/lib/droidloom/runtime/lib64/libdroidloom_x.dylib.so" "$d/k.c" 2>/dev/null || {
    echo "SKIP: 无 cc，跳过 selftest"; return 0; }
  cp "$d/A/usr/lib/droidloom/runtime/lib64/libdroidloom_x.dylib.so" "$d/B/usr/lib/droidloom/runtime/lib64/"
  printf 'void droidloom_sym_keep(void); void fake_entry(void){droidloom_sym_keep();}\n' > "$d/m1.c"
  printf 'void droidloom_sym_keep(void); void droidloom_sym_new(void); void fake_entry(void){droidloom_sym_keep();droidloom_sym_new();}\n' > "$d/m2.c"
  cc -shared -fPIC -o "$d/A/usr/lib/droidloom/runtime/bin/android.hardware.graphics.composer3-service.droidloom" "$d/m1.c" 2>/dev/null || { echo 'SKIP: 无 cc'; return 0; }
  cc -shared -fPIC -o "$d/B/usr/lib/droidloom/runtime/bin/android.hardware.graphics.composer3-service.droidloom" "$d/m2.c" 2>/dev/null || { echo 'SKIP: 无 cc'; return 0; }
  out=$(matrix "$d/A" "$d/B")
  printf '%s\n' "$out"
  # 正例：B 的 bin 缺 droidloom_sym_new（两个 lib64 都没有）⇒ 必须点名
  printf '%s\n' "$out" | grep -q 'droidloom_sym_new' || { echo 'SELFTEST FAIL: 未点名 droidloom_sym_new'; return 2; }
  # 反例：droidloom_sym_keep 两侧都有 ⇒ 不许出现
  printf '%s\n' "$out" | grep -q 'droidloom_sym_keep' && { echo 'SELFTEST FAIL: 误报 droidloom_sym_keep'; return 2; }
  echo 'SELFTEST PASS'
}

case "${1:-}" in
  --selftest) selftest; exit $? ;;
  --tree)
    shift
    a=${1:?缺第一棵树}; shift
    [ "${1:-}" = --tree ] || { echo "用法：$0 --tree <A> --tree <B> | --selftest" >&2; exit 1; }
    shift; b=${1:?缺第二棵树}
    matrix "$a" "$b"
    ;;
  *) echo "用法：$0 --tree <A 树根> --tree <B 树根> | --selftest" >&2; exit 1 ;;
esac
