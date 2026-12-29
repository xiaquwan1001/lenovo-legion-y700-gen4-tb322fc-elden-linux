#!/usr/bin/env python3
"""Host oracles for iio-sensor-proxy driver_set_polling() re-entrancy.

The harness fake driver pumps the default GMainContext inside set_polling(),
like libssc's sync waits do on the device. Each scenario drives real
asynchronous D-Bus calls on a private dbus-daemon.

expect=baseline (5-stack + #442, no re-entrancy guard):
  pipelined Claim+Release pairs nest set_polling() calls: nesting depth and
  driver call count grow with the number of pairs (max_depth == 2*N).
expect=patched (also with the drivers.h guard):
  re-entrant calls are recorded and coalesced: max_depth == 1 for any N,
  trailing state applied once, same D-Bus replies and healthy recovery.
"""
import argparse
from collections import Counter
from contextlib import contextmanager
import json
import os
import select
import subprocess
import time

from gi.repository import Gio, GLib

NAME = "net.hadess.SensorProxy"
PATH = "/net/hadess/SensorProxy"
FAILED = "org.freedesktop.DBus.Error.Failed"
REASON = "Sensor released while waiting for it to start up"
ACCEL = "Accelerometer"
LIGHT = "Light"


def check(value, message):
    if not value:
        raise AssertionError(message)


def until(predicate, seconds=2):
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


def line(proc):
    check(select.select([proc.stdout], [], [], 4)[0], "server pipe timed out")
    data = proc.stdout.readline()
    check(data, "unexpected server EOF")
    return data.decode().strip()


@contextmanager
def private_bus():
    with subprocess.Popen(["dbus-daemon", "--session", "--print-address=1",
                           "--nofork", "--nopidfile"], stdout=subprocess.PIPE) as bus:
        try:
            address = line(bus)
            check(address.startswith("unix:"), "expected private Unix bus")
            yield address
        finally:
            bus.terminate()
            try:
                bus.wait(2)
            except subprocess.TimeoutExpired:
                bus.kill()
                raise


class Call:
    def __init__(self, conn, method, timeout):
        self.record = {"sender": conn.get_unique_name(), "method": method}
        self.start = time.monotonic()
        conn.call(NAME, PATH, NAME, method, None, GLib.VariantType.new("()"),
                  Gio.DBusCallFlags.NONE, timeout, None, self.finish)
        self.record["serial"] = conn.get_last_serial()

    def finish(self, conn, result):
        self.record["ms"] = round((time.monotonic() - self.start) * 1000, 2)
        try:
            conn.call_finish(result)
            status = "ok"
        except GLib.Error as exc:
            status = Gio.DBusError.get_remote_error(exc)
            if status is None:
                if exc.matches(Gio.io_error_quark(), Gio.IOErrorEnum.TIMED_OUT):
                    status = "client-timeout"
                elif exc.matches(Gio.io_error_quark(), Gio.IOErrorEnum.CLOSED):
                    status = "client-closed"
                else:
                    status = "unexpected-local-error"
            self.record["error"] = exc.message
        self.record["result"] = status

    def done(self):
        return "result" in self.record

    def expect(self, status="ok", seconds=2):
        check(until(self.done, seconds), f"no reply: {self.record}")
        check(self.record["result"] == status, f"expected {status}: {self.record}")
        if status == FAILED:
            check(self.record["error"].endswith(REASON), f"wrong reason: {self.record}")
            check(self.record["ms"] < 600, f"late rejection: {self.record}")


