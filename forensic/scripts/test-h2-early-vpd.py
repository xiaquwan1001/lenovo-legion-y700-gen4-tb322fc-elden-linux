#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""B17: trace replay and restricted LU NAA evidence. No VM, mounts or devices."""
from hashlib import sha256
import json
from pathlib import Path
import re
import runpy
import tempfile
import unittest
from unittest.mock import patch

import h2_early_root as root
import h2_early_vpd as v

HERE = Path(__file__).resolve().parent
ART = HERE.parent / 'reports/artifacts/h2-c1-early-vpd-20270102'
FIX = runpy.run_path(str(HERE / 'test-h2-early-root.py'))
LU = bytes.fromhex('5000cc0000220001')
PORT = bytes.fromhex('5000cc0000330001')


def records(index):
    rows = (ART / f'set{index}.jsonl').read_text().splitlines()
    return dict(zip(v.ARMS, map(json.loads, rows), strict=True))


def samples(row):
    return re.findall(r'^(?:vpd_pg83|wwid) (\S+)$', row['serial'], re.M)


def projection(rows):
    # Only the paired sysfs values are from QEMU. The B14 root and path are synthetic.
    plan, stages = FIX['fixture'](drift=True)
    unit = sha256(b'B17 LU NAA\0' + LU).hexdigest()
    disk = root.lun_digest(FIX['CTRL'], unit, '0', '73728', '4096')
    plan = plan.replace('B14 ', 'B17 ').replace(FIX['DISK'], disk)
    for i, row in enumerate(rows):
        line, = [s for s in stages[i].splitlines() if ' parent ' in s]
        prefix, parent = line.split(' parent ')
        fields = parent.split()
        evidence = ' '.join([prefix, 'vpd', fields[1], fields[2], *samples(row), fields[2]])
        stages[i] = stages[i].replace(line, line.removesuffix(' ' + FIX['UNIT']) + '\n' + evidence)
    return plan, stages


class Replay(unittest.TestCase):
    def test_controls(self):
        ids = set()
        for index in (1, 2):
            rows = records(index)
            initrds = {True: set(), False: set()}
            for arm, row in rows.items():
                boot, naa = v.check(row, arm, row['challenge'])
                ids.update((boot, row['challenge']))
                initrds[arm.startswith('ufs')].add(row['initrd'])
                expected = {'usb-lu': LU, 'usb-port': LU, 'usb-other': LU[:-1] + b'\x02'}
                self.assertEqual(naa, expected.get(arm))
                if arm.startswith('usb'):
                    self.assertEqual(row['discovery'].count(' command 18 '), 1 if arm == 'usb' else 22)
            self.assertEqual([len(s) for s in initrds.values()], [1, 1])
            self.assertTrue(initrds[True].isdisjoint(initrds[False]))
            self.assertEqual(samples(rows['ufs']), samples(rows['ufs-serial']))
            self.assertNotEqual(samples(rows['ufs']), samples(rows['ufs-drive']))
            a, b, c = (samples(rows[k]) for k in ('usb-lu', 'usb-port', 'usb-other'))
            self.assertNotEqual(a[0], b[0])  # a whole-page hash would see a new LU
            self.assertEqual(a[1], b[1])
            self.assertNotEqual(a[1], c[1])
            self.assertEqual(len({re.search('^vpd_pg80 (.*)$', rows[k]['serial'], re.M)[1]
                                  for k in ('usb-lu', 'usb-port', 'usb-other')}), 1)
        self.assertEqual(len(ids), 28)

    def test_all_serial_rows_and_challenges(self):
        for arm, row in records(1).items():
            lines = row['serial'].splitlines(True)
            for i, line in enumerate(lines):
                for replacement in ('', line * 2):
                    serial = ''.join(lines[:i] + [replacement] + lines[i+1:])
                    with self.subTest(arm=arm, i=i), self.assertRaises(ValueError):
                        v.check(dict(row, serial=serial), arm, row['challenge'])
            with self.assertRaises(ValueError):
                v.check(row, arm, records(2)[arm]['challenge'])
            for key, value in [('rc', 1), ('qmp', []), ('disks', [v.EMPTY]), ('drive', 'other'),
                               ('devices', []), ('trace_sha256', '0' * 64)]:
                with self.assertRaises(ValueError):
                    v.check(dict(row, **{key: value}), arm, row['challenge'])

    def test_command_boundaries_even_with_recomputed_digest(self):
        for arm, row in records(1).items():
            fields = [row['discovery'], *row['intervals']]
            # Move, add or lose commands, including a missing discovery trace.
            for i in range(5):
                for changed in ('', fields[i] + fields[0].splitlines(True)[-1]):
                    if changed == fields[i]:
                        continue
                    trial = fields.copy()
                    trial[i] = changed
                    bad = dict(row, discovery=trial[0], intervals=trial[1:],
                               trace_sha256=sha256(''.join(trial).encode()).hexdigest())
                    with self.subTest(arm=arm, i=i), self.assertRaises(ValueError):
                        v.check(bad, arm, row['challenge'])
            if arm.startswith('ufs'):
                a, b = fields[3].splitlines(True)
                with self.assertRaisesRegex(ValueError, 'intervals'):
                    v.check(dict(row, intervals=['', a, b, fields[4]]), arm, row['challenge'])

    def test_only_private_readonly_drive(self):
        # Stop before spawning QEMU. Keep A4's original argv by default.
        with tempfile.TemporaryDirectory() as tmp, patch.object(v.sp, 'Popen', side_effect=InterruptedError) as popen:
            d = Path(tmp)
            (d / 'blk.raw').touch()
            for name in ('b17a', 'b17b', None):
                with self.assertRaises(InterruptedError):
                    v.Q['boot_vm']('Image', 'initrd', d, [], '', {'limit': 1},
                                   prefix=str(name), readonly_id=name)
                argv = popen.call_args.args[0]
                expected = name + ',readonly=on' if name else 'blk'
                self.assertEqual(argv.count('-drive'), 1)
                self.assertEqual(argv[argv.index('-drive') + 1], 'file=blk.raw,format=raw,if=none,id=' + expected)
            for name in ('', 'a,readonly=off', '/dev/sda', 'a\n'):
                with self.assertRaises(ValueError):
                    v.Q['boot_vm']('Image', 'initrd', d, [], '', {}, readonly_id=name)
            self.assertEqual(popen.call_count, 3)


