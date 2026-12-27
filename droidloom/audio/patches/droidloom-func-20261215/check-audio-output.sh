#!/bin/sh
# check-audio-output.sh — r106 lane E · droidloom 音频输出面的可机检判据（PCM 级）
#
# 用途：对宿主 PipeWire sink 的 monitor 录音（s16le / 48 kHz / 2ch）计算 RMS，
#       按阈值判 PASS/FAIL；并能在离线造样本上自证「有牙」（--selftest 含阴性对照）。
#
# 用法：
#   check-audio-output.sh --pcm <file.raw> [--min-rms 300]    # 判据：rms >= 阈值 → rc 0；否则 rc 1
#   check-audio-output.sh --pcm <A.raw> --baseline <B.raw> [--min-rms 300] [--min-ratio 5]
#       成对 A/B 判据（推荐）：A 臂 rms ≥ 阈值 且 A ≥ min_ratio × B 臂 rms；
#       用于挡住本底臂（如 B2 rms=113.52）越旧阈值 100 的假 PASS。
#   check-audio-output.sh --gen {tone|zero} <out.raw> [secs]  # 造样本（离线）
#   check-audio-output.sh --selftest                          # 阴性对照自检（tone 必须 PASS、zero 必须 FAIL）
#
# 退出码：0 = PASS；1 = FAIL（判据不成立）；2 = 用法/输入错
# 口径（2026-12-27 收紧）：单文件默认阈值 100 → 300 LSB（≈ -40.8 dBFS）。
#   现机实测底噪臂 B2=113.52 / B3=77.70 / B4=86.13，旧阈值 100 会让 B2 误 PASS；
#   干净起播臂 A3=970.16 / A2=2416.42 仍 PASS。报告见 droidloom 67-audio-pcm §6。
set -u
RC=0
PY=$(command -v python3) || { echo "check-audio-output: python3 必需" >&2; exit 2; }
[ -n "$PY" ] || exit 2

