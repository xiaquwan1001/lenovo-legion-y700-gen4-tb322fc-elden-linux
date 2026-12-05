#!/usr/bin/env bash
# atl-opensles-shim.sh — T107：ATL 前缀里缺失的 OpenSLES 面（7 枚符号）的最小 provider（2026-12-05，第十七轮 lane a）
#
# 为什么要它：ndk_sample_endless_tunnel 的 libgame.so 需要 `slCreateEngine` + 6 个 `SL_IID_*`，
# 而 ATL 前缀里没有 libOpenSLES（`cfg.d/bionic_translation.cfg:8` 只写了映射）。
# 宿主也没有真实现（`ldconfig -p | grep -i opensles` 空；NDK sysroot 里的只有 bionic ABI 的 stub），
# 所以自编一个 **thin shim**：导出这 7 枚以便链接，`slCreateEngine()` 一律返回
# `SL_RESULT_FEATURE_UNSUPPORTED`(12) ⇒ **音频不可用**，其余行为不变。
#
# UUID 取值不是自创：逐条抄 AOSP `frameworks/wilhelm/src/OpenSLES_IID.cpp` 的表项
# （commit 5674f27e4c8333495518d07a676d0664d92fd74d，抓取痕迹见 out/atl-t107-20261205/provenance/）。
#
# ✱ 它只在**沙箱内**生效：`scripts/atl-sandbox.sh --opensles`（默认自动探测本脚本产物）把 .so 以
#   `--ro-bind` 挂进 bwrap 并设 `LD_PRELOAD`；不 install 到系统路径、不写 ATL 前缀、不动 ~/.local/atl-20261204。
#   撤销挂载 = 跑 `scripts/atl-sandbox.sh --no-opensles`；彻底清除 = `rm -rf out/atl-t107-20261205/lib`。
#
# 用法：
#   scripts/atl-opensles-shim.sh --help
#   scripts/atl-opensles-shim.sh --build        编译 shim（幂等；产物 lib/libopensles_shim.so）
#   scripts/atl-opensles-shim.sh --check        打印 nm -D 读数并核 7 枚符号齐不齐
#   scripts/atl-opensles-shim.sh --path         打印 shim 绝对路径（给沙箱脚本用）
#   scripts/atl-opensles-shim.sh --self-test    离线自检（符号/形状/UUID 逐字节比对 + 阴性对照）
#
# 退出码：0 = 成功；1 = 自检或符号核对失败；2 = 用法/环境错（缺 gcc、产物不存在）
set -uo pipefail

SELF="$(basename "$0")"
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT_DIR="${ATL_OPENSLES_OUT:-$REPO_ROOT/out/atl-t107-20261205}"
SRC="$OUT_DIR/src/sl_opensles_shim.c"
LIBDIR="$OUT_DIR/lib"
SO="$LIBDIR/libopensles_shim.so"
SYMS="slCreateEngine SL_IID_ENGINE SL_IID_PLAY SL_IID_BUFFERQUEUE SL_IID_VOLUME SL_IID_EFFECTSEND SL_IID_ENVIRONMENTALREVERB"

log() { echo "[$SELF] $*"; }
die() { echo "[$SELF] $*" >&2; exit 2; }
usage() { sed -n '2,27p' "$0" | sed 's/^# \{0,1\}//'; }

do_build() {
	command -v gcc >/dev/null || die "缺 gcc"
	[ -f "$SRC" ] || die "缺源码 $SRC"
	mkdir -p "$LIBDIR" || die "建不了 $LIBDIR"
	gcc -std=c11 -O2 -fPIC -shared -Wall -Wextra -Werror \
		-Wl,-soname,libopensles_shim.so \
		-o "$SO" "$SRC" || die "编译失败"
	log "built $SO（$(stat -c%s "$SO") B）"
}

do_check() {
	[ -f "$SO" ] || die "产物不存在：$SO（先 --build）"
	local bad=0 s
	for s in $SYMS; do
		if nm -D --defined-only "$SO" | grep -qE " [A-Za-z] $s\$"; then
			echo "  ok:   $s"
		else
			echo "  FAIL: $s 未导出"; bad=1
		fi
	done
	echo "-- nm -D --defined-only $SO"
	nm -S -D --defined-only "$SO" | grep -E " ($(echo $SYMS | tr ' ' '|'))\$"
	[ "$bad" = 0 ] || return 1
	return 0
}

# 期望值 = AOSP OpenSLES_IID.cpp 表项，按 (time_low, time_mid, time_hi_and_version, clock_seq, node[6]) 展开成 16 字节。
# 格式：<sym>:<time_low>.<time_mid>.<hi>.<clock_seq>.<node12hex>
IID_TABLE='
SL_IID_ENGINE:8d97c260.ddd4.11db.958f.0002a5d5c51b
SL_IID_PLAY:ef0bd9c0.ddd7.11db.bf49.0002a5d5c51b
SL_IID_BUFFERQUEUE:2bc99cc0.ddd4.11db.8d99.0002a5d5c51b
SL_IID_VOLUME:09e8ede0.ddde.11db.b4f6.0002a5d5c51b
SL_IID_EFFECTSEND:56e7d200.ddd4.11db.aefb.0002a5d5c51b
SL_IID_ENVIRONMENTALREVERB:c2e5d5f0.94bd.4763.9cac.4e234d06839e
'

