#!/usr/bin/env python3
"""Compile and observe ONE arm. No desktop fallback, service activation or retries."""
from contextlib import contextmanager
import os
from pathlib import Path
import platform
import re
import resource
import runpy
import secrets
import select
import shlex
import shutil
import signal
import subprocess as sp
import sys
import tempfile
import time

HERE = Path(__file__).resolve().parent
BUS = '''<busconfig>
 <type>session</type><listen>{}</listen><auth>EXTERNAL</auth>
 <policy context="default"><allow own="*"/><allow send_destination="*"/>
 <allow receive_sender="*"/></policy>
</busconfig>'''


class Rejected(RuntimeError):
    """Only fixed messages and sanitized fields; never exception or command text."""


def require(ok, message):
    if not ok:
        raise Rejected(message)


# Do not copy even identifier-shaped strings from an assertion. File, function
# and domain must match a known tuple. Discard paths, line numbers and operands.
SITES = {
    ('Gtk', 'gtkwindow.c'): ('gtk_window_present', 'gtk_window_present_with_time',
                            'gtk_window_realize', 'gtk_window_map', 'gtk_window_show',
                            'gtk_window_close', 'gtk_window_destroy'),
    ('Gtk', 'gtkwidget.c'): ('gtk_widget_realize', 'gtk_widget_unrealize', 'gtk_widget_map',
                            'gtk_widget_unmap', 'gtk_widget_show', 'gtk_widget_set_visible'),
    ('GLib', 'gmain.c'): ('g_main_context_dispatch', 'g_main_loop_run', 'g_source_remove'),
    ('GLib-GObject', 'gobject.c'): ('g_object_ref', 'g_object_unref', 'g_object_ref_sink'),
}
ERROR = re.compile(rb'(?:Bail out! )?(Gtk|GLib|GLib-GObject):ERROR:'
                   rb'(?:[A-Za-z0-9_.+/-]*/)?([a-z]+\.c):[0-9]{1,7}:([a-z0-9_]+): '
                   rb'(assertion failed: \([ -~]+\)|code should not be reached)')
CRITICAL = re.compile(rb'(?:\((?:probe|process):[0-9]+\): )?(Gtk|GLib|GLib-GObject)-CRITICAL'
                      rb'(?: \*\*: [0-9]{2}:[0-9]{2}:[0-9]{2}\.[0-9]{3})?: '
                      rb"([a-z0-9_]+): assertion '[ -~]+' failed")


def classify(line):
    if len(line) > 512:
        return None
    error = ERROR.fullmatch(line)
    critical = CRITICAL.fullmatch(line)
    if not error and not critical:
        return None
    for (domain, source), functions in SITES.items():
        for function in functions:
            if error and error.group(1, 2, 3) == (domain.encode(), source.encode(), function.encode()):
                kind = 'assert' if error[4].startswith(b'assertion') else 'unreachable'
                return f'{domain}:{source}:{function}:{kind}'
            if critical and critical.group(1, 2) == (domain.encode(), function.encode()):
                return f'{domain}:-:{function}:precondition'
    return None


def diagnosis(data, clipped=False):
    if not data:
        return 'none'
    # A cut through a longer line must not turn it into an allowed assertion.
    if clipped:
        data = data.rpartition(b'\n')[0]
    first = None
    unknown = 0
    for line in data.split(b'\n'):
        if line in (b'', b'**'):
            continue
        site = classify(line)
        if not site:
            unknown += 1
        elif first is None:
            first = site
    if not first:
        return 'unknown'
    return first + (f'+unknown:{unknown}' if unknown else '')


# GLib can also write "Bail out!" to stdout. Preserve complete C records up to
# the first foreign/partial line, including unexpected states and event order.
EVENT = re.compile(
    rb'[0-9]{2} [0-9]{1,8} r[012] (?:end requests=[0-9]{1,2} weak-window=[01] weak-parent=[01] '
    rb'weak-child=[01] total=[0-9]{1,2}|(?:realize|map|unmap|unrealize|destroy|present|close|'
    rb'close-request|returned|settled|tail|teardown|release) same=[01] requests=[0-9]{1,2}'
    rb'(?: hide=[01] visible=[01] mapped=[01] realized=[01] surface=(?:-1|[01]) top=[0-9]{1,2}'
    rb' total=[0-9]{1,2} parent=[0-9]{1,2} transient=[01] child=[01] child-vmr=[01]{3})?)\n')


