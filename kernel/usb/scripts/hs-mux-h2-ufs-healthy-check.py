#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Private A4.C receipts. No SSH, fastboot or block-device access here."""
import contextlib
import hashlib
import io
import json
from pathlib import Path
import re
from string import Template
import subprocess
import sys
import time
import uuid

import h2_ufs_healthy as h
import h2_ufs_inspection as inspection
from h2_ufs_bundle import need, pinned, sha

HERE, V2, UTS = h.HERE, h.V2, h.UTS
PROD = h.C1['PROD']
SIZE = 125829120
NS = 1_000_000_000
# Both --prepare runs and an independent rebuild; not learned from the round.
OBSERVERS = {'sampler': '0357203c22b2ce4cb4509a311cacade0ca65bd327ef713fb21997734da4efac9',
             'drain': '411aac5774d4ea61ae03fa7139506741427b2026709b9c0974aab155afa2a1a6'}
# Sorted A1 device-userspace.txt body: 4 package versions, 12 hashes, 4 unit properties.
USERSPACE = '90372de51d1aab3924fac2c5b097b4f339ccb7db5f2e598ce347d307f8681d62'


def observers(d):
    for name, expected in OBSERVERS.items():
        pinned(d / name, expected)
    for name, expected in h.A4['PINS'].items():
        if name.startswith('forensic/scripts/') or name.endswith(('h2-ufs-late-verify.py',
                'h2_ufs_late_frame.py', 'hs-mux-h2-shutdown-trace.c')):
            pinned(h.ROOT / name, expected)
    pinned(HERE / 'hs-mux-h2-c1-userspace.sh', 'ba2319798d3e221ec871a773d70083c667c79aea121d8b214dab81d6641d0554')
    pinned(HERE / 'hs-mux-h2-ufs-healthy-trace.sh', 'f90d2a5c44585c7466e0442b6d4f8a870aebb67ea7c77a61a83f27ee6d24bfaf')


def qemu(d):
    lines = (d / 'qemu.txt').read_text().splitlines()
    verdicts = [s for s in lines if s.startswith(('PASS:', 'FAIL:', '== FULL-CHAIN'))]
    need(len(verdicts) == 5 and all(verdicts[i - 1].startswith(f'PASS: J{i} ') for i in range(1, 5)) and
         verdicts[-1] == lines[-1] == '== FULL-CHAIN PASS (4/4)', 'QEMU')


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


def gate(d, stage, boot, token):
    if stage == 'ram':
        h.C1['healthy_ram'](d, boot, UTS)
        h.snapshot(d, stage)
    else:
        need(stage in ('pre', 'post', 'restored', 'clean', 'final'), 'unknown gate')
        h.production(d, stage, boot)
    lines = (d / (stage + '.txt')).read_text().splitlines()
    absent = stage in ('pre', 'final')
    screens = [s for s in lines if s.startswith('screen=')]
    need(screens == (['screen=Off/4'] if absent else []), 'screen gate')
    modules = [s for s in lines if s.startswith('modules=')]
    if absent:
        need(modules == [f'modules=absent challenge={token}'], 'module absence')
    elif stage != 'restored':
        state = 'removed' if stage == 'clean' else 'verified'
        manifest = h.inputs()[0]['h2.sha256']
        need(modules == [f'modules={state} challenge={token} manifest={manifest}'], 'module ownership')
    else:
        # Restoring attributable data must not depend on removing the test modules.
        need(not modules, 'premature module cleanup')
    if stage in ('pre', 'ram'):
        header, *body = (d / (stage + '-userspace.txt')).read_text().splitlines()
        uts = UTS if stage == 'ram' else PROD
        need(header == f'boot={boot} uts={uts}' and len(body) == 20 and
             sha(('\n'.join(sorted(body)) + '\n').encode()) == USERSPACE, 'userspace or unit drift')


def previous(d, serial, files):
    # Public A4.7 exports intentionally omit private backup and gate inputs.
    # Rebuild the released C0 from the originals before C1 can rely on it.
    old = d.parent / 'C0'
    row = assemble(old, serial)
    need(h.A4['load'](old / 'control.json') == row, 'changed C0 private receipts')
    return h.review(old, 'C0', files)


def baseline(d, pre, token, port, nic, serial):
    files, excluded, _ = inputs(d)
    need(identity(pre) != identity(token) and not {pre, token}.intersection(excluded), 'preflight IDs')
    gate(d, 'pre', pre, token)
    qemu(d)
    observers(d)
    if d.name == 'C1':
        old = previous(d, serial, files)
        need(old[0][2] == pre and token not in old[0] and set(old[0]).isdisjoint(excluded), 'C0 chain')
        need(old[1][-3:] == (nic, port, digest(HERE / 'hs-mux-h2-ufs-healthy-device.sh')) and
             old[1][2:4] == (digest(d / 'sampler'), digest(d / 'drain')), 'C0 probes or link')


