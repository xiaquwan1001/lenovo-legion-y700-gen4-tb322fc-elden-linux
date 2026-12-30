#!/usr/bin/env python3
"""ssc-orientation-20261229: 只读解析/关联工具 (offline, no device access).

区分四个层面并分别输出：Android 类型名(原厂 sensorservice)、SSC data_type(SUID/属性)、
固件可见性(SUID 发现列表)、是否出事件(Android 最近事件)。空结果只写「本次查询未见」，
不写「硬件缺失」。

子命令:
  android FILE                         解析原厂 sensorservice-locked.txt
  probe LOG                            解析 SSC SUID/attributes 探针日志
  report --android FILE --probe LOG    合并输出 JSON（含 verdict 字段）
  selftest                             正反例 + 真实备份只读回归自测
"""
import argparse
import hashlib
import json
import re
import sys
import tempfile
from pathlib import Path

ATTR_NAMES = {
    0: "name", 1: "vendor", 2: "type", 3: "available", 4: "version", 5: "api",
    6: "sample_rate", 7: "sample_resolutions", 8: "fifo_size",
    9: "active_current", 10: "sleep_current", 11: "available_ranges",
    12: "operating_modes", 13: "dri", 14: "stream_sync", 15: "event_size",
    16: "stream_type", 17: "dynamic", 18: "hardware_id", 19: "rigid_body",
    20: "mount_matrix", 21: "physical_sensor", 22: "physical_sensor_tests",
    23: "selected_resolution", 24: "selected_range", 25: "low_latency_rates",
    26: "passive_request",
}
STREAM_TYPE = {0: "continuous", 1: "on-change"}
ORIENT_RE = re.compile(r"orient|rotation|rotv|device_rot", re.IGNORECASE)

RE_SENSOR = re.compile(
    r"^(0x[0-9a-fA-F]+)\) (.+?)\s+\| ([^|]+?)\s+\| ver: (\d+) \| "
    r"type: ([A-Za-z0-9_.]+)\((\d+)\) \| perm: (\S+) \| flags: (0x[0-9a-fA-F]+)\s*$"
)
RE_MODE = re.compile(r"^\t(continuous|on-change|one-shot|special-trigger)\b(.*)$")
RE_EVENT_HDR = re.compile(r"^(.+?): last (\d+) events\s*$")
RE_EVENT = re.compile(r"^\t\s*\d+ \(ts=([0-9.]+), wall=([0-9:.]+)\) (.*)$")
RE_CONN = re.compile(r"^(.+?) \(handle=(0x[0-9a-fA-F]+), connections=(\d+)\)\s*$")


def parse_android(text):
    sensors, events, connections = [], {}, []
    cur = None
    mode = "scan"
    ev_name = None
    for line in text.splitlines():
        m = RE_SENSOR.match(line)
        if m:
            handle, name, vendor, ver, tname, tid, perm, flags = m.groups()
            cur = {
                "handle": handle, "name": name.strip(), "vendor": vendor.strip(),
                "version": int(ver), "android_type": tname, "type_id": int(tid),
                "flags": flags, "mode": None, "min_rate_hz": None,
                "max_rate_hz": None, "max_delay_us": None, "min_delay_us": None,
            }
            sensors.append(cur)
            continue
        if cur is not None:
            mm = RE_MODE.match(line)
            if mm:
                cur["mode"] = mm.group(1)
                rest = mm.group(2)
                for k, pat in (("min_rate_hz", r"minRate=([0-9.]+)Hz"),
                               ("max_rate_hz", r"maxRate=([0-9.]+)Hz"),
                               ("max_delay_us", r"maxDelay=(-?\d+)us"),
                               ("min_delay_us", r"minDelay=(-?\d+)us")):
                    v = re.search(pat, rest)
                    if v:
                        cur[k] = float(v.group(1)) if "." in v.group(1) or "Rate" in k else int(v.group(1))
                continue
        if line.strip() == "Recent Sensor events:":
            mode = "events"
            cur = None
            ev_name = None
            continue
        if mode == "events":
            mh = RE_EVENT_HDR.match(line)
            if mh:
                ev_name = re.sub(r"\s+", " ", mh.group(1).strip())
                events[ev_name] = {"declared": int(mh.group(2)), "samples": []}
                continue
            if ev_name:
                me = RE_EVENT.match(line)
                if me:
                    vals = [float(x) for x in re.findall(r"-?\d+(?:\.\d+)?", me.group(3))]
                    events[ev_name]["samples"].append(
                        {"ts": float(me.group(1)), "wall": me.group(2), "values": vals})
            elif line and not line.startswith("\t") and line.strip():
                mode = "scan"
                ev_name = None
        mc = RE_CONN.match(line)
        if mc:
            connections.append({"name": re.sub(r"\s+", " ", mc.group(1).strip()),
                                "handle": mc.group(2), "connections": int(mc.group(3))})
    for ev in events.values():
        ev["observed"] = len(ev["samples"])
    return {"sensors": sensors, "events": events, "connections": connections}


