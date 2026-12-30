#!/usr/bin/env python3
"""Self-test for relay-power-20261229 collector and ABBA analyzer.

All fixtures are synthetic; no device, service or network access.  Run:
  python3 sensors-userspace/scripts/relay-power-20261229/selftest.py \
      --emit-fixtures /tmp/relay-power-fixtures
"""
import argparse
import copy
import hashlib
import json
import os
import shutil
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
COLLECTOR = os.path.join(HERE, "collect-readonly.py")
ANALYZER = os.path.join(HERE, "analyze-abba.py")


def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8") as fh:
        fh.write(text)


def stat_line(pid, comm, ppid, utime, stime):
    rest = ["S", str(ppid)] + ["0"] * 9 + [str(utime), str(stime)] + ["0"] * 10
    return "%d (%s) %s\n" % (pid, comm, " ".join(rest))


def build_fixture_root(root):
    write(root + "/proc/sys/kernel/random/boot_id", "fixture-boot-id-0001\n")
    write(root + "/proc/uptime", "12345.67 456.78\n")
    write(root + "/proc/net/udp",
          "  sl  local_address rem_address   st tx_queue rx_queue tr tm->when retrnsmt   uid  timeout inode ref pointer drops\n"
          "   0: 00000000:CB2C 00000000:0000 07 00000000:00000000 00:00000000 00000000  1000        0 999 2 0000000000000000 0\n")
    write(root + "/proc/net/snmp",
          "Udp: InDatagrams NoPorts InErrors OutDatagrams RcvbufErrors SndbufErrors InCsumErrors IgnoredMulti MemErrors\n"
          "Udp: 100 2 0 200 0 0 0 0 0\n")

    def proc(pid, comm, ppid, cmdline, utime, stime, vol, links=None):
        base = "%s/proc/%d" % (root, pid)
        write(base + "/comm", comm + "\n")
        write(base + "/cmdline", "\0".join(cmdline) + "\0")
        write(base + "/stat", stat_line(pid, comm, ppid, utime, stime))
        write(base + "/status", "Name:\t%s\nvoluntary_ctxt_switches:\t%d\n" % (comm, vol))
        for fd, target in (links or {}).items():
            fd_dir = base + "/fd"
            os.makedirs(fd_dir, exist_ok=True)
            os.symlink(target, os.path.join(fd_dir, str(fd)))

    proc(500, "waydroid-sensord", 1, ["waydroid-sensord"], 10, 5, 7, links={7: "socket:[999]"})
    proc(1050, "python3", 1, ["/usr/bin/python3", "/usr/local/bin/ssc-udp-relay.py"], 100, 50, 42)
    sensors = ["accelerometer", "gyroscope", "magnetometer", "light", "proximity"]
    for idx, sensor in enumerate(sensors):
        pid = 2001 + idx
        proc(pid, "ssccli", 1050,
             ["ssccli", "--sensor", sensor, "--timeout", "3600"], 200 + idx, 10, 300)
    proc(600, "iio-sensor-proxy", 1, ["/usr/libexec/iio-sensor-proxy"], 20, 10, 9)

    write(root + "/sys/class/drm/card0/card0-DSI-1/dpms", "Off\n")
    write(root + "/sys/class/backlight/backlight/bl_power", "4\n")
    write(root + "/sys/class/graphics/fb0/blank", "4\n")
    bat = root + "/sys/class/power_supply/qcom-battmgr-bat"
    write(bat + "/type", "Battery\n")
    write(bat + "/status", "Discharging\n")
    write(bat + "/current_now", "-150000\n")
    write(bat + "/voltage_now", "4000000\n")
    write(bat + "/capacity", "55\n")
    write(bat + "/charge_counter", "1000000\n")
    usb = root + "/sys/class/power_supply/qcom-battmgr-usb"
    write(usb + "/type", "USB\n")
    write(usb + "/status", "Not charging\n")
    write(usb + "/online", "0\n")
    write(usb + "/input_current_limit", "0\n")
    write(usb + "/current_max", "0\n")
    write(root + "/sys/class/thermal/thermal_zone0/type", "cpu-0\n")
    write(root + "/sys/class/thermal/thermal_zone0/temp", "42000\n")
    write(root + "/sys/class/thermal/thermal_zone11/type", "skin\n")
    write(root + "/sys/class/thermal/thermal_zone11/temp", "35000\n")
    write(root + "/sys/power/wakeup_count", "77\n")
    write(root + "/sys/kernel/debug/wakeup_sources",
          "name active_count event_count wakeup_count expire_count active_since total_time max_time last_change prevent_suspend_time\n"
          "qcom-smp2p 1 10 3 0 0 0 0 0 0\n"
          "idle-zero 0 0 0 0 0 0 0 0 0\n")


