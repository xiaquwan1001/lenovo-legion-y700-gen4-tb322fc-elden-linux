#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Exercise the A4.C double scan in a new UFS-PCI guest. Synthetic disks only."""
import base64
from itertools import groupby
from pathlib import Path
import runpy
import subprocess
import tempfile
import uuid

import h2_ufs_recovery as rec
from h2_ufs_inspection import capture, classify, script

receipt = runpy.run_path(str(rec.CONTROL.with_name('hs-mux-h2-ufs-healthy-check.py')))
Q, ufs, need, sha = rec.Q, rec.ufs, rec.need, rec.sha
ROOT = rec.ROOT / 'device/out/h2-ufs-late-v2'
PCI = ROOT / 'pci/ufshcd-pci.ko'
IMAGE = ROOT.with_name(ROOT.name + '-k') / 'arch/arm64/boot/Image'
MODULE = ROOT / 'bundle/h2_blk_late.ko'
SERIAL = 'H2QEMU01'


def reader():
    # Same exceptions as A4.6: QEMU PCI + devtmpfs instead of the production
    # board, slot, udev and UTS. No original sector, preimage hash or GPT in initrd.
    body = script(receipt['guard_source'](), receipt['PROD'])
    start = body.index("printf '%s\\n' \"$p\"")
    end = body.index('[ "$(grep -oE \'androidboot.slot_suffix=')
    scan = '''#!/bin/sh
set -eu
serial=$1 boot=$2 token=$3
scan() {
[ "$(head -1 /proc/sys/kernel/random/boot_id)" = "$boot" ]
[ ! -e /sys/module/h2_blk_late ]
p=/dev/sda15
''' + body[start:end].replace('readlink -e ', 'readlink -f ') + body[body.index('unit=$(printf'):]
    need('of=' not in scan and 'insmod' not in scan, 'not a read-only probe')
    init = Q['INIT_BASE'] + ufs.SETUP + f'''
[ -b /dev/sda15 ]
[ ! -e /h2_blk_late.ko ]
sh /scan {SERIAL} "$boot" "$challenge" >/capture
echo "H2-BEGIN $boot $challenge $(sha256sum /ufshcd-pci.ko | cut -d' ' -f1)"
base64 /capture
echo H2-END
exec poweroff -f
'''
    for text in (init, scan):
        subprocess.run(['shellcheck', '-s', 'sh', '-'], input=text.encode(), check=True)
    return init, scan.encode()


