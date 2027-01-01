#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Read-only A2 replay and v1 frame mutations. No QEMU, builds or devices."""
import hashlib
import json
from pathlib import Path
import runpy
import struct
import subprocess
import sys
import tempfile
import unittest
import uuid
import zlib

sys.dont_write_bytecode = True
HERE = Path(__file__).resolve().parent
FORENSIC = HERE.parents[2] / 'forensic'
EVIDENCE = FORENSIC / 'reports/artifacts/h2-c1-ufs-late-20261231'
VERIFY = HERE / 'h2-ufs-late-verify.py'
QEMU = runpy.run_path(str(FORENSIC / 'scripts/h2-ufs-late-qemu.py'))
from h2_ufs_late_frame import ARM, LINE, ProducerOnly, decode


def change(slot, **fields):
    """Mutate the documented C wire layout; fix CRC unless testing CRC itself."""
    buf = bytearray(slot)
    offsets = {'version': (0, 'B'), 'kind': (1, 'B'), 'length': (2, 'H'),
               'boot': (4, '16s'), 'challenge': (20, '16s'), 'floor': (36, 'Q'),
               'seq': (44, 'Q'), 'end': (52, 'Q'), 'ns': (60, 'Q'), 'body': (68, '88s')}
    for key, value in fields.items():
        offset, fmt = offsets[key]
        struct.pack_into('<' + fmt, buf, offset, value)
    struct.pack_into('<I', buf, 156, zlib.crc32(buf[:156]))
    return bytes(buf)


def flip(slot, pos):
    return slot[:pos] + bytes([slot[pos] ^ 1]) + slot[pos + 1:]


def qemu_case(name):
    path = EVIDENCE / 'qemu' / name
    replay = json.loads((path / 'replay.json').read_bytes())
    return (json.loads((path / 'run.json').read_bytes()), ''.join(replay['serial']).encode('ascii'),
            bytes.fromhex(replay['first512_hex']))


def sector(path, name):
    return bytes.fromhex((path / (name + '.hex.txt')).read_text('ascii'))


class WitnessTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        device = EVIDENCE / 'device'
        request = dict(s.split('=', 1) for s in (device / 'reboot-request.txt').read_text().split())
        cls.boot, cls.challenge = request['boot'], request['challenge']
        cls.arm, cls.line = sector(device, 'arm'), sector(device, 'line')
        cls.body = b'<0>[   58.368093][    T1] reboot: Restarting system\n'

    def check(self, slot, kind=LINE, **kwargs):
        return decode(slot, kind, self.boot, self.challenge, **kwargs)

    def invalid(self, slot, kind=LINE, **kwargs):
        with self.assertRaises(ValueError) as error:
            self.check(slot, kind, **kwargs)
        self.assertNotIsInstance(error.exception, ProducerOnly)

    def cli(self, path, kind, *args):
        return subprocess.run([sys.executable, '-B', VERIFY, '--frame', path, '--kind', kind,
                               '--boot', self.boot, '--challenge', self.challenge, *args],
                              capture_output=True, timeout=5)

    def test_device_normal_control(self):
        arm = self.check(self.arm, ARM)
        self.assertEqual(arm, (2722, 2722, 2722, 0, b''))
        self.assertEqual(self.check(self.line, arm_end=arm.end), (3725, 3725, 3726, 6094, self.body))
        device = EVIDENCE / 'device'
        with tempfile.TemporaryDirectory() as tmp:
            arm = Path(tmp) / 'arm.bin'
            arm.write_bytes(self.arm)
            line = Path(tmp) / 'line.bin'
            line.write_bytes(self.line)
            for kind, result in [('arm', self.cli(arm, 'arm')),
                                 ('line', self.cli(line, 'line', '--arm-frame', arm))]:
                self.assertEqual(result.returncode, 0)
                self.assertEqual(result.stdout, (device / (kind + '.txt')).read_bytes())
        old = EVIDENCE / 'device-failed-run3'
        previous = sector(old, 'arm')
        self.assertEqual(sector(old, 'line'), previous)
        # The failed round has no external challenge in the archive. Check
        # the captured ARM against its own boot/sequence receipt, not run 7.
        receipt = dict(s.split('=', 1) for s in (old / 'arm.txt').read_text().split()[2:])
        challenge = str(uuid.UUID(bytes=previous[20:36]))
        decode(previous, ARM, receipt['boot'], challenge, arm_end=int(receipt['next_seq']))
        with self.assertRaisesRegex(ValueError, 'kind'):
            decode(previous, LINE, receipt['boot'], challenge)

    def test_qemu_two_lines_three_arms(self):
        cases = ('restart', 'restart', 'command', 'poweroff', 'no-time')
        boots, challenges = set(), set()
        for index, case in enumerate(cases, 1):
            name = f'{index:02d}-{case}'
            with self.subTest(name=name):
                meta, raw, slot = qemu_case(name)
                self.assertEqual(meta['case'], case)
                self.assertEqual(hashlib.sha256(raw).hexdigest(), meta['serial_sha256'])
                boots.add(meta['boot'])
                challenges.add(meta['challenge'])
                frame = QEMU['verify_result'](meta, raw, slot)
                if case == 'restart':
                    self.assertEqual(len(frame.line), 52)
                    self.assertEqual(frame.line.decode(), meta['line'])
                    self.assertEqual(list(frame[:3]), meta['window'])
                else:
                    self.assertEqual(frame.line, b'')
                    self.assertIsNone(meta['line'])
                    self.assertEqual(frame.end, meta['arm_end'])
        self.assertEqual((len(boots), len(challenges)), (5, 5))

    def test_window_and_time_boundaries(self):
        # Independent expectations, not values imported from the implementation.
        for count in (1, 16, 17, 256, 257):
            for ns in (0, 4_999_999, 5_000_000, 5_000_001, 49_999_999, 50_000_000, 50_000_001):
                with self.subTest(count=count, ns=ns):
                    slot = change(self.line, floor=3726 - count, ns=ns)
                    if count > 256 or ns >= 50_000_000:
                        self.invalid(slot)
                    elif count > 16 or ns >= 5_000_000:
                        with self.assertRaises(ProducerOnly):
                            self.check(slot)
                    else:
                        self.assertEqual(self.check(slot).line, self.body)

    def test_neither_reader_passes_wide_or_malformed(self):
        meta, raw, slot = qemu_case('01-restart')

        def widen(s):
            floor, = struct.unpack_from('<Q', s, 36)
            return change(s, seq=floor + 16, end=floor + 17)

        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / 'candidate.bin'
            for mutate, exc in ((lambda s: change(s, ns=5_000_000), ProducerOnly),
                                (widen, ProducerOnly),
                                (lambda s: flip(s, 511), ValueError),
                                (lambda s: change(s, ns=50_000_000), ValueError)):
                path.write_bytes(mutate(self.line))
                result = self.cli(path, 'line')
                self.assertNotEqual(result.returncode, 0)
                self.assertNotIn(b'PASS', result.stdout)
                self.assertEqual(b'producer-only' in result.stderr, exc is ProducerOnly)
                with self.assertRaises(exc):
                    QEMU['verify_result'](meta, raw, mutate(slot))
            path.write_bytes(change(self.line, floor=2700, seq=2700, end=2701))
            arm = Path(tmp) / 'arm.bin'
            arm.write_bytes(self.arm)
            result = self.cli(path, 'line', '--arm-frame', arm)
            self.assertNotEqual(result.returncode, 0)
            self.assertIn(b'precedes ARM', result.stderr)

    def test_layout_crc_and_identity(self):
        for slot, kind in ((self.arm, ARM), (self.line, LINE)):
            for pos in (156, 159, 160, 511):
                with self.subTest(kind=kind, pos=pos):
                    self.invalid(flip(slot, pos), kind)
            for bad in (slot[:-1], slot + b'\0', change(slot, version=2), change(slot, kind=3),
                        change(slot, length=89), change(flip(slot, 155))):
                self.invalid(bad, kind)
            self.invalid(slot, LINE if kind == ARM else ARM)
            for field in ('boot', 'challenge'):
                self.invalid(change(slot, **{field: uuid.UUID(int=1).bytes}), kind)
                params = {'boot': self.boot, 'challenge': self.challenge}
                params[field] = str(uuid.UUID(int=0))
                with self.assertRaises(ValueError):
                    decode(change(slot, **{field: bytes(16)}), kind, **params)
        self.invalid(change(self.line, kind=3), 3)

    def test_sequences_and_arm_fields(self):
        for fields in (dict(floor=3726), dict(floor=3727), dict(seq=3724), dict(seq=3726),
                       dict(floor=2**64 - 1, seq=0, end=1)):
            self.invalid(change(self.line, **fields))
        self.invalid(self.line, arm_end=3726)
        for key in ('floor', 'seq', 'end', 'ns', 'length'):
            self.invalid(change(self.arm, **{key: 1}), ARM)
        self.invalid(self.arm, ARM, arm_end=2721)

    def test_noncanonical_record(self):
        line = self.body
        for body in (line[:-1], line + b'\0', line[:-1] + b'\r\n', line.replace(b'<0>', b'<8>'),
                     line.replace(b'T1', b'T2'), line.replace(b'   58', b'00058'),
                     line.replace(b'   58', b'58'), line.replace(b'   58', b'100000'),
                     line.replace(b'.368093', b''), line.replace(b'368093', b'36809'),
                     line[:-1] + b" with command 'h2-test'\n"):
            with self.subTest(body=body):
                self.invalid(change(self.line, body=body, length=len(body)))
        with self.assertRaises(ProducerOnly):
            self.check(change(self.line, body=line.replace(b'   58', b'    0')))

    def test_independent_serial_truth(self):
        meta, raw, slot = qemu_case('01-restart')
        verify = QEMU['verify_result']
        line = slot[68:120]
        other = line[:15] + (b'1' if line[15] != ord('1') else b'2') + line[16:]
        # A valid CRC and matching run.json are insufficient without PL011.
        with self.assertRaisesRegex(ValueError, 'PL011 truth'):
            verify(dict(meta, line=other.decode()), raw, change(slot, body=other))
        wire = line.replace(b'\n', b'\r\n')
        self.assertIn(wire, raw)
        for bad in (raw.replace(wire, b''), raw + wire, wire + raw.replace(wire, b'')):
            with self.assertRaisesRegex(ValueError, 'PL011 true-line'):
                verify(meta, bad, slot)
        with self.assertRaisesRegex(ValueError, 'PL011 truth'):
            verify(meta, raw.replace(wire, other), slot)
        for bad in (dict(meta, go_ns=meta['arm_ns']), dict(meta, arm_end=307),
                    dict(meta, arm_end=None), dict(meta, qmp=[])):
            with self.assertRaises(ValueError):
                verify(bad, raw, slot)
        meta, raw, slot = qemu_case('03-command')
        with self.assertRaisesRegex(ValueError, 'ARM changed'):
            verify(meta, raw, change(slot, floor=304, seq=304, end=304))
        with self.assertRaisesRegex(ValueError, 'kind'):
            verify(meta, raw, change(slot, kind=LINE, floor=305, seq=305, end=306,
                                     length=len(line), body=line))


if __name__ == '__main__':
    unittest.main(verbosity=2)
