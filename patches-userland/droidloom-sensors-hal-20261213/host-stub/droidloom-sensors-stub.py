#!/usr/bin/env python3
"""droidloom-sensors-stub.py — 宿主侧「sensors 端点」探针（r94 / T131 路 B 第二迭代）

职责：把宿主的真传感器数据送进 cell 里的自编 AIDL Sensors HAL。
  · accel    ← `ssccli --sensor accelerometer`（libssc/SSC 原始三轴，约 5 Hz）
  · light    ← net.hadess.SensorProxy.LightLevel（系统总线属性，1 Hz 轮询）
  · prox     ← net.hadess.SensorProxy.ProximityNear（同上）
通道：AF_UNIX SOCK_STREAM，socket 放在 droidloom 的目录投影里
      （cell.json android_runtime_directories：/var/lib/droidloom-sensors → /droidloom/sensors）。

⚠️ 这是**探针协议**（行文本，非 droidloom 上游契约）：
  stub → HAL:  SENSOR <handle> <type> <minDelayUs> <maxDelayUs> <maxRange> <resolution> <power> <flags> <name>
               LIST-END
               EVENT <handle> <type> <ts_ns> <nvalues> <v0> [<v1> <v2>]
  HAL → stub:  ACTIVATE <handle> <0|1>
               BATCH <handle> <period_ns>
  type 取 AOSP SensorType：1=accelerometer, 5=light, 8=proximity。

判据侧记账：每 10 个推送样本打印一行 `sensors-sample …`（进 journald），供 F2 的宿主侧计数对照
（`journalctl --user-unit droidloom-sensors-stub | grep -c sensors-sample`）。

用法：droidloom-sensors-stub.py [--socket PATH] [--period-ms 200] [--no-ssc]
退出码：0 正常；2 参数错；3 无法建 socket
"""
import argparse
import os
import socket
import subprocess
import sys
import threading
import time

SENSOR_ACCEL, SENSOR_LIGHT, SENSOR_PROX = 1, 5, 8

LIST = [
    # handle, type, minDelayUs, maxDelayUs, maxRange, resolution, power, flags, name
    (1, SENSOR_ACCEL, 200000, 20000000, 39.2266, 0.001, 0.5, 0, "Droidloom Accelerometer"),
    (2, SENSOR_LIGHT, 200000, 20000000, 100000.0, 0.01, 0.1, 2, "Droidloom Light"),
    (3, SENSOR_PROX, 200000, 20000000, 5.0, 0.01, 0.1, 3, "Droidloom Proximity"),
]


class AccelSource:
    """跑 `ssccli --sensor accelerometer` 并解析 stdout 的最新鲜三轴（约 5 Hz，libssc 原始值）。"""

    def __init__(self):
        self._lock = threading.Lock()
        self._xyz = None
        self._proc = None
        self._stop = False

    def start(self):
        self._proc = subprocess.Popen(
            ["ssccli", "--sensor", "accelerometer", "--timeout", "86400"],
            stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, bufsize=1)
        threading.Thread(target=self._reader, daemon=True).start()

    def _reader(self):
        for line in self._proc.stdout:
            if self._stop:
                break
            try:
                x = float(line.split("X=")[1].split()[0])
                y = float(line.split("Y=")[1].split()[0])
                z = float(line.split("Z=")[1].split()[0])
            except (IndexError, ValueError):
                continue
            with self._lock:
                self._xyz = (x, y, z)

    def get(self):
        with self._lock:
            return self._xyz

    def stop(self):
        self._stop = True
        if self._proc:
            self._proc.terminate()
            try:
                self._proc.wait(timeout=3)
            except subprocess.TimeoutExpired:
                self._proc.kill()


class ProxyProps:
    """net.hadess.SensorProxy 的 LightLevel / ProximityNear（系统总线属性，变更才发，所以轮询）。"""

    def __init__(self):
        self._lock = threading.Lock()
        self._light = 0.0
        self._prox = False
        self._stop = False
        self._gi = None
        try:
            import gi
            gi.require_version("Gio", "2.0")
            from gi.repository import Gio, GLib  # noqa: F401
            self._gi = (Gio, GLib)
        except Exception as e:  # noqa: BLE001
            print(f"stub: gi 不可用（{e}），light/prox 走固定值", flush=True)

    def start(self):
        if self._gi:
            threading.Thread(target=self._poll, daemon=True).start()

    def _poll(self):
        Gio, GLib = self._gi
        try:
            bus = Gio.bus_get_sync(Gio.BusType.SYSTEM, None)
        except Exception as e:  # noqa: BLE001
            print(f"stub: 系统总线不可用（{e}）", flush=True)
            return
        while not self._stop:
            for prop, attr in (("LightLevel", "_light"), ("ProximityNear", "_prox")):
                try:
                    res = bus.call_sync(
                        "net.hadess.SensorProxy", "/net/hadess/SensorProxy",
                        "org.freedesktop.DBus.Properties", "Get",
                        GLib.Variant("(ss)", ("net.hadess.SensorProxy", prop)),
                        GLib.VariantType("(v)"), Gio.DBusCallFlags.NONE, 2000, None)
                    value = res.unpack()[0]
                    with self._lock:
                        setattr(self, attr, value)
                except Exception:  # noqa: BLE001
                    pass
            time.sleep(1.0)

    def light(self):
        with self._lock:
            return self._light

    def prox(self):
        with self._lock:
            return self._prox

    def stop(self):
        self._stop = True


