#!/usr/bin/env python3
"""Self-contained checks for analyse_server.py (offline, no device access)."""
import sys
import tempfile
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import analyse_server as an  # noqa: E402

ROOT = HERE.parents[4]
MATRIX = ROOT / 'kernel/cache/build/stevia-353-20261229/matrix'
SERIALS = ROOT / 'phosh/stevia/reports/artifacts/stevia-353-host-20261229/serials.tsv'
DEVICE = ROOT / 'device/out/t-20261226-e5bb4c/data'


class RealControls(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.runs = {}
        for name in ('A-rot', 'C-rot', 'C-nresume', 'A-nresume', 'A-cross'):
            cls.runs[name] = an.build_run(MATRIX / name)

    def test_a_timeout_and_assertion(self):
        r = self.runs['A-rot']
        self.assertEqual(sum(1 for t in r['txs'] if t['timeout']), 3)
        self.assertEqual(sum(1 for t in r['txs'] if t['assertions']), 3)
        self.assertEqual([t['outcome'] for t in r['txs']].count('timeout_assert'), 3)
        ser = {x['serial']: x for t in r['txs'] for x in t['serials']}
        # raw ack receipt arrives, no server-confirmed commit, transaction times out
        self.assertIsNotNone(ser[21]['raw_ack_ts'])
        self.assertFalse(ser[21]['server_commit_confirmed'])
        self.assertIsNone(ser[21]['commit_ts'])

    def test_c_normal(self):
        r = self.runs['C-rot']
        self.assertEqual(len(r['txs']), 8)
        self.assertTrue(all(t['outcome'] == 'normal' for t in r['txs']))
        self.assertEqual(sum(1 for t in r['txs'] if t['timeout'] or t['assertions']), 0)
        ser21 = next(x for t in r['txs'] for x in t['serials'] if x['serial'] == 21)
        self.assertTrue(ser21['server_commit_confirmed'])
        self.assertEqual(ser21['commit_objs'], [44])
        self.assertFalse(ser21['late_commit_after_timeout'])

    def test_c_late_commit_after_timeout(self):
        r = self.runs['C-nresume']
        tx = next(t for t in r['txs'] if t['timeout'])
        s19 = next(x for x in tx['serials'] if x['serial'] == 19)
        self.assertTrue(s19['raw_ack_before_timeout'])
        self.assertTrue(s19['late_commit_after_timeout'])
        self.assertTrue(s19['server_commit_confirmed'])
        self.assertEqual(s19['commit_objs'], [48])
        self.assertEqual(tx['outcome'], 'timeout_assert')
        # distinguish: an ack itself may arrive after timeout (A-rot late serials)
        a = self.runs['A-rot']
        self.assertTrue(a['txs'][2]['timeout']['ts'] < a['txs'][2]['acks'][0]['ts'])

    def test_archived_serials_controls(self):
        analyses = {}
        for d in sorted(p for p in MATRIX.iterdir() if p.is_dir()):
            if (d / 'steps.tsv').exists() and (d / 'phoc.log').exists():
                analyses[d.name] = an.build_run(d)
        rows = an.cross_check(analyses, SERIALS)
        self.assertEqual(len(rows), 301)
        self.assertEqual(sum(r['commit_match'] == 'yes' for r in rows), 223)
        self.assertEqual(sum(r['commit_match'] == 'unknown' for r in rows), 78)
        kinds = {}
        for row in rows:
            kinds[row['kind']] = kinds.get(row['kind'], 0) + 1
            self.assertNotEqual(row['result'], 'mismatch', row)
        # 283 client commits: 268 without a late-current flag, 15 current after timeout
        # (incl. A/C-nresume serial 19 early-ack/late-commit); 18 ack-without-commit.
        self.assertEqual(kinds.get('positive'), 268)
        self.assertEqual(kinds.get('negative-no-commit'), 18)
        self.assertEqual(kinds.get('late-commit'), 15)

    def test_device_sparse_negative_controls(self):
        e0 = an.parse_device_journal(DEVICE / 'e0-insvc/journal.txt')
        self.assertEqual(e0['timeouts'], {'value': 3, 'status': 'observed'})
        self.assertEqual(e0['assertions'], {'value': 3, 'status': 'observed'})
        self.assertEqual(e0['pending_serial']['value'], None)
        self.assertIn('unknown', e0['pending_serial']['status'])
        self.assertIsNone(e0['ack_receipt']['value'])
        e3 = an.parse_device_journal(DEVICE / 'e3-trace11/journal.txt')
        self.assertEqual(e3['timeouts'], {'value': 0, 'status': 'observed'})
        self.assertEqual(e3['assertions'], {'value': 0, 'status': 'observed'})
        self.assertIn('unknown', e3['pending_serial']['status'])
        self.assertEqual(e3['client_configured_osk_lines']['value'], 12)
        self.assertIn('client-side', e3['client_configured_osk_lines']['status'])


class SyntheticEdges(unittest.TestCase):
    def test_bad_step_boundary_rejected(self):
        with tempfile.TemporaryDirectory() as td:
            d = Path(td)
            (d / 'phoc.log').write_text('line1\nline2\n')
            (d / 'steps.tsv').write_text('start\t0\t0\nact\t1\t3\nstop\t2\t6\n')
            with self.assertRaises(ValueError):
                an.parse_steps(d)

    def test_multi_client_commit_ambiguity(self):
        log = """\
[10:00:00.100000]  -> zwlr_layer_surface_v1#48.configure(18, 950, 242)
(phoc:1): phoc-layout-transaction-DEBUG: 10:00:00.100: Starting new layout transaction
(phoc:1): phoc-layer-surface-DEBUG: 10:00:00.100: Layersurface 0xabc: current pending serial: 0, new pending serial 18
[10:00:00.200000] wl_surface#44.commit()
[10:00:00.200100] wl_surface#3.commit()
(phoc:1): phoc-layer-surface-DEBUG: 10:00:00.200: layer-surface ack'ed serial 18
(phoc:1): phoc-layout-transaction-DEBUG: 10:00:00.200: Layout transaction finished after 100ms
(phoc:1): phoc-layout-transaction-DEBUG: 10:00:00.200: Would apply layout transaction
"""
        with tempfile.TemporaryDirectory() as td:
            d = Path(td)
            (d / 'phoc.log').write_text(log)
            (d / 'steps.tsv').write_text(f'start\t0\t0\nact\t0\t0\nstop\t0\t{len(log)}\n')
            r = an.build_run(d)
            s = r['txs'][0]['serials'][0]
            self.assertTrue(s['server_commit_confirmed'])
            self.assertEqual(s['commit_objs'], [3, 44])
            self.assertFalse(s['commit_unique'])

    def test_no_debug_is_unknown_not_zero(self):
        log = """\
12月 28 18:43:26.101613 elden phoc[1536]: Adjusting output scale from 3.200000 to 3.200000
12月 28 18:43:26.111210 elden phosh-osk-stevia[1]: (phosh-osk-stevia:1): phosh-layer-surface-DEBUG: 18:43:26.111: Configured osk (0x1) (950x244)
"""
        with tempfile.TemporaryDirectory() as td:
            p = Path(td) / 'journal.txt'
            p.write_text(log)
            r = an.parse_device_journal(p)
            self.assertEqual(r['timeouts']['value'], 0)
            self.assertEqual(r['timeouts']['status'], 'observed')
            self.assertIn('unknown', r['pending_serial']['status'])
            self.assertIn('client-side', r['client_configured_osk_lines']['status'])


if __name__ == '__main__':
    unittest.main(verbosity=2)
