#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Read-only snapshot regressions. No DT tools, kernel checkout or device needed."""
import re
import unittest

from rails import HC, HS, INPUTS, NXP, PHY, PMIC, S4G, SAMPLE, UTS, snapshot

TEXT = SAMPLE.read_text()


class Rails(unittest.TestCase):
    def reject(self, before, after):
        self.assertEqual(TEXT.count(before), 1, before)
        with self.assertRaises((ValueError, KeyError)):
            snapshot(TEXT.replace(before, after))

    def test_replay(self):
        parents, votes = snapshot(TEXT)
        self.assertEqual(votes, SAMPLE.with_name('votes.tsv').read_text())
        self.assertEqual(len(parents), 40)
        self.assertEqual(parents[S4G], 'regulator-dummy')
        self.assertEqual(len(votes.splitlines()), 11)

    def test_boundaries(self):
        for before, after in [(UTS, UTS + '-dirty'), ('\t_b\n', '\t_a\n'),
                              ('configured', 'suspended'), ('high-speed', 'full-speed'),
                              ('ptn3222', 'other'), ('same-boot\tpstore-empty', 'new-boot'),
                              ('scratch-absent', 'scratch-present'), ('vdd-s4-supply', 'vdd-s1-supply')]:
            with self.subTest(before=before):
                self.reject(before, after)

    def test_omitted_and_duplicate_evidence(self):
        for row in TEXT.splitlines(keepends=True):
            if row.startswith(('cell\t', 'rail\t', 'driver\t', 'missing\t')) or any(
                    row.lstrip().startswith(dev + '-' + key + ' ') for dev, key in INPUTS):
                with self.subTest(row=row.strip()):
                    self.reject(row, '')
                    self.reject(row, row * 2)

    def test_handles(self):
        # Handle renumbering is fine if all references move together.
        moved = TEXT.replace('\t182\n', '\t811\n')
        self.assertNotEqual(moved, TEXT)
        self.assertEqual(snapshot(moved), snapshot(TEXT))
        for dev, key, orig, other in [(HS, 'phys', 183, 352), (HC, 'phys', 352, 183),
                                      (HS, 'vdda12-supply', 182, 355),
                                      (PHY, 'vdda-pll-supply', 182, 355),
                                      (PMIC, 'vdd3-supply', 121, 122),
                                      (NXP, 'phandle', 183, 188)]:
            with self.subTest(dev=dev, key=key):
                self.reject(f'{dev}\t{key}\t{orig}\n', f'{dev}\t{key}\t{other}\n')
        self.reject('summary\n', f'cell\t{HC}\tvccq2-supply\t121\nsummary\n')

    def test_vote_not_rail_total(self):
        def toggle(text, consumer):
            pattern = r'(?m)^( +' + re.escape(consumer) + r' +)([01]) '
            changed, n = re.subn(pattern, lambda m: m[1] + str(1 - int(m[2])) + ' ', text)
            self.assertEqual(n, 1)
            return changed

        # Swap the votes while preserving both regulator totals.
        swapped = TEXT
        for consumer in [NXP + '-vdd1v8', PMIC + '-vdd18', NXP + '-vdd3v3', PMIC + '-vdd3']:
            swapped = toggle(swapped, consumer)
        with self.assertRaisesRegex(ValueError, 'vote changed'):
            snapshot(swapped)
        for dev, key in INPUTS:
            with self.subTest(dev=dev, key=key), self.assertRaisesRegex(ValueError, 'vote changed'):
                snapshot(toggle(TEXT, dev + '-' + key))

    def test_parent_not_voltage(self):
        # Two 1.2 V outputs: keep consumer names and all DT cells intact.
        bad = TEXT.replace('       vreg_l1d_1p2 ', '       temp ').replace(
            '       vreg_l3g_1p2 ', '       vreg_l1d_1p2 ').replace('       temp ', '       vreg_l3g_1p2 ')
        with self.assertRaisesRegex(ValueError, '88e3000.phy-vdda12'):
            snapshot(bad)
        self.reject('       vreg_l3g_1p2 ', '      vreg_l3g_1p2 ')
        s4g = next(line for line in TEXT.splitlines() if line.lstrip().startswith(S4G + ' '))
        self.reject(s4g, re.sub(r' 0 ', ' 1 ', s4g, count=1))
        self.reject('    camera_ldo1 ', '       new-load 0 0mA 0mV 0mV\n    camera_ldo1 ')


if __name__ == '__main__':
    unittest.main()