def _attr_values(rest):
    vals = []
    for tok in rest.split():
        if len(tok) < 2 or tok[1] != ":":
            continue
        k, v = tok[0], tok[2:]
        try:
            if k == "f":
                vals.append(("f", float(v)))
            elif k == "i":
                vals.append(("i", int(v)))
            elif k == "b":
                vals.append(("b", v == "1"))
            elif k == "s":
                vals.append(("s", v))
        except ValueError:
            vals.append(("?", tok))
    return vals


def decode_attrs(attrs):
    out = {"raw_ids": sorted(attrs.keys()), "name": None, "vendor": None,
           "type": None, "available": None, "version": None, "stream_type": None,
           "stream_type_name": None, "sample_rates_hz": [], "low_latency_rates_hz": [],
           "dynamic": None, "physical_sensor": None, "event_size": None}
    def first(key, kind=None):
        for k, v in attrs.get(key, []):
            if kind is None or k == kind:
                return v
        return None
    out["name"] = first(0, "s")
    out["vendor"] = first(1, "s")
    out["type"] = first(2, "s")
    out["available"] = first(3, "b")
    out["version"] = first(4, "i")
    st = first(16, "i")
    out["stream_type"] = st
    out["stream_type_name"] = STREAM_TYPE.get(st)
    out["sample_rates_hz"] = [v for k, v in attrs.get(6, []) if k == "f"]
    out["low_latency_rates_hz"] = [v for k, v in attrs.get(25, []) if k == "f"]
    out["dynamic"] = first(17, "b")
    out["physical_sensor"] = first(21, "b")
    out["event_size"] = first(15, "i")
    return out


RE_SEG = re.compile(r"^=== probe \[(.+?)\] data_type='(.*)' timeout=(\d+)s ===\s*$")


def parse_probe(text):
    segments = []
    cur = None
    cur_dt = None
    enabling_lines = 0

    def new_seg(label, dtype, tmo):
        return {"label": label, "requested_data_type": dtype, "timeout_s": int(tmo),
                "suid_responses": [], "discovered": [], "unavailable": [],
                "probe_lines": [], "attrs_by_discovered": {}, "current_dt": None,
                "probe_rc": None}

    for line in text.splitlines():
        ms = RE_SEG.match(line)
        if ms:
            cur = new_seg(*ms.groups())
            segments.append(cur)
            cur_dt = None
            continue
        if cur is None:
            cur = new_seg("(default)", None, 0)
            segments.append(cur)
        if "Enabling sensor" in line:
            enabling_lines += 1
        m = re.search(r"PROBE_RC\[([^\]]+)\]=(\d+)", line)
        if m:
            cur["probe_rc"] = int(m.group(2))
            continue
        m = re.search(r"SUIDRESP data_type=(\S*) n_uid=(\d+) uids=(\S*)", line)
        if m:
            dt = "" if m.group(1) in ("(null)", "-") else m.group(1)
            if not dt and "(null)" in line:
                dt = ""
            uids = [] if m.group(3) == "-" else m.group(3).split(",")
            cur["suid_responses"].append({"data_type": dt, "n_uid": int(m.group(2)),
                                          "uids": uids})
            continue
        m = re.search(r"Discovered '([^']+)' sensor \(([0-9]+) ([0-9]+)\)", line)
        if m:
            cur["discovered"].append({"data_type": m.group(1), "uid_high": m.group(2),
                                      "uid_low": m.group(3)})
            cur_dt = m.group(1)
            cur["attrs_by_discovered"].setdefault(cur_dt, {})
            continue
        m = re.search(r"No '([^']+)' sensor available", line)
        if m:
            cur["unavailable"].append(m.group(1))
            continue
        m = re.search(r"ATTRPROBE id=(\d+) n=(\d+)(.*)$", line)
        if m:
            dt = cur_dt or "(unknown)"
            cur["attrs_by_discovered"].setdefault(dt, {})[int(m.group(1))] = _attr_values(m.group(3))
            continue
        if re.search(r"\bPROBE data_type=", line):
            cur["probe_lines"].append(line.strip())
    for seg in segments:
        seg["decoded"] = {dt: decode_attrs(a) for dt, a in seg["attrs_by_discovered"].items()}
    return {"segments": segments, "enabling_lines": enabling_lines}


