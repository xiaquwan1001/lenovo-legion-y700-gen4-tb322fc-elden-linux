#!/usr/bin/env bash
# atl-opensles-install.sh — 把上游现成的 libOpenSLES 装成 ATL 前缀里的一等件（T107 真墙①余项的收口，2026-12-06）
#
# 它解决的问题：`ndk_sample_endless_tunnel` 的 `libgame.so` 缺 7 枚 OpenSLES 符号
# （`slCreateEngine` + 6×`SL_IID_*`），而 ATL 前缀里没有 `libOpenSLES.so.1`——
# `share/bionic_translation/cfg.d/bionic_translation.cfg:8` 只做名字映射（`libOpenSLES.so → libOpenSLES.so.1`），
# 没人把被映射的那个文件装进去（linker/linker.c:1541-1547 换完名字就交给宿主 loader，找不到就 `cannot locate symbol`）。
# 上游本来就有实现 = ATL 树里 `src/libopensles-standalone` 子项目（ATL `doc/Build.md:84` 的可选依赖），
# 已单独自编在 `~/.local/atl-opensles-20261205`（见 atl/reports/atl-opensles-standalone-20261205.md）。
#
# 本脚本只做「装 + 判」，不编、不碰设备、不碰 :0：
#   · 校验源 `.so` 的 SONAME 与 7 枚符号**齐了才装**（缺符号就拒，不装半个库）；
#   · 按 ELF 惯例落 `libOpenSLES.so.1.0.1` + 两条软链（`.so.1` = 宿主 loader 要的名字，`.so` = 链接期名字）；
#   · `--check` 判据 = 文件在 + SONAME 对 + 7 枚符号在 + cfg.d 映射行在（rc 0/1/2）。
#   · 装好后**不需要 LD_PRELOAD、不需要沙箱特例**：前缀 libdir 已在 ATL 的 LD_LIBRARY_PATH 里
#     （atl/runtime/scripts/atl-run.sh:97-98），linker 换完名字宿主 loader 就能找到。
#
# 用法：
#   atl/opensles-audio/scripts/atl-opensles-install.sh --prefix DIR [--lib SO] [--clone-from BASE] [--dry-run]
#   atl/opensles-audio/scripts/atl-opensles-install.sh --prefix DIR --check
#   atl/opensles-audio/scripts/atl-opensles-install.sh --self-test
# 选项：
#   -p, --prefix DIR     目标 ATL 前缀（含 bin/android-translation-layer 的那一层）
#   -l, --lib SO         源库（默认 $HOME/.local/atl-opensles-20261205/lib/x86_64-linux-gnu/libOpenSLES.so.1.0.1）
#       --clone-from BASE  前缀不存在时先 `cp -a --reflink=auto BASE DIR`（用于每轮开新前缀的惯例）
#       --check          只判不装
#       --dry-run        打印将执行的动作，不落盘
#       --self-test      离线自检（不建窗、不跑 APK、不碰真实前缀）
# 退出码：0 = 装好/判据为真；1 = 判据为假或源库不合格；2 = 环境不可用（缺工具/前缀/源库）
set -uo pipefail

SELF="$(basename "$0")"
REPO_ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
PREFIX=""
SRC_LIB="${ATL_OPENSLES_LIB:-$HOME/.local/atl-opensles-20261205/lib/x86_64-linux-gnu/libOpenSLES.so.1.0.1}"
CLONE_FROM=""
MODE=install
DRY_RUN=0

# 这 7 枚 = `libgame.so` 的静态差集全集（判据命令：atl/runtime/scripts/atl-wrap-repro.sh --check）。
# 少一枚库就装不进去，多一枚不算错（上游导出 50 枚 SL 面符号）。
REQUIRED=(slCreateEngine SL_IID_BUFFERQUEUE SL_IID_EFFECTSEND SL_IID_ENGINE
          SL_IID_ENVIRONMENTALREVERB SL_IID_PLAY SL_IID_VOLUME)
SONAME_WANT=libOpenSLES.so.1
CFG_LINE_RE='^[[:space:]]*libOpenSLES\.so[[:space:]]+libOpenSLES\.so\.1([[:space:]]|$)'

die_env() { echo "[$SELF] 环境不可用: $*" >&2; exit 2; }
log() { echo "[$SELF] $*"; }

usage() { sed -n '2,40p' "$0" | sed 's/^# \{0,1\}//'; }

libdir_of() { printf '%s/lib/x86_64-linux-gnu' "$1"; }
cfgdir_of() { printf '%s/share/bionic_translation/cfg.d' "$1"; }

