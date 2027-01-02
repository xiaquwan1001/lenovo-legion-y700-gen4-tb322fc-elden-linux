#!/usr/bin/env python3
"""Diskless vk218 fixture: a separate virtio connection for each H09 request."""
import fcntl
import hashlib
import os
from pathlib import Path
import re
import runpy
import socket
import stat
import subprocess as sp
import time

if not __debug__ or 'd02_uid_guest' not in Path('/proc/cmdline').read_text().split():
    raise SystemExit('diskless D02 guest only')

uid = runpy.run_path('/test/uid.py')
seat = runpy.run_path('/test/d02-seat.py')
fixture = runpy.run_path('/test/test-d02-touch.py')
UID, GID = uid['UID'], uid['GID']
CONTROL, RUNTIME = seat['CONTROL'], seat['RUNTIME']
BOOT = Path('/proc/sys/kernel/random/boot_id').read_text().strip()
UTS = os.uname().release
PORTS = dict(surface=3, touch=4, keyboard=5, close=6)


def receive(fd, size):
    data = bytearray()
    while len(data) < size:
        chunk = os.read(fd, size - len(data))
        assert chunk, 'short request'
        data.extend(chunk)
    return bytes(data)


def send(fd, data):
    while data:
        n = os.write(fd, data)
        assert n > 0
        data = data[n:]


def request():
    end = time.monotonic() + 40
    while time.monotonic() < end:
        for op, fd in PORTS.items():
            os.set_blocking(fd, False)
            try:
                first = os.read(fd, 4)
            except BlockingIOError:
                continue
            if first:
                os.set_blocking(fd, True)
                size = int.from_bytes(first + receive(fd, 4 - len(first)), 'big')
                assert 0 < size <= 32768
                header, body = receive(fd, size).split(b'\n', 1)
                name, verb, path, boot, pin = header.decode('ascii').split(' ')
                assert op == verb and boot == BOOT and re.fullmatch('[a-z-]+', name)
                return name, op, path, pin, body
        time.sleep(.005)
    raise TimeoutError('no request')


def reply(name, op, rc, raw):
    # A length is not a receipt. On a deliberate disconnect the client
    # closes before the payload, and the guest must observe EOF, not an ACK.
    fd = PORTS[op]
    send(fd, bytes([rc]) + len(raw).to_bytes(4, 'big'))
    ack = os.read(fd, 1)
    if ack:
        assert ack == b'R'
        send(fd, raw)
        assert os.read(fd, 1) == b''
    print(f'WIRE {name} {op} rc={rc} bytes={len(raw)} drop={int(not ack)}', flush=True)


def capture(root, binding, ui, proc, packet):
    # The SPI adapter is still synthetic and runs in bwrap. Verify the
    # exact fixture independently, allowing only its tmpfs inode cookie.
    head, data = packet.split(b'\n', 1)
    data, tail = data.rsplit(b'SHA256 ', 1)
    cookie = data.splitlines()[0].split()[5]
    assert re.fullmatch(rb'\d+:\d+', cookie)
    node = fixture['NODE'].replace('6:44', cookie.decode())
    expected = (f'BEFORE 176 1900000000.000000000 {node}\n' + fixture['trace']()
                + f'AFTER 296 1900000120.000000000 {node}\nEND 124\n').encode()
    assert head == f'D02T1 {binding}'.encode() and data == expected
    assert tail == hashlib.sha256(data).hexdigest().encode() + b'\n'
    lock = os.open(root, os.O_RDONLY)
    try:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        log = root / 'touch.log'
        log.write_bytes(data.split(b'Event: time', 1)[0])
        uid['wait'](proc, lambda: ' rest ' in ui.read_text())
        log.write_bytes(data)
        (root / 'touch.done').write_text('0\n')
    finally:
        os.close(lock)


