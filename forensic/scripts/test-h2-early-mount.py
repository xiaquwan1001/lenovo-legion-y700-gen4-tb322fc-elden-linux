#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Replay B15 console records and project their ID pairs onto B14 synthetic data."""
import re
import runpy
import shlex
import tempfile
import unittest
from pathlib import Path
from uuid import UUID

import h2_early_mount as m
import h2_early_root as b14

ART = m.HERE.parent / 'reports/artifacts/h2-c1-early-mount-20270102'


def records(index):
    text = (ART / f'set{index}.txt').read_text()
    inputs, *parts = re.split('(?=^qemu-system-aarch64 )', text, flags=re.M)
    fs, challenge, disk = re.findall(r'^B15 fs=(\w+) challenge=(\w+) disk=(\w+)$', inputs, re.M)[0]
    args = UUID(fs), UUID(challenge), disk
    summary = 'B15 direct=continuous bind-root=changed bind-file=covered replace=changed\n'
    if not parts[-1].endswith(summary):
        raise ValueError('missing summary')
    parts[-1] = parts[-1].removesuffix(summary)
    return inputs.splitlines(), args, dict(zip(m.ARMS, (p.split('\n', 1) for p in parts), strict=True))


class Controls(unittest.TestCase):
    def test_inputs_and_argv(self):
        inputs, args, cases = records(1)
        other, anchors, again = records(2)
        self.assertEqual(inputs[:8], other[:8])
        self.assertTrue(set(args).isdisjoint(anchors))
        for name, value in [('Image', m.V2['image']), ('a1.cpio.gz', m.b5.CPIO_SHA),
                            ('h2_early_mount.c', m.sha(m.HERE / 'h2_early_mount.c')),
                            ('init', m.sha(m.HERE / 'h2_early_mount.sh'))]:
            self.assertEqual(inputs.count(value + ' ' + name), 1)
        with tempfile.TemporaryDirectory() as td:
            work = Path(td)
            with self.assertRaises(ValueError):
                m.command(work, 'direct')
            with (work / 'b7.raw').open('xb') as f:
                f.truncate(32 << 20)
            for arm in m.ARMS:
                expected = shlex.join(m.command(work, arm))
                self.assertEqual(cases[arm][0], expected)
                self.assertEqual(again[arm][0], expected)
            with self.assertRaises(ValueError):
                m.command(work, 'rw')

    def test_replay_both_sets(self):
        boots = set()
        for index in (1, 2):
            _, args, cases = records(index)
            for arm, (_, record) in cases.items():
                a, b = m.check(record, arm, *args)
                boots.add(a.boot)
                # Empirical result, not a prediction that every umount reuses this ID.
                if arm == 'replace':
                    self.assertEqual(a.root[0], b.root[0])
                    self.assertNotEqual(a.root[1], b.root[1])
                for other in set(m.ARMS) - {arm}:
                    with self.assertRaises(ValueError):
                        m.check(record, other, *args)
                with self.assertRaises(ValueError):
                    m.check(record, arm, *records(3 - index)[1])
        self.assertEqual(len(boots), 8)

    def test_projection_into_synthetic_b14(self):
        fixture = runpy.run_path(str(m.HERE / 'test-h2-early-root.py'))['fixture']
        for index in (1, 2):
            _, args, cases = records(index)
            for arm, (_, record) in cases.items():
                a, b = m.check(record, arm, *args)
                # Only mount IDs and the namespace inode come from QEMU. Do not
                # pass a read-only /dev/vda as a production partition.
                plan, (pre, ram, post) = fixture()
                ram = ram.replace(' 32 ', f' {b.root[0]} ').replace('4026531832', a.namespace)
                ram = ram.replace('2147483680', b.root[1])
                rows = ram.splitlines(True)
                for n, line in enumerate(rows):
                    if ' origin ' in line or ' file ' in line:
                        mid, unique = (a.root if ' origin ' in line else b.file)[:2]
                        rows[n] = line.replace(f' {b.root[0]} ', f' {mid} ').replace(b.root[1], unique)
                sample = [pre, ''.join(rows), post]
                if arm == 'direct':
                    self.assertIsNone(b14.check(plan, sample))
                else:
                    with self.assertRaises(b14.Refused):
                        b14.check(plan, sample)

    def test_required_once(self):
        _, args, cases = records(1)
        for arm, (_, record) in cases.items():
            lines = record.splitlines(True)
            for i, row in enumerate(lines):
                for replacement in ([], [row, row]):
                    with self.subTest(arm=arm, i=i), self.assertRaises(ValueError):
                        m.check(''.join(lines[:i] + replacement + lines[i+1:]), arm, *args)

    def test_wrong_observations(self):
        _, args, cases = records(1)
        for arm, (_, record) in cases.items():
            before, after = record.split('B15 path=/ ')
            for old, new in [('boot=', 'boot=0'), ('pid1_mnt=4026531832', 'pid1_mnt=4026531833'),
                             ('mid=31', 'mid=32') if arm != 'bind-root' else ('mid=32', 'mid=31'),
                             ('unique=', 'unique=0'), ('dev=254:0', 'dev=254:1'), ('ino=24', 'ino=25'),
                             ('ro_ext4=', 'ro_ext4=0'), ('challenge=', 'challenge=0'),
                             ('ro,norecovery', 'ro'), ('/dev/vda', '/dev/vdb'), ('/proc ', '/dev '),
                             ('no_xdev=', 'no_xdev=wrong'), ('rc=0', 'rc=1'), ('disk=', 'disk=0')]:
                self.assertIn(old, after)
                with self.subTest(arm=arm, field=old), self.assertRaises(ValueError):
                    m.check(before + 'B15 path=/ ' + after.replace(old, new, 1), arm, *args)
            if arm != 'direct':
                with self.assertRaises(ValueError):
                    m.check(record.replace('arm=' + arm, 'arm=direct'), 'direct', *args)


if __name__ == '__main__':
    unittest.main()
