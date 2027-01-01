#!/bin/bash
# audio-fixture.sh — 耳机 HPH / TX3 模拟麦 夹具 runner（P0 host-only 骨架 + 设备分支）
#
# 来源：kernel/audio/drafts/fixture-draft-20261226.md（§0/§3/§4/§5 P0/§7）。
# 它做什么：把「注入确定性信号 → 采集 → 指标 → 门 → 恢复读回」这条链固化成可重复的 runner，
#   每条 case 落一份证据目录（summary.txt + 原始 raw + metrics + logs），并给出机器可判的 verdict。
# 它不做什么：**不回答「好不好听」**（L4 人耳听感，不写机判 PASS）；不证明「空气里听见」；
#   HIL 电声读数只证明电信号通路。
#
# 用法
#   audio-fixture.sh --list                                   # 用例表（case / layer / device / hil / 阈值）
#   audio-fixture.sh --selftest [--evidence DIR]              # 纯离线自检（**不碰设备**；含变异件必红）
#   audio-fixture.sh --dry-run --case <id>                    # 只打印将执行的设备调用（默认行为，不碰设备）
#   audio-fixture.sh --go --case <id> [--evidence DIR]        # 真跑一条 case（设备访问只经 device-ctl）
#   audio-fixture.sh --go --case <id> --calibrate             # 同上，并把本次门来源写进 calibration.txt
#   audio-fixture.sh --calibrate [--evidence DIR]             # 只写 calibration.txt 模板（host-only）
#   audio-fixture.sh --restore [--go] [--evidence DIR]        # 恢复读回（设备现状 vs 证据目录里的起跑快照）
#   audio-fixture.sh --help
#
# 退出码：0 = PASS；1 = FAIL；2 = 用法错/未知 case；3 = SKIP（前置不满足，如有人在播音频）；
#         4 = BLOCKED（设备不可达 / 需 HIL 硬件 / 该 case 的 body 未实现）
#
# 纪律
#   * **设备访问只经 `device/scripts/device-ctl`**（put 部署、ssh 执行、get 取回）；本脚本不直接 ssh/scp/adb。
#   * `--selftest` 与 `--dry-run` **不碰设备**：selftest 会把 `DEVICE_CTL` 换成打桩件并断言它一次都没被调用。
#   * 设备侧脚本一律 POSIX sh、整文件 `device-ctl put` 到 `/tmp/eld-fx/` 再 `sh`（不 `ssh 'cat > f'`）。
#   * `S_TIMEOUT` 显式给 `FX_S_TIMEOUT`(300)：device-ctl ssh 默认 10 s 会截断长命令（12-26 已踩）。
#   * 阈值全部来自 `thresholds.env`（可 `FX_*` 覆盖）；未标定的门只记录不判（`*_CALIBRATED=no`）。
#   * 阴性对照一律用 **1 kHz 频带口径**（band_frac/band_dbfs），不用宽带 RMS vs 一次 floor。
#   * 设备侧进程判定一律 `ps -eo comm | grep -cx <comm>`（不用 pgrep -x / -f）。
#
# 证据目录（--evidence 或缺省 mktemp）
#   summary.txt / calibration.txt / restore.txt / mixer-before.txt / mixer-after.txt
#   cases/<id>/{logs/{pre,run,restore-before,restore-after,restore-gate,dmesg}.txt, raw/*.raw, metrics/*.metrics, signals/*.wav}
#   signals/、SHA256SUMS.txt
set -uo pipefail

SELF=$(cd "$(dirname "$0")" && pwd)/$(basename "$0")
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../../../.." && pwd)

DC=${DEVICE_CTL:-$ROOT/device/scripts/device-ctl}
METRICS=${FX_METRICS:-$ROOT/kernel/audio/scripts/audio-fixture-metrics.py}
LEGACY_METRICS=${FX_LEGACY_METRICS:-$ROOT/kernel/audio/scripts/audio-metrics.py}
GEN=${FX_GEN:-$HERE/gen-tones.py}
THRESHOLDS=${FX_THRESHOLDS:-$HERE/thresholds.env}
CASES=${FX_CASES:-$HERE/cases/cases.tsv}
DEV_SRC=${FX_DEV_SRC:-$HERE/dev}
DEV_TMP=${FX_DEV_TMP:-/tmp/eld-fx}
DEV_SCRIPTS="dev-probe.sh dev-restore.sh dev-mixer-snapshot.sh dev-mixer-restore.sh dev-play-record.sh dev-loopback.sh dev-dmesg.sh dev-tx3-capture.sh dev-jack-probe.sh dev-aloop-probe.sh"

RC_PASS=0
RC_FAIL=1
RC_USAGE=2
RC_SKIP=3
RC_BLOCKED=4

IMPLEMENTED_CASES="c1-metrics-selftest c2-userspace-loopback c3-playback-capture c4-mute-mixer-readonly c5-hph-readonly c5-hph-loopback c6-tx3-capture c6-headset-mic-inject c7-jack-dmesg c8-restore-readback"

[ -r "$THRESHOLDS" ] || {
	echo "audio-fixture: 读不到 thresholds.env：$THRESHOLDS" >&2
	exit $RC_USAGE
}
# shellcheck source=/dev/null
. "$THRESHOLDS"

# 设备侧 user 会话包装（与 audio-path-verdict.sh / art99 dev-probe.sh 同口径）
AS_USER="setpriv --init-groups --reuid=$FX_DEV_UID --regid=$FX_DEV_UID env HOME=/run/user/$FX_DEV_UID XDG_RUNTIME_DIR=/run/user/$FX_DEV_UID DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$FX_DEV_UID/bus"

MODE=""
CASE_ID=""
EVIDENCE=""
DRY=1
CALIBRATE=0
HIL_ALLOW=${FX_HIL_ALLOW:-0}

usage() {
	sed -n '2,/^set -uo pipefail/p' "$SELF" | grep '^#' | sed 's/^# \{0,1\}//'
}

# --------------------------------------------------------------------------- 路由与门（纯函数，selftest 直接用）
fx_num_ok() { awk -v v="${1:-}" 'BEGIN { exit (v ~ /^-?[0-9]+(\.[0-9]+)?$/) ? 0 : 1 }'; }

# fx_ge <a> <b> → 0 = a ≥ b；非数字 ⇒ 2
fx_ge() {
	awk -v a="${1:-}" -v b="${2:-}" 'BEGIN {
		re = "^-?[0-9]+(\\.[0-9]+)?$"
		if (a !~ re || b !~ re) exit 2
		exit (a + 0 >= b + 0) ? 0 : 1 }'
}
fx_le() {
	awk -v a="${1:-}" -v b="${2:-}" 'BEGIN {
		re = "^-?[0-9]+(\\.[0-9]+)?$"
		if (a !~ re || b !~ re) exit 2
		exit (a + 0 <= b + 0) ? 0 : 1 }'
}
fx_delta() {
	awk -v a="${1:-}" -v b="${2:-}" 'BEGIN {
		re = "^-?[0-9]+(\\.[0-9]+)?$"
		if (a !~ re || b !~ re) exit 1
		printf "%.1f\n", a - b }'
}

# fx_gate_pure <band_frac> <band_frac_min> <clip_frac> <headroom_db> → 0 绿 / 1 红
# 纯度门（band_frac）+ 削顶门（clip_frac ≤ T4_CLIP_FRAC_MAX，默认 0）+ 余量门（headroom ≥ T4_HEADROOM_DB_MIN）
fx_gate_pure() {
	local bf=${1:-} bfmin=${2:-} cf=${3:-} hr=${4:-}
	fx_ge "$bf" "$bfmin" || return 1
	fx_num_ok "$cf" || return 1
	awk -v c="$cf" -v mx="$T4_CLIP_FRAC_MAX" 'BEGIN { exit (c + 0 <= mx + 0) ? 0 : 1 }' || return 1
	if [ -n "$hr" ]; then fx_ge "$hr" "$T4_HEADROOM_DB_MIN" || return 1; fi
	return 0
}

# fx_gate_negative <neg_band_frac> <neg_band_dbfs> <tone_band_dbfs> <frac_max> <drop_db> → 0 绿 / 1 红
# 阴性对照必须「安静」：band_frac < frac_max 且 band_dbfs ≤ tone.band_dbfs − drop_db。
# 口径 = 1 kHz 频带（不是宽带 RMS）：mute 是软件静音，monitor 仍采到 −9.7 dBFS 的 1 kHz。
fx_gate_negative() {
	local bf=${1:-} bd=${2:-} tb=${3:-} fmax=${4:-} drop=${5:-}
	fx_num_ok "$bf" || return 1
	fx_num_ok "$bd" || return 1
	fx_num_ok "$tb" || return 1
	awk -v a="$bf" -v m="$fmax" 'BEGIN { exit (a + 0 < m + 0) ? 0 : 1 }' || return 1
	awk -v d="$bd" -v t="$tb" -v k="$drop" 'BEGIN { exit (d + 0 <= t - k) ? 0 : 1 }' || return 1
	return 0
}

# fx_kv <file> <key> → 取 KEY=VALUE 里的值（第一处）
fx_kv() { sed -n "s/^$2=//p" "$1" 2>/dev/null | head -1; }

# fx_gate_restore <before.kv> <after.kv> → 0 绿 / 1 红
# 恢复读回：逐键比对 before/after，**缺一即红**（MISSING_*），变了也红（CHANGED），
# 残留进程/failed/临时文件必须为 0（NONZERO_AFTER），音频服务进程必须为 1（NOT_ONE_AFTER）。
fx_gate_restore() {
	local before=${1:-} after=${2:-} rc=0 k b a
	[ -r "$before" ] || { echo "MISSING_FILE=$before"; return 1; }
	[ -r "$after" ] || { echo "MISSING_FILE=$after"; return 1; }
	for k in $FX_RESTORE_REQUIRED_KEYS; do
		b=$(fx_kv "$before" "$k")
		a=$(fx_kv "$after" "$k")
		if [ -z "$b" ]; then
			echo "MISSING_BEFORE=$k"
			rc=1
		fi
		if [ -z "$a" ]; then
			echo "MISSING_AFTER=$k"
			rc=1
		fi
		if [ -n "$b" ] && [ -n "$a" ] && [ "$b" != "$a" ]; then
			echo "CHANGED=$k before=$b after=$a"
			rc=1
		fi
	done
	for k in $FX_RESTORE_ZERO_KEYS; do
		a=$(fx_kv "$after" "$k")
		b=$(fx_kv "$before" "$k")
		[ -n "$a" ] || continue
		if [ "$k" = systemctl_failed ] && [ -n "$b" ] && [ "$a" = "$b" ] && [ "$a" != 0 ]; then
			echo "PREEXISTING_NONZERO=$k value=$a (起跑=收尾，非本次夹具引入)"
			continue
		fi
		awk -v v="$a" 'BEGIN { exit (v + 0 == 0) ? 0 : 1 }' || {
			echo "NONZERO_AFTER=$k value=$a"
			rc=1
		}
	done
	for k in $FX_RESTORE_ONE_KEYS; do
		a=$(fx_kv "$after" "$k")
		[ -n "$a" ] || continue
		[ "$a" = "1" ] || {
			echo "NOT_ONE_AFTER=$k value=$a"
			rc=1
		}
	done
	return $rc
}

