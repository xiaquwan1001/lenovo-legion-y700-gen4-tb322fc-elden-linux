#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Replay the six B10 transcripts without any VM, block devices or build inputs."""
from pathlib import Path
import re
import struct
import unittest

import h2_early_cut as b10
from h2_early_cut import b7, one, uid

DATA = Path(__file__).resolve().parents[1] / 'reports/artifacts/h2-c1-early-cut-20270101'
HEX = r'[a-f0-9]{64}'
WRITERS = {
    's1': 'f11beeb4-0e22-485d-849e-4a1c39fdde76', 's2': '22427bb4-36c4-4f5f-a81c-3cdc5192fa99',
    'w1': '0d9c82c7-f1c5-44fd-8bb4-3560e2c6c89e', 'w2': 'cf4b9465-7835-427f-8af6-16f9245b1833',
    'j1': '187fb904-207d-4614-969f-37c15896891f', 'j2': '56577464-13e1-4047-83d3-ceeacab2fb4f',
}


def load(name):
    head, *parts = (DATA / (name + '.txt')).read_text().split('B10 phase=')
    challenge, fs, plan = one(rf'B10 expected cut={name[0]} challenge=({b7.UID}) fs=({b7.UID}) plan=([a-f0-9]+)', head)
    source = b7.Round(challenge, fs)
    b7.need(source.plan().hex() == plan, 'plan')
    return source, dict(zip(b10.PHASES, parts, strict=True))


def split(part):
    start = re.search(r'^(?:B5 guest_boot_id=|B7 boot=)', part, re.M).start()
    end = part.index('B10 rc=')
    return part[:start], part[start:end], int(one(r'B10 rc=(-?\d+) disk_after=' + HEX, part))


