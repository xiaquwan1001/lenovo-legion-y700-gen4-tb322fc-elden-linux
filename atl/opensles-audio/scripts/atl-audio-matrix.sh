#!/usr/bin/env bash
# atl-audio-matrix.sh — 把「音频到底出声没」变成矩阵的常驻一列（2026-12-05，第二十六轮 lane c）
#
# 编排（本脚本只做编排与折列，判据全部沿用既有件，阈值/采集口径不许放宽）：
#   · 沙箱行 = 复用 atl/runtime/scripts/atl-sandbox-matrix.sh（同样本集、同前缀口径、同折行规则）；
#   · audio 列 = 对带音频的样本（默认 ndk_sample_endless_tunnel）另跑
#     atl/opensles-audio/scripts/atl-audio-probe.sh --tap（专用 null-sink monitor + parec 优先，PITFALLS #841/#842），
#     解析它的 verdict.tsv 折成 audible|silent|invalid；其余样本记 n/a —— **该样本无音频输出，不作为未测**。
#   · 为什么对 tunnel 用 --tap：该 App 只在 PlayTone() 时 Enqueue，进 PlayScene 需要一次「tap to start」
#     真实点击（atl/reports/atl-input-r25-20261205.md；xdotool/XTEST，PITFALLS #846）；不带 --tap 的
#     silent 读数是「没人点」，不是「没声音」，r25 已实证。--tap 只对这一枚（需要点击的）样本开。
#
# 输出（默认 device/out/atl-r26-20261205/）：
#   matrix-<UTC>.tsv  列：apk stage attribution window_hit sandbox opensles audio audio_note
#   sandbox-matrix-<UTC>.tsv（沙箱行原件）、audio-<stem>/（probe 原件：capture.wav/verdict.tsv/rms.tsv）
#
# 用法：
#   atl/opensles-audio/scripts/atl-audio-matrix.sh --help
#   atl/opensles-audio/scripts/atl-audio-matrix.sh --run [-t 秒] [--apks "a b c"] [--audio-apks "x"] [--opensles|--no-opensles]
#   atl/opensles-audio/scripts/atl-audio-matrix.sh --self-test     离线自检（不启 vscreen、不跑 APK、不碰音频设备）
#
#   atl/opensles-audio/scripts/atl-audio-matrix.sh --remerge <sandbox-matrix.tsv>
#											不重跑：用已有 probe 产物重折 audio 列（中断/路径修正后重算用）
#
# 退出码：0 = 所有行都有读数且 audio 列可折；1 = 有行缺读数/audio 判定无效（看 TSV）；2 = 用法/环境错
set -uo pipefail

SELF="$(basename "$0")"
REPO_ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
UTC_DATE="$(date -u +%Y%m%d)"
UTC_STAMP="$(date -u +%Y%m%dT%H%M%SZ)"

SANDBOX_MATRIX="$REPO_ROOT/atl/runtime/scripts/atl-sandbox-matrix.sh"
AUDIO_PROBE="$REPO_ROOT/atl/opensles-audio/scripts/atl-audio-probe.sh"
APKS_DIR="${ATL_TEST_APKS:-$REPO_ROOT/device/out/atl-20261204/src/atl_test_apks}"
OUT_ROOT="${ATL_MATRIX_OUT:-$REPO_ROOT/device/out/atl-r26-$UTC_DATE}"
# 前缀口径与 atl-sandbox-matrix.sh 一致（wrap 前缀优先；实际探测在 atl-sandbox.sh 内做）
ATL_PREFIX="${ATL_PREFIX:-$HOME/.local/atl-wrap-20261205}"; export ATL_PREFIX
MATRIX_TSV="$OUT_ROOT/matrix-$UTC_STAMP.tsv"
SANDBOX_TSV="$OUT_ROOT/sandbox-matrix-$UTC_STAMP.tsv"
DEFAULT_APKS="demo_app gles3jni sample_sdl2_app ndk_sample_endless_tunnel sample_unity_app"
APKS="$DEFAULT_APKS"
# 带音频输出的样本：只有这枚（真跑过采集的基准件）。可覆盖，但覆盖后每枚都会真跑 probe。
AUDIO_APKS="${ATL_AUDIO_APKS:-ndk_sample_endless_tunnel}"
TIMEOUT=60
PROBE_TIMEOUT=12
EXTRA=()

log() { echo "[$SELF] $*"; }
die() { echo "[$SELF] $*" >&2; exit 2; }
usage() { sed -n '2,/^set -uo pipefail$/p' "$0" | sed '$d' | sed 's/^# \{0,1\}//'; }

