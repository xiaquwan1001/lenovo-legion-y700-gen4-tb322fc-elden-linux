#!/usr/bin/env python3
"""Two-uid guest fixture for test-d02-seat-qemu.py; no device or GUI mode."""
import os
from pathlib import Path
import sys

if (not __debug__ or not Path('/in/suite').is_file() or Path('/in/suite').read_text().strip() != 'seat-uid'
        or 'd02_uid_guest' not in Path('/proc/cmdline').read_text().split()):
    raise SystemExit('diskless D02 guest only')

import fcntl
import hashlib
import runpy
import socket
import stat
import subprocess as sp
import time

UID, GID = 1001, 1002
RUNTIME = Path('/tmp/d02')
CONTROL = Path('/tmp/d02-control')
OWNERS = ':1.4 :1.4 :1.7'
PLAN = Path('/in/case')
PY = ['/usr/bin/python3', '-IB']
# Seconds asleep in the UI on EOF, in the last observer check and after
# replying. No individual delay exceeds the old per-operation 3 s limit.
DELAYS = {'slow-read': (2.55, 2.55, 0), 'slow-exit': (1.1, 1.1, 2.2),
          'within': (.8, .7, .5), 'mid-check': (1.9, 0, 0), 'local': (0, 2.2, 2.2)}
CANCEL = {'cancel', 'stuck', 'bus-error', 'wrong-close', 'expired-close', 'future-close'} | (DELAYS.keys() - {'local'})


def denied(item):
    try:
        item.read_bytes()
    except PermissionError:
        return
    raise AssertionError('read capture/control as session user')


def desktop():
    name, path = PLAN.read_text().split()
    ui_delay, read_delay, exit_delay = DELAYS.get(name, (0, 0, 0))
    observer = sys.argv[1:] == ['--observe']
    assert os.getresuid() == (UID,) * 3 and os.getresgid() == (GID,) * 3 and not os.getgroups()
    assert Path.cwd() == RUNTIME and 'D02_PARENT' not in os.environ
    assert all(not fd.exists() or int(fd.name) <= 2 for fd in Path('/proc/self/fd').iterdir())
    expected = stat.S_ISSOCK if observer else stat.S_ISFIFO
    assert all(expected(os.fstat(fd).st_mode) for fd in range(3))
    # The old single-process approach would need both. Check DAC, not just mode bits.
    denied(Path(path) / 'light.origin')
    denied(CONTROL / Path(path).name / 'ui')
    with open('audit', 'a') as log:
        print('observer' if observer else 'ui', UID, GID, 'denied=2', file=log)
    if observer:
        while request := os.read(0, 129):
            nonce, phase = request.decode().split()
            with open('audit', 'a') as log:
                print(phase, file=log)
            if phase == 'keyboard' and name == 'mid-check':
                time.sleep(2.4)
            if phase == 'restored':
                if name == 'observer-lost':
                    return 1
                time.sleep(read_delay)
            if phase == 'keyboard' and name == 'old-reply':
                nonce = previous
            previous = nonce
            changed = phase == 'keyboard' and name == 'owners'
            print(nonce, ':1.8 :1.8 :1.7' if changed else OWNERS, flush=True)
            if phase == 'restored':
                if name == 'post-error':
                    return 1
                time.sleep(exit_delay)
        return 0

    tag = sys.argv[1]
    assert ' '.join(sys.argv[2:]) == OWNERS

    def send(action, ns=1900000000000000000):
        print('OFFLINE_ONLY', tag, action, ns, flush=True)

    if name == 'short':
        os.write(1, b'OFFLINE_ONLY ' + tag.encode())
        return 65
    if name == 'long':
        os.write(1, b'x' * 260)
        return 65
    if name == 'premature':
        os.write(1, (f'OFFLINE_ONLY {tag} ready 1\nOFFLINE_ONLY {tag} cue-TL 2\n').encode())
        return 65
    if name == 'no-ready':
        send('stop-busy')
        return 65
    send('ready')
    if sys.stdin.readline() != tag + ' begin\n':
        send('stop-eof')
        return 65
    denied(Path(path) / 'touch.log')
    with open('audit', 'a') as log:
        print('raw-denied', file=log)
    for label, tenth in zip(('TL', 'TR', 'BR', 'BL', 'C') * 2 + ('DUAL', 'SWIPE', 'rest'),
                            (*range(1, 22, 2), 25, 32), strict=True):
        send('rest' if label == 'rest' else 'cue-' + label, 1900000000000000000 + tenth * 10**8)
    if sys.stdin.readline() != tag + ' verified\n':
        time.sleep(10 if name == 'stuck' else ui_delay)
        # Reproduce an unrelated UI failure racing a valid close request.
        send('stop-bus' if name == 'bus-error' else 'stop-eof')
        return 65
    for action in ('entry', 'shown', 'echo', 'cleared', 'empty-hidden', 'closed'):
        send(action, 1900000121000000000)
    return 0


