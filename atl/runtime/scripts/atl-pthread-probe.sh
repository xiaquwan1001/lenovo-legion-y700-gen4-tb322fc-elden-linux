#!/usr/bin/env bash
# atl-pthread-probe.sh — ATL 残留 `fault addr 0xd8` 的复现夹具（2026-12-05，第二十一轮 lane b）
#
# 现场（device/out/atl-t110-20261205/final2/sample_unity_app/raw/atl.log）：
#   signal 11 (SIGSEGV), code 1 (SEGV_MAPERR), fault addr 0xd8
#   #00 pc 0x3d71  ~/.local/atl-20261205-patched/lib/x86_64-linux-gnu/libpthread_bio.so.0
#                  (bionic_pthread_mutex_lock+64)
#   寄存器 rbx=0x8 rdi=0xd8 rax=0xd8 r14=0xd8
# 定因（两处只读证据合起来）：
#   · libpthread_bio.so.0 @0x3d6d..0x3d71 = `mov -0x8(%rbp),%rax; mov (%rax),%rax`
#     ⇒ 读 mutex->glibc（bionic_mutex_t 的 union 首字），mutex=0xd8 ⇒ 读 0xd8 崩
#     addr2line 0x3d71 = pthread_wrapper/libpthread.c:501（`INIT_IF_NOT_MAPPED` ⇒ `IS_MAPPED` ⇒ `x->glibc`）
#   · libunity.so（stripped）0x593c7e `lea 0xd0(%rdi),%r14` ⇒ 锁在 obj+0xd0；0x58fc64 `add $0x8,%rdi`
#     ⇒ 记录 +0x28 的指针为 NULL 时 mutex = NULL+0x8+0xd0 = 0xd8（崩溃时 rbx=0x8 正是该 obj）
# 本夹具把「真库 + null 派生指针」拆成 4 个最小模式，用真 SIGSEGV/SIGABRT 的 si_addr/pc 判：
#   d8     复现 Unity 形状 → 期待 SIGNAL 11 si_addr=0xd8 / off=64（与 tombstone 同值）
#   null   正好传 NULL   → 期待被 assert(mutex) 拦住（SIGABRT）⇒ 说明 shim 只挡得住「正好是 0」
#   uninit 清零 40B 静态初始化形状 → 期待 lock/unlock=0（shim 的 mmap 初始化路径正常）
#   valid  init/trylock/unlock/lock/unlock → 期待全 0（正常路径不受影响）
#
# 用法：
#   atl/runtime/scripts/atl-pthread-probe.sh --help
#   atl/runtime/scripts/atl-pthread-probe.sh --probe [d8|null|uninit|valid|all]
#   atl/runtime/scripts/atl-pthread-probe.sh --self-test      离线自检（不 dlopen、不启 vscreen；含 NEG）
#
# 环境：ATL_PREFIX（默认 ~/.local/atl-20261205-patched，**只读**）/ ATL_PTHREAD_OUT（默认 device/out/atl-t111-20261205）
# 产物：<out>/src/pthread_0xd8_probe.c、<out>/bin/pthread_0xd8_probe、<out>/evidence/<mode>.txt
# 退出码：0 = 判据成立；1 = 判据不成立；2 = 用法/环境错（缺 gcc、dlopen 失败、前缀不在）。
set -uo pipefail

SELF="$(basename "$0")"
REPO_ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
OUT="${ATL_PTHREAD_OUT:-$REPO_ROOT/device/out/atl-t111-20261205}"
SRC="$OUT/src/pthread_0xd8_probe.c"
BIN="$OUT/bin"
PROBE="$BIN/pthread_0xd8_probe"
EVID="$OUT/evidence"
ATL_PREFIX="${ATL_PREFIX:-$HOME/.local/atl-20261205-patched}"; export ATL_PREFIX

log() { echo "[$SELF] $*"; }
die_env() { echo "[env-unavailable] $*" >&2; exit 2; }
usage() { sed -n '2,/^set -uo pipefail$/p' "$0" | sed '$d' | sed 's/^# \{0,1\}//'; }

build_probe() {
	[ -f "$SRC" ] || die_env "缺桩源码 $SRC"
	command -v gcc >/dev/null || die_env "缺 gcc（桩要现编，不装包）"
	[ -f "$ATL_PREFIX/lib/x86_64-linux-gnu/libpthread_bio.so.0" ] \
		|| die_env "缺 $ATL_PREFIX/lib/x86_64-linux-gnu/libpthread_bio.so.0（前缀只读；换 ATL_PREFIX）"
	mkdir -p "$BIN" || die_env "建不了 $BIN"
	if [ ! -x "$PROBE" ] || [ "$SRC" -nt "$PROBE" ]; then
		gcc -O2 -g -Wall -Wextra -o "$PROBE" "$SRC" -ldl || die_env "桩编译失败"
	fi
}