def ram_cmdline(d, serial):
    cmd = (d / 'ram-cmdline.txt').read_text()
    prefix = h.A4['CMD'] + (' ' + h.A4['IGNORE'] if d.name == 'C1' else '')
    tail = cmd[len(prefix):]
    need(cmd.startswith(prefix) and 'androidboot.slot_suffix=' not in tail and
         re.fullmatch(r'(?: +(?:androidboot|msm_drm|hqsysfs|ufsffu)\.[\w.]+=[^\s]+)+\n', tail),
         'effective RAM cmdline')
    need(re.fullmatch('[a-zA-Z0-9]{8}', serial) and
         [x for x in tail.split() if x.startswith('androidboot.serialno=')] == ['androidboot.serialno=' + serial],
         'RAM serial identity')
    return tail


def prior(d, pre, ram, token, port, serial):
    files, excluded, _ = inputs(d)
    ids = {identity(x) for x in (pre, ram, token)}
    need(len(ids) == 3 and ids.isdisjoint(excluded), 'historical or repeated ID')
    tail = ram_cmdline(d, serial)
    if d.name == 'C1':
        a = previous(d, serial, files)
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


def guard_source():
    return storage().split("<<'GUARD'\n")[1].split('\nGUARD\n')[0] + '\n'


def backup(d, pre, token, serial):
    # sha256sum -c ignores comments, including the *entire* rollback scope.
    # Reconstruct those lines from the pinned producer, never from the plan.
    need(re.fullmatch('[a-zA-Z0-9]{8}', serial) and identity(pre) != identity(token), 'backup identity')
    device = sha(serial.encode())
    plan = d / 'rollback.txt'
    need(not plan.is_symlink() and plan.is_file() and plan.stat().st_size <= 2048, 'rollback file')
    raw = plan.read_bytes()
    geometry = raw.decode('ascii').splitlines()[2]
    match = re.fullmatch(r'# /dev/sda([1-9]\d*) \d+:\d+ \1 \d+ 125829120 /dev/sda ([1-9]\d{7,13}) 4096', geometry)
    need(match and int(match[2]) % 4096 == 0, 'geometry')
    guard = guard_source().encode()
    fields = {'full': ('part.backup.img', SIZE), 'sector': ('sector', 4096),
              'primary': ('gpt0-primary.bin', 6 * 4096), 'secondary': ('gpt0-backup.bin', 5 * 4096)}
    hashes = {k: digest(d / name, size) for k, (name, size) in fields.items()}
    need(digest(d / 'guard.sh', len(guard)) == sha(guard), 'storage helper')
    need(digest(d / 'part.orig.sha256', 65) == sha((hashes['full'] + '\n').encode()), 'original digest')
    with (d / 'part.backup.img').open('rb') as f:
        need(f.read(4096) == (d / 'sector').read_bytes(), 'wrong original sector')
    # Recheck CRC, GUID, geometry and both arrays before expanding the trusted
    # template. No shell evaluation or code from the evidence directory.
    src = storage()
    body = src.split("<<'PY'\n", 1)[1].split('\nPY\n', 1)[0]
    try:
        guids = subprocess.check_output([sys.executable, '-I', '-c', body, d, geometry[2:]],
                                        text=True, stderr=subprocess.PIPE)
    except subprocess.CalledProcessError:
        raise ValueError('GPT identity') from None
    template = src.split('cat >"$OUT/rollback.txt" <<EOF\n')[1].split('\nEOF\n')[0] + '\n'
    expected = Template(template).substitute(
        PROD=PROD, old=pre, fingerprint=device, CHALLENGE=token, geometry=geometry[2:],
        guids=guids.strip(), part=geometry.split()[1], original=hashes['full'], sector_sha=hashes['sector'],
        primary=hashes['primary'], secondary=hashes['secondary'], helper_sha=sha(guard))
    need(raw == expected.encode(), 'rollback scope or hashes')
    result = dict(hashes, pre=pre, challenge=token, device=device, geometry=sha(geometry.encode()),
                  target='sda:pstoredump:0:125829120:4096', plan=sha(raw))
    if d.name == 'C1':
        old = h.A4['load'](d.parent / 'C0/control.json')['backup']
        need(all(old[k] == result[k] for k in (*hashes, 'device', 'geometry', 'target')) and
             old['plan'] != result['plan'], 'changed baseline')
    return result


