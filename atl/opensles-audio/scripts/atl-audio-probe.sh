#!/usr/bin/env bash
# atl-audio-probe.sh — T105 能力面 #5：把 ATL「音频出声」变成机判（2026-12-05，第二十三轮 lane c）
#
# 背景：OpenSLES thin shim（device/out/atl-t107-20261205/lib/libopensles_shim.so）让
# ndk_sample_endless_tunnel 的链接通过并 ran_ok，但「无声也 ran_ok」不可区分
# （atl/reports/atl-capability-r22-20261205.md §1 行 5）。本脚本在
# `vscreen exec lob-remake`（经 atl/runtime/scripts/atl-sandbox.sh，GUI 硬线）里跑带音频的基准 APK，
# 同时在宿主侧采集一条**专用 null-sink 的 monitor**——不录默认 sink、不录用户桌面的声音。
#
# 采集面（隔离硬线）：
#   · `pactl load-module module-null-sink sink_name=atl-audio-probe-r23` 建专用 null-sink；
#   · ATL/bwrap 进程注入 PULSE_SINK=atl-audio-probe-r23（bwrap 保留环境 ⇒ 传到 ATL 二进制）；
#   · 采集只指向 `<sink>.monitor`：pw-record --target …monitor out.wav（缺失/失败退回
#     parec -d …monitor --file-format=wav）⇒ 就算用户此刻在放音乐也采不到。
#
# 三态退出码：
#   0 = audible   RMS ≥ AUDIBLE_RMS 且非静音帧比例 ≥ NONSILENT_RATIO（窗口出了且真有声）
#   1 = silent    窗口出了但采集到的是静音（含「无声也 ran_ok」这一态）
#   2 = no-audio-graph  环境问题：宿主无 PulseAudio/PipeWire、采集器缺失、vscreen/沙箱起不来
#
# 阈值标定（见 atl/reports/atl-audio-r23-20261205.md §2）：
#   · 静音底噪实测：null-sink monitor 空转 10 s RMS ≈ 0（自检夹具同源，eps=32/32768 ≈ -60 dBFS 以下）
#   · AUDIBLE_RMS=200（约 -44 dBFS）= 底噪 + 远超 10 dB 余量；NONSILENT_RATIO=0.02（2% 帧过门限）
#
# 用法：
#   atl/opensles-audio/scripts/atl-audio-probe.sh --help
#   atl/opensles-audio/scripts/atl-audio-probe.sh --self-test          离线自检（不起 vscreen、不建 GUI）：
#                                                   ① 全 0 静音夹具 ⇒ 必须判 silent（rc=1）
#                                                   ② 440 Hz 正弦夹具 ⇒ 必须判 audible（rc=0）
#   atl/opensles-audio/scripts/atl-audio-probe.sh --run <apk> [--out DIR] [-t 秒] [--tap]
#                                                   真跑：专用 null-sink + vscreen lob-remake + 沙箱；
#                                                   --tap = 用 xdotool/XTEST 在应用窗口 3x3 网格真实点击
#                                                   （需要点击才能出声的样本必须带）
#   选项：-o/--out <目录>（默认 device/out/atl-audio-r23-20261205）；-t/--timeout <秒>（ATL 运行上限，默认 10）；
#         --profile <vscreen profile>（默认 lob-remake）
# 产物：<out>/selftest/{silent,sine}.wav + <out>/selftest/rms.tsv；真跑 <out>/<apk-stem>/{capture.wav,rms.tsv,run.log}
set -uo pipefail

SELF="$(basename "$0")"
REPO_ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
UTC_DATE="$(date -u +%Y%m%d)"

SINK_NAME="atl-audio-probe-r23"
OUT_ROOT="$REPO_ROOT/device/out/atl-audio-r23-$UTC_DATE"
PROFILE=lob-remake
TIMEOUT=10
CAPTURE_SECONDS=14
SANDBOX="$REPO_ROOT/atl/runtime/scripts/atl-sandbox.sh"
MODE=""
APK=""
TAP=0
# 判据常量（s16 PCM，满量程 32768）
EPS=32               # 静音门限（单帧 |sample|），约 -60 dBFS
AUDIBLE_RMS=200      # 整窗 RMS 门限，约 -44 dBFS（底噪 ≈ 0，余量 >> 10 dB）
NONSILENT_RATIO=0.02 # 非静音帧比例门限

