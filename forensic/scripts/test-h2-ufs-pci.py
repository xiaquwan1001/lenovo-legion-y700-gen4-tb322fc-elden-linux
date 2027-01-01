#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Replay the UFS PCI controls and mutate independent channels. No builds or QEMU."""
import json
from pathlib import Path
import runpy
import unittest

HERE = Path(__file__).resolve().parent
QEMU = runpy.run_path(str(HERE / 'h2-ufs-late-qemu.py'))
UFS = QEMU['ufs']
EVIDENCE = (HERE.parents[1] / 'kernel/reliability-next/usb-recovery/reports/artifacts'
            / 'h2-c1-a45-ufs-pci-20270101')


def read(name):
    d = EVIDENCE / name
    return (json.loads((d / 'run.json').read_bytes()), (d / 'pl011.txt').read_bytes(),
            (d / 'scsi.txt').read_bytes())


def replay(meta, serial, scsi):
    return QEMU['verify_result'](meta, serial, bytes.fromhex(meta['final_hex']), scsi=scsi)


class UfsPciTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.m, cls.serial, cls.scsi = read('v2-01-restart')

    def test_recorded_matrix(self):
        boots, challenges = set(), set()
        for version in ('v1', 'v2'):
            for i, case in enumerate(('restart', 'restart', 'command', 'poweroff', 'no-time'), 1):
                with self.subTest(version=version, case=case, index=i):
                    m, serial, scsi = read(f'{version}-{i:02d}-{case}')
                    self.assertEqual((m['case'], m['variant']), (case, version))
                    boots.add(m['boot'])
                    challenges.add(m['challenge'])
                    frame = replay(m, serial, scsi)
                    self.assertEqual(bool(frame.line), case == 'restart')
                    if frame.line:
                        self.assertEqual(frame.line.decode(), m['line'])
                        self.assertEqual(list(frame[:3]), m['window'])
                    else:
                        self.assertEqual(m['arm_hex'], m['final_hex'])
                    self.assertEqual(serial.count(b'wl_end:'), int(version == 'v2'))
                    self.assertEqual(scsi.count(b'lun 0xd0, opcode 0x1b'), int(version == 'v2'))
        self.assertEqual((len(boots), len(challenges)), (10, 10))

    def test_missing_reordered_or_duplicate_shutdown(self):
        marker = next(s for s in self.serial.splitlines(True) if b'wl_begin:' in s)
        replay_line = next(s for s in self.serial.splitlines(True) if b'count=1' in s)
        for bad in (self.serial.replace(marker, b''), self.serial + marker,
                    self.serial.replace(replay_line + marker, marker + replay_line),
                    self.serial.replace(b'count=1', b'count=2'), marker + self.serial,
                    self.serial[:self.serial.index(marker)]):
            self.assertNotEqual(bad, self.serial)
            with self.assertRaises(ValueError):
                replay(self.m, bad, self.scsi)

    def test_wrong_task_or_pm_result(self):
        for before, after in [(b'T1] wl_end', b'T2] wl_end'), (b'locks=1', b'locks=0'),
                              (b'op=2', b'op=0'), (b'mode=3', b'mode=1'), (b'state=0', b'state=2')]:
            self.assertIn(before, self.serial)
            with self.assertRaises(ValueError):
                replay(self.m, self.serial.replace(before, after), self.scsi)
        for row in self.serial.splitlines(True):
            if b'ret=0' in row:
                bad = self.serial.replace(row, row.replace(b'ret=0', b'ret=-5'))
                with self.assertRaises(ValueError):
                    replay(self.m, bad, self.scsi)

    def test_unexpected_discovery_error(self):
        with self.assertRaises(ValueError):
            replay(self.m, b'<3>[    T1] another failure\n' + self.serial, self.scsi)
        with self.assertRaises(ValueError):
            replay(self.m, self.serial, b'ufs_err_invalid_trans_code\n' + self.scsi)

    def test_trace_not_implied_by_pl011(self):
        lines = self.scsi.splitlines(True)
        for bad in (None, b'', b''.join(lines[:-1]), b''.join(lines[:-2] + lines[-1:]),
                    b''.join(lines[:-2] + lines[-2:][::-1]), self.scsi + lines[-1],
                    self.scsi.replace(b'lun 0xd0, opcode 0x1b', b'lun 0x0, opcode 0x1b')):
            with self.assertRaises(ValueError):
                replay(self.m, self.serial, bad)
        with self.assertRaises(ValueError):
            replay(dict(self.m, scsi_arm_bytes=0), self.serial, self.scsi)

    def test_ufs1_is_not_a_replay(self):
        old, serial, trace = read('v1-01-restart')
        for field in ('image', 'module', 'pci', 'variant', 'disk_sha256', 'arm_hex', 'final_hex'):
            with self.subTest(field=field), self.assertRaises(ValueError):
                replay(dict(self.m, **{field: old[field]}), self.serial, self.scsi)
        with self.assertRaises(ValueError):
            replay(self.m, serial, self.scsi)
        with self.assertRaises(ValueError):
            replay(self.m, self.serial, trace)

    def test_poweroff_is_not_a_deferred_restart(self):
        meta, serial, scsi = read('v2-04-poweroff')
        self.assertNotIn(b'h2_deferred_shutdown_replay', serial)
        for line in self.serial.splitlines(True):
            if b'h2_deferred_shutdown_replay' in line or b'line_result' in line:
                with self.assertRaises(ValueError):
                    replay(meta, serial + line, scsi)

    def test_neighbours_checked_beyond_sector(self):
        first = bytes.fromhex(self.m['arm_hex'])
        disk = first + UFS.TAIL
        self.assertEqual(len(disk), 1 << 20)
        self.assertEqual(UFS.slot(disk), first)
        for offset in (512, 4095, 4096, len(disk) - 1):
            changed = bytearray(disk)
            changed[offset] ^= 1
            with self.assertRaises(ValueError):
                UFS.slot(changed)
        with self.assertRaises(ValueError):
            UFS.slot(disk[:-1])


if __name__ == '__main__':
    unittest.main(verbosity=2)