def summarize(android, probe):
    verdict = {}
    if android is not None:
        do = [s for s in android["sensors"] if s["type_id"] == 27]
        acc = [s for s in android["sensors"] if s["type_id"] == 1]
        do_ev = {k: v["observed"] for k, v in android["events"].items()
                 if "Device Orientation" in k and v["observed"] > 0}
        verdict["android"] = {
            "device_orientation_sensors": [
                {"handle": s["handle"], "name": s["name"], "vendor": s["vendor"],
                 "mode": s["mode"], "android_type": s["android_type"]} for s in do],
            "device_orientation_events": do_ev,
            "accel_positive_control": [
                {"handle": s["handle"], "name": s["name"], "mode": s["mode"],
                 "min_rate_hz": s["min_rate_hz"], "max_rate_hz": s["max_rate_hz"]}
                for s in acc],
        }
    if probe is not None:
        seen = {}
        for seg in probe["segments"]:
            for r in seg["suid_responses"]:
                if r["data_type"] and r["data_type"] != "registry":
                    seen[r["data_type"]] = seen.get(r["data_type"], 0) + r["n_uid"]
        found = {}
        for seg in probe["segments"]:
            for dt, dec in seg["decoded"].items():
                if dec["name"] or dec["type"] or dec["sample_rates_hz"]:
                    found[dt] = dec
        candidates = sorted([d for d in list(seen) + list(found)
                             if ORIENT_RE.search(d)] +
                            [d for d, a in found.items()
                             if ORIENT_RE.search((a.get("name") or "") + " " + (a.get("type") or ""))])
        candidates = sorted(set(candidates))
        verdict["ssc"] = {
            "registry_data_types_seen": seen,
            "discovered_with_attrs": sorted(found),
            "unavailable_requested": sorted({u for seg in probe["segments"] for u in seg["unavailable"]}),
            "orientation_candidates": candidates,
            "orientation_candidate_attrs": {c: found[c] for c in candidates if c in found},
            "enabling_lines": probe["enabling_lines"],
            "readonly_ok": probe["enabling_lines"] == 0,
            "note": ("候选空 ⇔ 本次 SUID 查询未见 orientation 类 data_type；"
                     "不证明固件/硬件缺失（命名可能不同、可能由 Android HAL/上层合成）"),
        }
    return verdict


def cmd_android(args):
    print(json.dumps(parse_android(Path(args.file).read_text(errors="replace")),
                     ensure_ascii=False, indent=2))


def cmd_probe(args):
    print(json.dumps(parse_probe(Path(args.file).read_text(errors="replace")),
                     ensure_ascii=False, indent=2))


def cmd_report(args):
    android = parse_android(Path(args.android).read_text(errors="replace")) if args.android else None
    probe = parse_probe(Path(args.probe).read_text(errors="replace")) if args.probe else None
    out = {"verdict": summarize(android, probe)}
    if args.full:
        out["android"] = android
        out["probe"] = probe
    print(json.dumps(out, ensure_ascii=False, indent=2))


