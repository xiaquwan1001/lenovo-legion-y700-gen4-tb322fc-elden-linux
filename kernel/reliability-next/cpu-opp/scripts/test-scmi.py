#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Recheck committed extracts and mutations. No kernel tree, device or VM needed."""
from contextlib import redirect_stdout
import io
import re
import unittest

from initcall_order import CASES, timeline
from scmi_lab import ARMS, B01, SAMPLE, check_log, digest, read_levels

DATA = SAMPLE.parent
META = dict(s.split('\t', 1) for s in (B01 / 'identity.tsv').read_text().splitlines())


class Scmi(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tables = [[], []]
        for line in (DATA / 'tables.tsv').read_text().splitlines():
            domain, hz, gem, mc = map(int, line.split('\t'))
            cls.tables[domain].append((hz, gem, mc))
        parts = (DATA / 'guests.txt').read_text().split('=== ')[1:]
        cls.logs = {}
        cls.hashes = {}
        for part in parts:
            title, log = part.split('\n', 1)
            arm, sha = title.split()
            if not re.fullmatch('[0-9a-f]{64}', sha) or arm in cls.logs:
                raise ValueError(title)
            cls.logs[arm] = log
            cls.hashes[arm] = sha

    def test_levels(self):
        self.assertEqual(digest(DATA / 'tables.tsv'), '317de4f2661936f36d94436e4f6385b5074d5b1f951e738d77edd39ba7bb022c')
        for sample in (SAMPLE, DATA / 'vk212-check.txt', DATA / 'vk212-final.txt'):
            levels = read_levels(sample.read_text())
            for i, (normal, boost) in enumerate(levels):
                self.assertEqual([k * 1000 for k in normal], [row[0] for row in self.tables[i]])
                self.assertEqual(boost, [4204800, 4320000] if i else [])

    def test_bad_sample(self):
        sample = SAMPLE.read_text()
        for old, new in [('g0c176e8fd5eb', 'g0c176e8fd5eb-dirty'), ('cpu7 policy6', 'cpu7 policy0'),
                         ('opp 6 4204800000 4204800 Y Y Y', 'opp 6 4204800000 4204800 Y Y N'),
                         ('current 6 1 1017600', 'current 6 1 4320000'), ('boost 0', 'boost 1'),
                         ('node ebi', 'request ebi cpu6 3 0 0\nnode ebi'), ('scratch-absent', 'scratch-present')]:
            with self.subTest(old=old), self.assertRaises(ValueError):
                read_levels(sample.replace(old, new, 1))

    def test_archived_order(self):
        order = (DATA / 'order.txt').read_text()
        self.assertEqual(order.splitlines()[0], 'Image ' + META['IMAGE_SHA256'])
        cases = re.split(r'(?m)^(\w+) boot ', order)
        self.assertEqual(cases[1::2], list(CASES))
        for arm, block in zip(cases[1::2], cases[2::2]):
            with self.subTest(arm=arm):
                self.assertTrue(block.splitlines()[0].endswith('log ' + CASES[arm][2]))
                summary, = [s for s in block.splitlines() if s.startswith('T1 OPP')]
                excerpt = '\n'.join(s for s in block.splitlines() if s.startswith('['))
                out = io.StringIO()
                with redirect_stdout(out):
                    timeline(excerpt)
                self.assertEqual(out.getvalue().strip(), summary)
                marker = next(s for s in excerpt.splitlines() if 'SMCCC:' in s)
                for bad in (marker.replace('T1]', 'T2]'), re.sub(r'0\.\d+', '0.000001', marker)):
                    with self.assertRaises(ValueError):
                        timeline(excerpt.replace(marker, bad))

    def test_matrix(self):
        self.assertEqual(tuple(self.logs), ARMS)
        repeats = (DATA / 'repeat.tsv').read_text().splitlines()[1:]
        self.assertEqual(len(repeats), len(ARMS))
        for expected, row in zip(ARMS, repeats):
            arm, first, second = row.split('	')
            self.assertEqual((arm, first), (expected, self.hashes[expected]))
            self.assertRegex(second, '^[0-9a-f]{64}$')
            self.assertNotEqual(first, second)
        for arm, log in self.logs.items():
            with self.subTest(arm=arm):
                check_log(arm, log, self.tables, META['UTS'])

    def test_false_passes(self):
        # Keep successful insmod and done markers: neither is a verdict.
        for arm, old, new in [
            ('auto', 'domain=0 ret=-517', 'domain=0 ret=-19'),
            ('auto-dt', 'cpu cpu7: error -EPROBE_DEFER:', 'cpu cpu0: error -EPROBE_DEFER:'),
            ('auto-guard', 'attempts=3 bound=1', 'attempts=1 bound=1'),
            ('auto-guard-dt', 'failed to get clk: -2', 'failed to get clk: -5'),
            ('auto-big', 'policy=0 related=0-5', 'policy=0 related=0-7'),
            ('auto-guard-big', 'policy=6 related=6-7', 'missing'),
            ('late', 'Unable to get path1', 'Unable to get path0'),
            ('preflight', 'writes=17 votes=0', 'writes=17 votes=1'),
            ('ready', 'matched=14 sets=14', 'matched=14 sets=0'),
            ('preloaded', 'icc_writes=0', 'icc_writes=1'),
            ('static', '8752000 1400000 8752000 1400000', '8752000 1400000 0 0'),
            ('rollback-guard', 'turbo=2', 'turbo=0'),
            ('no-icc', 'Power down', 'Kernel panic'),
            ('no-table', 'Linux version ', 'Linux version other-'),
        ]:
            with self.subTest(arm=arm):
                self.assertIn(old, self.logs[arm])
                with self.assertRaises(ValueError):
                    check_log(arm, self.logs[arm].replace(old, new, 1), self.tables, META['UTS'])


if __name__ == '__main__':
    unittest.main()
