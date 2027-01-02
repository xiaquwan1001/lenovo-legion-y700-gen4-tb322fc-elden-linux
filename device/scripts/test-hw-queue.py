#!/usr/bin/env python3
"""Offline regression for the pre-dispatch check; never invoke taskboard."""
from pathlib import Path
import runpy
import unittest


queue = runpy.run_path(str(Path(__file__).with_name('check-hw-queue.py')))
check, mark = queue['check'], queue['MARK']


class HardwareQueue(unittest.TestCase):
    def setUp(self):
        self.card = dict(title='[真机] 一次只读窗口', state='new', waiting_on=[],
                         constraints=['device:y700'], acceptance='恢复读回',
                         locks=[dict(resource='device', amount=1)],
                         attempt=0, max_attempts=1, stale=False, overdue=False)

    def test_tracking_is_not_execution(self):
        tracked = dict(self.card, title=mark + '[日用 D00] 生产基线')
        self.assertEqual(check(tracked), [])
        self.assertEqual(check(tracked, selected=True), ['registration-only'])
        for state in ('todo', 'doing'):
            self.assertEqual(check(dict(tracked, state=state)), ['registration-only'])
        self.assertEqual(check(dict(tracked, state='todo', waiting_on=['gate'])), [])
        self.assertEqual(check(dict(tracked, state='blocked')), [])

    def test_veto_survives_lock_and_budget(self):
        veto = dict(self.card, title=mark + 'B7.HW（不派）')
        self.assertEqual(check(veto, selected=True), ['do-not-dispatch'])

    def test_single_window_still_needs_all_gates(self):
        self.assertEqual(check(self.card, selected=True), [])
        for change, reason in ((dict(constraints=['device']), 'target'),
                               (dict(locks=[]), 'lock'), (dict(acceptance=' '), 'acceptance'),
                               (dict(attempt=1), 'attempt-limit'), (dict(max_attempts=2), 'attempt-limit'),
                               (dict(waiting_on=['review']), 'state/deps'), (dict(stale=True), 'state/deps')):
            with self.subTest(change=change):
                self.assertEqual(check(dict(self.card, **change), selected=True), [reason])


if __name__ == '__main__':
    unittest.main()