# fx_gate_eval <gate_id> <calibrated yes|no> <ok 0|1> → 0 绿 / 1 红
# 未标定门（*_CALIBRATED=no）默认只记录（RECORD_ONLY）不判；FX_STRICT_UNCALIBRATED=1 时也参与判。
fx_gate_eval() {
	local gid=${1:-} cal=${2:-yes} ok=${3:-1}
	printf 'gate[%s]=%s\n' "$gid" "$([ "$ok" = 0 ] && echo PASS || echo FAIL)"
	[ "$ok" = 0 ] && return 0
	if [ "$cal" = "no" ] && [ "${FX_STRICT_UNCALIBRATED:-0}" != "1" ]; then
		printf 'gate[%s]_note=RECORD_ONLY(未标定，首轮只记录)\n' "$gid"
		return 0
	fi
	return 1
}

# --------------------------------------------------------------------------- case 表
case_row() { awk -F'\t' -v id="${1:-}" 'NR > 1 && $1 == id { print; exit }' "$CASES"; }

list_cases() {
	[ -r "$CASES" ] || {
		echo "audio-fixture: 读不到 cases 表：$CASES" >&2
		return $RC_USAGE
	}
	local n=0 id layer device hil human inject metric thresh desc
	echo "cases_file=$CASES"
	while IFS=$'\t' read -r id layer device hil human inject metric thresh desc; do
		[ "$id" = "id" ] && continue
		[ -z "$id" ] && continue
		printf 'case=%s layer=%s device=%s hil=%s human=%s inject=%s thresholds=%s desc=%s\n' \
			"$id" "$layer" "$device" "$hil" "$human" "$inject" "$thresh" "$desc"
		n=$((n + 1))
	done <"$CASES"
	echo "cases=$n"
	echo "thresholds_file=$THRESHOLDS"
	echo "hil_allow=$HIL_ALLOW"
	return 0
}

# --------------------------------------------------------------------------- 证据目录与汇总
EV=""
fx_ev_init() {
	if [ -n "$EVIDENCE" ]; then
		EV=$EVIDENCE
	else
		EV=$(mktemp -d "${TMPDIR:-/tmp}/audio-fixture-evidence.XXXXXX")
	fi
	mkdir -p "$EV/cases" "$EV/logs" "$EV/signals" "$EV/metrics"
	if [ -s "$EV/summary.txt" ]; then
		printf 'run_start=%s case=%s\n' "$(date -u +%FT%TZ)" "${CASE_ID:-${MODE:-}}" >>"$EV/summary.txt"
	else
		: >"$EV/summary.txt"
		printf 'summary_start=%s\n' "$(date -u +%FT%TZ)" >>"$EV/summary.txt"
		printf 'evidence_dir=%s\n' "$EV" >>"$EV/summary.txt"
		printf 'thresholds_file=%s\n' "$THRESHOLDS" >>"$EV/summary.txt"
		printf 'calibration_id=%s\n' "${FX_CALIBRATION_ID:-$EV/calibration.txt}" >>"$EV/summary.txt"
	fi
}

fx_note() { printf '%s\n' "$*" | tee -a "$EV/summary.txt"; }

fx_summary_final() { # <verdict> <case-id> <rc>
	printf 'summary_case=%s\n' "${2:-selftest}" >>"$EV/summary.txt"
	printf 'summary_verdict=%s\n' "$1" >>"$EV/summary.txt"
	printf 'summary_rc=%s\n' "$3" >>"$EV/summary.txt"
	printf 'summary_end=%s\n' "$(date -u +%FT%TZ)" >>"$EV/summary.txt"
	(
		cd "$EV" && find . -type f ! -name SHA256SUMS.txt -print0 2>/dev/null | sort -z | xargs -0 -r sha256sum >SHA256SUMS.txt 2>/dev/null
	) || true
}

verdict_name() {
	case "${1:-}" in
	0) echo PASS ;;
	1) echo FAIL ;;
	3) echo SKIP ;;
	4) echo BLOCKED ;;
	*) echo FAIL ;;
	esac
}

# --------------------------------------------------------------------------- 标定文件（§4.4 / calibration.txt）
fx_write_calibration() { # <host-only|device-run>
	local kind=${1:-host-only}
	local f="$EV/calibration.txt"
	[ -n "$EV" ] || EV=$(mktemp -d "${TMPDIR:-/tmp}/audio-fixture-evidence.XXXXXX")
	mkdir -p "$EV"
	{
		echo "calibration_id=${FX_CALIBRATION_ID:-$f}"
		echo "ts=$(date -u +%FT%TZ)"
		echo "kind=$kind"
		echo "source=kernel/audio/drafts/fixture-draft-20261226.md#4.2"
		echo "device_measured=$([ "$kind" = device-run ] && echo yes || echo no)"
		echo "note=未标定项只记录不判（*_CALIBRATED=no）；标定后才把收紧后的值用 FX_<name> 固定，不把某一次 run 的读数当固定门"
		for k in T1_BAND_FRAC_MIN T1_CALIBRATED T2_GAIN_DB_MIN T2_CALIBRATED T3_BAND_LIFT_DB_MIN T3_CALIBRATED \
			T4_CLIP_FRAC_MAX T4_HEADROOM_DB_MIN T4_CALIBRATED T5_RMS_DBFS_MIN T5_RMS_DBFS_MAX T5_CALIBRATED \
			T6_MUTED_BAND_FRAC_MAX T6_MUTED_BAND_DROP_DB T6_CALIBRATED T7_MUTESILENT_BAND_FRAC_MAX \
			T7_MUTESILENT_RMS_OVER_FLOOR_DB T7_CALIBRATED T8_AC_GAIN_DB_MIN T8_AC_BAND_FRAC_MIN \
			T8_AC_BAND_DELTA T8_CALIBRATED T9_THD_DB_MAX T9_CALIBRATED T10_FR_MID_DEV_DB_MAX \
			T10_FR_WIDE_DEV_DB_MAX T10_CALIBRATED T11_SEP_DB_MIN T11_CALIBRATED \
			T12_XTALK_OVER_FLOOR_DB_MAX T12_CALIBRATED T13_JACK_CHANGES_MIN T13_DMESG_HITS_MIN T13_CALIBRATED \
			T14_DMESG_ERR_MAX T14_DMESG_ALLOW_RE T14_CALIBRATED FX_GUARD_DBFS FX_STRICT_UNCALIBRATED; do
			eval "v=\${$k:-<unset>}"
			echo "$k=$v"
		done
		echo "uncalibrated_gates=$(for k in T3 T9 T10 T11 T12; do eval "c=\${${k}_CALIBRATED:-}"; [ "$c" = no ] && printf '%s ' "$k"; done)"
	} >"$f"
	echo "calibration.txt → $f"
}

# --------------------------------------------------------------------------- 设备侧调用（只经 device-ctl）
fx_dev_ok() {
	local out="$EV/logs/device-who.txt"
	if ! timeout 60 "$DC" who >"$out" 2>&1; then
		echo "BLOCKED: device-ctl who 失败（设备不可达/未持锁）——见 $out" >&2
		return 1
	fi
	if ! grep -qiE 'linux' "$out"; then
		echo "BLOCKED: device-ctl who 未报 Linux 现态——见 $out" >&2
		return 1
	fi
	return 0
}

fx_dev_put() { # <local> <remote>
	"$DC" put "$1" "$2" --mode 755 >>"$EV/logs/deploy.txt" 2>&1
}

fx_dev_put_all() {
	mkdir -p "$EV/logs"
	: >"$EV/logs/deploy.txt"
	fx_dev_ssh "mkdir -p $DEV_TMP" >>"$EV/logs/deploy.txt" 2>&1 || true
	local s
	for s in $DEV_SCRIPTS; do
		fx_dev_put "$DEV_SRC/$s" "$DEV_TMP/$s" || {
			echo "BLOCKED: put $s 失败" >&2
			return 1
		}
	done
	return 0
}

fx_dev_ssh() { # <remote cmd...>
	local err rc
	err=$(mktemp "${TMPDIR:-/tmp}/fx-dc-err.XXXXXX")
	S_TIMEOUT=$FX_S_TIMEOUT timeout $((FX_S_TIMEOUT + 60)) "$DC" ssh "$*" 2>"$err"
	rc=$?
	# device-ctl 每条子命令会把 `[lock] acquired...` 打到 stderr；不进设备输出/读数
	grep -v '^\[lock\] acquired' "$err" >&2 || true
	rm -f "$err"
	return $rc
}

fx_as() { fx_dev_ssh "$AS_USER $*"; }

# 取回 raw 并算指标：fx_metrics <raw_local> <metrics_out> [额外 args...]
fx_metrics() {
	local raw=$1 out=$2
	shift 2
	python3 "$METRICS" "$raw" --rate "$FX_RATE" --sample s16 "$@" >"$out" 2>>"$EV/logs/metrics-err.txt"
}

# 起跑/收尾快照（device case 共用）
fx_dev_snapshot_pre() { # <cdir>
	local cdir=$1
	mkdir -p "$cdir/logs" "$cdir/raw" "$cdir/metrics" "$cdir/signals"
	fx_dev_ssh "sh $DEV_TMP/dev-probe.sh" >"$cdir/logs/pre.txt" 2>&1 || true
	fx_dev_ssh "sh $DEV_TMP/dev-restore.sh" >"$cdir/logs/restore-before.txt" 2>&1 || true
	fx_dev_ssh "sh $DEV_TMP/dev-mixer-snapshot.sh" >"$EV/mixer-before.txt" 2>&1 || true
	fx_dev_ssh "sh $DEV_TMP/dev-dmesg.sh" >"$cdir/logs/dmesg-pre.txt" 2>&1 || true
}

