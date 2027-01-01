#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Two independent UFS-PCI guests on a fresh synthetic LU. No device or disk input."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import runpy
import struct
import subprocess as sp
import sys
import time
import uuid
import zlib

HERE = Path(__file__).resolve().parent
Q = runpy.run_path(str(HERE / 'h2-ufs-late-qemu.py'))
ROOT, ufs, need, sha = (Q[k] for k in ('ROOT', 'ufs', 'require', 'sha'))
from h2_ufs_late_frame import ARM, SLOT_BYTES, decode

CONTROL = ROOT / 'kernel/usb/scripts/hs-mux-h2-ufs-late.sh'
CONTROL_SHA = '4f7d6034e47594a98f9c00c0bf0c9e6ec1a4851ef47cbca18778d20df007a12e'
BLOCK, OFFSET, SIZE, CAPACITY = 4096, 1 << 20, 120 << 20, 128 << 20
GEOMETRY = f'/dev/sda15 8:15 15 {OFFSET // BLOCK} {SIZE} /dev/sda {CAPACITY} {BLOCK}'
DRIFT = {'adjacent': OFFSET + SLOT_BYTES, 'drift': OFFSET + SIZE - 1}
SCENARIOS = ('restart', 'cut', *DRIFT)


def digest(data):
    return hashlib.sha256(data).hexdigest()


