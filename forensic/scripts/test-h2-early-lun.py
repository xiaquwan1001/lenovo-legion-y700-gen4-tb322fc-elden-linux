#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""B16 archive replay; only project block evidence into synthetic B14 samples."""
from hashlib import sha256
import re
import runpy
import shlex
import unittest
from uuid import UUID

import h2_early_lun as m
import h2_early_root as b14
from h2_early_unit import CPIO_SHA, V2

ART = m.HERE.parent / 'reports/artifacts/h2-c1-early-lun-20270102'
FIX = runpy.run_path(str(m.HERE / 'test-h2-early-root.py'))


def records(index):
    data = (ART / f'set{index}.txt').read_text()
    inputs, *runs = re.split('(?=^qemu-system-aarch64 )', data, flags=re.M)
    header = inputs.splitlines()
    fields = header.pop().split()
    if fields[:2] != ['B16', 'plan']:
        raise ValueError('missing plan')
    plan = m.Plan(*(UUID(x) for x in fields[2:-1]), fields[-1])
    summary = 'B16 same=match sibling=different unit=different twin=indistinguishable post=match\n'
    if not runs[-1].endswith(summary):
        raise ValueError('missing summary')
    runs[-1] = runs[-1].removesuffix(summary)
    cases = dict(zip(m.ARMS, (p.split('\n', 1) for p in runs), strict=True))
    return header, plan, cases


def projection(plan, readings):
    # Everything outside partition identifiers and the parent chain stays synthetic.
    expected, samples = FIX['fixture']()
    for old, new in [(FIX['PART'], str(plan.part)), (FIX['FS'], str(plan.fs)),
                     (FIX['DISK'], plan.expected('pre'))]:
        expected = expected.replace(old, new)
        samples = [s.replace(old, new) for s in samples]
    for i, obs in enumerate(readings):
        name, dev, seq = obs.node[1:4]
        out = []
        for line in samples[i].splitlines():
            line = line.replace('sda17', name[5:]).replace('259:0', dev)
            stage, challenge, boot, kind, rest = line.split(' ', 4)
            if kind == 'node':
                rest = f'{name} block {dev} {seq}'
            elif kind == 'sys':
                rest = f'{name[5:]} {dev.replace(":", " ")} partition 17 2048 65536 {plan.part} {seq}'
            elif kind == 'parent':
                rest = ' '.join(obs.parent)
            out.append(' '.join([stage, challenge, boot, kind, rest]) + '\n')
        samples[i] = ''.join(out)
    return expected, samples


