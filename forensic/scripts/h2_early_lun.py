#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""B16: identical GPT/ext4 copies in two read-only QEMU SCSI LUNs. No host mounts."""
from dataclasses import dataclass
import json
import os
from pathlib import Path
import re
import shlex
import shutil
import subprocess as sp
import tempfile
from uuid import UUID, uuid4

import h2_early_mount as b15
from h2_early_root import lines, lun_digest, parent_lun
from h2_early_unit import BUNDLE, CMDLINE, HERE, need, qemu_command, sha
from h2_early_unit_udevd import pack

ARMS = ('pre', 'same', 'sibling', 'unit', 'twin', 'post')
INITRD = 'b16.cpio.gz'
CTRL = '/sys/devices/platform/4010000000.pcie/pci0000:00/0000:00:01.0/usb2/2-1/2-1:1.0'
DISKS = ('a.raw', 'b.raw')


@dataclass(frozen=True)
class Plan:
    fs: UUID
    marker: UUID
    part: UUID
    storage: UUID
    other: UUID
    digest: str

    def __post_init__(self):
        ids = {self.fs, self.marker, self.part, self.storage, self.other}
        need(len(ids) == 5 and all(u.int for u in ids) and
             re.fullmatch('[0-9a-f]{64}', self.digest), 'B16 plan')

    def serial(self, arm):
        return (self.other if arm == 'unit' else self.storage).hex

    def expected(self, arm):
        # Independent of observed device names, host numbers and diskseq.
        return lun_digest(CTRL, BUNDLE['sha'](self.serial(arm).encode()),
                          '1' if arm == 'sibling' else '0', '73728', '4096')


def build(work):
    fs, marker, part, storage, other = (uuid4() for _ in range(5))
    stage = b15.prepare(work, 'h2_early_lun.sh', marker)
    src = HERE / 'h2_early_lun.c'
    sp.run(['aarch64-linux-gnu-gcc', '-static', '-O2', '-Wall', '-Wextra', '-Werror',
            src, '-o', stage / 'b16-node'], check=True)
    for path in (src, stage / 'b16-node'):
        print(sha(path), path.name)
    volume = b15.make_ext4(work, stage, fs, label='linux')
    pack(work, b'', stage, INITRD)
    disk, twin = (work / name for name in DISKS)
    with disk.open('xb') as f:
        f.truncate(36 << 20)
    # Only newly created regular files here. 4K LBAs, not sysfs sectors.
    layout = f'label: gpt\n17 : start=256, size=8192, type=L, uuid={part}, name=b16\n'
    cmd = ['sfdisk', '--sector-size', '4096']
    sp.run([*cmd, '--quiet', disk], input=layout.encode(), check=True)
    with disk.open('r+b') as out, volume.open('rb') as data:
        out.seek(1 << 20)
        shutil.copyfileobj(data, out)
    table = json.loads(sp.check_output([*cmd, '--json', disk]))['partitiontable']
    entry, = table['partitions']
    need(table['sectorsize'] == 4096 and table['label'] == 'gpt' and
         entry['node'] == str(disk) + '17' and UUID(entry['uuid']) == part and
         (entry['start'], entry['size']) == (256, 8192), 'GPT readback')
    with disk.open('rb') as data, twin.open('xb') as out:
        shutil.copyfileobj(data, out)
    need(not disk.samefile(twin), 'separate backing files')
    plan = Plan(fs, marker, part, storage, other, sha(disk))
    print('B16 plan', fs, marker, part, storage, other, plan.digest)
    return plan


