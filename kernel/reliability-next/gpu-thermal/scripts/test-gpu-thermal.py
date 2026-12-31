#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Regression tests for the read-only Elden GPU inventory (no device or DTB)."""
from contextlib import redirect_stdout
import io
from pathlib import Path
import runpy
import unittest

HERE = Path(__file__).resolve().parent
CHECK = runpy.run_path(str(HERE / 'check-gpu-thermal.py'))
TEXT = (HERE.parent / 'reports/artifacts/gpu-bindings-20261231/vk189.tsv').read_text()


def snapshot(text):
    with redirect_stdout(io.StringIO()):
        return CHECK['snapshot'](text)


class CoolingTest(unittest.TestCase):
    def test_bins(self):
        fuse, bit, opps, maps = snapshot(TEXT)
        self.assertEqual((fuse, bit, len(opps)), (232, 2, 17))
        bins = list(CHECK['table'](opps, maps))
        self.assertEqual([len(f) for f, _ in bins], [15, 14, 14, 13, 11])
        self.assertEqual([len(bad) for _, bad in bins], [0, 0, 0, 8, 8])
        self.assertEqual({t for _, bad in bins for _, t in bad}, {'passive3'})
        # Both bits 1 and 2 select 14 points, but not the same 14.
        self.assertEqual(snapshot(TEXT.replace('1100000000\n', '1150000000\n'))[1], 1)

    def test_changed_snapshot(self):
        for old, new in [
            ('\t5\t105000\tcooling_device2', '\t0\t105000\tcooling_device2'),
            ('\t2\t70000\tcooling_device2', '\t2\t70000\tcooling_device3'),
            ('cooling_device2\t13', 'cooling_device2\t12'),
            ('opp\t900000000\t16', 'opp\t900000000\t17'),
            ('passive3\t105000\t13\t13', 'passive3\t105000\t14\t14'),
            ('gpuss7-thermal', 'gpuss1-thermal'),
            ('end\tsame-boot', 'end\tnew-boot'),
        ]:
            with self.subTest(old=old):
                self.assertIn(old, TEXT)
                with self.assertRaises(ValueError):
                    snapshot(TEXT.replace(old, new))
        for line in TEXT.splitlines(keepends=True):
            if line.startswith(('map\t', 'bind\t', 'zone\t')):
                with self.subTest(line=line), self.assertRaises(ValueError):
                    snapshot(TEXT.replace(line, '', 1))

    def test_boundary(self):
        _, _, opps, maps = snapshot(TEXT)
        # A synthetic state equal to the smallest maximum is legal; this is
        # not a proposal to reduce the real cooling requirement.
        for trips in maps.values():
            trips[-1] = ('passive3', 105000, 10, 10)
        self.assertFalse(any(bad for _, bad in CHECK['table'](opps, maps)))
        maps['gpuss7-thermal'][-1] = ('passive3', 105000, 11, 11)
        self.assertEqual(list(CHECK['table'](opps, maps))[-1][1], [('gpuss7-thermal', 'passive3')])


if __name__ == '__main__':
    unittest.main()
