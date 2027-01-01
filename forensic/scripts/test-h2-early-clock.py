#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Replay only Git fixtures. Mutations bypass archive digests and the printed verdict."""
from pathlib import Path
import re
import unittest

import h2_early_clock_check as b11
from h2_early_samples import project

DATA = Path(__file__).resolve().parents[1] / 'reports/artifacts/h2-c1-early-clock-20270101'
# Separate archive expectations, not a live freshness ledger.
ROUNDS = {
    'run1': ('3e655db8-6989-47ee-9fb4-957bc98cf0c7', 'f1c61f24748d5271f740dd8253f087869a9b551a489e3ce0cb87be59e2b959a2'),
    'run2': ('b4667275-19fa-4072-8516-1b9ea77943ce', '837bdb8f9b146a14f19d2fd0304478830550ebc4fc36f64337a1c8a2dfd0bf89'),
    'run3': ('9c4fbea8-0018-4549-9d1d-62d3dbe7dcb3', '63310306363340b2cfddbe520f63672020e82c62aa9c6dbed0165ab69d301a7f'),
    'late': ('d02bc581-a468-4776-9f98-c10b32865127', '13bb997b770fd6b15803c9d94e1f3f1f38a211d8691ef799c6270c6e77374ae2'),
}


def capture(name):
    text = (DATA / (name + '.txt')).read_bytes().decode()
    tty, rest = text.split('B11 hvc\n')
    head, rest = rest.split('B11 window=')
    raw = rest.split('\n', 1)[1].split('B11 end\n')[0]
    return text, tty, head, b11.decode(raw)


