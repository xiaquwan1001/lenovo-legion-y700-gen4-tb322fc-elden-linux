#!/usr/bin/env bash
# atl-wrap-repro.sh — 重建「APK 里的 libgame.so 未解析符号 ⇄ bionic_translation wrap/导出表」的证据（2026-12-05，lane d）
#
# 它回答一个问题：ATL 上跑某枚 APK 时 `failed to link <lib>.so`（linker/linker.c:2929），
# 到底缺哪几个符号、这些符号归谁提供。
#
# 它做的事（全静态、不出窗、不跑 APK、不 ssh）：
#   1) 从 APK 里解出 lib/<abi>/libgame.so（或 --lib 指定的那一枚）
#   2) readelf -d 打印 DT_NEEDED（看它对哪些 lib 有硬依赖）
#   3) nm -D --undefined-only 打印它引用而自身不定义的符号（静态全集）
#   4) 把「谁可能提供」的符号表并起来：
#        · <prefix>/lib/x86_64-linux-gnu（ATL 的 libandroid / libc_bio / libpthread_bio / libdl_bio）
#        · <prefix>/lib/x86_64-linux-gnu/art（art 的 liblog / libandroidfw）
#        · 宿主 glibc/libm/libdl/libpthread/libEGL/libGLESv2/libstdc++/libgcc_s
#        · <prefix>/share/bionic_translation/cfg.d/* 的每个映射目标，若该文件真在前缀里
#          （linker/linker.c:1541-1547 只把 Android soname 换成映射目标，再由宿主 loader 找文件；
#           装了这类库却不计入提供方，会把「已经装好的库」误报成缺项）
#        · 上述 *_bio lib 里 `bionic_` 前缀的那一份（= bionic_translation 的 wrap 表本体：
#          取名字时只差一个前缀，linker/linker.c:1824 先查这套）
#   5) 差集 = 缺项，逐条打印；--check 在缺项为空时 rc=0、非空时 rc=1
#
# 为什么静态差集是对的判据：shim linker 的解析顺序是
#   bionic_<sym>(linker/linker.c:1824) → 已加载 lib 的 dynsym(apkenv__do_lookup)
#   → dlsym(RTLD_DEFAULT, <sym>)(:1828) → gl* 走 eglGetProcAddress(:1835)
# 前两条之外的都落在第 3 条上；所以「ATL 进程里能 dlsym 到」= 有人导出（ATL 库或宿主库）。
# gl*/egl* 这类扩展符号本脚本不判缺（它们由 eglGetProcAddress 兜底），只在输出里注明。
#
# 运行期交叉核对（真跑 APK，需要 vscreen profile，见 atl/runtime/scripts/atl-run.sh）：
#   ANDROID_LOG_TAGS='*:v' LINKER_PRINT_MISSING_SYMBOLS_AND_DIE=1 \
#     atl/runtime/scripts/atl-run.sh -p lob-render <apk>
#   然后 grep 'cannot locate symbol' <out>/<apk>/raw/atl.log
#   —— 注意 linker 的 PRINT_MISSING 模式每个重定位阶段只报第一枚（apkenv_reloc_library 里
#   `return 0`），所以运行期看到的是「第一枚」，静态差集才是全集。
#
# 用法：
#   atl/runtime/scripts/atl-wrap-repro.sh [选项]
#     -h, --help                本帮助（rc=0）
#     -a, --apk <apk>           APK 路径（默认 device/out/atl-20261204/src/atl_test_apks/ndk_sample_endless_tunnel.apk）
#         --abi <abi>           APK 内的 ABI 目录（默认 x86_64，与宿主同架构才可能被装载）
#     -l, --lib <名字>          库名（默认 libgame.so）
#     -p, --prefix <前缀>       ATL 前缀（默认 $HOME/.local/atl-wrap-20261205；缺省时退回 $HOME/.local/atl-20261204）
#     -o, --out <目录>          证据落盘目录（默认 device/out/atl-wrap-20261205/repro）
#     -x, --extra-provider <so> 额外算「提供方」的 .so（可重复；例：实验用的 libOpenSLES 桩）
#         --check               只判缺项：0 = 不缺；1 = 有缺项；2 = 环境不可用
#         --quiet               只打缺项，不打中间表
#
# 退出码：0 = 缺项为空（或 --help）；1 = 有缺项 / --check 判红；2 = 环境不可用（缺 unzip/nm/readelf/APK/lib）
set -uo pipefail

SELF=$(basename "$0")
REPO=$(cd "$(dirname "$0")/../../.." && pwd)
APK="$REPO/device/out/atl-20261204/src/atl_test_apks/ndk_sample_endless_tunnel.apk"
ABI=x86_64
LIBNAME=libgame.so
PREFIX=""
OUT="$REPO/device/out/atl-wrap-20261205/repro"
CHECK=0
QUIET=0
EXTRA=()