def split_stream(data, arm):
    header = f'arm={arm} gtk=4.22.4 display=X11 bus=connected clock=us\n'.encode()
    if not data.startswith(header):
        return b'', data
    pos = len(header)
    while match := EVENT.match(data, pos):
        pos = match.end()
    return data[:pos], data[pos:]


class Stream:
    """Drain both pipes even after the retained prefix fills. No raw log files."""
    LIMIT = 16384

    def __init__(self):
        self.data = b''
        self.size = 0

    def add(self, chunk):
        self.size += len(chunk)
        self.data += chunk[:self.LIMIT - len(self.data)]

    @property
    def clipped(self):
        return self.size > len(self.data)

    def complete(self):
        require(not self.clipped, 'server output over limit')
        return self.data


def absent(path):
    try:
        path.lstat()
    except FileNotFoundError:
        return True
    except OSError:
        pass  # Inaccessible is not absent.
    return False


class Window:
    def __init__(self):
        self.pipes = {}
        self.cleanup = {}
        self.counts = {}
        self.endpoints = ()
        self.events = b''
        self.probe = 'probe not-started'

    def pump(self, timeout):
        for pipe in select.select(list(self.pipes), [], [], timeout)[0]:
            chunk = os.read(pipe.fileno(), 65536)
            if chunk:
                self.pipes[pipe].add(chunk)
            else:
                del self.pipes[pipe]
                pipe.close()

    def wait(self, condition, timeout):
        deadline = time.monotonic() + timeout
        while not condition():
            left = deadline - time.monotonic()
            if left <= 0:
                return False
            self.pump(min(0.02, left))
        return True

    def ready(self, proc, condition):
        require(self.wait(lambda: proc.poll() is not None or condition(), 5) and proc.poll() is None,
                'private server not ready')
        while select.select(list(self.pipes), [], [], 0)[0]:
            self.pump(0)
            for stream in self.pipes.values():
                stream.complete()

    @contextmanager
    def child(self, name, argv, env, **opts):
        proc = sp.Popen(argv, cwd=env['HOME'], env=env, start_new_session=True,
                        stdin=sp.DEVNULL, stdout=sp.PIPE, stderr=sp.PIPE, **opts)
        out, err = Stream(), Stream()
        self.pipes[proc.stdout], self.pipes[proc.stderr] = out, err
        try:
            yield proc, out, err
        finally:
            # Never replace a probe failure with a secondary shutdown exception.
            issues = []
            try:
                if name != 'probe':
                    if proc.poll() is not None:
                        issues.append('early-exit')
                    else:
                        proc.terminate()
                        if not self.wait(lambda: proc.poll() is not None, 3):
                            issues.append('term-timeout')
                        elif proc.returncode not in (0, -signal.SIGTERM):
                            issues.append('bad-exit')
            except Exception:
                issues.append('term-error')
            try:
                if proc.poll() is None:
                    proc.kill()
                proc.wait(timeout=2)
            except Exception:
                issues.append('reap-error')
            try:
                os.killpg(proc.pid, 0)
            except ProcessLookupError:
                pass
            except Exception:
                issues.append('group-unknown')
            else:
                issues.append('group-remains')
            try:
                if not self.wait(lambda: proc.stdout.closed and proc.stderr.closed, 1):
                    issues.append('pipe-timeout')
            except Exception:
                issues.append('pipe-error')
            for pipe in (proc.stdout, proc.stderr):
                self.pipes.pop(pipe, None)
                try:
                    pipe.close()
                except OSError:
                    issues.append('close-error')
            # Recheck after EOF on the failure path too. No success counts
            # from a service that emitted unexpected output during shutdown.
            try:
                if name == 'Xvfb':
                    require(not out.size, 'unexpected Xvfb output')
                    self.counts[name] = xkb_warnings(err.complete())
                elif name == 'dbus-daemon':
                    out.complete()
                    self.counts[name] = bus_info(err.complete())
            except Rejected:
                issues.append('diagnostics')
            self.cleanup[name] = ','.join(issues) or 'ok'

    def run_probe(self, arm, argv, env, timeout=12):
        self.probe = 'probe start-error'
        with self.child('probe', argv, env) as (proc, out, err):
            self.probe = 'probe read-error'
            finished = self.wait(lambda: proc.poll() is not None and proc.stdout.closed
                                 and proc.stderr.closed, timeout)
        self.events, extra = split_stream(out.data, arm)
        self.probe = (f'probe rc={proc.returncode} timeout={int(not finished)} stderr_bytes={err.size}'
                      f' stderr_diag={diagnosis(err.data, err.clipped)} stdout_bytes={out.size}'
                      f' stdout_extra={diagnosis(extra, out.clipped)}'
                      f' clipped={int(out.clipped or err.clipped)}')
        require(finished, 'probe-timeout')
        require(proc.returncode == 0, 'probe-exit')
        require(not err.size, 'probe-stderr')
        require(not extra and not out.clipped, 'probe-stdout')