log() { echo "[$SELF] $*"; }
usage() { sed -n '2,/^set -uo pipefail$/p' "$0" | sed '$d' | sed 's/^# \{0,1\}//'; }

die_env() { echo "[no-audio-graph] $*" >&2; exit 2; }

# ---- 分析：python3 stdlib（wave+struct），无 numpy 依赖 ----
# 输出 rms.tsv：整体 RMS / 峰值 / 非静音帧比例 + 每秒 RMS 表；stdout = "rms peak ratio"
analyze_wav() { # <wav> <tsv-out>
  local wav=$1 tsv=$2
  python3 - "$wav" "$tsv" "$EPS" <<'PY'
import wave, struct, sys, os
wav, tsv, eps = sys.argv[1], sys.argv[2], int(sys.argv[3])
w = wave.open(wav, 'rb')
nch, sw, fr, nfr = w.getnchannels(), w.getsampwidth(), w.getframerate(), w.getnframes()
raw = w.readframes(nfr); w.close()
n = len(raw) // (2 * nch)
samples = struct.unpack('<%dh' % (n * nch), raw[:n * 2 * nch])
mono = [max(abs(s) for s in samples[i*nch:(i+1)*nch]) for i in range(n)]
def rms(seg):
    return (sum(x * x for x in seg) / len(seg)) ** 0.5 if seg else 0.0
overall = rms(mono)
peak = max(mono) if mono else 0
ns = sum(1 for x in mono if x > eps)
ratio = ns / n if n else 0.0
per = max(1, fr)
with open(tsv, 'w') as f:
    f.write(f"file\t{nch}ch\t{sw*8}bit\t{fr}Hz\tduration_s={n/fr:.2f}\n")
    f.write(f"overall_rms\t{overall:.1f}\tdbfs={(20*__import__('math').log10(overall/32768)) if overall>0 else -999:.1f}\n")
    f.write(f"peak\t{peak}\tnonsilent_ratio\t{ratio:.4f}\teps\t{eps}\n")
    for i in range(0, n, per):
        seg = mono[i:i+per]
        f.write(f"sec_{i//per:02d}\trms={rms(seg):.1f}\tpeak={max(seg) if seg else 0}\n")
print(f"{overall:.1f} {peak} {ratio:.4f}")
PY
}

classify() { # <rms> <ratio> ⇒ 打印三态词，退出码同步（0/1/2 由调用方映射）
  local rms=$1 ratio=$2
  if awk -v r="$rms" -v t="$AUDIBLE_RMS" 'BEGIN{exit !(r>=t)}' && awk -v r="$ratio" -v t="$NONSILENT_RATIO" 'BEGIN{exit !(r>=t)}'; then
    echo audible
  else
    echo silent
  fi
}