die_env() { echo "[$SELF] 环境不可用: $*" >&2; exit 2; }
log() { [ "$QUIET" = 1 ] || echo "[$SELF] $*"; }

while [ $# -gt 0 ]; do
	case "$1" in
		-h|--help) sed -n '2,44p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
		-a|--apk) APK="${2:?--apk 需要值}"; shift 2 ;;
		--abi) ABI="${2:?--abi 需要值}"; shift 2 ;;
		-l|--lib) LIBNAME="${2:?--lib 需要值}"; shift 2 ;;
		-p|--prefix) PREFIX="${2:?--prefix 需要值}"; shift 2 ;;
		-o|--out) OUT="${2:?--out 需要值}"; shift 2 ;;
		-x|--extra-provider) EXTRA+=("${2:?--extra-provider 需要值}"); shift 2 ;;
		--check) CHECK=1; QUIET=1; shift ;;
		--quiet) QUIET=1; shift ;;
		*) echo "usage: $SELF [--help] [--apk <apk>] [--abi <abi>] [--lib <name>] [--prefix <p>] [--out <d>] [--check] [--extra-provider <so>]" >&2; exit 2 ;;
	esac
done

for t in unzip nm readelf awk comm sort; do
	command -v "$t" >/dev/null || die_env "缺工具 $t"
done
[ -f "$APK" ] || die_env "APK 不存在: $APK"

if [ -z "$PREFIX" ]; then
	if [ -d "$HOME/.local/atl-wrap-20261205" ]; then
		PREFIX="$HOME/.local/atl-wrap-20261205"
	else
		PREFIX="$HOME/.local/atl-20261204"
	fi
fi
LIBDIR="$PREFIX/lib/x86_64-linux-gnu"
ARTLIB="$LIBDIR/art"
[ -d "$LIBDIR" ] || die_env "前缀里没有 $LIBDIR（-p 指定 ATL 前缀）"

mkdir -p "$OUT" || die_env "无法创建输出目录 $OUT"
export LC_ALL=C   # comm/sort 必须同一 collation

# ---- 1) 解库 ----
SO="$OUT/$LIBNAME"
unzip -p "$APK" "lib/$ABI/$LIBNAME" > "$SO" 2>/dev/null || die_env "APK 里没有 lib/$ABI/$LIBNAME"
[ -s "$SO" ] || die_env "解出来的 $SO 是空的"
log "lib = $SO（来自 $APK :: lib/$ABI/$LIBNAME，$(wc -c <"$SO") B）"

# ---- 2) DT_NEEDED ----
readelf -d "$SO" > "$OUT/readelf-d.txt" 2>/dev/null || die_env "readelf 跑不动 $SO"
grep -E '\(NEEDED\)' "$OUT/readelf-d.txt" | sed 's/.*\[\(.*\)\]/\1/' > "$OUT/needed.txt" || true
log "DT_NEEDED = $(tr '\n' ' ' < "$OUT/needed.txt")"

# ---- 3) 未定义符号 ----
# nm -D 的列形如 "<addr|U> <name>[@VERSION]"；只取第 2 列并剥 @VERSION。
nm -D --undefined-only "$SO" 2>/dev/null | awk 'NF>=2 {print $2}' | sed 's/@.*//' | sort -u > "$OUT/undefined.txt"
[ -s "$OUT/undefined.txt" ] || die_env "nm 没读出未定义符号: $SO"
log "未定义符号（静态全集）= $(wc -l <"$OUT/undefined.txt") 枚 → $OUT/undefined.txt"