class Attribution(unittest.TestCase):
    def test_descriptor_framing_and_association(self):
        page, wwid = [bytes.fromhex(x) for x in samples(records(1)['usb-lu'])[:2]]
        self.assertEqual(root.lu_naa(page, wwid), LU)
        for n in range(len(page)):
            with self.assertRaises(root.Refused):
                root.lu_naa(page[:n], wwid)
        desc = b'\x01\x03\0\x08' + LU
        port = b'\x61\x93\0\x08' + PORT
        for body in (desc*2, desc+port[:3], desc+port[:-1], desc+b'\x02\0\0\0',
                     b'\x01\x13'+desc[2:], b'\x01\x23'+desc[2:], b'\x02'+desc[1:],
                     desc[:2]+b'\x01'+desc[3:], desc[:4]+b'\x60'+LU[1:], port,
                     desc+b'\x01\x02\0\x08'+LU):
            with self.assertRaises(root.Refused):
                root.lu_naa(b'\0\x83\0'+bytes([len(body)])+body, wwid)
        for bad in (b'', wwid[:-1], wwid*2, b'naa.' + PORT.hex().encode() + b'\n', wwid.upper()):
            with self.assertRaises(root.Refused):
                root.lu_naa(page, bad)
        extended = bytes.fromhex('6000cc00001234567890abcdef123456')
        self.assertEqual(root.lu_naa(b'\0\x83\0\x14\x01\x03\0\x10' + extended,
                                    b'naa.' + extended.hex().encode() + b'\n'), extended)

    def test_b18_eui_only_stops_b17(self):
        # #980: reproduce the descriptor shape only, never a device identifier.
        # Reuse a fixture NAA payload: even a matching value and two identical
        # cache reads cannot turn a type-2 EUI designator into a type-3 NAA.
        page = b'\x00\x83\x00\x0c\x01\x02\x00\x08' + LU
        wwid = b'eui.' + LU.hex().encode() + b'\n'
        row = {'serial': (f'vpd_pg83 {page.hex()}\nwwid {wwid.hex()}\n') * 2}
        good = records(1)['usb-lu']
        plan, stages = projection([row, good, good])
        with self.assertRaisesRegex(root.Refused, 'unsupported identifier'):
            root.check(plan, stages, profile='B17')

    def test_three_stage_projection(self):
        for index in (1, 2):
            rows, post = records(index), records(3-index)['usb-lu']
            for arm, middle in rows.items():
                args = projection([rows['usb-lu'], middle, post])
                if arm in ('usb-lu', 'usb-port'):
                    self.assertIsNone(root.check(*args, profile='B17'))
                else:
                    with self.subTest(arm=arm), self.assertRaises(root.Refused):
                        root.check(*args, profile='B17')
            # Even a fabricated textual wwid cannot make a vendor-only descriptor an NAA.
            for arm in ('ufs', 'ufs-serial', 'ufs-drive'):
                with self.assertRaisesRegex(root.Refused, 'missing, ambiguous'):
                    root.lu_naa(bytes.fromhex(samples(rows[arm])[0]), b'naa.' + LU.hex().encode() + b'\n')

    def test_no_fallback_or_unbound_cache(self):
        rows = records(1)
        plan, stages = projection([rows['usb-lu']]*3)
        with self.assertRaises(root.Refused):
            root.check(*FIX['fixture'](), profile='B17')
        with self.assertRaises(root.Refused):
            root.check(plan, stages)
        for i, stage in enumerate(stages):
            vpd, = [s for s in stage.splitlines(True) if ' vpd ' in s]
            page, wwid = samples(rows['usb-lu'])[:2]
            for bad in ('', vpd*2, vpd.replace(' vpd ', ' other '), vpd.replace('host', 'host9'),
                        vpd.replace(page, samples(rows['usb-port'])[0], 1), vpd.replace(wwid, wwid[:-2], 1),
                        vpd.replace(page, page.upper()), vpd.replace(page, page[:-1]),
                        vpd.replace(page, '0'*8194), vpd.replace(FIX['CH'], '0'*32),
                        vpd.replace(' ' + page, ' 0 ' + page, 1), vpd.rsplit(' ', 1)[0] + ' 99\n',
                        re.sub(r'(:0 )\d+ ', r'\g<1>99 ', vpd, count=1)):
                trial = stages.copy()
                trial[i] = stage.replace(vpd, bad)
                with self.assertRaises(root.Refused):
                    root.check(plan, trial, profile='B17')
            trial = stages.copy()
            trial[i] = stage.replace(' 4096\n', ' 4096 ' + FIX['UNIT'] + '\n')
            with self.assertRaisesRegex(root.Refused, 'NAA parent'):
                root.check(plan, trial, profile='B17')


if __name__ == '__main__':
    unittest.main()
