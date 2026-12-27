#!/bin/bash
# audio-path-verdict.sh — 「听见」的机器代理：扬声器 → 空气 → 麦克风这条链真的在工作（T80 真空⑤）
#
# 为什么要它（`TASKS/next/T80.md` 真空⑤「主观『看见/听见』验收」）：
#   改功放/编解码/路由/tplg 之后，目前只能靠人贴耳朵听「有没有声音、有没有杂音」。
#   本脚本把这件事拆成三段可量的东西：
#     ① 数字侧：1 kHz 纯音真的**到达 sink**（采 sink 的 `.monitor`，不看人）
#     ② 声学侧：同一段纯音**被内置麦克风采到**（真·空气耦合，这条才是「听见」）
#     ③ 阴性对照：把 sink 静音再放同一段纯音 ⇒ 麦克风电平必须回到地板（否则量的是环境噪声/别的声源）
#   外加「杂音/破音」代理：麦克风采到的信号里 1 kHz 频带占比（`band_frac`）与削顶占比（`clip_frac`）——
#   纯音被破音/杂音污染时 band_frac 会掉、clip_frac 会起。
#
# 判据（三段全要成立；缺一段不判 PASS）
#   ① 数字：`tone_mon − floor_mon ≥ DIG_DB`(30) 且 `tone_mon.band_frac ≥ 0.9`
#   ② 声学：`tone_mic − floor_mic ≥ AC_DB`(3) 且 `tone_mic.band_frac ≥ BAND_MIN`(0.5)
#      且 `tone_mic.band_frac − floor_mic.band_frac ≥ BAND_DELTA`(0.4) 且 `tone_mic.clip_frac = 0`
#      （增益门是「有声音」，纯度门是「这个声音就是我们放的那段」——两者叠加才不会被环境里的 1 kHz 成分骗过；
#       本机实测空气耦合 SNR 只有 4.4–9.6 dB（sink 音量 0.30），所以增益门给到 3 dB，判别的重心放在纯度门上）
#   ③ 阴性（静音生效）：`muted_mic.band_frac < MUT_BAND_MAX`(0.05) 且
#      `tone_mic.band_dbfs − muted_mic.band_dbfs ≥ MUT_DROP_DB`(6 dB)
#      （旧口径 `muted_mic − floor_mic ≤ MUT_DB`(2) 只看宽带 RMS、会被环境/瞬态噪声打红，
#       见 kernel/audio/reports/mute-ctrl-ok-rootcause-20261226.md：保留为诊断 `muted_gain_db`，不再当门）
#   另：前置门（下面「安全门」）+ 收尾门（音量/静音复原、无残留进程）。
#
# ★两个实测事实（2026-12-01，别当 bug 重查）
#   * **sink 静音不会让 `.monitor` 变哑**：`wpctl set-mute @DEFAULT_SINK@ 1` 之后 monitor 仍采到 −9.9 dBFS 的纯音
#     （同一刻麦克风电平从 −42.3 掉到 −56.3 ⇒ 扬声器**确实**静音了）。⇒ monitor 是**静音级之前**的取样点，
#     **阴性对照只能放在声学侧**，数字侧不能拿来判静音。
#   * `pw-record --target <名字>` 在本机（pipewire 1.4.2）**不认名字**、静默回落到默认 source ⇒
#     麦克风与 monitor 会录到**同一份字节**（md5 相同）。必须用 `pactl list short sources` 现取 **数字 id**。
#
# 安全门（先查，非 0 就 SKIP rc=3 —— 本脚本会「放一段 1 kHz 纯音」并临时静音 sink，不能踩到用户正在听的东西）
#   * sink 的 `.monitor` 地板必须 ≤ `GUARD_DBFS`(−55)：有人在放音频 ⇒ SKIP 并点名；
#   * 默认 sink/source 必须存在；sink 音量/静音状态**先存后复原**（`trap` 里做，并复核）。
#
# 用法
#   kernel/audio/scripts/audio-path-verdict.sh              # --dry-run：只打印将执行的调用
#   kernel/audio/scripts/audio-path-verdict.sh --go         # 真跑（约 15 s，会短暂放一段 0.5 s…2 s 的 1 kHz 纯音）
#   kernel/audio/scripts/audio-path-verdict.sh --selftest   # 纯离线（判据 + 变异；不连设备）
#
# 输出（stdout = KEY=VALUE）：floor/tone/muted 的 mic、mon 六组读数 + 三个差值 + 结论位；
#   退出码 0 = PASS / 1 = FAIL / 2 = 用法错 / 3 = 前置不满足（不可达 / 有人在用音频 / 缺件）。
#
# 已知边界：`acoustic` 段依赖**内置麦克风与扬声器的空气耦合**（本机 sink 音量 0.30 时实测 +9.6 dB SNR），
#   所以阈值取得低（5 dB）；若把设备扣在桌上/贴住扬声器，读数会漂。要更稳可临时把 sink 音量抬高，
#   但那会动用户的音量设置 ⇒ 本脚本不擅自改音量，只改静音位并复原。
set -uo pipefail
SELF=$(cd "$(dirname "$0")" && pwd)/$(basename "$0")
ROOT=$(cd "$(dirname "$0")/../../.." && pwd)
cd "$ROOT" || exit 2

