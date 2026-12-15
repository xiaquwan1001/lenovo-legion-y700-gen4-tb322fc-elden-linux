#!/usr/bin/env bash
# r106 lane E · 音频 A/B 单臂测量（在设备宿主上执行；外层持 device-lock）
# usage: audio-trial.sh <arm> <outraw> [uri]
#   arm=A      : cell 播放 AudioPreview(ringtone)
#   arm=B      : cell 播放 AudioPreview 但 URI 为不存在(不触发媒体) —— 占位，由调用方决定
#   arm=NEG    : 不播放，仅采集（噪声底）
#   arm=NOBROKER: 停 droidloom-audio.service 后播放（由调用方停/恢复）
set -uo pipefail
ARM=${1:?arm}
OUT=${2:?outraw}
URI=${3:-}
A="adb -s 10.177.0.2:5555"
case "$ARM" in
  A)
    ( XDG_RUNTIME_DIR=/run/user/1001 timeout -k 2 9 pw-record --target=52 --format s16 --rate 48000 --channels 2 "$OUT" >/tmp/pwrec.log 2>&1 & )
    sleep 1.5
    $A shell am start -n com.android.music/.AudioPreview -a android.intent.action.VIEW -d "$URI" 2>&1 | tail -2
    sleep 7
    ;;
  NEG)
    ( XDG_RUNTIME_DIR=/run/user/1001 timeout -k 2 9 pw-record --target=52 --format s16 --rate 48000 --channels 2 "$OUT" >/tmp/pwrec.log 2>&1 & )
    sleep 8
    ;;
  NOBROKER)
    systemctl --user -M xuqianhui1001@ stop droidloom-audio.service
    sleep 1
    ( XDG_RUNTIME_DIR=/run/user/1001 timeout -k 2 9 pw-record --target=52 --format s16 --rate 48000 --channels 2 "$OUT" >/tmp/pwrec.log 2>&1 & )
    sleep 1.5
    $A shell am start -n com.android.music/.AudioPreview -a android.intent.action.VIEW -d "$URI" 2>&1 | tail -2
    sleep 7
    ;;
  *) echo "unknown arm $ARM" >&2; exit 2 ;;
esac
python3 /tmp/host-rms.py "$OUT"
ls -l "$OUT"