class Scenario:
    def __init__(self, address, patched, result):
        self.address = address
        self.patched = patched
        self.result = result
        self.clients = []
        self.calls = []
        result.update(calls=[], states=[], depth_events=[])

    def connect(self):
        flags = Gio.DBusConnectionFlags
        conn = Gio.DBusConnection.new_for_address_sync(
            self.address, flags.AUTHENTICATION_CLIENT | flags.MESSAGE_BUS_CONNECTION, None, None)
        self.clients.append(conn)
        return conn

    def call(self, conn, method, timeout=5000):
        call = Call(conn, method, timeout)
        self.calls.append(call)
        self.result["calls"].append(call.record)
        return call

    def claim(self, conn, sensor=ACCEL, timeout=5000):
        return self.call(conn, "Claim" + sensor, timeout)

    def release(self, conn, sensor=ACCEL):
        c = self.call(conn, "Release" + sensor)
        c.expect()
        return c

    def snap(self, op="a"):
        """Read a snapshot: [clients, delayed, polling, readings, depth,
        max_depth, poll_calls, toggles]."""
        self.proc.stdin.write(op.encode())
        self.proc.stdin.flush()
        self.last = [int(x) for x in line(self.proc).split()]
        check(len(self.last) == 8, f"unexpected snapshot: {self.last}")
        self.result["states"].append([op, *self.last])
        return self.last

    def state(self, clients, delayed, readings=0, op="a", sensor=ACCEL):
        target = [clients, delayed, int(clients > 0), readings]
        if op in "al":
            ok = until(lambda: self.snap(op)[:4] == target, 2)
            check(ok, f"{op}: wanted {target}, got {self.last}")
        else:
            got = self.snap(op)
            check(got[:4] == target, f"{op}: wanted {target}, got {got}")
        return self.last

    def check_trace(self):
        expected = []
        for c in self.calls:
            record = c.record
            status = record["result"]
            expected.append(f'REPLY {record["sender"]} {record["serial"]} {status}')
        actual = self.result["server_stderr"]
        check(Counter(actual) == Counter(expected),
              f"missing/extra replies or service diagnostics: {actual} vs {expected}")

    def run(self, binary, scenario):
        env = dict(os.environ, G_DEBUG="fatal-warnings", G_MESSAGES_DEBUG="", G_DBUS_DEBUG="")
        with subprocess.Popen([binary, self.address], env=env, stdin=subprocess.PIPE,
                              stdout=subprocess.PIPE, stderr=subprocess.PIPE) as proc:
            self.proc = proc
            try:
                check(line(proc) == "READY", "server not ready")
                scenario(self)
            finally:
                try:
                    out, err = proc.communicate(timeout=5)
                except subprocess.TimeoutExpired:
                    proc.kill()
                    out, err = proc.communicate()
                lines = err.decode().splitlines()
                self.result.update(server_exit=proc.returncode,
                                   server_stderr=[l for l in lines if not l.startswith("POLL ")],
                                   poll_events=[l for l in lines if l.startswith("POLL ")])
                for c in self.clients:
                    if not c.is_closed():
                        c.close_sync(None)
            check(proc.returncode == 0, f"server exit={proc.returncode} stderr={err!r}")
            check(all(not l or l.startswith("REPLY ") or l.startswith("POLL ")
                      for l in err.decode().splitlines()),
                  f"unexpected server diagnostics: {err.decode()!r}")
            self.check_trace()


def barrier_start(s):
    """Block the server main loop while the client queues a same-turn batch."""
    s.proc.stdin.write(b"w")
    s.proc.stdin.flush()
    check(line(s.proc) == "BARRIER", "did not enter server barrier")


def barrier_go(s):
    time.sleep(0.15)  # let the GDBus worker queue every call on the context
    s.proc.stdin.write(b"g")
    s.proc.stdin.flush()
    check(line(s.proc) == "GO", "did not leave server barrier")


def _burst(s, sensor, n, timeout=5000):
    """Pipeline N Claim+Release pairs on one connection, no main-loop return."""
    conn = s.connect()
    claims, releases = [], []
    barrier_start(s)
    for _ in range(n):
        claims.append(s.claim(conn, sensor, timeout))
        releases.append(s.call(conn, "Release" + sensor, timeout))
    barrier_go(s)
    for c in releases:
        c.expect()
    for c in claims:
        c.expect(FAILED)
    return conn, claims, releases


def _assert_depth(s, n):
    clients, delayed, polling, readings, depth, max_depth, poll_calls, toggles = s.state(0, 0)
    if s.patched:
        check(max_depth == 1, f"patched nesting grew: max_depth={max_depth}")
        check(poll_calls == 2, f"patched driver calls not coalesced: poll_calls={poll_calls}")
        check(toggles == 2, f"patched toggles={toggles}")
    else:
        check(max_depth == 2 * n, f"baseline expected max_depth={2 * n}, got {max_depth}")
        check(poll_calls == 2 * n, f"baseline expected poll_calls={2 * n}, got {poll_calls}")
        check(toggles == 2 * n, f"baseline expected toggles={2 * n}, got {toggles}")
    s.result["observed"] = {"n": n, "max_depth": max_depth, "poll_calls": poll_calls,
                            "toggles": toggles, "depth": depth}


