#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""A4.C interrupted evidence: disposable roots and sparse regular files only."""
from pathlib import Path
import runpy
import shutil
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch
import zlib

from h2_ufs_late_frame import FRAME

HERE = Path(__file__).resolve().parent
runner = runpy.run_path(str(HERE / 'hs-mux-h2-ufs-healthy-runner-test.py'))
r, put, A = (runner[k] for k in ('r', 'put', 'A'))
UNIT = 'TESTONLY'


def change(slot, at, *, crc=True):
    raw = bytearray(slot)
    raw[at] ^= 1
    if crc:
        at = FRAME.size - 4
        raw[at:at+4] = zlib.crc32(raw[:at]).to_bytes(4, 'little')
    return bytes(raw)


class Interrupted(unittest.TestCase):
    def setUp(self):
        self.root = Path(self.enterContext(tempfile.TemporaryDirectory()))
        self.snap = self.root / 'review'
        self.path = self.snap / 'inspection.bin'
        self.fake = self.root / 'disposable'
        self.fake.mkdir()
        A['fixtures'](self.fake, 'normal', r.SIZE)
        self.part = self.fake / 'dev/sda15'
        self.source = r.inspection.script(r.guard_source(), r.PROD)
        self.assertEqual(self.source.count('[ -b '), 2)
        self.assertNotRegex(self.source, r'\b(?:of=|insmod|restore|reboot|fastboot|ssh|scp|systemctl)')
        script = runner['private'](self.source.replace('[ -b ', '[ -f '), self.fake)
        # Undo the synthetic path prefix only for the exported geometry.
        script = script.replace('"$geometry"', '"${geometry#"$D"}"').replace(
            ' $bytes ' + str(self.fake) + '/dev/sda $disk', ' $bytes /dev/sda $disk')
        put(self.fake / 'inspect.sh', script)
        put(self.fake / 'uts', r.PROD)
        put(self.fake / 'proc/cmdline', 'androidboot.serialno=TESTONLY androidboot.slot_suffix=_b')
        self.configure('C0', 1)

    def configure(self, label, n):
        d = self.d = runner['private_control'](self.root, label, n)
        self.pre = r.h.C1['gate'](d, 'pre')
        self.prod = r.h.C1['gate'](d, 'restored')
        self.token = (d / 'challenge.txt').read_text().strip()
        self.plan = r.digest(d / 'rollback.txt')
        self.arm, self.line = ((d / (name + '.bin')).read_bytes() for name in ('arm', 'line'))
        self.snap.mkdir(exist_ok=True)
        (d / 'restored.txt').replace(self.snap / 'restored.txt')
        # No GO, reboot or completed-round data required at observer failure.
        allowed = {'pre.txt', 'pre-userspace.txt', 'post.txt', 'ram.txt', 'ram-userspace.txt', 'ram-cmdline.txt',
                   'window.txt', 'challenge.txt', 'arm.bin', 'arm.receipt', 'post-arm.txt', 'guard.sh', 'input.txt',
                   'rollback.txt', 'sector', 'gpt0-primary.bin', 'gpt0-backup.bin', 'part.backup.img', 'part.orig.sha256'}
        for p in d.iterdir():
            if p.name not in allowed:
                shutil.rmtree(p) if p.is_dir() else p.unlink()
        window = d / 'window.txt'
        self.complete = window.read_text().split('RESTORE ')[0]
        put(window, self.complete.split('PASS trace armed')[0])
        put(self.fake / 'proc/sys/kernel/random/boot_id', self.prod)

    def scan(self, slot, *, fail=False):
        with self.part.open('r+b') as f:
            f.write(slot)
        env = dict(PATH=str(self.fake / 'bin'), D=str(self.fake), CASE='normal', P=str(self.part))
        p = subprocess.run(['sh', 'inspect.sh', UNIT, self.prod, self.token], cwd=self.fake,
                           env=env, timeout=10, capture_output=True)
        self.assertEqual((self.fake / 'events').read_bytes(), b'')
        if fail:
            self.assertNotEqual(p.returncode, 0)
            self.assertEqual(p.stdout, b'')
        else:
            self.assertEqual(p.returncode, 0, p.stderr)
            put(self.path, p.stdout)
        return p.stdout

    def review(self):
        return r.inspect(self.d, self.snap, UNIT, self.prod, self.plan)

    def test_archived_probes_are_not_device_identities(self):
        records = r.h.A3['ART'] / 'dwc3-v19-h2-c1-a4-c-20270101/inspection-qemu.txt'
        lines = records.read_text().splitlines()
        expected = ['STRICT-LINE', 'ORIGINAL', 'ARM', 'ORIGINAL', 'DRIFT', 'DRIFT']
        scans = [s.split() for s in lines if s.startswith('SCAN ')]
        self.assertEqual([s[3] for s in scans], expected * 3)
        _, excluded = r.h.inputs()
        self.assertEqual(len(excluded), 193)
        self.assertTrue(all(s[4] in excluded and s[5] == 'WRITE=0' for s in scans))
        for row in scans[6:]:
            ops = row[-1].removeprefix('ops=').split(',')
            self.assertEqual(ops[-2:], ['00:35*1', 'd0:1b*1'])
            self.assertNotIn('2a', [op.split(':')[1].split('*')[0] for op in ops])
        recorded = scans[-1][4]
        gate = self.snap / 'restored.txt'
        put(gate, gate.read_text().replace(self.prod, recorded))
        self.prod = recorded
        put(self.fake / 'proc/sys/kernel/random/boot_id', recorded)
        self.scan(self.arm)
        with self.assertRaisesRegex(ValueError, 'historical'):
            self.review()

    def test_template_and_original_digest(self):
        plan, orig = self.d / 'rollback.txt', self.d / 'part.orig.sha256'
        original = plan.read_text()
        def check():
            r.backup(self.d, self.pre, self.token, UNIT)
        check()
        for key, old, new in [('missing-instructions', '\n'.join(original.splitlines()[4:7]) + '\n', ''),
                              ('wrong-offset', 'offset 0', 'offset 4096'), ('wrong-count', '[0:4096]', '[0:8192]'),
                              ('wrong-device', 'to /dev/sda15', 'to /dev/sda16'),
                              ('extra-comment', original, original + '# stale rollback\n')]:
            self.assertIn(old, original)
            put(plan, original.replace(old, new))
            with self.subTest(case=key), self.assertRaisesRegex(ValueError, 'rollback scope'):
                check()
        put(plan, original)
        orig.rename(self.root / 'saved')
        with self.assertRaises(ValueError):
            check()
        put(orig, 'f' * 64 + '\n')
        with self.assertRaisesRegex(ValueError, 'original digest'):
            check()
        orig.unlink()
        orig.symlink_to(self.root / 'saved')
        with self.assertRaises(ValueError):
            check()

    def test_observer_stop_and_sigkill(self):
        for slot, state in ((self.arm, 'ARM'), (self.line, 'STRICT-LINE'),
                            (change(self.line, 1), 'DIAGNOSTIC'), (change(self.line, 68), 'NONSTRICT-LINE')):
            self.scan(slot)
            self.assertEqual(self.review(), state)
        put(self.d / 'STOP.txt', 'STOP phase=observers rc=1')
        self.scan(self.arm)
        self.assertEqual(self.review(), 'ARM')
        for plan, expect in [(self.plan, 'snapshot=ARM'), ('f' * 64, 'incomplete or conflicting')]:
            p = subprocess.run([sys.executable, '-B', r.__file__, 'inspect', self.d, self.snap, UNIT, self.prod, plan],
                               capture_output=True, text=True, timeout=10)
            self.assertEqual((p.returncode, p.stdout), (1, ''))
            self.assertTrue(p.stderr.startswith('VETO: ' + expect), p.stderr)
            for private in (str(self.root), UNIT, self.prod, self.token, plan):
                self.assertNotIn(private, p.stderr)
        self.assertEqual((self.d / 'STOP.txt').read_text(), 'STOP phase=observers rc=1')
        self.assertFalse((self.d / 'control.json').exists())
        self.assertFalse((self.d / 'restore.intent').exists())
        with self.assertRaisesRegex(ValueError, 'round'):
            r.assemble(self.d, UNIT)

    def test_interrupted_journal(self):
        self.scan(self.line)
        journal = self.d / 'window.txt'
        short = journal.read_text()
        line = self.d / 'line.bin'
        put(line, self.line)
        # Every prefix from durable ARM to a lost pre-restore acknowledgement
        # can occur. Test the parser without hashing 120 MiB for every cut.
        ram = r.h.A3['one'](r'^boot_id=(\S+)$', (self.d / 'ram.txt').read_text(), 'ram')
        events = self.complete.splitlines()[len(short.splitlines()) - 1:]
        for stop in range(1, len(events) + 1):
            r.interrupted_events(events[:stop], events[3], ram, self.prod, self.token, self.arm, self.line)
        put(journal, self.complete)
        self.assertEqual(self.review(), 'STRICT-LINE')
        failed = ''.join(s for s in self.complete.splitlines(keepends=True) if not s.startswith(('GO ', 'AUTO ')))
        put(journal, failed.replace('SSH rc=0', 'SSH rc=255'))
        self.assertEqual(self.review(), 'STRICT-LINE')  # storage only, no GO or reboot verdict
        for bad in (short.replace('NCM SSH boot=', 'NCM SSH boot=stale-'), short.replace('bridge=held', 'bridge=free'),
                    short + f'NCM SSH boot={self.pre} after 1 s\n', short + f'AUTO {self.pre}\n',
                    short.replace('1516/1516', '0/1516'), short + 'LINE bad\n',
                    short.replace('gen=2', 'gen=3'), short.replace('lock=1 port=1-7', 'lock=1 port=1-8'),
                    short.replace('target=wlan0', 'target=usb0'), self.complete.replace('GO ', 'GO stale-'),
                    self.complete.replace('LINE ', 'LINE stale-'), self.complete.replace('after 31 s', 'after 191 s')):
            self.assertNotIn(bad, (short, self.complete))
            put(journal, bad)
            with self.subTest(case=bad[-50:]), self.assertRaises(ValueError):
                self.review()
        put(journal, self.complete)
        line.unlink()
        with self.assertRaisesRegex(ValueError, 'interrupted events'):
            self.review()

    def test_restore_interruption_never_retries(self):
        self.scan(self.line)
        for name in ('restore.intent', 'restore.txt'):
            p = self.d / name
            put(p, '')
            with self.assertRaisesRegex(ValueError, 'possible previous restore'):
                self.review()
            p.unlink()
        put(self.d / 'restore.intent', 'partial')
        original = (self.d / 'sector').read_bytes()
        self.scan(original)
        self.assertEqual(self.review(), 'ORIGINAL')
        self.scan(self.line[:112] + original[112:])
        with self.assertRaises(ValueError):
            self.review()
        self.assertEqual((self.d / 'restore.intent').read_text(), 'partial')

    def test_forged_frame_with_matching_full_hash(self):
        # Real file readback: every corrupted frame also has the correct full hash.
        for slot in (change(self.arm, 36), change(self.line, 0), change(self.line, 4), change(self.line, 20),
                     change(self.line, 150), change(self.line, 511), change(self.line, 36, crc=False), bytes(512)):
            self.scan(slot)
            with self.subTest(prefix=slot[:4]), self.assertRaisesRegex(ValueError, 'unknown frame'):
                self.review()
        self.scan(self.line)
        put(self.d / 'line.bin', self.arm)
        with self.assertRaisesRegex(ValueError, 'changed since production'):
            self.review()

    def test_scan_identity_and_layout(self):
        raw = self.scan(self.arm)
        half, second = raw[:len(raw)//2], raw[len(raw)//2:]
        self.assertTrue(half.startswith(b'inspect-v2/1 '))
        self.assertEqual(second, half.replace(b'inspect-v2/1 ', b'inspect-v2/2 ', 1))
        at = half.index(b'\n', half.index(b'\n')+1) + 1
        for pos in (0, half.index(self.prod.encode()), half.index(self.token.encode()),
                    half.index(r.sha(UNIT.encode()).encode()), half.index(b'8:15'), at, at+6*4096):
            put(self.path, change(half, pos, crc=False) + change(second, pos, crc=False))
            with self.subTest(pos=pos), self.assertRaises(ValueError):
                self.review()
        for broken in (half, half * 2, second * 2, second + half, raw[:-1], raw + b'x', raw * 2,
                       change(raw, -1, crc=False), raw.replace(b'inspect-v2/1 ', b'inspect-v1 ').replace(
                           b'inspect-v2/2 ', b'inspect-v1 ')):
            put(self.path, broken)
            with self.assertRaisesRegex(ValueError, 'inspection file|inconsistent scans'):
                self.review()
        put(self.path, raw)
        for serial, prod in [(UNIT, self.pre), ('OTHERDEV', self.prod), (UNIT, A['TOKEN'])]:
            with self.assertRaises(ValueError):
                r.inspect(self.d, self.snap, serial, prod, self.plan)
        for name in ('arm.bin', 'arm.receipt', 'post-arm.txt', 'part.backup.img', 'gpt0-primary.bin', 'sector'):
            p = self.d / name
            p.rename(self.root / 'missing')
            with self.subTest(missing=name), self.assertRaises((OSError, ValueError)):
                self.review()
            (self.root / 'missing').rename(p)
        self.path.rename(self.root / 'saved')
        self.path.symlink_to(self.root / 'saved')
        with self.assertRaisesRegex(ValueError, 'unsafe private evidence'):
            self.review()

    def test_production_gates_and_neighbours(self):
        for name in ('sys/module/h2_blk_late', 'sys/kernel/debug/usb/a600000.usb/h2_hold',
                     'sys/fs/pstore/console', 'sys/class/block/sda/sda15/holders/dm-1'):
            p = self.fake / name
            put(p, '')
            self.scan(self.arm, fail=True)
            p.unlink()
        for pos in (512, 4095, r.SIZE - 1):
            with self.part.open('r+b') as f:
                f.seek(pos)
                original = f.read(1)
                f.seek(pos)
                f.write(b'X')
            self.scan(self.arm)
            with self.subTest(offset=pos), self.assertRaisesRegex(ValueError, 'outside slot'):
                self.review()
            with self.part.open('r+b') as f:
                f.seek(pos)
                f.write(original)
        self.scan(self.arm)
        self.assertEqual(self.review(), 'ARM')

    def test_c1_requires_released_c0_originals(self):
        shutil.rmtree(self.d)
        with patch.dict(r.OBSERVERS, {k: r.sha(k.encode()) for k in r.OBSERVERS}):
            old = runner['private_control'](self.root, 'C0', 1)
            r.close_round(old, UNIT)
            self.configure('C1', 3)
            self.scan(self.line)
            with self.assertRaisesRegex(ValueError, 'transcript'):
                self.review()
            with (old / 'window.txt').open('a') as f:
                f.write(f'RELEASE boot={self.pre} bridge=free lease=free\n')
            self.assertEqual(self.review(), 'STRICT-LINE')
            journal = self.d / 'window.txt'
            orig = journal.read_text()
            put(journal, orig.replace('host=fixture', 'host=other'))
            with self.assertRaisesRegex(ValueError, 'C0 chain'):
                self.review()
            put(journal, orig)
            (old / 'sector').unlink()
            with self.assertRaises(ValueError):
                self.review()


if __name__ == '__main__':
    unittest.main(verbosity=2)