# ---- 4) 提供方 ----
# cfg.d 的映射目标也算提供方（只在映射目标确实存在于前缀里时；见文件头 4 节）
CFG_LIBS=()
CFG_DIR="$PREFIX/share/bionic_translation/cfg.d"
if [ -d "$CFG_DIR" ]; then
	while read -r _to; do
		[ -n "$_to" ] || continue
		for _d in "$LIBDIR" "$PREFIX/lib"; do
			if [ -e "$_d/$_to" ]; then CFG_LIBS+=("$_d/$_to"); break; fi
		done
	done < <(awk '!/^[[:space:]]*#/ && NF>=2 {print $2}' "$CFG_DIR"/* 2>/dev/null | sort -u)
fi
[ ${#CFG_LIBS[@]} -eq 0 ] || log "cfg.d 映射目标（前缀内已有）计入提供方: ${CFG_LIBS[*]}"

: > "$OUT/providers.txt"
for l in "$LIBDIR"/libc_bio.so.0 "$LIBDIR"/libpthread_bio.so.0 "$LIBDIR"/libdl_bio.so.0 \
         "$LIBDIR"/libandroid.so.0 "$LIBDIR"/libstdc++_bio.so.0 \
         "$ARTLIB"/liblog.so "$ARTLIB"/libandroidfw.so \
         /usr/lib/x86_64-linux-gnu/libc.so.6 /usr/lib/x86_64-linux-gnu/libm.so.6 \
         /usr/lib/x86_64-linux-gnu/libdl.so.2 /usr/lib/x86_64-linux-gnu/libpthread.so.0 \
         /usr/lib/x86_64-linux-gnu/libEGL.so.1 /usr/lib/x86_64-linux-gnu/libGLESv2.so.2 \
         /usr/lib/x86_64-linux-gnu/libstdc++.so.6 /usr/lib/x86_64-linux-gnu/libgcc_s.so.1 \
         "${EXTRA[@]+"${EXTRA[@]}"}" "${CFG_LIBS[@]+"${CFG_LIBS[@]}"}"; do
	[ -e "$l" ] || { log "provider 缺文件（跳过）: $l"; continue; }
	echo "$l" >> "$OUT/providers.txt"
done
[ -s "$OUT/providers.txt" ] || die_env "一个提供方库都没找到"

while read -r l; do
	nm -D --defined-only "$l" 2>/dev/null | awk 'NF>=3 {print $3}' | sed 's/@.*//'
done < "$OUT/providers.txt" | sort -u > "$OUT/provided.txt"

# wrap 表本体 = *_bio lib 里 bionic_<name> 的那一套（linker/linker.c:1824 先查它）
for l in "$LIBDIR"/libc_bio.so.0 "$LIBDIR"/libpthread_bio.so.0 "$LIBDIR"/libdl_bio.so.0; do
	[ -e "$l" ] || continue
	nm -D --defined-only "$l" 2>/dev/null | awk 'NF>=3 {print $3}' | sed 's/@.*//; s/^bionic_//'
done | sort -u > "$OUT/provided_bionic.txt"

log "提供方 = $(wc -l <"$OUT/providers.txt") 个库 / $(wc -l <"$OUT/provided.txt") 个导出符号；wrap 表（bionic_ 去前缀）= $(wc -l <"$OUT/provided_bionic.txt") 枚"

# ---- 5) 差集 ----
comm -23 "$OUT/undefined.txt" "$OUT/provided.txt" | comm -23 - "$OUT/provided_bionic.txt" > "$OUT/missing.txt"

# gl*/egl* 走 eglGetProcAddress（linker/linker.c:1832-1838），不算缺
grep -E '^(gl|egl)' "$OUT/missing.txt" > "$OUT/missing-gl-extension.txt" || true
if [ -s "$OUT/missing-gl-extension.txt" ]; then
	grep -vE '^(gl|egl)' "$OUT/missing.txt" > "$OUT/missing.enforce.txt" || true
	mv "$OUT/missing.enforce.txt" "$OUT/missing.txt"
fi

if [ -s "$OUT/missing.txt" ]; then
	echo "== 缺项 = $(wc -l <"$OUT/missing.txt") 枚（前缀 $PREFIX）=="
	while read -r s; do
		case "$s" in
			SL_*|sl[A-Z]*) echo "  $s	# OpenSLES 面：cfg.d 把 libOpenSLES.so 映射到 libOpenSLES.so.1，但前缀里没有这个文件（atl/opensles-audio/scripts/atl-opensles-install.sh 装它）" ;;
			A*)            echo "  $s	# libandroid 面：看 $LIBDIR/libandroid.so.0 有没有导出（nm -D --defined-only）" ;;
			*)             echo "  $s" ;;
		esac
	done < "$OUT/missing.txt"
else
	echo "== 缺项 = 0（前缀 $PREFIX）=="
fi

# 可复现命令块（粘到别处也能跑）
{
	echo "# 复现本次结论："
	echo "unzip -p '$APK' lib/$ABI/$LIBNAME > /tmp/$LIBNAME"
	echo "nm -D --undefined-only /tmp/$LIBNAME | awk 'NF>=2{print \$2}' | sed 's/@.*//' | sort -u > /tmp/undef.txt"
	echo "# 提供方见 $OUT/providers.txt；wrap 表见 $OUT/provided_bionic.txt"
	echo "comm -23 /tmp/undef.txt $OUT/provided.txt | comm -23 - $OUT/provided_bionic.txt"
	echo "# 运行期交叉核对（每阶段只报第一枚）："
	echo "ANDROID_LOG_TAGS='*:v' LINKER_PRINT_MISSING_SYMBOLS_AND_DIE=1 ATL_PREFIX='$PREFIX' \\"
	echo "  $REPO/atl/runtime/scripts/atl-run.sh -p lob-render '$APK' && grep 'cannot locate symbol' <out>/<apk>/raw/atl.log"
} > "$OUT/repro-commands.sh"
log "证据目录 = $OUT（undefined.txt / provided*.txt / missing.txt / repro-commands.sh）"

if [ "$CHECK" = 1 ]; then
	[ -s "$OUT/missing.txt" ] && exit 1
	exit 0
fi
[ -s "$OUT/missing.txt" ] && exit 1
exit 0