def command(work, plan, arm):
    need(arm in ARMS, 'unknown B16 arm')
    cmd = qemu_command(work, INITRD)
    need(BUNDLE['sha'](shlex.join(cmd).encode()) ==
         '8ecff92ae7db372df097bc73f30b946fb827a7d3872a04e3fa600e3d7ef09afd', 'changed B5 argv')
    cmd[cmd.index('-smp') + 1] = '2'
    cmd[cmd.index('-append') + 1] = CMDLINE.replace('b5_guest', 'b16_guest b16=' + arm)
    cmd += ['-device', 'qemu-xhci,id=ctrl', '-device',
            'usb-bot,bus=ctrl.0,id=bot,serial=' + plan.serial(arm)]
    for lun, name in enumerate(DISKS[::-1] if arm == 'twin' else DISKS):
        cmd += ['-drive', f'if=none,id=d{lun},file={name},format=raw,readonly=on',
                '-device', f'scsi-hd,bus=bot.0,lun={lun},drive=d{lun},'
                'logical_block_size=4096,physical_block_size=4096']
    return cmd


@dataclass(frozen=True)
class Reading:
    mount: b15.Snapshot
    node: list
    parent: list
    key: str


def observe(rows, path, arm, plan):
    block, parent, part = (next(rows, []) for _ in range(3))
    need(len(block) == 9 and block[0] == 'node' and re.fullmatch('/dev/sd[ab]17', block[1])
         and re.fullmatch('259:(0|1)', block[2]) and
         block[4:] == ['4096', '33554432', 'ro', 'linux', plan.fs.hex], 'partition fd')
    node, dev, seq = block[1:4]
    need(len(parent) == 7 and parent[0] == 'parent' and parent[-1] == plan.serial(arm),
         'parent observation')
    need(part == ['partition', '17', '2048', '65536'], '512-byte geometry')
    event = [next(rows, []) for _ in range(8)]
    need(event == [['MAJOR=259'], ['MINOR=' + dev.split(':')[1]], ['DEVNAME=' + node[5:]],
                   ['DEVTYPE=partition'], ['DISKSEQ=' + seq], ['PARTN=17'], ['PARTNAME=b16'],
                   ['PARTUUID=' + str(plan.part)]], 'partition uevent')
    fields = parent[1:-1] + [BUNDLE['sha'](parent[-1].encode())]
    key = parent_lun(fields, node[5:], *part[1:], seq, event[4][0].split('=')[1])
    need(key == plan.expected(arm), 'unexpected LUN')
    snap = b15.snapshot(rows, path, arm, plan.fs, plan.marker, partition=(node, dev))
    return Reading(snap, block, fields, key)


def check(record, plan, arm):
    """Check the exercise's actual treatment, not a production acceptance gate."""
    need(arm in ARMS, 'unknown B16 arm')
    rows = iter(lines(record))
    a, b = (observe(rows, path, arm, plan) for path in ('/newroot', '/'))
    need(a == b and UUID(a.mount.boot) not in (plan.fs, plan.marker, plan.part,
                                               plan.storage, plan.other), 'switch drift')
    need(list(rows) == [['B16', 'complete'], ['B16', 'poweroff', 'rc=0', plan.digest, plan.digest]],
         'completion and disk readback')
    return b


def disks(work):
    for name in DISKS:
        path = work / name
        need(not path.is_symlink() and path.is_file() and path.stat().st_size == 36 << 20,
             'B16 private file')
        yield sha(path)


def exercise(work):
    plan = build(work)
    seen = set()
    for arm in ARMS:
        need(list(disks(work)) == [plan.digest] * 2, 'changed before boot')
        hvc = b15.run_guest(work, command(work, plan, arm))
        record = hvc + 'B16 poweroff rc=0 ' + ' '.join(disks(work)) + '\n'
        print(record, end='', flush=True)
        result = check(record, plan, arm)
        need(result.mount.boot not in seen, 'boot reuse')
        seen.add(result.mount.boot)
        need((result.key == plan.expected('pre')) == (arm not in ('sibling', 'unit')),
             'wrong control outcome')
    print('B16 same=match sibling=different unit=different twin=indistinguishable post=match')


if __name__ == '__main__':
    os.sched_setaffinity(0, sorted(os.sched_getaffinity(0))[:2])
    with tempfile.TemporaryDirectory(prefix='b16-', dir='/tmp') as tmp:
        exercise(Path(tmp))