def tree_hashes(root, skip=()):
    out = {}
    for base, dirs, files in os.walk(root):
        dirs[:] = sorted(d for d in dirs if os.path.join(base, d) not in skip)
        for name in sorted(files):
            path = os.path.join(base, name)
            if os.path.islink(path):
                out[path] = "link:" + os.readlink(path)
            else:
                with open(path, "rb") as fh:
                    out[path] = hashlib.sha256(fh.read()).hexdigest()
    return out


def run(cmd, **kwargs):
    return subprocess.run(cmd, capture_output=True, text=True, **kwargs)


def check(name, cond, detail=""):
    if cond:
        print("PASS %s%s" % (name, (" - " + detail) if detail else ""))
        return True
    print("FAIL %s%s" % (name, (" - " + detail) if detail else ""))
    return False


# --------------------------------------------------------------------------
# synthetic ABBA sessions for analyzer
# --------------------------------------------------------------------------
def make_block(arm, start_ts, charge_start, charge_current_uA, sample_current_uA,
               block="", duration=3600.0, n=10, udp_rate=40.0, temps=None, relay=True,
               ssccli_n=5, iio=True, sensord=True, consumer=True,
               charge_counter=True, ssccli_active=True):
    ticks = []
    step = duration / (n - 1)
    charge_delta_total = charge_current_uA * duration / 3600.0
    for i in range(n):
        ts = start_ts + i * step
        charge = charge_start + charge_delta_total * i / (n - 1)
        sensor_clients = []
        if sensord:
            sensor_clients.append({"pid": 500, "ppid": 1, "comm": "waydroid-sensord",
                                   "utime": 10 + i, "stime": 5, "vol_ctx": 7 + i,
                                   "watch": "waydroid-sensord", "cmdline": "waydroid-sensord"})
        if iio:
            sensor_clients.append({"pid": 600, "ppid": 1, "comm": "iio-sensor-proxy",
                                   "utime": 20 + i, "stime": 10, "vol_ctx": 9 + i,
                                   "watch": "iio-sensor-proxy", "cmdline": "/usr/libexec/iio-sensor-proxy"})
        relay_list = []
        if relay:
            relay_list.append({"pid": 1050, "ppid": 1, "comm": "python3",
                               "utime": 100 + i * 10, "stime": 50 + i * 2,
                               "vol_ctx": 30 + i * 5, "cmdline": "/usr/bin/python3 /usr/local/bin/ssc-udp-relay.py"})
        ssccli_list = []
        if relay and ssccli_n:
            for idx in range(ssccli_n):
                if ssccli_active:
                    utime = 1000 + idx + i * 30
                    stime = 500 + i * 5
                    vol = 100 + i * 200
                else:
                    utime = 1000 + idx
                    stime = 500
                    vol = 100
                ssccli_list.append({
                    "pid": 2001 + idx, "ppid": 1050, "comm": "ssccli",
                    "utime": utime, "stime": stime, "vol_ctx": vol,
                    "sensor": ["accelerometer", "gyroscope", "magnetometer", "light", "proximity"][idx % 5],
                    "timeout": 3600,
                })
        battery = {
            "type": "Battery", "status": "Discharging",
            "current_now": sample_current_uA, "voltage_now": 4000000,
            "capacity": 55,
            "charge_counter": charge if charge_counter else None,
        }
        tick = {
            "type": "tick", "arm": arm, "block": block, "tick": i, "ts": ts,
            "uptime": ts - start_ts + 1000.0, "boot_id": "fixture-boot-id-0001",
            "screen": {"dpms": "Off", "bl_power": "4", "fb_blank": "4"},
            "power_supply": {
                "qcom-battmgr-bat": battery,
                "qcom-battmgr-usb": {"type": "USB", "status": "Not charging", "online": 0,
                                     "current_now": 0, "voltage_now": 5000000,
                                     "capacity": None, "charge_counter": None,
                                     "input_current_limit": 0, "current_max": 0},
            },
            "thermal": dict(temps or {"thermal_zone0/cpu-0": 42000, "thermal_zone11/skin": 35000}),
            "procs": {
                "relay": relay_list, "ssccli": ssccli_list,
                "sensor_clients": sensor_clients,
                "counts": {},
            },
            "udp_52012": {
                "listen_inodes": ["999"] if consumer else [],
                "bound_pids": [{"pid": 500, "comm": "waydroid-sensord"}] if consumer else [],
            },
            "udp_counters": {
                "InDatagrams": 100000 + int(ts * udp_rate * (0.8 if consumer else 0.0)),
                "OutDatagrams": 200000 + int(ts * udp_rate),
                "NoPorts": 0,
            },
            "wakeup_count": 1000 + int((ts - start_ts) * 0.1) if arm == "A" else 1000 + int((ts - start_ts) * 0.02),
            "wakeup_sources": [{"name": "qcom-smp2p", "active_count": 1, "event_count": 10,
                                "wakeup_count": 3 + (i + 1 if arm == "A" else 0) * 10,
                                "expire_count": 0}] if i == 0 else None,
            "errors": [],
        }
        ticks.append(tick)
    # wakeup_sources must be present on first and last tick for deltas
    ticks[-1]["wakeup_sources"] = [{"name": "qcom-smp2p", "active_count": 1, "event_count": 40,
                                    "wakeup_count": 3 + (n if arm == "A" else 0) * 10,
                                    "expire_count": 0}]
    return ticks