DC=${DEVICE_CTL:-$ROOT/device/scripts/device-ctl}
DEV_UID=${DEV_UID:-1001}
RUN_DIR=${RUN_DIR:-/run/user/$DEV_UID}
WAYLAND_DISP=${WAYLAND_DISP:-wayland-0}
AS_USER="setpriv --reuid=$DEV_UID --regid=$DEV_UID --init-groups env HOME=$RUN_DIR XDG_RUNTIME_DIR=$RUN_DIR DBUS_SESSION_BUS_ADDRESS=unix:path=$RUN_DIR/bus WAYLAND_DISPLAY=$WAYLAND_DISP"
METRICS=${METRICS:-$ROOT/kernel/audio/scripts/audio-metrics.py}
RATE=${APV_RATE:-48000}
TONE_MS=${APV_TONE_MS:-2000}
REC_MS=${APV_REC_MS:-2000}
DIG_DB=${APV_DIG_DB:-30}
AC_DB=${APV_AC_DB:-3}
MUT_DB=${APV_MUT_DB:-2}
MUT_BAND_MAX=${APV_MUT_BAND_MAX:-0.05}
MUT_DROP_DB=${APV_MUT_DROP_DB:-6}
BAND_MIN=${APV_BAND_MIN:-0.5}
BAND_DELTA=${APV_BAND_DELTA:-0.4}
GUARD_DBFS=${APV_GUARD_DBFS:--55}
OUT_ROOT=${OUT_ROOT:-$ROOT/device/out/audio-path-verdict}
S_TIMEOUT=${S_TIMEOUT:-45}
export S_TIMEOUT

DRY=1
SELFTEST=0
while [ "$#" -gt 0 ]; do
	a=$1
	shift
	case "$a" in
	--go) DRY=0 ;;
	--dry-run) DRY=1 ;;
	--selftest) SELFTEST=1 ;;
	-h | --help)
		sed -n '2,/^set -uo pipefail/p' "$SELF" | grep '^#' | sed 's/^# \{0,1\}//'
		exit 0
		;;
	*)
		echo "audio-path-verdict: 未知参数 '$a'（--help）" >&2
		exit 2
		;;
	esac
done

# --------------------------------------------------------------------------- 纯函数（离线可测）
# apv_delta <a_dbfs> <b_dbfs> → a-b（整数毫 dB 不用；这里直接给一位小数，单位 dB）
apv_delta() {
	awk -v a="${1:-}" -v b="${2:-}" 'BEGIN {
		if (a !~ /^-?[0-9]+(\.[0-9]+)?$/ || b !~ /^-?[0-9]+(\.[0-9]+)?$/) exit 1
		printf "%.1f\n", a - b }'
}
# apv_num_ge <value> <min> → 0/1（非数字 ⇒ 2）
apv_ge() {
	awk -v v="${1:-}" -v t="${2:-}" 'BEGIN {
		if (v !~ /^-?[0-9]+(\.[0-9]+)?$/ || t !~ /^-?[0-9]+(\.[0-9]+)?$/) exit 2
		exit (v + 0 >= t + 0) ? 0 : 1 }'
}
# apv_gain_ok <a_dbfs> <b_dbfs> <min_db> → 0 = a-b ≥ min_db
apv_gain_ok() {
	local d
	d=$(apv_delta "${1:-}" "${2:-}" 2>/dev/null) || return 1
	apv_ge "$d" "${3:-}" || return 1
	return 0
}
# apv_pure_ok <band_frac> <min> <clip_frac> → 0 = band_frac ≥ min 且 clip_frac == 0
apv_pure_ok() {
	local bf=${1:-} mn=${2:-} cf=${3:-}
	apv_ge "$bf" "$mn" || return 1
	case "$cf" in '' | *[!0-9.]*) return 1 ;; esac
	awk -v c="$cf" 'BEGIN { exit (c + 0 == 0) ? 0 : 1 }' || return 1
	return 0
}
# apv_mute_ok <muted_band_frac> <muted_band_dbfs> <tone_band_dbfs> → 0 = 静音生效
#   判 1 kHz 频带是否消失：muted band_frac < MUT_BAND_MAX 且 tone−muted band_dbfs ≥ MUT_DROP_DB
#   非数字 ⇒ 2（调用方按「不是 0」处理 = 判红，缺失不许当通过）
apv_mute_ok() {
	local bf=${1:-} mb=${2:-} tb=${3:-}
	awk -v bf="$bf" -v mb="$mb" -v tb="$tb" -v bmax="$MUT_BAND_MAX" -v drop="$MUT_DROP_DB" 'BEGIN {
		num = "^-?[0-9]+(\\.[0-9]+)?$"
		if (bf !~ num || mb !~ num || tb !~ num || bmax !~ num || drop !~ num) exit 2
		if (!(bf + 0 < bmax + 0)) exit 1
		if (!((tb + 0) - (mb + 0) >= drop + 0)) exit 1
		exit 0 }'
}
# apv_verdict <dig_ok> <ac_ok> <mute_ok> <cleanup_ok> → 0 = PASS（四个都要 1）
apv_verdict() {
	local v
	for v in "${1:-}" "${2:-}" "${3:-}" "${4:-}"; do
		case "$v" in 1) ;; *) return 1 ;; esac
	done
	return 0
}

