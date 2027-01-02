#!/usr/bin/env python3
"""离线回归 cache-audit.sh；在临时仓根模拟目录状态，不依赖本机缓存。"""
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest


class CacheAudit(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.script = self.root / 'kernel/build/scripts/cache-audit.sh'
        self.ledger = self.root / 'kernel/build/versions/cache-ledger.tsv'
        self.layout = self.root / 'device/versions/layout.tsv'
        for file in (self.script, self.ledger, self.layout):
            file.parent.mkdir(parents=True)
        shutil.copyfile(Path(__file__).with_name(self.script.name), self.script)
        self.ledger.write_text(
            'path\tphysical\tclass\tsize\tregen\tshare\tnote\tpresence\n'
            'build/\t仓库内\tworkdir\t1G\t-\t-\t-\trequired\n'
            'runs/\t仓库内\tlog\t-\t-\t-\t-\ton-demand\n'
            'restore/\t仓库内\tartifact\t-\t-\t-\t-\tabsent\n')
        self.layout.write_text('zone\tpath\tvcs\tnote\ncache\tbuild/\tignore\t-\n')
        (self.root / 'build').mkdir()

    def audit(self, rc, mode='--check'):
        result = subprocess.run(['bash', self.script, mode], cwd=self.script.parent,
                                env={'HOME': str(self.root), 'PATH': '/usr/bin:/bin'},
                                text=True, capture_output=True)
        self.assertEqual(result.returncode, rc, result.stdout + result.stderr)
        if rc:
            self.assertNotIn('PASS:', result.stdout)
        return result.stdout

    def test_on_demand(self):
        self.assertIn('按需未建 1', self.audit(0))
        runs = self.root / 'runs'
        runs.mkdir()
        self.assertIn('按需未建 0', self.audit(0))
        runs.rmdir()
        runs.symlink_to('missing')
        self.audit(1)
        runs.unlink()
        runs.touch()
        self.audit(1)

    def test_historical_path_returns(self):
        restore = self.root / 'restore'
        restore.symlink_to('missing')
        self.audit(1)
        restore.unlink()
        restore.mkdir()
        self.audit(1)

    def test_required_and_link_target(self):
        build = self.root / 'build'
        build.rmdir()
        self.ledger.write_text(self.ledger.read_text().replace('1G', '0（已删）'))
        self.audit(1)
        (self.root / 'other').mkdir()
        build.symlink_to('other')
        self.audit(1)
        self.ledger.write_text(self.ledger.read_text().replace('仓库内', '~/other/', 1))
        self.audit(0)
        build.unlink()
        build.symlink_to('device')
        self.audit(1)

    def test_clone_and_parent_directory(self):
        with self.ledger.open('a') as f:
            f.write('src/linux/\t仓库内\tclone\t-\t-\t-\t-\trequired\n')
        repo = self.root / 'src/linux'
        repo.mkdir(parents=True)
        self.audit(1)
        (repo / '.git').mkdir()
        self.audit(0)
        repo.parent.rename(self.root / 'other')
        repo.parent.symlink_to('other')
        self.audit(1)

    def test_cache_zone_requires_resident_rows(self):
        layout = self.layout.read_text()
        for key in ('restore/', 'runs/', 'new/'):
            with self.subTest(key=key):
                self.layout.write_text(layout + f'cache\t{key}\tignore\t-\n')
                self.audit(1)
        self.layout.unlink()
        self.audit(1)

    def test_malformed_ledger(self):
        ledger = self.ledger.read_text()
        for bad in ('', ledger + 'broken\n', ledger + ledger.splitlines(True)[1],
                    ledger.replace('absent', 'optional'), ledger.replace('runs/', '../runs/'),
                    ledger.replace('仓库内', 'unknown')):
            self.ledger.write_text(bad)
            self.audit(1)

    def test_read_only_views(self):
        self.assertIn('absent', self.audit(0, '--list'))
        sizes = self.audit(0, '--sizes')
        self.assertIn('build/', sizes)
        self.assertNotIn('restore/', sizes)
        self.assertFalse((self.root / 'runs').exists())


if __name__ == '__main__':
    unittest.main()