def safe_tree(d):
    need(not d.is_symlink() and d.is_dir() and
         all(not p.is_symlink() and (p.is_file() or p.is_dir()) for p in d.rglob('*')),
         'unsafe private evidence')


def arm_data(d, ram, token):
    arm = (d / 'arm.bin').read_bytes()
    need(len(arm) == 512 and (d / 'arm.receipt').read_text() == f'{ram} {token} {sha(arm)}\n', 'ARM receipt')
    post_arm = digest(d / 'part.backup.img', SIZE, arm)
    need((d / 'post-arm.txt').read_text() == f'{post_arm}  -\n', 'post-ARM partition')
    return arm


def inspection_window(d, files, boot, saved, ram):
    """The runner syncs this prefix before ARM, not the probe directories."""
    pre, token = saved['pre'], saved['challenge']
    rows = (d / 'window.txt').read_text().splitlines()
    need(len(rows) >= 16, 'truncated pre-write history')
    nic, port = h.C1['control_route'](rows[1], pre)
    route = rows[1].replace('boot=' + pre, 'boot=' + ram)
    transition = re.fullmatch(rf'NCM SSH boot={ram} after (\d+) s', rows[5])
    need(transition and int(transition[1]) <= 190 and rows[:7] == [
        f'LEASE critical bridge=held boot={pre}', rows[1], f'BACKUP {pre} {token} {saved["plan"]}',
        f'MODULES {UTS} 1516/1516 {files["h2.sha256"]}', f'BOOT {d.name} {boot}', rows[5], route],
        'pre-write identity')
    # Check the IDs retained in the journal, not the health of the probes.
    pos = 7
    for gen, label in enumerate(h.C1['ROUNDS']):
        mode = label.removesuffix('1')
        need(re.fullmatch(rf'\S+ mode={mode} boot={ram} lock=1 port={re.escape(port)}', rows[pos]), 'probe boot')
        pos += 1
        if gen:
            need(re.fullmatch(rf'\S+ SNAP final .+ state=idle owner=0 gen={gen} error=0 role_lost=0 .+ udc=configured',
                              rows[pos]), 'probe return')
            pos += 1
        need(re.fullmatch(rf'\S+ NCM SSH same boot={ram}', rows[pos]), 'probe link')
        pos += 1
    need(rows[pos] == f'WITNESS {files["h2_blk_late.ko"]}' and
         not any(s.startswith('RELEASE ') for s in rows), 'witness order or released round')
    return (nic, port), route, rows[pos+1:]


def interrupted_events(events, route, ram, prod, token, arm, line):
    # A killed writer may have reported only a prefix. GO can be absent and
    # SSH can fail even if the device rebooted. Do not infer either from LINE.
    expected = [f'ARM {ram} {token} {sha(arm)}', 'PASS trace armed', 'PASS sampler armed', re.escape(route),
                f'control NCM online boot={ram} reboot_via=wlan0', rf'request=\S+ boot={ram} via=wlan0 challenge={token}']
    go = f'GO {ram} {token} wlan0'
    if go in events:
        expected.append(go)
    expected += [r'normal reboot SSH rc=\d+', rf'NCM SSH boot={prod} after (?:\d|[1-9]\d|1[0-8]\d|190) s']
    if go in events and 'normal reboot SSH rc=0' in events:
        expected.append(f'AUTO {prod}')
    if line is not None:
        expected.append(f'LINE {ram} {token} {sha(line)}')
    need(0 < len(events) <= len(expected) and all(re.fullmatch(pattern, actual)
         for pattern, actual in zip(expected, events)), 'conflicting interrupted events')


