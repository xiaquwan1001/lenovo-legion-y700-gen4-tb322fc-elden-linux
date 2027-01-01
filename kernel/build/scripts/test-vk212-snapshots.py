#!/usr/bin/env python3
"""Check the provenance labels on fixed captures, not the running binary."""
from pathlib import Path
import re
import unittest

KERNEL = Path(__file__).resolve().parents[2]
REGISTRY = (KERNEL / 'build/versions/vk-registry.tsv').read_text().splitlines()
SAMPLES = (
    ('reliability-next/gpu-thermal', 'gpu-bindings-20261231', 'vk189.tsv', 'gpu-bindings-20261231'),
    ('reliability-next/flash', 'flash-stop-20261231', 'vk189.tsv', 'flash-stop-decision-20261231'),
    ('reliability-next/board-power', 'rails-20270101', 'vk212.txt', 'rails-decision-20270101'),
    ('daily-next/media', 'iris-vk212-20270101', 'info.txt', 'iris-vk212-20270101'),
    *(('reliability-next/cpu-opp', 'scmi-20270101', name, 'scmi-decision-20270101')
      for name in ('vk212.txt', 'vk212-check.txt', 'vk212-final.txt')),
)


def builds(uts):
    return [row.split('\t', 1)[0] for row in REGISTRY if f'UTS `{uts}`' in row]


def production_labels(text):
    # Only positive production labels used in these reports. Paths, UTS and
    # comparisons such as “不是按短号推断的 vk189” are not build labels.
    return re.findall(r'(?:生产\s+|核\s+|不能用\s+)(vk\d+)\b|'
                      r'\b(vk\d+)(?=\s+(?:在机|实机样本|样本应返回))', text)


class Provenance(unittest.TestCase):
    def test_labels(self):
        self.assertFalse(production_labels('不是按短号推断的 vk189。路径 vk189.tsv'))
        for old in ('生产 vk189：', '[vk189 实机样本]', '核 vk189 / Linux', '| vk189 在机 |'):
            self.assertTrue(production_labels(old), old)

    def test_same_localversion(self):
        self.assertEqual(builds('7.3.1-debug-vk189-suspend-00002-g4da9a8b69fc8-dirty'), ['vk189'])
        self.assertEqual(builds('vk189'), [])

    def test_captures(self):
        for leaf, run, filename, report in SAMPLES:
            with self.subTest(leaf=leaf):
                folder = KERNEL / leaf
                source = folder / 'reports/artifacts' / run / filename
                first = source.read_text().splitlines()[0].split('\t')
                if leaf.endswith('/cpu-opp'):
                    tag, uts, slot, _ = first[0].split()
                    self.assertEqual((tag, slot), ('board', '_b'))
                elif filename == 'info.txt':
                    uts, = first
                else:
                    self.assertEqual((first[0], first[2]), ('board', '_b'))
                    uts = first[1]
                self.assertTrue(uts.endswith('-g0c176e8fd5eb'))
                self.assertEqual(builds(uts), ['vk212'])
                self.assertEqual(builds(uts + '-dirty'), [])
                body = (folder / 'reports' / (report + '.md')).read_text()
                self.assertIn('vk212', body)
                self.assertIn(f'artifacts/{run}/{filename}', body)
                if filename == 'vk189.tsv':
                    for text in (body, (folder / 'README.md').read_text()):
                        labels = {a or b for a, b in production_labels(text)}
                        self.assertEqual(labels, {'vk212'})


if __name__ == '__main__':
    unittest.main()