class ClockTest(unittest.TestCase):
    def setUp(self):
        self.boot = ROUNDS['run1'][0]
        self.text, self.tty, self.head, self.rows = capture('run1')
        self.domain = self.rows[0][b11.DOMAIN]
        self.obs = project(self.head, expected_boot=self.boot)

    def test_four_endpoints(self):
        calls, domains = set(), set()
        for name, (boot, digest) in ROUNDS.items():
            with self.subTest(name=name):
                text, _, head, rows = capture(name)
                self.assertEqual(b11.sha(text), digest)
                result = b11.replay(text, expected_boot=boot, late=name == 'late')
                obs = project(head, expected_boot=boot)
                calls.add(obs.invocation)
                domains.add(rows[0][b11.DOMAIN])
                self.assertEqual([int(r[b11.SEQ]) for r in rows], list(range(323, 389)))
                for row in rows:  # Cross-check only the archived 263-1 cursor format, not an ABI.
                    fields = dict(item.split('=') for item in row['__CURSOR'].split(';'))
                    self.assertEqual((fields['b'], fields['s'], int(fields['i'], 16), int(fields['m'], 16)),
                                     (row['_BOOT_ID'], row[b11.DOMAIN], int(row[b11.SEQ]), int(row[b11.J])))
                self.assertEqual(rows[5][b11.J], rows[6][b11.J])  # 328 and 329 share J
                self.assertIn('early=331:', result)
                if name == 'late':
                    self.assertEqual(result.split('cuts=')[1].split(','), ['readback-only'] * 4)
                    continue
                self.assertTrue(result.endswith('cuts=beyond,beyond,not-established,not-established'))
                end = int(b11.match(r'B11 early .* read_us=(\d+)', head))
                self.assertLess(end, obs.pre[0])  # An actual tail read before a pre-sample.
                # Wrongly using post[0] for activation reverses the answer on this same prefix.
                started = int(rows[62][b11.J])
                self.assertLess(obs.event_us, started)
                self.assertLess(started + b11.GUARD_US, obs.post[0][0])
        self.assertEqual((len(calls), len(domains)), (4, 4))

    def test_prefix_needs_no_future_rows(self):
        cut = self.rows[:6]
        self.assertFalse(any(r.get('UNIT') == 'systemd-udevd.service' for r in cut))
        # Wall clock and kmsg source timestamps are not J.
        for r in cut:
            r.update(_SOURCE_MONOTONIC_TIMESTAMP='999999999', __REALTIME_TIMESTAMP='1')
        self.assertEqual(b11.classify(self.obs, cut, self.domain), 'beyond')
        for delta in (-10, 0, 1, 2, 3):
            cut[-1][b11.J] = str(self.obs.event_us - delta)
            self.assertEqual(b11.classify(self.obs, cut, self.domain), 'beyond' if delta > 2 else 'not-established')

    def test_completed_job_vetoes_numeric_only_inference(self):
        # Stress the causal boundary, not an alternative reconstruction of the guest.
        cut = self.rows[:63]
        cut[-1][b11.J] = str(self.obs.event_us - 100)
        self.assertEqual(b11.classify(self.obs, cut, self.domain), 'not-established')

    def test_clock_and_snapshot_conflicts(self):
        for old, new in [('suspend_ok=0', 'suspend_ok=1'), ('fail=0', 'fail=2'), ('res_ns=1', 'res_ns=1001'),
                         ('self=time:[4026531834]', 'self=time:[42]'), ('6477893,', '6477900,'),
                         ('seq=331 ', 'seq=330 '), ('seq=388 ', 'seq=387 '), ('read_us=7302617', 'read_us=1'),
                         ('B11 before', 'B11 after'), ('B11 send=3', 'B11 send=4'),
                         ('/proc/152/exe=', '/proc/153/exe='), ('B6 complete', 'B6 incomplete')]:
            self.assertIn(old, self.head)
            with self.subTest(old=old), self.assertRaises(ValueError):
                b11.check(self.tty, self.head.replace(old, new, 1), self.rows, expected_boot=self.boot, late=False)

    def test_conflicting_records(self):
        for index, key, value in [(2, '_BOOT_ID', ROUNDS['run2'][0].replace('-', '')),
                                  (2, b11.DOMAIN, 'a' * 32), (3, b11.SEQ, '3260'),
                                  (3, b11.J, '1'), (3, b11.J, None), (3, b11.J, '01'), (3, b11.J, str(2**64)),
                                  (5, '_SYSTEMD_INVOCATION_ID', 'a' * 32), (5, '_TRANSPORT', 'kernel'),
                                  (8, 'JOB_RESULT', 'failed'), (62, 'INVOCATION_ID', 'a' * 32), (62, '_PID', '2'),
                                  (50, '_SYSTEMD_INVOCATION_ID', 'a' * 32), (50, '_PID', '1'),
                                  (-1, 'B11_BEGIN', '0'), (-1, b11.J, '99999999')]:
            rows = self.rows.copy()
            rows[index] = {**rows[index], key: value}
            with self.subTest(index=index, field=key), self.assertRaises(ValueError):
                b11.check(self.tty, self.head, rows, expected_boot=self.boot, late=False)

    def test_missing_or_repeated_rows(self):
        r = self.rows
        for rows in ([], r[:4] + r[5:], r[:6] + r[5:], r[:5] + [r[6], r[5]] + r[7:], r[:-1], capture('run2')[3]):
            with self.assertRaises(ValueError):
                b11.check(self.tty, self.head, rows, expected_boot=self.boot, late=False)
        for raw in ('{"MESSAGE":"1","MESSAGE":"2"}\n', '{"MESSAGE":"1"}'):
            with self.assertRaises(ValueError):
                b11.decode(raw)

    def test_wrong_boot_or_framing(self):
        with self.assertRaises(ValueError):
            b11.replay(self.text, expected_boot=ROUNDS['run2'][0], late=False)
        for text in (self.text + self.text, self.text[:-1], self.text.replace('B11 rc=0', 'B11 rc=1'),
                     self.text.replace('B11 window=', 'B11 window=0'), self.text.replace('beyond', 'other'),
                     re.sub(r'^B11 early .*\n', '', self.text, flags=re.M)):
            with self.assertRaises(ValueError):
                b11.replay(text, expected_boot=self.boot, late=False)


if __name__ == '__main__':
    unittest.main()