def inspect(d, snapshot, serial, prod, plan_sha):
    """Independent storage-only review. STOP is expected; never resume the round."""
    need(d.name in ('C0', 'C1'), 'unknown arm')
    safe_tree(d)
    snapshot = Path(snapshot)
    safe_tree(snapshot)
    need(not snapshot.resolve().is_relative_to(d.resolve()) and
         {p.name for p in snapshot.iterdir()} == {'restored.txt', 'inspection.bin'}, 'inspection inputs')
    need(not (d / 'control.json').exists(), 'not an interrupted round')
    # A killed host may have left no STOP.txt. Never evaluate the incomplete
    # directory via close_round, and never trust its own copy of the plan hash.
    need(digest(d / 'rollback.txt') == plan_sha, 'different plan')
    files, excluded = h.inputs()
    pre = identity(h.C1['gate'](d, 'pre'))
    ram = identity(h.A3['one'](r'^boot_id=(\S+)$', (d / 'ram.txt').read_text(), 'ram'))
    token = identity((d / 'challenge.txt').read_text().strip())
    ids = {pre, ram, token, identity(prod)}
    need(len(ids) == 4 and ids.isdisjoint(excluded), 'historical or repeated ID')
    gate(snapshot, 'restored', prod, token)
    if (d / 'restored.txt').exists():
        gate(d, 'restored', prod, token)
    for stage, boot_id in [('pre', pre), ('post', pre), ('ram', ram)]:
        gate(d, stage, boot_id, token)
    tail = ram_cmdline(d, serial)
    if d.name == 'C1':
        old = previous(d, serial, files)
        need(pre == old[0][2] and ids.intersection(old[0]) == {pre} and tail == old[1][0], 'C0 chain')
    boot = files[V2['boot']] if d.name == 'C0' else V2['candidate']
    need((d / 'input.txt').read_text() == f'{UTS} {boot} {V2["image"]} {V2["manifest"]}\n', 'bundle')
    saved = backup(d, pre, token, serial)
    need(saved['plan'] == plan_sha, 'changed plan')
    link, route, events = inspection_window(d, files, boot, saved, ram)
    if d.name == 'C1':
        need(link == old[1][-3:-1], 'C0 chain: changed link')
    current, slot = inspection.capture(snapshot / 'inspection.bin', prod, saved)
    need(current == digest(d / 'part.backup.img', SIZE, slot), 'changed partition outside slot')
    if current == saved['full']:
        # Includes an interrupted restore with a lost ACK. Not proof that a
        # restore was performed (or that there was a write in the first place).
        return 'ORIGINAL'
    need(not any((d / k).exists() for k in ('restore.intent', 'restore.txt')) and
         not any(s.startswith('RESTORE ') for s in events), 'possible previous restore attempt')
    arm = arm_data(d, ram, token)
    state = inspection.classify(slot, arm, ram, token)
    line = None
    if (d / 'line.bin').exists():
        need((d / 'line.bin').read_bytes() == slot, 'changed since production capture')
        if state == 'STRICT-LINE':
            line = slot
    interrupted_events(events, route, ram, prod, token, arm, line)
    return state


def assemble(d, serial):
    files, excluded, boot = inputs(d)
    safe_tree(d)
    pre, prod = (h.C1['gate'](d, k) for k in ('pre', 'restored'))
    ram = h.A3['one'](r'^boot_id=(\S+)$', (d / 'ram.txt').read_text(), 'ram')
    token = identity((d / 'challenge.txt').read_text().strip())
    need(prod not in excluded, 'historical production boot')
    for stage, boot_id in [('pre', pre), ('post', pre), ('ram', ram), ('restored', prod),
                           ('clean', prod), ('final', prod)]:
        gate(d, stage, boot_id, token)
    observers(d)
    port = (d / 'port.txt').read_text().strip()
    prior(d, pre, ram, token, port, serial)
    probe(d, 'high1', ram, port)
    need((d / 'timing.txt').read_text() == timing(d, ram, token, prod), 'independent host times')
    need((d / 'input.txt').read_text() == f'{UTS} {boot} {V2["image"]} {V2["manifest"]}\n', 'bundle')
    qemu(d)
    saved = backup(d, pre, token, serial)
    full = saved['full']
    arm = arm_data(d, ram, token)
    line = (d / 'line.bin').read_bytes()
    need(len(line) == 512 and (d / 'request-status.txt').read_text() == 'ssh=0 go=0\n', 'request status')
    intent = f'{prod} {ram} {token} {saved["plan"]} {sha(arm)} {sha(line)}\n'
    need((d / 'restore.intent').read_text() == intent, 'restore intent')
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
    elif mode == 'inspection-script':
        sys.stdout.write(inspection.script(guard_source(), PROD))
    elif mode == 'pins':
        files, _, boot = inputs(d)
        print(UTS, boot, V2['image'], V2['manifest'])
        for key in ('h2.sha256', 'h2_blk_late.ko', V2['tar'], 'readback/ramdisk'):
            print(files[key])
    elif mode == 'qemu':
        qemu(d)
    elif mode == 'observers':
        observers(d)
    elif mode == 'gate':
        gate(d, *rest)
    elif mode == 'probe':
        print(*probe(d, *rest), sep='\n')
    elif mode == 'baseline':
        baseline(d, *rest)
    elif mode == 'prior':
        prior(d, *rest)
    elif mode == 'backup':
        backup(d, *rest)
    elif mode == 'inspect':
        result = inspect(d, *rest)
        sys.exit(f'VETO: snapshot={result}; offline only, no write, retry or control verdict')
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
