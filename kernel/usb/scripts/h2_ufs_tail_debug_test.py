#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Synthetic, offline host execution of both the original and patched C witness."""
from pathlib import Path
import shutil
import struct
import subprocess
import sys
import tempfile
import unittest
import uuid
import zlib

from h2_ufs_late_frame import ARM, FRAME, LINE, SLOT_BYTES, decode
from h2_ufs_tail_debug import decode_tail

USB = Path(__file__).resolve().parents[1]
SOURCE = USB.parent / 'general/drafts/h2-ufs-late/h2_blk_late.c'
PATCH = USB / 'patches/h2-ufs-late/0003-h2-tail-debug.patch'
SHIM = USB / 'scripts/h2_ufs_tail_debug_host.c'
BOOT, TOKEN, OTHER = (str(uuid.UUID(int=i)) for i in (1, 2, 3))
HIT = b'<0>[   23.000004][    T1] reboot: Restarting system\n'
MISS = HIT.replace(b'<0>', b'<8>')
IRQ = b'<4>[   23.000005][    C2] irq\n'
LIMIT = 50_000_000


def reseal(slot, pos, value):
    raw = bytearray(slot)
    raw[pos:pos + len(value)] = value
    struct.pack_into('<I', raw, 156, zlib.crc32(raw[:156]))
    return bytes(raw)


ARMED = reseal(FRAME.pack(1, ARM, 0, uuid.UUID(BOOT).bytes, uuid.UUID(TOKEN).bytes,
                          90, 90, 90, 0, b'', 0).ljust(SLOT_BYTES, b'\0'), 0, b'')


def build(directory, patched):
    # No edits within the tested C: only kernel includes and late_init omitted.
    directory.mkdir()
    copy = directory / SOURCE.name
    shutil.copyfile(SOURCE, copy)
    if patched:
        subprocess.run(['patch', '--batch', '--forward', '--fuzz=0', '-p1'], cwd=directory,
                       input=PATCH.read_bytes(), check=True)
    source = copy.read_text()
    body = source[source.index('#define FRAME_BYTES'):source.index('static int __init late_init(')]
    (directory / 'witness.inc').write_text(body)
    exe = directory / 'host'
    subprocess.run(['cc', '-std=gnu11', '-O2', '-Wall', '-Wextra', '-Werror',
                    '-Wno-unused-parameter', '-Wno-unused-variable', '-I', directory,
                    SHIM, '-lz', '-o', exe], check=True)
    return exe


