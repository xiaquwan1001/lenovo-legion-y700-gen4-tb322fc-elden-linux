#!/bin/sh
# dev-play-record.sh — 设备侧「成对采集 + 可选注入」执行件（POSIX sh）
# 部署：device-ctl put <this> /tmp/eld-fx/dev-play-record.sh --mode 755
# 执行：S_TIMEOUT=300 device-ctl ssh 'sh /tmp/eld-fx/dev-play-record.sh <tag> <mon_id|-> <mic_id|-> <sink_id|-> <rate> <ms> <signal.wav|->'
#
# 参数
#   tag       输出文件名前缀（/dev/shm/eld-fx/<tag>-mon.raw 与 <tag>-mic.raw）
#   mon_id    `pactl list short sources` 现取的**数字** id（`--target <名字>` 本机不认，会静默回落默认 source）
#   mic_id    同上；给 `-` 表示不录该路
#   sink_id   `pactl list short sinks` 现取的数字 id；给 `-` 表示不指定 target（走默认 sink）
#   rate/ms   采样率与采集时长；采集窗口比注入长 0.25 s，起播后 0.3 s 才放信号（避开起播瞬态）
#   signal.wav 已在 /tmp/eld-fx/ 的确定性信号件；给 `-` 表示只录不放（floor/阴性对照）
#
# 输出（stdout=KEY=VALUE）：play_rc / bytes_mon / bytes_mic
set -u

TAG=${1:?tag}
MON=${2:?-}
MIC=${3:?-}
SINK=${4:?-}
RATE=${5:-48000}
MS=${6:-2000}
SIG=${7:--}

DEV_UID=${FX_DEV_UID:-1001}
RUN_DIR=/run/user/$DEV_UID
AS_USER="setpriv --init-groups --reuid=$DEV_UID --regid=$DEV_UID env HOME=$RUN_DIR XDG_RUNTIME_DIR=$RUN_DIR DBUS_SESSION_BUS_ADDRESS=unix:path=$RUN_DIR/bus"

OUTDIR=/dev/shm/eld-fx
mkdir -p "$OUTDIR" || exit 1
# pw-record 以 uid 1001 运行，目录由 root 创建时必须可写
chmod 777 "$OUTDIR" 2>/dev/null || true
OUT_MON=$OUTDIR/$TAG-mon.raw
OUT_MIC=$OUTDIR/$TAG-mic.raw
ERR_MON=$OUTDIR/$TAG-mon.err
ERR_MIC=$OUTDIR/$TAG-mic.err
rm -f "$OUT_MON" "$OUT_MIC" "$ERR_MON" "$ERR_MIC"

SEC=$(awk -v ms="$MS" 'BEGIN { printf "%.3f", ms / 1000 + 0.25 }')

if [ "$MON" != "-" ]; then
	$AS_USER timeout -s INT "$SEC" pw-record --target "$MON" --rate "$RATE" --channels 1 --format s16 "$OUT_MON" >"$ERR_MON" 2>&1 &
fi
if [ "$MIC" != "-" ]; then
	$AS_USER timeout -s INT "$SEC" pw-record --target "$MIC" --rate "$RATE" --channels 1 --format s16 "$OUT_MIC" >"$ERR_MIC" 2>&1 &
fi

play_rc=na
if [ "$SIG" != "-" ]; then
	sleep 0.3
	if [ "$SINK" != "-" ]; then
		$AS_USER timeout 15 pw-play --volume 1.0 --target "$SINK" "$SIG" >/dev/null 2>&1
	else
		$AS_USER timeout 15 pw-play --volume 1.0 "$SIG" >/dev/null 2>&1
	fi
	play_rc=$?
fi
wait

echo "tag=$TAG"
echo "play_rc=$play_rc"
echo "bytes_mon=$(stat -c %s "$OUT_MON" 2>/dev/null || echo 0)"
echo "bytes_mic=$(stat -c %s "$OUT_MIC" 2>/dev/null || echo 0)"
echo "mon_err=$(tr '\n' ' ' <"$ERR_MON" 2>/dev/null | head -c 240)"
echo "mic_err=$(tr '\n' ' ' <"$ERR_MIC" 2>/dev/null | head -c 240)"
echo "PLAY_RECORD_END"
