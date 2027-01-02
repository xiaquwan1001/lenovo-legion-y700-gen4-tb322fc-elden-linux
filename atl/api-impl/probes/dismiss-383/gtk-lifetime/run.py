#!/usr/bin/env python3
"""Compile and observe ONE arm. No desktop fallback, service activation or retries."""
from contextlib import contextmanager
import os
from pathlib import Path
import platform
import re
import resource
import secrets
import shlex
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


def require(ok, message):
    if not ok:
        raise RuntimeError(message)


def ready(proc, condition):
    deadline = time.monotonic() + 5
    while not condition():
        require(proc.poll() is None and time.monotonic() < deadline, 'private server not ready')
        time.sleep(0.02)


@contextmanager
def server(name, args, env, **opts):
    root = Path(env['HOME'])
    with (root / (name + '.out')).open('xb') as out, (root / (name + '.err')).open('xb') as err:
        proc = sp.Popen([name, *args], cwd=root, env=env, start_new_session=True,
                        stdin=sp.DEVNULL, stdout=out, stderr=err, **opts)
        try:
            yield proc
        finally:
            require(proc.poll() is None, name + ' exited early')
            proc.terminate()
            try:
                rc = proc.wait(timeout=3)
            except sp.TimeoutExpired:
                proc.kill()
                proc.wait(timeout=2)
                raise
            require(rc in (0, -signal.SIGTERM), name + ' shutdown failed')
            try:
                os.killpg(proc.pid, 0)
            except ProcessLookupError:
                pass
            else:
                raise RuntimeError(name + ' process group still present')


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


def observe(root, arm):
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
    require(not os.path.lexists(lock) and not os.path.lexists(sock), 'display in use')
    run('xauth', 'source', '-', data=f'add {display} . {secrets.token_hex(16)}\n'.encode())
    require(auth.stat().st_size, 'missing private Xauthority')
    args = [display, '-screen', '0', '800x600x24', '-nolisten', 'tcp', '-noreset', '-auth', str(auth)]
    # Xserver(1): inherited SIG_IGN asks for SIGUSR1 on readiness.
    online = []
    signal.signal(signal.SIGUSR1, lambda *_: online.append(True))
    with server('Xvfb', args, env, preexec_fn=lambda: signal.signal(signal.SIGUSR1, signal.SIG_IGN)) as x:
        ready(x, lambda: online)
        require(x.poll() is None and sock.is_socket() and int(lock.read_text()) == x.pid,
                'Xvfb display/owner mismatch')
        xlog = root / 'Xvfb.err'
        xkb_warnings(xlog.read_bytes())
        env['DISPLAY'] = display
        args = ['--nofork', f'--config-file={root / "bus.conf"}', '--print-address=1']
        with server('dbus-daemon', args, env) as d:
            address = root / 'dbus-daemon.out'
            ready(d, lambda: address.read_bytes().endswith(b'\n'))
            require((root / 'bus').is_socket() and address.read_text().startswith(bus + ','),
                    'bus address mismatch')
            bus_log = root / 'dbus-daemon.err'
            bus_info(bus_log.read_bytes())
            # Preserve the unfiltered, address-free C stream even if the run fails.
            result = sp.run(['./probe', arm], cwd=root, env=env, stdin=sp.DEVNULL,
                            stderr=sp.PIPE, timeout=12)
            require(not result.returncode and not result.stderr,
                    f'probe rc={result.returncode} stderr_bytes={len(result.stderr)}')
    require(not os.path.lexists(lock) and not os.path.lexists(sock), 'Xvfb endpoint remains')
    require(not (root / 'Xvfb.out').stat().st_size, 'unexpected Xvfb output')
    return bus_info(bus_log.read_bytes()), *xkb_warnings(xlog.read_bytes())


if __name__ == '__main__':
    if len(sys.argv) != 2 or sys.argv[1] not in ('default', 'hide'):
        sys.exit('usage: run.py default|hide')
    require(platform.system() == 'Linux' and platform.machine() == 'x86_64' and os.getuid() != 0,
            'requires unprivileged Linux x86_64')
    os.umask(0o077)
    resource.setrlimit(resource.RLIMIT_CORE, (0, 0))
    with tempfile.TemporaryDirectory(prefix='.run-', dir=HERE) as path:
        info, clipped, missing = observe(Path(path), sys.argv[1])
    require(not os.path.lexists(path), 'private directory remains')
    print(f'probe_rc=0 stderr=0 bus_info={info} xkb_clipped={clipped} xkb_missing={missing}'
          ' servers_reaped=2 cleanup=1')