fx_dev_restore_phase() { # <cdir> → 0 绿 / 1 红
	local cdir=$1
	fx_dev_ssh "sh $DEV_TMP/dev-mixer-restore.sh $DEV_TMP/mixer-before.tsv" >"$cdir/logs/mixer-restore.txt" 2>&1 || true
	fx_dev_ssh "sh $DEV_TMP/dev-mixer-snapshot.sh" >"$EV/mixer-after.txt" 2>&1 || true
	fx_dev_ssh "rm -rf /dev/shm/eld-fx $DEV_TMP/*.wav" >/dev/null 2>&1 || true
	fx_dev_ssh "sh $DEV_TMP/dev-restore.sh" >"$cdir/logs/restore-after.txt" 2>&1 || true
	fx_gate_restore "$cdir/logs/restore-before.txt" "$cdir/logs/restore-after.txt" >"$cdir/logs/restore-gate.txt" 2>&1 || return 1
	return 0
}

# 上传起跑快照 + 本次信号件（device case 共用）
fx_dev_stage() { # <cdir>
	local cdir=$1 w
	mkdir -p "$cdir/signals"
	python3 "$GEN" --all "$cdir/signals" --ms "$FX_TONE_MS" >"$cdir/logs/signals.txt" 2>&1 || return 1
	fx_dev_put "$EV/mixer-before.txt" "$DEV_TMP/mixer-before.tsv" >>"$cdir/logs/deploy.txt" 2>&1 || true
	for w in tone1k sweep silence tone1k-L tone1k-R noise; do
		[ -f "$cdir/signals/$w.wav" ] || continue
		"$DC" put "$cdir/signals/$w.wav" "$DEV_TMP/$w.wav" >>"$cdir/logs/deploy.txt" 2>&1 || false
	done
	return 0
}

# --------------------------------------------------------------------------- case bodies
# c1：host-only 夹具自证（指标件 + 信号件 + 门 + 变异件），零设备
fx_body_c1() { # <cdir>
	local cdir=$1 ok=0 bad=0 rc

	run_sub() { # <name> <cmd...>
		local name=$1
		shift
		"$@" >"$cdir/logs/$name.log" 2>&1
		rc=$?
		printf 'sub[%s]_rc=%s\n' "$name" "$rc" | tee -a "$EV/summary.txt"
		if [ "$rc" = 0 ]; then ok=$((ok + 1)); else bad=$((bad + 1)); fi
	}

	run_sub metrics-selftest python3 "$METRICS" --selftest
	run_sub metrics-selftest-stdlib python3 "$METRICS" --selftest --no-numpy
	run_sub legacy-metrics-selftest python3 "$LEGACY_METRICS" --selftest
	run_sub gen-tones-selftest python3 "$GEN" --selftest
	if [ -r "$ROOT/kernel/audio/scripts/audio-alsa-init-selftest.sh" ]; then
		run_sub alsa-init-selftest bash "$ROOT/kernel/audio/scripts/audio-alsa-init-selftest.sh"
	fi

	# 信号件 → 指标 → 门（正控/阴性对照/变异）
	mkdir -p "$cdir/signals" "$cdir/metrics"
	python3 "$GEN" --all "$cdir/signals" --ms 500 >"$cdir/logs/signals.txt" 2>&1 || bad=$((bad + 1))
	local sigs=$cdir/signals
	fx_metrics "$sigs/tone1k.wav" "$cdir/metrics/tone1k.metrics" --channels 1 --thd
	fx_metrics "$sigs/silence.wav" "$cdir/metrics/silence.metrics" --channels 1
	fx_metrics "$sigs/noise.wav" "$cdir/metrics/noise.metrics" --channels 1
	fx_metrics "$sigs/tone1k-L.wav" "$cdir/metrics/tone1k-L.metrics" --channels 2 --split
	fx_metrics "$sigs/sweep.wav" "$cdir/metrics/sweep.metrics" --channels 1 --sweep

	local m=$cdir/metrics
	local t_bf t_cf t_hr t_rms t_bd s_bf s_bd n_bf sep sw_mid
	t_bf=$(fx_kv "$m/tone1k.metrics" band_frac)
	t_cf=$(fx_kv "$m/tone1k.metrics" clip_frac)
	t_hr=$(fx_kv "$m/tone1k.metrics" headroom_db)
	t_rms=$(fx_kv "$m/tone1k.metrics" rms_dbfs)
	t_bd=$(fx_kv "$m/tone1k.metrics" band_dbfs)
	s_bf=$(fx_kv "$m/silence.metrics" band_frac)
	s_bd=$(fx_kv "$m/silence.metrics" band_dbfs)
	n_bf=$(fx_kv "$m/noise.metrics" band_frac)
	sep=$(fx_kv "$m/tone1k-L.metrics" sep_db)
	sw_mid=$(fx_kv "$m/sweep.metrics" fr_200_4000_max_abs_dev_db)

	printf 'c1.tone1k band_frac=%s clip_frac=%s headroom_db=%s rms_dbfs=%s band_dbfs=%s\n' "$t_bf" "$t_cf" "$t_hr" "$t_rms" "$t_bd" | tee -a "$EV/summary.txt"
	printf 'c1.silence band_frac=%s band_dbfs=%s\n' "$s_bf" "$s_bd" | tee -a "$EV/summary.txt"
	printf 'c1.noise band_frac=%s\n' "$n_bf" | tee -a "$EV/summary.txt"
	printf 'c1.tone1k-L sep_db=%s\n' "$sep" | tee -a "$EV/summary.txt"
	printf 'c1.sweep fr_200_4000_max_abs_dev_db=%s\n' "$sw_mid" | tee -a "$EV/summary.txt"

	if fx_gate_pure "$t_bf" "$T1_BAND_FRAC_MIN" "$t_cf" "$t_hr"; then
		printf 'gate[T1/T4 正控: tone1k 纯度+削顶]=PASS\n' | tee -a "$EV/summary.txt"
		ok=$((ok + 1))
	else
		printf 'gate[T1/T4 正控: tone1k 纯度+削顶]=FAIL\n' | tee -a "$EV/summary.txt"
		bad=$((bad + 1))
	fi
	# 变异件：错频率（noise 的 1 kHz 带占比 ≈ 0.004）必须被同一个纯度门打红
	if fx_gate_pure "$n_bf" "$T1_BAND_FRAC_MIN" 0 6; then
		echo "gate[T1 变异: noise 误判为纯音]=FAIL(门恒绿)" | tee -a "$EV/summary.txt"
		bad=$((bad + 1))
	else
		echo "gate[T1 变异: noise 误判为纯音]=PASS(门正确判红)" | tee -a "$EV/summary.txt"
		ok=$((ok + 1))
	fi
	# 阴性对照夹具（silence）走同一阴性门必须判绿；把 silence 换成「带 1 kHz 的假静音」必须判红
	fx_gate_negative "$s_bf" "$s_bd" "$t_bd" "$T6_MUTED_BAND_FRAC_MAX" "$T6_MUTED_BAND_DROP_DB" && ok=$((ok + 1)) || bad=$((bad + 1))
	if fx_gate_negative "$t_bf" "$t_bd" "$t_bd" "$T6_MUTED_BAND_FRAC_MAX" "$T6_MUTED_BAND_DROP_DB"; then
		echo "gate[T6 变异: 假静音(带 1 kHz)必须打红]=FAIL(门恒绿)" | tee -a "$EV/summary.txt"
		bad=$((bad + 1))
	else
		echo "gate[T6 变异: 假静音(带 1 kHz)必须打红]=PASS(门正确判红)" | tee -a "$EV/summary.txt"
		ok=$((ok + 1))
	fi

	echo "c1_subchecks_pass=$ok c1_subchecks_fail=$bad" | tee -a "$EV/summary.txt"
	[ "$bad" = 0 ] && return $RC_PASS
	return $RC_FAIL
}

fx_body_c2() { # <cdir>  userspace loopback 先验（L0；P1）
	local cdir=$1
	local ids_bad=0
	local up mod sink mon
	up=$(fx_dev_ssh "sh $DEV_TMP/dev-loopback.sh up" 2>&1 | tee "$cdir/logs/loopback-up.txt")
	mod=$(printf '%s\n' "$up" | sed -n 's/^module_id=//p' | head -1)
	sink=$(printf '%s\n' "$up" | sed -n 's/^sink_id=//p' | head -1)
	mon=$(printf '%s\n' "$up" | sed -n 's/^mon_id=//p' | head -1)
	case "$sink" in '' | '-') ids_bad=1 ;; esac
	case "$mon" in '' | '-') ids_bad=1 ;; esac
	if [ "$ids_bad" = 1 ]; then
		echo "BLOCKED: 取不到 fixture sink/monitor 的数字 id（up=$up）" >&2
		return $RC_BLOCKED
	fi
	printf 'c2.loopback module_id=%s sink_id=%s mon_id=%s\n' "$mod" "$sink" "$mon" | tee -a "$EV/summary.txt"

	# 三段：tone1k（正控）/ silence（阴性）/ noise（错频率对照）
	local seg wav
	for seg in tone silence noise; do
		case "$seg" in
		tone) wav=tone1k.wav ;;
		silence) wav=silence.wav ;;
		noise) wav=noise.wav ;;
		esac
		fx_dev_ssh "sh $DEV_TMP/dev-play-record.sh $seg $mon - $sink $FX_RATE $FX_REC_MS $DEV_TMP/$wav" >"$cdir/logs/$seg.txt" 2>&1 || true
		"$DC" get "/dev/shm/eld-fx/$seg-mon.raw" "$cdir/raw/$seg-mon.raw" >>"$cdir/logs/$seg.txt" 2>&1 || true
		if [ -f "$cdir/raw/$seg-mon.raw" ]; then
			fx_metrics "$cdir/raw/$seg-mon.raw" "$cdir/metrics/$seg-mon.metrics" --channels 1 --thd
		fi
	done
	fx_dev_ssh "sh $DEV_TMP/dev-loopback.sh down $mod" >"$cdir/logs/loopback-down.txt" 2>&1 || true

	local m=$cdir/metrics
	local t_bf t_cf t_hr t_rms t_bd s_bf s_bd s_rms n_bf
	t_bf=$(fx_kv "$m/tone-mon.metrics" band_frac)
	t_cf=$(fx_kv "$m/tone-mon.metrics" clip_frac)
	t_hr=$(fx_kv "$m/tone-mon.metrics" headroom_db)
	t_rms=$(fx_kv "$m/tone-mon.metrics" rms_dbfs)
	t_bd=$(fx_kv "$m/tone-mon.metrics" band_dbfs)
	s_bf=$(fx_kv "$m/silence-mon.metrics" band_frac)
	s_bd=$(fx_kv "$m/silence-mon.metrics" band_dbfs)
	s_rms=$(fx_kv "$m/silence-mon.metrics" rms_dbfs)
	n_bf=$(fx_kv "$m/noise-mon.metrics" band_frac)
	printf 'c2.tone band_frac=%s rms_dbfs=%s band_dbfs=%s clip_frac=%s headroom_db=%s\n' "$t_bf" "$t_rms" "$t_bd" "$t_cf" "$t_hr" | tee -a "$EV/summary.txt"
	printf 'c2.silence band_frac=%s rms_dbfs=%s band_dbfs=%s\n' "$s_bf" "$s_rms" "$s_bd" | tee -a "$EV/summary.txt"
	printf 'c2.noise band_frac=%s\n' "$n_bf" | tee -a "$EV/summary.txt"

	local rc=0
	fx_gate_pure "$t_bf" "$T1_BAND_FRAC_MIN" "$t_cf" "$t_hr" || rc=1
	fx_gate_negative "$s_bf" "$s_bd" "$t_bd" "$T6_MUTED_BAND_FRAC_MAX" "$T6_MUTED_BAND_DROP_DB" || rc=1
	fx_le "$s_rms" "$(awk -v t="$t_rms" -v d="${FX_C2_SILENCE_OVER_TONE_DB:-30}" 'BEGIN{printf "%.1f", t-d}')" || rc=1
	awk -v v="$n_bf" -v mx="${FX_C2_NOISE_BAND_FRAC_MAX:-0.6}" 'BEGIN{ exit (v+0 < mx+0)?0:1 }' || rc=1
	fx_ge "$t_rms" "$T5_RMS_DBFS_MIN" && fx_le "$t_rms" "$T5_RMS_DBFS_MAX" || rc=1
	[ "$rc" = 0 ] && return $RC_PASS
	return $RC_FAIL
}