# 判据（--self-test 用同一函数跑合成样本，NEG 才有牙）
#   d8：必须 SIGSEGV、si_addr 正好 0xd8、pc 偏移正好 64（= tombstone 的 bionic_pthread_mutex_lock+64）
pthread_verdict() { # $1 = 输出文件 $2 = 模式；stdout = ok|bad:<原因>
	local f=$1 mode=$2
	[ -s "$f" ] || { echo "bad:空输出"; return 0; }
	case "$mode" in
		d8)
			grep -q 'SIGNAL 11 si_addr=0xd8 sym=bionic_pthread_mutex_lock off=64' "$f" && { echo ok; return 0; }
			if grep -q 'SIGNAL 11' "$f"; then
				echo "bad:崩了但 si_addr 不是 0xd8 或 pc 偏移不是 64"
			elif grep -q 'SIGNAL' "$f"; then
				echo "bad:信号不是 SIGSEGV"
			else
				echo "bad:没崩（预期 SIGSEGV si_addr=0xd8）"
			fi ;;
		null)
			grep -q 'SIGNAL 6 sym=bionic_pthread_mutex_lock stage=assert' "$f" && { echo ok; return 0; }
			grep -q 'SIGNAL 11' "$f" && { echo "bad:null 竟然没被 assert 拦住（SIGSEGV）"; return 0; }
			echo "bad:没有 assert 读数（预期 SIGABRT）" ;;
		uninit)
			grep -q 'mode=uninit lock=0 unlock=0' "$f" && { echo ok; return 0; }
			echo "bad:清零 bionic_mutex_t 的 lock/unlock 不是 0/0" ;;
		valid)
			grep -q 'mode=valid init=0 trylock=0 unlock=0 lock=0 unlock=0' "$f" && { echo ok; return 0; }
			echo "bad:init/trylock/unlock/lock 有非 0" ;;
		*) echo "bad:未知模式 $mode" ;;
	esac
}

probe_one() { # $1 = 模式
	local mode=$1 txt="$EVID/$1.txt" v
	mkdir -p "$EVID"
	timeout -k 5 30 "$PROBE" --mode "$mode" >"$txt" 2>&1
	# 崩掉的模式 rc 是 139/134，属预期：只认判据，不看 rc
	v="$(pthread_verdict "$txt" "$mode")"
	log "probe $mode → $v（$txt）"
	[ "$v" = ok ]
}

do_probe() {
	local which="${1:-all}" rc=0 m
	build_probe
	case "$which" in
		all) for m in d8 null uninit valid; do probe_one "$m" || rc=1; done ;;
		d8|null|uninit|valid) probe_one "$which" || rc=1 ;;
		*) die_env "未知 probe 模式 $which（d8|null|uninit|valid|all）" ;;
	esac
	return "$rc"
}

# ---------- 离线自检 ----------
ST_PASS=0; ST_FAIL=0
st_ok() { ST_PASS=$((ST_PASS + 1)); echo "  ok:   $*"; }
st_fail() { ST_FAIL=$((ST_FAIL + 1)); echo "  FAIL: $*"; }

