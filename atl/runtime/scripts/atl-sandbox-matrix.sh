#!/usr/bin/env bash
# atl-sandbox-matrix.sh — T107 沙箱档矩阵：同一批 APK 在 bwrap 沙箱里的「到哪一阶段」对照表（2026-12-05，第十七轮 lane a）
#
# 它只做编排：逐枚调 `atl/runtime/scripts/atl-sandbox.sh --run`（GUI 只走 vscreen profile，默认 lob-remake），
# 再把每次的 stages.tsv / verdict.txt 折成一行 TSV。判据与归因全部由沙箱脚本给出，本脚本不重算。
#
# 前缀：默认 ATL_PREFIX=$HOME/.local/atl-wrap-20261205（带 libandroid 两枚补丁的副本；可用环境变量覆盖）。
#
# 输出（默认 device/out/atl-t107-20261205/sandbox-matrix-20261205.tsv），列：
#   apk  stage  attribution  window_hit  sandbox  opensles
#   · stage/attribution/window_hit 照抄 "<out>/<apk>/stages.tsv"；
#   · sandbox = 那次的沙箱形状（bwrap / bwrap+net-unshare / 空 = 没跑成）；
#   · opensles = off / shim:<path>（照抄 verdict.txt 的 opensles 行）。
#   每次都先写进 .tmp 再 rename ⇒ 中途被打断也不会留下半张表。
#
# 用法：
#   atl/runtime/scripts/atl-sandbox-matrix.sh --help
#   atl/runtime/scripts/atl-sandbox-matrix.sh --run [-t 秒] [--apks "demo_app gles3jni …"] [--net] [--opensles|--no-opensles]
#   atl/runtime/scripts/atl-sandbox-matrix.sh --self-test     离线自检（不启 vscreen、不跑 APK）
#
# 退出码：0 = 所有 APK 都产出了读数（**不代表都 ran_ok**，跑成没跑成看 TSV）；1 = 至少一枚没产出读数；2 = 用法/环境错
set -uo pipefail

SELF="$(basename "$0")"
REPO_ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
SANDBOX="$REPO_ROOT/atl/runtime/scripts/atl-sandbox.sh"
APKS_DIR="${ATL_TEST_APKS:-$REPO_ROOT/device/out/atl-20261204/src/atl_test_apks}"
OUT_ROOT="${ATL_P2_OUT:-$REPO_ROOT/device/out/atl-t107-20261205}"
# 前缀默认取带 libandroid 两枚补丁的那份（atl-native-wrap-20261205.md §4）；它同时是「真墙①」的当前基线。
# 与 P2 基线（~/.local/atl-20261204）的差别只在 libandroid 的两个访问器，换前缀时会在日志里打出来。
ATL_PREFIX="${ATL_PREFIX:-$HOME/.local/atl-wrap-20261205}"; export ATL_PREFIX
TSV="${MATRIX_TSV:-$OUT_ROOT/sandbox-matrix-20261205.tsv}"
DEFAULT_APKS="demo_app gles3jni sample_sdl2_app ndk_sample_endless_tunnel"
APKS="$DEFAULT_APKS"
TIMEOUT=60
EXTRA=()      # 透传给 atl-sandbox.sh 的开关（--net / --opensles / --no-opensles）

log() { echo "[$SELF] $*"; }
die() { echo "[$SELF] $*" >&2; exit 2; }
usage() { sed -n '2,/^set -uo pipefail$/p' "$0" | sed '$d' | sed 's/^# \{0,1\}//'; }

# ---- 折一行 ----
row_for() { # row_for <apk>
	local apk="$1" d="$OUT_ROOT/$1" st="" at="" wh=""
	if [ -s "$d/stages.tsv" ]; then
		# 第 2 行 = 本次读数（第 1 行是表头）
		IFS=$'\t' read -r _ st at _ _ _ wh _ < <(sed -n '2p' "$d/stages.tsv")
	else
		st="-"; at="no-reading"; wh="-"
	fi
	local os="-" sb=""
	if [ -s "$d/verdict.txt" ]; then
		os="$(sed -n 's/^opensles=//p' "$d/verdict.txt")"
		sb="bwrap"
		grep -q '^net_isolate=1$' "$d/verdict.txt" && sb="bwrap+net-unshare"
	elif [ "$at" = no-reading ]; then
		sb=""
	fi
	printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$apk" "${st:--}" "${at:--}" "${wh:--}" "${sb:--}" "${os:--}"
}

do_run() {
	[ -x "$SANDBOX" ] || die "缺 $SANDBOX"
	mkdir -p "$OUT_ROOT" || die "建不了 $OUT_ROOT"
	: > "$TSV.tmp"
	printf 'apk\tstage\tattribution\twindow_hit\tsandbox\topensles\n' >> "$TSV.tmp"
	local apk path bad=0
	for apk in $APKS; do
		path="$APKS_DIR/$apk.apk"
		if [ ! -f "$path" ]; then
			log "跳过 $apk：APK 不存在（$path）"
			printf '%s\t-\tskipped(no-apk)\t-\t-\t-\n' "$apk" >> "$TSV.tmp"
			bad=1
			continue
		fi
		mkdir -p "$OUT_ROOT/$apk" || die "建不了 $OUT_ROOT/$apk"
		log "跑 $apk（timeout -k 20 $((TIMEOUT + 60))；前缀=$ATL_PREFIX；sandbox profile=lob-remake）"
		ATL_P2_OUT="$OUT_ROOT" timeout -k 20 "$((TIMEOUT + 60))" \
			bash "$SANDBOX" --run "$path" -t "$TIMEOUT" "${EXTRA[@]}" \
			> "$OUT_ROOT/$apk/matrix-run.log" 2>&1 || true
		local row; row="$(row_for "$apk")"
		printf '%s\n' "$row" >> "$TSV.tmp"
		log "  ⇒ $(printf '%s' "$row" | tr '\t' ' ')"
		[ "$(printf '%s' "$row" | cut -f3)" = no-reading ] && bad=1
	done
	mv "$TSV.tmp" "$TSV"
	log "矩阵落盘：$TSV（$(( $(wc -l <"$TSV") - 1 )) 枚 APK）"
	[ "$bad" = 0 ]
}

