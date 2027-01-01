#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Offline UFS2 reason-6 counterexamples. Only synthetic records; no collection."""
import re
import struct
import unittest
import uuid
import zlib

from h2_ufs_inspection import classify
from h2_ufs_late_frame import ARM, FRAME, LINE, PRODUCER_RECORDS, RECORD, SLOT_BYTES, decode

BOOT, TOKEN, OTHER = (str(uuid.UUID(int=i)) for i in (1, 2, 3))
HIT = b'<0>[   23.000004][    T1] reboot: Restarting system\n'
MISS = HIT.replace(b'<0>', b'<8>')
FLOOR = 100
DIAG = 3
# Proposed debug-only subtype (not produced by UFS2). No kernel prefix parser.
TAIL = struct.Struct('<BBH32s')
OBSERVED, GAP, NEXT_MATCH, TRUNCATED = 1, 5, 0x10, 0x20


def matches(record):
    # h2_blk_late.c:match() permits second zero, unlike strict LINE.
    m = re.fullmatch(RECORD, record)
    return bool(m and m[1] == b'%5d' % int(m[1]))


def reason6(slot, arm, boot, token):
    """Infer only the failing comparison, never a LINE or a hit sequence."""
    armed = decode(arm, ARM, boot, token)
    if classify(slot, arm, boot, token) != 'DIAGNOSTIC':
        raise ValueError('not a diagnostic')
    _, _, n, _, _, floor, reason, end, need, data, _ = FRAME.unpack_from(slot)
    if (reason != 6 or floor < armed.end or not 0 < end - floor <= PRODUCER_RECORDS
            or not 0 < need < 2048 or n != min(need, len(data))):
        raise ValueError('inconsistent reason-6 fields')
    # A capped record cannot match: the producer requires exactly 52 bytes.
    if not matches(data[:n]):
        return 'final-miss'
    if end - floor == 1:
        raise ValueError('no room for a non-final hit')
    return 'nonfinal-hit'


def frame(kind, floor, seq, end, ns, body=b'', *, boot=BOOT, token=TOKEN):
    raw = FRAME.pack(1, kind, len(body), uuid.UUID(boot).bytes, uuid.UUID(token).bytes,
                     floor, seq, end, ns, body, 0)[:-4]
    return (raw + struct.pack('<I', zlib.crc32(raw))).ljust(SLOT_BYTES, b'\0')


ARMED = frame(ARM, 90, 90, 90, 0)


def simulate(records):
    """Model only the comparison and encoding after successful contiguous reads."""
    end = FLOOR + len(records)
    for seq, record in enumerate(records, FLOOR):
        if matches(record) != (seq + 1 == end):
            return frame(DIAG, FLOOR, 6, end, len(record), record[:88])
    return frame(LINE, FLOOR, end - 1, end, 1000, records[-1])


def preview(offset, successor=None):
    """Packing experiment only; None models a detected sequence gap."""
    if successor is None:
        return TAIL.pack(offset, GAP, 0, b'')
    flags = OBSERVED
    if matches(successor):
        flags |= NEXT_MATCH
    if len(successor) > 32:
        flags |= TRUNCATED
    return TAIL.pack(offset, flags, len(successor), successor[:32])