class CutTest(unittest.TestCase):
    def test_rounds(self):
        ids = set()
        for name, writer in WRITERS.items():
            cut = name[0]
            source, parts = load(name)
            ids.update((uid(source.challenge), uid(source.fs)))
            before = None
            initrds, results = {}, {}
            for phase, part in parts.items():
                action, block, _ = b10.PHASES[phase]
                with self.subTest(name=name, phase=phase):
                    disk = one(rf'{phase} disk_before=({HEX})', part)
                    if before:
                        self.assertEqual(disk, before)
                    before = one(rf'B10 rc=-?\d+ disk_after=({HEX})', part)
                    self.assertEqual(before == disk, block == 'ro')
                    option = 'on' if block == 'ro' else 'off'
                    self.assertIn('format=raw,readonly=' + option + ',cache=writeback', part)
                    initrd = one(rf'({HEX}) b10\.cpio\.gz', part)
                    self.assertEqual(initrd, initrds.setdefault(action, initrd))
                    tty, hvc, rc = split(part)
                    boot = b10.observation(phase, source.fs, tty, hvc, rc, journal=cut == 'j')
                    ids.add(uid(boot))
                    pending = phase in ('writer', 'raw', 'locked')
                    flags = '0x22c6 ro_compat=0x1046b' if pending else '0x22c2 ro_compat=0x46b'
                    self.assertIn(f'incompat={flags} last_orphan=0 errors=0', part)
                    if phase == 'prepare':
                        setup = boot
                    elif phase == 'writer':
                        self.assertEqual(boot, writer)
                        first, last = map(int, one(r'B10 host_seen_ns=(\d+) reaped_ns=(\d+)', tty))
                        self.assertLess(first, last)
                        original = before
                        target = b10.expected(source, setup, tty, hvc, cut)
                    elif phase != 'locked':
                        raw = b7.slots(hvc)
                        kind = b10.classify(raw, target)
                        self.assertIn(f'B10 visible={kind} file_sha256={b7.digest(raw).hex()}', part)
                        results[phase] = kind
            want_raw = 'event' if cut == 's' else 'seed'
            want_end = 'seed' if cut == 'w' else 'event'
            self.assertEqual(results, dict(raw=want_raw, recovery=want_end, reopen=want_end))
            self.assertIn(f'B10 original={original} raw={want_raw} recovery={want_end} guests=6', parts['reopen'])
            self.assertIn('B10 journal=b7.raw super=11 start=0 ', parts['reopen'])
        self.assertEqual(len(ids), 6 * (6 + 2))

    def test_journal_positive_and_empty_controls(self):
        for name in WRITERS:
            _, parts = load(name)
            tail = parts['reopen']
            home, changed = one(r'B10 home=(\d+) changed=([0-9,]+)', tail)
            self.assertEqual(home in changed.split(','), name[0] == 'j')
            data = re.findall(rf'^B10 journal_data=(\d+) physical=\d+ file_sha256=({HEX})$', tail, re.M)
            self.assertEqual([x[0] for x in data], re.findall(rf'^  FS block {home} logged at journal block (\d+) ',
                                                             tail, re.M))
            if name[0] == 'j':
                restored = b7.slots(tail)
                versions = [restored] if name == 'j1' else [restored[:512] + b7.ZERO, restored]
                self.assertEqual([x[1] for x in data], [b7.digest(v).hex() for v in versions])
                self.assertIn(f'Found expected sequence {4 + len(versions)}, type 2 (commit block)', tail)
            else:
                self.assertFalse(data)
        self.assertIn('saved.raw super=11 start=0', load('w1')[1]['reopen'])
        self.assertIn('Found expected sequence 5, type 2 (commit block)', load('w2')[1]['reopen'])

    def test_receipt_must_be_complete_unique_and_match_the_arm(self):
        for name in ('s1', 'w1', 'j1'):
            source, parts = load(name)
            setup = one(rf'B7 boot=({b7.BOOT}) kernel=\S+', parts['prepare'])
            tty, hvc, _ = split(parts['writer'])
            with self.assertRaises(ValueError):
                b10.expected(source, setup, tty.replace(uid(WRITERS[name]).hex(), source.fs), hvc, name[0])
            receipt = hvc.splitlines(keepends=True)[-1]
            for cut, pattern in b10.RECEIPTS.items():
                self.assertEqual(bool(re.search('^' + pattern + '\n', hvc, re.M)), cut == name[0])
                if cut != name[0]:
                    with self.assertRaises(ValueError):
                        b10.expected(source, setup, tty, hvc, cut)
            for bad in (hvc[:-1], hvc + receipt, hvc.removesuffix(receipt), hvc + 'Alarm clock\nB6 incomplete\n',
                        hvc.replace(' open\n', ' detached\n'), re.sub(r'written_us=\d+', 'written_us=1', hvc),
                        hvc.replace('NRestarts=0', 'NRestarts=1', 1)):
                with self.assertRaises(ValueError):
                    b10.expected(source, setup, tty, bad, name[0])

    def test_no_unmount_or_mount_mode_substitution(self):
        source, parts = load('s1')
        for phase in ('writer', 'locked', 'raw', 'recovery'):
            tty, hvc, rc = split(parts[phase])
            bad = [('', hvc, rc), (tty, hvc.replace('BLKROGET=', 'missing='), rc),
                   (tty, hvc, 0 if rc else -9), (tty + 'I/O error', hvc, rc)]
            if phase == 'writer':
                bad.append((tty + 'unmounting filesystem', hvc, rc))
            if phase == 'recovery':
                bad.append((tty.replace('recovery complete', ''), hvc, rc))
            if phase == 'locked':
                bad.append((tty, hvc.replace('EROFS', 'EIO'), rc))
            for args in bad:
                with self.assertRaises(ValueError):
                    b10.observation(phase, source.fs, *args)

    def test_no_gap_or_foreign_suffix(self):
        target = b7.slots(load('s1')[1]['raw'])
        self.assertEqual(b10.classify(target[:512] + b7.ZERO, target), 'claim')
        for bad in (target[:-1], target[:256] + b7.ZERO + target[512:], bytes(768),
                    target[:512] + b7.slots(load('s2')[1]['raw'])[512:]):
            with self.assertRaises(ValueError):
                b10.classify(bad, target)

    def test_recovery_bit_not_clean_or_sufficient(self):
        fs = load('s1')[0].fs
        sb = bytearray(1024)
        sb[0x68:0x78] = uid(fs)
        struct.pack_into('<HH', sb, 0x38, 0xef53, 1)
        sb[0x18], sb[0x5c], sb[0x60], sb[0x66] = 2, 4, 4, 1
        b7.check_super(sb, fs, pending=True)
        with self.assertRaises(ValueError):
            b7.check_super(sb, fs)
        for offset in (0x38, 0x3a, 0x60, 0x68, 0xe8, 0x194):
            bad = sb.copy()
            bad[offset] ^= 4
            with self.assertRaises(ValueError):
                b7.check_super(bad, fs, pending=True)


if __name__ == '__main__':
    unittest.main()