class Controls(unittest.TestCase):
    def test_historical_scsi_topology_only(self):
        # Not pre/RAM/post receipts: other experiments on an older kernel.
        for name in ('07-dmesg-full', '16-dmesg-bootonly', '27-dmesg-guard-full'):
            raw = (ART.parent / 'pstore-mu-uefi-repro-20261231' / (name + '.txt')).read_text()
            self.assertEqual(raw.count('scsi host0: ufshcd'), 1)
            entries = re.findall(r'sd 0:0:0:(\d+): \[(sd[a-z]+)\] (\d+) (\d+)-byte logical blocks', raw)
            sizes = (123871232, 5120, 5120, 8192, 1048576, 8192)
            expected = [(str(i), 'sd' + letter, str(sizes[i]), '4096')
                        for i, letter in enumerate('abcdef')]
            self.assertEqual(sorted(entries), expected)
            self.assertIn('resolved LABEL=linux -> /dev/sda17', raw)
            self.assertNotIn('DISKSEQ=', raw)

    def test_inputs_and_argv(self):
        inputs, first, _ = records(1)
        other, second, _ = records(2)
        self.assertEqual(inputs, other)
        self.assertTrue(set(vars(first).values()).isdisjoint(vars(second).values()))
        for name, digest in [('Image', V2['image']), ('a1.cpio.gz', CPIO_SHA),
                             ('h2_early_mount.c', m.sha(m.HERE / 'h2_early_mount.c')),
                             ('h2_early_lun.c', m.sha(m.HERE / 'h2_early_lun.c')),
                             ('init', m.sha(m.HERE / 'h2_early_lun.sh'))]:
            self.assertEqual(inputs.count(digest + ' ' + name), 1)
        for index in (1, 2):
            _, plan, cases = records(index)
            for arm, (argv, _) in cases.items():
                self.assertEqual(argv, shlex.join(m.command(ART, plan, arm)))
                self.assertEqual(argv.count('format=raw,readonly=on'), 2)
                files = re.findall(r'file=([ab]\.raw),', argv)
                self.assertEqual(files, ['b.raw', 'a.raw'] if arm == 'twin' else ['a.raw', 'b.raw'])
            with self.assertRaises(ValueError):
                m.command(ART, plan, 'unknown')

    def test_continuity_and_limits(self):
        boots = set()
        for index in (1, 2):
            _, plan, cases = records(index)
            obs = {arm: m.check(record, plan, arm) for arm, (_, record) in cases.items()}
            for arm, reading in obs.items():
                boots.add(reading.mount.boot)
                # Independently encode the frozen host input, not the sysfs observation.
                serial = plan.other if arm == 'unit' else plan.storage
                unit = sha256(serial.hex.encode()).hexdigest()
                lun = 1 if arm == 'sibling' else 0
                data = f'B16 {m.CTRL} {unit} {lun} 73728 4096\n'.encode()
                self.assertEqual(reading.key, sha256(data).hexdigest())
            self.assertEqual(len({v.key for v in obs.values()}), 3)
            # Empirical only: same dev_t on different LUNs; same name and diskseq
            # after replacing the fake serial. Neither is a cross-boot identifier.
            self.assertEqual(obs['pre'].node[2], obs['sibling'].node[2])
            self.assertEqual(obs['pre'].node, obs['unit'].node)
            self.assertEqual(obs['pre'].parent, obs['twin'].parent)
        self.assertEqual(len(boots), 12)

    def test_projection(self):
        for index in (1, 2):
            _, plan, cases = records(index)
            obs = {arm: m.check(record, plan, arm) for arm, (_, record) in cases.items()}
            for arm in ('same', 'sibling', 'unit', 'twin'):
                triple = [obs[key] for key in ('pre', arm, 'post')]
                args = projection(plan, triple)
                if arm in ('sibling', 'unit'):
                    with self.assertRaisesRegex(b14.Refused, 'external LUN binding'):
                        b14.check(*args)
                else:
                    self.assertIsNone(b14.check(*args))

    def test_each_line_once_and_correct_arm(self):
        _, plan, cases = records(1)
        for arm, (_, record) in cases.items():
            rows = record.splitlines(True)
            for i, row in enumerate(rows):
                for replacement in ([], [row, row]):
                    with self.subTest(arm=arm, row=i), self.assertRaises(ValueError):
                        m.check(''.join(rows[:i] + replacement + rows[i+1:]), plan, arm)
            for other in set(m.ARMS) - {arm}:
                with self.assertRaises(ValueError):
                    m.check(record, plan, other)
            with self.assertRaises(ValueError):
                m.check(record, records(2)[1], arm)

    def test_partition_or_parent_drift(self):
        _, plan, cases = records(1)
        record = cases['pre'][1]
        for old, new in [('259:0', '259:1'), ('4096 33554432', '512 33554432'),
                         (' ro linux ', ' rw linux '), (' 10 73728', ' 11 73728'),
                         (' 73728 ', ' 73736 '), ('DISKSEQ=10', 'DISKSEQ=11'),
                         ('PARTN=17', 'PARTN=1'), ('PARTUUID=', 'PARTUUID=0'),
                         ('sda/sda17', 'sdb/sda17'), ('/0:0:0:0', '/0:0:0:1'),
                         ('/host0/', '/host1/'), ('/usb2/', '/usb3/'),
                         ('2048 65536', '256 8192'), ('DEVNAME=sda17', 'DEVNAME=sdb17'),
                         ('MINOR=0', 'MINOR=1'), ('/dev/sda17', '/dev/sdb17'),
                         (plan.storage.hex, plan.other.hex), (plan.fs.hex, plan.marker.hex),
                         ('rc=0', 'rc=1'), (plan.digest, '1' * 64)]:
            self.assertIn(old, record)
            with self.subTest(field=old), self.assertRaises(ValueError):
                m.check(record.replace(old, new), plan, 'pre')
        # If diskseq changes only across switch_root, each view is locally coherent.
        a, b = record.split('no_xdev=same\n', 1)
        b = b.replace(' 10 ', ' 11 ').replace('DISKSEQ=10', 'DISKSEQ=11')
        with self.assertRaisesRegex(ValueError, 'switch drift'):
            m.check(a + 'no_xdev=same\n' + b, plan, 'pre')


if __name__ == '__main__':
    unittest.main()