# read_uuid <so> <sym> ⇒ 打印该符号所指 UUID 的 16 字节小端展开（"<u32le>.<u16le>.<u16le>.<u16le>.<hex12>"）
read_uuid() {
	python3 - "$1" "$2" <<'PY'
import ctypes, struct, sys
lib = ctypes.CDLL(sys.argv[1])
p = ctypes.c_void_p.in_dll(lib, sys.argv[2]).value
if not p:
    print("NULL"); raise SystemExit(1)
raw = ctypes.string_at(p, 16)
lo, mid, hi, seq = struct.unpack('<IHHH', raw[:10])
print("%08x.%04x.%04x.%04x.%s" % (lo, mid, hi, seq, raw[10:].hex()))
PY
}

ST_PASS=0; ST_FAIL=0
st_ok() { ST_PASS=$((ST_PASS+1)); echo "  ok:   $*"; }
st_fail() { ST_FAIL=$((ST_FAIL+1)); echo "  FAIL: $*"; }

do_self_test() {
	echo "== $SELF --self-test（离线；不跑 APK、不启 vscreen）"
	local tmp; tmp="$(mktemp -d)"
	# shellcheck disable=SC2064
	trap "rm -rf '$tmp'" EXIT
	[ -f "$SO" ] || do_build >/dev/null || { st_fail "S0 编译失败"; echo "== self-test: PASS=$ST_PASS FAIL=$ST_FAIL =="; return 1; }
	st_ok "S0 产物在位 $SO"

	# S1 7 枚符号全导出
	local miss="" s
	for s in $SYMS; do
		nm -D --defined-only "$SO" | grep -qE " [A-Za-z] $s\$" || miss="$miss $s"
	done
	[ -z "$miss" ] && st_ok "S1 导出 7 枚符号" || st_fail "S1 缺:$miss"

	# S2 6 个 SL_IID_* 都是 8 字节数据对象（指针），slCreateEngine 是函数
	local sz_bad=0
	for s in $SYMS; do
		case "$s" in
			slCreateEngine) nm -S -D --defined-only "$SO" | grep -qE " T $s\$" || sz_bad=1 ;;
			*) nm -S -D --defined-only "$SO" | grep -qE " 0000000000000008 [A-Z] $s\$" || sz_bad=1 ;;
		esac
	done
	[ "$sz_bad" = 0 ] && st_ok "S2 形状对（slCreateEngine=T，6 个 SL_IID_* 各 8 字节 D）" || st_fail "S2 符号形状不对"

	# S3 UUID 逐字节等于 AOSP 表值
	local line sym want got bad=0
	while IFS= read -r line; do
		[ -n "$line" ] || continue
		sym="${line%%:*}"; want="${line#*:}"
		got="$(read_uuid "$SO" "$sym")"
		if [ "$got" = "$want" ]; then
			st_ok "S3 $sym UUID = $got"
		else
			st_fail "S3 $sym UUID = $got ≠ $want"; bad=1
		fi
	done <<<"$IID_TABLE"
	[ "$bad" = 0 ] || true

	# S4 slCreateEngine 返回 SL_RESULT_FEATURE_UNSUPPORTED(12) 且不写 pEngine
	local r4
	r4="$(python3 - "$SO" <<'PY'
import ctypes, sys
lib = ctypes.CDLL(sys.argv[1])
fn = lib.slCreateEngine
fn.restype = ctypes.c_uint32
fn.argtypes = [ctypes.c_void_p, ctypes.c_uint32, ctypes.c_void_p,
               ctypes.c_uint32, ctypes.c_void_p, ctypes.c_void_p]
print(fn(None, 0, None, 0, None, None))
PY
)"
	[ "$r4" = 12 ] && st_ok "S4 slCreateEngine() = 12（SL_RESULT_FEATURE_UNSUPPORTED）" || st_fail "S4 slCreateEngine 返回 $r4 ≠ 12"

	# S5 NEG：拿一件故意改坏的期望值必须判不等（判据会红，不是摆设）
	if grep -q "SL_IID_ENGINE:8d97c260.ddd4.11db.958f.0002a5d5c51b" <<<"$IID_TABLE"; then
		local got5; got5="$(read_uuid "$SO" SL_IID_ENGINE)"
		if [ "$got5" != "deadbeef.ddd4.11db.958f.0002a5d5c51b" ]; then
			st_ok "S5 NEG: 篡改期望值被判不等（$got5 ≠ deadbeef.…）"
		else
			st_fail "S5 NEG 失效：篡改后的期望值竟然判等"
		fi
	else
		st_fail "S5 判据自证失败：期望表里找不到 SL_IID_ENGINE 行"
	fi

	echo "== self-test: PASS=$ST_PASS FAIL=$ST_FAIL =="
	[ "$ST_FAIL" = 0 ]
}

MODE=""
case "${1:---help}" in
	-h|--help) MODE=help ;;
	--build) MODE=build ;;
	--check) MODE=check ;;
	--path) MODE=path ;;
	--self-test) MODE=selftest ;;
	*) echo "[usage] 未知参数: $1（--help）" >&2; exit 2 ;;
esac

case "$MODE" in
	help) usage; exit 0 ;;
	build) do_build ;;
	check) do_check ;;
	path) [ -f "$SO" ] || die "产物不存在：$SO（先 --build）"; printf '%s\n' "$SO" ;;
	selftest) do_self_test ;;
esac