def exercise(name, path):
    assert re.fullmatch(r'/tmp/d02-dpms\.[a-zA-Z0-9]{10}', path)
    root = Path(path)
    folder = CONTROL / root.name
    folder.mkdir(mode=0o700)
    root.mkdir(mode=0o700)
    args = [path, UTS, BOOT, 'card1-DSI-1']
    binding = ' '.join(args)
    (root / 'light.done').write_text('0\n')
    (root / 'light.origin').write_text(' '.join(args[1:]) + ' backlight renderD129 913 4:2\n')
    plan = uid['PLAN']
    plan.write_text(('observer-lost' if name == 'wire-blind' else 'ok') + ' ' + path)
    plan.chmod(0o644)
    audit = RUNTIME / 'audit'
    audit.unlink(missing_ok=True)
    with (folder / 'diag').open('xb') as out:
        proc = sp.Popen([*uid['PY'], '/test/d02-seat.py', str(UID), str(GID), *args], cwd=folder,
                        stdin=sp.DEVNULL, stdout=out, stderr=sp.STDOUT, start_new_session=True,
                        env={'D02_PARENT': 'must-not-pass'})
    ready = folder / 'ready'
    uid['wait'](proc, ready.exists)
    prefix = ready.read_bytes().removesuffix(b'\n').decode()
    assert re.fullmatch('[0-9a-f]{32} ' + re.escape(binding), prefix)
    received = set()
    pin = start = None
    op, value, body = 'surface', '-', b''
    while True:
        assert op not in received and (op == 'touch') == bool(body)
        received.add(op)
        result = 0
        if op == 'touch':
            assert value == '-' and received == {'surface', 'touch'}
            capture(root, binding, folder / 'ui', proc, body)
            raw = body[:-1] if name == 'wire-truncated' else body
        else:
            if op == 'surface':
                msg = 'blank-unlocked portrait idle-inhibited'
            elif op == 'keyboard':
                assert 'touch' in received and re.fullmatch('[0-9a-f]{64}', value)
                pin = '0' * 64 if name == 'wire-wrong-pin' else value
                seat['publish'](str(folder / 'verified'), f'{prefix} {pin}')
                result = proc.wait(timeout=8)
                msg = 'gestures-ended osk-shown echo cleared hidden surface-closed idle-restored'
                if not result:
                    seat['retire'](folder, prefix, pin=pin)
            else:
                assert op == 'close' and value == '-'
                start = time.monotonic_ns()
                msg = 'surface-closed idle-restored'
                if not folder.exists():
                    result = 75  # already retired; never reconstruct or clean twice
                else:
                    seat['publish'](str(folder / 'close'), f'{prefix} {start}')
                    if proc.wait(timeout=3.9) != 65:
                        result = 75
                    else:
                        seat['retire'](folder, prefix, pin=pin, close=start)
            raw = f'OFFLINE_ONLY {path} {BOOT} {value} {msg}\n'.encode() if not result else b''
            if name == f'wire-{op}-nul':
                raw = raw.replace(b'ONLY', b'ON\x00LY')
            elif name == f'wire-{op}-lf':
                raw += b'\n'
            elif name == f'wire-{op}-short':
                raw = raw[:-1]
            elif name == f'wire-{op}-status':
                result = 255
        reply(name, op, result, raw)
        if op == 'close' or (op == 'keyboard' and name == 'ok'):
            break
        other, op, tmp, value, body = request()
        assert other == name and tmp == path
    checks = audit.read_text().splitlines()
    assert checks[:4] == [f'observer {UID} {GID} denied=2', 'initial', f'ui {UID} {GID} denied=2', 'ready']
    assert checks.count('raw-denied') == int('touch' in received) and checks[-1] == 'restored'
    assert checks.count('keyboard') == int('keyboard' in received and name != 'wire-wrong-pin')
    assert folder.exists() == (name == 'wire-blind')
    if folder.exists():
        assert 'unconfirmed: observer reply' in (folder / 'diag').read_text() and not (folder / 'final').exists()
    print(f'WIRE_END {name} child={proc.returncode} retired={int(not folder.exists())} '
          f'denied={4 + checks.count("raw-denied")}', flush=True)


def main():
    assert not os.geteuid() and UTS == Path('/in/uts').read_text()
    assert all(stat.S_ISCHR(os.fstat(fd).st_mode) for fd in PORTS.values())
    os.umask(0o077)
    CONTROL.mkdir(mode=0o700)
    RUNTIME.mkdir(mode=0o700)
    os.chown(RUNTIME, UID, GID)
    with socket.socket(socket.AF_UNIX) as bus, socket.socket(socket.AF_UNIX) as display:
        for sock, node in ((bus, 'bus'), (display, 'inner')):
            sock.bind(str(RUNTIME / node))
            os.chown(RUNTIME / node, UID, GID)
        print('WIRE_READY', BOOT, flush=True)
        while True:
            name, op, path, pin, body = request()
            assert op == 'surface' and pin == '-' and not body
            if name == 'finish':
                reply(name, op, 0, b'end\n')
                break
            exercise(name, path)
    print('OFFLINE_ONLY wire complete', flush=True)


if __name__ == '__main__':
    main()