def now_ns():
    try:
        return time.clock_gettime_ns(time.CLOCK_BOOTTIME)
    except AttributeError:
        return time.monotonic_ns()


def serve(conn, accel, props, default_period):
    lock = threading.Lock()
    enabled = {h: False for h, *_ in LIST}
    period = [default_period]
    stop = threading.Event()

    def sender():
        count = 0
        nxt = time.monotonic()
        while not stop.is_set():
            now = time.monotonic()
            if now < nxt:
                time.sleep(min(0.02, nxt - now))
                continue
            nxt = now + period[0]
            ts = now_ns()
            xyz = accel.get() or (0.0, 0.0, 9.8)
            with lock:
                en = dict(enabled)
            out = []
            if en[1]:
                out.append(f"EVENT 1 {SENSOR_ACCEL} {ts} 3 {xyz[0]:.6f} {xyz[1]:.6f} {xyz[2]:.6f}\n")
                count += 1
                if count % 10 == 1:
                    print(f"sensors-sample handle=1 type={SENSOR_ACCEL} value={xyz[0]:.3f},{xyz[1]:.3f},{xyz[2]:.3f}", flush=True)
            if en[2]:
                lv = float(props.light())
                out.append(f"EVENT 2 {SENSOR_LIGHT} {ts} 1 {lv:.6f}\n")
                count += 1
                if count % 10 == 1:
                    print(f"sensors-sample handle=2 type={SENSOR_LIGHT} value={lv:.3f}", flush=True)
            if en[3]:
                pv = 5.0 if props.prox() else 0.0
                out.append(f"EVENT 3 {SENSOR_PROX} {ts} 1 {pv:.6f}\n")
                count += 1
                if count % 10 == 1:
                    print(f"sensors-sample handle=3 type={SENSOR_PROX} value={pv:.3f}", flush=True)
            if out:
                try:
                    conn.sendall("".join(out).encode())
                except OSError:
                    break

    def receiver():
        buf = b""
        while not stop.is_set():
            try:
                chunk = conn.recv(4096)
            except OSError:
                break
            if not chunk:
                break
            buf += chunk
            while b"\n" in buf:
                line, buf = buf.split(b"\n", 1)
                parts = line.decode(errors="replace").split()
                if not parts:
                    continue
                if parts[0] == "ACTIVATE" and len(parts) >= 3:
                    with lock:
                        enabled[int(parts[1])] = parts[2] == "1"
                    print(f"stub: activate {parts[1]}={parts[2]}", flush=True)
                elif parts[0] == "BATCH" and len(parts) >= 3:
                    period[0] = max(0.05, int(parts[2]) / 1e9)
                    print(f"stub: batch {parts[1]} period={period[0]:.3f}s", flush=True)
        stop.set()

    ts = threading.Thread(target=sender, daemon=True)
    tr = threading.Thread(target=receiver, daemon=True)
    ts.start(); tr.start()
    tr.join()
    stop.set()
    ts.join(timeout=2)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--socket", default="/var/lib/droidloom-sensors/sensors.sock")
    ap.add_argument("--period-ms", type=int, default=200)
    ap.add_argument("--no-ssc", action="store_true", help="不跑 ssccli（accel 用固定 0,0,9.8）")
    args = ap.parse_args()

    os.makedirs(os.path.dirname(args.socket), exist_ok=True)
    try:
        os.unlink(args.socket)
    except FileNotFoundError:
        pass
    srv = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    try:
        srv.bind(args.socket)
    except OSError as e:
        print(f"stub: bind {args.socket} 失败: {e}", flush=True)
        return 3
    os.chmod(args.socket, 0o666)
    srv.listen(1)
    print(f"stub: listening {args.socket}", flush=True)

    accel = AccelSource()
    if not args.no_ssc:
        try:
            accel.start()
        except Exception as e:  # noqa: BLE001
            print(f"stub: ssccli 起不来（{e}），accel 固定 0,0,9.8", flush=True)
    props = ProxyProps()
    props.start()

    while True:
        conn, _ = srv.accept()
        print("stub: client connected", flush=True)
        try:
            conn.settimeout(10)
            hello_buf = b""
            while not hello_buf.endswith(b"\n"):
                d = conn.recv(1)
                if not d:
                    break
                hello_buf += d
            hello = hello_buf.decode(errors="replace").strip()
            conn.settimeout(None)
            print(f"stub: hello={hello!r}", flush=True)
            lines = "".join(
                f"SENSOR {h} {t} {mn} {mx} {rng} {res} {pwr} {flags} {name}\n"
                for h, t, mn, mx, rng, res, pwr, flags, name in LIST) + "LIST-END\n"
            conn.sendall(lines.encode())
            serve(conn, accel, props, args.period_ms / 1000.0)
        except Exception as e:  # noqa: BLE001
            print(f"stub: session error: {e}", flush=True)
        finally:
            try:
                conn.close()
            except OSError:
                pass
            print("stub: client session ended", flush=True)


if __name__ == "__main__":
    try:
        sys.exit(main())
    except KeyboardInterrupt:
        sys.exit(0)