def good_arm_blocks():
    specs = [
        ("A", "A1", 0.0, 1000000.0, -170.0, -170.0),
        ("B", "B1", 3601.0, 1000000.0, -150.0, -150.0),
        ("B", "B2", 7202.0, 1000000.0, -150.0, -150.0),
        ("A", "A2", 10803.0, 1000000.0, -160.0, -160.0),
    ]
    blocks = []
    for arm, block, ts0, ch0, ccur, scur in specs:
        blocks.append((arm, make_block(arm, ts0, ch0, ccur, scur, block=block,
                                       relay=(arm == "A"), ssccli_n=5 if arm == "A" else 0,
                                       udp_rate=40.0 if arm == "A" else 4.0)))
    return blocks


def write_session(path, blocks, label):
    meta = {
        "type": "meta",
        "tool": "relay-power-20261229/collect-readonly.py",
        "mode": "read-only",
        "root": "fixture",
        "arm_label": "",
        "label": label,
        "interval_s": 400.0,
        "duration_s": 3600.0,
        "clk_tck": 100,
        "service_state_changed": False,
    }
    with open(path, "w", encoding="utf-8") as fh:
        fh.write(json.dumps(meta, sort_keys=True) + "\n")
        for _, ticks in blocks:
            for tick in ticks:
                fh.write(json.dumps(tick, sort_keys=True) + "\n")
        fh.write(json.dumps({"type": "end", "ticks": sum(len(t) for _, t in blocks),
                             "arm_label": "", "service_state_changed": False}, sort_keys=True) + "\n")


def analyze_file(path, tmpdir, extra=None):
    out = os.path.join(tmpdir, "report-%s.json" % os.path.basename(path))
    cmd = [sys.executable, ANALYZER, path, "--out", out, "--max-gap-s", "500"] + (extra or [])
    proc = run(cmd)
    report = None
    if os.path.exists(out):
        with open(out, "r", encoding="utf-8") as fh:
            report = json.load(fh)
    return proc, report