# ---- 自检（离线：不启 vscreen、不跑 APK）----
ST_PASS=0; ST_FAIL=0
st_ok() { ST_PASS=$((ST_PASS+1)); echo "  ok:   $*"; }
st_fail() { ST_FAIL=$((ST_FAIL+1)); echo "  FAIL: $*"; }

do_self_test() {
	echo "== $SELF --self-test（离线；不启 vscreen、不跑 APK）"
	local tmp; tmp="$(mktemp -d)"
	# shellcheck disable=SC2064
	trap "rm -rf '$tmp'" EXIT

	# S1 接口自证
	if bash "$0" --help > "$tmp/help.txt" 2>&1 \
	   && grep -q -- '--run' "$tmp/help.txt" && grep -q -- '--self-test' "$tmp/help.txt"; then
		st_ok "S1 --help 列出 --run/--self-test"
	else
		st_fail "S1 --help 契约不全"
	fi

	# S2 默认物料清单 = 4 枚（判据要求 ≥4）
	local n_apks; n_apks="$(printf '%s\n' $DEFAULT_APKS | wc -l)"
	[ "$n_apks" -ge 4 ] && st_ok "S2 默认物料 $n_apks 枚（≥4）" || st_fail "S2 默认物料只有 $n_apks 枚"

	# S3 折行：从伪造的 stages.tsv + verdict.txt 里读出的六个字段与原件一致
	mkdir -p "$tmp/out/fake_app"
	printf 'apk\tstage\tattribution\tcounters\tatl_rc\tinner_rc\twindow_hit\tsandbox\nfake_app.apk\t5-window\tran_ok\tlifecycle=3 signal=0\t124\t124\t1\tbwrap\n' \
		> "$tmp/out/fake_app/stages.tsv"
	printf 'apk=fake_app.apk\nopensles=shim:/x/libopensles_shim.so\nnet_isolate=0\n' > "$tmp/out/fake_app/verdict.txt"
	local r3; r3="$(OUT_ROOT="$tmp/out" bash -c "$(declare -f row_for); row_for fake_app")"
	if [ "$r3" = "$(printf 'fake_app\t5-window\tran_ok\t1\tbwrap\tshim:/x/libopensles_shim.so')" ]; then
		st_ok "S3 折行正确（stage/attribution/window_hit/sandbox/opensles）"
	else
		st_fail "S3 折行不对：$r3"
	fi

	# S4 NEG：没有 stages.tsv 的目录必须折成 no-reading（不许当成功）
	mkdir -p "$tmp/out/empty_app"
	local r4; r4="$(OUT_ROOT="$tmp/out" bash -c "$(declare -f row_for); row_for empty_app")"
	if [ "$(printf '%s' "$r4" | cut -f3)" = no-reading ]; then
		st_ok "S4 NEG: 缺 stages.tsv ⇒ no-reading（不当成功）"
	else
		st_fail "S4 NEG 失效：缺读数时折成 $r4"
	fi

	# S5 --net 透传：dry-run 档位下 argv 必须出现 --unshare-net（否则「断网档」是假的）
	if [ -f "$APKS_DIR/demo_app.apk" ] \
	   && ATL_P2_OUT="$tmp/out" bash -c 'bash "$1" --dry-run "$2" --net' _ "$SANDBOX" "$APKS_DIR/demo_app.apk" > "$tmp/net.txt" 2>&1 \
	   && grep -qF -- '--unshare-net' "$tmp/net.txt"; then
		st_ok "S5 --net 透传到 bwrap argv（--unshare-net）"
	else
		st_fail "S5 --net 未透传（见 $tmp/net.txt）"
	fi

	echo "== self-test: PASS=$ST_PASS FAIL=$ST_FAIL =="
	[ "$ST_FAIL" = 0 ]
}

MODE=""
while [ $# -gt 0 ]; do
	case "$1" in
		-h|--help) MODE=help; shift ;;
		--run) MODE=run; shift ;;
		--self-test) MODE=selftest; shift ;;
		-t|--timeout) TIMEOUT="${2:?--timeout 需要值}"; shift 2 ;;
		--apks) APKS="${2:?--apks 需要值}"; shift 2 ;;
		--net|--opensles|--no-opensles) EXTRA+=("$1"); shift ;;
		*) echo "[usage] 未知参数: $1（--help）" >&2; exit 2 ;;
	esac
done

case "${MODE:-}" in
	help) usage; exit 0 ;;
	run) do_run ;;
	selftest) do_self_test ;;
	"") echo "[usage] 缺模式：--help / --run / --self-test" >&2; exit 2 ;;
esac