class TailDebug(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        temp = tempfile.TemporaryDirectory()
        cls.addClassCleanup(temp.cleanup)
        cls.tmp = Path(temp.name)
        cls.original = build(cls.tmp / 'before', False)
        cls.patched = build(cls.tmp / 'after', True)

    def invoke(self, records, *, debug=1, fault='none', target=0, measure=0, text=0,
               original=False):
        args = [self.original if original else self.patched, str(debug), fault,
                str(target), str(measure), str(text), *records]
        out = subprocess.check_output(args, timeout=3, cwd=self.tmp)
        counts, slot = out.split(b'\n', 1)
        self.assertEqual(len(slot), SLOT_BYTES)
        return tuple(map(int, counts.split())), slot

    def diagnostic(self, records, pos, flags, reads=None, **injection):
        counts, slot = self.invoke(records, **injection)
        if reads is None:
            reads = (pos + 2, pos + 2)
        self.assertEqual(counts, (*reads, 1))
        fields = FRAME.unpack_from(slot)
        self.assertEqual(fields[:3], (1, 3, 88))
        self.assertEqual(fields[5:9], (100, 9, 100 + len(records), 52))
        code = flags & 15
        tail = records[pos + 1] if code == 1 else b''
        trailer = struct.pack('<BBH32s', pos, flags, len(tail), tail[:32])
        self.assertEqual(fields[9], records[pos] + trailer)
        d = decode_tail(slot, ARMED, BOOT, TOKEN)
        self.assertEqual((d.offset, d.floor, d.end), (pos, 100, 100 + len(records)))
        self.assertEqual(d.status, ('', 'observed', 'timeout', 'measure', 'read', 'gap')[code])
        self.assertEqual(d.prefix, tail[:32])
        self.assertEqual(d.next_length, len(tail) or None)
        self.assertEqual(d.next_match, bool(flags & 16) if tail else None)
        self.assertEqual(d.truncated, bool(flags & 32) if tail else None)
        with self.assertRaisesRegex(ValueError, 'version/kind'):
            decode(slot, LINE, BOOT, TOKEN, arm_end=90)
        return slot

    def test_only_one_successor_and_all_offsets_in_k1_windows(self):
        for width in (6, 12):
            for pos in range(width - 1):
                for following, flags in ((IRQ, 1), (MISS, 0x21), (HIT, 0x31)):
                    with self.subTest(width=width, offset=pos, flags=flags):
                        records = [MISS] * pos + [HIT] + [following] * (width - pos - 1)
                        self.diagnostic(records, pos, flags)
        # A later hit after the observed non-match is outside this diagnostic.
        self.diagnostic([MISS, HIT, IRQ, HIT], 1, 1)
        self.diagnostic([MISS] * 254 + [HIT, IRQ], 254, 1)
        self.diagnostic([HIT.replace(b'   23', b'    0'), IRQ], 0, 1)

    def test_duplicate_is_decided_on_the_whole_record(self):
        other = HIT.replace(b'system', b'device')
        a = self.diagnostic([HIT, HIT], 0, 0x31)
        b = self.diagnostic([HIT, other], 0, 0x21)
        self.assertEqual(a[:121] + a[122:156], b[:121] + b[122:156])
        self.diagnostic([HIT, HIT.replace(b'   23', b'99999')], 0, 0x31)

    def test_lengths_and_padding(self):
        for n in (1, 31, 32, 33, 255, 256, 2047):
            with self.subTest(length=n):
                self.diagnostic([HIT, b'z' * n], 0, 1 if n <= 32 else 0x21)
        for n in (0, 2048):
            self.diagnostic([HIT, b'z' * n], 0, 3, (2, 1))

    def test_failures_on_each_advance_do_not_retry_or_leak(self):
        for fault, status, texts in (('size-fail', 3, 2), ('size-gap', 5, 2),
                                    ('read-fail', 4, 3), ('read-gap', 5, 3), ('short', 4, 3)):
            with self.subTest(fault=fault):
                self.diagnostic([MISS, HIT, HIT, IRQ], 1, status, (3, texts),
                                target=2, fault=fault)

    def test_original_budget_before_between_after(self):
        records = [MISS, HIT, HIT]
        self.diagnostic(records, 1, 2, (2, 2), target=1, text=LIMIT)
        self.diagnostic(records, 1, 2, (3, 2), target=2, measure=LIMIT)
        self.diagnostic(records, 1, 2, target=2, measure=LIMIT - 1, text=1)
        self.diagnostic(records, 1, 2, target=2, text=LIMIT + 1)
        self.diagnostic(records, 1, 0x31, target=2, measure=LIMIT - 2, text=1)

    def test_original_paths_identical_including_read_and_write_counts(self):
        for records, opts, reason in (
                ([HIT], {}, None), ([MISS, HIT], {}, None), ([HIT], {'debug': 0}, None),
                ([MISS, MISS], {}, 6), ([HIT + b'x' * 100], {}, 6),
                ([HIT, HIT], {'debug': 0}, 0), ([MISS], {'debug': 0}, 0),
                ([], {}, 2), ([HIT] * 257, {}, 2), ([MISS, HIT], {'text': LIMIT}, 3),
                ([HIT, HIT], {'fault': 'size-gap'}, 4), ([HIT, HIT], {'fault': 'short'}, 5),
                ([HIT], {'text': LIMIT}, 7)):
            with self.subTest(reason=reason, opts=opts, width=len(records)):
                result = self.invoke(records, **opts)
                self.assertEqual(result, self.invoke(records, original=True, **opts))
                counts, slot = result
                with self.assertRaises(ValueError):
                    decode_tail(slot, ARMED, BOOT, TOKEN)
                if reason is None:
                    self.assertEqual(decode(slot, LINE, BOOT, TOKEN, arm_end=90).line, HIT)
                elif reason == 0:
                    self.assertEqual((counts, slot), ((1, 1, 0), bytes(512)))
                else:
                    fields = FRAME.unpack_from(slot)
                    self.assertEqual((fields[1], fields[6]), (3, reason))
        before, slot = self.invoke([HIT, HIT], original=True)
        self.assertEqual(before, (1, 1, 1))
        self.assertEqual(FRAME.unpack_from(slot)[6], 6)

    def test_reject_wrong_round_even_when_crc_is_valid(self):
        slot = self.diagnostic([HIT, IRQ], 0, 1)
        for pos in (4, 20):
            for identity in (uuid.UUID(OTHER).bytes, bytes(16)):
                stale = reseal(slot, pos, identity)
                arm = reseal(ARMED, pos, identity)
                for a, d in ((arm, slot), (ARMED, stale), (arm, stale)):
                    with self.subTest(pos=pos), self.assertRaises(ValueError):
                        decode_tail(d, a, BOOT, TOKEN)
        for boot, token in ((OTHER, TOKEN), (BOOT, OTHER), (TOKEN, BOOT)):
            with self.assertRaises(ValueError):
                decode_tail(slot, ARMED, boot, token)
        for a in (ARMED[:-1], ARMED[:-1] + b'x', reseal(ARMED, 44, b'\0')):
            with self.assertRaises(ValueError):
                decode_tail(slot, a, BOOT, TOKEN)

    def test_reject_corruption_and_resealed_contradictions(self):
        slot = self.diagnostic([HIT, IRQ], 0, 1)
        for bad in (slot[:-1], slot + b'\0', slot[:-1] + b'x',
                    slot[:156] + bytes([slot[156] ^ 1]) + slot[157:]):
            with self.assertRaises(ValueError):
                decode_tail(bad, ARMED, BOOT, TOKEN)
        for pos, value in ((0, 2), (1, LINE), (2, 87), (36, 89), (44, 6), (52, 101), (53, 1),
                           (60, 53), (69, ord('8')), (72, ord('0')), (119, 0), (120, 1),
                           (121, 0), (121, 6), (121, 0x41), (121, 0x81), (121, 0x11),
                           (121, 0x21), (122, 0), (122, 33), (123, 8), (155, 1)):
            with self.subTest(pos=pos, value=value), self.assertRaises(ValueError):
                decode_tail(reseal(slot, pos, bytes([value])), ARMED, BOOT, TOKEN)
        failed = self.diagnostic([HIT, HIT], 0, 5, fault='read-gap', target=1)
        for pos, value in ((121, 0x15), (121, 0x25), (122, 1), (124, 1)):
            with self.assertRaises(ValueError):
                decode_tail(reseal(failed, pos, bytes([value])), ARMED, BOOT, TOKEN)
        duplicate = self.diagnostic([HIT, HIT], 0, 0x31)
        for pos, value in ((121, 0x11), (122, 53), (125, ord('8'))):
            with self.assertRaises(ValueError):
                decode_tail(reseal(duplicate, pos, bytes([value])), ARMED, BOOT, TOKEN)

    def test_existing_strict_cli_only_accepts_unique_final_hit(self):
        (self.tmp / 'arm').write_bytes(ARMED)
        for records, rc in (([MISS, HIT], 0), ([HIT, IRQ], 1), ([HIT, HIT], 1), ([MISS], 1)):
            with self.subTest(first=records[0][:3], rc=rc):
                _, slot = self.invoke(records)
                (self.tmp / 'slot').write_bytes(slot)
                p = subprocess.run([sys.executable, '-B', SHIM.with_name('h2-ufs-late-verify.py'),
                                    '--kind', 'line', '--arm-frame', 'arm', '--frame', 'slot',
                                    '--boot', BOOT, '--challenge', TOKEN],
                                   cwd=self.tmp, capture_output=True)
                self.assertEqual(p.returncode, rc)
                self.assertIn(b'PASS LINE' if not rc else b'version/kind mismatch',
                              p.stdout + p.stderr)

    def test_cli_redacts_text_and_never_returns_success(self):
        slot = self.diagnostic([HIT, b'synthetic-private'], 0, 1)
        (self.tmp / 'arm').write_bytes(ARMED)
        (self.tmp / 'slot').write_bytes(slot)
        for token, rc in ((TOKEN, 3), (OTHER, 1)):
            p = subprocess.run([sys.executable, '-B', SHIM.with_name('h2_ufs_tail_debug.py'),
                                '--arm-frame', 'arm', '--frame', 'slot', '--boot', BOOT,
                                '--challenge', token], cwd=self.tmp, capture_output=True)
            self.assertEqual(p.returncode, rc)
            self.assertNotIn(b'synthetic-private', p.stdout + p.stderr)
            self.assertNotIn(b'PASS', p.stdout + p.stderr)
            self.assertIn(b'DIAGNOSTIC ONLY' if rc == 3 else b'REJECT:', p.stdout + p.stderr)


if __name__ == '__main__':
    unittest.main(verbosity=2)
