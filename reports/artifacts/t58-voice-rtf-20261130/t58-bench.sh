#!/bin/sh
# T58 主机侧 whisper.cpp 参数网格（x86，同一 fixture），输出 TSV: model thr vad rep wall_ms internal_total_ms cer text
set -u
R=/home/xuqianhui/y700-elden
W=$R/build/voice-20261129
BIN=$W/x86/bin/whisper-cli
WAV=${1:-$W/wav/zh1_16k.wav}
REF='欢迎大家来体验达摩院推出的语音识别模型'
REPS=${REPS:-3}
printf 'model\tthr\tvad\trep\twall_ms\ttotal_ms\ttext\n'
for m in base base-q5_1 small-q5_1 small-q8_0; do
  for t in 4 6 8; do
    for v in on off; do
      vf=""; [ "$v" = on ] && vf="--vad -vm /tmp/silero2.bin"
      for r in $(seq "$REPS"); do
        s=$(date +%s%3N)
        out=$(timeout -k 5 120 "$BIN" -m "$W/models/ggml-$m.bin" -t "$t" -l zh -nt -sns $vf -f "$WAV" 2>&1)
        e=$(date +%s%3N)
        tot=$(printf '%s\n' "$out" | sed -n 's/.*whisper_print_timings: *total time = *\([0-9.]*\) ms.*/\1/p' | tail -1)
        txt=$(printf '%s\n' "$out" | grep -v '^whisper\|^ggml\|^load\|^error\|^system_info\|^main:\|^\[_' | grep -v '^$' | tr -d '\r' | tr '\n' ' ')
        printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$m" "$t" "$v" "$r" $((e-s)) "${tot:-NA}" "$txt"
      done
    done
  done
done
