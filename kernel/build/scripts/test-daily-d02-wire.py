"""H09-only client. One private virtio connection per operation; never use a network."""
import os
from pathlib import Path
import re
import socket
import subprocess as sp
import sys
import time

if (not __debug__ or not Path('/mock/dev-lease').is_file() or Path('/run').exists() or
        Path('/dev/input').exists() or Path('/in/suite').read_text().strip() != 'wire'):
    raise SystemExit('requires test-daily-d02.sh wire')

PORTS = ('surface', 'touch', 'keyboard', 'close')
TTY = Path('/tmp/vk218.log')
BID = Path('/tmp/wire-boot')
# primary rc, restore rc, ordinary reboots. A lost keyboard answer after
# successful retirement cannot be turned into a second close receipt.
RESULTS = {'ok': (0, 0, 1), 'wire-surface-nul': (65, 0, 1), 'wire-surface-short': (65, 0, 1),
           'wire-surface-lf': (65, 0, 1), 'wire-truncated': (1, 0, 1), 'wire-wrong-pin': (65, 0, 1),
           'wire-touch-drop': (255, 0, 1)}
for op in ('keyboard', 'close'):
    for error in ('short', 'lf', 'nul', 'status', 'drop'):
        RESULTS[f'wire-{op}-{error}'] = (65, 75, 0) if op == 'keyboard' else (255, 65, 0)
RESULTS.update({'wire-keyboard-status': (255, 75, 0), 'wire-keyboard-drop': (255, 75, 0),
                'wire-close-status': (255, 255, 0), 'wire-close-drop': (255, 255, 0)})
CASES = [(key, rc, 1, reboot) for key, (rc, _, reboot) in RESULTS.items()]


def receive(sock, size):
    data = bytearray()
    while len(data) < size:
        chunk = sock.recv(size - len(data))
        assert chunk, 'short response'
        data.extend(chunk)
    return bytes(data)


def exchange(case, op, path, boot, pin='-', body=b''):
    assert op in PORTS and BID.read_text() == boot
    frame = f'{case} {op} {path} {boot} {pin}\n'.encode() + body
    assert len(frame) <= 32768
    with socket.socket(socket.AF_UNIX) as sock:
        sock.settimeout(8 if op != 'close' else 4.8)
        sock.connect('/tmp/port-' + op)
        sock.sendall(len(frame).to_bytes(4, 'big') + frame)
        rc, *size = receive(sock, 5)
        size = int.from_bytes(size, 'big')
        assert size <= (32768 if op == 'touch' else 512)
        if case == f'wire-{op}-drop' or (op == 'touch' and case.startswith('wire-close-')):
            assert not rc and size
            return 255, b''  # leave before GO for the payload; guest checks EOF
        sock.sendall(b'R')
        return rc, receive(sock, size)


def operator(case, argv, state, reply):
    op, tmp, boot, pin = argv
    rc, data = exchange(case, op, tmp, boot, pin)
    if not rc:
        state['surface'] = op == 'surface'
    # Deliberately don't decode/strip or let print() supply a missing LF.
    sys.stdout.buffer.write(data)
    reply(code=rc)


def verify(key, env, calls, events, must):
    rc, cleanup, reboot = RESULTS[key]
    root = Path(env['W']) / 'round-1/candidate'
    out = Path(env['E']) / 'round-1/candidate'
    keyboard = key.startswith('wire-keyboard-') or key in ('ok', 'wire-wrong-pin')
    touch = not key.startswith('wire-surface-')
    ops = [a[0] for t, a in calls if t == 'operator']
    close = key != 'ok'
    must(ops == ['surface'] + ['keyboard'] * keyboard + ['close'] * close, 'wire-order')
    must(f'exit\t{rc}\trestore\t{cleanup}\t' in events, 'wire-first-error')
    must((root / 'surface.pending').exists() != bool(reboot), 'wire-pending')
    must((out / 'touch.tsv').exists() == keyboard and not (out / 'dpms.tsv').exists(), 'wire-results')
    must(not any(' capture ' in a[-1] for _, a in calls), 'wire-no-dpms')
    must((root / 'restore.log').exists() == bool(reboot), 'wire-guard')
    if reboot:
        must((root / 'restore.log').read_bytes().endswith(b' On 0 renderD129 913 913\nremoved\n'), 'wire-power')
    if key == 'wire-truncated':
        must(not (out / 'touch.tsv').exists() and (root / 'touch.log').stat().st_size, 'wire-touch-partial')
    if key == 'wire-touch-drop':
        must((root / 'touch.rc').read_bytes() == b'255\n' and not (root / 'touch.log').stat().st_size,
             'wire-touch-lost')
    if key.endswith('-nul'):
        _, op, _ = key.split('-')
        raw = (root / f'operator.{op}.reply').read_bytes()
        must(b'ON\x00LY' in raw, 'wire-preserve-nul')
    elif key.endswith('-short'):
        _, op, _ = key.split('-')
        raw = (root / f'operator.{op}.reply').read_bytes()
        must(raw and not raw.endswith(b'\n'), 'wire-preserve-short')
    elif key.endswith('-lf'):
        _, op, _ = key.split('-')
        must((root / f'operator.{op}.reply').read_bytes().endswith(b'\n\n'), 'wire-preserve-lf')