def synthetic(challenge):
    """Generate all bytes independently of the guest, including protective MBR and both GPTs."""
    token = uuid.UUID(challenge)
    need(str(token) == challenge and token.int, 'invalid challenge')
    last = CAPACITY // BLOCK - 1
    disk = bytearray(token.bytes + bytes(range(240))) * (CAPACITY // 256)
    # Make a full-block copy to a different LBA observable even outside the slot.
    for pos in range(BLOCK, CAPACITY + 1, BLOCK):
        struct.pack_into('<Q', disk, pos - 8, pos)
    disk[:6*BLOCK] = bytes(6*BLOCK)
    disk[-5*BLOCK:] = bytes(5*BLOCK)
    struct.pack_into('<B3sB3sII', disk, 446, 0, b'\0\x02\0', 0xee, b'\xff'*3, 1, last)
    disk[510:512] = b'\x55\xaa'
    entries = bytearray(4*BLOCK)
    struct.pack_into('<16s16sQQQ72s', entries, 14*128, b'T'*16, uuid.uuid5(token, 'part').bytes_le,
                     OFFSET//BLOCK, (OFFSET+SIZE)//BLOCK-1, 0, 'pstoredump'.encode('utf-16le'))
    for pos, other, start in ((1, last, 2), (last, 1, last-4)):
        hdr = bytearray(struct.pack('<8sIIIIQQQQ16sQIII', b'EFI PART', 65536, 92, 0, 0,
                                    pos, other, 6, last-5, uuid.uuid5(token, 'disk').bytes_le,
                                    start, 128, 128, zlib.crc32(entries)))
        struct.pack_into('<I', hdr, 16, zlib.crc32(hdr))
        disk[pos*BLOCK:pos*BLOCK+len(hdr)] = hdr
        disk[start*BLOCK:(start+4)*BLOCK] = entries
    return disk


def control_parts():
    """Extract only the pinned A4.0 storage checks, never its host transport or boot code."""
    src = CONTROL.read_bytes()
    need(digest(src) == CONTROL_SHA, 'review storage guard changes first')
    text = src.decode()
    gpt = text.split("<<'PY'\n", 1)[1].split('\nPY\n', 1)[0]
    body = text.split('p=$(readlink -e /dev/disk/by-partlabel/pstoredump)\n', 1)[1].split('\nGUARD\n', 1)[0]
    # devtmpfs, no udev links. BusyBox has -f, not -e. All these sysfs nodes must exist.
    body = body.replace('readlink -e ', 'readlink -f ')
    # Mirror the actual hash used inside the guard. A generic rc=1 (wrong
    # geometry, missing file, etc.) does not prove the drift check fired.
    log = r'''    if [ "$op" = restore ] && [ "$1" = "$p" ]; then
        printf 'H2-HASH %.64s\n' "$sum" >&2
    fi
'''
    key = "    printf '%.64s"
    need(body.count(key) == 1, 'missing hash trace point')
    body = body.replace(key, log + key)
    guard = '''#!/bin/sh
set -eu
[ "$(tr -d '\\000' </proc/device-tree/compatible)" = linux,dummy-virt ]
[ ! -e /sys/module/h2_blk_late ]
p=/dev/sda15
boot=$3 op=$4
''' + body + '\n'
    return gpt, guard.encode()


def backup(d, original):
    blk = d / 'blk.raw'
    with blk.open('xb') as f:
        f.write(original)
    need(sha(blk) == digest(original), 'bad synthetic disk')
    with blk.open('rb') as f:
        (d / 'gpt0-primary.bin').write_bytes(f.read(6*BLOCK))
        f.seek(CAPACITY - 5*BLOCK)
        (d / 'gpt0-backup.bin').write_bytes(f.read(5*BLOCK))
        f.seek(OFFSET)
        (d / 'part.backup.img').write_bytes(f.read(SIZE))
    gpt, _ = control_parts()
    sp.run([sys.executable, '-B', '-', d, GEOMETRY], input=gpt.encode(), check=True)
    pins = {k: sha(d / k) for k in ('gpt0-primary.bin', 'gpt0-backup.bin', 'part.backup.img')}
    need(pins == fingerprints(original), 'incomplete backup')
    return pins


def fingerprints(disk):
    raw = memoryview(disk)
    return {'gpt0-primary.bin': digest(raw[:6*BLOCK]), 'gpt0-backup.bin': digest(raw[-5*BLOCK:]),
            'part.backup.img': digest(raw[OFFSET:OFFSET+SIZE])}


def match_slot(path, expected):
    with path.open('rb') as f:
        f.seek(OFFSET)
        slot = f.read(SLOT_BYTES)
    need(len(slot) == SLOT_BYTES, 'truncated slot')
    expected[OFFSET:OFFSET+SLOT_BYTES] = slot
    need(sha(path) == digest(expected), 'write outside slot')
    return slot


def guest(work, out, pci, pins, expected, *, module=None, sector=None, previous=None):
    _, guard = control_parts()
    init = Q['INIT_BASE'] + ufs.SETUP + '''
[ -b /dev/sda15 ]
cd /
'''
    extras = {'guard': guard}
    args = f"'{GEOMETRY}' {pins['gpt0-primary.bin']} {pins['gpt0-backup.bin']} {expected}"
    if module:
        init += f'''mod=$(sha256sum h2_blk_late.ko | cut -d' ' -f1)
sh /guard - - "$boot" arm {args} {sha(module)} "$challenge"
''' + ufs.PROBES + '\n' + Q['ACK']
    else:
        extras['sector'] = sector
        init += f'''test ! -e /h2_blk_late.ko
test "$boot" != '{uuid.UUID(previous)}'
test "$boot" != "$challenge"
echo "H2-RECOVER $boot $challenge $(sha256sum /ufshcd-pci.ko | cut -d' ' -f1) {expected}"
rc=0
sh /guard - - "$boot" restore {args} {digest(sector)} >readback || rc=$?
if [ "$rc" = 0 ]; then
    echo "H2-READBACK $(cat readback)"
else
    test ! -s readback
    echo "H2-STOP $rc"
fi
exec poweroff -f
'''
    return Q['build'](work, module, out, pci, init=init, extras=extras)


def check_channels(meta, serial, trace):
    need(digest(trace) == meta['scsi_sha256'], 'different controller log')
    need(not re.search(rb'Kernel panic|BUG:|WARNING:|Oops:|turning off the locking', serial), 'guest fault')
    need(serial.count(b']  sda: sda15') == 1, 'wrong GPT discovery')


def check_writer(m, serial, trace):
    check_channels(m, serial, trace)
    need(digest(trace[:m['scsi_arm_bytes']]) == m['scsi_arm_sha256'], 'UFS ARM trace changed')
    need(ufs.variant(m) == 'v2' and m['scenario'] in SCENARIOS and m['case'] == 'restart', 'writer identity')
    arm, final = (bytes.fromhex(m[k]) for k in ('arm_hex', 'final_hex'))
    decode(arm, ARM, m['boot'], m['challenge'], arm_end=m['arm_end'])
    if m['scenario'] == 'restart':
        ufs.check_trace(m, serial, trace)
        Q['check_reset'](m, serial, final)
    else:
        tail = ufs.check_arm(serial, m['pci'])
        row = f"H2-ARM {m['boot']} {m['module']} {m['fdt']} {Q['cmdline']('restart', m['challenge'], True)}\n"
        need(tail.endswith(row.encode()) and tail.count(b'H2-ARM ') == 1 and b'H2-GO' not in serial and
             b'reboot: Restarting' not in serial and m['rc'] == -9 and not m['qmp'] and not m['shutdown']
             and 'go_ns' not in m and m['start_ns'] < m['arm_ns'] < m['stop_ns'] and final == arm and
             m['scsi_arm_bytes'] == len(trace), 'not an isolated pre-GO cutoff')
        ufs.arm_commands(trace)


def writer(d, work, image, module, pci, m, disk):
    initrd = guest(work, d, pci, m['backup'], m['backup']['part.backup.img'], module=module)
    m.update(initrd=sha(initrd), case='restart', limit=60, shutdown=[], qmp=[])
    append = Q['cmdline']('restart', m['challenge'], True)
    blk, scsi = d / 'blk.raw', d / 'stderr'

    def arm(proc, serial):
        found = re.findall(Q['IDENTITY'], serial, re.M)
        if not found:
            return False
        need(len(found) == 1 and b'H2-GO ' not in serial, 'multiple ARM or early GO')
        boot, mod, fdt, cmd = (s.decode().rstrip('\r') for s in found[0])
        need(mod == m['module'] and cmd == append and boot != m['challenge'], 'identity')
        ufs.check_arm(serial, m['pci'])
        slot = match_slot(blk, disk)
        frame = decode(slot, ARM, boot, m['challenge'])
        trace = scsi.read_bytes()
        ufs.arm_commands(trace)
        m.update(boot=boot, fdt=fdt, arm_end=frame.end, arm_hex=slot.hex(), arm_ns=time.monotonic_ns(),
                 scsi_arm_bytes=len(trace), scsi_arm_sha256=digest(trace), arm_disk=digest(disk))
        if m['scenario'] == 'restart':
            proc.stdin.write(b'ok\n')
            proc.stdin.flush()
            m['go_ns'] = time.monotonic_ns()
        else:
            proc.kill()
        return True

    Q['boot_vm'](image, initrd, d, ufs.DEVICES, append, m, arm)
    m.update(final_hex=match_slot(blk, disk).hex(), writer_disk=digest(disk))
    serial = (d / 'serial.log').read_bytes()
    trace = scsi.read_bytes()
    m.update(serial_sha256=digest(serial), scsi_sha256=digest(trace))
    check_writer(m, serial, trace)
    (d / 'writer.txt').write_bytes(ufs.check_arm(serial, m['pci']))


def recover(d, work, image, pci, m, disk):
    blk = d / 'blk.raw'
    need({k: sha(d / k) for k in m['backup']} == m['backup'], 'changed backup')
    with (d / 'part.backup.img').open('rb') as f:
        sector = f.read(BLOCK)
        f.seek(SLOT_BYTES)
        expected = hashlib.sha256(bytes.fromhex(m['final_hex']))
        while buf := f.read(1 << 20):
            expected.update(buf)
    current = expected.hexdigest()
    need(current == fingerprints(disk)['part.backup.img'] and sha(blk) == m['writer_disk'], 'pre-restore')
    rescue = d / 'rescue'
    rescue.mkdir()
    initrd = guest(work, rescue, pci, m['backup'], current, sector=sector, previous=m['boot'])
    r = m['rescue'] = dict(initrd=sha(initrd), limit=60, qmp=[], shutdown=[], expected=current)
    # Deliberately change one byte AFTER the recovery inputs are frozen. The
    # guest must catch this, not merely a comparison by the parent process.
    if m['scenario'] in DRIFT:
        pos = DRIFT[m['scenario']]
        disk[pos] ^= 1
        with blk.open('r+b') as f:
            f.seek(pos)
            f.write(disk[pos:pos+1])
    r['before'] = sha(blk)
    need(r['before'] == digest(disk), 'unexpected pre-boot disk')
    append = Q['cmdline']('poweroff', m['challenge'])
    Q['boot_vm'](image, initrd, d, ufs.DEVICES, append, r, prefix='rescue-')
    r['after'] = sha(blk)
    raw = (d / 'rescue-serial.log').read_bytes()
    serial = raw.replace(b'\r\n', b'\n')
    r['boot'], = re.findall(r'^H2-RECOVER ([0-9a-f-]+) ', serial.decode(), re.M)
    trace = (d / 'rescue-stderr').read_bytes()
    r.update(serial_sha256=digest(raw), scsi_sha256=digest(trace))
    tail = check_rescue(m, serial, trace, disk)
    (d / 'rescue.txt').write_bytes(tail)


def check_rescue(m, serial, trace, disk):
    r = m['rescue']
    need(len({uuid.UUID(x) for x in (m['boot'], m['challenge'], r['boot']) if uuid.UUID(x).int}) == 3,
         'reused boot or challenge')
    need(m['stop_ns'] < r['start_ns'] < r['stop_ns'] and r['rc'] == 0 and
         r['qmp'] == [{'guest': True, 'reason': 'guest-shutdown'}] and r['shutdown'] == ['guest-shutdown'],
         'recovery guest shutdown')
    check_channels(r, serial, trace)
    drift = m['scenario'] in DRIFT
    need(r['before'] == digest(disk) and r['after'] == (r['before'] if drift else m['original']), 'whole disk')
    actual = fingerprints(disk)['part.backup.img']
    need((actual != r['expected']) == drift, 'unexpected recovery preimage')
    marker = f"H2-RECOVER {r['boot']} {m['challenge']} {m['pci']} {r['expected']}".encode()
    need(serial.count(b'H2-RECOVER ') == 1 and marker in serial, 'recovery identity')
    tail = ufs.check_discovery(serial, marker)
    result = [marker, b'H2-HASH ' + actual.encode()]
    if drift:
        result.append(b'H2-STOP 1')
    else:
        original = m['backup']['part.backup.img'].encode()
        result.extend([b'H2-HASH ' + original, b'H2-READBACK ' + original])
    suffix = (rb'<5>\[ *\d+\.\d{6}\]\[    T1\] sd 0:0:0:0: \[sda\] Synchronizing SCSI cache\n'
              rb'<0>\[ *\d+\.\d{6}\]\[    T1\] reboot: Power down\n')
    need(re.findall(rb'^H2-.*$', serial, re.M) == result and b'h2_blk_late' not in serial and
         re.fullmatch(re.escape(b'\n'.join(result) + b'\n') + suffix, tail[tail.index(marker):]),
         'recovery hash/stop/readback')
    ops = ufs.commands(trace)
    read, write, sync, stop = (0, 0x28), (0, 0x2a), (0, 0x35), (0xd0, 0x1b)
    need(ops[-2:] == [sync, stop], 'missing recovery shutdown')
    before = ops[:-2]
    if not drift:
        need(write in before, 'missing recovery write')
        i = before.index(write)
        need(before[i+1:i+2] == [sync] and set(before[i+2:]) == {read}, 'missing fsync or readback')
        before = before[:i]
    ufs.check_probe_ops(before)
    return tail


def replay(m, writer_log, writer_trace, rescue_log, rescue_trace):
    """Reconstruct the synthetic disk and compare hashes, not just success markers."""
    check_writer(m, writer_log, writer_trace)
    disk = synthetic(m['challenge'])
    need(digest(disk) == m['original'] and fingerprints(disk) == m['backup'], 'original disk/backup')
    for slot, stored in [('arm_hex', 'arm_disk'), ('final_hex', 'writer_disk')]:
        disk[OFFSET:OFFSET+SLOT_BYTES] = bytes.fromhex(m[slot])
        need(digest(disk) == m[stored], 'writer disk')
    need(fingerprints(disk)['part.backup.img'] == m['rescue']['expected'], 'wrong preimage')
    if m['scenario'] in DRIFT:
        disk[DRIFT[m['scenario']]] ^= 1
    check_rescue(m, rescue_log, rescue_trace, disk)


def run(d, image, module, pci, scenario):
    d.mkdir(mode=0o700)
    work = d / 'work'
    work.mkdir()
    m = dict(scenario=scenario, image=sha(image), module=sha(module), pci=sha(pci), challenge=str(uuid.uuid4()))
    need(ufs.variant(m) == 'v2', 'requires frozen ufs2 inputs')
    disk = synthetic(m['challenge'])
    m.update(backup=backup(d, disk), original=digest(disk))
    writer(d, work, image, module, pci, m, disk)
    recover(d, work, image, pci, m, disk)
    (d / 'run.json').write_text(json.dumps(m, indent=2) + '\n')
    print('PASS QEMU', scenario, m['boot'], m['rescue']['boot'], flush=True)


if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__)
    for name in ('image', 'module', 'pci', 'out'):
        p.add_argument(name, type=Path)
    p.add_argument('scenario', choices=SCENARIOS)
    a = p.parse_args()
    run(a.out.resolve(), a.image.resolve(), a.module.resolve(), a.pci.resolve(), a.scenario)
