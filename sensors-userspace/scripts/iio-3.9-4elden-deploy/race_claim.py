#!/usr/bin/env python3
"""race_claim.py — Claim() fired while iio-sensor-proxy is (re)starting.

Runs ON the device. The companion shell wrapper restarts iio-sensor-proxy ~0.2 s
after this client starts, so attempts land in the proxy startup window:
  * before the bus name appears -> ServiceUnknown / NameHasNoOwner (retry every 20 ms)
  * after bus name, before find_sensors() finished -> #437 window (3.9-1:
    silent success + never-start sensor; 3.9-4elden: deferred until discovery)
  * after discovery -> normal claim path
Once a Claim reply arrives, prints the sensor property (to see whether polling
really started), waits, then Release()s. Bounded: gives up at `deadline_s`.

usage: race_claim.py [Sensor] [deadline_s]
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


def iio_pid():
    import os

    for entry in os.listdir("/proc"):
        if not entry.isdigit():
            continue
        try:
            with open(f"/proc/{entry}/comm") as f:
                if f.read().strip() == "iio-sensor-prox":
                    return int(entry)
        except OSError:
            pass
    return None


def get_prop(conn, prop, timeout_ms=3000):
    try:
        res = conn.call_sync(BUS, PATH, PROPS_IFACE, "Get",
                             GLib.Variant("(ss)", (IFACE, prop)),
                             GLib.VariantType.new("(v)"),
                             Gio.DBusCallFlags.NONE, timeout_ms, None)
        return res.unpack()[0]
    except GLib.Error as e:
        return f"ERR {e.domain} {e.code}: {e.message}"


def retryable(err):
    """True for errors that just mean the proxy is not (yet) on the bus."""
    if err.matches(Gio.DBusError, Gio.DBusError.SERVICE_UNKNOWN):
        return True
    if err.matches(Gio.DBusError, Gio.DBusError.NAME_HAS_NO_OWNER):
        return True
    msg = err.message.lower()
    return ("name" in msg and ("no owner" in msg or "not" in msg or "未" in msg)
            or "service" in msg)


def main():
    sensor = sys.argv[1] if len(sys.argv) > 1 else "Accelerometer"
    deadline_s = float(sys.argv[2]) if len(sys.argv) > 2 else 15.0
    if sensor not in PROP_FOR:
        print(f"refusing sensor {sensor}: allowed {sorted(PROP_FOR)}")
        print("RESULT=FAIL")
        return 2
    prop = PROP_FOR[sensor]
    conn = Gio.bus_get_sync(Gio.BusType.SYSTEM, None)
    print(f"[race] sensor={sensor} deadline_s={deadline_s} "
          f"iio_pid_at_start={iio_pid()} prop_at_start={get_prop(conn, prop)}")
    t0 = time.monotonic()
    attempts = 0
    claimed = False
    while time.monotonic() - t0 < deadline_s:
        attempts += 1
        ts = time.monotonic() - t0
        try:
            conn.call_sync(BUS, PATH, IFACE, f"Claim{sensor}", None, None,
                           Gio.DBusCallFlags.NONE, 6000, None)
            ms = (time.monotonic() - t0) * 1000.0
            print(f"[attempt {attempts} t={ts:.2f}s] Claim{sensor} reply OK at +{ms:.1f}ms")
            claimed = True
            break
        except GLib.Error as e:
            ms = (time.monotonic() - t0) * 1000.0
            state = "retry" if retryable(e) else "fatal"
            print(f"[attempt {attempts} t={ts:.2f}s] Claim{sensor} {state} "
                  f"at +{ms:.1f}ms err={e.domain} {e.code}: {e.message}")
            if state == "fatal":
                break
            time.sleep(0.02)
    if not claimed:
        print("[race] never got a Claim reply")
        print("RESULT=FAIL")
        return 3

    val = get_prop(conn, prop)
    print(f"[post-claim] {prop}={val} iio_pid={iio_pid()}")
    time.sleep(1.0)
    val2 = get_prop(conn, prop)
    print(f"[post-claim+1s] {prop}={val2} iio_pid={iio_pid()}")
    try:
        conn.call_sync(BUS, PATH, IFACE, f"Release{sensor}", None, None,
                       Gio.DBusCallFlags.NONE, 5000, None)
        print(f"[release] Release{sensor} OK")
    except GLib.Error as e:
        print(f"[release] Release{sensor} FAIL {e.domain} {e.code}: {e.message}")
        print("RESULT=FAIL")
        return 4
    print(f"[done] iio_pid={iio_pid()}")
    print("RESULT=PASS")
    return 0


if __name__ == "__main__":
    sys.exit(main())