# --------------------------------------------------------------------------- 自检（纯离线 + 变异）
selftest() {
	local ok_n=0 fail=0
	chk() {
		if [ "$2" = "$3" ]; then
			ok_n=$((ok_n + 1))
			printf '[selftest] %s PASS\n' "$1"
		else
			fail=$((fail + 1))
			printf '[selftest] %s FAIL（rc=%s want=%s）\n' "$1" "$3" "$2"
		fi
	}
	# 本机 2026-12-01 的真实读数（六组），当正控夹具
	FLOOR_MIC=-51.9 FLOOR_MON=-240.0 TONE_MIC=-42.3 TONE_MON=-9.9 MUTED_MIC=-56.3 MUTED_MON=-9.9
	chk "delta(-42.3,-51.9) = 9.6" 0 "$([ "$(apv_delta "$TONE_MIC" "$FLOOR_MIC")" = 9.6 ] && echo 0 || echo 1)"
	chk "delta(-9.9,-240.0) = 230.1" 0 "$([ "$(apv_delta "$TONE_MON" "$FLOOR_MON")" = 230.1 ] && echo 0 || echo 1)"
	apv_delta NA -50 >/dev/null 2>&1
	chk "非数字 delta ⇒ rc=1" 1 "$?"

	apv_gain_ok "$TONE_MON" "$FLOOR_MON" "$DIG_DB"
	chk "数字侧：纯音到达 sink（+230 dB ≥ 30）" 0 "$?"
	apv_gain_ok "$TONE_MIC" "$FLOOR_MIC" "$AC_DB"
	chk "声学侧：麦克风采到纯音（+9.6 dB ≥ 3）" 0 "$?"
	apv_gain_ok -51.0 -51.9 "$AC_DB"
	chk "声学侧：只差 0.9 dB ⇒ FAIL（没听见）" 1 "$?"
	apv_gain_ok "$MUTED_MIC" "$FLOOR_MIC" "$MUT_DB"
	chk "阴性：静音后比地板还低（−4.4 dB ≤ 2）⇒ 该判「没声音」" 1 "$?"
	# 反方向：静音后仍比地板高 8 dB ⇒ 阴性门必须判红（这里借用 gain_ok 语义，调用方取反）
	apv_gain_ok -43.9 "$FLOOR_MIC" "$MUT_DB"
	chk "阴性反例：静音后仍高 8 dB ⇒ 门会响（不是恒绿）" 0 "$?"

	apv_pure_ok 0.947 "$BAND_MIN" 0.0
	chk "纯音（band_frac 0.947、无削顶）⇒ 纯" 0 "$?"
	chk "纯度差 delta(0.947, 0.001) = 0.946 ≥ ${BAND_DELTA}" 0 "$(apv_ge "$(apv_delta 0.947 0.001)" "$BAND_DELTA" >/dev/null 2>&1 && echo 0 || echo 1)"
	chk "环境本身就很「纯」时（delta 0.1）⇒ 纯度差门判红" 1 "$(apv_ge "$(apv_delta 0.9 0.8)" "$BAND_DELTA" >/dev/null 2>&1 && echo 0 || echo 1)"
	apv_pure_ok 0.42 "$BAND_MIN" 0.0
	chk "band_frac 0.42 < 0.5 ⇒ 判「不纯」（杂音/破音代理）" 1 "$?"
	apv_pure_ok 0.99 "$BAND_MIN" 0.01
	chk "有削顶（clip_frac 0.01）⇒ 判红" 1 "$?"
	apv_pure_ok 0.99 "$BAND_MIN" ''
	chk "clip_frac 缺失 ⇒ 判红（不许当 0）" 1 "$?"

	# 静音判据（1 kHz 频带口径；数据 = 2026-12-26 三次真机运行的 *.metrics 实测值）
	# 见 report mute-ctrl-ok-rootcause-20261226.md §2/§6.1
	apv_mute_ok 0.001 -59.9 -28.2
	chk "静音：vol55 新 tplg（band_frac 0.001，带差 31.7 dB ≥ 6）⇒ 生效" 0 "$?"
	apv_mute_ok 0.013 -63.7 -26.1
	chk "静音：vol55 stock tplg（band_frac 0.013，带差 37.6 dB ≥ 6）⇒ 生效" 0 "$?"
	apv_mute_ok 0.014 -62.3 -56.0
	chk "静音：vol 0.18 新 tplg（band_frac 0.014，带差 6.3 dB ≥ 6）⇒ 生效" 0 "$?"
	apv_mute_ok 0.981 -38.4 -24.7
	chk "静音反例：12-06 真失败（band_frac 0.981，纯音仍在）⇒ 判红" 1 "$?"
	apv_mute_ok 0.001 -27.0 -28.2
	chk "静音反例：band_frac 小但带能量没降（带差 −1.2 dB）⇒ 判红" 1 "$?"
	apv_mute_ok 0.001 -34.2 -28.2
	chk "静音反例：带差恰等于阈值 6.0 dB 的边界（6.0 ≥ 6）⇒ 通过" 0 "$?"
	apv_mute_ok 0.05 -60 -28
	chk "静音反例：band_frac 恰等于阈值 0.05（要求严格小于）⇒ 判红" 1 "$?"
	apv_mute_ok '' -60 -28
	chk "静音：band_frac 缺失 ⇒ 判红（rc=2，不是通过）" 2 "$?"

	apv_verdict 1 1 1 1
	chk "四段全 1 ⇒ PASS" 0 "$?"
	apv_verdict 1 1 1 0
	chk "收尾不干净 ⇒ FAIL" 1 "$?"
	apv_verdict 1 1 0 1
	chk "阴性没过 ⇒ FAIL" 1 "$?"
	apv_verdict '' 1 1 1
	chk "空参数 ⇒ FAIL" 1 "$?"

	# 变异测试：把「增益门」与「纯音门」各改坏一次（只改内存里那份），同一份该红的夹具必须变红
	local tf
	tf=$(mktemp /tmp/apv-fns.XXXXXX) || {
		echo "selftest: mktemp 失败" >&2
		return 1
	}
	extract_fn() { awk -v fn="$1" 'index($0, fn "() {") == 1 { inn = 1 } inn { print } inn && /^}$/ { exit }' "$SELF"; }
	# ① 去掉 apv_gain_ok 的阈值比较 ⇒ 「只差 0.9 dB」的夹具必须变绿
	extract_fn apv_gain_ok >"$tf"
	if sed -i -e 's/^\tapv_ge "\$d" "\${3:-}" || return 1$/\t:/' "$tf" && ! diff -q <(extract_fn apv_gain_ok) "$tf" >/dev/null; then
		if (
			# shellcheck source=/dev/null
			. "$tf" && apv_gain_ok -51.0 -51.9 "$AC_DB"
		); then
			ok_n=$((ok_n + 1))
			printf '[selftest] 变异（gain 去掉阈值门）⇒ 0.9 dB 的差被误判「听见」PASS\n'
		else
			fail=$((fail + 1))
			printf '[selftest] 变异（gain 去掉阈值门）⇒ 仍判红（夹具对这一道门不敏感）FAIL\n'
		fi
	else
		fail=$((fail + 1))
		printf '[selftest] 变异（gain 去掉阈值门）没改到东西 FAIL（锚点失配）\n'
	fi
	# ② 去掉 apv_pure_ok 的 band_frac 门 ⇒ 0.42 的夹具必须变绿
	extract_fn apv_pure_ok >"$tf"
	if sed -i -e 's/^\tapv_ge "\$bf" "\$mn" || return 1$/\t:/' "$tf" && ! diff -q <(extract_fn apv_pure_ok) "$tf" >/dev/null; then
		if (
			# shellcheck source=/dev/null
			. "$tf" && apv_pure_ok 0.42 "$BAND_MIN" 0.0
		); then
			ok_n=$((ok_n + 1))
			printf '[selftest] 变异（pure 去掉 band_frac 门）⇒ 不纯的音被误判「纯」PASS\n'
		else
			fail=$((fail + 1))
			printf '[selftest] 变异（pure 去掉 band_frac 门）⇒ 仍判红（夹具不敏感）FAIL\n'
		fi
	else
		fail=$((fail + 1))
		printf '[selftest] 变异（pure 去掉 band_frac 门）没改到东西 FAIL（锚点失配）\n'
	fi
	# ③ 去掉 apv_mute_ok 的 band_frac 门 ⇒ 12-06 真失败夹具（0.981）必须变绿
	extract_fn apv_mute_ok >"$tf"
	if sed -i -e 's/^\t\tif (!(bf + 0 < bmax + 0)) exit 1$/\t\t;/' "$tf" && ! diff -q <(extract_fn apv_mute_ok) "$tf" >/dev/null; then
		if (
			# shellcheck source=/dev/null
			. "$tf" && apv_mute_ok 0.981 -38.4 -24.7
		); then
			ok_n=$((ok_n + 1))
			printf '[selftest] 变异（mute 去掉 band_frac 门）⇒ 12-06 失败夹具被误判「静音生效」PASS\n'
		else
			fail=$((fail + 1))
			printf '[selftest] 变异（mute 去掉 band_frac 门）⇒ 仍判红（夹具不敏感）FAIL\n'
		fi
	else
		fail=$((fail + 1))
		printf '[selftest] 变异（mute 去掉 band_frac 门）没改到东西 FAIL（锚点失配）\n'
	fi
	# ④ 去掉 apv_mute_ok 的带能量下降门 ⇒ 0.001/-27.0/-28.2 的夹具必须变绿（带差 −1.2 dB，本应红）
	extract_fn apv_mute_ok >"$tf"
	if sed -i -e 's/^\t\tif (!((tb + 0) - (mb + 0) >= drop + 0)) exit 1$/\t\t;/' "$tf" && ! diff -q <(extract_fn apv_mute_ok) "$tf" >/dev/null; then
		if (
			# shellcheck source=/dev/null
			. "$tf" && apv_mute_ok 0.001 -27.0 -28.2
		); then
			ok_n=$((ok_n + 1))
			printf '[selftest] 变异（mute 去掉带差门）⇒ 带能量没降的夹具被误判「静音生效」PASS\n'
		else
			fail=$((fail + 1))
			printf '[selftest] 变异（mute 去掉带差门）⇒ 仍判红（夹具不敏感）FAIL\n'
		fi
	else
		fail=$((fail + 1))
		printf '[selftest] 变异（mute 去掉带差门）没改到东西 FAIL（锚点失配）\n'
	fi
	rm -f "$tf"
	unset -f extract_fn

	echo "== audio-path-verdict selftest $ok_n/$((ok_n + fail)) PASS =="
	[ "$fail" = 0 ] || return 1
	return 0
}

