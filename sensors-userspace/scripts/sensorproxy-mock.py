#!/usr/bin/env python3
"""sensorproxy-mock.py — net.hadess.SensorProxy 的 D-Bus 替身（phosh !2018 夹具 L1 旋转输入）

目的：在设备上占用真 daemon 的同一个总线名/对象路径，让 phosh 走完整输入链
（GDBusProxy 属性通知 → PhoshSensorProxyManager → on_accelerometer_orientation_changed
 → update_rotation_suggestion → PhoshRotationSuggestion → suggested-transform → PhoshRotateButton）。
gdb 直调 `phosh_rotation_suggestion_set_orientation()` 会绕过 `on_accelerometer_orientation_changed()`，
因此**不能**用来判本缺陷（草案 §2.1 方案 D）；本替身是能判红缺陷件的 L1 入口（草案 §2.1 方案 A）。

契约真源：sensors-userspace/reports/iio-sensor-proxy-contract-20261224.md §1.1
（即 iio-sensor-proxy 3.9 的 src/net.hadess.SensorProxy.xml）：
  主对象 /net/hadess/SensorProxy，接口 net.hadess.SensorProxy
    只读属性 HasAccelerometer(b) AccelerometerOrientation(s) AccelerometerTilt(s)
             HasAmbientLight(b) LightLevelUnit(s) LightLevel(d) HasProximity(b) ProximityNear(b)
    方法 ClaimAccelerometer() ReleaseAccelerometer() ClaimLight() ReleaseLight()
         ClaimProximity() ReleaseProximity()
  副对象 /net/hadess/SensorProxy/Compass，接口 net.hadess.SensorProxy.Compass
    只读属性 HasCompass(b) CompassHeading(d)；方法 ClaimCompass() ReleaseCompass()

刻意不做（真 daemon 才有的语义，替身不冒充）：
  - polkit 校验：Claim*/Release* 一律成功（真 daemon 的 polkit action 只在 active 会话放行，root 可过；
    系统总线名 net.hadess.SensorProxy 的 own 权限也只放行 root/iio-sensor-proxy ⇒ 替身需以 root 跑）。
  - 传感器采样与方向离散（orientation.c 的 35/35/5/20/70 阈值）：方向字符串由 --script / 控制 FIFO 直接给。
  - 不替 phosh 转 claimed 状态机：claimed 仍由 phosh 按 Claim/Release 的应答自己推进。
  - 不做采样率/功耗/挂起集成（3.9 本身就没有）。

真 daemon 语义里**照做**的两条（草案 §2.1）：
  1. PropertiesChanged 只单播给声明过的 claim sender（无 claim 不推新值；可 --unicast-to-claimers=false 关掉排障）。
  2. 首个 ClaimAccelerometer 的 D-Bus 回复延迟到给出首读数之后（--claim-delay-ms 秒兜底）。

用法（设备侧以 root 跑；宿主侧用 sensors-userspace/scripts/sensorproxy-mock.sh 包装）：
  sensorproxy-mock.py [--bus system|session] [--initial ORIENT] [--script FILE|-]
                      [--jitter N] [--jitter-ms MS] [--delay-ms MS]
                      [--unicast-to-claimers[=BOOL]] [--claim-delay-ms MS]
                      [--control-fifo PATH] [--log PATH] [--ready-file PATH] [--pidfile PATH]
  sensorproxy-mock.py --selftest     需私有总线：dbus-run-session -- python3 <本文件> --selftest

--script FILE / 控制 FIFO 同一套行语法（`#` 注释、空行忽略）：
  每行 `orient=<name>[, delay_ms=N][, hold_ms=N]`，`orient` 取 5 个离散值之一
  （undefined / normal / bottom-up / left-up / right-up）；`orient=<name>` 也可裸写成 `<name>`。
  - delay_ms：该行发射**前**的等待（再叠加全局 --delay-ms，模拟方向滞后）
  - hold_ms ：该行发射**后**到下一条的等待（脚本生效；FIFO 行忽略并记 control 日志）
  - --jitter N：每次发射重复 N 次（间隔 --jitter-ms），用于观察抖动/重复建议
控制 FIFO 由本进程创建（mode 0600），宿主侧 `printf 'orient=left-up\\n' > <fifo>` 即触发一次发射。

退出码：0 正常退出；1 运行错误；2 用法/配置错；3 总线名已被别的进程持有（拒绝与真 daemon 并存）；
        4 --selftest 有检查项失败。
"""

import argparse
import os
import shutil
import signal
import subprocess
import sys
import tempfile
import time

import gi

gi.require_version("Gio", "2.0")
gi.require_version("GLib", "2.0")
from gi.repository import Gio, GLib  # noqa: E402

