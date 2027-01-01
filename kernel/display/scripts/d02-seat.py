#!/usr/bin/env python3
"""Device-side seat rehearsal. Runs beside the guard in the private H09 fixture only.

The controller owns the GTK child's stdin. No PID from a file, remote writes to
session settings, or second capture. The only host decision is the pin returned
by the independent touch consumer. The channel is simulated, not a device API.
"""
from decimal import Decimal
import fcntl
import hashlib
import os
from pathlib import Path
import re
import runpy
import secrets
import subprocess as sp
import sys
import time

if (os.environ.get('XDG_RUNTIME_DIR') != '/tmp/d02' or Path('/run').exists() or
        Path('/dev/input').exists() or not Path('/mock/dev-lease').is_file() or
        Path('/in/suite').read_text().strip() != 'seat'):
    raise SystemExit('private H09 seat only')

TOUCH = runpy.run_path('/test/d02-touch.py')
UI = runpy.run_path('/test/d02-surface.py')
require = TOUCH['require']
CUES = ['cue-' + t for t in TOUCH['TARGETS']] + ['rest']
TAIL = ['entry', 'shown', 'echo', 'cleared', 'empty-hidden', 'closed']


def publish(name, body):
    part = Path(name + '.part')
    with part.open('x') as out:
        out.write(body + '\n')
    Path(name).hardlink_to(part)
    part.unlink()


def events(tag):
    rows = []
    for line in Path('ui').read_text().splitlines():
        marker, current, action, when = line.split()
        require(marker == 'OFFLINE_ONLY' and tag == current and when.isdecimal(), 'ui identity')
        rows.append((action, Decimal(when) / 10**9))
    return rows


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


def supervise(root, tag, identity, observer, ui):
    def send(op):
        ui.stdin.write(f'{tag} {op}\n'.encode())
        ui.stdin.flush()

    def wait(predicate, deadline):
        while True:
            require(not Path('close').exists(), 'cancelled')
            require(time.monotonic() < deadline and ui.poll() is None, 'child or deadline')
            value = predicate()
            if value:
                return value
            time.sleep(.025)

    wait(lambda: events(tag), time.monotonic() + 8)
    require([a for a, _ in events(tag)] == ['ready'] and not observer.check(True), 'not ready')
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
        rows = events(tag)
        require([a for a, _ in rows] == ['ready', *CUES], 'incomplete prompts')
        pin = Path('verified').read_text()
        prefix = f'{tag} {identity} '
        require(pin.startswith(prefix) and re.fullmatch('[a-f0-9]{64}\n', pin[len(prefix):]), 'wrong window')
        fcntl.flock(with_guard, fcntl.LOCK_EX | fcntl.LOCK_NB)
        activate(root, identity, first, rows[1:], pin[len(prefix):-1])
        require(not observer.check(True) and not Path('close').exists(), 'keyboard cancelled')
        send('verified')
        end = time.monotonic() + 145
        while ui.poll() is None:
            require(not Path('close').exists() and time.monotonic() < end, 'keyboard cancelled')
            time.sleep(.05)
        require(ui.returncode == 0 and [a for a, _ in events(tag)] == ['ready', *CUES, *TAIL], 'keyboard')
    finally:
        os.close(with_guard)


def main():
    os.umask(0o077)
    path, uts, boot, dsi = sys.argv[1:]
    root = Path(path)
    require(re.fullmatch(r'/tmp/d02-dpms\.[A-Za-z0-9]{10}', path) and root.resolve() == root and
            Path.cwd() == Path('/tmp/d02') / root.name and (root / 'light.done').read_bytes() == b'0\n'
            and (root / 'light.origin').read_text().split()[:3] == [uts, boot, dsi]
            and not any((root / n).exists() for n in ('touch.log', 'touch.done', 'dpms')), 'wrong window')
    identity = ' '.join(sys.argv[1:])
    tag = secrets.token_hex(16)
    observer = UI['Session']()
    require(not observer.check(False), 'busy')
    success = False
    with open('ui', 'xb') as log, sp.Popen(['python3', '-IB', '/test/d02-surface.py', tag], stdin=sp.PIPE,
                                           stdout=log) as ui:
        try:
            supervise(root, tag, identity, observer, ui)
            success = True
        except (ValueError, OSError, UI['Stop']) as exc:
            print('stop:', exc, flush=True)
        finally:
            # Even if the SSH caller disappeared, EOF requests a normal GTK teardown.
            # No final marker on a stuck child, failed release or changed bus owner.
            ui.stdin.close()
            try:
                ui.wait(timeout=3)
            except sp.TimeoutExpired:
                ui.kill()
                raise
    actions = [a for a, _ in events(tag)]
    if 'release-failed' in actions:
        print('unconfirmed release', flush=True)
        return 75
    require(success or (ui.returncode == 65 and actions and actions[-1].startswith('stop-')), 'unconfirmed exit')
    require(not observer.check(False), 'unconfirmed restoration')
    publish('final', f'{tag} {identity} ' + ('ok' if success else 'stopped'))
    return 0 if success else 65


if __name__ == '__main__':
    sys.exit(main())
