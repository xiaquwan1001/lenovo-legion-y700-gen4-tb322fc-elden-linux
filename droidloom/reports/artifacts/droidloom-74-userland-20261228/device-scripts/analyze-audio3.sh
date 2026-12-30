#!/bin/bash
# analyze-audio3.sh — host-side analysis of audio-test3.sh arms (B7/A5/B8, vol 15/15 raised) + pw node states
set -uo pipefail
cd "$(dirname "$0")/../../../../.." || exit 1
A=droidloom/reports/artifacts/droidloom-74-userland-20261228
CHK=droidloom/audio/patches/droidloom-func-20261215/check-audio-output.sh
LOG="$A/logs/26-audio-analysis3.txt"
{
  echo "==== check-audio-output.sh: single-file (default min-rms=300) ===="
  for f in B7 A5 B8; do
    sh "$CHK" --pcm "$A/raw/$f.raw"; echo "$f single rc=$?"
  done
  echo "==== check-audio-output.sh: paired A/B (default min-rms=300, min-ratio=5) ===="
  sh "$CHK" --pcm "$A/raw/A5.raw" --baseline "$A/raw/B7.raw"; echo "A5_vs_B7 rc=$?"
  sh "$CHK" --pcm "$A/raw/A5.raw" --baseline "$A/raw/B8.raw"; echo "A5_vs_B8 rc=$?"
  sh "$CHK" --pcm "$A/raw/B7.raw" --baseline "$A/raw/B8.raw"; echo "B7_vs_B8 rc=$?"
  echo "==== per-second RMS/peak + pwdump node states ===="
  python3 - "$A/raw" <<'PYEOF'
import json, math, os, struct, sys
raw = sys.argv[1]
def sec_stats(path):
    d = open(path, "rb").read(); n = len(d)//2
    vals = struct.unpack("<%dh" % n, d[:n*2])
    out = []; step = 48000*2
    for i in range(0, n, step):
        seg = vals[i:i+step]
        if not seg: break
        out.append("%.0f/%d" % (math.sqrt(sum(v*v for v in seg)/len(seg)), max(abs(v) for v in seg)))
    return out
for f in ("B7", "A5", "B8"):
    p = os.path.join(raw, f + ".raw")
    d = open(p, "rb").read(); n = len(d)//2
    vals = struct.unpack("<%dh" % n, d[:n*2])
    rms = math.sqrt(sum(v*v for v in vals)/n)
    print("%s total frames=%d rms=%.2f peak=%d per-second(rms/peak)=%s" % (
        f, n//2, rms, max(abs(v) for v in vals), " ".join(sec_stats(p))))
print("-- pwdump node states (droidloom*/pw-cat) --")
for arm in ("B7", "A5", "B8"):
    data = json.load(open(os.path.join(raw, "pwdump-%s.json" % arm)))
    found = []
    for o in data:
        if o.get("type") == "PipeWire:Interface:Node":
            info = o.get("info", {}) or {}
            p = info.get("props", {}) if isinstance(info, dict) else {}
            name = p.get("node.name") or p.get("media.name") or ""
            if name.startswith("droidloom") or name == "pw-cat":
                found.append("node %s %s state=%s" % (o["id"], name, info.get("state")))
    print("%s: %s" % (arm, "; ".join(found) if found else "(none)"))
PYEOF
  echo "==== raw sha256 ===="
  sha256sum "$A"/raw/B7.raw "$A"/raw/A5.raw "$A"/raw/B8.raw
} > "$LOG" 2>&1
cat "$LOG"
