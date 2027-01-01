#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Private A4.C receipts. No SSH, fastboot or block-device access here."""
import contextlib
import hashlib
import io
import json
from pathlib import Path
import re
import subprocess
import sys
import time
import uuid

import h2_ufs_healthy as h
from h2_ufs_bundle import need, pinned, sha

HERE, V2, UTS = h.HERE, h.V2, h.UTS
PROD = h.C1['PROD']
SIZE = 125829120
NS = 1_000_000_000


def storage():
    # A4.0 is pinned by both A4.1 and A4.6. Do not source the whole old
    # runner: it has a different UTS, a boot path and its own reboot command.
    name = 'kernel/usb/scripts/hs-mux-h2-ufs-late.sh'
    text = pinned(h.ROOT / name, h.A4['PINS'][name]).decode()
    return text[text.index('write_guard() {'):text.index('ram_gate() {')]


def digest(path, size=None, prefix=b''):
    need(path.is_file() and not path.is_symlink() and
         (size is None or path.stat().st_size == size), 'missing or wrong-size private input')
    with path.open('rb') as f:
        f.seek(len(prefix))
        result = hashlib.sha256(prefix)
        for block in iter(lambda: f.read(1 << 20), b''):
            result.update(block)
    return result.hexdigest()


def identity(value):
    need(str(uuid.UUID(value)) == value and uuid.UUID(value).int, 'invalid ID')
    return value


def inputs(d):
    need(d.name in ('C0', 'C1') and not d.is_symlink() and not (d / 'STOP.txt').exists(), 'round')
    files, excluded = h.inputs()
    boot = files[V2['boot']] if d.name == 'C0' else V2['candidate']
    return files, excluded, boot


def probe(d, name, ram, port):
    # Validate every stage *before* proceeding, including the actual high
    # notification, independent witness, trace counters and devnum continuity.
    with contextlib.redirect_stdout(io.StringIO()):
        prev = None
        numbers = set()
        for gen, label in enumerate(h.C1['ROUNDS']):
            first, last, script, records = h.C1['probe_receipts'](d / label, gen, ram, UTS, port)
            need(script == digest(HERE / 'hs-mux-h2-ufs-healthy-device.sh'), 'probe source')
            need((prev is None or prev == first) and last not in numbers, 'enumeration')
            numbers.add(last)
            prev = last
            if label == name:
                return records
    raise ValueError('unknown probe')


def baseline(d, pre, token, port, nic):
    files, excluded, _ = inputs(d)
    need(identity(pre) != identity(token) and not {pre, token}.intersection(excluded), 'preflight IDs')
    h.production(d, 'pre', pre)
    if d.name == 'C1':
        old = h.review(d.parent / 'C0', 'C0', files)
        need(old[0][2] == pre and token not in old[0] and set(old[0]).isdisjoint(excluded), 'C0 chain')
        need(old[1][-3:] == (nic, port, digest(HERE / 'hs-mux-h2-ufs-healthy-device.sh')) and
             old[1][2:4] == (digest(d / 'sampler'), digest(d / 'drain')), 'C0 probes or link')


def prior(d, pre, ram, token, port):
    files, excluded, _ = inputs(d)
    ids = {identity(x) for x in (pre, ram, token)}
    need(len(ids) == 3 and ids.isdisjoint(excluded), 'historical or repeated ID')
    cmd = (d / 'ram-cmdline.txt').read_text()
    prefix = h.A4['CMD'] + (' ' + h.A4['IGNORE'] if d.name == 'C1' else '')
    tail = cmd[len(prefix):]
    need(cmd.startswith(prefix) and 'androidboot.slot_suffix=' not in tail and
         re.fullmatch(r'(?: +(?:androidboot|msm_drm|hqsysfs|ufsffu)\.[\w.]+=[^\s]+)+\n', tail),
         'effective RAM cmdline')
    if d.name == 'C1':
        old = d.parent / 'C0'
        a = h.review(old, 'C0', files)
        need(pre == a[0][2] and ids.intersection(a[0]) == {pre}, 'C0 chain')
        need((tail, port, digest(d / 'sampler'), digest(d / 'drain')) == a[1][:4], 'C0 inputs')