def inspect(d, m, expected, label):
    out = d / label
    out.mkdir()
    init, scan = reader()
    initrd = Q['build'](d / 'work', None, out, PCI, init=init, extras={'scan': scan})
    before = sha(d / 'blk.raw')
    meta = dict(limit=60, qmp=[], shutdown=[])
    append = Q['cmdline']('poweroff', m['challenge'])
    Q['boot_vm'](IMAGE, initrd, d, ufs.DEVICES, append, meta, prefix=label + '-')
    need(sha(d / 'blk.raw') == before, 'disk changed under scanner')
    need(meta['rc'] == 0 and meta['qmp'] == [{'guest': True, 'reason': 'guest-shutdown'}] and
         meta['shutdown'] == ['guest-shutdown'], 'scanner shutdown')
    trace = (d / (label + '-stderr')).read_bytes()
    log = (d / (label + '-serial.log')).read_bytes().replace(b'\r\n', b'\n')
    rec.check_channels(dict(scsi_sha256=rec.digest(trace)), log, trace)
    ops = ufs.commands(trace)
    need(ops[-2:] == [(0, 0x35), (0xd0, 0x1b)] and (0, 0x2a) not in ops, 'unexpected scanner I/O')
    ufs.check_probe_ops(ops[:-2])
    need(log.count(b'H2-BEGIN ') == log.count(b'H2-END\n') == 1 and b'h2_blk_late' not in log, 'markers')
    tail = ufs.check_discovery(log, b'H2-BEGIN ')
    header, encoded = tail.split(b'H2-BEGIN ')[1].split(b'\n', 1)
    boot, token, pci = header.decode().split(' ')
    need(str(uuid.UUID(boot)) == boot and uuid.UUID(boot).int and boot not in (m['boot'], m['challenge'])
         and token == m['challenge'] and pci == m['pci'], 'reader boot or inputs')
    path = out / 'inspection.bin'
    path.write_bytes(base64.b64decode(encoded.split(b'H2-END\n')[0].replace(b'\n', b''), validate=True))
    saved = dict(challenge=token, device=rec.digest(SERIAL.encode()),
                 geometry=rec.digest(('# ' + rec.GEOMETRY).encode()), primary=m['backup']['gpt0-primary.bin'],
                 secondary=m['backup']['gpt0-backup.bin'])
    current, slot = capture(path, boot, saved)
    # Compare with an independent host view, then apply the A4.C tail check.
    with (d / 'blk.raw').open('rb') as f:
        f.seek(rec.OFFSET)
        need(rec.digest(f.read(rec.SIZE)) == current, 'not the observed full hash')
    if current != receipt['digest'](d / 'part.backup.img', rec.SIZE, slot):
        state = 'DRIFT'
    elif current == m['backup']['part.backup.img']:
        state = 'ORIGINAL'
    else:
        state = classify(slot, bytes.fromhex(m['arm_hex']), m['boot'], token)
    need(state == expected, 'misclassified snapshot: ' + state)
    # Keep the order and run lengths, not megabytes of duplicate READ lines.
    sequence = ','.join(f'{lun:02x}:{op:02x}*{len(list(group))}' for (lun, op), group in groupby(ops))
    print('SCAN', m['scenario'], label, state, boot, 'WRITE=0', 'disk=' + before,
          'trace=' + rec.digest(trace), 'capture=' + sha(path), 'full=' + current, 'ops=' + sequence, flush=True)
    return boot


def run():
    pins = dict(image=sha(IMAGE), module=sha(MODULE), pci=sha(PCI))
    need(ufs.variant(pins) == 'v2', 'frozen UFS2 inputs required')
    print('UFS2', ' '.join(f'{name}={value}' for name, value in pins.items()))
    ids = set()
    for case in rec.SCENARIOS:
        with tempfile.TemporaryDirectory(dir=ROOT) as tmp:
            d = Path(tmp)
            work = d / 'work'
            work.mkdir()
            m = dict(pins, scenario=case, challenge=str(uuid.uuid4()))
            disk = rec.synthetic(m['challenge'])
            m.update(backup=rec.backup(d, disk), original=rec.digest(disk))
            rec.writer(d, work, IMAGE, MODULE, PCI, m, disk)
            ids.update((m['challenge'], m['boot']))
            print('WRITER', case, m['boot'], m['challenge'], 'busybox=' + sha(work / 'busybox'),
                  'original=' + m['original'], 'full=' + m['backup']['part.backup.img'], flush=True)
            if case not in rec.DRIFT:
                # No restore has run yet. The scanner cannot see a desired hash.
                ids.add(inspect(d, m, 'STRICT-LINE' if case == 'restart' else 'ARM', 'before'))
            # A4.6 alone owns the simulated restore and optional drift mutation.
            rec.recover(d, work, IMAGE, PCI, m, disk)
            ids.add(m['rescue']['boot'])
            print('RESCUE', case, m['rescue']['boot'], 'WRITE=' + str(int(case not in rec.DRIFT)), flush=True)
            ids.add(inspect(d, m, 'DRIFT' if case in rec.DRIFT else 'ORIGINAL', 'after'))
    need(len(ids) == 18, 'repeated ID')
    print('PASS 4 synthetic disks; 6 independent read-only inspections; 14 boots; no hardware')


if __name__ == '__main__':
    run()
