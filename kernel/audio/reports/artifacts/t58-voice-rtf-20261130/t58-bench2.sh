#!/bin/sh
# T58b: 解析 whisper_print_timings 明细（load/mel/encode/decode/batchd/total），3 次，输出最长/中位
set -u
R=/home/xuqianhui/y700-elden; W=$R/build/voice-20261129; BIN=$W/x86/bin/whisper-cli
run() { # model thr extra_flags wav tag
  m=$1; t=$2; fl=$3; wav=$4; tag=$5
  printf '%s\t' "$tag"
  i=0; while [ $i -lt 3 ]; do
    out=$(timeout -k 5 180 "$BIN" -m "$W/models/ggml-$m.bin" -t "$t" -l zh -nt -sns $fl -f "$wav" 2>&1)
    ld=$(printf '%s\n' "$out" | sed -n 's/.*     load time = *\([0-9.]*\) ms.*/\1/p' | tail -1)
    mel=$(printf '%s\n' "$out" | sed -n 's/.*      mel time = *\([0-9.]*\) ms.*/\1/p' | tail -1)
    enc=$(printf '%s\n' "$out" | sed -n 's/.*   encode time = *\([0-9.]*\) ms.*/\1/p' | tail -1)
    dec=$(printf '%s\n' "$out" | sed -n 's/.*   decode time = *\([0-9.]*\) ms.*/\1/p' | tail -1)
    tot=$(printf '%s\n' "$out" | sed -n 's/.*    total time = *\([0-9.]*\) ms.*/\1/p' | tail -1)
    txt=$(printf '%s\n' "$out" | sed -n '/^whisper_print_timings/!p' | grep -v '^read_audio_data\|^whisper_vad\|^ggml\|^load_backend\|^system_info\|^main:\|^$' | tr -d '\r' | tr '\n' ' ')
    printf 'load=%s mel=%s enc=%s dec=%s tot=%s | %s || ' "$ld" "$mel" "$enc" "$dec" "$tot" "$txt"
    i=$((i+1))
  done
  printf '\n'
}
VAD="--vad -vm /tmp/silero2.bin"
echo "== 长度扫描：small-q5_1 t8（VAD on）=="
for f in $W/wav/zh1_16k.wav /tmp/t58-x2.wav /tmp/t58-x4.wav /tmp/t58-x8.wav; do
  run small-q5_1 8 "$VAD" "$f" "len=$(ffprobe -v error -show_entries format=duration -of csv=p=0 $f)"
done
echo "== 长度扫描：small-q5_1 t8（VAD off）=="
for f in $W/wav/zh1_16k.wav /tmp/t58-x4.wav; do
  run small-q5_1 8 "" "$f" "len=$(ffprobe -v error -show_entries format=duration -of csv=p=0 $f)"
done
echo "== 各模型 t8 VAD on（load/encode 明细）=="
for m in base base-q5_1 small-q5_1 small-q8_0; do run $m 8 "$VAD" $W/wav/zh1_16k.wav "m=$m t8 vad"; done
echo "== --no-prints 开销（small-q5_1 t8 VAD on）=="
for i in 1 2 3; do
  s=$(date +%s%N); timeout -k 5 120 $BIN -m $W/models/ggml-small-q5_1.bin -t 8 -l zh -nt -sns -np --vad -vm /tmp/silero2.bin -f $W/wav/zh1_16k.wav >/dev/null 2>&1; e=$(date +%s%N)
  echo "  -np run$i wall_ms=$(( (e-s)/1000000 ))"
done