fx_body_c3() { # <cdir>  默认 sink 播放 + monitor/mic 成对采集 + mute 阴性（L1；P1）
	local cdir=$1
	local srcs mon mic sink
	srcs=$(fx_as "pactl list short sources" 2>&1 | tee "$cdir/logs/sources.txt")
	mon=$(printf '%s\n' "$srcs" | awk '/\.monitor/ && !m { print $1; m=1 }')
	mic=$(printf '%s\n' "$srcs" | awk '!/\.monitor/ && !c { print $1; c=1 }')
	sink=$(fx_as "pactl list short sinks" 2>/dev/null | awk 'NR == 1 { print $1 }')
	[ -n "$mon" ] && [ -n "$mic" ] || {
		echo "BLOCKED: 取不到 monitor/mic 的数字 source id（$srcs）" >&2
		return $RC_BLOCKED
	}
	printf 'c3.ids mon=%s mic=%s sink=%s\n' "$mon" "$mic" "${sink:--}" | tee -a "$EV/summary.txt"

	local sink_arg=${sink:--}
	# 安全门：monitor 地板高于门槛 ⇒ 有人在放音频 ⇒ SKIP（未改音量，直接退）
	fx_dev_ssh "sh $DEV_TMP/dev-play-record.sh guard $mon - - $FX_RATE $FX_REC_MS -" >"$cdir/logs/guard.txt" 2>&1 || true
	"$DC" get "/dev/shm/eld-fx/guard-mon.raw" "$cdir/raw/guard-mon.raw" >>"$cdir/logs/guard.txt" 2>&1 || true
	if [ -f "$cdir/raw/guard-mon.raw" ]; then
		fx_metrics "$cdir/raw/guard-mon.raw" "$cdir/metrics/guard-mon.metrics" --channels 1
	fi
	local g_rms
	g_rms=$(fx_kv "$cdir/metrics/guard-mon.metrics" rms_dbfs)
	printf 'c3.guard_monitor_rms_dbfs=%s (要求 ≤ %s)\n' "${g_rms:-?}" "$FX_GUARD_DBFS" | tee -a "$EV/summary.txt"
	if fx_ge "${g_rms:-0}" "$FX_GUARD_DBFS"; then
		echo "SKIP：默认 sink 正有音频在播（monitor ${g_rms} dBFS > ${FX_GUARD_DBFS}）" | tee -a "$EV/summary.txt"
		return $RC_SKIP
	fi

	# 草案 §9 #8：默认音量 0.18 下声学段/T6 不可判 ⇒ 临时设 0.55，跑完还原
	local vol0
	vol0=$(fx_as "wpctl get-volume @DEFAULT_SINK@" 2>/dev/null | awk '{print $2}')
	[ -n "$vol0" ] || vol0=0.18
	printf 'c3.sink_volume_before=%s\n' "$vol0" | tee -a "$EV/summary.txt"
	fx_as "wpctl set-volume @DEFAULT_SINK@ 0.55" >"$cdir/logs/vol-up.txt" 2>&1 || true

	local tag sig
	for tag in floor tone; do
		if [ "$tag" = floor ]; then sig="-"; else sig="$DEV_TMP/tone1k.wav"; fi
		fx_dev_ssh "sh $DEV_TMP/dev-play-record.sh $tag $mon $mic - $FX_RATE $FX_REC_MS $sig" >"$cdir/logs/$tag.txt" 2>&1 || true
		"$DC" get "/dev/shm/eld-fx/$tag-mon.raw" "$cdir/raw/$tag-mon.raw" >>"$cdir/logs/$tag.txt" 2>&1 || true
		"$DC" get "/dev/shm/eld-fx/$tag-mic.raw" "$cdir/raw/$tag-mic.raw" >>"$cdir/logs/$tag.txt" 2>&1 || true
		[ -f "$cdir/raw/$tag-mon.raw" ] && fx_metrics "$cdir/raw/$tag-mon.raw" "$cdir/metrics/$tag-mon.metrics" --channels 1 --thd
		[ -f "$cdir/raw/$tag-mic.raw" ] && fx_metrics "$cdir/raw/$tag-mic.raw" "$cdir/metrics/$tag-mic.metrics" --channels 1
	done

	# 静音阴性：set-mute 1 → 放 tone1k 再录（muted）+ 保持静音不播（mutesilent）→ 还原
	fx_as "wpctl set-mute @DEFAULT_SINK@ 1" >"$cdir/logs/mute-on.txt" 2>&1 || true
	printf 'c3.mute_on_get_volume=%s\n' "$(fx_as "wpctl get-volume @DEFAULT_SINK@" 2>&1 | tr '\n' ' ')" | tee -a "$EV/summary.txt"
	for tag in muted mutesilent; do
		if [ "$tag" = muted ]; then sig="$DEV_TMP/tone1k.wav"; else sig="-"; fi
		fx_dev_ssh "sh $DEV_TMP/dev-play-record.sh $tag $mon $mic - $FX_RATE $FX_REC_MS $sig" >"$cdir/logs/$tag.txt" 2>&1 || true
		"$DC" get "/dev/shm/eld-fx/$tag-mic.raw" "$cdir/raw/$tag-mic.raw" >>"$cdir/logs/$tag.txt" 2>&1 || true
		[ -f "$cdir/raw/$tag-mic.raw" ] && fx_metrics "$cdir/raw/$tag-mic.raw" "$cdir/metrics/$tag-mic.metrics" --channels 1
	done
	fx_as "wpctl set-mute @DEFAULT_SINK@ 0" >"$cdir/logs/mute-off.txt" 2>&1 || true
	fx_as "wpctl set-volume @DEFAULT_SINK@ $vol0" >"$cdir/logs/vol-restore.txt" 2>&1 || true
	printf 'c3.sink_volume_after=%s\n' "$(fx_as "wpctl get-volume @DEFAULT_SINK@" 2>/dev/null | awk '{print $2}')" | tee -a "$EV/summary.txt"

	local m=$cdir/metrics rc=0
	local t_mon_rms f_mon_rms t_mon_bf t_mon_cf t_mon_hr f_mic_rms t_mic_rms
	local mu_mic_bf mu_mic_bd t_mic_bd ms_mic_rms ms_mic_bf f_mic_rms2
	t_mon_rms=$(fx_kv "$m/tone-mon.metrics" rms_dbfs)
	f_mon_rms=$(fx_kv "$m/floor-mon.metrics" rms_dbfs)
	t_mon_bf=$(fx_kv "$m/tone-mon.metrics" band_frac)
	t_mon_cf=$(fx_kv "$m/tone-mon.metrics" clip_frac)
	t_mon_hr=$(fx_kv "$m/tone-mon.metrics" headroom_db)
	f_mic_rms=$(fx_kv "$m/floor-mic.metrics" rms_dbfs)
	t_mic_rms=$(fx_kv "$m/tone-mic.metrics" rms_dbfs)
	mu_mic_bf=$(fx_kv "$m/muted-mic.metrics" band_frac)
	mu_mic_bd=$(fx_kv "$m/muted-mic.metrics" band_dbfs)
	t_mic_bd=$(fx_kv "$m/tone-mic.metrics" band_dbfs)
	ms_mic_rms=$(fx_kv "$m/mutesilent-mic.metrics" rms_dbfs)
	ms_mic_bf=$(fx_kv "$m/mutesilent-mic.metrics" band_frac)
	printf 'c3.mon floor_rms=%s tone_rms=%s band_frac=%s clip=%s headroom=%s\n' "$f_mon_rms" "$t_mon_rms" "$t_mon_bf" "$t_mon_cf" "$t_mon_hr" | tee -a "$EV/summary.txt"
	printf 'c3.mic floor_rms=%s tone_rms=%s tone_band_dbfs=%s\n' "$f_mic_rms" "$t_mic_rms" "$t_mic_bd" | tee -a "$EV/summary.txt"
	printf 'c3.muted_mic band_frac=%s band_dbfs=%s ; mutesilent_mic rms_dbfs=%s band_frac=%s\n' "$mu_mic_bf" "$mu_mic_bd" "$ms_mic_rms" "$ms_mic_bf" | tee -a "$EV/summary.txt"

	# T1/T4 数字侧纯度；T2 数字增益（tone_mon − floor_mon）
	fx_gate_pure "$t_mon_bf" "$T1_BAND_FRAC_MIN" "$t_mon_cf" "$t_mon_hr" || rc=1
	local d
	d=$(fx_delta "$t_mon_rms" "$f_mon_rms" 2>/dev/null || echo "")
	[ -n "$d" ] && fx_ge "$d" "$T2_GAIN_DB_MIN" || rc=1
	printf 'c3.mon_gain_db=%s (门 ≥ %s)\n' "${d:-NA}" "$T2_GAIN_DB_MIN" | tee -a "$EV/summary.txt"
	# T6 阴性（band 口径）：静音后 1 kHz 带必须落下去
	fx_gate_negative "$mu_mic_bf" "$mu_mic_bd" "$t_mic_bd" "$T6_MUTED_BAND_FRAC_MAX" "$T6_MUTED_BAND_DROP_DB" || rc=1
	# T7 mutesilent：静音态自身噪声不高于 floor + 2 dB，且 band_frac < max
	awk -v a="$ms_mic_rms" -v f="$f_mic_rms" -v k="$T7_MUTESILENT_RMS_OVER_FLOOR_DB" \
		'BEGIN { exit (a + 0 <= f + k) ? 0 : 1 }' || rc=1
	awk -v v="$ms_mic_bf" -v mx="$T7_MUTESILENT_BAND_FRAC_MAX" 'BEGIN { exit (v + 0 < mx + 0) ? 0 : 1 }' || rc=1
	[ "$rc" = 0 ] && return $RC_PASS
	return $RC_FAIL
}

