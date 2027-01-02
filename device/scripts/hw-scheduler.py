#!/usr/bin/env python3
"""Offline y700 window queue. No real executor, shell, board client or Pi hook.

`preview` consumes taskboard list JSON on stdin, never populates the queue.
All other jobs are synthetic, in an explicitly initialized private directory.
"""
import argparse
from collections import Counter
from contextlib import contextmanager, ExitStack, nullcontext
import fcntl
import hashlib
import json
import os
from pathlib import Path
import runpy
import sqlite3
import stat
import sys
import time


BUDGET = 15_000  # milliseconds, including the simulated release checks
BACKOFF = 15_000
RECIPES = {'kernel-v1': 'sim-uts', 'input-v1': 'sim-input'}
BASE = {'machine': 'sim-y700', 'os': 'Linux', 'slot': '_b', 'boot': 'sim-boot'}
RESTORED = dict(BASE, dpms='Off', bl_power=4, residue=0)
CLEAN_EXIT = {'window_rc': 0, 'cleanup_rc': 0}
LOCKS = ('runner', 'board', 'critical', 'bridge')


def preview(data):
    audit = runpy.run_path(str(Path(__file__).with_name('check-hw-queue.py')))
    if data['ok'] is not True or not isinstance(data['tasks'], list):
        raise ValueError('incomplete list')
    groups, issues, states = Counter(), Counter(), Counter()
    ready = 0
    for card in data['tasks']:
        if audit['MARK'] not in card['title']:
            continue
        if card['state'] not in ('new', 'todo', 'doing', 'reserved', 'blocked', 'review-required'):
            raise ValueError('expected the nonterminal board list')
        states[card['state']] += 1
        ready += int(card['ready'] is True)
        errors = audit['check'](card, selected=True)
        issues.update(errors)
        # Exclusive first reason for sizing, not a ranking of permissions.
        key = next((k for k in ('lock', 'do-not-dispatch', 'state/deps', 'registration-only')
                    if k in errors), 'other' if errors else 'structure-only')
        groups[key] += 1
    return dict(tracked=sum(states.values()), states=states, ready=ready, groups=groups,
                overlapping=issues, authorized=0)


def sample(number, recipe, priority, start, expiry):
    """The entire allowlist. Even a reviewed document cannot add fields/actions."""
    if (any(type(n) is not int for n in (number, priority, start, expiry))
            or not 1 <= number <= 9999 or recipe not in RECIPES or not 0 <= priority <= 3
            or not 0 < start < expiry <= start + 86_400_000):
        raise ValueError('invalid fixture')
    return dict(mode='simulation', number=number, original=f'sim-origin-{number}',
                window=f'sim-window-{number}', priority=priority, start=start, expiry=expiry,
                recipe=recipe, target='device:y700', lock='device:1', attempts=1,
                budget_ms=BUDGET, input='sim-package-v1', expected=RECIPES[recipe],
                qemu={'input': 'sim-package-v1', 'steps': ['J1', 'J2', 'J3', 'J4']},
                baseline=RESTORED, continue_only='other-recipe')


def encode(doc):
    return (json.dumps(doc, sort_keys=True, indent=2) + '\n').encode()


def checked(raw, review):
    if hashlib.sha256(raw).hexdigest() != review:
        raise ValueError('review mismatch')
    doc = json.loads(raw)
    wanted = sample(*(doc[k] for k in ('number', 'recipe', 'priority', 'start', 'expiry')))
    if raw != encode(wanted):  # also rejects duplicate keys, bool/int substitutions, etc.
        raise ValueError('not an exact simulated recipe')
    return wanted


SCHEMA = '''
CREATE TABLE control(paused INT, retry_at INT, busy_since INT, busy TEXT);
INSERT INTO control VALUES(0,0,NULL,'');
CREATE TABLE jobs(
    window TEXT PRIMARY KEY, original TEXT UNIQUE, recipe TEXT, raw BLOB, review TEXT,
    queued INTEGER, started INTEGER, finished INTEGER, wait_ms INTEGER, gap_ms INTEGER,
    state TEXT DEFAULT 'queued', reason TEXT DEFAULT '', attempt INT DEFAULT 0, revoked INT DEFAULT 0,
    test TEXT DEFAULT 'not-run', restore TEXT DEFAULT 'n/a',
    lease TEXT DEFAULT 'n/a', board TEXT DEFAULT 'n/a', ack INT DEFAULT 0
);
CREATE TABLE events(at INTEGER, window TEXT, step TEXT, details TEXT);
'''


