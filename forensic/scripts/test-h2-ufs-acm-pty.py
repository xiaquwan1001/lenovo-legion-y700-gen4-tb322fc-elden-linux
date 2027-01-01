#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Replay the archived six-arm PTY-probe control. No QEMU or raw logs."""
import copy
import json
import unittest

import h2_ufs_acm as acm
import h2_ufs_acm_pty as pty

EVIDENCE = (acm.ROOT / 'forensic/reports/artifacts'
            / 'h2-c1-ufs-acm-20270101/pty.json')


def recorded():
    return json.loads(EVIDENCE.read_bytes())


def changed(rows, index, mutate):
    result = copy.deepcopy(rows)
    mutate(result[index])
    return result


def remove_line(row, key, pattern):
    before = len(row[key])
    row[key] = [s for s in row[key] if pattern not in s]
    assert len(row[key]) < before, (key, pattern)


def replace_line(row, key, old, new):
    hits = [i for i, s in enumerate(row[key]) if old in s]
    assert hits, (key, old)
    row[key][hits[0]] = row[key][hits[0]].replace(old, new)


class PtyReplayTests(unittest.TestCase):
    def test_timed_pty_option_gate(self):
        couple = acm.cmdline('drop', 'x', True, True)
        self.assertIn('console=ttyGS0,115200 h2pair h2pty', couple)
        nolog = acm.cmdline('drop-nolog', 'x', True, True)
        self.assertIn('plymouth.nolog h2pair h2pty', nolog)
        with self.assertRaises(ValueError):
            acm.cmdline('drop-nolog', 'x')
        with self.assertRaises(ValueError):
            acm.cmdline('drop', 'x', False, True)

    def test_archived_matrix(self):
        rows = recorded()
        out = pty.matrix(rows)
        expected = [(0, '112', 'drop', 'sham-cutoff'),
                    (1, '112', 'rebind', 'rebind-timeout-reset'),
                    (2, '112', 'drop-nolog', 'nolog-timeout-restart'),
                    (3, '130', 'drop', 'sham-cutoff'),
                    (4, '130', 'rebind', 'rebind-timeout-reset'),
                    (5, '130', 'drop-nolog', 'nolog-timeout-restart')]
        self.assertEqual(len(out), len(expected))
        for index, line in enumerate(out):
            _, at, case, outcome = expected[index]
            self.assertEqual(line.split()[:3], [at, case, outcome], line)
        self.assertIn('pty_out=345', out[0])
        self.assertIn('pty_out=347', out[1])
        self.assertIn('pty_out=0', out[2])
        self.assertEqual(rows[2]['meta']['scenario'], 'drop-nolog')
        ids = [r['meta'][k] for r in rows for k in ('boot', 'challenge')]
        self.assertEqual(len(set(ids)), 12)

    def test_matrix_rejects_mixed_order_and_reuse(self):
        rows = recorded()
        mutations = (
            lambda r: r.pop(0),
            lambda r: r.reverse(),
            lambda r: r.__setitem__(1, copy.deepcopy(r[0])),
            lambda r: r[1]['meta'].__setitem__('boot', r[0]['meta']['boot']),
            lambda r: r[1]['meta'].__setitem__('challenge', r[0]['meta']['challenge']),
            lambda r: r[1]['meta'].__setitem__('fixture', '0' * 64),
            lambda r: r[1]['meta'].__setitem__('pty', '0' * 64),
            lambda r: r[0]['meta'].__setitem__('at', 112) or
                        r[0]['meta'].__setitem__('scenario', 'rebind'),
        )
        for mutate in mutations:
            with self.subTest(mutation=mutate):
                bad = copy.deepcopy(rows)
                mutate(bad)
                with self.assertRaises((ValueError, KeyError)):
                    pty.matrix(bad)

    def test_common_identity_and_capture_checks(self):
        rows = recorded()
        mutations = (
            lambda r: r['meta'].__setitem__('root', '0' * 64),
            lambda r: r['meta'].__setitem__('acm', '0' * 64),
            lambda r: r['meta'].__setitem__('dummy', '0' * 64),
            lambda r: r['meta'].__setitem__('fixture', '0' * 64),
            lambda r: r['meta'].__setitem__('pty', '0' * 64),
            lambda r: r['meta'].__setitem__('image', '0' * 64),
            lambda r: r['header'].__setitem__(4, 'boot=wrong clock=MONOTONIC_us format=1'),
            lambda r: r.__setitem__('scsi', r['scsi'] + 'tamper\n'),
            lambda r: remove_line(r, 'pre', 'H2-PTY '),
            lambda r: remove_line(r, 'pre', 'H2-ARM '),
            lambda r: remove_line(r, 'pre', 'H2-LINK '),
            lambda r: remove_line(r, 'pre', 'H2-GO '),
            lambda r: r['pre'].remove('ok'),
            lambda r: remove_line(r, 'pre', 'USB disconnect'),
            lambda r: remove_line(r, 'pre', ']  sda: sda15'),
            lambda r: remove_line(r, 'pre', '] up:'),
            lambda r: r['pre'].append('BUG: injected'),
        )
        for index in (0, 1, 2):
            for mutate in mutations:
                with self.subTest(index=index, mutation=mutate):
                    bad = changed(rows, index, mutate)
                    with self.assertRaises((ValueError, KeyError)):
                        pty.matrix(bad)

    def test_drop_pty_checks(self):
        rows = recorded()
        mutations = (
            lambda r: r['meta'].pop('cut_ns'),
            lambda r: r['meta'].__setitem__(
                'cut_ns', r['meta']['request_ns'] + (r['meta']['cutoff'] - 1) * pty.SECOND),
            lambda r: r['meta'].__setitem__('shutdown', ['guest-reset']),
            lambda r: r['meta'].__setitem__('qmp', [{'guest': True, 'reason': 'guest-reset'}]),
            lambda r: r['meta'].__setitem__('rc', 0),
            lambda r: replace_line(r, 'post', 'SHAM', 'BIND'),
            lambda r: r['post'].append('H2-EXTRA 00000000-0000-0000-0000-000000000000'),
            lambda r: remove_line(r, 'pre', '] space:'),
            lambda r: remove_line(r, 'pre', '] pty_room:'),
            lambda r: remove_line(r, 'pre', '] cons:'),
            lambda r: replace_line(r, 'pre', 'cmd=21533 ret=0', 'cmd=21533 ret=1'),
            lambda r: replace_line(r, 'pre', 'size=60 ret=60', 'size=60 ret=0'),
            lambda r: replace_line(r, 'pre', 'size=60 ret=60', 'size=60 ret=59'),
            lambda r: remove_line(r, 'pre', 'start-post operation timed out'),
            lambda r: remove_line(r, 'pre', 'Reached target final.target'),
            lambda r: remove_line(r, 'pre', '] console_done:'),
            lambda r: r['pre'].append(
                '<4>[  120.000000][    T1] insert: (tty_insert_flip_string_and_push_buffer+0x0/0x20'
                ' <- tty_insert_flip_string_and_push_buffer) size=10 ret=0'),
            lambda r: r['post'].append(
                next(s for s in r['pre'] if '] pty_out:' in s)),
            lambda r: r['post'].append(
                next(s for s in r['pre'] if '] console_done:' in s)),
            lambda r: r.__setitem__('cutoff', []),
        )
        for mutate in mutations:
            with self.subTest(mutation=mutate):
                bad = changed(rows, 0, mutate)
                with self.assertRaises((ValueError, KeyError)):
                    pty.matrix(bad)

    def test_rebind_pty_checks(self):
        rows = recorded()
        mutations = (
            lambda r: remove_line(r, 'post', '] pty_out:'),
            lambda r: remove_line(r, 'post', '] console_done:'),
            lambda r: remove_line(r, 'post', '] sent:'),
            lambda r: remove_line(r, 'post', 'Killing process'),
            lambda r: remove_line(r, 'post', "Failed with result 'timeout'"),
            lambda r: remove_line(r, 'post', 'Reached target reboot.target'),
            lambda r: remove_line(r, 'post', 'reboot: Restarting system'),
            lambda r: remove_line(r, 'post', 'H2-BIND'),
            lambda r: remove_line(r, 'post', 'H2-BACK'),
            lambda r: remove_line(r, 'post', 'new high-speed USB device'),
            lambda r: remove_line(r, 'pre', 'start-post operation timed out'),
            lambda r: remove_line(r, 'pre', '] pty_room:'),
            lambda r: r['meta'].__setitem__('step_ns', r['meta']['step_ns'] + 2 * pty.SECOND),
            lambda r: r['meta'].__setitem__('cut_ns', r['meta']['stop_ns']),
            lambda r: r['meta'].__setitem__('shutdown', []),
            lambda r: r['meta'].__setitem__('rc', -9),
            lambda r: r['post'].append(
                '<29>[  122.000000][    T1] systemd[1]: plymouth-reboot.service: '
                'Killing process 207 (plymouthd) with signal SIGKILL.'),
        )
        for mutate in mutations:
            with self.subTest(mutation=mutate):
                bad = changed(rows, 1, mutate)
                with self.assertRaises((ValueError, KeyError)):
                    pty.matrix(bad)

    def test_nolog_pty_checks(self):
        rows = recorded()
        default = rows[0]

        def strip_after_timeout(r):
            timeout = next(i for i, s in enumerate(r['pre']) if 'start-post operation timed out' in s)
            kill = next(i for i, s in enumerate(r['pre']) if 'Killing process' in s)
            r['pre'] = [s for i, s in enumerate(r['pre'])
                        if not (timeout < i < kill and '] console_done:' in s)]

        mutations = (
            lambda r: r['pre'].append(
                next(s for s in default['pre'] if '] cons:' in s)),
            lambda r: r['pre'].append(
                next(s for s in default['pre'] if '] space:' in s)),
            lambda r: r['pre'].append(
                next(s for s in default['pre'] if '] pty_out:' in s)),
            lambda r: r['pre'].append(
                '<4>[  120.000000][    T1] insert: (x <- tty_insert_flip_string_and_push_buffer) ret=0'),
            lambda r: r['pre'].append(
                '<4>[  120.000000][    T1] console_done: (do_iter_readv_writev+0xf8/0x1f0'
                ' <- redirected_tty_write) ret=0'),
            lambda r: replace_line(r, 'pre', 'redirected_tty_write) ret=90',
                                   'redirected_tty_write) ret=0'),
            lambda r: remove_line(r, 'pre', 'start-post operation timed out'),
            lambda r: remove_line(r, 'pre', "State 'stop-sigterm' timed out"),
            lambda r: remove_line(r, 'pre', 'Killing process'),
            lambda r: remove_line(r, 'pre', "Failed with result 'timeout'"),
            lambda r: remove_line(r, 'pre', 'Reached target reboot.target'),
            lambda r: remove_line(r, 'pre', 'reboot: Restarting system'),
            lambda r: remove_line(r, 'pre', 'line_result:'),
            lambda r: remove_line(r, 'pre', 'wl_end:'),
            lambda r: strip_after_timeout(r),
            lambda r: r['meta'].__setitem__('step_ns', 1),
            lambda r: r['meta'].__setitem__('rc', -9),
            lambda r: r['meta'].__setitem__('qmp', []),
            lambda r: r['meta'].__setitem__('stop_ns', r['meta']['request_ns'] + 112 * pty.SECOND),
            lambda r: r['before'][0].__setitem__(
                slice(None), [s for s in r['before'][0] if 'plymouthd' not in s]),
            lambda r: r['before'][0].__setitem__(
                slice(None), [s.replace('do_epoll_wait', 'wait_woken')
                              .replace('epoll_pwait', 'writev console')
                              for s in r['before'][0]]),
            lambda r: r['pre'].append(
                '<4>[  120.000000][    T1] space: (pty_write_room+0x30/0x48 <- '
                'tty_buffer_space_avail) ret=0'),
        )
        for mutate in mutations:
            with self.subTest(mutation=mutate):
                bad = changed(rows, 2, mutate)
                with self.assertRaises((ValueError, KeyError)):
                    pty.matrix(bad)


if __name__ == '__main__':
    unittest.main(verbosity=2)