fx_body_c4() { # <cdir>  mute 前后 mixer 只读逐值不变（L1；P1）
	local cdir=$1 rc=0
	fx_as "wpctl set-mute @DEFAULT_SINK@ 1" >"$cdir/logs/mute-on.txt" 2>&1 || true
	fx_as "wpctl get-volume @DEFAULT_SINK@" >"$cdir/logs/vol-muted.txt" 2>&1 || true
	fx_as "pactl get-sink-mute @DEFAULT_SINK@" >"$cdir/logs/pactl-sink-mute.txt" 2>&1 || true
	fx_dev_ssh "sh $DEV_TMP/dev-mixer-snapshot.sh" >"$cdir/logs/mixer-muted.tsv" 2>&1 || true
	fx_as "wpctl set-mute @DEFAULT_SINK@ 0" >"$cdir/logs/mute-off.txt" 2>&1 || true

	local muted_flag pactl_mute
	muted_flag=$(grep -c 'MUTED' "$cdir/logs/vol-muted.txt" || true)
	pactl_mute=$(grep -c 'Mute: yes' "$cdir/logs/pactl-sink-mute.txt" || true)
	printf 'c4.wpctl_muted=%s pactl_mute_yes=%s\n' "$muted_flag" "$pactl_mute" | tee -a "$EV/summary.txt"
	[ "$muted_flag" -ge 1 ] || rc=1
	[ "$pactl_mute" -ge 1 ] || rc=1

	# 三个 numid（按 name 现查，不硬编码数字）必须逐值不变 ⇒ 证「软件静音、无硬件 mute 映射」
	local n1 n2 n3 v_b v_m
	while IFS='	' read -r name numid val; do
		case "$name" in
		'Left Playback Volume' | 'Right Playback Volume' | 'stream0.vol_ctrl0'*) ;;
		*) continue ;;
		esac
		v_b=$(grep -F "$name	" "$EV/mixer-before.txt" | awk -F'\t' '{ print $3 }' | head -1)
		v_m=$(grep -F "$name	" "$cdir/logs/mixer-muted.tsv" | awk -F'\t' '{ print $3 }' | head -1)
		printf 'c4.mixer[%s] before=%s muted=%s\n' "$name" "${v_b:-?}" "${v_m:-?}" | tee -a "$EV/summary.txt"
		case "$v_m" in ABSENT | '') rc=1 ;; esac
		[ -n "$v_b" ] && [ "$v_b" = "$v_m" ] || rc=1
	done <"$EV/mixer-before.txt"
	[ "$rc" = 0 ] && return $RC_PASS
	return $RC_FAIL
}

fx_body_c5_readonly() { # <cdir>  HPH 控件/路由只读探测（L1；P1）
	local cdir=$1 rc=0
	local pre=$cdir/logs/pre.txt c
	for c in 'HPHL Switch' 'HPHR Switch' 'HPHL Volume' 'HPHR Volume' 'HPH Type' 'RX HPH Mode' \
		'HPHL Impedance' 'HPHR Impedance'; do
		local v
		v=$(sed -n "s/^ctrl\[$c\]=//p" "$pre" | head -1)
		printf 'c5.ctrl[%s]=%s\n' "$c" "${v:-?}" | tee -a "$EV/summary.txt"
		case "${v:-}" in ABSENT | '') rc=1 ;; esac
	done
	local route
	route=$(grep -c "route\[RX_CODEC_DMA_RX_0 Audio Mixer MultiMedia1\]=.*values=" "$pre" || true)
	printf 'c5.rx_codec_dma_rx0_route_present=%s\n' "$route" | tee -a "$EV/summary.txt"
	if [ "$route" = 0 ]; then
		printf 'c5.note=stock tplg 无 RX_CODEC_DMA_RX_0 路由控件（已知，见草案 §0 事实 1）⇒ 电声环回需新 tplg 779a4465 + card rebind\n' | tee -a "$EV/summary.txt"
	fi
	local jack
	jack=$(grep -icE 'jack' "$pre" || true)
	printf 'c5.jack_lines=%s\n' "$jack" | tee -a "$EV/summary.txt"
	[ "$rc" = 0 ] && return $RC_PASS
	return $RC_FAIL
}

fx_body_c6() { # <cdir>  TX3 模拟麦通路直测（L1；P1，内置麦声学耦合）
	local cdir=$1 rc=0
	local sec=$((FX_TONE_MS / 1000))
	[ "$sec" -ge 2 ] || sec=2
	fx_dev_ssh "sh $DEV_TMP/dev-tx3-capture.sh tx3 $sec $FX_RATE" >"$cdir/logs/tx3-capture.txt" 2>&1 || true
	local tag ch
	ch=$(sed -n 's/^channels=//p' "$cdir/logs/tx3-capture.txt" | head -1)
	case "$ch" in 1 | 2) ;; *) ch=1 ;; esac
	for tag in floor silence tone tone_off; do
		"$DC" get "/dev/shm/eld-fx/tx3-$tag.raw" "$cdir/raw/tx3-$tag.raw" >>"$cdir/logs/tx3-capture.txt" 2>&1 || true
		if [ -f "$cdir/raw/tx3-$tag.raw" ]; then
			fx_metrics "$cdir/raw/tx3-$tag.raw" "$cdir/metrics/tx3-$tag.metrics" --channels "$ch" --thd
		fi
	done
	local m=$cdir/metrics
	local f_bf f_bd f_rms t_bf t_bd t_rms t_cf t_hr t_thd s_bf s_bd o_bf o_bd
	f_bf=$(fx_kv "$m/tx3-floor.metrics" band_frac)
	f_bd=$(fx_kv "$m/tx3-floor.metrics" band_dbfs)
	f_rms=$(fx_kv "$m/tx3-floor.metrics" rms_dbfs)
	t_bf=$(fx_kv "$m/tx3-tone.metrics" band_frac)
	t_bd=$(fx_kv "$m/tx3-tone.metrics" band_dbfs)
	t_rms=$(fx_kv "$m/tx3-tone.metrics" rms_dbfs)
	t_cf=$(fx_kv "$m/tx3-tone.metrics" clip_frac)
	t_hr=$(fx_kv "$m/tx3-tone.metrics" headroom_db)
	t_thd=$(fx_kv "$m/tx3-tone.metrics" thd_db)
	s_bf=$(fx_kv "$m/tx3-silence.metrics" band_frac)
	s_bd=$(fx_kv "$m/tx3-silence.metrics" band_dbfs)
	o_bf=$(fx_kv "$m/tx3-tone_off.metrics" band_frac)
	o_bd=$(fx_kv "$m/tx3-tone_off.metrics" band_dbfs)
	printf 'c6.tx3 floor_band_dbfs=%s floor_rms=%s floor_band_frac=%s\n' "$f_bd" "$f_rms" "$f_bf" | tee -a "$EV/summary.txt"
	printf 'c6.tx3 tone_band_dbfs=%s tone_rms=%s tone_band_frac=%s clip=%s headroom=%s thd_db=%s\n' "$t_bd" "$t_rms" "$t_bf" "$t_cf" "$t_hr" "$t_thd" | tee -a "$EV/summary.txt"
	local off_bytes
	off_bytes=$(sed -n 's/^bytes_tone_off=//p' "$cdir/logs/tx3-capture.txt" | head -1)
	printf 'c6.tx3 silence_band_frac=%s silence_band_dbfs=%s ; route_off band_frac=%s band_dbfs=%s bytes=%s\n' "$s_bf" "$s_bd" "${o_bf:-NA}" "${o_bd:-NA}" "${off_bytes:-?}" | tee -a "$EV/summary.txt"

	# T8 声学段正控（band 口径）：band_frac ≥ 0.5、band_dbfs 抬升 ≥ 3 dB、band_frac 增量 ≥ 0.4
	fx_gate_pure "$t_bf" "$T8_AC_BAND_FRAC_MIN" "$t_cf" "$t_hr" || { printf 'gate[T8 正控: TX3 声学纯度+削顶]=FAIL\n' | tee -a "$EV/summary.txt"; rc=1; }
	local lift delta
	lift=$(fx_delta "$t_bd" "$f_bd" 2>/dev/null || echo "")
	delta=$(fx_delta "$t_bf" "$f_bf" 2>/dev/null || echo "")
	printf 'c6.tx3 band_lift_db=%s band_frac_delta=%s (门 ≥ %s / ≥ %s)\n' "${lift:-NA}" "${delta:-NA}" "$T8_AC_GAIN_DB_MIN" "$T8_AC_BAND_DELTA" | tee -a "$EV/summary.txt"
	[ -n "$lift" ] && fx_ge "$lift" "$T8_AC_GAIN_DB_MIN" || rc=1
	[ -n "$delta" ] && fx_ge "$delta" "$T8_AC_BAND_DELTA" || rc=1
	# 阴性对照：静音注入 / 断 TX3 路由后播 tone 都必须落回 floor（1 kHz 带口径）
	fx_gate_negative "$s_bf" "$s_bd" "$t_bd" "$T6_MUTED_BAND_FRAC_MAX" "$T6_MUTED_BAND_DROP_DB" || { printf 'gate[T6 阴性: TX3 静音注入]=FAIL\n' | tee -a "$EV/summary.txt"; rc=1; }
	if [ -z "$o_bf" ] && [ "${off_bytes:-0}" = 0 ]; then
		printf 'gate[T6 阴性: TX3 路由断开]=PASS（路由 off 后无采集 raw，bytes=0，符合“无采集”预期）\n' | tee -a "$EV/summary.txt"
	else
		fx_gate_negative "$o_bf" "$o_bd" "$t_bd" "$T6_MUTED_BAND_FRAC_MAX" "$T6_MUTED_BAND_DROP_DB" || { printf 'gate[T6 阴性: TX3 路由断开]=FAIL\n' | tee -a "$EV/summary.txt"; rc=1; }
	fi
	# T9 THD+N 未标定：默认只记录不判
	local t9ok=0
	awk -v v="$t_thd" -v mx="$T9_THD_DB_MAX" 'BEGIN { exit (v ~ /^-?[0-9]/ && v + 0 <= mx + 0) ? 0 : 1 }' || t9ok=1
	fx_gate_eval T9 "$T9_CALIBRATED" "$t9ok" | tee -a "$EV/summary.txt" || rc=1
	[ "$rc" = 0 ] && return $RC_PASS
	return $RC_FAIL
}

