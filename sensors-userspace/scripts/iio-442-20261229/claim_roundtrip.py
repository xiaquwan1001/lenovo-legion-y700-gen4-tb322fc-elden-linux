#!/usr/bin/env python3
"""claim_roundtrip.py — bounded Claim/Release round-trips against iio-sensor-proxy.

Runs ON the device (elden, python3 + python3-gi). One persistent GDBus connection
per sensor, sequential rounds: Claim -> (reply) -> read property -> sleep ->
Release -> (reply) -> sleep. Each D-Bus call uses an explicit timeout far below
GLib's 25 s default, so the caller aborts at `timeout_ms` instead of hanging for
25 s. Any timeout/error aborts the remaining rounds immediately (rc=3).

usage: claim_roundtrip.py <rounds_per_sensor> <timeout_ms> [Sensor ...]
       Sensors default: Accelerometer Light (do NOT add Proximity: on this
       device SSC proximity enable never replies, libssc 0.4.4 spins at 100%).

Output is TSV-ish one line per event; last line is RESULT=PASS|FAIL.
"""
import sys
import time

import gi

gi.require_version("Gio", "2.0")
from gi.repository import Gio, GLib

BUS = "net.hadess.SensorProxy"
PATH = "/net/hadess/SensorProxy"
IFACE = "net.hadess.SensorProxy"
PROPS_IFACE = "org.freedesktop.DBus.Properties"
PROP_FOR = {"Accelerometer": "AccelerometerOrientation", "Light": "LightLevel"}
ALLOWED = set(PROP_FOR)


def iio_pid():
    for name in ("iio-sensor-prox",):
        for entry in listdir_proc():
            try:
                with open(f"/proc/{entry}/comm") as f:
                    if f.read().strip() == name:
                        return int(entry)
            except OSError:
                pass
    return None


def listdir_proc():
    import os

    return [p for p in os.listdir("/proc") if p.isdigit()]


def cpu_ticks(pid):
    """utime+stime from /proc/<pid>/stat (fields 14+15), None if gone."""
    try:
        with open(f"/proc/{pid}/stat") as f:
            data = f.read()
    except OSError:
        return None
    rest = data.rsplit(")", 1)[1].split()
    return int(rest[11]) + int(rest[12])


def get_prop(conn, prop, timeout_ms):
    t0 = time.monotonic()
    try:
        res = conn.call_sync(
            BUS, PATH, PROPS_IFACE, "Get",
            GLib.Variant("(ss)", (IFACE, prop)),
            GLib.VariantType.new("(v)"), Gio.DBusCallFlags.NONE,
            timeout_ms, None)
        val = res.unpack()[0]
        return f"{val!r}", (time.monotonic() - t0) * 1000.0, None
    except GLib.Error as e:
        return None, (time.monotonic() - t0) * 1000.0, e


def call(conn, method, timeout_ms):
    t0 = time.monotonic()
    try:
        conn.call_sync(BUS, PATH, IFACE, method, None, None,
                       Gio.DBusCallFlags.NONE, timeout_ms, None)
        return True, (time.monotonic() - t0) * 1000.0, ""
    except GLib.Error as e:
        return False, (time.monotonic() - t0) * 1000.0, f"{e.domain} {e.code}: {e.message}"


def main():
    rounds = int(sys.argv[1]) if len(sys.argv) > 1 else 4
    timeout_ms = int(sys.argv[2]) if len(sys.argv) > 2 else 5000
    sensors = sys.argv[3:] or ["Accelerometer", "Light"]
    bad = [s for s in sensors if s not in ALLOWED]
    if bad:
        print(f"refusing sensors {bad}: allowed {sorted(ALLOWED)}")
        print("RESULT=FAIL")
        return 2

    conn = Gio.bus_get_sync(Gio.BusType.SYSTEM, None)
    pid0 = iio_pid()
    print(f"[state] iio_pid={pid0} sensors={','.join(sensors)} "
          f"rounds_per_sensor={rounds} timeout_ms={timeout_ms} "
          f"total_roundtrips={rounds * len(sensors)}")

    failures = 0
    total_roundtrips = 0
    max_ms = 0.0
    ticks0 = cpu_ticks(pid0) if pid0 else None
    for sensor in sensors:
        prop = PROP_FOR[sensor]
        pre_val, _, pre_err = get_prop(conn, prop, timeout_ms)
        print(f"[pre] {sensor} {prop}={pre_val if pre_val is not None else pre_err}")
        for r in range(1, rounds + 1):
            pid_before = iio_pid()
            t_before = cpu_ticks(pid_before) if pid_before else None
            ok, ms, err = call(conn, f"Claim{sensor}", timeout_ms)
            max_ms = max(max_ms, ms)
            total_roundtrips += 1
            if not ok:
                print(f"[round {r}] sensor={sensor} claim=FAIL latency_ms={ms:.1f} err={err!r}")
                failures += 1
                break
            val_after, ms_prop, prop_err = get_prop(conn, prop, timeout_ms)
            print(f"[round {r}] sensor={sensor} claim=ok latency_ms={ms:.1f} "
                  f"{prop}_after_claim={val_after if val_after is not None else prop_err}")
            time.sleep(0.4)
            val_wait, _, _ = get_prop(conn, prop, timeout_ms)
            print(f"[round {r}] sensor={sensor} {prop}_after_wait={val_wait}")
            okr, msr, errr = call(conn, f"Release{sensor}", timeout_ms)
            max_ms = max(max_ms, msr)
            if not okr:
                print(f"[round {r}] sensor={sensor} release=FAIL latency_ms={msr:.1f} err={errr!r}")
                failures += 1
                break
            time.sleep(0.4)
            pid_after = iio_pid()
            t_after = cpu_ticks(pid_after) if pid_after else None
            dt = (t_after - t_before) if (t_before is not None and t_after is not None) else None
            print(f"[round {r}] sensor={sensor} release=ok latency_ms={msr:.1f} "
                  f"cpu_ticks_delta={dt} pid_before={pid_before} pid_after={pid_after}")
            if pid_after is None or pid_after != pid_before:
                print(f"[round {r}] FAIL: iio pid changed or vanished ({pid_before}->{pid_after})")
                failures += 1
                break
        if failures:
            break

    pid1 = iio_pid()
    ticks1 = cpu_ticks(pid1) if pid1 else None
    print(f"[summary] roundtrips={total_roundtrips} failures={failures} "
          f"max_call_ms={max_ms:.1f} iio_pid_start={pid0} iio_pid_end={pid1} "
          f"cpu_ticks_total={(ticks1 - ticks0) if (ticks0 is not None and ticks1 is not None) else None}")
    print("RESULT=" + ("PASS" if failures == 0 and total_roundtrips == rounds * len(sensors) else "FAIL"))
    return 0 if (failures == 0 and total_roundtrips == rounds * len(sensors)) else 3


if __name__ == "__main__":
    sys.exit(main())
