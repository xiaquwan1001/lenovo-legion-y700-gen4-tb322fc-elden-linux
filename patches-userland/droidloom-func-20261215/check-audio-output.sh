#!/bin/sh
# check-audio-output.sh — r106 lane E · droidloom 音频输出面的可机检判据（PCM 级）
#
# 用途：对宿主 PipeWire sink 的 monitor 录音（s16le / 48 kHz / 2ch）计算 RMS，
#       按阈值判 PASS/FAIL；并能在离线造样本上自证「有牙」（--selftest 含阴性对照）。
#
# 用法：
#   check-audio-output.sh --pcm <file.raw> [--min-rms 100]    # 判据：rms >= 阈值 → rc 0；否则 rc 1
#   check-audio-output.sh --gen {tone|zero} <out.raw> [secs]  # 造样本（离线）
#   check-audio-output.sh --selftest                          # 阴性对照自检（tone 必须 PASS、zero 必须 FAIL）
#
# 退出码：0 = PASS；1 = FAIL（判据不成立）；2 = 用法/输入错
# 说明：阈值默认 100 LSB（≈ -50.3 dBFS，16-bit）；实测噪声底是严格 0（见报告 §5）。
set -u
RC=0
PY=$(command -v python3) || { echo "check-audio-output: python3 必需" >&2; exit 2; }
[ -n "$PY" ] || exit 2

analyze() { # <file> <min-rms>
  [ -f "$1" ] || { echo "check-audio-output: 缺文件 $1" >&2; return 2; }
  "$PY" - "$1" "$2" <<'EOF'
import struct, sys, math
path = sys.argv[1]
min_rms = float(sys.argv[2]) if len(sys.argv) > 2 else 100.0
data = open(path, "rb").read()
n = len(data) // 2
if n == 0:
    print("FAIL: empty pcm file (%s)" % path); sys.exit(1)
vals = struct.unpack("<%dh" % n, data[: n * 2])
sq = sum(v * v for v in vals)
rms = math.sqrt(sq / n)
peak = max(abs(v) for v in vals)
frames = n // 2
dbfs = 20 * math.log10(rms / 32768.0) if rms else -200.0
verdict = "PASS" if rms >= min_rms else "FAIL"
print("%s: file=%s frames=%d rms=%.2f (%.1f dBFS) peak=%d min_rms=%.0f"
      % (verdict, path, frames, rms, dbfs, peak, min_rms))
sys.exit(0 if rms >= min_rms else 1)
EOF
}

gen() { # <kind> <out> [secs]
  "$PY" - "$1" "$2" "${3:-2}" <<'EOF'
import struct, sys, math
kind, out, secs = sys.argv[1], sys.argv[2], float(sys.argv[3])
rate, ch = 48000, 2
n = int(rate * secs)
buf = bytearray()
for i in range(n):
    v = 0
    if kind == "tone":
        v = int(12000 * math.sin(2 * math.pi * 1000.0 * i / rate))
    elif kind != "zero":
        raise SystemExit("check-audio-output: --gen kind 只接受 tone|zero")
    buf += struct.pack("<hh", v, v)
open(out, "wb").write(bytes(buf))
print("gen %s: %s frames=%d" % (kind, out, n))
EOF
}

selftest() {
  T=$(mktemp -d) || exit 2
  ok=0; bad=0
  say() { printf '  %s: %s\n' "$1" "$2"; }
  # 1) 正样本：1 kHz 正弦必须 PASS（rc=0）
  gen tone "$T/tone.raw" 1 >/dev/null
  if analyze "$T/tone.raw" 100 >/dev/null 2>&1; then ok=$((ok+1)); say ok "NEG-POS tone.raw → PASS"; else bad=$((bad+1)); say FAIL "tone.raw 应 PASS"; fi
  # 2) 阴性对照：全零 PCM 必须 FAIL（rc=1）
  gen zero "$T/zero.raw" 1 >/dev/null
  analyze "$T/zero.raw" 100 >/dev/null 2>&1; rc=$?
  if [ "$rc" = 1 ]; then ok=$((ok+1)); say ok "NEG zero.raw → FAIL(rc=1)"; else bad=$((bad+1)); say FAIL "zero.raw 应 FAIL(rc=1)，实际 rc=$rc"; fi
  # 3) 空文件必须 FAIL（rc=1）
  : > "$T/empty.raw"
  analyze "$T/empty.raw" 100 >/dev/null 2>&1; rc=$?
  if [ "$rc" = 1 ]; then ok=$((ok+1)); say ok "NEG empty.raw → FAIL(rc=1)"; else bad=$((bad+1)); say FAIL "empty.raw 应 FAIL(rc=1)，实际 rc=$rc"; fi
  # 4) 阈值可调：tone 用极高阈值必须 FAIL（证明阈值被真的读入）
  if ! analyze "$T/tone.raw" 30000 >/dev/null 2>&1; then ok=$((ok+1)); say ok "NEG tone.raw@min_rms=30000 → FAIL"; else bad=$((bad+1)); say FAIL "极高阈值应 FAIL"; fi
  # 5) 缺文件必须 rc=2（用法/输入错，不冒充判据红）
  analyze "$T/nope.raw" 100 >/dev/null 2>&1; rc=$?
  if [ "$rc" = 2 ]; then ok=$((ok+1)); say ok "NEG missing file → rc=2"; else bad=$((bad+1)); say FAIL "缺文件应 rc=2，实际 rc=$rc"; fi
  rm -rf "$T"
  echo "== selftest: ok=$ok bad=$bad =="
  [ "$bad" = 0 ]
}

case "${1:-}" in
  --pcm)
    shift; [ $# -ge 1 ] || { echo "usage: $0 --pcm <file.raw> [--min-rms N]" >&2; exit 2; }
    F=$1; shift
    MIN=100
    [ "${1:-}" = "--min-rms" ] && MIN=${2:-100}
    analyze "$F" "$MIN"; RC=$? ;;
  --gen)
    shift; [ $# -ge 2 ] || { echo "usage: $0 --gen {tone|zero} <out.raw> [secs]" >&2; exit 2; }
    gen "$1" "$2" "${3:-2}"; RC=$? ;;
  --selftest)
    selftest; RC=$? ;;
  -h|--help) sed -n '2,16p' "$0"; RC=0 ;;
  *) echo "usage: $0 --pcm <file.raw> [--min-rms N] | --gen {tone|zero} <out.raw> [secs] | --selftest" >&2; exit 2 ;;
esac
exit "$RC"
