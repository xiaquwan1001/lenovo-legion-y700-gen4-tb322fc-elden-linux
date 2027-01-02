#!/usr/bin/env python3
"""No scheduler, window, hook, launch, probe or device code is executed."""
import hashlib
import json
import os
from pathlib import Path
import runpy
import secrets
import subprocess
import sys
import tempfile
import unittest

TOOL = Path(__file__).resolve().with_name('prepare-daily-h09-review.py')
review = runpy.run_path(str(TOOL))
OUT = review['OUT']
Stop = review['Stop']


class ReviewTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        if OUT.resolve() != OUT:
            raise RuntimeError('need local device/out')
        OUT.mkdir(exist_ok=True)
        cls.src = review['snapshot'](review['ROOT'])

    def setUp(self):
        tmp = tempfile.TemporaryDirectory(prefix='h09-review-test-', dir=OUT)
        self.addCleanup(tmp.cleanup)
        self.work = Path(tmp.name)

    def cli(self, name, rc=0):
        flags = '-IOB' if sys.flags.optimize else '-IB'
        run = subprocess.run([sys.executable, flags, str(TOOL), name], cwd=self.work,
                             stdin=subprocess.DEVNULL, capture_output=True, timeout=20)
        self.assertEqual(run.returncode, rc, run.stderr)
        return run

    def package(self):
        name = 'h09-review-' + secrets.token_hex(12)
        self.cli(name)
        dest = OUT / name
        self.addCleanup(dest.rmdir)
        file = dest / 'review.json'
        self.addCleanup(file.unlink)
        self.assertEqual(list(dest.iterdir()), [file])
        self.assertEqual(dest.stat().st_mode & 0o777, 0o700)
        self.assertEqual(file.stat().st_mode & 0o777, 0o600)
        return file

    def test_identical_two_builds_and_consumers(self):
        data = self.package().read_bytes()
        self.assertEqual(data, self.package().read_bytes())
        report = json.loads(data)
        self.assertEqual(len(report['sources']), 36)
        self.assertEqual(len(report['historical']), 12)
        self.assertEqual(len(report['d02_required']), 23)
        self.assertEqual(report['d02_required']['probe.sh'], {'status': 'missing non-mock dispatcher'})
        self.assertEqual(sum(r['status'] == 'OFFLINE_ONLY verdict' for r in report['d02_required'].values()), 3)
        self.assertEqual(set(report['entrypoints']), {'D00', 'D01', 'D02', 'recover'})
        texts = report['texts']
        self.assertEqual(len(texts), 6)
        for key, row in texts.items():
            self.assertEqual(hashlib.sha256(row['text'].encode()).hexdigest(), row['sha256'], key)
            self.assertNotIn('/in/mock.py', row['text'])
        self.assertEqual(texts['H09/window.sh']['sha256'],
                         '6e1d378f90a8a68051f01aeaea43d527c1de2330592aa230fe00a71e2ea05a82')
        self.assertEqual(texts['D02/hooks.sh']['sha256'],
                         '8f533569167987752dde37fccff45f6ecc928636ea57d492909f24f1b08b0675')
        self.assertNotEqual(texts['D02/hooks.sh'], texts['reference-only/hooks.sh'])
        self.assertIn('hook.pending', texts['D02/hooks.sh']['text'])
        self.assertIn('offline-fixture', texts['D02/hooks.sh']['text'])
        self.assertIn('not a sandbox rehearsal', texts['H09/window.sh']['text'])
        self.assertIn('D00/guard.sh', texts['D00/probe.sh']['text'])
        self.assertIn('D01/hooks.sh', texts['D01/probe.sh']['text'])
        print('review.json sha256:', hashlib.sha256(data).hexdigest())

    def test_identity_path_is_not_relocatable(self):
        # Lexical paths only. Never resolve/read any device data.
        original = review['ROOT'] / review['SUPPORT']['identity.py']
        moved = OUT / 'daily-placeholder' / 'D02' / 'identity.py'
        self.assertEqual(original.parents[3], review['ROOT'])
        self.assertEqual(moved.parents[3], review['ROOT'] / 'device')

    def test_refuse_overwrite(self):
        package = self.package()
        before = package.read_bytes(), package.stat().st_ino, package.stat().st_mtime_ns
        self.assertIn(b'output exists', self.cli(package.parent.name, 65).stderr)
        self.assertEqual(before, (package.read_bytes(), package.stat().st_ino, package.stat().st_mtime_ns))

    def test_refuse_run_or_traversal(self):
        for name in ('daily-sample', 'h09-review-../x', 'h09-review-/x'):
            self.assertIn(b'invalid review name', self.cli(name, 65).stderr)

    def test_private_copy_drift(self):
        # Worktree side of snapshot is a private copy; Git still reads the local HEAD.
        for name, content in self.src.items():
            path = self.work / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(content)
        bad = self.work / review['PATCH']
        bad.write_bytes(bad.read_bytes() + b'\n')
        with self.assertRaisesRegex(Stop, 'worktree drift: .*window.patch'):
            review['snapshot'](self.work)
        real = bad.rename(bad.with_suffix('.copy'))
        real.write_bytes(self.src[review['PATCH']])
        bad.symlink_to(real)
        with self.assertRaisesRegex(Stop, 'missing/indirect: .*window.patch'):
            review['snapshot'](self.work)

    def test_refuse_injected_hook(self):
        name = review['SUPPORT']['hooks.sh']
        bad = self.src[name].replace(b'umask 077\n', b'umask 077\npython3 -IB /in/mock.py hooks "$@"\n', 1)
        with self.assertRaisesRegex(Stop, 'source pin drift'):
            review['build']({**self.src, name: bad}, self.work)
        self.assertEqual(list(self.work.iterdir()), [])

    def test_refuse_extra_or_missing_source(self):
        for bad in ({**self.src, 'H09/mock.py.txt': b'stub'},
                    {k: v for k, v in self.src.items() if k != review['LAUNCH']}):
            with self.assertRaisesRegex(Stop, 'unexpected source set'):
                review['build'](bad, self.work)
        self.assertEqual(list(self.work.iterdir()), [])

    def test_refuse_old_window_for_new_launch(self):
        old, _, _ = review['reconstruct'](self.src, self.work)
        with self.assertRaisesRegex(Stop, 'launcher window mismatch'):
            review['inspect'](self.src, old, old['H09/window.sh'])


if __name__ == '__main__':
    os.umask(0o077)
    unittest.main(verbosity=2)