def failure_codes(report):
    return [f["code"] for f in (report or {}).get("failures", [])]


def mutate_blocks(blocks, fn):
    blocks = copy.deepcopy(blocks)
    fn(blocks)
    return blocks


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--emit-fixtures", default="", help="write good fixture + reports here")
    args = ap.parse_args()
    if args.emit_fixtures:
        os.makedirs(args.emit_fixtures, exist_ok=True)
    tmpdir = tempfile.mkdtemp(prefix="relay-power-selftest-")
    failures = 0

    # ---- 1. collector on a fixture root ----------------------------------
    root = os.path.join(tmpdir, "root")
    build_fixture_root(root)
    before = tree_hashes(root)
    snap = os.path.join(tmpdir, "fixture-snapshot.jsonl")
    proc = run([sys.executable, COLLECTOR, "--root", root, "--out", snap,
                "--arm", "A", "--label", "fixture", "--duration", "0"])
    after = tree_hashes(root)
    failures += not check("collector.rc", proc.returncode == 0 and proc.stderr == "",
                         "rc=%d stderr=%r" % (proc.returncode, proc.stderr[:200]))
    failures += not check("collector.readonly_root_unchanged", before == after,
                         "%d files hashed" % len(before))
    records = []
    if os.path.exists(snap):
        with open(snap, "r", encoding="utf-8") as fh:
            records = [json.loads(line) for line in fh if line.strip()]
    kinds = [r.get("type") for r in records]
    failures += not check("collector.records", kinds == ["meta", "tick", "end"], "kinds=%r" % kinds)
    if len(records) == 3:
        meta, tick, end = records
        failures += not check("collector.meta", meta.get("mode") == "read-only"
                              and meta.get("service_state_changed") is False
                              and meta.get("arm_label") == "A")
        failures += not check("collector.screen", tick["screen"]["dpms"] == "Off"
                              and tick["screen"]["bl_power"] == "4"
                              and tick["screen"]["fb_blank"] == "4")
        bat = tick["power_supply"].get("qcom-battmgr-bat", {})
        usb = tick["power_supply"].get("qcom-battmgr-usb", {})
        failures += not check("collector.power_supply",
                              bat.get("current_now") == -150000
                              and bat.get("voltage_now") == 4000000
                              and bat.get("charge_counter") == 1000000
                              and bat.get("status") == "Discharging"
                              and usb.get("online") == 0)
        procs = tick["procs"]
        sensors = sorted(e.get("sensor") for e in procs.get("ssccli", []))
        failures += not check("collector.procs",
                              len(procs.get("relay", [])) == 1
                              and len(procs.get("ssccli", [])) == 5
                              and sensors == sorted(["accelerometer", "gyroscope", "magnetometer", "light", "proximity"])
                              and procs["counts"].get("waydroid-sensord") == 1
                              and procs["counts"].get("iio-sensor-proxy") == 1,
                              "relay=%d ssccli=%d counts=%r" % (
                                  len(procs.get("relay", [])), len(procs.get("ssccli", [])), procs.get("counts")))
        failures += not check("collector.udp",
                              tick["udp_52012"]["bound_pids"] == [{"pid": 500, "comm": "waydroid-sensord"}]
                              and tick["udp_counters"]["OutDatagrams"] == 200
                              and tick["udp_counters"]["InDatagrams"] == 100)
        failures += not check("collector.thermal_wakeup",
                              tick["thermal"].get("thermal_zone0/cpu-0") == 42000
                              and tick["thermal"].get("thermal_zone11/skin") == 35000
                              and tick["wakeup_count"] == 77
                              and tick["wakeup_sources"] == [{"name": "qcom-smp2p", "active_count": 1,
                                                              "event_count": 10, "wakeup_count": 3,
                                                              "expire_count": 0}],
                              "thermal=%r wakeup_sources=%r" % (tick["thermal"], tick["wakeup_sources"]))
        failures += not check("collector.no_errors", tick["errors"] == [], "errors=%r" % tick["errors"])
        failures += not check("collector.end", end.get("ticks") == 1)

    # ---- 2. analyzer: good ABBA ------------------------------------------
    good_blocks = good_arm_blocks()
    good_path = os.path.join(tmpdir, "good.jsonl")
    write_session(good_path, good_blocks, "good-abba-fixture")
    proc, report = analyze_file(good_path, tmpdir)
    failures += not check("analyze.good.rc", proc.returncode == 0, "rc=%d stderr=%r stdout=%r" % (
        proc.returncode, proc.stderr[:200], (proc.stdout or "")[:200]))
    failures += not check("analyze.good.verdict", report and report["verdict"] == "valid",
                          "failures=%r" % failure_codes(report))
    if report:
        q = report["quadruples"][0] if report["quadruples"] else None
        ch = q["contrasts"]["charge_derived_current_uA"] if q else None
        pw = q["contrasts"]["charge_derived_power_uW"] if q else None
        failures += not check("analyze.good.charge_contrast",
                              ch and abs(ch["contrast_a_minus_b"] - (-15.0)) < 1e-6
                              and ch["drift_indicator"] is not None
                              and abs(ch["drift_indicator"] - 10.0) < 1e-6
                              and ch["pairwise_sign_consistent"] is True,
                              "charge=%r" % (ch,))
        failures += not check("analyze.good.power_contrast",
                              pw and abs(pw["contrast_a_minus_b"] - (-60.0)) < 1e-6,
                              "power=%r" % (pw,))
        blocks = report["blocks"]
        a_blocks = [b for b in blocks if b["arm"] == "A"]
        b_blocks = [b for b in blocks if b["arm"] == "B"]
        failures += not check("analyze.good.block_metrics",
                              all(abs(b["metrics"]["charge_derived_current_uA"] + 165.0) < 1e-6 or
                                  abs(b["metrics"]["charge_derived_current_uA"] + 170.0) < 1e-6 or
                                  abs(b["metrics"]["charge_derived_current_uA"] + 160.0) < 1e-6
                                  for b in a_blocks)
                              and all(abs(b["metrics"]["charge_derived_current_uA"] + 150.0) < 1e-6 for b in b_blocks)
                              and abs(a_blocks[0]["metrics"]["ssccli_cpu_ms_per_s"] - 4.375) < 1e-6
                              and abs(a_blocks[0]["metrics"]["ssccli_ctx_per_s"] - 2.5) < 1e-6
                              and a_blocks[0]["consumers"] == ["waydroid-sensord"]
                              and b_blocks[0]["metrics"]["ssccli_cpu_ms_per_s"] is None,
                              "A cpu=%r ctx=%r consumers=%r" % (
                                  a_blocks[0]["metrics"]["ssccli_cpu_ms_per_s"],
                                  a_blocks[0]["metrics"]["ssccli_ctx_per_s"],
                                  a_blocks[0]["consumers"]))
        failures += not check("analyze.good.no_claim", report.get("saving_claim_allowed") is False
                              and report.get("service_state_changed_by_tools") is False)
        if args.emit_fixtures:
            shutil.copyfile(good_path, os.path.join(args.emit_fixtures, "fixture-abba-good.jsonl"))
            with open(os.path.join(args.emit_fixtures, "fixture-abba-good-report.json"), "w", encoding="utf-8") as fh:
                json.dump(report, fh, indent=2, sort_keys=True)
                fh.write("\n")
        with open(os.path.join(tmpdir, "good-summary.txt"), "w", encoding="utf-8") as fh:
            fh.write(proc.stdout)

    # ---- 3. negative fixtures --------------------------------------------
    cases = []

    def case_missing(blocks):
        for _, ticks in blocks:
            if _ == "B":
                for t in ticks[2:8]:
                    t["power_supply"]["qcom-battmgr-bat"]["current_now"] = None
                break
    cases.append(("missing_current", case_missing, "current_missing_high", []))

    def case_charge_missing(blocks):
        for _, ticks in blocks:
            if _ == "B":
                for t in ticks:
                    t["power_supply"]["qcom-battmgr-bat"]["charge_counter"] = None
                break
    cases.append(("missing_charge", case_charge_missing, "charge_counter_missing", []))

    def case_screen(blocks):
        blocks[1][1][3]["screen"]["dpms"] = "On"
    cases.append(("screen_on", case_screen, "screen_state", []))

    def case_charging(blocks):
        blocks[1][1][0]["power_supply"]["qcom-battmgr-usb"]["online"] = 1
        blocks[1][1][0]["power_supply"]["qcom-battmgr-bat"]["status"] = "Charging"
    cases.append(("charging_change", case_charging, "charging_state_changed",
                  ["charging_detected"]))

    def case_other_client(blocks):
        for e in blocks[2][1][4]["procs"]["sensor_clients"]:
            if e.get("watch") == "iio-sensor-proxy":
                e["watch"] = "unrelated"
    cases.append(("other_client", case_other_client, "other_client_changed", []))

    def case_thermal(blocks):
        for arm, ticks in blocks:
            if arm == "B":
                for t in ticks:
                    t["thermal"]["thermal_zone0/cpu-0"] = 50000
    cases.append(("thermal", case_thermal, "thermal_delta", []))

    def case_arm_proc(blocks):
        blocks[1][1][2]["procs"]["ssccli"].append({
            "pid": 9999, "ppid": 1050, "comm": "ssccli", "utime": 1, "stime": 1,
            "vol_ctx": 1, "sensor": "light", "timeout": 3600})
    cases.append(("arm_process", case_arm_proc, "arm_process_mismatch", ["ssccli_pid_churn"]))

    def case_sequence(blocks):
        blocks[1], blocks[3] = blocks[3], blocks[1]
    cases.append(("sequence", case_sequence, "sequence", []))

    def case_sampling(blocks):
        for arm, ticks in blocks:
            if arm == "A":
                for t in ticks:
                    for e in t["procs"]["ssccli"]:
                        e["utime"] = 1000
                        e["stime"] = 500
                        e["vol_ctx"] = 100
                    t["udp_counters"]["OutDatagrams"] = 200000
                    t["udp_counters"]["InDatagrams"] = 100000
    cases.append(("sampling_invalid", case_sampling, "sampling_invalid", []))

    def case_consumer(blocks):
        blocks[2][1][5]["udp_52012"]["bound_pids"] = []
    cases.append(("consumer_changed", case_consumer, "consumer_changed", []))

    for name, fn, expected_code, also in cases:
        blocks = mutate_blocks(good_blocks, fn)
        path = os.path.join(tmpdir, name + ".jsonl")
        write_session(path, blocks, name)
        proc, report = analyze_file(path, tmpdir)
        codes = failure_codes(report)
        ok = proc.returncode == 2 and report and report["verdict"] == "invalid" \
            and expected_code in codes and all(c in codes for c in also)
        failures += not check("analyze.neg.%s" % name, ok,
                              "rc=%d codes=%r" % (proc.returncode, codes))
        if args.emit_fixtures and name in ("screen_on", "charging_change", "missing_current"):
            shutil.copyfile(path, os.path.join(args.emit_fixtures, "fixture-neg-%s.jsonl" % name))

    # invalid input handling
    bad = os.path.join(tmpdir, "bad.jsonl")
    write(bad, "{not json}\n")
    proc = run([sys.executable, ANALYZER, bad])
    failures += not check("analyze.bad_input", proc.returncode == 3, "rc=%d" % proc.returncode)

    if args.emit_fixtures and os.path.exists(snap):
        shutil.copyfile(snap, os.path.join(args.emit_fixtures, "fixture-collector-snapshot.jsonl"))

    shutil.rmtree(tmpdir, ignore_errors=True)
    print("SUMMARY: %d failure(s)" % failures)
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
