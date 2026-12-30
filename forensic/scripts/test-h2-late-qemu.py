#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Replay saved QEMU inputs and reject offline mutations. No QEMU/device access."""
import json
from pathlib import Path
import re
import runpy
import struct
import sys
import unittest
import uuid
import zlib

H2 = runpy.run_path(str(Path(__file__).with_name('h2-late-qemu.py')))
BASE = Path(sys.argv.pop(1)) if len(sys.argv) > 1 else Path('device/out/h2-late/final')
CASES = {}
for d in sorted(BASE.glob('[0-9][0-9]-*')):
    if (d / 'run.json').is_file():
        m = json.loads((d / 'run.json').read_text())
        CASES.setdefault(m['case'], []).append(d)


def load(case):
    d = CASES[case][0]
    return d, json.loads((d / 'run.json').read_text()), (d / 'trace.log').read_bytes(), \
        bytes.fromhex((d / 'mailbox.hex').read_text().strip())


def crc(slots):
    x = bytearray(slots)
    struct.pack_into('<I', x, 256 + 156, zlib.crc32(x[256:256 + 156]))
    return bytes(x)


def set_window(slots, floor, seq, end, ns=None):
    x = bytearray(slots)
    if ns is None:
        ns = H2['FRAME'].unpack_from(x, 256)[8]
    struct.pack_into('<QQQQ', x, 256 + 36, floor, seq, end, ns)
    return crc(x)


def set_line(slots, line):
    x = bytearray(slots)
    struct.pack_into('<H', x, 256 + 2, len(line))
    x[256 + 68:256 + 156] = line + bytes(88 - len(line))
    return crc(x)