do_self_test() {
	echo "== $SELF --self-test（离线；不 dlopen、不启 vscreen）"
	local tmp; tmp="$(mktemp -d)"
	# shellcheck disable=SC2064
	trap "rm -rf '$tmp'" EXIT

	# S1 接口自证：--help 列三条动作；未知参数 rc=2
	if bash "$0" --help >"$tmp/help.txt" 2>&1 \
	   && grep -q -- '--probe' "$tmp/help.txt" && grep -q -- '--self-test' "$tmp/help.txt"; then
		st_ok "S1 --help 列出 --probe/--self-test"
	else
		st_fail "S1 --help 契约不全"
	fi
	bash "$0" --definitely-not-an-option >/dev/null 2>&1; local rc=$?
	[ "$rc" = 2 ] && st_ok "S1 未知参数 rc=2" || st_fail "S1 未知参数 rc=$rc（不是 2）"

	# S2 阳性样本：四种模式的合格读数必须判 ok
	printf '[probe] lib=/x/libpthread_bio.so.0 lock_fn=0x7f00d31\n[probe] mode=d8 mutex=0xd8（NULL+0x8+0xd0）\nSIGNAL 11 si_addr=0xd8 sym=bionic_pthread_mutex_lock off=64 rip=0x7f00d71 rdi=0xd8\n' >"$tmp/d8-ok.txt"
	[ "$(pthread_verdict "$tmp/d8-ok.txt" d8)" = ok ] && st_ok "S2 d8 阳性（0xd8/+64）→ ok" || st_fail "S2 d8 阳性被判错"
	printf "pthread_probe: ../pthread_wrapper/libpthread.c:500: bionic_pthread_mutex_lock: Assertion \`mutex' failed.\nSIGNAL 6 sym=bionic_pthread_mutex_lock stage=assert(mutex)\n" >"$tmp/null-ok.txt"
	[ "$(pthread_verdict "$tmp/null-ok.txt" null)" = ok ] && st_ok "S2 null 对照被 assert 拦住 → ok" || st_fail "S2 null 对照被判错"
	printf '[probe] mode=uninit lock=0 unlock=0\n' >"$tmp/uninit-ok.txt"
	[ "$(pthread_verdict "$tmp/uninit-ok.txt" uninit)" = ok ] && st_ok "S2 uninit 静态初始化形状 → ok" || st_fail "S2 uninit 被判错"
	printf '[probe] mode=valid init=0 trylock=0 unlock=0 lock=0 unlock=0\n' >"$tmp/valid-ok.txt"
	[ "$(pthread_verdict "$tmp/valid-ok.txt" valid)" = ok ] && st_ok "S2 valid 正常路径 → ok" || st_fail "S2 valid 被判错"

	# S3 NEG：换 fault addr / 换 pc 偏移 / 没崩 / 信号不是 11 都必须红
	printf 'SIGNAL 11 si_addr=0x968 sym=bionic_pthread_mutex_lock off=64 rip=0x1\n' >"$tmp/d8-badaddr.txt"
	case "$(pthread_verdict "$tmp/d8-badaddr.txt" d8)" in bad:*) st_ok "S3 NEG fault addr 不是 0xd8 → 红" ;; *) st_fail "S3 NEG1 失效" ;; esac
	printf 'SIGNAL 11 si_addr=0xd8 sym=bionic_pthread_mutex_lock off=96 rip=0x1\n' >"$tmp/d8-badoff.txt"
	case "$(pthread_verdict "$tmp/d8-badoff.txt" d8)" in bad:*) st_ok "S3 NEG pc 偏移不是 64 → 红" ;; *) st_fail "S3 NEG2 失效" ;; esac
	printf '[probe] mode=d8 竟然没崩：lock=0\n' >"$tmp/d8-nocrash.txt"
	case "$(pthread_verdict "$tmp/d8-nocrash.txt" d8)" in bad:*) st_ok "S3 NEG 没崩 → 红" ;; *) st_fail "S3 NEG3 失效" ;; esac
	printf 'SIGNAL 6 sym=bionic_pthread_mutex_lock stage=assert(mutex)\n' >"$tmp/d8-assert.txt"
	case "$(pthread_verdict "$tmp/d8-assert.txt" d8)" in bad:*) st_ok "S3 NEG d8 档只拿到 assert（信号不对）→ 红" ;; *) st_fail "S3 NEG4 失效" ;; esac

	# S4 NEG：null 档必须被 assert 拦住；真 SIGSEGV 说明 assert 失效 ⇒ 红
	printf 'SIGNAL 11 si_addr=0x0 sym=bionic_pthread_mutex_lock off=64\n' >"$tmp/null-segv.txt"
	case "$(pthread_verdict "$tmp/null-segv.txt" null)" in bad:*) st_ok "S4 NEG null 档真的 SIGSEGV（assert 失效）→ 红" ;; *) st_fail "S4 NEG1 失效" ;; esac
	printf '[probe] mode=valid init=0 trylock=16 unlock=0 lock=0 unlock=0\n' >"$tmp/valid-busy.txt"
	case "$(pthread_verdict "$tmp/valid-busy.txt" valid)" in bad:*) st_ok "S4 NEG valid 档出现非 0 → 红" ;; *) st_fail "S4 NEG2 失效" ;; esac
	: >"$tmp/empty.txt"
	case "$(pthread_verdict "$tmp/empty.txt" d8)" in bad:*) st_ok "S4 NEG 空输出 → 红" ;; *) st_fail "S4 NEG3 失效" ;; esac

	echo "self-test: PASS=$ST_PASS FAIL=$ST_FAIL"
	[ "$ST_FAIL" = 0 ]
}

# ---------- 参数 ----------
ACTION=""
MODE=""
while [ $# -gt 0 ]; do
	case "$1" in
		-h|--help) usage; exit 0 ;;
		--probe) ACTION=probe; shift
			case "${1:-}" in d8|null|uninit|valid|all) MODE="$1"; shift ;; esac ;;
		--self-test) ACTION=selftest; shift ;;
		-*) echo "[usage] 未知选项: $1（--help 看用法）" >&2; exit 2 ;;
		*) echo "[usage] 多余参数: $1（--help 看用法）" >&2; exit 2 ;;
	esac
done

[ -n "$ACTION" ] || { usage >&2; exit 2; }

printf 'screen_teardown=N/A\nscreen_teardown_reason=host-only ATL vscreen/headless display（不碰平板 Linux 面板）\n'
case "$ACTION" in
	probe) do_probe "${MODE:-all}" ;;
	selftest) do_self_test ;;
esac
