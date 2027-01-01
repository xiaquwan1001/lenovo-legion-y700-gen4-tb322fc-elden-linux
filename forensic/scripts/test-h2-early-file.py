#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Replay B7 from the three checked-in console captures. No VM or disk required."""
from dataclasses import replace
import re
import struct
import unittest
import zlib

import h2_early_file as b7

DATA = b7.HERE.parent / 'reports/artifacts/h2-c1-early-file-20270101'
HEX = r'[0-9a-f]{64}'


def load(name):
    text = (DATA / (name + '.txt')).read_text()
    head, *parts = text.split('B7 phase=')
    challenge, fs, plan = b7.one(rf'B7 expected challenge=({b7.UID}) fs=({b7.UID}) plan=([0-9a-f]+)', head)
    round_ = b7.Round(challenge, fs)
    b7.need(plan == round_.plan().hex(), 'unexpected plan')
    boots = [b7.one(rf'(?:B7 boot|B5 guest_boot_id)=({b7.BOOT})(?: kernel=\S+)?', p) for p in parts]
    return round_, parts, boots


class FileTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.round, parts, boots = load('run1')
        cls.setup, cls.writer, cls.reader = boots[:3]
        cls.hvc, cls.read = parts[1:3]
        cls.raw = b7.slots(cls.read)
        cls.seed, cls.claim, cls.post = (cls.raw[i:i+256] for i in (0, 256, 512))

    def reject(self, **changes):
        params = dict(round_=self.round, setup=self.setup, hvc=self.hvc, reader=self.reader, raw=self.raw)
        with self.assertRaises(ValueError):
            b7.validate(**(params | changes))

    def test_captures(self):
        seen = set()
        for name in ('run1', 'run2', 'late'):
            late = name == 'late'
            plan, parts, boots = load(name)
            roles = ['prepare', 'late' if late else 'write', 'read', 'reuse', 'read']
            if name == 'run1':
                roles += ['wrong-fs', 'truncated']
                self.assertNotEqual(b7.one('B7 refuse fs expected=(' + b7.UID + ')', parts[5]), plan.fs)
                self.assertIn('B7 refuse size=767\nB7 incomplete', parts[6])
                self.assertNotIn('B7 slot', parts[5] + parts[6])
            self.assertEqual([p.split()[0] for p in parts], roles)
            self.assertIn('B7 refuse occupied detached\nB6 incomplete', parts[3])
            self.assertNotIn('B7 claim boot=', parts[3])
            previous = None
            initrds = []
            for role, boot, part in zip(roles, boots, parts, strict=True):
                self.assertNotIn(b7.uid(boot), seen)
                seen.add(b7.uid(boot))
                initrds.append(b7.one(rf'({HEX}) b7\.cpio\.gz', part))
                before = b7.one(rf'\S+ disk_before=({HEX})', part)
                after = b7.one(rf'B7 rc=0 disk_after=({HEX})', part)
                if previous and role != 'truncated':
                    self.assertEqual(previous, before)
                if role in ('read', 'truncated', 'wrong-fs'):
                    self.assertIn('readonly=on', part)
                    self.assertEqual(before, after)
                previous = after
            self.assertEqual(initrds[1:3], initrds[3:5])
            tty, boundary, hvc = parts[1].partition('B5 guest_boot_id=')
            b7.b6.check(tty, boundary + hvc, 0, late)
            self.assertEqual(b7.slots(parts[2]), b7.slots(parts[4]))
            for i in (2, 4):
                raw = b7.slots(parts[i])
                outcome = b7.validate(plan, boots[0], parts[1], boots[i], raw, late=late)
                self.assertEqual(outcome, 'claim-only' if late else 'same-invocation-bracket')
                self.assertIn(f'B7 verified={outcome} file_sha256={b7.digest(raw).hex()}', parts[i])
        self.assertEqual(len(seen), 17)

    def test_superblock(self):
        sb = bytearray(1024)
        sb[0x68:0x78] = b7.uid(self.round.fs)
        struct.pack_into('<HH', sb, 0x38, 0xef53, 1)
        sb[0x18], sb[0x5c] = 2, 4
        b7.check_super(sb, self.round.fs)
        for offset, mask in ((0x38, 1), (0x18, 1), (0x5c, 4), (0x3a, 2), (0x60, 4), (0x66, 1),
                             (0xe8, 1), (0x194, 1), (0x68, 1)):
            bad = sb.copy()
            bad[offset] ^= mask
            with self.assertRaises(ValueError):
                b7.check_super(bad, self.round.fs)

    def test_no_prefix_or_duplicate(self):
        for end in range(len(self.raw)):
            self.reject(raw=self.raw[:end])
        for raw in (self.raw + b'\0', self.seed + b7.ZERO * 2, self.seed + self.claim + b7.ZERO,
                    self.seed + self.post + self.claim, self.seed + self.claim * 2, self.seed + b7.ZERO + self.post):
            self.reject(raw=raw)
        rows = [s for s in self.read.splitlines() if s.startswith('B7 slot')]
        for seq in (rows[:2], rows[::-1], rows + rows[:1]):
            with self.assertRaises(ValueError):
                b7.slots('\n'.join(seq))

    def test_byte_corruption(self):
        for i in range(len(self.raw)):
            changed = bytearray(self.raw)
            changed[i] ^= 1
            self.reject(raw=bytes(changed))

    def test_well_formed_wrong_post(self):
        # Valid CRC after changing sequence, challenge, fs, image, args, boot,
        # previous hash, invocation, event, PID or reserved bytes.
        for i in (6, 8, 24, 40, 72, 104, 120, 152, 192, 232, 236):
            body = bytearray(self.post[:-4])
            body[i] ^= 1
            self.reject(raw=self.seed + self.claim + body + struct.pack('<I', zlib.crc32(body)))

    def test_other_round(self):
        other, parts, boots = load('run2')
        self.reject(raw=b7.slots(parts[2]))
        self.reject(raw=self.seed + self.claim + b7.slots(parts[2])[-256:])
        self.reject(hvc=parts[1])
        self.reject(setup=boots[0])
        self.reject(round_=replace(self.round, challenge=other.challenge))
        self.reject(round_=replace(self.round, fs=other.fs))
        self.reject(reader=self.writer)
        self.reject(reader=self.setup)

    def test_late_is_not_a_bracket(self):
        plan, parts, boots = load('late')
        params = dict(round_=plan, setup=boots[0], hvc=parts[1], reader=boots[2], raw=b7.slots(parts[2]))
        self.reject(**params)
        self.reject(**(params | dict(late=True, raw=params['raw'][:-256] + self.post)))
        self.reject(late=True)

    def test_event_crossing(self):
        marker = 'B6 discard event-in-sample'
        row = self.hvc.split(marker)[0].splitlines()[-1]
        self.reject(hvc=self.hvc.replace(marker, ''))
        self.reject(hvc=self.hvc.replace(marker, marker + '\n' + marker))
        for changed in (re.sub(r'end_id=\w+', 'end_id=' + self.round.fs, row),
                        re.sub(r'sample_us=\[\d+,\d+\]', 'sample_us=[1,2]', row),
                        re.sub(r'Monotonic=\d+', 'Monotonic=0', row)):
            self.reject(hvc=self.hvc.replace(row, changed))

    def test_conflicting_console(self):
        for field in ('end_id', 'InvocationID', 'NRestarts', 'MainPID', 'ActiveEnterTimestampMonotonic'):
            prefix, value = self.hvc.rsplit(field + '=', 1)
            replacement = self.round.fs if 'id' in field.lower() else '1'
            self.reject(hvc=prefix + field + '=' + re.sub(r'^\w+', replacement, value))
        self.reject(hvc=re.sub(r'fdatasync_ok_us=\d+', 'fdatasync_ok_us=1', self.hvc))
        self.reject(hvc=self.hvc.replace('B6 complete public=absent', 'B6 incomplete'))


if __name__ == '__main__':
    unittest.main()
