#!/usr/bin/env python3
"""same_tick_test.py — #442 on-device oracle: same-tick Claim+Release on the
real iio-sensor-proxy service (system bus, real SSC accelerometer driver).

Two positive oracles, picked by --expect:
  baseline (3.9-4elden): the 3 pipelined ClaimAccelerometer calls must NOT be
    answered after a 1.5 s observation window; the 3 Release calls succeed; a
    later fresh Claim succeeds and the 3 stale Claims then arrive *late* (ok).
  patched (3.9-5elden): the 3 pipelined Claims must already have been rejected
    within 2 s with org.freedesktop.DBus.Error.Failed + the #442 reason text
    (< 600 ms each), Releases ok, and the fresh Claim succeeds with no stale
    leftovers.

Then a sequential sanity block (2 rounds Claim -> ok -> Release -> ok) runs on
both expectations. All D-Bus calls use an explicit 5000 ms timeout (bounded;
no 25 s default waits). Output is one line per event, last line RESULT=PASS|FAIL.

usage: same_tick_test.py --expect baseline|patched [--pairs N] [--json-out PATH]
"""
import argparse
import json
import os
import sys
import time

import gi

gi.require_version("Gio", "2.0")
from gi.repository import Gio, GLib

NAME = "net.hadess.SensorProxy"
PATH = "/net/hadess/SensorProxy"
FAILED = "org.freedesktop.DBus.Error.Failed"
REASON = "Sensor released while waiting for it to start up"
SENSOR = "Accelerometer"
CALL_TIMEOUT_MS = 5000


def proc_pid():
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


def cpu_ticks(pid):
    try:
        with open(f"/proc/{pid}/stat") as f:
            data = f.read()
    except OSError:
        return None
    rest = data.rsplit(")", 1)[1].split()
    return int(rest[11]) + int(rest[12])


def until(predicate, seconds):
    ctx = GLib.MainContext.default()
    deadline = time.monotonic() + seconds
    while True:
        while ctx.pending():
            ctx.iteration(False)
        if predicate():
            return True
        if time.monotonic() >= deadline:
            return False
        time.sleep(0.001)


