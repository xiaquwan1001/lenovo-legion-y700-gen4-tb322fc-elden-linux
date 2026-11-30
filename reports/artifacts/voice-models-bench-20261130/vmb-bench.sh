#!/bin/sh
# 语音模型换件评估：主机侧 whisper.cpp 逐模型计时（x86，单进程串行，禁止并发跑分）
# 输出 TSV: tag model thr vad rep wav load mel encode decode total wall text
set -u
R=/home/xuqianhui/y700-elden
W=$R/build/voice-20261129
NEW=/home/xuqianhui/elden-cache/models/voice-20261130
A=$R/reports/artifacts/voice-models-bench-20261130
BIN=$W/x86/bin/whisper-cli
VADM=/tmp/silero2.bin
REPS=${REPS:-3}

mpath() { # name -> path
  case "$1" in
    tiny-q5_1)   echo "$NEW/ggml-tiny-q5_1.bin" ;;
    base-q5_1)   echo "$NEW/ggml-base-q5_1.bin" ;;
    small-q5_1)  echo "$W/models/ggml-small-q5_1.bin" ;;   # 与设备 /var/lib/elden/voice/model.bin 同件（190085487 B）
    small-q8_0)  echo "$NEW/ggml-small-q8_0.bin" ;;
    base-f16)    echo "$W/models/ggml-base.bin" ;;
  esac
}

run() { # tag model wav vad(on/off)
  tag=$1; m=$2; wav=$3; v=$4
  vf=""; [ "$v" = on ] && vf="--vad -vm $VADM"
  r=1
  while [ $r -le "$REPS" ]; do
    s=$(date +%s%3N)
    out=$(timeout -k 5 180 "$BIN" -m "$(mpath "$m")" -t 8 -l zh -nt -sns $vf -f "$wav" 2>&1)
    e=$(date +%s%3N)
    ld=$(printf '%s\n' "$out" | sed -n 's/.*     load time = *\([0-9.]*\) ms.*/\1/p' | tail -1)
    mel=$(printf '%s\n' "$out" | sed -n 's/.*      mel time = *\([0-9.]*\) ms.*/\1/p' | tail -1)
    enc=$(printf '%s\n' "$out" | sed -n 's/.*   encode time = *\([0-9.]*\) ms.*/\1/p' | tail -1)
    dec=$(printf '%s\n' "$out" | sed -n 's/.*   decode time = *\([0-9.]*\) ms.*/\1/p' | tail -1)
    tot=$(printf '%s\n' "$out" | sed -n 's/.*    total time = *\([0-9.]*\) ms.*/\1/p' | tail -1)
    txt=$(printf '%s\n' "$out" | grep -v '^whisper\|^ggml\|^load\|^error\|^system_info\|^main:\|^read_audio_data\|^whisper_vad\|^\[_' | grep -v '^$' | tr -d '\r' | tr '\n' ' ')
    printf '%s\t%s\t8\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
      "$tag" "$m" "$v" "$r" "$(basename "$wav")" "${ld:-NA}" "${mel:-NA}" "${enc:-NA}" "${dec:-NA}" "${tot:-NA}" "$((e-s))" "$txt"
    r=$((r+1))
  done
}

printf 'tag\tmodel\tthr\tvad\trep\twav\tload_ms\tmel_ms\tencode_ms\tdecode_ms\ttotal_ms\twall_ms\ttext\n'
echo "# loadavg=$(cut -d' ' -f1-3 /proc/loadavg)" >&2

# 1) 全模型主表（-t 8，--vad on = 设备现役调用口径）
for m in tiny-q5_1 base-q5_1 small-q5_1 small-q8_0 base-f16; do
  run "full" "$m" "$W/wav/zh1_16k.wav" on
done
# 2) 对照：同模型 --vad off（观察 VAD 对精度/时间的影响）
for m in tiny-q5_1 base-q5_1 small-q5_1 small-q8_0; do
  run "full-novad" "$m" "$W/wav/zh1_16k.wav" off
done
# 3) partial 场景：4 s / 6 s 前缀（small-q5_1 = 现役，base-q5_1 = partial 候选）
for m in base-q5_1 small-q5_1; do
  run "prefix4" "$m" "$A/prefix-4s.wav" on
  run "prefix6" "$m" "$A/prefix-6s.wav" on
done

echo "# loadavg_end=$(cut -d' ' -f1-3 /proc/loadavg)" >&2