# ---- 判据口径：阈值不复制常量，直接从 atl-audio-probe.sh 抽（脚本被改 ⇒ 本脚本同步，不许漂移） ----
load_thresholds() {
	AUDIBLE_RMS="$(sed -n 's/^AUDIBLE_RMS=//p' "$AUDIO_PROBE" | head -1 | awk '{print $1}')"
	NONSILENT_RATIO="$(sed -n 's/^NONSILENT_RATIO=//p' "$AUDIO_PROBE" | head -1 | awk '{print $1}')"
	[ -n "$AUDIBLE_RMS" ] && [ -n "$NONSILENT_RATIO" ] || die "抽不到 atl-audio-probe.sh 的阈值（AUDIBLE_RMS/NONSILENT_RATIO）"
}

# ---- 三态分类（与 atl-audio-probe.sh classify() 同一布尔式；输入非法 ⇒ invalid，不许落 audible） ----
classify() { # <rms> <ratio> ⇒ audible | silent | invalid
	local rms=$1 ratio=$2
	case "$rms$ratio" in
		''|*[!0-9.eE+-]*) echo invalid; return ;;
	esac
	awk -v r="$rms" -v q="$ratio" -v t="$AUDIBLE_RMS" -v s="$NONSILENT_RATIO" 'BEGIN{
		if (r<0 || q<0 || q>1 || r!=r || q!=q) { print "invalid"; exit }
		else if (r>=t && q>=s) { print "audible"; exit }
		else { print "silent"; exit }
	}'
}

# ---- verdict.tsv 解析（probe 产物；缺行/越界值必须拒 ⇒ invalid，缺列不许默认成 silent/audible） ----
parse_verdict() { # <verdict.tsv> ⇒ "verdict rms ratio" 或 "invalid <原因>"（verdict 位 = invalid）
	local f=$1 v="" r="" q=""
	[ -s "$f" ] || { echo -e "invalid\tfile-missing-or-empty"; return; }
	# probe 用普通 echo 写 verdict.tsv：字面量 \t 与真空 tab 都可能出现，先归一（不改 probe 本身）
	f="$(sed 's/\\t/\t/g' "$1")"
	v="$(printf '%s\n' "$f" | awk -F'\t' '$1=="verdict"{print $2}' | head -1)"
	r="$(printf '%s\n' "$f" | awk -F'\t' '$1=="rms"{print $2}' | head -1)"
	q="$(printf '%s\n' "$f" | awk -F'\t' '$1=="nonsilent_ratio"{print $2}' | head -1)"
	case "$v" in audible|silent) ;; *) echo -e "invalid\tverdict-field=<$v>"; return ;; esac
	case "$r$q" in ''|*[!0-9.eE+-]*) echo -e "invalid\tnumeric-field(rms=<$r> ratio=<$q>)"; return ;; esac
	local cls; cls="$(classify "$r" "$q")"
	# classify 用阈值重判：与 probe 的 verdict 不一致时信阈值（同一布尔式），不一致算 invalid
	if [ "$cls" != "$v" ]; then echo -e "invalid\tverdict-vs-threshold(v=$v cls=$cls rms=$r ratio=$q)"; return; fi
	echo -e "$v\t$r\t$q"
}

# ---- 折一行：沙箱行 + audio 列 ----
merge_row() { # <sandbox-tsv 行（无表头）>
	local row=$1 apk verdict_file parsed audio note
	apk="$(printf '%s' "$row" | cut -f1)"
	audio="n/a"
	note="no-audio-output:该样本无音频输出,不作为未测"
	case " $AUDIO_APKS " in
		*" $apk "*)
			# probe 产物口径：-o <dir> ⇒ verdict 落 <dir>/<apk-stem>/verdict.tsv（atl-audio-probe.sh §do_run）
			verdict_file="$OUT_ROOT/audio-$apk/$apk/verdict.tsv"
			parsed="$(parse_verdict "$verdict_file")"
			audio="$(printf '%s' "$parsed" | cut -f1)"
			if [ "$audio" = invalid ]; then
				note="probe-invalid:$(printf '%s' "$parsed" | cut -f2)（见 $verdict_file）"
			else
				local rms; rms="$(printf '%s' "$parsed" | cut -f2)"
				note="rms=$rms;thresholds=AUDIBLE_RMS=$AUDIBLE_RMS,NONSILENT_RATIO=$NONSILENT_RATIO;sink=dedicated-null-sink-monitor;capture=parec-first;--tap=clicked(需要真实点击才出声,见 atl-input-r25);probe=audio-$apk/verdict.tsv"
			fi
			;;
	esac
	printf '%s\t%s\t%s\n' "$row" "$audio" "$note"
}

