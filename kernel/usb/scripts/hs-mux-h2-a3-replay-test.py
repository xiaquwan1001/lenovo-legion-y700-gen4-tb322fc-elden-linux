#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Regression and rejection tests. Only temporary text copies are mutated."""
import contextlib
from dataclasses import replace
import io
from pathlib import Path
import runpy
import shutil
import tempfile
import unittest


R = runpy.run_path(str(Path(__file__).with_name('hs-mux-h2-a3-replay.py')))
F0 = R['A1'] / 'a1-f0-pulse1'
F1 = R['A1'] / 'a1-f1-pulse1'
NOSPLASH = R['A2'] / 'nosplash1'


class ArchiveReplay(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.rows = R['rounds']()
        cls.digests = R['cmdlines'](R['A2'])

    def copy(self, src):
        tmp = tempfile.TemporaryDirectory(prefix='h2-a3-')
        self.addCleanup(tmp.cleanup)
        dst = Path(tmp.name) / src.name
        for path in src.rglob('*'):
            if path.suffix in ('.txt', '.sha256') and path.is_file():
                target = dst / path.relative_to(src)
                target.parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(path, target)
        return dst

    def reject(self, d, message):
        with self.assertRaisesRegex(ValueError, message):
            R['replay'](d, self.digests)

    def test_five_boot_regression(self):
        self.assertEqual([(r.group, r.seconds, r.gs, r.pid, r.overlap) for r in self.rows], [
            ('F1', 37, 0, 0, 0), ('F0', None, 960, 280, 72_407_676),
            ('F1', 37, 0, 0, 0), ('F0', None, 739, 276, 72_581_443),
            ('nosplash', 37, 0, 0, 0)])
        self.assertTrue(all(r.error == '-116' and r.late == 'absent' for r in self.rows))
        self.assertEqual([r.journal_stop for r in self.rows], [True, False, True, False, True])
        with contextlib.redirect_stdout(io.StringIO()) as out:
            R['table'](self.rows)
        self.assertIn('cause=UNPROVEN', out.getvalue())
        self.assertIn('F0 automatic=0/2 overlap=2/2', out.getvalue())
        self.assertIn('F1 automatic=2/2 overlap=0/2', out.getvalue())
        self.assertIn('nosplash automatic=1/1 overlap=0/1', out.getvalue())

    def test_reused_ram_or_broken_production_chain(self):
        for patch in [dict(ram=self.rows[2].ram), dict(post=self.rows[4].pre)]:
            with self.assertRaisesRegex(ValueError, 'reused boot|production chain'):
                R['validate_chain']([replace(self.rows[0], **patch), *self.rows[1:]])

    def test_old_label_does_not_classify_nosplash(self):
        window = (NOSPLASH / 'window.txt').read_text()
        self.assertIn('PASS C1 boot cmdline ignore-serial ', window)
        self.assertEqual(R['group_for'](NOSPLASH, window, self.digests), 'nosplash')

    def test_transplanted_cmdline_and_manifest(self):
        d = self.copy(F1)
        for name in ('ram-cmdline.sha256', 'raw.sha256'):
            shutil.copyfile(F0 / name, d / name)
        self.reject(d, 'image / effective cmdline')

    def test_transplanted_history(self):
        d = self.copy(F1)
        shutil.copyfile(F0 / 'manual/sample-history.txt', d / 'sample-history.txt')
        self.reject(d, 'journal boot pair')

    def test_transplanted_samples_even_with_receipt(self):
        d = self.copy(F1)
        for name in ('samples.txt', 'sample-readback.txt'):
            shutil.copyfile(F0 / 'manual' / name, d / name)
        self.reject(d, 'sample receipt')

    def test_manual_is_not_auto(self):
        d = self.copy(F0)
        path = d / 'window.txt'
        fake = f'NCM SSH boot={self.rows[1].post} after 27 s\nPASS restored production _b experiment_rc=0'
        path.write_text(path.read_text().replace('No new NCM boot ID within 190 s', fake))
        self.reject(d, 'manual / deadline conflict')

    def test_auto_outside_deadline(self):
        d = self.copy(F1)
        path = d / 'window.txt'
        path.write_text(path.read_text().replace('after 37 s', 'after 191 s'))
        self.reject(d, 'automatic restore witness')

    def test_wrong_fence(self):
        d = self.copy(F0)
        path = d / 'pulse1/device/run.txt'
        path.write_text(path.read_text().replace('error=-116', 'error=-110'))
        self.reject(d, 'pulse token')

    def test_incomplete_journal_and_missing_cleanup(self):
        d = self.copy(F1)
        path = d / 'sample-history.txt'
        path.write_text(path.read_text().replace('reader_rc=0', 'reader_rc=1', 1))
        self.reject(d, 'journal reader')
        shutil.copyfile(F1 / path.name, path)
        path = d / 'trace-readback.txt'
        path.write_text(path.read_text().replace('PASS cleanup', 'FAIL cleanup'))
        self.reject(d, 'trace cleanup')

    def test_controls_and_relabelled_text_are_not_fault_lines(self):
        d = self.copy(F1)
        normal = (R['CONTROL'] / 'line.txt').read_text()
        for text, why in [(normal, 'foreign LINE'),
                          ((R['A1'] / 'ignore-serial.serial.txt').read_text(), 'unverified late'),
                          (normal.replace(normal.split('boot=')[1].split()[0], self.rows[0].ram),
                           'unverified late'), ('115.000000 kernel-restart\n', 'unverified late')]:
            (d / 'line.txt').write_text(text)
            self.reject(d, why)

    def test_disjoint_or_sparse_samples_do_not_establish_overlap(self):
        intersect = R['intersection']
        a, b = [1, 2], [3, 4]
        self.assertEqual(intersect(a, b, (a, b)), 0)
        for a, b, observed in [([1, 10], [4, 7], [1, 10]),
                               ([1, 3, 5, 7], [2, 4, 6, 8], [1, 3, 4, 5, 7]),
                               ([1, 3, 2_000_000, 2_000_002], [2, 4, 2_000_001],
                                [1, 3, 2_000_000, 2_000_002])]:
            with self.assertRaisesRegex(ValueError, 'sparse or interrupted'):
                intersect(a, b, (observed, b))


if __name__ == '__main__':
    unittest.main()