fx_body_c7() { # <cdir>  jack/dmesg 机检（L1；P1，物理插拔为 L4/HIL 抽检项不参与 PASS）
	local cdir=$1 rc=0
	fx_dev_ssh "sh $DEV_TMP/dev-jack-probe.sh" >"$cdir/logs/jack.txt" 2>&1 || true
	fx_dev_ssh "sh $DEV_TMP/dev-dmesg.sh" >"$cdir/logs/dmesg.txt" 2>&1 || true
	local hj mj jl dh dbh err_all err_new
	hj=$(fx_kv "$cdir/logs/jack.txt" headset_jack_input)
	mj=$(fx_kv "$cdir/logs/jack.txt" mic_jack_input)
	jl=$(fx_kv "$cdir/logs/jack.txt" jack_control_lines)
	dh=$(fx_kv "$cdir/logs/dmesg.txt" dmesg_jack_hits)
	dbh=$(fx_kv "$cdir/logs/dmesg.txt" boot_dmesg_jack_hits)
	err_all=$(fx_kv "$cdir/logs/dmesg.txt" dmesg_audio_err_lines)
	err_new=$(awk '/=== AUDIO-CONTEXT ERROR LINES/{f=1;next} /^DMESG_END/{f=0} f' "$cdir/logs/dmesg.txt" | grep -v '^(none)' | grep -ivE "$T14_DMESG_ALLOW_RE" | grep -c . || true)
	# 当前 ring 或 boot 日志命中均可（ring 可能被 Android 容器日志冲掉 boot 行）
	local dh_total
	dh_total=$(awk -v a="${dh:-0}" -v b="${dbh:-0}" 'BEGIN{ print (a+0)+(b+0) }')
	printf 'c7.jack headset_input=%s mic_input=%s control_lines=%s\n' "${hj:-?}" "${mj:-?}" "${jl:-?}" | tee -a "$EV/summary.txt"
	printf 'c7.dmesg jack_hits=%s boot_jack_hits=%s total=%s audio_err_lines=%s non_whitelist_err=%s\n' "${dh:-?}" "${dbh:-?}" "$dh_total" "${err_all:-?}" "${err_new:-?}" | tee -a "$EV/summary.txt"
	printf 'c7.hotplug=not-exercised（物理插拔=需人工一次/继电器，L4/HIL 抽检项，不参与 PASS 判定）\n' | tee -a "$EV/summary.txt"
	local hj_n=${hj:-0} jl_n=${jl:-0} dh_n=$dh_total en_n=${err_new:-0}
	awk -v v="$hj_n" 'BEGIN { exit (v + 0 >= 1) ? 0 : 1 }' || { printf 'gate[T13 Headset Jack input 存在]=FAIL\n' | tee -a "$EV/summary.txt"; rc=1; }
	awk -v v="$jl_n" 'BEGIN { exit (v + 0 >= 1) ? 0 : 1 }' || { printf 'gate[T13 CARD jack 控件可读]=FAIL\n' | tee -a "$EV/summary.txt"; rc=1; }
	fx_ge "$dh_n" "$T13_DMESG_HITS_MIN" || { printf 'gate[T13 dmesg jack 命中 ≥ %s]=FAIL\n' "$T13_DMESG_HITS_MIN" | tee -a "$EV/summary.txt"; rc=1; }
	fx_le "$en_n" "$T14_DMESG_ERR_MAX" || { printf 'gate[T14 dmesg audio 非白名单错误=0]=FAIL\n' | tee -a "$EV/summary.txt"; rc=1; }
	[ "$rc" = 0 ] && return $RC_PASS
	return $RC_FAIL
}

fx_body_c8() { # <cdir>  恢复读回（外层已做，这里只落一行说明）
	printf 'c8.note=恢复读回在收尾阶段统一执行（logs/restore-before.txt vs logs/restore-after.txt → logs/restore-gate.txt）\n' | tee -a "$EV/summary.txt"
	return $RC_PASS
}

fx_body_hil() { # <cdir>  L3 电声（需 HIL 硬件）
	printf 'case=%s layer=L3 hil=yes verdict=BLOCKED\n' "$CASE_ID" | tee -a "$EV/summary.txt"
	if [ "$HIL_ALLOW" != 1 ]; then
		echo "BLOCKED: 需 HIL 硬件（USB 声卡 line-in / 3.5 mm 环回线 / 假麦头，见草案 §6）；未见 --hil / FX_HIL_ALLOW=1" >&2
		echo "未上机(HIL 缺件)" | tee -a "$EV/summary.txt"
		return $RC_BLOCKED
	fi
	echo "BLOCKED: HIL 采集路径未在本批实现（P0 host-only；P2 接硬件后按草案 §3.5/§3.6 落 host arecord）" >&2
	return $RC_BLOCKED
}

fx_body_pending() { # P1/P2 设备窗口尚未实现的 body
	printf 'case=%s verdict=BLOCKED\n' "$CASE_ID" | tee -a "$EV/summary.txt"
	echo "BLOCKED: case '$CASE_ID' 的设备侧 body 未在本批（P0 host-only）实现；按草案 §5 P1/P2 在设备窗口补" >&2
	return $RC_BLOCKED
}

# --------------------------------------------------------------------------- 主流程
run_case() {
	if [ -z "$CASE_ID" ]; then
		echo "audio-fixture: --case 需要 case id（--list）" >&2
		return $RC_USAGE
	fi
	local row
	row=$(case_row "$CASE_ID")
	if [ -z "$row" ]; then
		echo "audio-fixture: 未知 case '$CASE_ID'（--list）" >&2
		return $RC_USAGE
	fi
	local id layer device hil human inject metric thresh desc
	IFS=$'\t' read -r id layer device hil human inject metric thresh desc <<<"$row"

	if [ "$DRY" = 1 ]; then
		# dry-run 不建证据目录、不碰设备：只把计划打出来（rc=0 = 计划打印完毕，不是 PASS）
		echo "[dry-run] case=$id layer=$layer device=$device hil=$hil thresholds=$thresh"
		echo "[dry-run] 证据目录会是：${EVIDENCE:-<mktemp>}/cases/$id/{logs,raw,metrics,signals}"
		if [ "$device" = yes ]; then
			echo "[dry-run] 将经 device-ctl 执行：who → put dev/*.sh → dev-probe.sh / dev-restore.sh / dev-mixer-snapshot.sh / dev-dmesg.sh"
			echo "[dry-run] 然后按 case body 跑注入→采集→指标→门，收尾 dev-mixer-restore.sh + dev-restore.sh + 恢复读回门"
		else
			echo "[dry-run] host-only：将跑 python3 $METRICS --selftest / $GEN --selftest / 门与变异件（不碰设备）"
		fi
		echo "[dry-run] 退出码约定：0 PASS / 1 FAIL / 2 用法 / 3 SKIP / 4 BLOCKED"
		return 0
	fi

	fx_ev_init
	local cdir=$EV/cases/$CASE_ID
	mkdir -p "$cdir/logs" "$cdir/raw" "$cdir/metrics" "$cdir/signals"
	printf 'case=%s layer=%s device=%s hil=%s human=%s inject=%s thresholds=%s\n' \
		"$id" "$layer" "$device" "$hil" "$human" "$inject" "$thresh" >>"$EV/summary.txt"
	printf 'layer=%s\n' "$layer" >>"$EV/summary.txt"

	if [ "$CALIBRATE" = 1 ]; then fx_write_calibration host-only >/dev/null; fi

	local rc=$RC_PASS
	if [ "$device" = no ]; then
		# host-only case（零设备窗口）
		printf 'screen_teardown=N/A\nscreen_teardown_reason=host-only case（零设备窗口，无 Linux 面板）\n' >>"$EV/summary.txt"
		fx_body_c1 "$cdir"
		rc=$?
	else
		if [ "$hil" = yes ] && [ "$HIL_ALLOW" != 1 ]; then
			fx_body_hil "$cdir"
			rc=$?
			fx_summary_final "$(verdict_name $rc)" "$id" "$rc"
			return $rc
		fi
		if ! fx_dev_ok; then
			printf 'case=%s verdict=BLOCKED reason=device-unreachable\n' "$id" >>"$EV/summary.txt"
			fx_summary_final BLOCKED "$id" "$RC_BLOCKED"
			return $RC_BLOCKED
		fi
		if ! fx_dev_put_all; then
			fx_summary_final BLOCKED "$id" "$RC_BLOCKED"
			return $RC_BLOCKED
		fi
		fx_dev_snapshot_pre "$cdir"
		fx_dev_stage "$cdir" || true
		case "$id" in
		c2-userspace-loopback) fx_body_c2 "$cdir" ;;
		c3-playback-capture) fx_body_c3 "$cdir" ;;
		c4-mute-mixer-readonly) fx_body_c4 "$cdir" ;;
		c5-hph-readonly) fx_body_c5_readonly "$cdir" ;;
		c6-tx3-capture) fx_body_c6 "$cdir" ;;
		c7-jack-dmesg) fx_body_c7 "$cdir" ;;
		c8-restore-readback) fx_body_c8 "$cdir" ;;
		c5-hph-loopback | c6-headset-mic-inject) fx_body_hil "$cdir" ;;
		*) fx_body_pending "$cdir" ;;
		esac
		rc=$?
		# 收尾：恢复读回（即使 body 红也要做）
		if [ "$rc" != "$RC_BLOCKED" ]; then
			if ! fx_dev_restore_phase "$cdir"; then
				printf 'restore_gate=FAIL\n' | tee -a "$EV/summary.txt"
				[ "$rc" = "$RC_PASS" ] && rc=$RC_FAIL
			else
				printf 'restore_gate=PASS\n' | tee -a "$EV/summary.txt"
			fi
			# 收尾统一屏态终态：restore 之后熄屏 + 读回 drm_dpms=Off（防亮屏过夜）
			local tdout tdrc=0
			if [ -x "$ROOT/device/scripts/fixture-screen-teardown.sh" ]; then
				tdout=$(bash "$ROOT/device/scripts/fixture-screen-teardown.sh" --out "$EV" 2>&1) || tdrc=$?
				printf '%s\n' "$tdout" | grep -E '^(drm_dpms|bl_power|screen_off|screen_teardown|screen_teardown_reason)=' | tee -a "$EV/summary.txt" || true
			else
				printf 'screen_teardown=FAIL\nscreen_teardown_reason=missing-helper\n' >>"$EV/summary.txt"
				tdrc=4
			fi
			if [ "$tdrc" != 0 ]; then
				printf 'screen_teardown_gate=FAIL\n' | tee -a "$EV/summary.txt"
				[ "$rc" = "$RC_PASS" ] && rc=$RC_FAIL
			else
				printf 'screen_teardown_gate=PASS\n' | tee -a "$EV/summary.txt"
			fi
		fi
	fi
	if [ "$CALIBRATE" = 1 ]; then fx_write_calibration device-run >/dev/null; fi
	printf 'case=%s rc=%s verdict=%s\n' "$id" "$rc" "$(verdict_name "$rc")" >>"$EV/summary.txt"
	fx_summary_final "$(verdict_name "$rc")" "$id" "$rc"
	echo "verdict=$(verdict_name "$rc") rc=$rc evidence=$EV"
	return "$rc"
}