def xkb_warnings(log):
    # Only X11 keycode clipping and missing key names (no keyboard input here).
    if not log:
        return 0, 0
    require(re.fullmatch(rb'The XKEYBOARD keymap compiler \(xkbcomp\) reports:\n'
                         rb'(?:>\s+Warning:\s+Unsupported maximum keycode [0-9]+, clipping\.\n'
                         rb'>\s+X11 cannot support keycodes above 255\.\n)?'
                         rb'(?:>\s+Warning:\s+Could not resolve keysym [A-Za-z0-9_]+\n)*'
                         rb'Errors from xkbcomp are not fatal to the X server\n', log),
            'unexpected Xvfb diagnostics')
    return log.count(b'clipping.'), log.count(b'Could not resolve keysym')


def bus_info(log):
    if not log:
        return 0
    require(re.fullmatch(rb'dbus-daemon\[\d+\]: (?:\[session uid=\d+ pid=\d+(?: pidfd=\d+)?\] )?'
                         rb'AppArmor D-Bus mediation is enabled\n', log), 'unexpected bus diagnostics')
    return 1


def observe(window, root, arm):
    def run(*args, data=b''):
        result = sp.run(args, cwd=root, env=env, input=data, capture_output=True, timeout=20)
        require(not result.returncode and not result.stderr, f'{args[0]} failed or emitted diagnostics')
        return result.stdout

    require(re.fullmatch(r'[a-zA-Z0-9/_.-]+', str(root)) and len(str(root)) < 100,
            'private Unix socket path invalid or too long')
    auth = root / 'Xauthority'
    auth.touch(exist_ok=False)
    bus = 'unix:path=' + str(root / 'bus')
    (root / 'bus.conf').write_text(BUS.format(bus), encoding='ascii')
    env = dict(PATH='/usr/bin:/bin', LC_ALL='C.UTF-8', HOME=str(root), TMPDIR=str(root),
               XDG_RUNTIME_DIR=str(root), DBUS_SESSION_BUS_ADDRESS=bus, DBUS_SYSTEM_BUS_ADDRESS=bus,
               XAUTHORITY=str(auth), GTK_A11Y='none', NO_AT_BRIDGE='1', GDK_BACKEND='x11',
               GSK_RENDERER='cairo', GDK_DISABLE='gl,vulkan', LIBGL_ALWAYS_SOFTWARE='1',
               GIO_USE_VFS='local', GSETTINGS_BACKEND='memory', G_DEBUG='fatal-warnings')
    flags = shlex.split(run('pkg-config', '--cflags', '--libs', 'gtk4').decode('ascii'))
    run('cc', '-std=c11', '-Wall', '-Wextra', '-Werror', str(HERE / 'probe.c'), '-o', 'probe', *flags)

    number = 1000 + secrets.randbelow(8000)
    display = f':{number}'
    lock, sock = Path(f'/tmp/.X{number}-lock'), Path(f'/tmp/.X11-unix/X{number}')
    require(absent(lock) and absent(sock), 'display in use')
    window.endpoints = lock, sock
    run('xauth', 'source', '-', data=f'add {display} . {secrets.token_hex(16)}\n'.encode())
    require(auth.stat().st_size, 'missing private Xauthority')
    args = ['Xvfb', display, '-screen', '0', '800x600x24', '-nolisten', 'tcp', '-noreset', '-auth', str(auth)]
    # Xserver(1): inherited SIG_IGN asks for SIGUSR1 on readiness.
    online = []
    signal.signal(signal.SIGUSR1, lambda *_: online.append(True))
    with window.child('Xvfb', args, env,
                      preexec_fn=lambda: signal.signal(signal.SIGUSR1, signal.SIG_IGN)) as (x, xout, xlog):
        window.ready(x, lambda: online)
        require(x.poll() is None and sock.is_socket() and int(lock.read_text()) == x.pid,
                'Xvfb display/owner mismatch')
        require(not xout.size, 'unexpected Xvfb output')
        xkb_warnings(xlog.complete())
        env['DISPLAY'] = display
        args = ['dbus-daemon', '--nofork', f'--config-file={root / "bus.conf"}', '--print-address=1']
        with window.child('dbus-daemon', args, env) as (d, address, bus_log):
            window.ready(d, lambda: address.complete().endswith(b'\n'))
            require((root / 'bus').is_socket() and address.complete().startswith(bus.encode() + b','),
                    'bus address mismatch')
            bus_info(bus_log.complete())
            window.run_probe(arm, ['./probe', arm], env)