class Call:
    def __init__(self, conn, method, timeout_ms=CALL_TIMEOUT_MS, tag=""):
        self.record = {"tag": tag, "method": method, "sender": conn.get_unique_name(),
                       "timeout_ms": timeout_ms}
        self.start = time.monotonic()
        conn.call(NAME, PATH, NAME, method, None, GLib.VariantType.new("()"),
                  Gio.DBusCallFlags.NONE, timeout_ms, None, self.finish)
        self.record["serial"] = conn.get_last_serial()

    def finish(self, conn, result):
        self.record["ms"] = round((time.monotonic() - self.start) * 1000, 2)
        try:
            conn.call_finish(result)
            self.record["result"] = "ok"
        except GLib.Error as exc:
            status = Gio.DBusError.get_remote_error(exc)
            if status is None:
                if exc.matches(Gio.io_error_quark(), Gio.IOErrorEnum.TIMED_OUT):
                    status = "client-timeout"
                elif exc.matches(Gio.io_error_quark(), Gio.IOErrorEnum.CLOSED):
                    status = "client-closed"
                else:
                    status = "unexpected-local-error"
            self.record["result"] = status
            self.record["error"] = exc.message

    def done(self):
        return "result" in self.record

    def ok(self, tag="call"):
        if not until(self.done, 6):
            raise AssertionError(f"{tag}: no reply within 6 s: {self.record}")
        if self.record["result"] != "ok":
            raise AssertionError(f"{tag}: expected ok: {self.record}")
        return self.record

    def rejected(self, tag="claim"):
        if not until(self.done, 2):
            raise AssertionError(f"{tag}: not rejected within 2 s: {self.record}")
        if self.record["result"] != FAILED:
            raise AssertionError(f"{tag}: expected {FAILED}: {self.record}")
        if not self.record.get("error", "").endswith(REASON):
            raise AssertionError(f"{tag}: wrong error text: {self.record}")
        if self.record["ms"] >= 600:
            raise AssertionError(f"{tag}: late rejection: {self.record}")
        return self.record


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--expect", choices=["baseline", "patched"], required=True)
    parser.add_argument("--pairs", type=int, default=3,
                        help="same-tick Claim+Release pairs pipelined (default 3)")
    parser.add_argument("--json-out")
    args = parser.parse_args()
    patched = args.expect == "patched"

    out = {"expect": args.expect, "pairs": args.pairs, "calls": [], "events": []}
    pid0 = proc_pid()
    ticks0 = cpu_ticks(pid0) if pid0 else None
    conn = Gio.bus_get_sync(Gio.BusType.SYSTEM, None)
    calls = []

    def call(method, tag, conn=conn):
        c = Call(conn, method, tag=tag)
        calls.append(c)
        out["calls"].append(c.record)
        return c

    try:
        # --- A: same-tick Nx (Claim + Release pipelined, no main-loop return)
        old = []
        for i in range(args.pairs):
            old.append(call(f"Claim{SENSOR}", f"claim{i + 1}"))
            call(f"Release{SENSOR}", f"release{i + 1}")
        # releases must succeed on both sides
        releases = calls[1::2]
        for c in releases:
            c.ok(c.record["tag"])
            print("RELEASE", c.record["tag"], c.record["result"], c.record["ms"], flush=True)
        if patched:
            for c in old:
                c.rejected(c.record["tag"])
                print("REJECT", c.record["tag"], c.record["ms"], c.record["error"], flush=True)
        else:
            # observation window: baseline must NOT answer the stale claims
            until(lambda: any(c.done() for c in old), 1.5)
            for c in old:
                if c.done():
                    raise AssertionError(f"baseline {c.record['tag']} answered early: {c.record}")
            print(f"OBSERVE_1500MS stale={args.pairs} pending={args.pairs} ok", flush=True)

        # --- fresh Claim: must succeed after first reading; baseline then gets
        #     the 3 stale replies late.
        fresh = call(f"Claim{SENSOR}", "fresh")
        fresh.ok("fresh")
        print("FRESH", fresh.record["result"], fresh.record["ms"], flush=True)
        out["events"].append({"event": "fresh_ok_ms", "ms": fresh.record["ms"]})
        if not patched:
            for c in old:
                c.ok(c.record["tag"])
                print("LATE_OK", c.record["tag"], c.record["ms"], c.record["result"], flush=True)
            out["events"].append({"event": "stale_late_ok", "count": len(old),
                                  "ms": [c.record["ms"] for c in old]})
        rel = call(f"Release{SENSOR}", "release_fresh")
        rel.ok("release_fresh")
        print("RELEASE release_fresh", rel.record["result"], rel.record["ms"], flush=True)

        # --- B: sequential sanity (2 rounds)
        for i in range(2):
            cl = call(f"Claim{SENSOR}", f"seq_claim{i + 1}")
            r = cl.ok(f"seq_claim{i + 1}")
            print("SEQ_CLAIM", i + 1, r["result"], r["ms"], flush=True)
            rl = call(f"Release{SENSOR}", f"seq_release{i + 1}")
            rl.ok(f"seq_release{i + 1}")
            print("SEQ_RELEASE", i + 1, rl.record["result"], rl.record["ms"], flush=True)
            out["events"].append({"event": f"seq_round{i + 1}",
                                  "claim_ms": r["ms"], "release_ms": rl.record["ms"]})
    except AssertionError as exc:
        out["failures"] = 1
        out["error"] = str(exc)
        print("FAIL", repr(exc), flush=True)
        with open(args.json_out or "/tmp/same_tick_test.json", "w") as f:
            json.dump(out, f, indent=2)
        return 1

    out["failures"] = 0
    pid1 = proc_pid()
    ticks1 = cpu_ticks(pid1) if pid1 else None
    out["iio_pid_start"] = pid0
    out["iio_pid_end"] = pid1
    out["cpu_ticks"] = None if ticks0 is None or ticks1 is None else ticks1 - ticks0
    if args.json_out:
        with open(args.json_out, "w") as f:
            json.dump(out, f, indent=2)
            f.write("\n")
    print(f"IIO_PID start={pid0} end={pid1} cpu_delta_ticks={out['cpu_ticks']}", flush=True)
    print("RESULT=PASS", flush=True)
    return 0


if __name__ == "__main__":
    sys.exit(main())