analyze() { # <file> <min_rms> [baseline] [min_ratio]
  [ -f "$1" ] || { echo "check-audio-output: 缺文件 $1" >&2; return 2; }
  if [ -n "${3:-}" ] && [ ! -f "$3" ]; then
    echo "check-audio-output: 缺 baseline 文件 $3" >&2; return 2
  fi
  "$PY" - "$1" "$2" "${3:-}" "${4:-5}" <<'PYEOF'
import struct, sys, math
path = sys.argv[1]
min_rms = float(sys.argv[2]) if len(sys.argv) > 2 and sys.argv[2] else 300.0
base_path = sys.argv[3] if len(sys.argv) > 3 else ""
min_ratio = float(sys.argv[4]) if len(sys.argv) > 4 and sys.argv[4] else 5.0

def stats(p):
    data = open(p, "rb").read()
    n = len(data) // 2
    if n == 0:
        return None
    vals = struct.unpack("<%dh" % n, data[: n * 2])
    sq = sum(v * v for v in vals)
    rms = math.sqrt(sq / n)
    peak = max(abs(v) for v in vals)
    frames = n // 2
    dbfs = 20 * math.log10(rms / 32768.0) if rms else -200.0
    return frames, rms, dbfs, peak

a = stats(path)
if a is None:
    print("FAIL: empty pcm file (%s)" % path); sys.exit(1)
frames, rms, dbfs, peak = a
ok = rms >= min_rms
extra = ""
if base_path:
    b = stats(base_path)
    if b is None:
        print("FAIL: empty baseline pcm file (%s)" % base_path); sys.exit(1)
    base_rms = b[1]
    ratio = (rms / base_rms) if base_rms > 0 else (float("inf") if rms > 0 else 0.0)
    paired_ok = rms >= min_ratio * base_rms
    ok = ok and paired_ok
    extra = " baseline_rms=%.2f ratio=%.2fx min_ratio=%.1f paired=%s" % (
        base_rms, ratio if ratio != float("inf") else 999999.0, min_ratio,
        "PASS" if paired_ok else "FAIL")
verdict = "PASS" if ok else "FAIL"
print("%s: file=%s frames=%d rms=%.2f (%.1f dBFS) peak=%d min_rms=%.0f%s"
      % (verdict, path, frames, rms, dbfs, peak, min_rms, extra))
sys.exit(0 if ok else 1)
PYEOF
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
  # 1) 正样本：1 kHz 正弦必须 PASS（rc=0，默认阈值 300）
  gen tone "$T/tone.raw" 1 >/dev/null
  if analyze "$T/tone.raw" 300 >/dev/null 2>&1; then ok=$((ok+1)); say ok "NEG-POS tone.raw → PASS"; else bad=$((bad+1)); say FAIL "tone.raw 应 PASS"; fi
  # 2) 阴性对照：全零 PCM 必须 FAIL（rc=1）
  gen zero "$T/zero.raw" 1 >/dev/null
  analyze "$T/zero.raw" 300 >/dev/null 2>&1; rc=$?
  if [ "$rc" = 1 ]; then ok=$((ok+1)); say ok "NEG zero.raw → FAIL(rc=1)"; else bad=$((bad+1)); say FAIL "zero.raw 应 FAIL(rc=1)，实际 rc=$rc"; fi
  # 3) 空文件必须 FAIL（rc=1）
  : > "$T/empty.raw"
  analyze "$T/empty.raw" 300 >/dev/null 2>&1; rc=$?
  if [ "$rc" = 1 ]; then ok=$((ok+1)); say ok "NEG empty.raw → FAIL(rc=1)"; else bad=$((bad+1)); say FAIL "empty.raw 应 FAIL(rc=1)，实际 rc=$rc"; fi
  # 4) 阈值可调：tone 用极高阈值必须 FAIL（证明阈值被真的读入）
  if ! analyze "$T/tone.raw" 30000 >/dev/null 2>&1; then ok=$((ok+1)); say ok "NEG tone.raw@min_rms=30000 → FAIL"; else bad=$((bad+1)); say FAIL "极高阈值应 FAIL"; fi
  # 5) 缺文件必须 rc=2（用法/输入错，不冒充判据红）
  analyze "$T/nope.raw" 300 >/dev/null 2>&1; rc=$?
  if [ "$rc" = 2 ]; then ok=$((ok+1)); say ok "NEG missing file → rc=2"; else bad=$((bad+1)); say FAIL "缺文件应 rc=2，实际 rc=$rc"; fi
  # 6) B2 类本底臂（rms≈113.5）：默认阈值 300 必红，不再误 PASS
  "$PY" - "$T/weak.raw" <<'PYEOF'
import struct, sys, math
n=48000
buf=bytearray()
for i in range(n):
    v=int(160*math.sin(2*math.pi*48.5*i/48000.0))  # rms≈113.1（≈ B2 本底 113.52）
    buf+=struct.pack("<hh",v,v)
open(sys.argv[1],"wb").write(bytes(buf))
PYEOF
  analyze "$T/weak.raw" 300 >/dev/null 2>&1; rc=$?
  if [ "$rc" = 1 ]; then ok=$((ok+1)); say ok "NEG weak.raw(B2-like rms~113)@default300 → FAIL(rc=1)"; else bad=$((bad+1)); say FAIL "B2-like 本底应 FAIL(rc=1)，实际 rc=$rc"; fi
  # 7) 成对判据正控：A 臂 ≈970 vs B 臂 ≈77.7（A3/B3 实测比例约 12.5×）必须 PASS
  "$PY" - "$T/a3.raw" "$T/b3.raw" <<'PYEOF'
import struct, sys, math
for out, amp in ((sys.argv[1], 1372), (sys.argv[2], 110)):
    n=48000
    buf=bytearray()
    for i in range(n):
        v=int(amp*(math.sin(2*math.pi*440*i/48000.0)+0.5*math.sin(2*math.pi*880*i/48000.0)))
        buf+=struct.pack("<hh",v,v)
    open(out,"wb").write(bytes(buf))
PYEOF
  if analyze "$T/a3.raw" 300 "$T/b3.raw" 5 >/dev/null 2>&1; then ok=$((ok+1)); say ok "POS paired A3-like/B3-like → PASS"; else bad=$((bad+1)); say FAIL "成对 A3/B3 应 PASS"; fi
  # 8) 成对判据反控：把 B2-like 113 当 A 臂、B3-like 77.7 当 B 臂（比例≈1.46 < 5）即使 --min-rms 50 也必须 FAIL
  analyze "$T/weak.raw" 50 "$T/b3.raw" 5 >/dev/null 2>&1; rc=$?
  if [ "$rc" = 1 ]; then ok=$((ok+1)); say ok "NEG paired B2-like/B3-like（ratio<5）→ FAIL(rc=1)"; else bad=$((bad+1)); say FAIL "成对低比例应 FAIL(rc=1)，实际 rc=$rc"; fi
  rm -rf "$T"
  echo "== selftest: ok=$ok bad=$bad =="
  [ "$bad" = 0 ]
}

case "${1:-}" in
  --pcm)
    shift; [ $# -ge 1 ] || { echo "usage: $0 --pcm <file.raw> [--baseline B.raw] [--min-rms N] [--min-ratio R]" >&2; exit 2; }
    F=$1; shift
    MIN=300
    BASE=""
    RATIO=5
    while [ $# -gt 0 ]; do
      case "$1" in
        --min-rms)   MIN=${2:-300}; shift 2 ;;
        --baseline)  BASE=${2:-}; shift 2 ;;
        --min-ratio) RATIO=${2:-5}; shift 2 ;;
        *) echo "usage: $0 --pcm <file.raw> [--baseline B.raw] [--min-rms N] [--min-ratio R]" >&2; exit 2 ;;
      esac
    done
    analyze "$F" "$MIN" "$BASE" "$RATIO"; RC=$? ;;
  --gen)
    shift; [ $# -ge 2 ] || { echo "usage: $0 --gen {tone|zero} <out.raw> [secs]" >&2; exit 2; }
    gen "$1" "$2" "${3:-2}"; RC=$? ;;
  --selftest)
    selftest; RC=$? ;;
  -h|--help) sed -n '2,22p' "$0"; RC=0 ;;
  *) echo "usage: $0 --pcm <file.raw> [--baseline B.raw] [--min-rms N] [--min-ratio R] | --gen {tone|zero} <out.raw> [secs] | --selftest" >&2; exit 2 ;;
esac
exit "$RC"