def execute(arm, observer, base):
    window = Window()
    root = None
    first = None
    try:
        root = Path(tempfile.mkdtemp(prefix='.run-', dir=base))
        observer(window, root, arm)
    except Rejected as exc:
        first = str(exc)
    except sp.TimeoutExpired:
        first = 'setup timeout'
    except (Exception, KeyboardInterrupt):
        first = 'runner error'
    finally:
        for key, path in zip(('lock', 'socket'), window.endpoints):
            window.cleanup[key] = 'ok' if absent(path) else 'not-absent'
        if root is not None:
            try:
                shutil.rmtree(root)
                window.cleanup['directory'] = 'ok' if absent(root) else 'not-absent'
            except Exception:
                window.cleanup['directory'] = 'remove-error'

    # Always check the probe's events, even if later service diagnostics
    # prevented count collection. A format-only suffix is never publishable.
    tail = None
    if not first:
        info = window.counts.get('dbus-daemon', 0)
        clipped, missing = window.counts.get('Xvfb', (0, 0))
        suffix = (f'probe_rc=0 stderr=0 bus_info={info} xkb_clipped={clipped} xkb_missing={missing}'
                  ' servers_reaped=2 cleanup=1\n')
        try:
            check = runpy.run_path(str(HERE / 'check.py'))['check']
            check(window.events + suffix.encode('ascii'), arm)
        except Exception:
            first = 'receipt rejected'
        else:
            if window.counts.keys() == {'Xvfb', 'dbus-daemon'}:
                tail = suffix
    keys = ('probe', 'dbus-daemon', 'Xvfb', 'lock', 'socket', 'directory')
    for name in keys:
        if window.cleanup.get(name) != 'ok':
            first = first or f'cleanup:{name}'
    if tail is None:
        first = first or 'missing server counts'
    sys.stdout.write(window.events.decode('ascii'))
    if first:
        print(f'first={first}; {window.probe}', file=sys.stderr)
        print('cleanup ' + ' '.join(f'{k}={window.cleanup.get(k, "unverified")}' for k in keys),
              file=sys.stderr)
        return 1
    sys.stdout.write(tail)
    return 0


if __name__ == '__main__':
    if len(sys.argv) != 2 or sys.argv[1] not in ('default', 'hide'):
        sys.exit('usage: run.py default|hide')
    if platform.system() != 'Linux' or platform.machine() != 'x86_64' or os.getuid() == 0:
        sys.exit('requires unprivileged Linux x86_64')
    os.umask(0o077)
    resource.setrlimit(resource.RLIMIT_CORE, (0, 0))
    sys.exit(execute(sys.argv[1], observe, HERE))