class TailTests(unittest.TestCase):
    def check_diag(self, slot, branch):
        self.assertEqual(reason6(slot, ARMED, BOOT, TOKEN), branch)
        with self.assertRaisesRegex(ValueError, 'kind'):
            decode(slot, LINE, BOOT, TOKEN, arm_end=90)

    def test_same_reason_and_length_opposite_failures(self):
        early, late = simulate([HIT, MISS]), simulate([MISS, MISS])
        self.assertEqual(early[:68], late[:68])  # even need, length and bounds agree
        self.check_diag(early, 'nonfinal-hit')
        self.check_diag(late, 'final-miss')
        self.check_diag(simulate([MISS, HIT + b'x' * 90]), 'final-miss')
        self.check_diag(simulate([HIT.replace(b'   23', b'    0'), MISS]), 'nonfinal-hit')

    def test_equal_sectors_hide_position_writer_and_duplicate(self):
        for width in (6, 12):
            with self.subTest(width=width):
                sectors = set()
                for pos in range(width - 1):
                    for tail in (MISS, b'<4>[   23.000005][    C2] irq\n', HIT):
                        records = [MISS] * pos + [HIT] + [tail] * (width - pos - 1)
                        sectors.add(simulate(records))
                self.assertEqual(len(sectors), 1)
                self.check_diag(sectors.pop(), 'nonfinal-hit')

    def test_strict_only_when_the_only_hit_is_last(self):
        slot = simulate([MISS, HIT])
        self.assertEqual(decode(slot, LINE, BOOT, TOKEN, arm_end=90).seq, FLOOR + 1)
        for other in (slot, ARMED):
            with self.assertRaises(ValueError):
                reason6(other, ARMED, BOOT, TOKEN)
        self.check_diag(simulate([HIT, HIT]), 'nonfinal-hit')
        self.check_diag(simulate([MISS]), 'final-miss')

    def test_wrong_round_in_either_frame(self):
        slot = simulate([HIT, MISS])
        for field in ('boot', 'token'):
            with self.subTest(field=field):
                stale_arm = frame(ARM, 90, 90, 90, 0, **{field: OTHER})
                stale_diag = frame(DIAG, FLOOR, 6, FLOOR + 2, 52, HIT, **{field: OTHER})
                for a, d in ((stale_arm, slot), (ARMED, stale_diag), (stale_arm, stale_diag)):
                    with self.assertRaises(ValueError):
                        reason6(d, a, BOOT, TOKEN)

    def test_corruption_and_impossible_diagnostics(self):
        slot = simulate([HIT, MISS])
        bad = bytearray(slot)
        bad[155] = 1  # dirty body padding, valid CRC
        struct.pack_into('<I', bad, 156, zlib.crc32(bad[:156]))
        for name, candidate in {
            'length': slot[:-1], 'crc': slot[:156] + bytes([slot[156] ^ 1]) + slot[157:],
            'body-pad': bytes(bad), 'slot-pad': slot[:-1] + b'!',
            'before-arm': frame(DIAG, 89, 6, 102, 52, HIT),
            'one-hit': frame(DIAG, 100, 6, 101, 52, HIT),
            'empty': frame(DIAG, 100, 6, 100, 52, MISS),
            'wide': frame(DIAG, 100, 6, 357, 52, HIT),
            'reason': frame(DIAG, 100, 5, 102, 52, HIT),
            'need': frame(DIAG, 100, 6, 102, 53, HIT),
            'oversize': frame(DIAG, 100, 6, 102, 2048, b'x' * 88),
        }.items():
            with self.subTest(name=name), self.assertRaises(ValueError):
                reason6(candidate, ARMED, BOOT, TOKEN)

    def test_proposed_trailer_fits_but_is_not_evidence(self):
        self.assertEqual(len(HIT) + TAIL.size, 88)
        sectors = set()
        for offset in (0, 4):
            extra = preview(offset, HIT)
            slot = frame(DIAG, FLOOR, 9, FLOOR + 6, len(HIT), HIT + extra)
            sectors.add(slot)
            self.assertEqual(classify(slot, ARMED, BOOT, TOKEN), 'DIAGNOSTIC')
            with self.assertRaises(ValueError):
                reason6(slot, ARMED, BOOT, TOKEN)
            with self.assertRaisesRegex(ValueError, 'kind'):
                decode(slot, LINE, BOOT, TOKEN, arm_end=90)
        self.assertEqual(len(sectors), 2)

    def test_preview_does_not_decide_match_from_a_shared_prefix(self):
        other = HIT.replace(b'system', b'device')
        hit, miss = (TAIL.unpack(preview(0, r)) for r in (HIT, other))
        self.assertEqual(hit[2:], miss[2:])  # same length and first 32 bytes
        self.assertEqual(hit[1], OBSERVED | TRUNCATED | NEXT_MATCH)
        self.assertEqual(miss[1], OBSERVED | TRUNCATED)
        self.assertEqual(TAIL.unpack(preview(0)), (0, GAP, 0, bytes(32)))


if __name__ == '__main__':
    unittest.main(verbosity=2)