# ---- 自检：两条内置夹具（静音 ⇒ silent；正弦 ⇒ audible），全对才 rc=0 ----
do_self_test() {
  local d="$OUT_ROOT/selftest"
  mkdir -p "$d" || die_env "建不了自检目录 $d"
  local fail=0
  python3 - "$d" <<'PY'
import wave, struct, math, sys
d = sys.argv[1]
fr, nch, sec = 48000, 2, 10
w = wave.open(d + '/silent.wav', 'wb')
w.setnchannels(nch); w.setsampwidth(2); w.setframerate(fr)
w.writeframes(b'\x00\x00' * (fr * nch * sec)); w.close()
w = wave.open(d + '/sine.wav', 'wb')
w.setnchannels(nch); w.setsampwidth(2); w.setframerate(fr)
frames = bytearray()
for i in range(fr * sec):
    s = int(0.3 * 32767 * math.sin(2 * math.pi * 440 * i / fr))
    frames += struct.pack('<hh', s, s)
w.writeframes(bytes(frames)); w.close()
PY
  log "自检夹具已生成：$d/{silent,sine}.wav（10 s，48 kHz 立体声）"
  local line rms peak ratio cls rc
  # 反例 ①：全 0 静音夹具 ⇒ 必须判 silent（这是「无声也 ran_ok」的阴性对照）
  line="$(analyze_wav "$d/silent.wav" "$d/rms-silent.tsv")" || fail=1
  read -r rms _ ratio <<<"$line"
  cls="$(classify "$rms" "$ratio")"
  if [ "$cls" = silent ]; then
    log "自检① PASS（反例）：silent.wav RMS=$rms ratio=$ratio ⇒ silent（rc=1）"
  else
    log "自检① FAIL：silent.wav RMS=$rms ratio=$ratio ⇒ $cls（应为 silent）"; fail=1
  fi
  # ②：正弦夹具 ⇒ 必须判 audible
  line="$(analyze_wav "$d/sine.wav" "$d/rms-sine.tsv")" || fail=1
  read -r rms _ ratio <<<"$line"
  cls="$(classify "$rms" "$ratio")"
  if [ "$cls" = audible ]; then
    log "自检② PASS：sine.wav RMS=$rms ratio=$ratio ⇒ audible（rc=0）"
  else
    log "自检② FAIL：sine.wav RMS=$rms ratio=$ratio ⇒ $cls（应为 audible）"; fail=1
  fi
  { echo "case\tresult\trms\tpeak\tratio"
    echo "silent\t$( [ "$fail" = 0 ] && echo PASS || echo FAIL )\t$(sed -n 's/^overall_rms\t\([0-9.]*\).*/\1/p' "$d/rms-silent.tsv")\t$(sed -n 's/^peak\t\([0-9]*\)\tnonsilent_ratio\t\([0-9.]*\).*/\1/p' "$d/rms-silent.tsv")\t$(sed -n 's/^peak\t[0-9]*\tnonsilent_ratio\t\([0-9.]*\).*/\1/p' "$d/rms-silent.tsv")"
    echo "sine\t$( [ "$fail" = 0 ] && echo PASS || echo FAIL )\t$(sed -n 's/^overall_rms\t\([0-9.]*\).*/\1/p' "$d/rms-sine.tsv")\t$(sed -n 's/^peak\t\([0-9]*\)\tnonsilent_ratio\t\([0-9.]*\).*/\1/p' "$d/rms-sine.tsv")\t$(sed -n 's/^peak\t[0-9]*\tnonsilent_ratio\t\([0-9.]*\).*/\1/p' "$d/rms-sine.tsv")"
  } > "$d/rms.tsv"
  [ "$fail" = 0 ] || exit 1
  log "自检 PASS=2 FAIL=0（rms 表：$d/rms.tsv）"
  exit 0
}

# ---- 采集：专用 null-sink 的 monitor（parec 优先，pw-record 兜底） ----
# 顺序是判据的一部分（PITFALLS #841）：本机 pipewire 的 null-sink monitor 没有独立 pw Node，
# `pw-record --target <sink>.monitor` 会静默回退默认 sink ⇒ 采到桌面声音（假 audible）。
# parec -d <sink>.monitor 走 pulse 名字解析，精确命中。故 parec 在前。
capture_start() { # <wav> ⇒ 打印 "recorder_pid capture_kind"
  local wav=$1 kind pid
  if command -v parec >/dev/null 2>&1; then
    timeout -k 2 "$CAPTURE_SECONDS" parec -d "$SINK_NAME.monitor" \
      --rate=48000 --channels=2 --format=s16le --file-format=wav "$wav" >/dev/null 2>&1 &
    pid=$!
    kind=parec
  elif command -v pw-record >/dev/null 2>&1; then
    timeout -k 2 "$CAPTURE_SECONDS" pw-record --target "$SINK_NAME.monitor" \
      --rate 48000 --channels 2 --format s16 "$wav" >/dev/null 2>&1 &
    pid=$!
    kind=pw-record
  else
    die_env "parec 与 pw-record 都不存在（宿主采集面缺失）"
  fi
  echo "$pid $kind"
}

# ---- 交互注入：真实指针点击（xdotool 走 XWayland/XTEST，GTK 当真人事件收） ----
# 为什么必须：endless-tunnel 只在 PlayTone() 时 Enqueue，进 PlayScene 需要一次按钮点击（
# 上一轮把「没人点」误判成「ATL 输入 ABI 坏了」，真相见 reports/atl-input-r25-*.md）。
find_app_window() { # ⇒ 打印 "<wid> <W> <H>"（取面积最大的 android-translation-layer 窗）
  local w geo W H best="" bestarea=0 bestW=0 bestH=0
  for w in $(vscreen exec "$PROFILE" -- xdotool search --class android-translation-layer 2>/dev/null); do
    geo="$(vscreen exec "$PROFILE" -- xdotool getwindowgeometry --shell "$w" 2>/dev/null)" || continue
    W=$(printf '%s\n' "$geo" | sed -n 's/^WIDTH=//p')
    H=$(printf '%s\n' "$geo" | sed -n 's/^HEIGHT=//p')
    [ -n "$W" ] && [ -n "$H" ] || continue
    # 1x1 的占位窗（GTK/XWayland 辅助窗）不算，必须是真正的应用窗
    [ "$W" -ge 100 ] && [ "$H" -ge 100 ] || continue
    if [ $((W * H)) -gt "$bestarea" ]; then bestarea=$((W * H)); best="$w"; bestW=$W; bestH=$H; fi
  done
  [ -n "$best" ] && echo "$best $bestW $bestH"
}

