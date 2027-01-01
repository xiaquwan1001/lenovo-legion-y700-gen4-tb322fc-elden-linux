#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Replay the archived four-arm ACM sham/bind pair. No QEMU or raw logs."""
import copy
import json
import unittest

import h2_ufs_acm as acm
import h2_ufs_acm_pairs as pairs

EVIDENCE = (acm.ROOT / 'forensic/reports/artifacts'
            / 'h2-c1-ufs-acm-20270101/pairs.json')


def recorded():
    return json.loads(EVIDENCE.read_bytes())


def changed(rows, index, mutate):
    result = copy.deepcopy(rows)
    mutate(result[index])
    return result


class PairReplayTests(unittest.TestCase):
    def test_archived_matrix(self):
        rows = recorded()
        out = pairs.matrix(rows)
        expected = [(112, 'sham', 'sham-cutoff', 'ARM at host cutoff'),
                    (112, 'bind', 'rebind-started', 'LINE and guest reset'),
                    (130, 'sham', 'sham-cutoff', 'ARM at host cutoff'),
                    (130, 'bind', 'rebind-after-timeout', 'LINE and guest reset')]
        self.assertEqual(len(out), len(expected))
        for line, (at, action, outcome, disposition) in zip(out, expected):
            fields = line.split()
            self.assertEqual((int(fields[0]), fields[1], fields[2]), (at, action, outcome))
            self.assertTrue(line.endswith(disposition), line)
        ids = [r['meta'][k] for r in rows for k in ('boot', 'challenge')]
        self.assertEqual(len(set(ids)), 8)

    def test_pair_matrix_rejects_mixed_order_and_reuse(self):
        rows = recorded()
        mutations = (
            lambda r: r.pop(0),
            lambda r: r.reverse(),
            lambda r: r.__setitem__(1, copy.deepcopy(r[0])),
            lambda r: r[1]['meta'].__setitem__('boot', r[0]['meta']['boot']),
            lambda r: r[1]['meta'].__setitem__('challenge', r[0]['meta']['challenge']),
            lambda r: r[1]['meta'].__setitem__('fixture', '0' * 64),
            lambda r: r[0]['meta'].__setitem__('at', 112) or
                        r[0]['meta'].__setitem__('scenario', 'rebind'),
        )
        for mutate in mutations:
            with self.subTest(mutation=mutate):
                bad = copy.deepcopy(rows)
                mutate(bad)
                with self.assertRaises(ValueError):
                    pairs.matrix(bad)

    def test_sham_cutoff_checks(self):
        rows = recorded()
        cases = (
            lambda r: r['meta'].pop('cut_ns'),
            lambda r: r['meta'].__setitem__(
                'cut_ns', r['meta']['request_ns'] + (r['meta']['cutoff'] - 1) * pairs.SECOND),
            lambda r: r['meta'].__setitem__('shutdown', ['guest-reset']),
            lambda r: r['meta'].__setitem__('qmp', [{'guest': True, 'reason': 'guest-reset'}]),
            lambda r: r['post'].__setitem__(1, r['post'][1].replace('SHAM', 'BIND')),
            lambda r: r['post'].append('H2-EXTRA 00000000-0000-0000-0000-000000000000'),
            lambda r: r['pre'].pop(next(i for i, s in enumerate(r['pre']) if 'timed out' in s)),
            lambda r: r.__setitem__(
                'pre', [s for s in r['pre'] if '] room:' not in s]),
            lambda r: r['cutoff'][0].__setitem__(
                slice(None), [s.replace('plymouthd', 'plymouth') for s in r['cutoff'][0]]),
            lambda r: r['header'].__setitem__(4, 'boot=wrong clock=MONOTONIC_us format=1'),
        )
        for mutate in cases:
            with self.subTest(mutation=mutate):
                bad = changed(rows, 0, mutate)
                with self.assertRaises(ValueError):
                    pairs.matrix(bad)

    def test_rebind_started_and_timeout_variants(self):
        rows = recorded()
        started_cases = (
            lambda r: r['meta'].__setitem__('cut_ns', r['meta']['stop_ns']),
            lambda r: r['post'].__setitem__(
                slice(None), [s for s in r['post'] if 'console_done:' not in s]),
            lambda r: r['post'].__setitem__(
                slice(None), [s for s in r['post'] if ' sent:' not in s]),
            lambda r: r['post'].__setitem__(
                slice(None), [s for s in r['post'] if 'Started plymouth' not in s]),
            lambda r: r['meta'].__setitem__('stop_ns', r['meta']['step_ns'] + 31 * pairs.SECOND),
            lambda r: r['meta'].__setitem__('shutdown', []),
            lambda r: r['post'].__setitem__(
                slice(None), [s for s in r['post'] if not s.startswith('H2-BACK ')]),
            lambda r: r['meta'].__setitem__('rc', -9),
        )
        for mutate in started_cases:
            with self.subTest(mutation=mutate):
                bad = changed(rows, 1, mutate)
                with self.assertRaises(ValueError):
                    pairs.matrix(bad)

        timeout_cases = (
            lambda r: r['post'].__setitem__(
                slice(None), [s for s in r['post'] if 'Killing process' not in s]),
            lambda r: r['post'].__setitem__(
                slice(None), [s for s in r['post'] if "Failed with result" not in s]),
            lambda r: r['pre'].__setitem__(
                slice(None), [s for s in r['pre'] if 'timed out' not in s]),
            lambda r: r['post'].append(
                'H2-EXTRA 00000000-0000-0000-0000-000000000000'),
        )
        for mutate in timeout_cases:
            with self.subTest(mutation=mutate):
                bad = changed(rows, 3, mutate)
                with self.assertRaises(ValueError):
                    pairs.matrix(bad)

    def test_identity_capture_and_sampling_checks(self):
        rows = recorded()
        common = (
            lambda r: r['meta'].__setitem__('root', '0' * 64),
            lambda r: r['meta'].__setitem__('acm', '0' * 64),
            lambda r: r['meta'].__setitem__('dummy', '0' * 64),
            lambda r: r['meta'].__setitem__('challenge', '00000000-0000-0000-0000-000000000000'),
            lambda r: r['meta'].__setitem__('step_ns',
                                            r['meta']['request_ns'] + (r['meta']['at'] + 1) * pairs.SECOND),
            lambda r: r['meta'].__setitem__('start_ns', r['meta']['arm_ns'] + 1),
            lambda r: r.__setitem__('scsi', r['scsi'] + 'tamper\n'),
            lambda r: r['post'].append('H2-GO 00000000-0000-0000-0000-000000000000'),
            lambda r: r['post'].append('BUG: injected'),
        )
        for index in (0, 1, 2, 3):
            for mutate in common:
                with self.subTest(index=index, mutation=mutate):
                    bad = changed(rows, index, mutate)
                    with self.assertRaises(ValueError):
                        pairs.matrix(bad)

        # A shorter/partial before window and a snapshot without one waiter.
        bad = changed(rows, 0, lambda r: r.__setitem__('before', r['before'][-1:]))
        with self.assertRaises(ValueError):
            pairs.matrix(bad)
        bad = changed(rows, 0, lambda r: r['before'][0].__setitem__(
            slice(None),
            [s.replace('systemd', 'plymouth') for s in r['before'][0]]))
        with self.assertRaises(ValueError):
            pairs.matrix(bad)

    def test_plymouth_client_poller_is_ignored(self):
        rows = recorded()
        row = rows[1]
        client = ('126100000 126101000 204 1 plymouth S do_epoll_wait epoll_pwait - absent '
                  'do_epoll_wait,do_compat_epoll_pwait.part.0,__arm64_sys_epoll_pwait')
        groups = copy.deepcopy(row['before'])
        groups[0].append(client)
        self.assertEqual(pairs.waits(groups, 1_500_000)[0], 203)


if __name__ == '__main__':
    unittest.main(verbosity=2)