if [ "$SELFTEST" = 1 ]; then
	selftest
	exit $?
fi

# --------------------------------------------------------------------------- dry-run
if [ "$DRY" = 1 ]; then
	echo "# audio-path-verdict --dry-run（默认）：只打印将执行的调用，不连设备、不建日志目录"
	printf '[dry-run] 前置：%s wait-ssh → 取默认 sink/source 与 monitor 数字 id（pactl）→ 安全门（monitor 地板 ≤ %s dBFS，否则 SKIP）\n' "$DC" "$GUARD_DBFS"
	printf '[dry-run] 设备侧件：%s（成对录 mic+monitor，%s ms；可选放 %s ms 的 1 kHz 纯音）\n' "/tmp/elden-apv-rec.sh" "$REC_MS" "$TONE_MS"
	printf '[dry-run] 三段：floor（不放音）/ tone（放纯音）/ muted（静音 sink 后放纯音）\n'
	printf '[dry-run] 分析：宿主机 %s（设备上没有 numpy，见脚本头）\n' "$METRICS"
	printf '[dry-run] 判据：数字 +%s dB 且 band_frac ≥ 0.9；声学 +%s dB 且 band_frac ≥ %s、Δband_frac ≥ %s、clip_frac=0；静音：muted band_frac < %s 且 tone−muted band_dbfs ≥ %s dB（旧宽带门 ≤ %s dB 仅诊断）；收尾复原\n' \
		"$DIG_DB" "$AC_DB" "$BAND_MIN" "$BAND_DELTA" "$MUT_BAND_MAX" "$MUT_DROP_DB" "$MUT_DB"
	exit 0
