#!/usr/bin/env python3
"""Private H09 / QEMU rehearsal only. The guard's peer does not join the desktop.

Keep raw events, consumer pins and the control directory on the capture side.
Only two pipes to the GTK window and a separate observer socket cross the uid
boundary. Neither the desktop nor synthetic evidence can sign a device run.
"""
from contextlib import contextmanager
from decimal import Decimal
import fcntl
import hashlib
import os
from pathlib import Path
import re
import runpy
import secrets
import socket
import stat
import subprocess as sp
import sys
import time

if Path('/run').exists() or Path('/dev/input').exists() or not Path('/in/suite').is_file():
    raise SystemExit('private H09 seat only')
suite = Path('/in/suite').read_text().strip()
if os.geteuid() == 0:
    if suite != 'seat-uid' or 'd02_uid_guest' not in Path('/proc/cmdline').read_text().split():
        raise SystemExit('guest only')
elif suite != 'seat' or not Path('/mock/dev-lease').is_file():
    raise SystemExit('private H09 seat only')

TOUCH = runpy.run_path('/test/d02-touch.py')
RUNTIME = Path('/tmp/d02')
CONTROL = Path('/tmp/d02-control')
require = TOUCH['require']
CUES = ['cue-' + t for t in TOUCH['TARGETS']] + ['rest']
TAIL = ['entry', 'shown', 'echo', 'cleared', 'empty-hidden', 'closed']


def publish(name, body):
    part = Path(name + '.part')
    with part.open('x') as out:
        out.write(body + '\n')
    Path(name).hardlink_to(part)
    part.unlink()


def directory(path, uid):
    st = path.lstat()
    require(st.st_uid == uid and st.st_mode == (stat.S_IFDIR | 0o700), 'private directory')
    return st.st_dev, st.st_ino


def endpoints(uid):
    result = [directory(RUNTIME, uid)]
    for name in ('bus', 'inner'):
        st = (RUNTIME / name).lstat()
        require(stat.S_ISSOCK(st.st_mode) and st.st_uid == uid, 'session socket')
        result.append((st.st_dev, st.st_ino))
    return result


def finish(proc):
    if proc.stdin:
        proc.stdin.close()
    try:
        proc.wait(timeout=3)
    except sp.TimeoutExpired:
        proc.kill()
        raise ValueError('unconfirmed child exit')


@contextmanager
def child(ids, args, reader, writer):
    uid, gid = ids
    require(uid > 0 and gid > 0, 'session uid')
    if os.geteuid() == 0:  # QEMU only; bwrap rehearses the protocol at one uid.
        creds = dict(user=uid, group=gid, extra_groups=[])
    else:
        require(ids == (os.geteuid(), os.getegid()), 'fixture uid')
        creds = {}
    env = dict(PATH='/usr/bin', LANG='C.UTF-8', HOME=str(RUNTIME), XDG_RUNTIME_DIR=str(RUNTIME),
               DBUS_SESSION_BUS_ADDRESS='unix:path=/tmp/d02/bus', WAYLAND_DISPLAY='inner',
               GDK_BACKEND='wayland', GSK_RENDERER='cairo', GIO_USE_VFS='local', GTK_A11Y='none',
               GSETTINGS_BACKEND='keyfile')
    # No inherited cwd, lock, SSH, staging path or lease variables. stderr
    # shares the bounded reply channel: unexpected diagnostics fail closed.
    with sp.Popen(['/usr/bin/python3', '-IB', '/test/d02-surface.py', *args], **creds, env=env,
                  cwd=RUNTIME, stdin=reader, stdout=writer, stderr=sp.STDOUT, close_fds=True) as proc:
        try:
            yield proc
        finally:
            if proc.returncode is None:
                finish(proc)


class SessionLost(Exception):
    """A later plausible readback cannot restore a broken witness chain."""


