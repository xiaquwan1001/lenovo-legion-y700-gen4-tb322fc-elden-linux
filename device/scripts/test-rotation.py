#!/usr/bin/env python3
"""Offline regression tests. No access to the workspace's pitfall DB."""
import contextlib
import datetime as dt
import io
import json
from pathlib import Path
import runpy
import subprocess
import tempfile
from types import SimpleNamespace
import unittest
from unittest.mock import patch

HERE = Path(__file__).resolve().parent
P = SimpleNamespace(**runpy.run_path(str(HERE / 'pitfall')))
R = SimpleNamespace(**runpy.run_path(str(HERE / 'rotation.py')))


class Rotation(unittest.TestCase):
    def test_dates(self):
        self.assertEqual(R.round_date('archive/20261225-old/run-2026-12-01.md'), dt.date(2026, 12, 1))
        self.assertIsNone(R.round_date('archive/20261225-old/data'))
        self.assertIsNone(R.round_date('log-20261131'))
        self.assertEqual(R.round_date('v2-20261202-rebase-20261224'), dt.date(2026, 12, 24))

    def test_moved(self):
        with tempfile.TemporaryDirectory() as tmp:
            def git(*args):
                return subprocess.check_output(['git', *args], cwd=tmp).decode()
            git('init', '-q')
            src = Path(tmp, 'old script')
            src.write_text('sample')
            git('add', '.')
            git('-c', 'user.name=test', '-c', 'user.email=t@example.org', 'commit', '-qm', 'base')
            Path(tmp, 'topic').mkdir()
            git('mv', src.name, 'topic/')
            Path(tmp, 'fresh-20261219').write_text('sample')
            git('add', '.')
            with patch.dict(R.classify.__globals__, git=git):
                verdict = dict(R.classify('HEAD', git('write-tree').strip(), dt.date(2026, 12, 19)))
            self.assertEqual(verdict, {'topic/old script': 'carried', 'fresh-20261219': 'in-window'})

    def test_legacy_db(self):
        now = dt.date.today()
        ago = lambda days: (now - dt.timedelta(days=days)).isoformat()
        with tempfile.TemporaryDirectory() as tmp:
            db = Path(tmp, 'demo.db')
            con = P.sqlite_connect(db)
            P.create_schema(con)
            for i, (start, end) in enumerate([(15, -75), (14, -76), (3, 1), (-1, -80)], 1):
                con.execute('INSERT INTO pitfalls(seq,title,body_path,body,source,verified_at,review_after) '
                            'VALUES(?,?,?,?,?,?,?)', (str(i), 'sample', 'a', 'keyword 1', 'a', ago(start), ago(end)))
            con.execute('INSERT INTO pitfalls_fts(seq,title,body) SELECT seq,title,body FROM pitfalls')
            con.commit()
            con.close()
            with patch.dict(P.cmd_query.__globals__, DB=db), contextlib.redirect_stderr(io.StringIO()):
                def query(kw, **flags):
                    args = SimpleNamespace(kw=kw, limit=8, all=False, stale=False)
                    vars(args).update(flags)
                    with contextlib.redirect_stdout(io.StringIO()) as buf:
                        P.cmd_query(args)
                    return {s.split('\t')[0] for s in buf.getvalue().splitlines()}
                self.assertEqual(query('1'), set())  # don't fall through to another title/body
                self.assertEqual(query('1', all=True), {'#1'})
                self.assertEqual(query('keyword'), {'#2'})
                self.assertEqual(query('sample', stale=True), {'#1', '#3', '#4'})
                with contextlib.redirect_stdout(io.StringIO()) as out:
                    P.cmd_export_kb(SimpleNamespace(out=None))
                rows = [json.loads(line) for line in out.getvalue().splitlines()]
                self.assertEqual([r['status'] for r in rows], ['expired', 'active', 'expired', 'unverified'])
                self.assertEqual(rows[1]['review_after'], ago(0))
                self.assertEqual(rows[2]['review_after'], ago(1))

    def test_migration_preserves_shorter_window(self):
        meta = dict(body='<!-- pitfall verified=2026-12-02 review=2026-12-05 status=superseded -->',
                    topic='device', path='device/pitfalls/sessions/1.md', date='2026-11-09')
        fields = P.derive_fields(meta, None, '2026-12-30')
        self.assertEqual((fields['verified_at'], fields['review_after'], fields['status']),
                         ('2026-12-02', '2026-12-05', 'superseded'))


if __name__ == '__main__':
    unittest.main()