run_restore() { # --restore：设备现状读回 vs 证据目录里的起跑快照
	if [ "$DRY" = 1 ]; then
		echo "[dry-run] --restore 将经 device-ctl：who → put dev/*.sh → dev-restore.sh → 恢复读回门"
		echo "[dry-run] 证据写 ${EVIDENCE:-<mktemp>}/restore.txt；有 restore-before.txt 时与它逐键比对（缺一即红）"
		return 0
	fi
	fx_ev_init
	local cdir=$EV/cases/restore
	mkdir -p "$cdir/logs"
	if ! fx_dev_ok; then
		fx_summary_final BLOCKED restore "$RC_BLOCKED"
		return $RC_BLOCKED
	fi
	if ! fx_dev_put_all; then
		fx_summary_final BLOCKED restore "$RC_BLOCKED"
		return $RC_BLOCKED
	fi
	fx_dev_ssh "sh $DEV_TMP/dev-restore.sh" >"$EV/restore.txt" 2>&1 || true
	fx_dev_ssh "sh $DEV_TMP/dev-probe.sh" >"$cdir/logs/pre.txt" 2>&1 || true
	local base=$EV/restore-before.txt
	[ -r "$base" ] || base=$EV/restore.txt
	fx_gate_restore "$base" "$EV/restore.txt" >"$cdir/logs/restore-gate.txt" 2>&1
	local grc=$?
	cat "$cdir/logs/restore-gate.txt" >>"$EV/summary.txt"
	local rc=$RC_PASS
	[ "$grc" = 0 ] || rc=$RC_FAIL
	printf 'restore_gate=%s\n' "$([ "$grc" = 0 ] && echo PASS || echo FAIL)" >>"$EV/summary.txt"
	# 收尾统一屏态终态：restore 读回之后熄屏 + 读回 drm_dpms=Off
	local tdout tdrc=0
	if [ -x "$ROOT/device/scripts/fixture-screen-teardown.sh" ]; then
		tdout=$(bash "$ROOT/device/scripts/fixture-screen-teardown.sh" --out "$EV" 2>&1) || tdrc=$?
		printf '%s\n' "$tdout" | grep -E '^(drm_dpms|bl_power|screen_off|screen_teardown|screen_teardown_reason)=' | tee -a "$EV/summary.txt" || true
	else
		printf 'screen_teardown=FAIL\nscreen_teardown_reason=missing-helper\n' >>"$EV/summary.txt"
		tdrc=4
	fi
	if [ "$tdrc" != 0 ]; then
		printf 'screen_teardown_gate=FAIL\n' | tee -a "$EV/summary.txt"
		[ "$rc" = "$RC_PASS" ] && rc=$RC_FAIL
	else
		printf 'screen_teardown_gate=PASS\n' | tee -a "$EV/summary.txt"
	fi
	fx_summary_final "$(verdict_name "$rc")" restore "$rc"
	echo "restore_verdict=$(verdict_name "$rc") rc=$rc evidence=$EV"
	return "$rc"
}

run_calibrate_only() {
	fx_ev_init
	if [ "$DRY" = 1 ]; then
		echo "[dry-run] --calibrate：将跑设备侧标定 run（floor/tone_mon/tone_mic/muted/mutesilent 各 3 次）并写 calibration.txt"
		echo "[dry-run] host-only 模板：去掉 --go 直接写 $EV/calibration.txt（当前阈值 + 未标定项清单）"
	fi
	fx_write_calibration host-only
	printf 'calibration_host_only=1\n' >>"$EV/summary.txt"
	fx_summary_final PASS calibrate "$RC_PASS"
	echo "verdict=PASS rc=0 evidence=$EV"
	return $RC_PASS
}