DBUS_NAME = "net.hadess.SensorProxy"
OBJ_PATH = "/net/hadess/SensorProxy"
IFACE = "net.hadess.SensorProxy"
COMPASS_OBJ_PATH = "/net/hadess/SensorProxy/Compass"
COMPASS_IFACE = "net.hadess.SensorProxy.Compass"
PROPERTIES_IFACE = "org.freedesktop.DBus.Properties"

ORIENTATIONS = ("undefined", "normal", "bottom-up", "left-up", "right-up")

INTROSPECTION_XML = """<node>
  <interface name="net.hadess.SensorProxy">
    <property name="HasAccelerometer" type="b" access="read"/>
    <property name="AccelerometerOrientation" type="s" access="read"/>
    <property name="AccelerometerTilt" type="s" access="read"/>
    <property name="HasAmbientLight" type="b" access="read"/>
    <property name="LightLevelUnit" type="s" access="read"/>
    <property name="LightLevel" type="d" access="read"/>
    <property name="HasProximity" type="b" access="read"/>
    <property name="ProximityNear" type="b" access="read"/>
    <method name="ClaimAccelerometer"/>
    <method name="ReleaseAccelerometer"/>
    <method name="ClaimLight"/>
    <method name="ReleaseLight"/>
    <method name="ClaimProximity"/>
    <method name="ReleaseProximity"/>
  </interface>
  <interface name="net.hadess.SensorProxy.Compass">
    <property name="HasCompass" type="b" access="read"/>
    <property name="CompassHeading" type="d" access="read"/>
    <method name="ClaimCompass"/>
    <method name="ReleaseCompass"/>
  </interface>
</node>"""


def parse_step(text):
    """解析一行 `orient=X[, delay_ms=N][, hold_ms=N]` → dict；非法抛 ValueError。"""
    fields = {}
    for tok in text.replace(",", " ").split():
        if "=" in tok:
            key, val = tok.split("=", 1)
            fields[key.strip()] = val.strip()
        elif "orient" in fields:
            raise ValueError("多余的裸词 %r" % tok)
        else:
            fields["orient"] = tok
    if "orient" not in fields:
        raise ValueError("缺少 orient=")
    if fields["orient"] not in ORIENTATIONS:
        raise ValueError("未知方向 %r（只允许 %s）" % (fields["orient"], "/".join(ORIENTATIONS)))
    unknown = set(fields) - {"orient", "delay_ms", "hold_ms"}
    if unknown:
        raise ValueError("未知键 %s" % ",".join(sorted(unknown)))
    step = {"orient": fields["orient"], "delay_ms": 0, "hold_ms": 0}
    for key in ("delay_ms", "hold_ms"):
        if key in fields:
            try:
                val = int(fields[key])
            except ValueError:
                raise ValueError("%s 需为非负整数：%r" % (key, fields[key]))
            if val < 0:
                raise ValueError("%s 需为非负整数：%r" % (key, fields[key]))
            step[key] = val
    return step


def load_script(path):
    """读 --script 文件（'-' = stdin）→ [step...]；非法行抛 ValueError 并带行号。"""
    if path == "-":
        text = sys.stdin.read()
    else:
        with open(path, "r", encoding="utf-8") as fp:
            text = fp.read()
    steps = []
    for lineno, raw in enumerate(text.splitlines(), 1):
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        try:
            steps.append(parse_step(line))
        except ValueError as err:
            raise ValueError("%s:%d: %s" % (path, lineno, err))
    return steps