tap_grid_loop() { # <秒>：在应用窗口上按 3x3 网格循环点击，直到超时
  local dur=$1 t0 wid="" W=0 H=0 xf yf
  t0=$(date +%s)
  while [ $(( $(date +%s) - t0 )) -lt "$dur" ]; do
    if [ -z "$wid" ] || ! vscreen exec "$PROFILE" -- xdotool getwindowgeometry --shell "$wid" >/dev/null 2>&1; then
      wid=""
      read -r wid W H <<<"$(find_app_window)"
      [ -n "$wid" ] && { log "tap：窗口 $wid ${W}x${H}"; echo "found $wid ${W}x${H}" >>"${TAP_LOG:-/dev/null}"; }
    fi
    if [ -z "$wid" ] || [ "$W" -le 0 ]; then sleep 1; continue; fi
    # 中心优先、再向四周加密：很多样本的按钮是居中的一块（如 endless-tunnel 的 Play 按钮
    # 宽 0.4×屏高 ≈ 屏宽 22%），3x3 的 30%/70% 两列打不中；中心点要重复，因为第一次点击
    # 常被窗管拿去给窗口焦点、应用收不到（实测首个 tap 只有 MOVE 无 BUTTON）。
    for p in 50:50 50:50 50:40 50:60 45:50 55:50 50:30 50:70 40:50 60:50 50:20 50:80 20:50 80:50; do
      xf=${p%%:*}; yf=${p##*:}
      vscreen exec "$PROFILE" -- xdotool mousemove --window "$wid" $((W * xf / 100)) $((H * yf / 100)) \
        mousedown 1 sleep 0.12 mouseup 1 >>"${TAP_LOG:-/dev/null}" 2>&1
      echo "click $wid $((W * xf / 100)) $((H * yf / 100))" >>"${TAP_LOG:-/dev/null}"
      sleep 0.4
    done
  done
}

# ---- 真跑 ----
do_run() {
  [ -n "$APK" ] || { usage >&2; exit 2; }
  case "$APK" in /*) ;; *) APK="$PWD/$APK" ;; esac
  [ -f "$APK" ] || die_env "APK 不存在: $APK"
  [ -f "$SANDBOX" ] || die_env "缺 $SANDBOX"
  command -v pactl >/dev/null 2>&1 || die_env "缺 pactl（无法建专用 null-sink）"
  pactl info >/dev/null 2>&1 || die_env "PulseAudio/PipeWire 服务器不可达（无 audio graph）"
  command -v pw-record >/dev/null 2>&1 || command -v parec >/dev/null 2>&1 \
    || die_env "pw-record/parec 都不存在"
  command -v vscreen >/dev/null 2>&1 || die_env "缺 vscreen（GUI 硬线：只走 vscreen，没有它就不跑）"

  local stem; stem="$(basename "${APK%.apk}")"
  local run_dir="$OUT_ROOT/$stem"
  mkdir -p "$run_dir" || die_env "建不了 $run_dir"

  # ① 专用 null-sink（收尾必卸载 ⇒ 不留残模块）
  local mod_id
  mod_id="$(pactl load-module module-null-sink sink_name="$SINK_NAME" \
    sink_properties="device.description=ATL-audio-probe-r23")" \
    || die_env "module-null-sink 加载失败"
  trap 'pactl unload-module "$mod_id" >/dev/null 2>&1 || true' EXIT INT TERM
  sleep 1

  # ② 沙箱跑（后台）+ 等 ATL 真正起来（atl.log 出现 = 内层已 exec）
  local rc=0
  ATL_P2_OUT="$OUT_ROOT/$stem-sandbox" PULSE_SINK="$SINK_NAME" \
    timeout -k 20 150 env PULSE_SINK="$SINK_NAME" bash "$SANDBOX" --run "$APK" \
      -t "$TIMEOUT" -p "$PROFILE" > "$run_dir/run.log" 2>&1 &
  local sand_pid=$!
  local waited=0
  while [ "$waited" -lt 25 ]; do
    # 内层 atl.log 由沙箱在 RAW 下生成；等它出现再开采（错过前几百 ms 无妨，tunnel 音频是持续的）
    [ -n "$(find "$OUT_ROOT/$stem-sandbox" -name 'atl.log' 2>/dev/null | head -1)" ] && break
    sleep 1; waited=$((waited + 1))
  done
  log "ATL 启动等待 ${waited}s；开始采集 ${CAPTURE_SECONDS}s（目标 = $SINK_NAME.monitor，非默认 sink）"
  local tap_pid=""
  if [ "$TAP" = 1 ]; then
    if command -v xdotool >/dev/null 2>&1; then
      # ATL 只跑 TIMEOUT 秒，点击窗口也要在这段时间内：多给 4 s 但不超过采集长度
      ( tap_grid_loop $(( TIMEOUT + 4 )) ) & tap_pid=$!
      log "交互注入：--tap 开启（3x3 网格，xdotool/XTEST）"
    else
      log "WARN: --tap 但缺 xdotool，跳过交互注入（大概率判 silent）"
    fi
  fi

  # ③ 采集 + 等沙箱收尾
  local wav="$run_dir/capture.wav"
  read -r rec_pid rec_kind <<<"$(capture_start "$wav")"
  wait "$sand_pid" 2>/dev/null || rc=$?
  [ -n "$tap_pid" ] && { kill "$tap_pid" 2>/dev/null; wait "$tap_pid" 2>/dev/null || true; }
  wait "$rec_pid" 2>/dev/null || true
  trap - EXIT INT TERM
  pactl unload-module "$mod_id" >/dev/null 2>&1 || true
  log "沙箱 rc=$rc；采集器=$rec_kind"

  # ④ 采集件有效性与三态判定
  [ -s "$wav" ] || die_env "采集件为空/不存在（$rec_kind 采集失败 ⇒ 环境问题）"
  local line rms peak ratio cls
  line="$(analyze_wav "$wav" "$run_dir/rms.tsv")" || die_env "采集件解析失败（非 wav/PCM？）"
  read -r rms peak ratio <<<"$line"
  cls="$(classify "$rms" "$ratio")"
  md5sum "$wav" > "$run_dir/capture.md5"
  {
    echo "verdict\t$cls"
    echo "rms\t$rms"
    echo "peak\t$peak"
    echo "nonsilent_ratio\t$ratio"
    echo "thresholds\teps=$EPS audible_rms=$AUDIBLE_RMS nonsilent_ratio=$NONSILENT_RATIO"
    echo "sink\t$SINK_NAME.monitor (专用 null-sink，非默认)"
    echo "capture\t$rec_kind ${CAPTURE_SECONDS}s"
    echo "sandbox_rc\t$rc"
  } > "$run_dir/verdict.tsv"
  log "判定：$cls（RMS=$rms peak=$peak 非静音帧比=$ratio；阈值 RMS≥$AUDIBLE_RMS 且 ratio≥$NONSILENT_RATIO）"
  [ "$cls" = audible ] && exit 0
  [ "$cls" = silent ] && exit 1
  exit 2
}

while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help) usage; exit 0 ;;
    --self-test) MODE=selftest; shift ;;
    --run) MODE=run; shift; APK="${1:-}"; shift ;;
    --tap) TAP=1; shift ;;
    -o|--out) OUT_ROOT="$2"; shift 2 ;;
    -p|--profile) PROFILE="$2"; shift 2 ;;
    -t|--timeout) TIMEOUT="$2"; shift 2 ;;
    *) echo "未知参数: $1" >&2; usage >&2; exit 2 ;;
  esac
done
# 相对路径就地绝对化（同 atl-sandbox.sh 的 2026-12-06 修复）：否则沙箱内层建 appdata 失败
case "$OUT_ROOT" in /*) ;; *) OUT_ROOT="$PWD/$OUT_ROOT" ;; esac
if [ -n "${APK:-}" ]; then
	case "$APK" in /*) ;; *) APK="$PWD/$APK" ;; esac
fi

printf 'screen_teardown=N/A\nscreen_teardown_reason=host-only ATL vscreen/headless display（不碰平板 Linux 面板）\n'
case "$MODE" in
  selftest) do_self_test ;;
  run) do_run ;;
  *) usage >&2; exit 2 ;;
esac
