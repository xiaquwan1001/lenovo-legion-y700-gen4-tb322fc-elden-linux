#!/usr/bin/env python3
"""Offline tests for board inventory and batch selection. No device access."""
from contextlib import redirect_stderr, redirect_stdout
from io import StringIO
from pathlib import Path
import runpy
import unittest


queue = runpy.run_path(str(Path(__file__).with_name('check-hw-queue.py')))
mark = queue['MARK']


class HardwareQueue(unittest.TestCase):
    def setUp(self):
        self.card = dict(id='a', title=mark + '生产只读', state='new', waiting_on=[],
                         constraints=['device:y700'], acceptance='恢复读回', locks=[],
                         attempt=0, max_attempts=3, stale=False, overdue=False)

    def audit(self, *tasks, selected=()):
        out, err = StringIO(), StringIO()
        with redirect_stdout(out), redirect_stderr(err):
            rc = queue['audit'](tasks, set(selected))
        return rc, out.getvalue(), err.getvalue()

    def test_labels_and_free_text_do_not_control_selection(self):
        for prefix in ('', mark):
            for title in ('生产只读', 'B7.HW（不派）', '[父项，不派]'):
                with self.subTest(prefix=prefix, title=title):
                    card = dict(self.card, title=prefix + title, spec='本卡只登记，禁止自动提升。',
                                acceptance='仅排计划，不直接派发、不派发。')
                    self.assertEqual(self.audit(card, selected=['a'])[0], 0)

    def test_batch_does_not_require_board_locks_or_an_empty_board(self):
        second = dict(self.card, id='b', title='[真机] 另一项', locks=[dict(resource='device', amount=1)])
        for state in ('reserved', 'doing', 'review-required'):
            with self.subTest(state=state):
                other = dict(second, id='other', state=state, attempt=1)
                rc, out, err = self.audit(self.card, second, other, selected=['a', 'b'])
                self.assertEqual((rc, err), (0, ''))
                self.assertIn('checked 2 ', out)

    def test_inventory_uses_marker_but_explicit_selection_uses_ids(self):
        unrelated = dict(self.card, id='other', constraints=[])
        unmarked = dict(self.card, id='b', title='普通卡')
        rc, out, err = self.audit(self.card, unmarked, unrelated)
        self.assertEqual((rc, err), (1, 'other target\n'))
        self.assertIn('checked 2 ', out)
        self.assertEqual(self.audit(unmarked, unrelated, selected=['b'])[0], 0)
        with self.assertRaises(ValueError):
            self.audit(self.card, selected=['a', 'missing'])
        with self.assertRaises(ValueError):
            self.audit(unmarked)

    def test_each_selected_card_must_meet_its_own_requirements(self):
        for change, reason in ((dict(constraints=['device']), 'target'),
                               (dict(acceptance=' '), 'acceptance'),
                               (dict(attempt=3), 'attempt-limit'),
                               (dict(state='review-required'), 'state/deps'),
                               (dict(waiting_on=['review']), 'state/deps'),
                               (dict(stale=True), 'state/deps'), (dict(overdue=True), 'state/deps')):
            with self.subTest(change=change):
                second = dict(self.card, id='b', **change)
                rc, _, err = self.audit(self.card, second, selected=['a', 'b'])
                self.assertEqual((rc, err), (1, f'b {reason}\n'))


if __name__ == '__main__':
    unittest.main()