class SensorProxyMock:
    def __init__(self, opts, steps):
        self.opts = opts
        self.steps = steps
        self.conn = None
        self.loop = GLib.MainLoop()
        self.claimers = {"accel": set(), "light": set(), "proximity": set(), "compass": set()}
        self.pending_claims = []  # [(Gio.DBusMethodInvocation, sender)]
        self.props = {
            IFACE: {
                "HasAccelerometer": GLib.Variant("b", True),
                "AccelerometerOrientation": GLib.Variant("s", opts.initial),
                "AccelerometerTilt": GLib.Variant("s", "undefined"),
                "HasAmbientLight": GLib.Variant("b", False),
                "LightLevelUnit": GLib.Variant("s", "lux"),
                "LightLevel": GLib.Variant("d", 0.0),
                "HasProximity": GLib.Variant("b", False),
                "ProximityNear": GLib.Variant("b", False),
            },
            COMPASS_IFACE: {
                "HasCompass": GLib.Variant("b", False),
                "CompassHeading": GLib.Variant("d", -1.0),
            },
        }
        self._log_fp = None
        self._ctl_path = opts.control_fifo
        self._ctl_fd = None
        self._ctl_watch = 0
        self._ctl_buffer = ""
        self.exit_code = 0

    # ---- 日志 ----
    def log(self, kind, **fields):
        parts = ["mono=%.6f" % time.monotonic(), "epoch=%.6f" % time.time(), "kind=%s" % kind]
        parts += ["%s=%s" % (key, val) for key, val in fields.items()]
        line = " ".join(parts)
        if self._log_fp is not None:
            self._log_fp.write(line + "\n")
            self._log_fp.flush()

    # ---- 启动 ----
    def run(self):
        bus_type = Gio.BusType.SYSTEM if self.opts.bus == "system" else Gio.BusType.SESSION
        if self.opts.log:
            parent = os.path.dirname(self.opts.log)
            if parent:
                os.makedirs(parent, exist_ok=True)
            self._log_fp = open(self.opts.log, "a", encoding="utf-8")
        try:
            self.conn = Gio.bus_get_sync(bus_type, None)
        except GLib.Error as err:
            sys.stderr.write("sensorproxy-mock: 连不上 %s 总线：%s\n" % (self.opts.bus, err.message))
            return 1
        rc = self._request_name()
        if rc:
            return rc
        self._register_objects()
        self._setup_control_fifo()
        GLib.unix_signal_add(GLib.PRIORITY_DEFAULT, signal.SIGTERM, self._on_signal)
        GLib.unix_signal_add(GLib.PRIORITY_DEFAULT, signal.SIGINT, self._on_signal)
        self._schedule_steps(self.steps)
        self._write_ready()
        self.log("up", bus=self.opts.bus, initial=self.opts.initial,
                 unicast=int(self.opts.unicast_to_claimers), jitter=self.opts.jitter,
                 delay_ms=self.opts.delay_ms, steps=len(self.steps))
        try:
            self.loop.run()
        finally:
            self._teardown()
        return self.exit_code

    def _request_name(self):
        """以 DO_NOT_QUEUE 抢名：已被占 ⇒ rc=3 退出（绝不静默与真 daemon 并存，草案 §2.1）。"""
        try:
            res = self.conn.call_sync(
                "org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus",
                "RequestName", GLib.Variant("(su)", (DBUS_NAME, 0x4)),
                None, Gio.DBusCallFlags.NONE, 5000, None)
        except GLib.Error as err:
            sys.stderr.write("sensorproxy-mock: RequestName %s 失败：%s\n"
                             "  （系统总线上 own 该名只放行 root/iio-sensor-proxy，需以 root 运行）\n"
                             % (DBUS_NAME, err.message))
            return 1
        code = res.unpack()[0]
        if code == 3:
            sys.stderr.write("sensorproxy-mock: 总线名 %s 已被别的进程持有（真 iio-sensor-proxy 还在？"
                             "先 systemctl stop iio-sensor-proxy）；拒绝并存，退出\n" % DBUS_NAME)
            return 3
        if code != 1:
            sys.stderr.write("sensorproxy-mock: RequestName %s 返回 code=%d（期望 1=PRIMARY_OWNER）\n"
                             % (DBUS_NAME, code))
            return 1
        return 0

    def _register_objects(self):
        node = Gio.DBusNodeInfo.new_for_xml(INTROSPECTION_XML)
        for path, iface in ((OBJ_PATH, IFACE), (COMPASS_OBJ_PATH, COMPASS_IFACE)):
            info = node.lookup_interface(iface)
            self.conn.register_object_with_closures2(
                path, info,
                self._on_method_call,
                self._on_get_property,
                None)

    def _write_ready(self):
        if self.opts.pidfile:
            parent = os.path.dirname(self.opts.pidfile)
            if parent:
                os.makedirs(parent, exist_ok=True)
            with open(self.opts.pidfile, "w", encoding="utf-8") as fp:
                fp.write("%d\n" % os.getpid())
        if self.opts.ready_file:
            parent = os.path.dirname(self.opts.ready_file)
            if parent:
                os.makedirs(parent, exist_ok=True)
            with open(self.opts.ready_file, "w", encoding="utf-8") as fp:
                fp.write("ready pid=%d name=%s\n" % (os.getpid(), DBUS_NAME))

    # ---- D-Bus 属性/方法 ----
    def _on_get_property(self, conn, sender, path, iface, prop_name):
        return self.props[iface][prop_name]

    def _on_method_call(self, conn, sender, path, iface, method, params, invocation):
        if iface == IFACE:
            if method == "ClaimAccelerometer":
                self._claim_accelerometer(sender, invocation)
                return
            if method == "ReleaseAccelerometer":
                self._release("accel", method, sender)
                invocation.return_value(None)
                return
            if method in ("ClaimLight", "ClaimProximity"):
                key = "light" if method == "ClaimLight" else "proximity"
                self.claimers[key].add(sender)
                self.log(method, sender=sender, claimers=len(self.claimers[key]))
                invocation.return_value(None)
                return
            if method in ("ReleaseLight", "ReleaseProximity"):
                key = "light" if method == "ReleaseLight" else "proximity"
                self._release(key, method, sender)
                invocation.return_value(None)
                return
        elif iface == COMPASS_IFACE:
            if method == "ClaimCompass":
                self.claimers["compass"].add(sender)
                self.log(method, sender=sender, claimers=len(self.claimers["compass"]))
                invocation.return_value(None)
                return
            if method == "ReleaseCompass":
                self._release("compass", method, sender)
                invocation.return_value(None)
                return
        invocation.return_error_literal(Gio.dbus_error_quark(), Gio.DBusError.UNKNOWN_METHOD,
                                        "method %s.%s not implemented by sensorproxy-mock" % (iface, method))

    def _release(self, key, method, sender):
        known = sender in self.claimers[key]
        self.claimers[key].discard(sender)
        self.log(method, sender=sender, known=int(known), claimers=len(self.claimers[key]))

    def _claim_accelerometer(self, sender, invocation):
        if sender in self.claimers["accel"]:
            self.log("ClaimAccelerometer", sender=sender, first=0, note="already-claimed",
                     claimers=len(self.claimers["accel"]))
            invocation.return_value(None)
            return
        first = not self.claimers["accel"]
        self.claimers["accel"].add(sender)
        self.log("ClaimAccelerometer", sender=sender, first=int(first),
                 claimers=len(self.claimers["accel"]))
        if not first:
            # 真 daemon：传感器已激活时其他 sender 直接答复，不重新启动硬件
            invocation.return_value(None)
            return
        # 真 daemon：首个 claim 的回复延迟到给出首读数之后
        self.pending_claims.append((invocation, sender))
        if len(self.pending_claims) == 1:
            GLib.timeout_add(self.opts.claim_delay_ms, self._first_reading_and_reply)

    def _first_reading_and_reply(self):
        pending, self.pending_claims = self.pending_claims, []
        if not pending:
            return False
        for invocation, sender in pending:
            self._emit(self._current_orientation(), kind="claim-first-reading", only_sender=sender)
            invocation.return_value(None)
        return False

    def _flush_pending_claims(self):
        pending, self.pending_claims = self.pending_claims, []
        for invocation, _sender in pending:
            invocation.return_value(None)

    # ---- 方向发射 ----
    def _current_orientation(self):
        return self.props[IFACE]["AccelerometerOrientation"].unpack()

    def _emit(self, orient, kind="emit", only_sender=None):
        self.props[IFACE]["AccelerometerOrientation"] = GLib.Variant("s", orient)
        payload = GLib.Variant("(sa{sv}as)",
                               (IFACE, {"AccelerometerOrientation": GLib.Variant("s", orient)}, []))
        if self.opts.unicast_to_claimers:
            targets = [only_sender] if only_sender else sorted(self.claimers["accel"])
            dest_desc = ",".join(targets) if targets else "none"
        else:
            targets = [None]
            dest_desc = "broadcast"
        for dest in targets:
            self.conn.emit_signal(dest, OBJ_PATH, PROPERTIES_IFACE, "PropertiesChanged", payload)
        self.log(kind, orient=orient, dest=dest_desc, claimers=len(self.claimers["accel"]))
        self._flush_pending_claims()

    def emit_orientation(self, orient):
        """一次逻辑发射：按 --jitter 重复 N 次（间隔 --jitter-ms）。"""
        self._emit(orient)
        for i in range(1, self.opts.jitter):
            GLib.timeout_add(i * self.opts.jitter_ms, self._emit_cb, orient)

    def _emit_cb(self, orient):
        self._emit(orient)
        return False

    def _schedule_steps(self, steps):
        offset = 0
        for index, step in enumerate(steps):
            at = offset + self.opts.delay_ms + step["delay_ms"]
            GLib.timeout_add(at, self._step_cb, index, step["orient"])
            offset = at + step["hold_ms"]
        if steps:
            self.log("script", steps=len(steps), last_at_ms=offset)

    def _step_cb(self, index, orient):
        self.log("step", index=index)
        self.emit_orientation(orient)
        return False

    # ---- 控制 FIFO ----
    def _setup_control_fifo(self):
        path = self._ctl_path
        if not path:
            return
        parent = os.path.dirname(path)
        if parent:
            os.makedirs(parent, exist_ok=True)
        if os.path.exists(path):
            os.unlink(path)
        os.mkfifo(path, 0o600)
        self._arm_control_fifo()

    def _arm_control_fifo(self):
        """O_RDONLY|O_NONBLOCK 打开 + EOF 时撤销并立刻重开（O_RDWR 会让 wheel 空转）。"""
        try:
            self._ctl_fd = os.open(self._ctl_path, os.O_RDONLY | os.O_NONBLOCK)
        except OSError as err:
            sys.stderr.write("sensorproxy-mock: 打不开控制 FIFO %s：%s\n" % (self._ctl_path, err))
            self._ctl_fd = None
            return
        self._ctl_watch = GLib.io_add_watch(self._ctl_fd, GLib.PRIORITY_DEFAULT,
                                            GLib.IO_IN | GLib.IO_HUP, self._on_ctl_ready)

    def _on_ctl_ready(self, fd, _condition):
        try:
            data = os.read(fd, 4096)
        except OSError:
            data = b""
        if not data:
            # 写者已关闭（EOF）：撤 watch/关 fd，下一个写者 open 会阻塞到我们重开
            if self._ctl_watch:
                GLib.source_remove(self._ctl_watch)
                self._ctl_watch = 0
            os.close(fd)
            self._ctl_fd = None
            GLib.idle_add(self._rearm_control_fifo)
            return False
        self._ctl_buffer += data.decode("utf-8", "replace")
        while "\n" in self._ctl_buffer:
            line, self._ctl_buffer = self._ctl_buffer.split("\n", 1)
            self._handle_control_line(line)
        return True

    def _rearm_control_fifo(self):
        if self._ctl_fd is None and self._ctl_path:
            self._arm_control_fifo()
        return False

    def _handle_control_line(self, line):
        text = line.strip()
        if not text or text.startswith("#"):
            return
        try:
            step = parse_step(text)
        except ValueError as err:
            sys.stderr.write("sensorproxy-mock: 控制行非法 %r：%s\n" % (text, err))
            self.log("control-error", line=text.replace(" ", "_"))
            return
        if step["hold_ms"]:
            self.log("control-note", note="hold_ms-ignored-on-fifo", hold_ms=step["hold_ms"])
        delay = self.opts.delay_ms + step["delay_ms"]
        if delay:
            GLib.timeout_add(delay, self._step_cb, -1, step["orient"])
        else:
            self.emit_orientation(step["orient"])

    # ---- 收尾 ----
    def _on_signal(self, *_args):
        self.exit_code = 0
        self.loop.quit()
        return False

    def _teardown(self):
        for path in (self.opts.ready_file, self.opts.pidfile, self._ctl_path):
            if path and os.path.exists(path):
                try:
                    os.unlink(path)
                except OSError:
                    pass
        if self._ctl_fd is not None:
            try:
                os.close(self._ctl_fd)
            except OSError:
                pass
            self._ctl_fd = None
        self.log("down", exit_code=self.exit_code)
        if self._log_fp is not None:
            self._log_fp.close()
            self._log_fp = None