def check_trace(trace):
    assert not re.search('panic|Oops:|BUG:|WARNING:|Traceback', trace)
    assert trace.splitlines().count('D02_UID_GUEST_EXIT=0') == trace.splitlines().count('OFFLINE_ONLY wire complete') == 1
    ends = re.findall(r'^WIRE_END (\S+) child=(\d+) retired=([01]) denied=([45])$', trace, re.M)
    assert [k for k, *_ in ends] == list(RESULTS)
    for key, child, retired, denied in ends:
        keyboard = key.startswith('wire-keyboard-') or key in ('ok', 'wire-wrong-pin')
        assert int(child) == (0 if key == 'ok' or key.startswith('wire-keyboard-') else 65)
        assert int(retired) == 1 and int(denied) == 4 + int(not key.startswith('wire-surface-'))
        steps = re.findall(rf'^WIRE {key} (\w+) rc=(\d+) bytes=(\d+) drop=(\d)$', trace, re.M)
        touch = not key.startswith('wire-surface-')
        assert [op for op, *_ in steps] == (['surface'] + ['touch'] * touch +
                                            ['keyboard'] * keyboard + ['close'] * (key != 'ok'))
        for op, rc, length, dropped in steps:
            drop = key == f'wire-{op}-drop' or (op == 'touch' and key.startswith('wire-close-'))
            assert bool(int(dropped)) == drop
            if op == 'close' and key.startswith('wire-keyboard-'):
                assert (rc, length) == ('75', '0')
            elif op == 'keyboard' and key == 'wire-wrong-pin':
                assert (rc, length) == ('65', '0')
            elif key == f'wire-{op}-status':
                assert rc == '255' and int(length)
            else:
                assert int(rc) == 0 and int(length)
    print('OFFLINE_ONLY wire cases=', len(ends), 'retired=', sum(int(e[2]) for e in ends),
          'denied=', sum(int(e[3]) for e in ends), flush=True)


def run():
    cmd = ['qemu-system-aarch64', '-nodefaults', '-machine', 'virt,acpi=off', '-cpu', 'cortex-a72',
           '-m', '1536', '-smp', '4', '-kernel', '/in/Image', '-initrd', '/in/wire.gz', '-no-reboot',
           '-nic', 'none', '-display', 'none', '-monitor', 'none', '-serial', 'file:' + str(TTY),
           '-device', 'virtio-rng-device', '-device', 'virtio-serial-device',
           '-append', 'console=ttyAMA0,115200 loglevel=4 panic=-1 d02_uid_guest']
    for n, op in enumerate(PORTS, 1):
        cmd += ['-chardev', f'socket,id={op},path=/tmp/port-{op},server=on,wait=off',
                '-device', f'virtserialport,chardev={op},nr={n},name={op}']
    with sp.Popen(cmd, stdin=sp.DEVNULL) as guest:
        try:
            end = time.monotonic() + 30
            while True:
                trace = TTY.read_text(errors='replace') if TTY.exists() else ''
                match = re.search(r'^WIRE_READY ([0-9a-f-]{36})$', trace, re.M)
                if match:
                    break
                assert guest.poll() is None and time.monotonic() < end, 'guest startup'
                time.sleep(.05)
            BID.write_text(match[1])
            sp.run(['python3', '-IB', '/in/mock.py'], check=True, timeout=300)
            assert exchange('finish', 'surface', '-', match[1]) == (0, b'end\n')
            assert guest.wait(timeout=8) == 0
        finally:
            if guest.poll() is None:
                guest.kill()
                guest.wait()
            trace = TTY.read_text(errors='replace') if TTY.exists() else ''
            print(trace[-7500:], flush=True)
    check_trace(trace)


if __name__ == '__main__':
    run()
