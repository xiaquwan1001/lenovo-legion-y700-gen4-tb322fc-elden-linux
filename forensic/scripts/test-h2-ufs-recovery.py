#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Replay the two-guest UFS recovery logs. No device, QEMU or kernel build."""
import json
import unittest

import h2_ufs_recovery as rec

EVIDENCE = (rec.ROOT / 'kernel/reliability-next/usb-recovery/reports/artifacts'
            / 'h2-c1-a46-ufs-recovery-20270101')


def recorded(case):
    d = EVIDENCE / case
    names = ('writer.txt', 'writer-scsi.txt', 'rescue.txt', 'rescue-scsi.txt')
    return (json.loads((d / 'run.json').read_bytes()), *((d / n).read_bytes() for n in names))


def preimage(m):
    disk = rec.synthetic(m['challenge'])
    disk[rec.OFFSET:rec.OFFSET+rec.SLOT_BYTES] = bytes.fromhex(m['final_hex'])
    if m['scenario'] in rec.DRIFT:
        disk[rec.DRIFT[m['scenario']]] ^= 1
    return disk


class RecoveryTests(unittest.TestCase):
    def test_archived_matrix(self):
        ids = set()
        for case in ('restart', 'cut', 'adjacent', 'drift'):
            with self.subTest(case=case):
                m, *streams = recorded(case)
                self.assertEqual(m['scenario'], case)
                ids.update((m['challenge'], m['boot'], m['rescue']['boot']))
                rec.replay(m, *streams)
                self.assertEqual(m['arm_hex'] == m['final_hex'], case != 'restart')
                self.assertEqual(m['original'] == m['rescue']['after'], case in ('restart', 'cut'))
        self.assertEqual(len(ids), 12)

    def test_pinned_guest_guard(self):
        gpt, guard = rec.control_parts()
        compile(gpt, 'verify_gpt', 'exec')
        self.assertIn(b'linux,dummy-virt', guard)
        self.assertNotIn(b'readlink -e', guard)
        self.assertEqual(guard.count(b'of='), 1)
        self.assertIn(b'[ "$(hash "$p")" = "$current" ]\n    dd if=sector of="$p" bs=4096 '
                      b'count=1 conv=notrunc,fsync status=none\n    hash "$p"', guard)

    def test_missing_arm_or_false_cutoff(self):
        m, serial, trace, *_ = recorded('cut')
        for bad in (dict(m, rc=0), dict(m, go_ns=m['arm_ns'] + 1), dict(m, qmp=[{}]),
                    dict(m, arm_hex='00'*512), dict(m, final_hex=recorded('restart')[0]['final_hex'])):
            with self.assertRaises(ValueError):
                rec.check_writer(bad, serial, trace)
        with self.assertRaises(ValueError):
            rec.check_writer(m, serial + b'H2-GO\n', trace)

    def test_backup_and_drift_location_are_not_self_reported(self):
        m, *streams = recorded('adjacent')
        other = recorded('drift')[0]
        for bad in (dict(m, backup=other['backup']), dict(m, arm_disk=m['writer_disk'][:-1]+'!'),
                    dict(m, scenario='drift'), dict(m, rescue=dict(m['rescue'], expected=m['original']))):
            with self.assertRaises(ValueError):
                rec.replay(bad, *streams)

    def test_false_stop_or_unexpected_write(self):
        m, _, _, log, trace = recorded('drift')
        disk = preimage(m)
        for bad in (log.replace(b'H2-HASH', b'HASH'), log.replace(b'H2-STOP 1', b'H2-STOP 2'),
                    log.replace(b'H2-STOP 1', b'H2-READBACK'), recorded('adjacent')[3]):
            with self.assertRaises(ValueError):
                rec.check_rescue(m, bad, trace, disk)
        # Recompute the log hash so this exercises the opcode check itself.
        bad = trace.replace(b'opcode 0x28\n', b'opcode 0x2a\n', 1)
        m['rescue']['scsi_sha256'] = rec.digest(bad)
        with self.assertRaisesRegex(ValueError, 'discovery I/O'):
            rec.check_rescue(m, log, bad, disk)

    def test_recovery_requires_sync_then_readback(self):
        m, _, _, log, trace = recorded('restart')
        disk = preimage(m)
        lines = trace.splitlines(True)
        i = next(i for i, row in enumerate(lines) if b'opcode 0x2a' in row)
        for rows in (lines[:i]+lines[i+1:], lines[:i+1]+lines[i+2:], lines[:i+2]+lines[-2:],
                     lines[:i+1]+lines[i:], lines[:-1]):
            bad = b''.join(rows)
            m['rescue']['scsi_sha256'] = rec.digest(bad)
            with self.assertRaises(ValueError):
                rec.check_rescue(m, log, bad, disk)

    def test_recovery_requires_new_guest_and_both_hashes(self):
        m, _, _, log, trace = recorded('cut')
        disk = preimage(m)
        r = m['rescue']
        for changes in ({'boot': m['boot']}, {'start_ns': m['stop_ns']}, {'after': r['before']},
                        {'qmp': []}, {'after': m['backup']['part.backup.img']}):
            with self.assertRaises(ValueError):
                rec.check_rescue(dict(m, rescue=dict(r, **changes)), log, trace, disk)
        for bad in (log.replace(b'H2-READBACK', b'READBACK'), log.replace(b'H2-HASH ', b'H2-HASH 0', 1),
                    log.replace(b'sda15', b'sda16'), log.replace(b'H2-READBACK', b'BUG:\nH2-READBACK')):
            with self.assertRaises(ValueError):
                rec.check_rescue(m, bad, trace, disk)


if __name__ == '__main__':
    unittest.main(verbosity=2)