# ---------------------------------------------------------------- selftest

def _selftest_new_conn():
    address = os.environ["DBUS_SESSION_BUS_ADDRESS"]
    return Gio.DBusConnection.new_for_address_sync(
        address,
        Gio.DBusConnectionFlags.AUTHENTICATION_CLIENT | Gio.DBusConnectionFlags.MESSAGE_BUS_CONNECTION,
        None, None)


def _selftest_proxy(conn, path, iface):
    return Gio.DBusProxy.new_sync(conn, Gio.DBusProxyFlags.NONE, None, DBUS_NAME, path, iface, None)


def _selftest_name_has_owner(conn):
    res = conn.call_sync("org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus",
                         "NameHasOwner", GLib.Variant("(s)", (DBUS_NAME,)),
                         None, Gio.DBusCallFlags.NONE, 5000, None)
    return bool(res.unpack()[0])


def _selftest_pump(seconds):
    """跑 GLib 默认主上下文 seconds 秒（信号/超时回调靠它派发）。"""
    ctx = GLib.MainContext.default()
    deadline = time.monotonic() + seconds
    while time.monotonic() < deadline:
        while ctx.pending():
            ctx.iteration(False)
        time.sleep(0.01)


def _selftest_write_ctl(path, line):
    with open(path, "w", encoding="utf-8") as fp:
        fp.write(line + "\n")