@contextmanager
def monitor(ids):
    # The same second desktop process must witness all four checks and
    # acknowledge restoration *after* the GTK process has exited.
    bound = endpoints(ids[0])
    owners = None
    local, peer = socket.socketpair(type=socket.SOCK_SEQPACKET)
    with local, peer, child(ids, ['--observe'], peer, peer) as proc:
        peer.close()
        local.settimeout(3)

        def check(phase):
            nonlocal owners
            try:
                require(endpoints(ids[0]) == bound, 'changed session')
                nonce = secrets.token_hex(16)
                local.sendall(f'{nonce} {phase}\n'.encode())
                match = re.fullmatch(rb'([a-f0-9]{32}) ((?::[0-9]+[.][0-9]+ ){2}:[0-9]+[.][0-9]+)\n',
                                     local.recv(129))
                require(match and match[1].decode() == nonce and len(match[0]) <= 128, 'observer reply')
                require(owners is None or owners == match[2], 'changed owners')
                owners = match[2]
            except (ValueError, OSError) as exc:
                raise SessionLost(str(exc)) from exc
            return owners.decode().split()

        try:
            yield check
        finally:
            local.shutdown(socket.SHUT_WR)
        finish(proc)
        require(proc.returncode == 0 and local.recv(1) == b'', 'observer exit')


class Events:
    """Accept only complete, bounded protocol records. Only the broker writes the log."""
    def __init__(self, ui, tag, log):
        self.ui, self.tag, self.log = ui, tag, log
        self.rows, self.partial = [], b''
        self.expected = ['ready']
        os.set_blocking(ui.stdout.fileno(), False)

    def allow(self, actions):
        self.read()
        require(not self.partial and [a for a, _ in self.rows] == self.expected, 'premature ui event')
        self.expected.extend(actions)

    def read(self):
        require(self.partial is not None, 'invalid ui stream')
        try:
            return self.drain()
        except (OSError, ValueError):
            self.partial = None
            raise

    def drain(self):
        while True:
            chunk = self.ui.stdout.read(2048)
            if chunk is None:
                require(self.ui.returncode is None, 'unclosed output')
                break
            if not chunk:
                require(not self.partial, 'short ui event')
                break
            *lines, self.partial = (self.partial + chunk).split(b'\n')
            require(len(self.partial) < 128, 'long ui event')
            for line in lines:
                parts = re.fullmatch(rb'OFFLINE_ONLY ([a-f0-9]{32}) ([a-zA-Z-]{1,32}) ([0-9]{1,20})', line)
                require(parts and parts[1].decode() == self.tag and len(self.rows) < 21, 'ui identity')
                action = parts[2].decode()
                n = len(self.rows)
                previous = self.rows[-1][0] if n else ''
                require(not previous.startswith('stop-') and previous != 'closed' and
                        ((n < len(self.expected) and action == self.expected[n] and previous != 'release-failed')
                         or (action == 'release-failed' and previous != 'release-failed')
                         or action.startswith('stop-')), 'ui order')
                self.rows.append((action, Decimal(parts[3].decode()) / 10**9))
                self.log.write(line + b'\n')
        return self.rows


def live(root):
    path = root / 'touch.log'
    if not path.exists():
        return None
    require(not path.is_symlink() and path.is_file(), 'log type')
    with path.open('rb') as reader:
        st = os.fstat(reader.fileno())
        prefix = reader.read(8193)
    require(st.st_nlink == 1 and len(prefix) <= 8192, 'log prefix')
    if b'Testing ... (interrupt to exit)\n' not in prefix:
        return None
    TOUCH['live_header'](prefix)
    return st.st_dev, st.st_ino, prefix


def activate(root, identity, first, cues, pin):
    log = root / 'touch.log'
    require((root / 'touch.done').read_bytes() == b'0\n' and log.stat().st_size <= 8 * 1024**2,
            'capture incomplete')
    with log.open('rb') as reader:
        st = os.fstat(reader.fileno())
        data = reader.read(8 * 1024**2 + 1)
    require(not log.is_symlink() and st.st_nlink == 1 and (st.st_dev, st.st_ino) == first[:2]
            and len(data) <= 8 * 1024**2 and data.startswith(first[2]), 'changed stream')
    header = f'D02T1 {identity}\n'.encode()
    receipt = header + data + b'SHA256 ' + hashlib.sha256(data).hexdigest().encode() + b'\n'
    require(pin == hashlib.sha256(receipt).hexdigest(), 'wrong consumer pin')
    TOUCH['cue_intervals'](data, [stamp for _, stamp in cues])