fi

# --------------------------------------------------------------------------- 真跑
mkdir -p "$OUT_ROOT"
TS=$(date +%Y%m%d-%H%M%S)
LOGDIR=$OUT_ROOT/$TS
mkdir -p "$LOGDIR" || exit 3
LOG=$LOGDIR/main.log
: >"$LOG"
diag() {
	printf '%s\n' "$*" >>"$LOG"
	printf '%s\n' "$*" >&2
}
dsh() { "$DC" ssh "$1"; }

echo "== 1) 前置"
"$DC" wait-ssh 20 >>"$LOG" 2>&1 || {
	echo "audio-path-verdict: 设备不可达" >&2
	exit 3
}
command -v python3 >/dev/null || {
	echo "audio-path-verdict: 缺 python3" >&2
	exit 3
}
python3 -c 'import numpy' 2>/dev/null || {
	echo "audio-path-verdict: 宿主机缺 numpy（apt install python3-numpy）" >&2
	exit 3
}
[ -f "$METRICS" ] || {
	echo "audio-path-verdict: 缺分析件 $METRICS" >&2
	exit 3
}
for c in pw-record pw-play pactl wpctl; do
	if ! dsh "command -v $c >/dev/null && echo ok" | grep -q ok; then
		echo "audio-path-verdict: 设备缺 $c" >&2
		exit 3
	fi
