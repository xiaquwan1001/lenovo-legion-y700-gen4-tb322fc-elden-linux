#!/usr/bin/env python3
"""Offline regression for the pre-dispatch check; never invoke taskboard."""
from contextlib import redirect_stderr, redirect_stdout
from io import StringIO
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

    def audit(self, *tasks, selected=()):
        out, err = StringIO(), StringIO()
        with redirect_stdout(out), redirect_stderr(err):
            rc = queue['audit'](tasks, set(selected))
        return rc, err.getvalue()

    def test_unmarked_window_blocks_selection_even_before_spawn(self):
        candidate = dict(self.card, id='next')
        for state in ('reserved', 'doing'):
            live = dict(self.card, state=state, attempt=1, id='first')
            with self.subTest(state=state):
                self.assertEqual(self.audit(live), (0, ''))  # inventory, not a new dispatch
                rc, err = self.audit(live, candidate, selected=['next'])
                self.assertEqual(rc, 1)
                self.assertIn('window-conflict first next', err)
                self.assertEqual(self.audit(live, dict(live, id='other'))[0], 1)

    def test_frozen_writer_blocks_even_without_a_reporting_lease(self):
        candidate = dict(self.card, id='next')
        for title in ('独立执行卡', mark + '生产只读'):
            with self.subTest(title=title):
                frozen = dict(self.card, id='first', title=title, state='review-required', attempt=1)
                self.assertEqual(self.audit(frozen, candidate, selected=['next']),
                                 (1, 'window-conflict first next\nfirst review-required\n'))
                self.assertEqual(self.audit(frozen), (1, 'first review-required\n'))
                self.assertEqual(self.audit(dict(frozen, state='blocked'), candidate,
                                            selected=['next']), (0, ''))

    def test_frozen_writer_missing_lock_still_blocks_but_offline_does_not(self):
        candidate = dict(self.card, id='next')
        frozen = dict(self.card, id='first', state='review-required', attempt=1,
                      title='只读', locks=[])
        rc, err = self.audit(frozen, candidate, selected=['next'])
        self.assertEqual((rc, err), (1, 'window-conflict first next\nfirst lock review-required\n'))
        offline = dict(frozen, title='[离线] 只读', constraints=[],
                       locks=[dict(resource='build', amount=1)])
        self.assertEqual(self.audit(offline, candidate, selected=['next']), (0, ''))

    def test_live_device_evidence_is_checked_even_if_one_hint_is_missing(self):
        live = dict(self.card, id='active', title='单窗', state='doing', attempt=1)
        for change, reason in ((dict(locks=[]), 'lock'), (dict(constraints=[]), 'target'),
                               (dict(constraints=['device']), 'target'),
                               (dict(locks=[], constraints=[], title='[真机 B18] 只读'), 'target lock'),
                               (dict(max_attempts=2), 'attempt-limit')):
            with self.subTest(change=change):
                self.assertEqual(self.audit(dict(live, **change)), (1, f'active {reason}\n'))

    def test_one_selected_window_alongside_offline_work(self):
        first = dict(self.card, id='first', title=mark + '单窗')
        other = dict(self.card, id='other')
        offline = dict(self.card, id='offline', title='[离线] 宿主复核', state='doing', attempt=1,
                       constraints=[], locks=[dict(resource='build', amount=1)])
        self.assertEqual(self.audit(first, offline, dict(other, state='blocked', attempt=1),
                                    selected=['first']), (0, ''))
        self.assertEqual(self.audit(first, other, selected=['first', 'other']),
                         (1, 'window-conflict first other\n'))

    def test_tracking_is_not_execution(self):
        tracked = dict(self.card, title=mark + '[日用 D00] 生产基线',
                       spec='本卡只登记未上机范围，不自动提升、派发或执行。')
        self.assertEqual(check(tracked), [])
        self.assertEqual(check(tracked, selected=True), ['registration-only'])
        for state in ('todo', 'reserved', 'doing'):
            self.assertIn('registration-only', check(dict(tracked, state=state)))
        self.assertEqual(check(dict(tracked, state='todo', waiting_on=['gate'])), [])
        self.assertEqual(check(dict(tracked, state='blocked')), [])

    def test_locked_single_window_registration(self):
        window = dict(self.card, title=mark + '生产只读', spec='同一生产只读窗口。')
        self.assertEqual(check(window, selected=True), [])
        self.assertEqual(check(dict(window, state='todo')), [])
        self.assertEqual(check(dict(window, state='doing', attempt=1)), [])
        self.assertEqual(check(dict(window, locks=[]), selected=True), ['lock'])
        self.assertEqual(check(dict(window, acceptance='仅备选，不派发。'), selected=True),
                         ['registration-only'])
        self.assertEqual(check(dict(window, max_attempts=2), selected=True), ['attempt-limit'])
        self.assertIn('state/deps', check(dict(window, waiting_on=['review']), selected=True))

    def test_veto_survives_lock_and_budget(self):
        for stop in ('B7.HW（不派）', '[父项，不派]'):
            veto = dict(self.card, title=mark + '[单窗]' + stop)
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