def same_tick_pairs(s):
    conn, claims, releases = _burst(s, ACCEL, 3)
    _assert_depth(s, 3)
    # Recovery: a fresh sequential Claim must still work.
    fresh = s.claim(conn)
    s.state(1, 1, 0)
    check(not fresh.done(), "fresh claim answered before first reading")
    s.state(1, 0, 1, "A")
    fresh.expect()
    s.release(conn)
    s.state(0, 0, 1)


def same_tick_pairs_1(s):
    conn, claims, releases = _burst(s, ACCEL, 1)
    _assert_depth(s, 1)
    fresh = s.claim(conn)
    s.state(1, 1, 0)
    s.state(1, 0, 1, "A")
    fresh.expect()
    s.release(conn)
    s.state(0, 0, 1)


def same_tick_pairs_6(s):
    conn, claims, releases = _burst(s, ACCEL, 6)
    _assert_depth(s, 6)
    fresh = s.claim(conn)
    s.state(1, 1, 0)
    s.state(1, 0, 1, "A")
    fresh.expect()
    s.release(conn)
    s.state(0, 0, 1)


def nested_claim_on_close(s):
    """Client B's Claim is pipelined right behind client A's Release; the
    release's synchronous stop dispatches the new Claim."""
    a, b = s.connect(), s.connect()
    first = s.claim(a)
    s.state(1, 1, 0)
    s.state(1, 0, 1, "A")
    first.expect()
    s.snap("a")
    # Pipeline: Release A then Claim B on the same main loop turn.
    barrier_start(s)
    rel = s.call(a, "Release" + ACCEL)
    new = s.claim(b)
    barrier_go(s)
    rel.expect()
    last = s.snap("a")
    check(last[:3] == [1, 1, 1], f"unexpected state after release+claim: {last}")
    # The deferred state must be TRUE (re-opened); first reading completes B.
    s.state(1, 0, 2, "A")
    new.expect()
    s.release(b)
    last = s.snap("a")
    check(last[:3] == [0, 0, 0], f"unexpected final state: {last}")
    got_depth = last[5]
    if s.patched:
        check(got_depth == 1, f"patched nested Claim max_depth={got_depth}")
    else:
        check(got_depth == 2, f"baseline expected max_depth=2, got {got_depth}")
    s.result["observed"] = {"max_depth": got_depth, "poll_calls": last[6], "toggles": last[7]}


def light_pairs(s):
    """Same re-entrancy shape on the light driver; accel must stay idle."""
    conn, claims, releases = _burst(s, LIGHT, 3)
    last = s.snap("l")
    check(last[:4] == [0, 0, 0, 0], f"light final state: {last}")
    if s.patched:
        check(last[5] == 1 and last[6] == 2 and last[7] == 2,
              f"patched light depth/calls: {last}")
    else:
        check(last[5] == 6 and last[6] == 6 and last[7] == 6,
              f"baseline light depth/calls: {last}")
    accel = s.snap("a")
    check(accel[2] == 0 and accel[4] == 0 and accel[5] == 0,
          f"accel touched by light burst: {accel}")
    s.result["observed"] = {"n": 3, "max_depth": last[5], "poll_calls": last[6],
                            "toggles": last[7]}


SCENARIOS = [same_tick_pairs_1, same_tick_pairs, same_tick_pairs_6,
             nested_claim_on_close, light_pairs]


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--binary", required=True)
    parser.add_argument("--json-out", required=True)
    parser.add_argument("--expect", choices=["baseline", "patched"], required=True)
    parser.add_argument("--only", action="append", default=[])
    args = parser.parse_args()
    results = {}
    failures = 0
    scenarios = [f for f in SCENARIOS if not args.only or f.__name__ in args.only]
    with private_bus() as address:
        for scenario in scenarios:
            record = results[scenario.__name__] = {}
            try:
                Scenario(address, args.expect == "patched", record).run(args.binary, scenario)
                record["status"] = "pass"
                print("PASS", scenario.__name__, record.get("observed"), flush=True)
            except Exception as exc:
                failures += 1
                record.update(status="fail", error=repr(exc))
                print("FAIL", scenario.__name__, repr(exc),
                      record.get("server_stderr"), flush=True)
    with open(args.json_out, "w") as f:
        json.dump({"expect": args.expect, "failures": failures, "scenarios": results}, f, indent=2)
        f.write("\n")
    return int(failures != 0)


if __name__ == "__main__":
    raise SystemExit(main())
