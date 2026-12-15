#!/bin/bash
# r106 lane E · 音频面：图级 A/B/NEG 三次取样（设备宿主执行，外层持 device-lock）
set -uo pipefail
A="adb -s 10.177.0.2:5555"
D=/tmp/r106-audio
mkdir -p "$D"
say() { echo "== $*"; }
nodes() { XDG_RUNTIME_DIR=/run/user/1001 pw-dump 2>/dev/null | python3 -c '
import json,sys
d=json.load(sys.stdin)
out=[]
for o in d:
    if o.get("type")=="PipeWire:Interface:Node":
        p=o.get("info",{}).get("props",{})
        n=p.get("node.name","")
        if n.startswith("droidloom"): out.append(n)
print("droidloom_nodes=%d %s" % (len(out), ",".join(out)))'; }
links() { XDG_RUNTIME_DIR=/run/user/1001 pw-dump 2>/dev/null | python3 -c '
import json,sys
d=json.load(sys.stdin)
names={}
for o in d:
    if o.get("type")=="PipeWire:Interface:Node":
        names[o["id"]]=o.get("info",{}).get("props",{}).get("node.name","")
n=0; tgt=set()
for o in d:
    if o.get("type")=="PipeWire:Interface:Link":
        i=o.get("info",{}).get("output-node-id"); on=o.get("info",{}).get("input-node-id")
        if names.get(i,"").startswith("droidloom") or names.get(on,"").startswith("droidloom"):
            n+=1; tgt.add(names.get(i,"")); tgt.add(names.get(on,""))
print("droidloom_links=%d peers=%s" % (n, ",".join(sorted(x for x in tgt if x))))'; }
logcnt() { journalctl -b _UID=1001 _SYSTEMD_USER_UNIT=droidloom-audio.service --no-pager 2>/dev/null | grep -c "droidloom-audio: Playback" || true; }

say "epoch A: play (am start AudioPreview)"
L0=$(logcnt)
$A shell 'am start -n com.android.music/.AudioPreview -a android.intent.action.VIEW -d "content://media/internal/audio/media/170"' 2>&1 | tail -1
sleep 2
nodes; links
L1=$(logcnt); echo "broker_playback_log_lines: before=$L0 after=$L1"
$A shell 'dumpsys audio | grep -E "AudioPlaybackConfiguration piid" | tail -1'
$A shell 'am force-stop com.android.music' 2>&1 | tail -1
sleep 2

say "epoch B: idle (no playback)"
nodes; links

say "epoch NEG: broker stopped + play"
systemctl --user -M xuqianhui1001@ stop droidloom-audio.service 2>&1 | tail -1
sleep 1
$A shell 'am start -n com.android.music/.AudioPreview -a android.intent.action.VIEW -d "content://media/internal/audio/media/170"' 2>&1 | tail -1
sleep 2
nodes; links
L2=$(logcnt); echo "broker_playback_log_lines: after_NEG=$L2"
$A shell 'am force-stop com.android.music' 2>&1 | tail -1

say "restore broker"
systemctl --user -M xuqianhui1001@ start droidloom-audio.service 2>&1 | tail -1
sleep 1
systemctl --user -M xuqianhui1001@ is-active droidloom-audio.service droidloom-audio.socket 2>&1
say "state"
systemctl --failed --no-legend | wc -l
say done
