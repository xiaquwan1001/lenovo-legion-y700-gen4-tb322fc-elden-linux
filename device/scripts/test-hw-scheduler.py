#!/usr/bin/env python3
"""Hermetic y700 queue regression. Child processes run only this Python or stubs."""
from contextlib import ExitStack
import fcntl
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import select
import signal
import sqlite3
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch


SCRIPT = Path(__file__).resolve().with_name('hw-scheduler.py')
spec = importlib.util.spec_from_file_location('scheduler', SCRIPT)
hw = importlib.util.module_from_spec(spec)
spec.loader.exec_module(hw)
PYTHON = [sys.executable, '-OIBS' if sys.flags.optimize else '-IBS']
W1, W2, W3 = ('sim-window-' + str(i) for i in (1, 2, 3))


def sha(data):
    return hashlib.sha256(data).hexdigest()


class Clock:
    seconds = 1000

    def time(self):
        return self.seconds

    monotonic = time

    def sleep(self, duration):
        self.seconds += duration


class Scheduler(unittest.TestCase):
    def setUp(self):
        root = tempfile.TemporaryDirectory(dir='/tmp', prefix='sim-y700-')
        self.addCleanup(root.cleanup)
        self.env = {'HOME': root.name, 'PATH': root.name}
        self.new_queue('queue')

    def new_queue(self, name):
        self.folder = Path(self.env['HOME']) / name
        self.clock = Clock()
        self.q = self.connect(init=True)
        self.calls = []
        self.normal_read = self.q.device.read
        self.q.device.read = self.read

    def connect(self, init=False):
        db = hw.connect(self.folder, init=init)
        self.addCleanup(db.close)
        return hw.Queue(self.folder, db, clock=self.clock)

    def read(self, step, recipe):
        self.assertFalse(self.q.db.in_transaction)
        for lock in hw.LOCKS:
            self.assertFalse(self.q.free(lock), lock)
        self.calls.append((step, recipe))
        self.clock.sleep(.25)
        return self.normal_read(step, recipe)

    def add(self, n=1, recipe='kernel-v1', priority=0, delay=0, ttl=900):
        now = self.q.now()
        raw = hw.encode(hw.sample(n, recipe, priority, now + delay * 1000, now + ttl * 1000))
        return self.q.reserve(raw, sha(raw))['window']

    def cli(self, *args, error=False):
        result = subprocess.run([*PYTHON, SCRIPT, *args], capture_output=True,
                                env=self.env, cwd=self.folder.parent, timeout=10)
        self.assertEqual(result.returncode != 0, error, result.stderr)
        return result.stdout

    def test_detached_cli_chain_and_quiet_poll(self):
        base = ['--sim-dir', self.folder.parent / 'standalone']
        self.cli(*base, 'init')
        for n, name in enumerate(hw.RECIPES, 1):
            plan = self.cli('sample', str(n), name)
            path = self.folder.parent / 'approved.json'
            path.write_bytes(plan)
            self.cli(*base, 'reserve', path, '--reviewed', sha(plan))
            path.unlink()
        # No producer or original file survives the reservation. No tools on PATH.
        self.assertEqual(self.cli(*base, 'inbox', '--if-pending'), b'')
        report = json.loads(self.cli(*base, 'drain'))['result']
        self.assertEqual((report['measured'], report['unread']), (2, 2))
        self.assertEqual(json.loads(self.cli(*base, 'tick'))['result'], report)
        self.assertEqual(self.cli(*base, 'inbox'), self.cli(*base, 'inbox'))
        self.cli(*base, 'ack', W1, W2)
        self.assertEqual(self.cli(*base, 'inbox', '--if-pending'), b'')

    def test_no_live_or_implicit_state_or_unreviewed_reserve(self):
        for command in (['tick'], ['--live', 'tick'], ['--sim-dir', self.folder, 'reserve', 'x'],
                        ['--sim-dir', self.folder, 'init'], ['--sim-dir', self.folder / 'new', 'tick']):
            self.cli(*command, error=True)
        self.assertFalse((self.folder / 'new').exists())
        self.assertEqual(self.q.status()['counts'], {})

    def test_failed_init_leaves_no_partial_schema(self):
        folder = self.folder.parent / 'failed-init'
        # Force a DDL error after the successful CREATEs, before commit.
        with patch.object(hw, 'SCHEMA', hw.SCHEMA + 'CREATE TABLE control(x);'):
            with self.assertRaises(sqlite3.OperationalError):
                hw.connect(folder, init=True)
        db = sqlite3.connect((folder / 'simulation.sqlite').as_uri() + '?mode=ro', uri=True)
        self.addCleanup(db.close)
        self.assertEqual(db.execute("SELECT name FROM sqlite_schema WHERE type='table'").fetchall(), [])
        with self.assertRaises(hw.IncompleteQueue):
            hw.connect(folder, readonly=True)

    def test_legacy_partial_init_never_reports_an_empty_inbox(self):
        # Previous init could commit control and jobs before creating events.
        self.q.db.execute('DROP TABLE events')
        for args in (['status'], ['inbox'], ['inbox', '--if-pending'], ['tick']):
            with self.subTest(command=args):
                result = subprocess.run([*PYTHON, SCRIPT, '--sim-dir', self.folder, *args],
                                        capture_output=True, env=self.env, timeout=10)
                self.assertEqual((result.returncode, result.stdout), (1, b''))
                self.assertIn(b'incomplete simulation database', result.stderr)
        self.assertFalse(self.q.db.execute("SELECT 1 FROM sqlite_schema WHERE name='events'").fetchone())

    def test_requires_exactly_one_control_row(self):
        for count in (0, 2):
            self.q.db.execute('DELETE FROM control')
            self.q.db.executemany("INSERT INTO control VALUES(0,0,NULL,'')", [()] * count)
            with self.subTest(count=count), self.assertRaises(hw.IncompleteQueue):
                hw.connect(self.folder)

    def test_refuse_untrusted_plan_even_with_matching_hash(self):
        now = self.q.now()
        sample = hw.sample(1, 'kernel-v1', 1, now, now + 90_000)
        with self.assertRaises(ValueError):
            self.q.reserve(hw.encode(sample), '')
        for change in (dict(mode='live'), dict(recipe='boot'), dict(original='t-real'),
                       dict(attempts=True), dict(priority=True), dict(window=W3),
                       dict(target='device'), dict(budget_ms=0), dict(expiry=now + 10_000),
                       dict(input='new'), dict(qemu={}), dict(baseline={}), dict(argv=['unsafe'])):
            raw = hw.encode(dict(sample, **change))
            with self.subTest(change=change), self.assertRaises(ValueError):
                self.q.reserve(raw, sha(raw))
        self.assertEqual(self.q.tick(1)['counts'], {})

    def test_structural_preview_is_never_permission(self):
        card = dict(title='[需后续上机] 只读', state='new', waiting_on=[], ready=True,
                    constraints=['device:y700'], locks=[dict(resource='device', amount=1)],
                    acceptance='private-marker', attempt=0, max_attempts=1, stale=False)
        cards = [card, dict(card, locks=[]), dict(card, spec='本卡只登记'),
                 dict(card, waiting_on=['other']), dict(card, title=card['title'] + ' 不派')]
        result = hw.preview(dict(ok=True, tasks=cards))
        self.assertEqual((result['tracked'], result['authorized']), (5, 0))
        self.assertEqual(result['groups'], {'structure-only': 4, 'state/deps': 1})
        self.assertEqual(result['overlapping'], {'state/deps': 1})
        self.assertNotIn('private-marker', json.dumps(result))
        self.assertEqual(self.q.status()['counts'], {})

    def test_private_locks_no_symlink(self):
        self.add()
        bridge = self.folder / 'bridge'
        bridge.unlink()
        bridge.symlink_to(self.folder / 'critical')
        with self.assertRaises(OSError):
            self.q.tick(1)
        self.assertEqual(self.q.job(W1)['attempt'], 0)
        self.assertFalse(self.calls)

    def test_busy_then_two_serial_windows_no_lock_during_sleep(self):
        self.add()
        self.add(2, 'input-v1')
        stack = self.enterContext(ExitStack())
        self.assertTrue(stack.enter_context(hw.grab(self.folder, 'board')))
        sleep = self.clock.sleep

        def release(seconds):
            if seconds >= 1:
                stack.close()
                self.assertTrue(all(self.q.free(name) for name in hw.LOCKS))
                self.assertEqual(self.q.tick(1)['blocked'], 'busy-board')
                self.assertEqual(self.calls, [])
            sleep(seconds)
        self.clock.sleep = release
        status = self.q.drain(4)
        self.assertEqual(self.calls, [(step, recipe) for recipe in hw.RECIPES
                                     for step in ('who', 'before', 'measure', 'who-after', 'after')])
        self.assertEqual((status['attempts'], status['measured'], status['unread']), (2, 2, 2))
        self.assertEqual((status['wait_ms'], status['held_ms'], status['gap_ms']), (15_000, 2500, 0))
        for item in self.q.inbox(8):
            self.assertEqual((item['restore'], item['lease'], item['board']), ('verified',) * 3)
        self.assertEqual(self.connect().tick(8), status)
        with self.assertRaises(sqlite3.IntegrityError):
            self.add(1, 'input-v1')

    def test_drain_wakes_for_earliest_window_not_fixed_backoff(self):
        self.add(delay=12, ttl=40, priority=3)
        self.add(2, 'input-v1', delay=1, ttl=20)
        report = self.q.drain(2)
        self.assertEqual((report['attempts'], report['measured']), (1, 1))
        self.assertEqual(self.q.job(W2)['started'], 1_001_000)
        self.assertEqual(self.q.job(W1)['state'], 'queued')
        self.assertTrue(all(recipe == 'input-v1' for _, recipe in self.calls))

    def test_drain_respects_remaining_busy_delay_over_earlier_window(self):
        self.add()
        with hw.grab(self.folder, 'critical'):
            self.assertEqual(self.q.tick(1)['blocked'], 'busy-critical')
        self.clock.sleep(12)
        self.add(2, 'input-v1', delay=1, ttl=20, priority=1)
        report = self.q.drain(2)
        self.assertEqual(report['measured'], 2)
        self.assertEqual(self.q.job(W2)['started'], 1_015_000)
        self.assertEqual(self.q.job(W2)['wait_ms'], 3000)

    def test_critical_and_bridge_contention_backoff(self):
        self.add()
        for lock in ('critical', 'bridge'):
            with hw.grab(self.folder, lock):
                report = self.q.tick(1)
                self.assertEqual((report['blocked'], report['attempts']), ('busy-' + lock, 0))
            self.assertEqual(self.q.tick(1)['blocked'], 'busy-' + lock)
            self.clock.sleep(15)
        self.assertEqual(self.q.tick(1)['measured'], 1)

    def test_race_after_claim_spends_window_without_touching_device(self):
        self.add()
        self.add(2)
        held = self.enterContext(ExitStack())
        claim = self.q.claim

        def race(win):
            claim(win)
            self.assertTrue(held.enter_context(hw.grab(self.folder, 'bridge')))
        with patch.object(self.q, 'claim', race):
            self.assertEqual(self.q.tick(8)['blocked'], 'busy-after-claim')
        self.assertEqual(self.calls, [])
        self.assertEqual(self.q.job(W1)['attempt'], 1)
        self.assertEqual(self.q.job(W2)['attempt'], 0)
        held.close()
        self.clock.sleep(16)
        self.assertEqual(self.q.tick(8)['measured'], 1)
        self.assertEqual(self.q.job(W1)['state'], 'skipped')

    def test_priority_bounded_by_age_and_batch_limit(self):
        self.add()
        self.add(2, priority=1)
        self.clock.sleep(181)
        self.add(3, priority=3)
        self.assertEqual(self.q.plan()[0], [W2, W1, W3])
        self.assertEqual(self.q.tick(1)['eligible'], 2)
        self.clock.sleep(2)
        self.assertEqual(self.q.tick(2)['gap_ms'], 2000)

    def test_pause_cancel_expiry_budget_and_future(self):
        self.add(ttl=20)
        self.add(2, ttl=30)
        self.add(3)
        self.add(4, delay=50)
        self.q.command('pause', [])
        self.q.command('cancel', [W3])
        self.clock.sleep(21)
        self.assertEqual(self.q.tick(8)['blocked'], 'paused')
        self.assertEqual([self.q.job(k)['reason'] for k in (W1, W2, W3)],
                         ['expired', 'budget', 'cancelled'])
        self.q.command('resume', [])
        self.assertEqual(self.q.tick(8)['waiting'], {'future': 1})
        self.assertFalse(self.calls)
        self.clock.sleep(30)
        self.assertEqual(self.q.tick(1)['attempts'], 1)

    def test_unverified_gates_and_material_change(self):
        vetoes = ('stop', 'dependency', 'human', 'material', None)
        for i, reason in enumerate(vetoes, 1):
            win = self.add(i)
            with patch.object(self.q.device, 'approval', return_value=reason):
                self.q.tick(1)
            self.assertEqual(self.q.job(win)['reason'], reason or 'unverified')
        win = self.add(6)
        self.q.db.execute('UPDATE jobs SET raw=? WHERE window=?', (b'changed', win))
        self.assertEqual(self.q.tick(1)['attempts'], 0)
        self.assertFalse(self.calls)

    def test_under_lock_recheck_before_who(self):
        self.add()
        with patch.object(self.q.device, 'approval', side_effect=['clear', 'stop']):
            self.q.tick(1)
        self.assertEqual(self.calls, [])
        row = self.q.inbox(1)[0]
        self.assertEqual((row['attempt'], row['reason'], row['lease']), (1, 'stop', 'verified'))

    def test_revocation_during_baseline_only_allows_closeout(self):
        self.add()
        other = self.connect()

        def intercept(step, recipe):
            if step == 'before':
                other.command('revoke', [W1])
            return self.read(step, recipe)
        self.q.device.read = intercept
        self.q.tick(1)
        self.assertEqual([s for s, _ in self.calls], ['who', 'before', 'who-after', 'after'])
        row = self.q.inbox(1)[0]
        self.assertEqual((row['test'], row['reason'], row['restore']), ('not-run', 'revoked', 'verified'))

    def test_future_reservation_uses_its_own_expiry(self):
        self.add(delay=90_000, ttl=90_060)
        self.assertEqual(self.q.tick(1)['attempts'], 0)
        self.clock.sleep(90_000)
        self.assertEqual(self.q.tick(1)['measured'], 1)

    def test_semantic_failure_is_local_to_the_window(self):
        self.add()
        self.add(2)
        self.add(3, 'input-v1')

        def mismatch(step, recipe):
            value = self.read(step, recipe)
            if step == 'measure':
                return dict(reading='sim-mismatch', judge_rc=10)
            return value
        with patch.object(self.q.device, 'read', mismatch):
            self.q.tick(1)
        self.assertEqual(self.q.tick(8)['measured'], 3)
        self.assertEqual([self.q.job(k)['test'] for k in (W1, W2, W3)], ['fail', 'pass', 'pass'])
        evidence = {e['step']: e['details']['observed'] for e in self.q.evidence(W1)['events']}
        self.assertEqual(evidence['restored'], {'window_rc': 0, 'cleanup_rc': 0})
        self.assertEqual(evidence['measure']['judge_rc'], 10)
        self.q.command('ack', [W1])
        later = self.add(4)
        self.assertEqual(self.connect().tick(8)['attempts'], 4)
        self.assertEqual(self.q.job(later)['test'], 'pass')
        self.assertEqual(self.q.job(W1)['state'], 'review')

    def test_incremental_review_atomic_ack_no_blind_watermark(self):
        self.add()
        self.add(2)
        self.q.tick(1)
        first = self.q.inbox(8)
        self.assertEqual(first, self.connect().inbox(8))
        with self.assertRaises(ValueError):
            self.q.command('ack', [W1, W2])
        self.assertEqual(self.q.inbox(1), first)
        self.q.tick(1)
        for _ in range(2):
            self.q.command('ack', [W1])
        self.assertEqual([r['window'] for r in self.q.inbox(8)], [W2])
        self.assertEqual(self.q.evidence(W1)['events'][-1]['step'], 'ack')

    def pair(self):
        self.add()
        self.add(2, 'input-v1')

    def isolated(self, reason):
        self.assertEqual(self.q.job(W1)['reason'], reason)
        self.assertEqual(self.q.job(W2)['attempt'], 0)
        self.q.command('ack', [W1])
        self.q.command('resume', [])
        q = self.connect()
        self.assertEqual(q.tick(2)['blocked'], 'quarantine')  # Even before expiry.
        self.clock.sleep(90_000)
        self.assertEqual(q.drain(3)['blocked'], 'quarantine')
        self.assertEqual((q.job(W2)['state'], q.job(W2)['attempt']), ('queued', 0))
        self.assertEqual((q.job(W1)['reason'], q.job(W1)['attempt']), (reason, 1))

    def bad_read(self, step, value, reason):
        self.pair()
        self.q.device.read = lambda s, r: value if s == step else self.read(s, r)
        self.assertEqual(self.q.tick(8)['blocked'], 'quarantine')
        self.isolated(reason)

    def test_wrong_slot_no_later_action(self):
        self.bad_read('who', dict(hw.BASE, slot='_a'), 'identity')
        self.assertFalse(self.calls)

    def test_wrong_boot_after_test(self):
        self.bad_read('who-after', dict(hw.BASE, boot='other'), 'identity')
        self.assertEqual(self.q.job(W1)['test'], 'pass')
        self.assertEqual(self.q.job(W1)['restore'], 'unknown')

    def test_incomplete_off4(self):
        self.bad_read('before', dict(hw.RESTORED, bl_power=0), 'baseline-before')

    def test_residual(self):
        self.bad_read('after', dict(hw.RESTORED, residue=1), 'baseline-after')

    def test_receipt_missing_or_sensitive(self):
        self.bad_read('measure', dict(judge_rc=0, debug='private-marker'), 'receipt')
        self.assertNotIn('private-marker', json.dumps(self.q.evidence(W1)))

    def test_lost_contact(self):
        self.pair()
        self.q.device.read = lambda s, r: self.read(s, r) if s != 'measure' else self.lost()
        with self.assertRaises(ConnectionError):
            self.q.tick(8)
        self.assertNotIn('private-marker', json.dumps(self.q.inbox(8)))
        self.isolated('lost-contact')

    def lost(self):
        raise ConnectionError('private-marker')

    def test_timeout_elapsed_not_just_rc(self):
        self.pair()

        def late(step, recipe):
            if step == 'after':
                self.clock.sleep(20)
            return self.read(step, recipe)
        self.q.device.read = late
        self.q.tick(8)
        self.isolated('timeout')

    def test_clean_measure_does_not_hide_failed_cleanup(self):
        self.pair()
        self.q.device.closeout = lambda: dict(window_rc=0, cleanup_rc=65)
        self.q.tick(8)
        self.isolated('cleanup')

    def test_board_renewal_unconfirmed_before_who(self):
        self.pair()
        self.q.device.board_held = lambda win: None
        self.q.tick(8)
        self.assertFalse(self.calls)
        self.isolated('board-lost')

    def test_journal_failure_quarantines_before_next_job(self):
        self.pair()
        self.q.db.execute('''CREATE TRIGGER fail_receipt BEFORE INSERT ON events
            WHEN NEW.step='measure' BEGIN SELECT RAISE(ABORT,'unwritable'); END''')
        with self.assertRaises(sqlite3.IntegrityError):
            self.q.tick(8)
        self.assertEqual(self.q.job(W1)['test'], 'unknown')
        self.isolated('uncertain')

    def test_quarantine_alert_before_old_receipts(self):
        self.add()
        self.q.command('cancel', [W1])
        self.add(2)
        self.q.device.closeout = lambda: None
        self.q.tick(8)
        self.assertEqual(self.q.inbox(1)[0]['state'], 'quarantine')
        self.assertEqual(self.q.status()['skipped'], {'cancelled': 1})

    def locked_fd(self, name):
        # Do not pass the independent probe to the child or duplicate it by mistake.
        fds = []
        for entry in Path('/proc/self/fd').iterdir():
            if entry.resolve() != self.folder / name:
                continue
            info = (Path('/proc/self/fdinfo') / entry.name).read_text()
            if any(line.split()[2:5] == ['FLOCK', 'ADVISORY', 'WRITE'] for line in info.splitlines()):
                fds.append(int(entry.name))
        self.assertEqual(len(fds), 1)
        return fds[0]

    def assert_released(self, *extra):
        paths = {self.folder / name for name in (*hw.LOCKS, *extra)}
        self.assertFalse(paths.intersection(fd.resolve() for fd in Path('/proc/self/fd').iterdir()))
        with ExitStack() as stack:
            for path in paths:
                handle = stack.enter_context(path.open('rb'))
                fcntl.flock(handle, fcntl.LOCK_EX | fcntl.LOCK_NB)

    def test_board_release_unknown(self):
        self.pair()
        with ExitStack() as stack:
            def retain():
                stack.callback(os.close, os.dup(self.locked_fd('board')))
                return dict(hw.CLEAN_EXIT)
            self.q.device.closeout = retain
            self.q.tick(8)
            self.assertFalse(self.q.free('board'))
            self.assertEqual(self.q.job(W1)['lease'], 'verified')
            self.assertEqual(self.q.job(W1)['board'], 'unknown')
        self.assert_released()
        self.isolated('board-release')

    def test_lock_missing_before_measure(self):
        self.pair()
        path, moved = self.folder / 'bridge', self.folder / 'original'

        def read(step, recipe):
            result = self.read(step, recipe)
            if step == 'before':
                path.rename(moved)
            return result
        self.q.device.read = read
        self.assertEqual(self.q.tick(2)['blocked'], 'quarantine')
        self.assertEqual(self.calls, [('who', 'kernel-v1'), ('before', 'kernel-v1')])
        self.assertFalse(path.exists())
        moved.rename(path)
        self.assert_released()
        self.isolated('bridge-identity')

    def test_same_inode_but_no_longer_exclusive(self):
        self.pair()

        def read(step, recipe):
            result = self.read(step, recipe)
            if step == 'before':
                fcntl.flock(self.locked_fd('critical'), fcntl.LOCK_SH | fcntl.LOCK_NB)
            return result
        self.q.device.read = read
        self.assertEqual(self.q.tick(2)['blocked'], 'quarantine')
        self.assertEqual(self.calls, [('who', 'kernel-v1'), ('before', 'kernel-v1')])
        self.assert_released()
        self.isolated('critical-lost')

    def rename_cases(self, point, steps, test, restore, lease='unknown'):
        for name in ('board', 'critical', 'bridge'):
            with self.subTest(lock=name, point=point):
                self.new_queue(name)
                self.pair()
                self.rename_lock(name, point)
                reads = ('who', 'before', 'measure', 'who-after', 'after')
                self.assertEqual(self.calls, [(s, 'kernel-v1') for s in reads[:steps]])
                row = self.q.job(W1)
                self.assertEqual((row['state'], row['board'], row['lease'], row['test'], row['restore']),
                                 ('quarantine', 'unknown', lease, test, restore))
                events = {e['step']: e['details']['observed'] for e in self.q.evidence(W1)['events']}
                self.assertFalse({'lease-out', 'board-out', 'review'}.intersection(events))
                if point == 'timeout':
                    self.assertEqual(events['closeout-error'], dict(window_rc=124, cleanup_rc=65))
                self.assert_released('original')
                self.isolated('timeout' if point == 'timeout' else name + '-identity')

    def rename_lock(self, name, point):
        path, moved = self.folder / name, self.folder / 'original'
        original = path.stat()
        claim, finish, try_lock = self.q.claim, self.q.finish, hw.try_lock
        pin = witness = None

        def retain():
            nonlocal pin
            pin = os.dup(self.locked_fd(name))
            stack.callback(os.close, pin)
            self.assertTrue(os.path.samestat(original, os.fstat(pin)))

        def replace():
            path.rename(moved)
            path.touch(mode=0o600, exist_ok=False)
            self.assertEqual(path.stat().st_mode & 0o777, 0o600)
            self.assertFalse(path.samefile(moved))

        def claimed(win):
            claim(win)
            if point == 'claim':
                replace()  # Before the lease locks are taken, no retained copy.

        def read(step, recipe):
            result = self.read(step, recipe)
            if step == point:
                retain()
                replace()
            return result

        def closeout():
            if point in ('closeout', 'timeout', 'release'):
                retain()
                if point != 'release':
                    replace()
            return dict(window_rc=124, cleanup_rc=65) if point == 'timeout' else dict(hw.CLEAN_EXIT)

        def probe(handle, mode=fcntl.LOCK_EX):
            nonlocal witness
            if point == 'release' and os.path.samestat(original, os.fstat(handle.fileno())):
                if mode == fcntl.LOCK_SH:
                    if witness is None:
                        witness = handle
                    self.assertIs(handle, witness)
                elif pin is not None:
                    # Test the very same open description, not just the same path or fd number.
                    self.assertIs(handle, witness)
                    replace()
                    self.assertFalse(try_lock(handle, mode))
                    return False
            return try_lock(handle, mode)

        def seal(win, state, reason):
            finish(win, state, reason)
            if point == 'seal' and state == 'review':
                for lock in ('board', 'critical', 'bridge'):
                    self.assertFalse(self.q.free(lock))  # All three probes hold EX together.
                replace()  # No leaked owner.

        self.q.claim, self.q.finish = claimed, seal
        self.q.device.read, self.q.device.closeout = read, closeout
        with ExitStack() as stack:
            with patch.object(hw, 'try_lock', probe):
                status = self.q.tick(2)
            self.assertEqual((status['blocked'], status['attempts']), ('quarantine', 1))
            self.assertEqual(status['measured'], int(point in ('closeout', 'release', 'seal', 'timeout')))
            with moved.open('rb') as old, path.open('rb') as new:
                self.assertTrue(os.path.samestat(original, os.fstat(old.fileno())))
                fcntl.flock(new, fcntl.LOCK_EX | fcntl.LOCK_NB)
                if pin is not None:
                    with self.assertRaises(BlockingIOError):
                        fcntl.flock(old, fcntl.LOCK_EX | fcntl.LOCK_NB)
                    stack.close()
                fcntl.flock(old, fcntl.LOCK_EX | fcntl.LOCK_NB)

    def test_rename_on_claim(self):
        self.rename_cases('claim', 0, 'not-run', 'n/a', 'n/a')

    def test_rename_before_measure(self):
        self.rename_cases('before', 2, 'not-run', 'unknown')

    def test_rename_in_measure(self):
        self.rename_cases('measure', 3, 'unknown', 'unknown')

    def test_rename_at_closeout(self):
        self.rename_cases('closeout', 5, 'pass', 'unknown')

    def test_rename_preserves_timeout_and_cleanup(self):
        self.rename_cases('timeout', 5, 'pass', 'unknown')

    def test_rename_during_original_probe(self):
        self.rename_cases('release', 5, 'pass', 'verified')

    def test_rename_before_commit_without_dup(self):
        self.rename_cases('seal', 5, 'pass', 'verified')

    def inherit_locks(self, timeout):
        # A real child inherits only two fake lifetime pins, not the runner lock.
        # Its stdin closes on parent exit; no detached test processes survive.
        self.pair()
        children = []

        def closeout():
            fds = [self.locked_fd(name) for name in ('critical', 'bridge')]
            children.append(subprocess.Popen([*PYTHON, '-c', 'import sys;sys.stdin.read(1)'],
                                             stdin=subprocess.PIPE, pass_fds=fds, env=self.env))
            return dict(window_rc=124, cleanup_rc=65) if timeout else dict(hw.CLEAN_EXIT)
        self.q.device.closeout = closeout
        try:
            self.q.tick(8)
            self.assertEqual(len(children), 1)
            self.assertIsNone(children[0].poll())
            if timeout:
                e = self.q.evidence(W1)['events']
                self.assertEqual(e[-2]['details']['observed'], {'window_rc': 124, 'cleanup_rc': 65})
            for lock in ('critical', 'bridge'):
                self.assertFalse(self.q.free(lock))
            self.assertTrue(self.q.free('board'))
            self.assertEqual(self.connect().tick(8)['blocked'], 'quarantine')
        finally:
            for child in children:
                child.communicate(b'x', timeout=5)
        self.assertEqual(children[0].returncode, 0)
        self.assert_released()
        self.isolated('timeout' if timeout else 'lease-release')

    def test_h09_timeout_cleanup65_pins_survive(self):
        self.inherit_locks(True)

    def test_leaked_child_alone_prevents_next_job(self):
        self.inherit_locks(False)

    def test_concurrent_tick_kill_and_restart(self):
        self.interrupt(signal.SIGKILL)

    def test_sigterm_and_restart(self):
        self.interrupt(signal.SIGTERM)

    def interrupt(self, signum):
        self.pair()
        # Stop a separate runner inside measure, after the durable intent.
        code = '''
import runpy, sys, signal
from pathlib import Path
s=runpy.run_path(sys.argv[1]); path=Path(sys.argv[2])
q=s['Queue'](path,s['connect'](path))
q.now=lambda: 1000000
read=q.device.read
def hang(step, recipe):
    if step=='measure':
        print('held',flush=True)
        signal.pause()
    return read(step,recipe)
q.device.read=hang
q.tick(8)
'''
        proc = subprocess.Popen([*PYTHON, '-c', code, SCRIPT, self.folder], env=self.env,
                                stdout=subprocess.PIPE)
        try:
            self.assertTrue(select.select([proc.stdout], [], [], 5)[0])
            self.assertEqual(proc.stdout.readline(), b'held\n')
            self.assertEqual(self.q.tick(8)['blocked'], 'concurrent-tick')
            self.assertEqual(self.q.job(W1)['state'], 'active')
            self.assertFalse(self.q.free('board'))
        finally:
            proc.send_signal(signum)
            try:
                proc.communicate(timeout=5)
            except subprocess.TimeoutExpired:
                proc.kill()
                proc.communicate(timeout=5)
                raise
        self.assertEqual(proc.returncode, -signum)
        self.assertEqual(self.q.tick(8)['blocked'], 'quarantine')
        self.assertEqual(len(self.q.inbox(8)), 1)
        self.assertEqual(self.q.job(W1)['test'], 'unknown')
        self.isolated('interrupted')


if __name__ == '__main__':
    unittest.main()