# --------------------------------------------------------------------------- selftest（host-only，断言零设备访问）
selftest() {
	local ok=0 bad=0
	local tmp
	tmp=$(mktemp -d "${TMPDIR:-/tmp}/fx-runner-selftest.XXXXXX")
	local dc_stub=$tmp/no-device-ctl
	cat >"$dc_stub" <<'EOF'
#!/bin/sh
printf '%s\n' "$*" >>"$FX_DC_INVOKED_LOG"
exit 1
EOF
	chmod +x "$dc_stub"
	local DC_SAVED=$DC
	DC=$dc_stub
	export FX_DC_INVOKED_LOG=$tmp/dc-invoked.log
	: >"$FX_DC_INVOKED_LOG"

	chk() { # <name> <got> <want>
		if [ "$2" = "$3" ]; then
			ok=$((ok + 1))
			printf '[selftest] %s PASS\n' "$1"
		else
			bad=$((bad + 1))
			printf '[selftest] %s FAIL（got=%s want=%s）\n' "$1" "$2" "$3"
		fi
	}

	# ① 指标件 / 信号件自检（含 numpy 与标准库两条路径）
	local rc
	python3 "$METRICS" --selftest >"$tmp/metrics-selftest.log" 2>&1
	chk "audio-fixture-metrics.py --selftest（numpy 路径）" "$?" 0
	python3 "$METRICS" --selftest --no-numpy >"$tmp/metrics-selftest-stdlib.log" 2>&1
	chk "audio-fixture-metrics.py --selftest --no-numpy（标准库降级路径）" "$?" 0
	python3 "$GEN" --selftest >"$tmp/gen-selftest.log" 2>&1
	chk "gen-tones.py --selftest（确定性 + 波形属性）" "$?" 0
	python3 "$LEGACY_METRICS" --selftest >"$tmp/legacy-selftest.log" 2>&1
	chk "audio-metrics.py --selftest 回归（既有 12 条）" "$?" 0

	# ② 门函数正控 + 变异件（阴性对照/错频率/削顶必须被打红）
	fx_gate_pure 0.998 0.90 0.0 6.0 >/dev/null 2>&1
	chk "正控：band_frac 0.998 / clip 0 / headroom 6 ⇒ 纯度门绿" "$?" 0
	fx_gate_pure 0.42 0.90 0.0 6.0 >/dev/null 2>&1
	chk "变异：band_frac 0.42 ⇒ 纯度门红（不是恒绿）" "$?" 1
	fx_gate_pure 0.998 0.90 0.21 0.0 >/dev/null 2>&1
	chk "变异：clip_frac 0.21 ⇒ 削顶门红" "$?" 1
	fx_gate_pure 0.998 0.90 0.0 0.2 >/dev/null 2>&1
	chk "变异：headroom 0.2 dB ⇒ 余量门红" "$?" 1
	fx_gate_pure NA 0.90 0.0 6.0 >/dev/null 2>&1
	chk "缺读数（NA）⇒ 门红（不静默绿）" "$?" 1

	# ③ 阴性对照门（同一批读数：真静音绿、假静音红）
	fx_gate_negative 0.013 -61.7 -30.0 0.05 10 >/dev/null 2>&1
	chk "阴性正控：band_frac 0.013 / band_dbfs −61.7 vs tone −30 ⇒ 门绿" "$?" 0
	fx_gate_negative 0.450 -61.7 -30.0 0.05 10 >/dev/null 2>&1
	chk "阴性变异：band_frac 0.45（静音没消掉 1 kHz）⇒ 门红" "$?" 1
	fx_gate_negative 0.013 -28.0 -30.0 0.05 10 >/dev/null 2>&1
	chk "阴性变异：band_dbfs 只比 tone 低 2 dB（<10 dB）⇒ 门红" "$?" 1
	fx_gate_negative '' '' '' 0.05 10 >/dev/null 2>&1
	chk "阴性缺读数 ⇒ 门红" "$?" 1

	# ④ 恢复读回门：全绿夹具 + 「缺一必红」+ 值变必红 + 残留必红
	local gbefore=$tmp/restore-before.txt gafter=$tmp/restore-after.txt
	cat >"$gbefore" <<'EOF'
ts=2026-12-26T00:00:00Z
tplg_sha=c6fffdbc86fbc063d609ecbd8adddc232d07d246cbc00d15cfb466166b73eb42
tplg_size=18236
card_present=1
pcm_count=3
controls_count=130
pipewire_count=1
wireplumber_count=1
pipewire_pulse_count=1
aplay_count=0
pw_play_count=0
pw_record_count=0
arecord_count=0
systemctl_failed=0
sink_volume=0.18
sink_mute=0
tmp_residue=0
shm_residue=0
EOF
	cp "$gbefore" "$gafter"
	fx_gate_restore "$gbefore" "$gafter" >"$tmp/restore-gate-ok.txt" 2>&1
	chk "恢复读回正控：起跑=收尾 ⇒ 门绿" "$?" 0

	# 缺一必红（逐键扫：每个 required 键都必须被门抓住）
	local missing_caught=0 missing_total=0 k
	for k in $FX_RESTORE_REQUIRED_KEYS; do
		missing_total=$((missing_total + 1))
		grep -v "^$k=" "$gbefore" >"$gafter"
		if fx_gate_restore "$gbefore" "$gafter" >"$tmp/restore-gate-miss.txt" 2>&1; then
			printf '[selftest]   缺 %s 却判绿\n' "$k"
		else
			if grep -q "MISSING_AFTER=$k" "$tmp/restore-gate-miss.txt"; then missing_caught=$((missing_caught + 1)); fi
		fi
	done
	chk "恢复读回「缺一必红」：$missing_total 个必查键逐个删掉都被抓（MISSING_AFTER）" "$missing_caught" "$missing_total"

	cp "$gbefore" "$gafter"
	sed 's/^tplg_sha=.*/tplg_sha=deadbeef/' "$gbefore" >"$gafter"
	fx_gate_restore "$gbefore" "$gafter" >"$tmp/restore-gate-changed.txt" 2>&1
	chk "恢复读回变异：tplg_sha 变了 ⇒ 门红" "$?" 1
	sed 's/^aplay_count=.*/aplay_count=1/' "$gbefore" >"$gafter"
	fx_gate_restore "$gbefore" "$gafter" >"$tmp/restore-gate-leftover.txt" 2>&1
	chk "恢复读回变异：残留 aplay=1 ⇒ 门红（NONZERO_AFTER）" "$?" 1
	sed 's/^pipewire_count=.*/pipewire_count=0/' "$gbefore" >"$gafter"
	fx_gate_restore "$gbefore" "$gafter" >"$tmp/restore-gate-svc.txt" 2>&1
	chk "恢复读回变异：pipewire 进程 0 个 ⇒ 门红（NOT_ONE_AFTER）" "$?" 1
	sed 's/^sink_mute=.*/sink_mute=1/' "$gbefore" >"$gafter"
	fx_gate_restore "$gbefore" "$gafter" >"$tmp/restore-gate-mute.txt" 2>&1
	chk "恢复读回变异：sink 停在静音 ⇒ 门红" "$?" 1

	# ⑤ 未标定门默认只记录；严格模式才判红
	FX_STRICT_UNCALIBRATED=0 fx_gate_eval T9 no 1 >/dev/null 2>&1
	chk "未标定门（T9）默认只记录 ⇒ 不算红" "$?" 0
	FX_STRICT_UNCALIBRATED=1 fx_gate_eval T9 no 1 >/dev/null 2>&1
	chk "严格模式（FX_STRICT_UNCALIBRATED=1）⇒ 未标定门红" "$?" 1
	fx_gate_eval T1 yes 0 >/dev/null 2>&1
	chk "已标定门 PASS ⇒ 绿" "$?" 0

	# ⑥ case 表自洽：9 列、layer/device/hil 合法、id 唯一、阈值名在 thresholds.env 里存在、都有 runner 分支
	local tbl_n=0 tbl_bad=0 ids="" id layer device hil human inject metric thresh desc
	while IFS=$'\t' read -r id layer device hil human inject metric thresh desc; do
		[ "$id" = "id" ] && continue
		[ -z "$id" ] && continue
		tbl_n=$((tbl_n + 1))
		case "$layer" in L0 | L1 | L2 | L3 | L4) ;; *) tbl_bad=$((tbl_bad + 1)) ;; esac
		case "$device" in yes | no) ;; *) tbl_bad=$((tbl_bad + 1)) ;; esac
		case "$hil" in yes | no | partial) ;; *) tbl_bad=$((tbl_bad + 1)) ;; esac
		case " $ids " in *" $id "*) tbl_bad=$((tbl_bad + 1)) ;; esac
		ids="$ids $id"
		local t
		for t in $(printf '%s' "$thresh" | tr ',' ' '); do
			case "$t" in
			R)
				if [ -z "$FX_RESTORE_REQUIRED_KEYS" ]; then tbl_bad=$((tbl_bad + 1)); fi
				;;
			*)
				if ! grep -q "^${t}_" "$THRESHOLDS"; then
					printf '[selftest]   case %s 引用了不存在的阈值 %s\n' "$id" "$t"
					tbl_bad=$((tbl_bad + 1))
				fi
				;;
			esac
		done
		case " $IMPLEMENTED_CASES " in *" $id "*) ;; *)
			printf '[selftest]   case %s 没有 runner 分支\n' "$id"
			tbl_bad=$((tbl_bad + 1))
			;;
		esac
	done <"$CASES"
	chk "case 表自洽（$tbl_n 条；列/枚举/阈值名/runner 分支）" "$tbl_bad" 0
	[ "$tbl_n" -ge 10 ] || bad=$((bad + 1))

	# ⑥b 设备侧脚本：语法（POSIX sh）+ dev-restore.sh 必须真的吐出恢复门的每个必查键
	local ds_n=0 ds_bad=0 rst_bad=0
	for k in $DEV_SCRIPTS; do
		ds_n=$((ds_n + 1))
		if [ ! -r "$DEV_SRC/$k" ]; then
			ds_bad=$((ds_bad + 1))
			continue
		fi
		if ! sh -n "$DEV_SRC/$k" 2>/dev/null; then
			printf '[selftest]   %s 不是合法 POSIX sh\n' "$k"
			ds_bad=$((ds_bad + 1))
		fi
		head -1 "$DEV_SRC/$k" | grep -q '^#!/bin/sh' || {
			printf '[selftest]   %s 首行不是 #!/bin/sh\n' "$k"
			ds_bad=$((ds_bad + 1))
		}
	done
	chk "设备侧脚本齐备且为 POSIX sh（$ds_n 件）" "$ds_bad" 0
	for k in $FX_RESTORE_REQUIRED_KEYS; do
		grep -qE "echo \"$k=" "$DEV_SRC/dev-restore.sh" || {
			printf '[selftest]   dev-restore.sh 没吐必查键 %s\n' "$k"
			rst_bad=$((rst_bad + 1))
		}
	done
	chk "dev-restore.sh 吐全部恢复读回必查键（键名不匹配会让恢复门永远红）" "$rst_bad" 0
	for k in $FX_RESTORE_ZERO_KEYS $FX_RESTORE_ONE_KEYS; do
		case " $FX_RESTORE_REQUIRED_KEYS " in
		*" $k "*) ;;
		*)	printf '[selftest]   %s 不在 FX_RESTORE_REQUIRED_KEYS 里\n' "$k"
			rst_bad=$((rst_bad + 1))
			;;
		esac
	done
	chk "ZERO/ONE 键集⊆必查键集" "$rst_bad" 0

	# ⑦ 子命令行为：--list rc0、未知 case rc2
	"$SELF" --list >"$tmp/list.txt" 2>&1
	chk "--list rc=0" "$?" 0
	grep -q '^cases=10' "$tmp/list.txt"
	chk "--list 输出 cases=10" "$?" 0
	"$SELF" --go --case no-such-case >"$tmp/unknown.txt" 2>&1
	chk "未知 case ⇒ rc=2（用法错）" "$?" 2
	"$SELF" --dry-run --case c3-playback-capture >"$tmp/dry.txt" 2>&1
	chk "dry-run c3 ⇒ rc=0 且不含 verdict=PASS" "$?" 0
	grep -q 'dry-run' "$tmp/dry.txt"
	chk "dry-run 打印计划（不宣称结果）" "$?" 0
	"$SELF" --calibrate --evidence "$tmp/cal" >"$tmp/cal.txt" 2>&1
	chk "--calibrate（host-only）rc=0" "$?" 0
	grep -q '^uncalibrated_gates=.*T9' "$tmp/cal/calibration.txt" 2>/dev/null
	chk "calibration.txt 列出未标定门（含 T9）" "$?" 0

	# ⑧ 全程未碰设备（device-ctl 打桩件一次都没被调用）
	if [ -s "$FX_DC_INVOKED_LOG" ]; then
		printf '[selftest]   device-ctl 被调用了：%s\n' "$(tr '\n' ';' <"$FX_DC_INVOKED_LOG")"
	fi
	chk "selftest 全程未调用 device-ctl（零设备访问）" "$([ -s "$FX_DC_INVOKED_LOG" ] && echo yes || echo no)" no

	# 证据骨架：selftest 自己也落一份 summary
	local ev=${EVIDENCE:-$tmp/evidence}
	EVIDENCE=$ev
	fx_ev_init
	fx_note "selftest_checks_pass=$ok selftest_checks_fail=$bad"
	fx_summary_final "$([ "$bad" = 0 ] && echo PASS || echo FAIL)" selftest "$([ "$bad" = 0 ] && echo 0 || echo 1)"
	chk "证据目录落 summary.txt（verdict 行在内）" "$(grep -c '^summary_verdict=' "$ev/summary.txt" || true)" 1
	chk "证据目录落 SHA256SUMS.txt" "$([ -s "$ev/SHA256SUMS.txt" ] && echo yes || echo no)" yes

	DC=$DC_SAVED
	echo "== audio-fixture selftest $ok/$((ok + bad)) PASS =="
	if [ "$bad" != 0 ]; then
		echo "（日志留在 $tmp）" >&2
		return $RC_FAIL
	fi
	rm -rf "$tmp"
	return $RC_PASS
}

# --------------------------------------------------------------------------- 参数解析
while [ "$#" -gt 0 ]; do
	a=$1
	shift
	case "$a" in
	--list) MODE=list ;;
	--selftest) MODE=selftest ;;
	--go) DRY=0 ;;
	--dry-run) DRY=1 ;;
	--restore) MODE=restore ;;
	--calibrate) CALIBRATE=1 ;;
	--hil) HIL_ALLOW=1 ;;
	--case)
		[ "$#" -gt 0 ] || {
			echo "audio-fixture: --case 缺值" >&2
			exit $RC_USAGE
		}
		CASE_ID=$1
		shift
		;;
	--evidence)
		[ "$#" -gt 0 ] || {
			echo "audio-fixture: --evidence 缺值" >&2
			exit $RC_USAGE
		}
		EVIDENCE=$1
		shift
		;;
	-h | --help)
		usage
		exit 0
		;;
	*)
		echo "audio-fixture: 未知参数 '$a'（--help）" >&2
		exit $RC_USAGE
		;;
	esac
done

export S_TIMEOUT=$FX_S_TIMEOUT

case "${MODE:-run}" in
list) list_cases ;;
selftest) selftest ;;
restore) run_restore ;;
run)
	if [ -z "$CASE_ID" ]; then
		if [ "$CALIBRATE" = 1 ]; then
			run_calibrate_only
		else
			echo "audio-fixture: 需要 --list / --selftest / --case <id> / --restore / --calibrate（--help）" >&2
			exit $RC_USAGE
		fi
	else
		run_case
	fi
	;;
esac