do_run() {
	[ -x "$SANDBOX_MATRIX" ] || die "缺 $SANDBOX_MATRIX"
	[ -f "$AUDIO_PROBE" ] || die "缺 $AUDIO_PROBE"
	command -v vscreen >/dev/null 2>&1 || die "缺 vscreen（GUI 硬线：只走 vscreen，没有它就不跑）"
	load_thresholds
	mkdir -p "$OUT_ROOT" || die "建不了 $OUT_ROOT"

	# ① 沙箱矩阵行（复用 atl-sandbox-matrix.sh：同样本集/前缀/折行；--opensles 与 r24 矩阵口径一致）
	log "① 沙箱矩阵（${APKS}）⇒ $SANDBOX_TSV"
	ATL_P2_OUT="$OUT_ROOT/sandbox" MATRIX_TSV="$SANDBOX_TSV" \
		timeout -k 20 1800 bash "$SANDBOX_MATRIX" --run -t "$TIMEOUT" --apks "$APKS" ${EXTRA[@]+"${EXTRA[@]}"} \
		|| log "WARN: 沙箱矩阵 rc=$?（行读数照抄，缺读数的行会在合并时暴露）"
	[ -s "$SANDBOX_TSV" ] || die "沙箱矩阵没产出 $SANDBOX_TSV"

	# ② audio 列：对每枚带音频样本跑 atl-audio-probe.sh（专用 null-sink + parec 优先 + --tap）
	local apk
	for apk in $AUDIO_APKS; do
		local path="$APKS_DIR/$apk.apk"
		[ -f "$path" ] || { log "WARN: 音频样本 $apk 不存在（$path）⇒ audio=invalid"; continue; }
		path="$(readlink -f "$path")"
		log "② 音频判据：$apk（atl-audio-probe.sh --tap，-t $PROBE_TIMEOUT，阈值 RMS≥$AUDIBLE_RMS ratio≥$NONSILENT_RATIO）"
		timeout -k 20 400 bash "$AUDIO_PROBE" --run "$path" --tap -o "$OUT_ROOT/audio-$apk" -t "$PROBE_TIMEOUT" \
			|| log "  probe rc=$?（0=audible 1=silent 2=环境错；verdict 以 verdict.tsv 为准）"
	done

	# ③ 合并成最终矩阵（先写 .tmp 再 rename ⇒ 中断不留半张表）
	: > "$MATRIX_TSV.tmp"
	printf 'apk\tstage\tattribution\twindow_hit\tsandbox\topensles\taudio\taudio_note\n' >> "$MATRIX_TSV.tmp"
	local bad=0
	while IFS= read -r row; do
		[ -n "$row" ] || continue
		local merged; merged="$(merge_row "$row")"
		printf '%s\n' "$merged" >> "$MATRIX_TSV.tmp"
		log "行：$(printf '%s' "$merged" | tr '\t' ' ')"
		[ "$(printf '%s' "$merged" | cut -f3)" = no-reading ] && bad=1
		[ "$(printf '%s' "$merged" | cut -f7)" = invalid ] && bad=1
	done < <(tail -n +2 "$SANDBOX_TSV")
	mv "$MATRIX_TSV.tmp" "$MATRIX_TSV"
	log "矩阵落盘：$MATRIX_TSV（$(( $(wc -l <"$MATRIX_TSV") - 1 )) 行）"
	[ "$bad" = 0 ]
}

# ---- 自检（离线：不启 vscreen、不跑 APK、不碰音频设备） ----
ST_PASS=0; ST_FAIL=0
st_ok() { ST_PASS=$((ST_PASS+1)); echo "  ok:   $*"; }
st_fail() { ST_FAIL=$((ST_FAIL+1)); echo "  FAIL: $*"; }