class Replay(unittest.TestCase):
    def check(self, case, serial, slots, **changes):
        _, meta, _, _ = load(case)
        meta = dict(meta, **changes)
        meta['serial_sha256'] = H2['sha'](serial)
        meta['slots_sha256'] = H2['sha'](slots)
        return H2['verify'](meta, serial, slots)

    def reject(self, needle, case, serial, slots, **changes):
        with self.assertRaisesRegex(ValueError, needle):
            self.check(case, serial, slots, **changes)

    def test_manifest(self):
        self.assertEqual(set(CASES), set(H2['CASES']))
        self.assertEqual(len(CASES['restart']), 2)
        self.assertEqual(len(CASES['ignore-serial']), 2)
        for case in H2['CASES']:
            _, _, serial, slots = load(case)
            self.assertTrue(self.check(case, serial, slots).startswith('ARM'))

    def test_pair_and_no_console_lines(self):
        for case in ('ignore-serial', 'ignore-serial', 'no-console'):
            _, _, serial, slots = load(case)
            self.assertIn('len=52 <0>[', self.check(case, serial, slots))
        _, _, serial, _ = load('no-console')
        self.assertNotIn(b'Restarting system', serial.split(b'H2-GO ', 1)[1])
        _, _, serial, slots = load('poweroff')
        self.assertIn(b'reboot: Power down\r\n', serial.split(b'H2-GO ', 1)[1])
        _, _, serial, _ = load('command')
        self.assertIn(b"with command 'h2-test'\r\n", serial.split(b'H2-GO ', 1)[1])
        _, _, serial, _ = load('no-time')
        self.assertIn(b'<0>[    T1] reboot: Restarting system\r\n', serial.split(b'H2-GO ', 1)[1])

    def test_line_format_and_crc(self):
        _, meta, serial, slots = load('ignore-serial')
        _, _, _, _, line = H2['decode'](slots[256:512], 2, meta['boot'], meta['challenge'])
        self.assertEqual(len(line), 52)
        with self.assertRaisesRegex(ValueError, 'CRC'):
            x = bytearray(crc(slots))
            x[300] ^= 1
            self.check('ignore-serial', serial, bytes(x))
        for bad in (line.replace(b'<0>', b'<8>', 1),
                    line.replace(b'Restarting system\n', b"Restarting system with command 'h2-test'\n"),
                    line[:-1], line + b'x',
                    line[:4] + b'00001.' + line[10:],
                    line.replace(b'][    T1]', b'][   T2]', 1)):
            self.assertNotEqual(bad, line)
            self.reject('not a complete', 'ignore-serial', serial, set_line(slots, bad))
        self.reject('not a complete', 'ignore-serial', serial,
                    set_line(slots, b'x' * 88))
        x = bytearray(slots)
        struct.pack_into('<H', x, 256 + 2, 89)
        self.reject('length/padding', 'ignore-serial', serial, crc(x))
        x = bytearray(slots)
        x[300] ^= 1
        self.reject('CRC', 'ignore-serial', serial, bytes(x))
        self.reject('slot size/commit', 'ignore-serial', serial, slots[:416] + b'BAD!' + slots[420:])
        self.reject('mailbox layout', 'ignore-serial', serial, slots[:256])

    def test_window_nonce_and_identity(self):
        _, meta, serial, slots = load('ignore-serial')
        arm = H2['decode'](slots[:256], 1, meta['boot'], meta['challenge'])
        floor, seq, end, ns = H2['decode'](slots[256:512], 2, meta['boot'], meta['challenge'])[:4]
        self.assertEqual(ns, H2['FRAME'].unpack_from(slots, 256)[8])
        del ns
        new_nonce = uuid.uuid4()
        self.reject('boot/challenge', 'ignore-serial', serial, slots[:512] + new_nonce.bytes,
                    challenge=str(new_nonce))
        self.reject('stale or missing line', 'ignore-serial', serial,
                    set_window(slots, arm[2] - 1, arm[2] - 1, arm[2]))
        self.reject('snapshot/budget', 'ignore-serial', serial,
                    set_window(slots, floor, seq, end, 5000000))
        self.reject('snapshot/budget', 'ignore-serial', serial,
                    set_window(slots, floor, seq - 1, end))
        self.reject('snapshot/budget', 'ignore-serial', serial,
                    set_window(slots, floor, seq, end + 1))
        self.reject('stale or missing line', 'ignore-serial', serial, slots,
                    line_ns=meta['arm_ns'])
        self.reject('stale or missing line', 'ignore-serial', serial, slots, line_ns=None)
        self.reject('slot size/commit', 'ignore-serial', serial,
                    slots[:256] + bytes(256) + slots[512:], line_ns=None)
        self.reject('host ordering', 'ignore-serial', serial, slots, start_ns=meta['stop_ns'])
        self.reject('unique PL011 identity', 'ignore-serial',
                    serial.replace(b'H2-ARM ', b'H2-X ', 1), slots)
        self.reject('ARM before GO', 'ignore-serial',
                    serial.replace(b'H2-GO ', b'OTHER ', 1), slots)
        self.reject('saved identity', 'ignore-serial', serial, slots,
                    cmd_sha256='0' * 64)

    def test_truncated_duplicate_fault_and_meta(self):
        _, _, serial, slots = load('ignore-serial')
        raw = serial.replace(b'\r\n', b'\n')
        truth = [x for x in raw.splitlines(True) if x.endswith(b'reboot: Restarting system\n')]
        self.assertEqual(len(truth), 1)
        actual = truth[0]
        self.assertRegex(actual, rb'^(?:<0>)?' + H2['PLAIN'])
        self.reject('PL011 restart count/tail', 'ignore-serial', raw + actual, slots)
        self.reject('PL011 restart count/tail', 'ignore-serial', raw.replace(actual, b''), slots)
        self.reject('guest fault', 'ignore-serial', serial + b'Kernel panic - not syncing\n', slots)
        _, meta, _, _ = load('ignore-serial')
        with self.assertRaisesRegex(ValueError, 'artifact digest'):
            H2['verify'](dict(meta, serial_sha256='0' * 64), serial, slots)
        self.reject('QMP event data', 'ignore-serial', serial, slots, qmp=[])
        self.reject('QMP event data', 'ignore-serial', serial, slots,
                    qmp=[dict(guest=False, reason='guest-reset')])
        self.reject('QMP disposition', 'ignore-serial', serial, slots,
                    shutdown=['guest-shutdown'], qmp=[dict(guest=True, reason='guest-shutdown')])
        self.reject('QMP disposition', 'ignore-serial', serial, slots, rc=1)
        _, meta, serial, slots = load('disconnected')
        self.reject('expected bounded host cutoff', 'disconnected', serial, slots, limit=45)
        self.reject('expected bounded host cutoff', 'disconnected', serial, slots, rc=0)
        self.reject('expected bounded host cutoff', 'disconnected', serial, slots,
                    stop_ns=meta['start_ns'] + 143_000_000_000)

    def test_negative_controls_do_not_get_a_line(self):
        for case in ('poweroff', 'command', 'no-time', 'busy'):
            _, meta, serial, slots = load(case)
            self.assertIsNone(meta['line_ns'])
            self.reject('unexpected LINE or modified busy slot', case, serial,
                        slots[:416] + b'H2C1' + slots[420:])
            self.reject('unexpected LINE or modified busy slot', case, serial, slots, line_ns=1)
        _, _, serial, slots = load('no-console')
        self.reject('slot size/commit', 'no-console', serial, slots[:256] + bytes(256) + slots[512:])
        self.reject('stale or missing line', 'no-console', serial, slots, line_ns=None)

    def test_frame_bounds(self):
        self.assertEqual(H2['FRAME'].size, 160)
        self.assertEqual(len(H2['BUSY']), 256)
        with self.assertRaises(struct.error):
            H2['FRAME'].unpack(bytes(10))


if __name__ == '__main__':
    unittest.main(verbosity=2)