def receive_go(d, ram, token, stream, clock=time.monotonic_ns):
    # Stamp the first complete line, NOT EOF/SSH exit. Keep bad/extra bytes.
    first = stream.readline()
    ack = clock()
    (d / 'go.txt').write_bytes(first)
    (d / 'go.ns').write_text(f'{ack}\n')
    extra = stream.read()
    if extra:
        with (d / 'go.txt').open('ab') as f:
            f.write(extra)
    need(first == f'GO {ram} {token} wlan0\n'.encode() and not extra, 'absent/duplicate/stale GO')


def timing(d, ram, token, prod):
    start, ack, end = (int((d / (k + '.ns')).read_text()) for k in ('request', 'go', 'return'))
    need(0 < start < ack < end <= start + 190 * NS, 'request deadline or clock order')
    return (f'ram={ram} challenge={token} prod={prod} request_ns={start} '
            f'go_ns={ack} return_ns={end}\n')


def backup(d, pre, token, serial):
    plan = (d / 'rollback.txt').read_text().splitlines()
    device = sha(serial.encode())
    need(plan[0] == f'# prod={PROD} slot=_b boot={pre} serial_sha256={device} challenge={token}',
         'foreign plan')
    match = re.fullmatch(r'# /dev/sda([1-9]\d*) \d+:\d+ \1 \d+ 125829120 /dev/sda (\d+) 4096', plan[2])
    need(match and int(match[2]) % 4096 == 0, 'geometry')
    original = d / 'part.backup.img'
    with original.open('rb') as f:
        need(f.read(4096) == (d / 'sector').read_bytes(), 'wrong original sector')
    fields = {'full': ('part.backup.img', SIZE), 'sector': ('sector', 4096),
              'primary': ('gpt0-primary.bin', 6 * 4096), 'secondary': ('gpt0-backup.bin', 5 * 4096),
              'helper': ('guard.sh', None)}
    hashes = {k: digest(d / name, size) for k, (name, size) in fields.items()}
    need([line for line in plan if not line.startswith('#')] ==
         [f'{hashes[k]}  {name}' for k, (name, _) in fields.items()], 'backup hashes')
    need((d / 'guard.sh').read_text() == storage().split("<<'GUARD'\n")[1].split('\nGUARD\n')[0] + '\n',
         'storage helper')
    # Recheck CRC, GUID, geometry and both partition arrays with the same
    # pinned verifier. Neither the recovery plan nor export is executable.
    body = storage().split("<<'PY'\n", 1)[1].split('\nPY\n', 1)[0]
    guids = subprocess.check_output([sys.executable, '-I', '-c', body, d, plan[2][2:]], text=True)
    need(plan[3] == '# ' + guids.strip(), 'GPT identity')
    del hashes['helper']
    result = dict(hashes, pre=pre, challenge=token, device=device, geometry=sha(plan[2].encode()),
                  target='sda:pstoredump:0:125829120:4096', plan=digest(d / 'rollback.txt'))
    if d.name == 'C1':
        old = h.A4['load'](d.parent / 'C0/control.json')['backup']
        need(all(old[k] == result[k] for k in (*hashes, 'device', 'geometry', 'target')) and
             old['plan'] != result['plan'], 'changed baseline')
    return result