def _selftest_cached(proxy, name):
    variant = proxy.get_cached_property(name)
    return None if variant is None else variant.unpack()


def _selftest():
    if not os.environ.get("DBUS_SESSION_BUS_ADDRESS"):
        sys.stderr.write("selftest 需要私有总线："
                         "dbus-run-session -- python3 sensors-userspace/scripts/sensorproxy-mock.py --selftest\n")
        return 2

    self_path = os.path.abspath(__file__)
    tmpdir = tempfile.mkdtemp(prefix="sensorproxy-mock-selftest.")
    procs = []
    results = []

    def check(name, ok, detail=""):
        results.append((name, bool(ok)))
        print("  %s %s%s" % ("PASS" if ok else "FAIL", name, ("  [" + detail + "]") if detail else ""))

    def paths(tag):
        return {
            "ctl": os.path.join(tmpdir, tag + ".ctl"),
            "log": os.path.join(tmpdir, tag + ".log"),
            "ready": os.path.join(tmpdir, tag + ".ready"),
            "pid": os.path.join(tmpdir, tag + ".pid"),
        }

    def start(tag, extra):
        ps = paths(tag)
        argv = [sys.executable, self_path, "--bus", "session",
                "--control-fifo", ps["ctl"], "--log", ps["log"],
                "--ready-file", ps["ready"], "--pidfile", ps["pid"]] + extra
        proc = subprocess.Popen(argv, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
        procs.append(proc)
        deadline = time.monotonic() + 10
        while time.monotonic() < deadline:
            if os.path.exists(ps["ready"]):
                return proc, ps
            if proc.poll() is not None:
                _out, err = proc.communicate()
                raise RuntimeError("mock %s 启动即退出 rc=%s stderr=%s" % (tag, proc.returncode, err.strip()))
            time.sleep(0.02)
        raise RuntimeError("mock %s 在 10 s 内未 ready" % tag)

    def stop(proc):
        if proc.poll() is None:
            proc.terminate()
            try:
                proc.wait(timeout=5)
            except subprocess.TimeoutExpired:
                proc.kill()
                proc.wait(timeout=5)
        return proc.returncode

    try:
        print("[1] 单播模式（默认 --unicast-to-claimers）：抢名 / 属性 / 方法 / 单播 PropertiesChanged")
        svc, ps = start("unicast", ["--claim-delay-ms", "120"])
        admin = _selftest_new_conn()
        check("name.owned", _selftest_name_has_owner(admin), DBUS_NAME)

        dup = subprocess.run(
            [sys.executable, self_path, "--bus", "session",
             "--control-fifo", os.path.join(tmpdir, "dup.ctl"),
             "--log", os.path.join(tmpdir, "dup.log"),
             "--ready-file", os.path.join(tmpdir, "dup.ready"),
             "--pidfile", os.path.join(tmpdir, "dup.pid")],
            capture_output=True, text=True, timeout=15)
        check("name.conflict_exits_3", dup.returncode == 3,
              "rc=%s stderr=%s" % (dup.returncode, dup.stderr.strip().splitlines()[-1:] or ""))

        claimer = _selftest_proxy(_selftest_new_conn(), OBJ_PATH, IFACE)
        bystander = _selftest_proxy(_selftest_new_conn(), OBJ_PATH, IFACE)
        check("prop.HasAccelerometer", _selftest_cached(bystander, "HasAccelerometer") is True)
        check("prop.AccelerometerOrientation.initial",
              _selftest_cached(bystander, "AccelerometerOrientation") == "normal",
              str(_selftest_cached(bystander, "AccelerometerOrientation")))
        check("prop.AccelerometerTilt",
              _selftest_cached(bystander, "AccelerometerTilt") == "undefined",
              str(_selftest_cached(bystander, "AccelerometerTilt")))
        check("prop.HasAmbientLight", _selftest_cached(bystander, "HasAmbientLight") is False)
        check("prop.LightLevelUnit", _selftest_cached(bystander, "LightLevelUnit") == "lux")
        check("prop.LightLevel", _selftest_cached(bystander, "LightLevel") == 0.0)
        check("prop.HasProximity", _selftest_cached(bystander, "HasProximity") is False)
        check("prop.ProximityNear", _selftest_cached(bystander, "ProximityNear") is False)

        rec_claimer, rec_bystander = [], []
        claimer.connect("g-properties-changed",
                        lambda _p, changed, _inv: rec_claimer.append(changed.unpack()))
        bystander.connect("g-properties-changed",
                          lambda _p, changed, _inv: rec_bystander.append(changed.unpack()))

        t0 = time.monotonic()
        claimer.call_sync("ClaimAccelerometer", None, Gio.DBusCallFlags.NONE, 5000, None)
        elapsed = time.monotonic() - t0
        check("method.ClaimAccelerometer.delayed_reply", elapsed >= 0.08,
              "elapsed=%.3fs (--claim-delay-ms 120)" % elapsed)
        _selftest_pump(0.3)
        check("claim.first_reading_delivered",
              any(c.get("AccelerometerOrientation") == "normal" for c in rec_claimer),
              "n=%d" % len(rec_claimer))
        rec_claimer.clear()
        rec_bystander.clear()

        _selftest_write_ctl(ps["ctl"], "orient=left-up")
        _selftest_pump(0.5)
        check("unicast.claimer_received_left_up",
              any(c.get("AccelerometerOrientation") == "left-up" for c in rec_claimer),
              "n=%d" % len(rec_claimer))
        check("unicast.bystander_silent", not rec_bystander, "n=%d" % len(rec_bystander))
        check("prop.claimer_cached_left_up",
              _selftest_cached(claimer, "AccelerometerOrientation") == "left-up")
        check("prop.bystander_cached_still_normal",
              _selftest_cached(bystander, "AccelerometerOrientation") == "normal")

        claimer.call_sync("ReleaseAccelerometer", None, Gio.DBusCallFlags.NONE, 5000, None)
        rec_claimer.clear()
        _selftest_write_ctl(ps["ctl"], "orient=right-up")
        _selftest_pump(0.4)
        check("unicast.after_release_silent",
              not any(c.get("AccelerometerOrientation") == "right-up" for c in rec_claimer),
              "n=%d" % len(rec_claimer))

        log_text = open(ps["log"], encoding="utf-8").read()
        check("log.left_up_unicast_record",
              any("kind=emit" in line and "orient=left-up" in line and "dest=:" in line
                  for line in log_text.splitlines()))
        check("log.claim_release_records",
              "kind=ClaimAccelerometer" in log_text and "kind=ReleaseAccelerometer" in log_text)

        compass = _selftest_proxy(_selftest_new_conn(), COMPASS_OBJ_PATH, COMPASS_IFACE)
        check("compass.HasCompass", _selftest_cached(compass, "HasCompass") is False)
        check("compass.CompassHeading", _selftest_cached(compass, "CompassHeading") == -1.0,
              str(_selftest_cached(compass, "CompassHeading")))
        compass.call_sync("ClaimCompass", None, Gio.DBusCallFlags.NONE, 5000, None)
        compass.call_sync("ReleaseCompass", None, Gio.DBusCallFlags.NONE, 5000, None)
        check("method.ClaimReleaseCompass.ok", True)

        rc = stop(svc)
        _selftest_pump(0.2)
        check("name.released_on_exit", not _selftest_name_has_owner(admin))
        check("sigterm.rc0", rc == 0, "rc=%s" % rc)
        check("teardown.pidfile_removed", not os.path.exists(ps["pid"]))

        print("[2] 广播模式（--unicast-to-claimers=false）+ --jitter 3")
        svc2, ps2 = start("bcast", ["--unicast-to-claimers=false", "--jitter", "3", "--jitter-ms", "60"])
        dproxy = _selftest_proxy(_selftest_new_conn(), OBJ_PATH, IFACE)
        rec_d = []
        dproxy.connect("g-properties-changed",
                       lambda _p, changed, _inv: rec_d.append(changed.unpack()))
        _selftest_write_ctl(ps2["ctl"], "orient=bottom-up")
        _selftest_pump(0.8)
        check("broadcast.nonclaimant_received",
              any(c.get("AccelerometerOrientation") == "bottom-up" for c in rec_d),
              "n=%d" % len(rec_d))
        bcast_log = open(ps2["log"], encoding="utf-8").read().splitlines()
        emits = [line for line in bcast_log
                 if "kind=emit" in line and "orient=bottom-up" in line and "dest=broadcast" in line]
        check("jitter.emits_x3", len(emits) == 3, "n=%d" % len(emits))
        stop(svc2)
        _selftest_pump(0.2)

        print("[3] --script 序列（delay_ms/hold_ms）+ 参数校验")
        script_path = os.path.join(tmpdir, "seq.txt")
        with open(script_path, "w", encoding="utf-8") as fp:
            fp.write("# selftest 序列\n")
            fp.write("orient=left-up, delay_ms=150, hold_ms=150\n")
            fp.write("orient=normal\n")
        svc3, ps3 = start("script", ["--unicast-to-claimers=false", "--script", script_path])
        deadline = time.monotonic() + 5
        orient_seq = []
        while time.monotonic() < deadline:
            lines = [line for line in open(ps3["log"], encoding="utf-8").read().splitlines()
                     if "kind=emit" in line]
            orient_seq = [line.split("orient=")[1].split()[0] for line in lines]
            if len(orient_seq) >= 2:
                break
            _selftest_pump(0.1)
        check("script.emits_in_order", orient_seq[:2] == ["left-up", "normal"], "seq=%s" % orient_seq)
        stop(svc3)
        _selftest_pump(0.2)

        bad_orient = subprocess.run([sys.executable, self_path, "--bus", "session", "--initial", "sideways"],
                                    capture_output=True, text=True, timeout=15)
        check("arg.bad_initial_rc2", bad_orient.returncode == 2, "rc=%s" % bad_orient.returncode)
        bad_script = os.path.join(tmpdir, "bad.txt")
        with open(bad_script, "w", encoding="utf-8") as fp:
            fp.write("orient=sideways\n")
        bad_seq = subprocess.run([sys.executable, self_path, "--bus", "session", "--script", bad_script],
                                 capture_output=True, text=True, timeout=15)
        check("arg.bad_script_rc2", bad_seq.returncode == 2, "rc=%s" % bad_seq.returncode)

        failed = [name for name, ok in results if not ok]
        print("selftest_checks=%d selftest_failed=%d" % (len(results), len(failed)))
        if failed:
            print("selftest_failed_names=%s" % ",".join(failed))
            print("SELFTEST=FAIL")
            return 4
        print("SELFTEST=PASS")
        return 0
    except Exception as err:  # noqa: BLE001 — selftest 里任何异常都算失败并给出行
        print("SELFTEST=FAIL")
        print("selftest_exception=%s: %s" % (type(err).__name__, err))
        return 4
    finally:
        for proc in procs:
            if proc.poll() is None:
                proc.kill()
                try:
                    proc.wait(timeout=5)
                except subprocess.TimeoutExpired:
                    pass
        shutil.rmtree(tmpdir, ignore_errors=True)


# ---------------------------------------------------------------- main

def _str2bool(text):
    low = text.strip().lower()
    if low in ("1", "true", "yes", "on"):
        return True
    if low in ("0", "false", "no", "off"):
        return False
    raise argparse.ArgumentTypeError("需要 true/false：%r" % text)


def build_parser():
    parser = argparse.ArgumentParser(
        description="net.hadess.SensorProxy D-Bus 替身（phosh !2018 夹具 L1 旋转输入）",
        epilog="退出码：0 正常；1 运行错误；2 用法/配置错；3 总线名已被占用；4 --selftest 失败")
    parser.add_argument("--bus", choices=("system", "session"), default="system",
                        help="总线类型（设备侧默认 system；--selftest 内部用 session）")
    parser.add_argument("--initial", default="normal",
                        help="初始 AccelerometerOrientation（默认 normal）")
    parser.add_argument("--script", default=None, metavar="FILE",
                        help="方向序列文件（- = stdin），行格式 orient=X[, delay_ms=N][, hold_ms=N]")
    parser.add_argument("--jitter", type=int, default=1, metavar="N",
                        help="每次发射重复 N 次（默认 1；>1 用于观察抖动/重复建议）")
    parser.add_argument("--jitter-ms", type=int, default=100, metavar="MS",
                        help="jitter 重复之间的间隔（默认 100 ms）")
    parser.add_argument("--delay-ms", type=int, default=0, metavar="MS",
                        help="每次发射前的全局延迟（默认 0；模拟方向滞后）")
    parser.add_argument("--unicast-to-claimers", nargs="?", const=True, default=True,
                        type=_str2bool, metavar="BOOL",
                        help="PropertiesChanged 只单播给 claim sender（默认开；=false 改广播便于排障）")
    parser.add_argument("--claim-delay-ms", type=int, default=120, metavar="MS",
                        help="首个 ClaimAccelerometer 在无新读数时给出首读数的兜底延迟（默认 120 ms）")
    parser.add_argument("--control-fifo", default=None, metavar="PATH",
                        help="控制 FIFO（本进程创建；设备侧默认 /tmp/sensorproxy-mock.ctl）")
    parser.add_argument("--log", default=None, metavar="PATH",
                        help="发射/领取事件日志（默认 /tmp/sensorproxy-mock.log）")
    parser.add_argument("--ready-file", default=None, metavar="PATH",
                        help="就绪标志文件（抢名+注册完成后写入）")
    parser.add_argument("--pidfile", default=None, metavar="PATH",
                        help="pid 文件（退出时删除）")
    parser.add_argument("--selftest", action="store_true",
                        help="私有总线上自检（需 dbus-run-session）")
    return parser


def main(argv=None):
    parser = build_parser()
    opts = parser.parse_args(argv)

    if opts.selftest:
        return _selftest()

    if opts.initial not in ORIENTATIONS:
        sys.stderr.write("sensorproxy-mock: --initial 只允许 %s，收到 %r\n"
                         % ("/".join(ORIENTATIONS), opts.initial))
        return 2
    if opts.jitter < 1 or opts.jitter > 100:
        sys.stderr.write("sensorproxy-mock: --jitter 需在 1..100，收到 %d\n" % opts.jitter)
        return 2
    for name in ("jitter_ms", "delay_ms", "claim_delay_ms"):
        if getattr(opts, name) < 0:
            sys.stderr.write("sensorproxy-mock: --%s 需为非负\n" % name.replace("_", "-"))
            return 2
    steps = []
    if opts.script:
        try:
            steps = load_script(opts.script)
        except (OSError, ValueError) as err:
            sys.stderr.write("sensorproxy-mock: --script 读取/解析失败：%s\n" % err)
            return 2
    if not opts.control_fifo:
        opts.control_fifo = "/tmp/sensorproxy-mock.ctl"
    if not opts.log:
        opts.log = "/tmp/sensorproxy-mock.log"
    return SensorProxyMock(opts, steps).run()


if __name__ == "__main__":
    sys.exit(main())