class IncompleteQueue(ValueError):
    """An interrupted simulation init is not an empty queue."""


def connect(folder, init=False, readonly=False):
    roots = (Path('/tmp'), Path('/dev/shm'), Path(__file__).resolve().parents[1] / 'out/hw-scheduler')
    if not any(root in folder.resolve().parents for root in roots):
        raise ValueError('use a temporary directory or device/out/hw-scheduler/<run>')
    if init:
        folder.mkdir(mode=0o700)
        for lock in LOCKS:
            (folder / lock).touch(mode=0o600, exist_ok=False)
    info = folder.stat()
    if (not stat.S_ISDIR(info.st_mode) or folder.is_symlink()
            or info.st_uid != os.getuid() or info.st_mode & 0o077):
        raise ValueError('expected a private simulation directory')
    path = folder.absolute() / 'simulation.sqlite'
    if path.is_symlink():
        raise ValueError('invalid simulation database')
    mode = 'rwc' if init else 'ro' if readonly else 'rw'
    db = sqlite3.connect(path.as_uri() + '?mode=' + mode, uri=True, isolation_level=None)
    try:
        db.row_factory = sqlite3.Row
        if init:
            # executescript alone commits each DDL separately in autocommit mode.
            db.executescript('BEGIN IMMEDIATE;\n' + SCHEMA + '\nCOMMIT;')
        tables = {row[0] for row in db.execute("SELECT name FROM sqlite_schema WHERE type='table'")}
        if (not {'control', 'jobs', 'events'} <= tables
                or db.execute('SELECT count(*) FROM control').fetchone()[0] != 1):
            raise IncompleteQueue
        return db
    except BaseException:
        db.close()  # Also roll back any uncommitted schema changes.
        raise


@contextmanager
def transaction(db):
    # No database transaction spans a fake device operation or a lock wait.
    db.execute('BEGIN IMMEDIATE')
    with db:
        yield


def private_lock(info):
    return (stat.S_ISREG(info.st_mode) and info.st_uid == os.getuid()
            and info.st_nlink == 1 and not info.st_mode & 0o077)