FIX_ANDROID = """\
0x0000000b) icm4x6xa Accelerometer Non-wakeup | TDK-Invensense  | ver: 514 | type: android.sensor.accelerometer(1) | perm: n/a | flags: 0x00000980
\tcontinuous | minRate=1.00Hz | maxRate=400.00Hz | FIFO (max,reserved) = (10000, 3000) events | non-wakeUp | 
0x00000110) Device Orientation  Wakeup | QTI             | ver: 1 | type: android.sensor.device_orientation(27) | perm: n/a | flags: 0x00000003
\ton-change | maxDelay=0us | minDelay=0us | FIFO (max,reserved) = (10000, 0) events | wakeUp | 
Recent Sensor events:
Device Orientation  Wakeup: last 10 events
\t 1 (ts=36.397979945, wall=14:07:39.129) 1.00, 
\t 2 (ts=95.997980390, wall=14:08:38.780) 2.00, 
"""
FIX_PROBE_POS = """\
=== probe [accel-positive] data_type='accel' timeout=15s ===
Discovered 'accel' sensor (7037810611998542250 6360260105974108950)
ATTRPROBE id=0 n=1 s:icm4x6xa
ATTRPROBE id=1 n=1 s:TDK-Invensense
ATTRPROBE id=2 n=1 s:accel
ATTRPROBE id=3 n=1 b:1
ATTRPROBE id=6 n=5 f:25 f:50 f:100 f:200 f:400
ATTRPROBE id=16 n=1 i:0
PROBE data_type=accel result=found name=icm4x6xa vendor=TDK-Invensense stream-type=continuous sample-rate=25 available=yes
PROBE_RC[accel-positive]=0
=== probe [wildcard-all] data_type='' timeout=12s ===
SUIDRESP data_type=accel n_uid=1 uids=0000000000000001:0000000000000002
SUIDRESP data_type=device_orientation n_uid=1 uids=0000000000000003:0000000000000004
=== probe [cand-device_orientation] data_type='device_orientation' timeout=15s ===
Discovered 'device_orientation' sensor (3 4)
ATTRPROBE id=0 n=1 s:qti_dev_orient
ATTRPROBE id=2 n=1 s:device_orientation
ATTRPROBE id=4 n=1 i:514
ATTRPROBE id=6 n=2 f:5 f:25
ATTRPROBE id=16 n=1 i:1
PROBE_RC[cand-device_orientation]=0
"""
FIX_PROBE_NEG = """\
=== probe [accel-positive] data_type='accel' timeout=15s ===
SUIDRESP data_type=accel n_uid=1 uids=0000000000000001:0000000000000002
Discovered 'accel' sensor (1 2)
ATTRPROBE id=0 n=1 s:icm4x6xa
ATTRPROBE id=16 n=1 i:0
ATTRPROBE id=6 n=2 f:25 f:400
PROBE_RC[accel-positive]=0
=== probe [wildcard-all] data_type='' timeout=12s ===
SUIDRESP data_type=accel n_uid=1 uids=0000000000000001:0000000000000002
SUIDRESP data_type=gyro n_uid=1 uids=0000000000000005:0000000000000006
=== probe [negative-nonexistent] data_type='no_such_data_type_zz' timeout=15s ===
No 'no_such_data_type_zz' sensor available
PROBE_RC[negative-nonexistent]=2
=== probe [cand-device_orientation] data_type='device_orientation' timeout=15s ===
No 'device_orientation' sensor available
PROBE_RC[cand-device_orientation]=2
"""