def wait(proc, ready):
    deadline = time.monotonic() + 14
    while not ready():
        if proc.poll() is not None or time.monotonic() >= deadline:
            raise RuntimeError('missing event')
        time.sleep(.01)


def exercise(n, name, expected, reason, data, uts, boot):
    root = Path(f'/tmp/d02-dpms.{n:010}')
    folder = CONTROL / root.name
    root.mkdir(mode=0o700)
    folder.mkdir(mode=0o700)
    (folder / 'diag').touch(mode=0o600)
    identity = [str(root), uts, boot, 'card1-DSI-1']
    (root / 'light.done').write_text('0\n')
    (root / 'light.origin').write_text(' '.join(identity[1:]) + ' backlight renderD129 913 4:2\n')
    PLAN.write_text(f'{name} {root}')
    PLAN.chmod(0o644)
    audit = RUNTIME / 'audit'
    audit.unlink(missing_ok=True)
    owner = UID + (name == 'wrong-uid')
    if name == 'public':
        root.chmod(0o755)
    sockets = []

    def bind(kind):
        sock = socket.socket(socket.AF_UNIX)
        sockets.append(sock)
        path = RUNTIME / kind
        path.unlink(missing_ok=True)
        sock.bind(str(path))
        os.chown(path, 0 if name == 'wrong-socket' else UID, GID)

    bind('bus')
    bind('inner')
    fault = name.startswith('exit-')
    script = ['/test/test-d02-seat-exit.py', name] if fault else ['/test/d02-seat.py']
    cmd = [*PY, *script, str(owner), str(GID), *identity]
    startup = name in ('public', 'wrong-uid', 'wrong-socket', 'short', 'long', 'premature', 'no-ready')
    ui = folder / 'ui'
    close = pin = None
    with sp.Popen(cmd, cwd=folder, env={'D02_PARENT': 'must-not-pass'}, stdin=sp.DEVNULL,
                  stdout=sp.PIPE, stderr=sp.STDOUT, text=True) as proc:
        try:
            if not startup:
                ready = folder / 'ready'
                wait(proc, ready.exists)
                tag, binding = ready.read_text().rstrip().split(' ', 1)
                assert len(tag) == 32 and binding == ' '.join(identity)
                log = root / 'touch.log'
                lock = os.open(root, os.O_RDONLY)
                try:
                    fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
                    log.write_bytes(data.split(b'Event: time', 1)[0])
                    wait(proc, lambda: ' rest ' in ui.read_text())
                    if name == 'replace':
                        log.rename(root / 'old')
                    log.write_bytes(data)
                    (root / 'touch.done').write_text('0\n')
                finally:
                    os.close(lock)
                if name == 'socket-drift':
                    bind('inner')
                if name not in CANCEL or name == 'mid-check':
                    receipt = (f'D02T1 {binding}\n'.encode() + data + b'SHA256 '
                               + hashlib.sha256(data).hexdigest().encode() + b'\n')
                    pin = '0' * 64 if name == 'pin' else hashlib.sha256(receipt).hexdigest()
                    (folder / 'part').write_text(f'{tag} {binding} {pin}\n')
                    (folder / 'part').rename(folder / 'verified')
                if name in CANCEL:
                    if name == 'mid-check':
                        wait(proc, lambda: 'keyboard' in audit.read_text().splitlines())
                    close = time.monotonic_ns()
                    stamp = close + {'expired-close': -6, 'future-close': 6}.get(name, 0) * 10**9
                    issuer = 'wrong' if name == 'wrong-close' else tag
                    (folder / 'part').write_text(f'{issuer} {binding} {stamp}\n')
                    (folder / 'part').rename(folder / 'close')
            rc = proc.wait(timeout=10)
            if close is not None:
                elapsed = (time.monotonic_ns() - close) / 1e9
        except Exception:
            proc.kill()
            print('D02_UID', name, proc.communicate()[0][-500:], flush=True)
            raise
        finally:
            for sock in sockets:
                sock.close()
        diag = proc.stdout.read()
    final = folder / 'final'
    if close is not None:
        print(f'D02_CLOSE {name} elapsed={elapsed:.3f} rc={rc} final={int(final.exists())}', flush=True)
        assert elapsed < 5 and (not final.exists() or elapsed < 4), (name, elapsed, diag)
    assert rc == expected and reason in diag and (expected or not diag), (name, rc, diag)
    exited = folder / 'exited'
    assert exited.exists() == (rc in (0, 65)) and not (folder / 'exited.part').exists(), (name, diag)
    assert final.exists() == (exited.exists() or fault), (name, diag)
    if exited.exists():
        assert exited.read_bytes() == f'{tag} {binding} {rc}\n'.encode()
    if final.exists():
        verdict = 'ok' if not rc or fault else 'stopped'
        assert final.read_text() == f'{tag} {binding} {verdict}\n'
    if fault:
        assert f'after final: {name} expected 0' in diag, diag
    entries = ui.read_text() if ui.exists() else ''
    assert (' entry ' in entries) == (fault or name in ('ok', 'post-error', 'observer-lost', 'local')), name
    checks = audit.read_text().splitlines() if audit.exists() else []
    if name in ('public', 'wrong-uid', 'wrong-socket'):
        assert not checks
    else:
        assert checks[:3] == [f'observer {UID} {GID} denied=2', 'initial', f'ui {UID} {GID} denied=2']
        assert checks.count('raw-denied') == int(not startup), (name, checks)
        if fault or name in ('ok', 'local'):
            assert checks[3:] == ['ready', 'raw-denied', 'keyboard', 'restored'] and ' closed ' in entries
        if name in ('within', 'slow-read', 'slow-exit'):
            assert checks[3:] == ['ready', 'raw-denied', 'restored'] and ' stop-eof ' in entries
        if name in ('wrong-close', 'expired-close', 'future-close'):
            assert checks[3:] == ['ready', 'raw-denied'] and ' stop-eof ' in entries
        if name == 'bus-error':
            assert checks[3:] == ['ready', 'raw-denied'] and ' stop-bus ' in entries and 'cancelled' in diag
        if name == 'mid-check':
            assert checks[3:] == ['ready', 'raw-denied', 'keyboard'] and 'keyboard cancelled' in diag, diag
    saw_final, saw_exit = final.exists(), exited.exists()
    if saw_exit or fault:
        retire = runpy.run_path('/test/d02-seat.py')['retire']
        prefix = f'{tag} {binding}'
        if not fault and rc == 65 and close is None:
            close = time.monotonic_ns()
            (folder / 'close').write_text(f'{prefix} {close}\n')
        if fault:
            try:
                retire(folder, prefix, pin=pin)
            except ValueError as exc:
                assert str(exc) == 'control leftovers' and final.exists()
            else:
                raise AssertionError('retired without controller exit')
        else:
            rows = retire(folder, prefix, pin=pin, close=close)
            assert rows['ui'].decode() == entries and not folder.exists()
    count = 2 * sum('denied=' in s for s in checks) + checks.count('raw-denied')
    print(f'D02_UID {name} rc={rc} denied={count} '
          f'entry={int(" entry " in entries)} final={int(saw_final)} exited={int(saw_exit)} retired={int(not folder.exists())} '
          f'{reason or "ok"}', flush=True)