@contextmanager
def lock_file(path):
    # These inodes belong only to this simulation, never the real device locks.
    fd = os.open(path, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
    with os.fdopen(fd, 'rb') as handle:
        if not private_lock(os.fstat(fd)):
            raise ValueError('not a private simulation lock')
        yield handle


def try_lock(handle, mode=fcntl.LOCK_EX):
    try:
        fcntl.flock(handle, mode | fcntl.LOCK_NB)
    except BlockingIOError:
        return False
    return True


@contextmanager
def grab(folder, name):
    with lock_file(folder / name) as handle:
        yield try_lock(handle)


class SimulatedY700:
    """Only fixed observations. Tests can vary board gates and raw readings."""
    def approval(self, window):
        return 'clear'

    def board_held(self, window):
        # The actual private board flock is held by one(); no real TTL renewal.
        return True

    def closeout(self):
        return dict(CLEAN_EXIT)

    def read(self, step, recipe):
        if step in ('who', 'who-after'):
            return dict(BASE)
        if step in ('before', 'after'):
            return dict(RESTORED)
        if step == 'measure':
            return dict(reading=RECIPES[recipe], judge_rc=0)
        raise ValueError('unknown step')


class Unsafe(Exception):
    """Static reason codes only. Never include child output or exception text."""


class WindowLock:
    """Pin the owner's inode and a separate open file description for this window."""
    def __init__(self, path, stack):
        self.path = path
        self.owner = stack.enter_context(lock_file(path))
        self.original = os.fstat(self.owner.fileno())
        self.probe = stack.enter_context(lock_file(path))  # Never dup the owner.

    def bound(self):
        try:
            current = self.path.lstat()
            handles = (self.probe,) if self.owner.closed else (self.owner, self.probe)
            if (private_lock(current) and os.path.samestat(self.original, current)
                    and all(os.path.samestat(current, os.fstat(h.fileno())) for h in handles)):
                return
        except (OSError, ValueError):  # Missing name or invalid descriptor.
            pass
        raise Unsafe(self.path.name + '-identity')

    def held(self):
        self.bound()
        # Even a shared lock on the independent descriptor must conflict.
        if self.owner.closed or try_lock(self.probe, fcntl.LOCK_SH):
            raise Unsafe(self.path.name + '-lost')

    def release(self):
        self.held()
        # LOCK_UN would also unlock inherited copies. Close only our handle;
        # successful probes stay locked together until the window is sealed.
        self.owner.close()
        free = try_lock(self.probe)
        self.bound()
        return free


class Queue:
    def __init__(self, folder, db, device=None, clock=time):
        self.folder, self.db = folder, db
        self.device, self.clock = device or SimulatedY700(), clock

    def now(self):
        return int(self.clock.time() * 1000)

    def control(self):
        return self.db.execute('SELECT * FROM control').fetchone()

    def job(self, window):
        row = self.db.execute('SELECT * FROM jobs WHERE window=?', (window,)).fetchone()
        if not row:
            raise ValueError('unknown window')
        return row

    def record(self, window, step, observation=None, **change):
        # Callers set only internal column names and bounded, sanitized values.
        with nullcontext() if self.db.in_transaction else transaction(self.db):
            if change:
                assignments = ','.join(k + '=?' for k in change)
                self.db.execute(f'UPDATE jobs SET {assignments} WHERE window=?',
                                (*change.values(), window))
            self.db.execute('INSERT INTO events VALUES(?,?,?,?)',
                            (self.now(), window, step, json.dumps(dict(change, observed=observation))))

    def finish(self, window, state, reason):
        self.record(window, state, state=state, reason=reason, finished=self.now())

    def reserve(self, raw, review):
        spec = checked(raw, review)
        win = spec['window']
        with transaction(self.db):
            now = self.now()
            if not max(now, spec['start']) + BUDGET <= spec['expiry'] <= now + 86_400_000:
                raise ValueError('outside review window')
            self.db.execute('INSERT INTO jobs(window,original,recipe,raw,review,queued) VALUES(?,?,?,?,?,?)',
                            (win, spec['original'], spec['recipe'], raw, review, now))
            self.record(win, 'reserved')
        return dict(window=win, state='queued')

    def command(self, action, windows):
        with transaction(self.db):
            if action in ('pause', 'resume'):
                self.db.execute('UPDATE control SET paused=?', (action == 'pause',))
                self.record(None, action)
            for win in windows:
                job = self.job(win)
                if action == 'ack':
                    if job['finished'] is None:
                        raise ValueError('not a receipt')
                    if not job['ack']:
                        self.record(win, 'ack', ack=1)
                elif action == 'revoke' and job['state'] == 'active':
                    # Never interrupt cleanup. An already committed action cannot be undone.
                    self.record(win, 'stop-requested', revoked=1)
                else:
                    if job['state'] != 'queued':
                        raise ValueError('not queued; cannot retract an active or spent window')
                    self.finish(win, 'skipped', 'cancelled' if action == 'cancel' else 'revoked')
        return dict(action=action, windows=windows)

    def gate(self, job, budget=BUDGET):
        try:
            spec = checked(job['raw'], job['review'])
        except (KeyError, ValueError, TypeError):
            return 'material', None
        if any(job[k] != spec[k] for k in ('original', 'window', 'recipe')):
            return 'binding', None
        verdict = 'revoked' if job['revoked'] else self.device.approval(job['window'])
        if verdict != 'clear':
            return (verdict if verdict in ('stop', 'dependency', 'human', 'material', 'revoked')
                    else 'unverified'), None
        now = self.now()
        if now >= spec['expiry']:
            return 'expired', None
        if now + budget > spec['expiry']:
            return 'budget', None
        if now < spec['start']:
            return 'future', spec
        return '', spec

    def plan(self):
        ctrl = self.control()
        states = {r[0] for r in self.db.execute('SELECT DISTINCT state FROM jobs')}
        blocked = next((s for s in ('quarantine', 'active') if s in states), '')
        if not blocked:
            blocked = 'paused' if ctrl['paused'] else ctrl['busy'] if self.now() < ctrl['retry_at'] else ''
        failed = {r[0] for r in self.db.execute("SELECT recipe FROM jobs WHERE test='fail'")}
        ready, skip, wait = [], {}, Counter()
        next_start = None
        for job in self.db.execute("SELECT * FROM jobs WHERE state='queued' ORDER BY rowid"):
            reason, spec = self.gate(job)
            if job['attempt'] or job['recipe'] in failed:
                reason = 'spent' if job['attempt'] else 'related-failure'
            if reason and reason != 'future':
                skip[job['window']] = reason
            elif reason or blocked:
                wait[reason or blocked] += 1
                # Include already-due windows blocked only by the busy cooldown.
                if next_start is None or spec['start'] < next_start:
                    next_start = spec['start']
            else:
                # One priority step buys at most one minute over an older ready job.
                score = max(job['queued'], spec['start']) - 60_000 * spec['priority']
                ready.append((score, job['window']))
        ready.sort(key=lambda r: r[0])  # stable FIFO for ties
        return [win for _, win in ready], skip, wait, blocked, next_start

    def free(self, name):
        with grab(self.folder, name) as acquired:
            return acquired

    def claim(self, win):
        # Called under the private board lock and a short DB transaction.
        ctrl, now = self.control(), self.now()
        last = self.db.execute('SELECT max(finished) FROM jobs WHERE attempt=1').fetchone()[0]
        waiting = ctrl['busy_since']
        if waiting is not None:
            waiting = max(waiting, self.job(win)['queued'])
        self.record(win, 'claim', state='active', attempt=1, board='unknown', started=now,
                    gap_ms=None if last is None else now - last,
                    wait_ms=0 if waiting is None else now - waiting)
        self.db.execute("UPDATE control SET busy='', retry_at=0, busy_since=NULL")

    def intent(self, win, step):
        # Linearize a stop request against entry and again against measurement.
        with transaction(self.db):
            entering = step == 'enter'
            reason, spec = self.gate(self.job(win), BUDGET if entering else 0)
            if not reason and self.control()['paused']:
                reason = 'paused-after-claim'
            if not reason:
                self.record(win, step, **({'restore': 'unknown'} if entering else {'test': 'unknown'}))
            return reason, spec

    def observe(self, win, spec, deadline, locks):
        reason = ''

        def check_window():
            if self.device.board_held(win) is not True:
                raise Unsafe('board-lost')
            if self.clock.monotonic() >= deadline or self.now() >= spec['expiry']:
                raise Unsafe('timeout')
            for lock in locks.values():
                lock.held()

        for step, expected in (('who', BASE), ('before', RESTORED), ('measure', spec['expected']),
                               ('who-after', BASE), ('after', RESTORED)):
            check_window()
            if step == 'measure':
                reason, current = self.intent(win, 'measure-intent')
                if reason:
                    continue  # Only postconditions remain authorized.
                if current != spec:
                    raise Unsafe('binding')
                check_window()
            value = self.device.read(step, spec['recipe'])
            check_window()
            if step == 'measure':
                # The outer window can exit cleanly for either semantic outcome.
                if encode(value) == encode(dict(reading=expected, judge_rc=0)):
                    result = 'pass'
                elif encode(value) == encode(dict(reading='sim-mismatch', judge_rc=10)):
                    result = 'fail'
                else:
                    raise Unsafe('receipt')
                self.record(win, step, value, test=result)
            elif encode(value) != encode(expected):
                raise Unsafe('identity' if step.startswith('who') else 'baseline-' + step)
            else:
                self.record(win, step, expected)
        # Use only fixed enums in audit records, even on malformed closeout.
        check_window()
        exit_data = self.device.closeout()
        if encode(exit_data) != encode(CLEAN_EXIT):
            codes = exit_data if isinstance(exit_data, dict) else {}
            observed = {}
            for key in CLEAN_EXIT:
                value = codes.get(key)
                observed[key] = value if type(value) is int and 0 <= value <= 255 else 'unknown'
            self.record(win, 'closeout-error', observed)
            raise Unsafe('timeout' if observed['window_rc'] == 124 else 'cleanup')
        check_window()
        self.record(win, 'restored', CLEAN_EXIT, restore='verified')
        return reason

    def critical(self, win, deadline, locks):
        locks['board'].held()
        acquired = []
        for name in ('critical', 'bridge'):
            lock = locks[name]
            lock.bound()
            if not try_lock(lock.owner):
                # Lost a race after board admission; still verify any partial hold.
                reason = 'busy-after-claim'
                break
            acquired.append(lock)
        else:
            self.record(win, 'critical+bridge', lease='unknown')
            reason, spec = self.intent(win, 'enter')
            if not reason:
                reason = self.observe(win, spec, deadline, locks)
        busy = [lock.path.name for lock in acquired if not lock.release()]
        if busy:
            self.record(win, 'lease-busy', busy, lease='busy')
            raise Unsafe('lease-release')
        return reason

    def one(self):
        # Runner flock serializes ticks; controls/reservations remain independent.
        with ExitStack() as stack:
            with transaction(self.db):
                ready, skip, _, blocked, _ = self.plan()
                if blocked == 'quarantine':
                    return False
                for win, reason in skip.items():
                    self.finish(win, 'skipped', reason)
                if not ready:
                    return False
                win = ready[0]
                locks = {}
                for name in ('board', 'critical', 'bridge'):
                    lock = locks[name] = WindowLock(self.folder / name, stack)
                    # Path-only availability is a preflight hint, not release evidence.
                    free = try_lock(lock.owner) if name == 'board' else self.free(name)
                    if not free:
                        now = self.now()
                        self.db.execute('UPDATE control SET busy=?,retry_at=?,busy_since=coalesce(busy_since,?)',
                                        ('busy-' + name, now + BACKOFF, now))
                        self.record(win, 'busy-' + name)
                        return False
                self.claim(win)
                deadline = self.clock.monotonic() + BUDGET / 1000
            # Committed active before even entering critical. No resume path.
            reason = self.critical(win, deadline, locks)
            if self.device.board_held(win) is not True:
                raise Unsafe('board-lost')
            board_free = locks['board'].release()
            with transaction(self.db):
                if reason != 'busy-after-claim':
                    self.record(win, 'lease-out', lease='verified')
                if board_free:
                    if self.clock.monotonic() >= deadline:
                        raise Unsafe('timeout')
                    self.record(win, 'board-out', board='verified')
                    if reason == 'busy-after-claim':
                        self.db.execute('UPDATE control SET busy=?, retry_at=?', (reason, self.now() + BACKOFF))
                    if reason:
                        self.finish(win, 'skipped', reason)
                    else:
                        late = self.job(win)['revoked']
                        self.finish(win, 'review', 'revoked-in-flight' if late else 'evidence')
                # Roll back even a provisional review on late name drift.
                for lock in locks.values():
                    lock.bound()
            if not board_free:
                raise Unsafe('board-release')
        return True

    def isolate_active(self, reason):
        with transaction(self.db):
            for row in self.db.execute("SELECT window FROM jobs WHERE state='active'").fetchall():
                self.finish(row[0], 'quarantine', reason)

    def tick(self, limit):
        with grab(self.folder, 'runner') as owner:
            if not owner:
                return {'blocked': 'concurrent-tick'}
            self.isolate_active('interrupted')
            try:
                for _ in range(limit):
                    if not self.one():
                        break
            except Unsafe as error:
                self.isolate_active(str(error))
            except Exception as error:
                reason = 'uncertain'
                if isinstance(error, TimeoutError):
                    reason = 'timeout'
                elif isinstance(error, ConnectionError):
                    reason = 'lost-contact'
                self.isolate_active(reason)
                raise
            return self.status()

    def drain(self, ticks):
        # Bounded unattended run. Never hold even the runner flock across sleep.
        for i in range(ticks):
            report = self.tick(8)
            if (report['blocked'] in ('quarantine', 'paused', 'concurrent-tick')
                    or not report['counts'].get('queued')):
                break
            if not report['eligible'] and report['next_start'] is not None and i + 1 < ticks:
                # A future reservation is not contention. Recheck at its start,
                # but never shorten a busy cooldown or sleep past a full poll.
                wake = max(report['next_start'], report['retry_at'])
                delay = min(BACKOFF, wake - self.now())
                if delay > 0:
                    self.clock.sleep(delay / 1000)
        return report

    def status(self):
        ready, skip, wait, blocked, next_start = self.plan()
        counts = Counter(r[0] for r in self.db.execute('SELECT state FROM jobs'))
        totals = self.db.execute('''SELECT count(*) FILTER(WHERE test IN ('pass','fail')) AS measured,
            count(*) FILTER(WHERE finished IS NOT NULL AND NOT ack) AS unread,
            coalesce(sum(attempt),0) AS attempts, total(wait_ms) AS wait_ms,
            total(finished-started) FILTER(WHERE state!='quarantine') AS held_ms,
            total(gap_ms) AS gap_ms FROM jobs''').fetchone()
        skipped = Counter(r[0] for r in self.db.execute("SELECT reason FROM jobs WHERE state='skipped'"))
        return dict(counts=counts, eligible=len(ready), would_skip=Counter(skip.values()), skipped=skipped,
                    waiting=wait, blocked=blocked, next_start=next_start,
                    retry_at=self.control()['retry_at'], **dict(totals))

    def inbox(self, limit):
        rows = self.db.execute('''SELECT window,original,recipe,state,reason,attempt,test,restore,lease,
            board,finished,wait_ms,CASE WHEN state!='quarantine' THEN finished-started END AS held_ms,
            gap_ms FROM jobs
            WHERE finished IS NOT NULL AND NOT ack
            ORDER BY (state='quarantine') DESC,finished,rowid LIMIT ?''', (limit,))
        return [dict(r) for r in rows]

    def evidence(self, win):
        row = self.job(win)
        events = self.db.execute('SELECT * FROM events WHERE window=? ORDER BY rowid', (win,))
        return dict(review=row['review'], spec=checked(row['raw'], row['review']),
                    events=[dict(at=e['at'], step=e['step'], details=json.loads(e['details'])) for e in events])


def main():
    parser = argparse.ArgumentParser(description=__doc__, allow_abbrev=False)
    parser.add_argument('--sim-dir', type=Path, help='private offline state only')
    sub = parser.add_subparsers(dest='action', required=True)
    for cmd in ('preview', 'init', 'status', 'pause', 'resume'):
        sub.add_parser(cmd)
    p = sub.add_parser('sample')
    p.add_argument('number', type=int)
    p.add_argument('recipe', choices=RECIPES)
    p.add_argument('--priority', type=int, default=0)
    p.add_argument('--ttl', type=int, default=900, help='seconds')
    p.add_argument('--delay', type=int, default=0, help='seconds')
    p = sub.add_parser('reserve')
    p.add_argument('file', type=Path)
    p.add_argument('--reviewed', required=True, help='SHA256 of the exact reviewed simulation file')
    for cmd in ('cancel', 'revoke', 'ack'):
        sub.add_parser(cmd).add_argument('windows', nargs='+')
    sub.add_parser('evidence').add_argument('window')
    p = sub.add_parser('drain', help='repeat while work remains; sleeps only outside locks')
    p.add_argument('--ticks', type=int, choices=range(1, 121), default=20, metavar='1..120')
    for cmd in ('tick', 'inbox'):
        p = sub.add_parser(cmd)
        p.add_argument('--limit', type=int, default=8, choices=range(1, 33), metavar='1..32')
        if cmd == 'inbox':
            p.add_argument('--if-pending', action='store_true', help='silent if empty')
    args = parser.parse_args()
    action = args.action
    if action == 'preview':
        return preview(json.load(sys.stdin))
    if action == 'sample':
        now = int(time.time() * 1000)
        sys.stdout.buffer.write(encode(sample(args.number, args.recipe, args.priority,
                                             now + args.delay * 1000, now + args.ttl * 1000)))
        return None
    if not args.sim_dir:
        parser.error('no real backend; --sim-dir required')
    db = connect(args.sim_dir, action == 'init', action in ('status', 'inbox', 'evidence'))
    try:
        queue = Queue(args.sim_dir, db)
        if action in ('status', 'inbox', 'evidence'):
            db.execute('BEGIN')  # One read-only snapshot, even if the runner is advancing.
        if action == 'reserve':
            return queue.reserve(args.file.read_bytes(), args.reviewed)
        if action in ('pause', 'resume', 'cancel', 'revoke', 'ack'):
            return queue.command(action, getattr(args, 'windows', []))
        if action == 'evidence':
            return queue.evidence(args.window)
        if action == 'inbox':
            batch = queue.inbox(args.limit)
            return batch if batch or not args.if_pending else None
        if action in ('tick', 'drain'):
            summary = queue.tick(args.limit) if action == 'tick' else queue.drain(args.ticks)
            if summary['blocked'] == 'quarantine':
                sys.exit('simulation quarantined; inspect status and inbox')
            return summary
        return queue.status()
    finally:
        db.close()


if __name__ == '__main__':
    try:
        result = main()
        if result is not None:
            print(json.dumps({'mode': 'simulation-only', 'result': result}, sort_keys=True))
    except IncompleteQueue:
        sys.exit('incomplete simulation database; preserve this directory and inspect initialization')
    except (KeyError, ValueError, TypeError, OSError, sqlite3.Error, Unsafe) as exc:
        sys.exit(f'scheduler refused ({type(exc).__name__}); inspect status and inbox')