def selftest():
    checks = []
    a = parse_android(FIX_ANDROID)
    do = [s for s in a["sensors"] if s["type_id"] == 27]
    acc = [s for s in a["sensors"] if s["type_id"] == 1]
    assert len(do) == 1 and do[0]["mode"] == "on-change"
    assert len(acc) == 1 and acc[0]["mode"] == "continuous"
    assert acc[0]["max_rate_hz"] == 400.0
    assert a["events"]["Device Orientation Wakeup"]["observed"] == 2
    assert a["events"]["Device Orientation Wakeup"]["samples"][1]["values"] == [2.0]
    checks.append("positive: android fixture accel+device_orientation/on-change+events")

    p = parse_probe(FIX_PROBE_POS)
    v = summarize(a, p)["ssc"]
    assert v["enabling_lines"] == 0 and v["readonly_ok"]
    assert "device_orientation" in v["registry_data_types_seen"]
    assert "device_orientation" in v["orientation_candidates"]
    cand = v["orientation_candidate_attrs"]["device_orientation"]
    assert cand["stream_type"] == 1 and cand["stream_type_name"] == "on-change"
    assert cand["sample_rates_hz"] == [5.0, 25.0]
    assert cand["version"] == 514
    checks.append("positive: probe fixture SUIDRESP wildcard + attrs (on-change=1) detected")

    pn = parse_probe(FIX_PROBE_NEG)
    vn = summarize(a, pn)["ssc"]
    assert vn["orientation_candidates"] == []
    assert "device_orientation" in vn["unavailable_requested"]
    assert "不证明固件/硬件缺失" in vn["note"]
    assert "no_such_data_type_zz" in vn["unavailable_requested"]
    checks.append("negative: no orientation data_type -> empty candidates, note keeps non-proof wording")

    pm = parse_probe(FIX_PROBE_NEG + "Enabling sensor accel\n")
    assert pm["enabling_lines"] == 1 and summarize(a, pm)["ssc"]["readonly_ok"] is False
    checks.append("negative: 'Enabling sensor' line flips readonly_ok to False")

    # malformed / truncated input must not crash
    junk = parse_android("this is not a sensorservice dump\n\tbroken line\n")
    assert junk["sensors"] == []
    jp = parse_probe("ATTRPROBE id=99 n=1 x:?\nSUIDRESP truncated\n=== probe [x] data_type='a' timeout=1s ===\n")
    assert len(jp["segments"]) >= 1
    checks.append("robustness: malformed input tolerated")

    # real pre-unlock backup regression (read-only; original file untouched)
    repo = Path(__file__).resolve().parents[3]
    cands = sorted((repo / "device" / "backup").glob("*/pre-unlock/sensorservice-locked.txt"))
    if cands:
        path = cands[0]
        before = hashlib.sha256(path.read_bytes()).hexdigest()
        real = parse_android(path.read_text(errors="replace"))
        after = hashlib.sha256(path.read_bytes()).hexdigest()
        assert before == after, "backup file modified!"
        rdo = [s for s in real["sensors"] if s["type_id"] == 27]
        racc = [s for s in real["sensors"] if s["type_id"] == 1 and s["handle"] == "0x0000000b"]
        assert len(rdo) == 2 and all(s["mode"] == "on-change" for s in rdo)
        assert sorted(s["handle"] for s in rdo) == ["0x0000010f", "0x00000110"]
        assert len(racc) == 1 and racc[0]["mode"] == "continuous"
        assert racc[0]["min_rate_hz"] == 1.0 and racc[0]["max_rate_hz"] == 400.0
        do_ev = {k: v["observed"] for k, v in real["events"].items()
                 if "Device Orientation" in k and v["observed"] > 0}
        assert do_ev.get("Device Orientation Wakeup", 0) == 10, do_ev
        assert real["events"]["Device Orientation Wakeup"]["samples"][0]["values"] == [1.0]
        checks.append(f"real-backup: {path.name} accel 0x0000000b continuous 1-400Hz; "
                      "device_orientation 0x10f/0x110 on-change; 10 events; sha unchanged")
    else:
        checks.append("real-backup: skipped (no backup file present)")
    for c in checks:
        print(f"OK {c}")
    print(f"SELFTEST_PASS={len(checks)}")
    return 0


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    sub = ap.add_subparsers(dest="cmd", required=True)
    pa = sub.add_parser("android")
    pa.add_argument("file")
    pp = sub.add_parser("probe")
    pp.add_argument("file")
    pr = sub.add_parser("report")
    pr.add_argument("--android")
    pr.add_argument("--probe")
    pr.add_argument("--full", action="store_true")
    sub.add_parser("selftest")
    args = ap.parse_args()
    if args.cmd == "android":
        cmd_android(args)
    elif args.cmd == "probe":
        cmd_probe(args)
    elif args.cmd == "report":
        cmd_report(args)
    else:
        return selftest()
    return 0


if __name__ == "__main__":
    sys.exit(main())