def guest():
    uts = Path('/in/uts').read_text()
    assert not os.geteuid() and os.uname().release == uts and sys.version_info >= (3, 14)
    os.umask(0o077)
    boot = Path('/proc/sys/kernel/random/boot_id').read_text().strip()
    CONTROL.mkdir(mode=0o700)
    RUNTIME.mkdir(mode=0o700)
    os.chown(RUNTIME, UID, GID)
    test = runpy.run_path('/test/test-d02-touch.py')
    data = (f"BEFORE 176 1900000000.000000000 {test['NODE']}\n" + test['trace']() +
            f"AFTER 296 1900000120.000000000 {test['NODE']}\nEND 124\n").encode()
    cases = [('ok', 0, ''), ('public', 75, 'private directory'), ('wrong-uid', 75, 'private directory'),
             ('wrong-socket', 75, 'session socket'), ('short', 75, 'short ui event'),
             ('long', 75, 'long ui event'), ('premature', 75, 'ui order'), ('pin', 65, 'wrong consumer pin'),
             ('no-ready', 75, 'unconfirmed exit'), ('replace', 65, 'changed stream'), ('cancel', 65, 'cancelled'),
             ('stuck', 75, 'unconfirmed child exit'), ('owners', 75, 'changed owners'),
             ('socket-drift', 75, 'changed session'), ('old-reply', 75, 'observer reply'),
             ('observer-lost', 75, 'observer reply'), ('post-error', 75, 'observer exit'),
             ('slow-read', 75, 'close deadline'), ('slow-exit', 75, 'close deadline'),
             ('within', 65, 'cancelled'), ('mid-check', 75, 'close deadline'), ('local', 75, 'close deadline'),
             ('wrong-close', 75, 'close identity'), ('expired-close', 75, 'close time'),
             ('future-close', 75, 'close time'), ('bus-error', 75, 'unconfirmed exit'),
             ('exit-error', 75, 'controller exit 77'), ('exit-signal', 75, 'controller exit -9'),
             ('exit-mismatch', 75, 'controller verdict'), ('exit-delay', 75, 'close deadline')]
    print('D02_UID', uts, 'uid=0', f'children={UID}:{GID}', 'cases=', len(cases), flush=True)
    for n, case in enumerate(cases):
        exercise(n, *case, data, uts, boot)
    print('OFFLINE_ONLY seat-uid complete', flush=True)


if __name__ == '__main__':
    if Path(__file__).name == 'uid.py':
        guest()
    else:
        sys.exit(desktop())
