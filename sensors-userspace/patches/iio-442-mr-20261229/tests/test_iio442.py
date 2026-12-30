#!/usr/bin/env python3
"""Two positive oracles for #442: reproduce the exact bug, or require its absence.

Only private dbus-daemon connections are used. One fresh server per scenario.
The harness pipe controls readings and observes [clients, delayed, polling, readings].
Every other interaction is a real asynchronous D-Bus call.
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
        result.update(calls=[], states=[])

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
        self.call(conn, "Release" + sensor).expect()

    def state(self, clients, delayed, readings=0, op="a"):
        target = [clients, delayed, int(clients > 0), readings]

        def matches():
            self.proc.stdin.write(op.encode())
            self.proc.stdin.flush()
            self.last = [int(x) for x in line(self.proc).split()]
            return self.last == target

        # Wait for async bus dispatch. Only read-only snapshots may be retried.
        ok = until(matches) if op in "al" else matches()
        self.result["states"].append([op, *self.last])
        check(ok, f"{op}: wanted {target}, got {self.last}")

    def stopped(self, old):
        self.state(0, 0 if self.patched else len(old))
        if self.patched:
            for call in old:
                call.expect(FAILED)
        else:
            check(not any(c.done() for c in old), "old Claim answered before restart")

    def restart(self, conn, stale=(), orphaned=0, pending=None):
        # orphaned: calls whose client closed or timed out; the service may
        # still reply, which the outgoing-message trace must account for.
        new = pending or self.claim(conn)
        count = 0 if self.patched else len(stale) + orphaned
        self.state(1, 1 + count)
        waiting = [new] if self.patched else [*stale, new]
        check(not any(c.done() for c in waiting), "reply before fresh reading")
        self.state(1, 0, 1, "A")
        for call in waiting:
            call.expect()
        self.release(conn)
        self.state(0, 0, 1)

    def check_trace(self):
        expected = []
        for c in self.calls:
            record = c.record
            status = record["result"]
            if status in ("client-timeout", "client-closed"):
                status = FAILED if self.patched else "ok"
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
                self.result.update(server_exit=proc.returncode, server_stderr=err.decode().splitlines())
                for c in self.clients:
                    if not c.is_closed():
                        c.close_sync(None)
            check(proc.returncode == 0 and not out, f"server exit={proc.returncode} stdout={out!r}")
            self.check_trace()


def normal(s):
    a = s.connect()
    for i in range(2):
        claim = s.claim(a)
        s.state(1, 1, i)
        check(not claim.done(), "early success")
        s.state(1, 0, i + 1, "A")
        claim.expect()
        s.release(a)
        s.state(0, 0, i + 1)


def multi_sender(s):
    a, b, c = s.connect(), s.connect(), s.connect()
    first, second = s.claim(a), s.claim(b)
    s.state(2, 2)
    s.release(a)
    s.state(1, 2)
    check(not first.done() and not second.done(), "non-last release drained claims")
    s.state(1, 0, 1, "A")
    first.expect()
    second.expect()
    s.claim(c).expect()  # active: no additional reading needed
    s.release(b)
    s.state(1, 0, 1)
    s.release(c)
    s.state(0, 0, 1)


def both_release(s):
    a, b = s.connect(), s.connect()
    pair = [s.claim(a), s.claim(b)]
    s.state(2, 2)
    s.release(a)
    s.state(1, 2)
    s.release(b)
    s.stopped(pair)
    s.restart(b, pair)


def same_tick_x3(s):
    a = s.connect()
    old = []
    for _ in range(3):
        old.append(s.claim(a))
        s.release(a)  # pipelined: no main-loop iteration between the two calls
        s.stopped(old)
    check(not until(lambda: not s.patched and any(c.done() for c in old), 0.6),
          "baseline replied within observation window")
    s.result["after_600ms"] = [c.record.get("result", "pending") for c in old]
    s.restart(a, old)


def disconnect(s):
    a = s.connect()
    gone = s.claim(a)
    s.state(1, 1)
    a.close_sync(None)
    gone.expect("client-closed")
    s.state(0, 0 if s.patched else 1)
    s.restart(s.connect(), orphaned=1)


def independent_types(s):
    a = s.connect()
    light = s.claim(a, "Light")
    s.state(1, 1, op="l")
    old = s.claim(a)
    s.release(a)
    s.stopped([old])
    s.state(1, 1, op="l")
    check(not light.done(), "accel release completed a light claim")
    s.state(1, 0, 1, "L")
    light.expect()
    s.release(a, "Light")
    s.state(0, 0, 1, "l")
    s.restart(a, [old])


def nested_stop(s):
    a, b = s.connect(), s.connect()
    old = s.claim(a)
    s.state(1, 1)
    s.state(1, 1, op="r")
    release = s.call(a, "Release" + ACCEL)
    check(line(s.proc) == "NESTED", "did not enter synchronous stop")
    if s.patched:
        old.expect(FAILED, 0.6)  # error before stop returns, not after
    new = s.claim(b)
    release.expect()
    s.restart(b, [old], pending=new)


def default_timeout(s):
    a = s.connect()
    old = s.claim(a, timeout=-1)  # use GLib's real default; no synthetic timeout
    s.release(a)
    s.stopped([old])
    if not s.patched:
        old.expect("client-timeout", 30)
        check(24000 <= old.record["ms"] < 30000, "unexpected GIO default deadline")
        s.state(0, 1)
    s.restart(a, orphaned=1)


SCENARIOS = [normal, multi_sender, both_release, same_tick_x3, disconnect,
             independent_types, nested_stop, default_timeout]


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--binary", required=True)
    parser.add_argument("--json-out", required=True)
    parser.add_argument("--expect", choices=["baseline", "patched"], required=True)
    args = parser.parse_args()
    results = {}
    failures = 0
    with private_bus() as address:
        for scenario in SCENARIOS:
            record = results[scenario.__name__] = {}
            try:
                Scenario(address, args.expect == "patched", record).run(args.binary, scenario)
                record["status"] = "pass"
                print("PASS", scenario.__name__, flush=True)
            except Exception as exc:
                failures += 1
                record.update(status="fail", error=repr(exc))
                print("FAIL", scenario.__name__, repr(exc), record.get("server_stderr"), flush=True)
    with open(args.json_out, "w") as f:
        json.dump({"expect": args.expect, "failures": failures, "scenarios": results}, f, indent=2)
        f.write("\n")
    return int(failures != 0)


if __name__ == "__main__":
    raise SystemExit(main())