do_self_test() {
	echo "== $SELF --self-test（离线；不启 vscreen、不跑 APK、不碰音频设备）"
	load_thresholds
	local tmp; tmp="$(mktemp -d)"
	# shellcheck disable=SC2064
	trap "rm -rf '$tmp'" EXIT

	# S1 阈值口径复用：必须与 atl-audio-probe.sh 逐字一致（不许放宽/另抄一份）
	if [ "$AUDIBLE_RMS" = "200" ] && [ "$NONSILENT_RATIO" = "0.02" ]; then
		st_ok "S1 阈值从 atl-audio-probe.sh 抽取且未放宽（AUDIBLE_RMS=$AUDIBLE_RMS NONSILENT_RATIO=$NONSILENT_RATIO）"
	else
		st_fail "S1 阈值口径漂移：AUDIBLE_RMS=$AUDIBLE_RMS NONSILENT_RATIO=$NONSILENT_RATIO（应为 200 / 0.02）"
	fi

	# S2 POS：r25 实测读数（tunnel audible）⇒ audible
	if [ "$(classify 4632.4 0.0569)" = audible ]; then
		st_ok "S2 POS: rms=4632.4 ratio=0.0569 ⇒ audible（r25 实测读数应过门）"
	else
		st_fail "S2 正例判成非 audible"
	fi

	# S3 NEG：全 0 夹具（r24 的 silent 实测 RMS=0.0）⇒ 必须 silent，绝不许 audible
	if [ "$(classify 0.0 0.0000)" = silent ]; then
		st_ok "S3 NEG: 全 0 读数（rms=0 ratio=0）⇒ silent（无声不许判 audible）"
	else
		st_fail "S3 NEG 失效：全 0 判成 $(classify 0.0 0.0000)"
	fi

	# S4 NEG：低于任一阈值的读数（有声但短/比例不足）⇒ silent（单阈值不许放行）
	if [ "$(classify 199 0.9)" = silent ] && [ "$(classify 5000 0.01)" = silent ]; then
		st_ok "S4 NEG: rms=199<200 或 ratio=0.01<0.02 ⇒ silent（双阈值必须同时满足）"
	else
		st_fail "S4 NEG 失效：单阈值放行（199/0.9=$(classify 199 0.9) 5000/0.01=$(classify 5000 0.01)）"
	fi

	# S5 NEG：verdict 解析对缺列/越界值必须拒（不许默认成 audible/silent）
	mkdir -p "$tmp/v"
	printf 'verdict\taudible\n' > "$tmp/v/missing-rms.tsv"                       # 缺 rms 行
	printf 'verdict\tbanana\nrms\t1\n' > "$tmp/v/bad-verdict.tsv"               # 非法 verdict 词
	printf 'verdict\taudible\nrms\t-5\nnonsilent_ratio\t0.5\n' > "$tmp/v/neg-rms.tsv"  # 越界值
	local p1 p2 p3
	p1="$(parse_verdict "$tmp/v/missing-rms.tsv")"; p2="$(parse_verdict "$tmp/v/bad-verdict.tsv")"; p3="$(parse_verdict "$tmp/v/neg-rms.tsv")"
	if [ "$(printf '%s' "$p1" | cut -f1)" = invalid ] && [ "$(printf '%s' "$p2" | cut -f1)" = invalid ] \
	   && [ "$(printf '%s' "$p3" | cut -f1)" = invalid ]; then
		st_ok "S5 NEG: verdict.tsv 缺列/坏词/越界值 ⇒ 全部 invalid（拒收，不默认成 audible/silent）"
	else
		st_fail "S5 NEG 失效：p1=$p1 p2=$p2 p3=$p3"
	fi

	# S6 POS：合法 audible verdict.tsv ⇒ 折出 audible 并带 rms（与阈值重判一致才收）
	printf 'verdict\taudible\nrms\t4632.4\nnonsilent_ratio\t0.0569\n' > "$tmp/v/good.tsv"
	local p6; p6="$(parse_verdict "$tmp/v/good.tsv")"
	if [ "$(printf '%s' "$p6" | cut -f1)" = audible ] && [ "$(printf '%s' "$p6" | cut -f2)" = "4632.4" ]; then
		st_ok "S6 POS: 合法 verdict.tsv ⇒ audible + rms=4632.4 折列正确"
	else
		st_fail "S6 合法 verdict 折列错：$p6"
	fi

	# S7 NEG：非音频样本的 audio 列必须 n/a（不许把「没测」折成 audible/silent）
	OUT_ROOT="$tmp" AUDIO_APKS="ndk_sample_endless_tunnel" AUDIBLE_RMS="$AUDIBLE_RMS" NONSILENT_RATIO="$NONSILENT_RATIO" \
		bash -c "$(declare -f merge_row parse_verdict classify); \
		merge_row \"$(printf 'demo_app\t5-window\tran_ok\tlifecycle=3\tbwrap\tshim:/x/libopensles_shim.so')\"" > "$tmp/s7.tsv"
	local a7; a7="$(cut -f7 "$tmp/s7.tsv")"
	local n7; n7="$(cut -f8 "$tmp/s7.tsv")"
	if [ "$a7" = "n/a" ] && printf '%s' "$n7" | grep -q "no-audio-output"; then
		st_ok "S7 NEG: 非音频样本 audio=n/a 且注明「无音频输出,不作为未测」（拿到了 $a7）"
	else
		st_fail "S7 NEG 失效：audio=$a7 note=$n7"
	fi

	# S8 NEG：merge_row 对「音频样本但 probe 产物缺失」必须 invalid（不许静默折成 n/a 或 audible）
	OUT_ROOT="$tmp" AUDIO_APKS="ndk_sample_endless_tunnel" AUDIBLE_RMS="$AUDIBLE_RMS" NONSILENT_RATIO="$NONSILENT_RATIO" \
		bash -c "$(declare -f merge_row parse_verdict classify); \
		merge_row \"$(printf 'ndk_sample_endless_tunnel\t5-window\tran_ok\tlifecycle=3\tbwrap\tshim:/x/libopensles_shim.so')\"" > "$tmp/s8.tsv"
	local a8; a8="$(cut -f7 "$tmp/s8.tsv")"
	if [ "$a8" = "invalid" ]; then
		st_ok "S8 NEG: 音频样本缺 probe 产物 ⇒ audio=invalid（缺证据不许算过）"
	else
		st_fail "S8 NEG 失效：audio=$a8（应为 invalid）"
	fi

	# S9 --help 契约
	if bash "$0" --help > "$tmp/help.txt" 2>&1 && grep -q -- '--run' "$tmp/help.txt" && grep -q -- '--self-test' "$tmp/help.txt"; then
		st_ok "S9 --help 列出 --run/--self-test"
	else
		st_fail "S9 --help 契约不全"
	fi

	echo "== self-test: PASS=$ST_PASS FAIL=$ST_FAIL（NEG 项：S3/S4/S5/S7/S8）=="
	[ "$ST_FAIL" = 0 ]
}