done

IDS=$(dsh "RUN=$RUN_DIR; AS='$AS_USER'; \$AS pactl list short sources" | awk '
	/monitor/ && !mon { mon = $1 }
	!/monitor/ && !mic { mic = $1 }
	END { print "mon=" mon " mic=" mic }')
MON_ID=$(printf '%s\n' "$IDS" | sed -n 's/.*mon=\([0-9]*\).*/\1/p')
MIC_ID=$(printf '%s\n' "$IDS" | sed -n 's/.*mic=\([0-9]*\).*/\1/p')
[ -n "${MON_ID:-}" ] && [ -n "${MIC_ID:-}" ] || {
	echo "SKIP：取不到 monitor/麦克风的数字 id（$IDS）" >&2
	exit 3
}
diag "monitor id=$MON_ID  mic id=$MIC_ID"

SAVE=$(dsh "$AS_USER wpctl get-volume @DEFAULT_SINK@; $AS_USER wpctl get-volume @DEFAULT_SOURCE@" | tr '\n' ' ')
PRE_MUTE=$(dsh "$AS_USER wpctl get-volume @DEFAULT_SINK@" | grep -c MUTED || true)
diag "起跑状态：$SAVE（sink muted=$PRE_MUTE）"

# 1 kHz 纯音件（确定性字节：48k/立体声/16 bit/半幅/2 s）
TONE=$LOGDIR/tone1k.wav
python3 - "$TONE" "$RATE" "$TONE_MS" <<'PY'
import math, struct, sys, wave
path, rate, ms = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
n = int(rate * ms / 1000)
amp = int(32767 * 0.5)
buf = bytearray()
for i in range(n):
    v = int(amp * math.sin(2 * math.pi * 1000 * i / rate))
    buf += struct.pack('<hh', v, v)
w = wave.open(path, 'wb'); w.setnchannels(2); w.setsampwidth(2); w.setframerate(rate)
w.writeframes(bytes(buf)); w.close()
PY
"$DC" put "$TONE" /tmp/elden-apv-tone.wav >>"$LOG" 2>&1 || {
	echo "audio-path-verdict: 纯音件 put 失败" >&2
	exit 3
}

# 设备侧录制脚本（POSIX sh；成对录 mic+monitor，可选放纯音）
DEV_REC=/tmp/elden-apv-rec.sh
cat >"$LOGDIR/dev-rec.sh" <<'DEVREC'
#!/bin/sh
# usage: apv-rec.sh <mon_id> <mic_id> <rate> <ms> <tone|-> <tag>
set -u
MON=$1
MIC=$2
RATE=$3
MS=$4
TONE=$5
TAG=$6
SEC=$(awk -v ms="$MS" 'BEGIN { printf "%.3f", ms / 1000 + 0.25 }')
rm -f /dev/shm/apv-$TAG-mic.raw /dev/shm/apv-$TAG-mon.raw
timeout -s INT "$SEC" pw-record --target "$MIC" --rate "$RATE" --channels 1 --format s16 /dev/shm/apv-$TAG-mic.raw >/dev/null 2>&1 &
timeout -s INT "$SEC" pw-record --target "$MON" --rate "$RATE" --channels 1 --format s16 /dev/shm/apv-$TAG-mon.raw >/dev/null 2>&1 &
if [ "$TONE" != "-" ]; then
	sleep 0.3
	timeout 8 pw-play --volume 1.0 "$TONE" >/dev/null 2>&1
	printf 'play_rc %s\n' "$?"
fi
wait
printf 'bytes mic=%s mon=%s\n' "$(stat -c%s /dev/shm/apv-$TAG-mic.raw 2>/dev/null || echo 0)" "$(stat -c%s /dev/shm/apv-$TAG-mon.raw 2>/dev/null || echo 0)"
rm -f /dev/shm/apv-$TAG-*.raw.tmp
DEVREC
"$DC" put "$LOGDIR/dev-rec.sh" "$DEV_REC" --mode 755 >>"$LOG" 2>&1 || {
	echo "audio-path-verdict: 部署设备侧录制件失败" >&2
	exit 3
}

RESTORED=0
restore_sink() {
	[ "$RESTORED" = 1 ] && return 0
	RESTORED=1
	dsh "$AS_USER wpctl set-mute @DEFAULT_SINK@ $PRE_MUTE >/dev/null 2>&1; true" >>"$LOG" 2>&1
}
trap 'restore_sink' EXIT INT TERM

# guard_pass <tag> → monitor floor（dBFS）；超过安全门 ⇒ 有人在放音频
rec() { # rec <tag> <tone|-->
	dsh "RUN=$RUN_DIR; $AS_USER sh $DEV_REC $MON_ID $MIC_ID $RATE $REC_MS '$2' $1" | tee -a "$LOG"
}
fetch_metrics() { # fetch_metrics <tag> <mic|mon> → 打印 metrics KEY=VALUE
	local tag=${1:-} ch=${2:-} f
	f=$LOGDIR/$tag-$ch.raw
	"$DC" get "/dev/shm/apv-$tag-$ch.raw" "$f" >>"$LOG" 2>&1 || return 1
	python3 "$METRICS" "$f" --rate "$RATE" --channels 1 --sample s16 | tee "$LOGDIR/$tag-$ch.metrics"
}
field() { sed -n "s/^$2=//p" "$1" 2>/dev/null | head -1; }

echo "== 2) 安全门（有人正在放音频就 SKIP）"
rec guard -
if ! fetch_metrics guard mon >/dev/null; then
	echo "audio-path-verdict: 安全门采集失败" >&2
	exit 3
fi
GUARD_RMS=$(field "$LOGDIR/guard-mon.metrics" rms_dbfs)
diag "安全门：sink monitor 地板 = ${GUARD_RMS:-?} dBFS（要求 ≤ $GUARD_DBFS）"
if apv_ge "$GUARD_RMS" "$GUARD_DBFS"; then  # 地板高于门槛 ⇒ 有人在放音频
	echo "SKIP：默认 sink 正有音频在播（monitor ${GUARD_RMS} dBFS > 门槛 ${GUARD_DBFS}）⇒ 会踩到别人正在听的东西，本脚本不跑。" >&2
	dsh "rm -f /dev/shm/apv-*.raw" >>"$LOG" 2>&1
	exit 3
fi

echo "== 3) 三段采集"
rec floor - >/dev/null
rec tone /tmp/elden-apv-tone.wav >/dev/null
dsh "$AS_USER wpctl set-mute @DEFAULT_SINK@ 1" >>"$LOG" 2>&1
sleep 0.3
rec muted /tmp/elden-apv-tone.wav >/dev/null
restore_sink

for tag in floor tone muted; do
	for ch in mic mon; do
		fetch_metrics "$tag" "$ch" >/dev/null || {
			echo "audio-path-verdict: 取 $tag-$ch 读数失败" >&2
			exit 1
		}
	done
done

dsh "rm -f /dev/shm/apv-*.raw /dev/shm/gp.raw" >>"$LOG" 2>&1

F_MIC=$(field "$LOGDIR/floor-mic.metrics" rms_dbfs)
F_MON=$(field "$LOGDIR/floor-mon.metrics" rms_dbfs)
T_MIC=$(field "$LOGDIR/tone-mic.metrics" rms_dbfs)
T_MON=$(field "$LOGDIR/tone-mon.metrics" rms_dbfs)
T_MIC_BF=$(field "$LOGDIR/tone-mic.metrics" band_frac)
T_MON_BF=$(field "$LOGDIR/tone-mon.metrics" band_frac)
T_MIC_CF=$(field "$LOGDIR/tone-mic.metrics" clip_frac)
F_MIC_BF=$(field "$LOGDIR/floor-mic.metrics" band_frac)
M_MIC=$(field "$LOGDIR/muted-mic.metrics" rms_dbfs)
M_MIC_BF=$(field "$LOGDIR/muted-mic.metrics" band_frac)
M_MIC_BAND=$(field "$LOGDIR/muted-mic.metrics" band_dbfs)
T_MIC_BAND=$(field "$LOGDIR/tone-mic.metrics" band_dbfs)

DIG_D=$(apv_delta "$T_MON" "$F_MON" 2>/dev/null || echo '')
AC_D=$(apv_delta "$T_MIC" "$F_MIC" 2>/dev/null || echo '')
MUT_D=$(apv_delta "$M_MIC" "$F_MIC" 2>/dev/null || echo '')

DIG_OK=0
apv_gain_ok "$T_MON" "$F_MON" "$DIG_DB" && apv_ge "$T_MON_BF" 0.9 && DIG_OK=1
MIC_BF_D=$(apv_delta "$T_MIC_BF" "$F_MIC_BF" 2>/dev/null || echo '')
AC_OK=0
apv_gain_ok "$T_MIC" "$F_MIC" "$AC_DB" &&
	apv_pure_ok "$T_MIC_BF" "$BAND_MIN" "$T_MIC_CF" &&
	apv_ge "$MIC_BF_D" "$BAND_DELTA" && AC_OK=1
# 阴性（静音生效）：1 kHz 频带消失（band_frac < MUT_BAND_MAX 且带能量降 ≥ MUT_DROP_DB）
# 旧口径（muted_mic − floor_mic ≤ MUT_DB 的宽带 RMS）只作诊断：muted 录音窗易撞到环境噪声。
MUT_OK=0
apv_mute_ok "$M_MIC_BF" "$M_MIC_BAND" "$T_MIC_BAND" && MUT_OK=1
MUT_BAND_D=$(apv_delta "$T_MIC_BAND" "$M_MIC_BAND" 2>/dev/null || echo '')

echo "== 4) 收尾"
RESTORED=0
restore_sink
trap - EXIT INT TERM
POST=$(dsh "$AS_USER wpctl get-volume @DEFAULT_SINK@" | tr -d '\n')
LEFT=$(dsh "ps -eo comm | grep -c '^pw-record' || true" | tr -dc '0-9')
POST_VOL=$(printf '%s' "$POST" | sed -n 's/^Volume: \([0-9.]*\).*/\1/p')
PRE_VOL=$(printf '%s' "$SAVE" | sed -n 's/^Volume: \([0-9.]*\).*/\1/p')
POST_MUTE=$(printf '%s' "$POST" | grep -c MUTED || true)
CLEAN_OK=0
[ "${LEFT:-1}" = 0 ] && [ "${POST_VOL:-x}" = "${PRE_VOL:-y}" ] && [ "${POST_MUTE:-9}" = "${PRE_MUTE:-8}" ] && CLEAN_OK=1
diag "收尾：sink=$POST（起跑 $SAVE，muted=$PRE_MUTE/$POST_MUTE）残留 pw-record=$LEFT"

printf 'floor_mic=%s\nfloor_mon=%s\ntone_mic=%s\ntone_mon=%s\nmuted_mic=%s\nfloor_mic_band=%s\ntone_mic_band=%s\ntone_mon_band=%s\ntone_mic_clip=%s\n' \
	"$F_MIC" "$F_MON" "$T_MIC" "$T_MON" "$M_MIC" "$F_MIC_BF" "$T_MIC_BF" "$T_MON_BF" "$T_MIC_CF"
printf 'muted_mic_band_frac=%s\nmuted_mic_band_dbfs=%s\ntone_mic_band_dbfs=%s\nmuted_band_drop_db=%s\n' \
	"$M_MIC_BF" "$M_MIC_BAND" "$T_MIC_BAND" "${MUT_BAND_D:-}"
printf 'digital_gain_db=%s\nacoustic_gain_db=%s\nacoustic_band_delta=%s\nmuted_gain_db=%s\ndigital_ok=%s\nacoustic_ok=%s\nmute_ctrl_ok=%s\ncleanup_ok=%s\n' \
	"${DIG_D:-}" "${AC_D:-}" "${MIC_BF_D:-}" "${MUT_D:-}" "$DIG_OK" "$AC_OK" "$MUT_OK" "$CLEAN_OK"

if apv_verdict "$DIG_OK" "$AC_OK" "$MUT_OK" "$CLEAN_OK"; then
	echo "结论：PASS —— 纯音到达 sink（monitor ${T_MON} dBFS，带占比 ${T_MON_BF}）、被麦克风采到（${T_MIC} dBFS，比地板高 ${AC_D:-?} dB，带占比 ${T_MIC_BF}、削顶 ${T_MIC_CF}）、静音生效（muted band_frac ${M_MIC_BF:-?}、1 kHz 带降 ${MUT_BAND_D:-?} dB；宽带 ${M_MIC} dBFS 仅诊断差 ${MUT_D:-?} dB）、收尾干净"
	rc=0
else
	echo "结论：FAIL —— digital_ok=$DIG_OK acoustic_ok=$AC_OK mute_ctrl_ok=$MUT_OK cleanup_ok=$CLEAN_OK（floor mic/mon=${F_MIC:-?}/${F_MON:-?}、tone mic/mon=${T_MIC:-?}/${T_MON:-?}、muted mic=${M_MIC:-?}）；逐项看 $LOGDIR/"
	rc=1
fi
echo "日志：$LOGDIR/（*.metrics / *.raw / main.log）"
exit "$rc"