def assemble(d, serial):
    files, excluded, boot = inputs(d)
    need(d.is_dir() and all(not p.is_symlink() and (p.is_file() or p.is_dir()) for p in d.rglob('*')),
         'unsafe private evidence')
    pre, prod = (h.C1['gate'](d, k) for k in ('pre', 'restored'))
    ram = h.A3['one'](r'^boot_id=(\S+)$', (d / 'ram.txt').read_text(), 'ram')
    token = identity((d / 'challenge.txt').read_text().strip())
    need(prod not in excluded, 'historical production boot')
    h.production(d, 'final', prod)
    port = (d / 'port.txt').read_text().strip()
    prior(d, pre, ram, token, port)
    probe(d, 'high1', ram, port)
    need((d / 'timing.txt').read_text() == timing(d, ram, token, prod), 'independent host times')
    need((d / 'input.txt').read_text() == f'{UTS} {boot} {V2["image"]} {V2["manifest"]}\n', 'bundle')
    need((d / 'qemu.txt').read_text().splitlines().count('== FULL-CHAIN PASS (4/4)') == 1, 'QEMU')
    saved = backup(d, pre, token, serial)
    full = saved['full']
    arm, line = ((d / (k + '.bin')).read_bytes() for k in ('arm', 'line'))
    need(len(arm) == len(line) == 512, 'frame size')
    need((d / 'arm.receipt').read_text() == f'{ram} {token} {sha(arm)}\n' and
         (d / 'request-status.txt').read_text() == 'ssh=0 go=0\n', 'device receipt / request status')
    post_arm = digest(d / 'part.backup.img', SIZE, arm)
    need((d / 'post-arm.txt').read_text() == f'{post_arm}  -\n', 'post-ARM partition')
    current = digest(d / 'part.backup.img', SIZE, line)
    need((d / 'restore.txt').read_text() == f'pre_restore_expected={current}\nreadback={full} expected={full}\n',
         'full restore receipt')
    need((d / 'result.txt').read_text() == f'reboot_rc=0 verify_rc=0 arm={sha(arm)} line={sha(line)}\n',
         'reboot / frame verification')
    events = [f'BACKUP {pre} {token} {saved["plan"]}', f'ARM {ram} {token} {sha(arm)}',
              f'GO {ram} {token} wlan0', f'AUTO {prod}', f'LINE {ram} {token} {sha(line)}',
              f'RESTORE {prod} {full}']
    return dict(label=d.name, uts=UTS, image=V2['image'], manifest=V2['manifest'], boot=boot,
                pre=pre, ram=ram, prod=prod, challenge=token, host_port=port, backup=saved,
                wiring='port0:device:sink:480 port1:absent gpio29:low wlan0',
                restore=dict(prod=prod, plan=saved['plan'], readback=full, bytes=SIZE, method='sector-fsync'),
                sampler=digest(d / 'sampler'), drain=digest(d / 'drain'), arm=arm.hex(), line=line.hex(),
                events=events)


def close_round(d, serial, *, release=False):
    row = assemble(d, serial)
    files, excluded, _ = inputs(d)
    if release:
        need(h.A4['load'](d / 'control.json') == row, 'changed in-lease receipts')
    else:
        with (d / 'control.json').open('x') as f:
            json.dump(row, f, indent=2)
    current = h._review(d, d.name, files, released=False)
    if d.name == 'C1':
        h.A4['compare'](h.review(d.parent / 'C0', 'C0', files), current, excluded)
    if release:
        # dev-lease status includes external bridge flocks and recovery pins.
        # Never emit a release assertion from inside the critical command.
        status = json.loads(subprocess.check_output(['dev-lease', 'status', '-s', serial, '--json']))
        need(status['free'] == 1 and not status['leases'] and not status['queue'], 'lease/bridge busy')
        with (d / 'window.txt').open('a') as f:
            f.write(f'RELEASE boot={row["prod"]} bridge=free lease=free\n')
        h.review(d, d.name, files)
        if d.name == 'C1':
            h.pair(d.parent)


def main(args):
    mode, path, *rest = args
    d = Path(path)
    if mode == 'storage':
        sys.stdout.write(storage())
    elif mode == 'pins':
        files, _, boot = inputs(d)
        print(UTS, boot, V2['image'], V2['manifest'])
        for key in ('h2.sha256', 'h2_blk_late.ko', V2['tar'], 'readback/ramdisk'):
            print(files[key])
    elif mode == 'probe':
        print(*probe(d, *rest), sep='\n')
    elif mode == 'baseline':
        baseline(d, *rest)
    elif mode == 'prior':
        prior(d, *rest)
    elif mode == 'backup':
        backup(d, *rest)
    elif mode == 'go':
        receive_go(d, *rest, sys.stdin.buffer)
    elif mode == 'timing':
        print(timing(d, *rest), end='')
    elif mode in ('close', 'release'):
        close_round(d, *rest, release=mode == 'release')
    else:
        raise ValueError('unknown receipt operation')


if __name__ == '__main__':
    try:
        main(sys.argv[1:])
    except (OSError, ValueError, KeyError, TypeError, AttributeError, IndexError, StopIteration,
            subprocess.CalledProcessError) as exc:
        sys.exit('VETO: incomplete or conflicting UFS2 evidence (' + type(exc).__name__ + ')')
