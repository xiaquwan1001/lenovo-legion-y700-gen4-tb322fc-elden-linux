#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Replay both B13 pairs and mutate evidence, without local caches or QEMU."""
import csv
import re
import shlex
import unittest

import h2_early_handoff as h

ART = h.HERE.parent / 'reports/artifacts/h2-c1-early-handoff-20270101'
ARMS = ('keep', 'cover')


def pair(name):
    data = (ART / name).read_text()
    first, second = (shlex.join(h.command(None, mode)) + '\n' for mode in ARMS)
    if not data.startswith(first) or data.count(second) != 1:
        raise ValueError('wrong guest commands')
    return data[len(first):].split(second)


class Handoff(unittest.TestCase):
    def test_sources(self):
        src = h.INIT.read_bytes()
        self.assertEqual(src, (h.ROOT / 'distro/packaging/elden-userland/files/init').read_bytes())
        snippet = h.mount_script(src).encode()
        inputs = (ART / 'inputs.txt').read_text().splitlines()
        for row in [h.SOURCE + ' distro/initramfs/init = elden-userland/files/init 35482',
                    h.PACKED + ' ramdisk/init 34584',
                    h.BUNDLE['sha'](snippet) + ' b13-mounts (212:227,230:235)',
                    h.V2['image'] + ' Image', h.b5.CPIO_SHA + ' a1.cpio.gz',
                    h.sha(h.HERE / 'h2_early_handoff.sh') + ' init',
                    h.BUNDLE['sha'](h.UNIT.encode()) + ' b13-unit',
                    h.BUNDLE['sha'](h.PAYLOAD.encode()) + ' b13-payload']:
            self.assertEqual(inputs.count(row), 1)
        for line in (69, 212, 215, 235, 356, 488, 685):
            lines = src.splitlines(keepends=True)
            lines[line - 1] = b'# drift\n'
            with self.assertRaises(ValueError):
                h.mount_script(b''.join(lines))
        with self.assertRaises(ValueError):
            h.mounts(src, src)  # package is not the newer disk copy

    def test_disk_excerpt_scope(self):
        coverage = h.ROOT / 'kernel/usb/reports/artifacts/dwc3-v19-h2-c1-a4-boot-evidence-20270101/coverage.tsv'
        with coverage.open() as f:
            sums = {row['boot8']: row['sha256_jsonl'] for row in csv.DictReader(f, delimiter='\t')}
        text = (ART / 'disk.txt').read_text()
        for boot in ('df67ec67', 'bcf466a1'):
            self.assertEqual(text.count(boot + '.jsonl sha256=' + sums[boot]), 1)
        self.assertEqual(text.count(f'newinit: /init size=35482 sha={h.SOURCE[:12]} shebang=#!/bin/sh'), 2)
        self.assertNotIn(h.PACKED[:12], text)

    def test_pairs(self):
        ids = set()
        for name in ('pair1.txt', 'pair2.txt'):
            for mode, record in zip(ARMS, pair(name), strict=True):
                ids.add(h.check(record, mode))
                other = 'cover' if mode == 'keep' else 'keep'
                for wrong in (record, record.replace('arm=' + mode, 'arm=' + other)):
                    with self.assertRaises(ValueError):
                        h.check(wrong, other)
        self.assertEqual(len(ids), 4)

    def test_each_row_required_once(self):
        for mode, record in zip(ARMS, pair('pair1.txt'), strict=True):
            lines = record.splitlines(keepends=True)
            for n in range(len(lines)):
                for patch in ([], [lines[n], lines[n]]):
                    with self.assertRaises(ValueError, msg=(mode, n)):
                        h.check(''.join(lines[:n] + patch + lines[n+1:]), mode)

    def test_keep_requires_all_layers(self):
        keep, _ = pair('pair1.txt')
        other, _ = pair('pair2.txt')
        for old, new in [('root=3:1', 'root=31:1'), ('run=30:1', 'run=30:2'),
                         ('tmpfs /run ', 'tmpfs /run/user '), ('marker=', 'marker=stale'),
                         ('/run/b13-marker 30:5', '/run/b13-marker 30:8'), ('seen=', 'seen=old'),
                         ('../b13-observe.service', '../other.service'), ('30:7 755', '30:7 644'),
                         (h.BUNDLE['sha'](h.PAYLOAD.encode()), '0' * 64), ('peer_pid=1', 'peer_pid=9'),
                         ('FragmentPath=/run/', 'FragmentPath=/etc/'), ('LoadState=loaded', 'LoadState=error'),
                         ('systemd-udevd.service', 'other.service'), ('B13 rc=0', 'B13 rc=timeout')]:
            self.assertIn(old, keep)
            with self.assertRaises(ValueError, msg=old):
                h.check(keep.replace(old, new, 1), 'keep')
        with self.assertRaises(ValueError):
            h.check(keep.partition('B13 audit')[0] + 'B13 audit' + other.partition('B13 audit')[2], 'keep')

    def test_cover_requires_positive_control(self):
        keep, cover = pair('pair1.txt')
        for old, new in [('run=32:1', 'run=30:1'), ('/run/b13-marker absent', '/run/b13-marker 32:5 644'),
                         ('NoSuchUnit', 'AccessDenied'), ('peer_uid=0', 'peer_uid=1000'),
                         ('/usr/lib/systemd/system/systemd-udevd', '/run/systemd/system/systemd-udevd')]:
            self.assertIn(old, cover)
            with self.assertRaises(ValueError, msg=old):
                h.check(cover.replace(old, new), 'cover')
        for source, dest, mode in [(keep, cover, 'cover'), (cover, keep, 'keep')]:
            result = re.search('B13 GetUnit b13-observe.*', source)[0]
            with self.assertRaises(ValueError):
                h.check(re.sub('B13 GetUnit b13-observe.*', result, dest), mode)


if __name__ == '__main__':
    unittest.main()