def supervise(root, tag, identity, check, ui, events):
    def send(op):
        events.allow(CUES if op == 'begin' else TAIL)
        ui.stdin.write(f'{tag} {op}\n'.encode())
        ui.stdin.flush()

    def wait(predicate, deadline):
        while True:
            require(not Path('close').exists(), 'cancelled')
            require(time.monotonic() < deadline and ui.poll() is None, 'child or deadline')
            events.read()
            value = predicate()
            if value:
                return value
            time.sleep(.025)

    wait(lambda: events.rows, time.monotonic() + 8)
    require([a for a, _ in events.rows] == ['ready'], 'not ready')
    check('ready')
    publish('ready', f'{tag} {identity}')
    with_guard = os.open(root, os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW)
    try:
        done = root / 'touch.done'

        def header():
            require(not done.exists(), 'reader stopped')
            return live(root)

        first = wait(header, time.monotonic() + 20)
        # A completed or replayed header must not produce even the first cue.
        try:
            fcntl.flock(with_guard, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            pass
        else:
            raise ValueError('no active capture lock')
        require(header() == first, 'not quiet')
        send('begin')
        deadline = time.monotonic() + 190

        def verified():
            if done.exists():
                require(done.read_bytes() == b'0\n', 'reader failed')
            return Path('verified').exists()

        wait(verified, deadline)
        rows = events.read()
        require([a for a, _ in rows] == ['ready', *CUES], 'incomplete prompts')
        pin = Path('verified').read_text()
        prefix = f'{tag} {identity} '
        require(pin.startswith(prefix) and re.fullmatch('[a-f0-9]{64}\n', pin[len(prefix):]), 'wrong window')
        fcntl.flock(with_guard, fcntl.LOCK_EX | fcntl.LOCK_NB)
        activate(root, identity, first, rows[1:], pin[len(prefix):-1])
        check('keyboard')
        require(not Path('close').exists(), 'keyboard cancelled')
        send('verified')
        end = time.monotonic() + 145
        while ui.poll() is None:
            require(not Path('close').exists() and time.monotonic() < end, 'keyboard cancelled')
            events.read()
            time.sleep(.05)
        require(ui.returncode == 0 and [a for a, _ in events.read()] == ['ready', *CUES, *TAIL], 'keyboard')
    finally:
        os.close(with_guard)


def main():
    os.umask(0o077)
    uid, gid, path, uts, boot, dsi = sys.argv[1:]
    ids = int(uid), int(gid)
    root = Path(path)
    require(re.fullmatch(r'/tmp/d02-dpms\.[A-Za-z0-9]{10}', path) and root.resolve() == root and
            Path.cwd() == CONTROL / root.name, 'wrong path')
    for folder in (CONTROL, Path.cwd(), root):
        directory(folder, os.geteuid())
    require((root / 'light.done').read_bytes() == b'0\n'
            and (root / 'light.origin').read_text().split()[:3] == [uts, boot, dsi]
            and not any((root / n).exists() for n in ('touch.log', 'touch.done', 'dpms')), 'wrong window')
    identity = ' '.join(sys.argv[3:])
    tag = secrets.token_hex(16)
    success = False
    with monitor(ids) as check, open('ui', 'xb', buffering=0) as log:
        owners = check('initial')
        with child(ids, [tag, *owners], sp.PIPE, sp.PIPE) as ui:
            events = Events(ui, tag, log)
            try:
                supervise(root, tag, identity, check, ui, events)
                success = True
            except (ValueError, OSError) as exc:
                print('stop:', exc, flush=True)
            finally:
                # Closing the only writer also handles local cancellation.
                finish(ui)
                actions = [a for a, _ in events.read()]
        if 'release-failed' in actions:
            print('unconfirmed release', flush=True)
            return 75
        require(success or (ui.returncode == 65 and Path('ready').is_file() and actions
                            and actions[-1].startswith('stop-')), 'unconfirmed exit')
        check('restored')
    publish('final', f'{tag} {identity} ' + ('ok' if success else 'stopped'))
    return 0 if success else 65


if __name__ == '__main__':
    try:
        sys.exit(main())
    except (SessionLost, ValueError, OSError) as exc:
        print('unconfirmed:', exc, flush=True)
        sys.exit(75)