# check_prefix DIR → 0/1，逐条打印判据
check_prefix() {
	local p="$1" d; d="$(libdir_of "$p")"
	local so="$d/$SONAME_WANT" rc=0
	if [ ! -e "$so" ]; then
		echo "  MISS 文件: $so 不存在（cfg.d 映射了 libOpenSLES.so → $SONAME_WANT，但没人装）"
		return 1
	fi
	echo "  OK   文件: $(stat -Lc '%s B  %y' "$so" | cut -c1-30) → $(readlink -f "$so")"
	local soname; soname="$(readelf -d "$so" 2>/dev/null | sed -n 's/.*(SONAME).*\[\(.*\)\]/\1/p')"
	if [ "$soname" = "$SONAME_WANT" ]; then
		echo "  OK   SONAME: $soname"
	else
		echo "  MISS SONAME: 期望 $SONAME_WANT / 实际 '${soname:-<无>}'"; rc=1
	fi
	local exports; exports="$(nm -D --defined-only "$so" 2>/dev/null | awk 'NF>=3{print $3}' | sed 's/@.*//' | sort -u)"
	local miss=() s
	for s in "${REQUIRED[@]}"; do
		printf '%s\n' "$exports" | grep -qx -- "$s" || miss+=("$s")
	done
	if [ ${#miss[@]} -eq 0 ]; then
		echo "  OK   符号: 7/7（${REQUIRED[*]}）"
	else
		echo "  MISS 符号 ${#miss[@]}/7: ${miss[*]}"; rc=1
	fi
	local cfg; cfg="$(cfgdir_of "$p")"
	if [ -d "$cfg" ] && cat "$cfg"/* 2>/dev/null | grep -qE "$CFG_LINE_RE"; then
		echo "  OK   cfg.d: $(grep -lE "$CFG_LINE_RE" "$cfg"/* 2>/dev/null | head -1) 里有 libOpenSLES.so → $SONAME_WANT"
	else
		echo "  MISS cfg.d: $cfg 里没有 'libOpenSLES.so $SONAME_WANT' 映射（bionic_translation 不会去加载它）"; rc=1
	fi
	return "$rc"
}

do_install() {
	local p="$1" d; d="$(libdir_of "$p")"
	[ -f "$SRC_LIB" ] || die_env "源库不存在: $SRC_LIB（先编 ATL 的 libopensles-standalone，见 atl/reports/atl-opensles-standalone-20261205.md）"
	# 纯路径存在性检查，不启动任何程序 ⇒ 不是建窗命令
	[ -f "$p/bin/android-translation-layer" ] || log "警告: $p 里没有 bin/android-translation-layer（不像 ATL 前缀，继续）"  # display-leak-ok: 仅 `-f` 路径判断，不 exec 任何 GUI
	# 源库不合格就不装半个库：先按前缀判据里同样的三项查一遍源
	local soname; soname="$(readelf -d "$SRC_LIB" | sed -n 's/.*(SONAME).*\[\(.*\)\]/\1/p')"
	[ "$soname" = "$SONAME_WANT" ] || { log "源库 SONAME 是 '${soname:-<无>}'，期望 $SONAME_WANT ⇒ 拒装"; return 1; }
	local exports miss=() s
	exports="$(nm -D --defined-only "$SRC_LIB" | awk 'NF>=3{print $3}' | sed 's/@.*//' | sort -u)"
	for s in "${REQUIRED[@]}"; do printf '%s\n' "$exports" | grep -qx -- "$s" || miss+=("$s"); done
	[ ${#miss[@]} -eq 0 ] || { log "源库缺符号 ${miss[*]} ⇒ 拒装"; return 1; }

	log "装: $SRC_LIB → $d/$SONAME_WANT.0.1（+ 软链 $SONAME_WANT / libOpenSLES.so）"
	if [ "$DRY_RUN" = 1 ]; then log "dry-run，未落盘"; return 0; fi
	mkdir -p "$d" || return 1
	install -m 0755 "$SRC_LIB" "$d/$SONAME_WANT.0.1" || return 1
	ln -sfn "$SONAME_WANT.0.1" "$d/$SONAME_WANT" || return 1
	ln -sfn "$SONAME_WANT" "$d/libOpenSLES.so" || return 1
	return 0
}

self_test() {
	local t; t="$(mktemp -d /tmp/atl-opensles-install.XXXXXX)" || die_env "mktemp 失败"
	trap 'rm -rf "$t"' EXIT
	local pass=0 fail=0
	expect() { # expect <名字> <期望 rc> <命令...>
		local name="$1" want="$2"; shift 2
		local out rc; out="$("$@" 2>&1)"; rc=$?
		if [ "$rc" -eq "$want" ]; then pass=$((pass+1)); echo "PASS  $name (rc=$rc)"
		else fail=$((fail+1)); echo "FAIL  $name (rc=$rc, 期望 $want)"; printf '%s\n' "$out" | sed 's/^/      /'; fi
	}
	# 夹具前缀：只造 check 要看的两处（libdir / cfg.d）
	mk() { mkdir -p "$t/$1/lib/x86_64-linux-gnu" "$t/$1/share/bionic_translation/cfg.d"
		printf '# fixture\nlibOpenSLES.so      libOpenSLES.so.1\n' > "$t/$1/share/bionic_translation/cfg.d/bionic_translation.cfg"; }
	mk empty                                           # S1 NEG：没有库文件
	mk real; cp "$SRC_LIB" "$t/real/lib/x86_64-linux-gnu/libOpenSLES.so.1"   # S2 POS：真库
	mk junk; : > "$t/junk/lib/x86_64-linux-gnu/libOpenSLES.so.1"              # S3 NEG：空文件
	mk nocfg; rm -f "$t/nocfg/share/bionic_translation/cfg.d/bionic_translation.cfg"  # S4 NEG：无映射
	mk toinstall                                       # S5：装进去后才为真

	expect "S1 NEG 无库文件 ⇒ 判假"  1 bash "$0" -p "$t/empty" --check
	expect "S2 POS 真库 ⇒ 判真"      0 bash "$0" -p "$t/real" --check
	expect "S3 NEG 空文件 ⇒ 判假"    1 bash "$0" -p "$t/junk" --check
	expect "S4 NEG 无 cfg 映射 ⇒ 判假" 1 bash "$0" -p "$t/nocfg" --check

	if [ -f "$SRC_LIB" ]; then
		expect "S5 POS 安装 ⇒ rc=0"    0 bash "$0" -p "$t/toinstall" -l "$SRC_LIB"
		expect "S6 POS 装后 --check"   0 bash "$0" -p "$t/toinstall" --check
		# S7 NEG：装完删掉软链 ⇒ 判假（证明判据看的是宿主 loader 要的那个名字，不是「目录里有个文件」）
		rm -f "$t/toinstall/lib/x86_64-linux-gnu/libOpenSLES.so.1"
		expect "S7 NEG 缺 .so.1 软链 ⇒ 判假" 1 bash "$0" -p "$t/toinstall" --check
	else
		echo "SKIP  S5-S7（源库不在: $SRC_LIB）"
	fi

	echo "== self-test: PASS=$pass FAIL=$fail =="
	[ "$fail" -eq 0 ]
}

while [ $# -gt 0 ]; do
	case "$1" in
		-h|--help) usage; exit 0 ;;
		-p|--prefix) PREFIX="${2:?--prefix 需要值}"; shift 2 ;;
		-l|--lib) SRC_LIB="${2:?--lib 需要值}"; shift 2 ;;
		--clone-from) CLONE_FROM="${2:?--clone-from 需要值}"; shift 2 ;;
		--check) MODE=check; shift ;;
		--self-test) MODE=selftest; shift ;;
		--dry-run) DRY_RUN=1; shift ;;
		*) echo "usage: $SELF [--help] [--self-test] [-p DIR] [-l SO] [--clone-from BASE] [--check] [--dry-run]" >&2; exit 2 ;;
	esac
done

for t in readelf nm awk grep; do command -v "$t" >/dev/null || die_env "缺工具 $t"; done
[ "$MODE" = selftest ] && { self_test; exit $?; }
[ -n "$PREFIX" ] || die_env "缺 --prefix（或用 --self-test）"

if [ -n "$CLONE_FROM" ] && [ ! -d "$PREFIX" ]; then
	[ -d "$CLONE_FROM" ] || die_env "--clone-from 的基前缀不存在: $CLONE_FROM"
	log "克隆前缀: $CLONE_FROM → $PREFIX"
	[ "$DRY_RUN" = 1 ] || cp -a --reflink=auto "$CLONE_FROM" "$PREFIX" || die_env "cp -a 失败"
fi

if [ "$MODE" = check ]; then
	echo "== libOpenSLES 判据（前缀 $PREFIX）=="
	check_prefix "$PREFIX" || exit 1
	echo "== 判据为真 =="
	exit 0
fi

do_install "$PREFIX" || exit 1
echo "== 装后自判（前缀 $PREFIX）=="
check_prefix "$PREFIX" || exit 1
echo "== 判据为真 =="