MODE=""
while [ $# -gt 0 ]; do
	case "$1" in
		-h|--help) MODE=help; shift ;;
		--run) MODE=run; shift ;;
		--self-test) MODE=selftest; shift ;;
		-t|--timeout) TIMEOUT="${2:?--timeout 需要值}"; shift 2 ;;
		--probe-timeout) PROBE_TIMEOUT="${2:?--probe-timeout 需要值}"; shift 2 ;;
		--apks) APKS="${2:?--apks 需要值}"; shift 2 ;;
			--audio-apks) AUDIO_APKS="${2:?--audio-apks 需要值}"; shift 2 ;;
		--remerge) MODE=remerge; SANDBOX_TSV="${2:?--remerge 需要值}"; shift 2 ;;
		--net|--opensles|--no-opensles) EXTRA+=("$1"); shift ;;
		*) echo "[usage] 未知参数: $1（--help）" >&2; exit 2 ;;
	esac
done
printf 'screen_teardown=N/A\nscreen_teardown_reason=host-only ATL vscreen/headless display（不碰平板 Linux 面板）\n'
case "${MODE:-}" in
	help) usage; exit 0 ;;
	run) do_run ;;
	selftest) do_self_test ;;
	remerge)
		[ -s "$SANDBOX_TSV" ] || die "--remerge：沙箱矩阵不存在/为空：$SANDBOX_TSV"
		load_thresholds
		mkdir -p "$OUT_ROOT"
		MATRIX_TSV="$OUT_ROOT/matrix-$(date -u +%Y%m%dT%H%M%SZ)-remerge.tsv"
		: > "$MATRIX_TSV.tmp"
		printf 'apk\tstage\tattribution\twindow_hit\tsandbox\topensles\taudio\taudio_note\n' >> "$MATRIX_TSV.tmp"
		bad=0
		while IFS= read -r row; do
			[ -n "$row" ] || continue
			merged="$(merge_row "$row")"
			printf '%s\n' "$merged" >> "$MATRIX_TSV.tmp"
			log "行：$(printf '%s' "$merged" | tr '\t' ' ')"
			[ "$(printf '%s' "$merged" | cut -f3)" = no-reading ] && bad=1
			[ "$(printf '%s' "$merged" | cut -f7)" = invalid ] && bad=1
		done < <(tail -n +2 "$SANDBOX_TSV")
		mv "$MATRIX_TSV.tmp" "$MATRIX_TSV"
		log "矩阵落盘：$MATRIX_TSV（$(( $(wc -l <"$MATRIX_TSV") - 1 )) 行）"
		[ "$bad" = 0 ] ;;
	"") echo "[usage] 缺模式：--help / --run / --self-test / --remerge <tsv>" >&2; exit 2 ;;
esac
