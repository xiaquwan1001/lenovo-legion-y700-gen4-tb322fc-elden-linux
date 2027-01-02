#!/usr/bin/env python3
"""Audit this board only. No probe, claim, promotion or device access."""
from collections import Counter
import json
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
MARK = '[需后续上机]'
HOLD = '不派'
# A frozen writer has no reporting lease, but its resource locks and
# unverified side effects survive until the matching review is closed.
FROZEN = 'review-required'
LIVE = ('reserved', 'doing', FROZEN)
# Existing locked drafts can explicitly prohibit promotion in their body.
REGISTRATION_ONLY = ('本卡只登记', '仅排计划', '不派发', '禁止自动提升', '不直接派发')


def check(task, selected=False):
    device = [c for c in task['constraints'] if c.split(':', 1)[0] == 'device']
    locks = [lock['amount'] for lock in task['locks'] if lock['resource'] == 'device']
    issues = []
    if device != ['device:y700']:
        issues.append('target')
    if locks != [1]:
        issues.append('lock')
    if not (task['acceptance'] or '').strip():
        issues.append('acceptance')
    # A reviewed, locked registration may itself cover one window. Its
    # tracking prefix does not override a stop in the title or the brief.
    live = task['state'] in LIVE
    if task['state'] == FROZEN:
        issues.append(FROZEN)
    queued = task['state'] == 'todo' and not task['waiting_on']
    if HOLD in task['title'] and (selected or live or task['state'] == 'todo'):
        issues.append('do-not-dispatch')
    elif MARK in task['title'] and (selected or live or queued):
        body = (task.get('spec') or '') + '\n' + (task['acceptance'] or '')
        if any(stop in body for stop in REGISTRATION_ONLY):
            issues.append('registration-only')
    if selected or live or queued:
        expected_attempt = 1 if live else 0
        if task['max_attempts'] != 1 or task['attempt'] != expected_attempt:
            issues.append('attempt-limit')
    if selected:
        if task['state'] not in ('new', 'todo') or task['waiting_on'] or task['stale'] or task['overdue']:
            issues.append('state/deps')
    return issues


def in_flight(task):
    # A separate execution card need not have the tracking prefix. Any one
    # hint is enough to inspect it, even if the lock or target was omitted.
    return task['state'] in LIVE and (
        MARK in task['title'] or '[真机' in task['title']
        or any(c.split(':', 1)[0] == 'device' for c in task['constraints'])
        or any(lock['resource'] == 'device' for lock in task['locks']))


def audit(tasks, ids):
    live = {t['id'] for t in tasks if in_flight(t)}
    windows = live | ids
    rows = {t['id']: t for t in tasks if MARK in t['title'] or t['id'] in windows}
    if not rows or not ids.issubset(rows):
        raise ValueError('empty board or missing live task')
    states, legacy, errors = Counter(), [], 0
    if len(windows) > 1:
        print('window-conflict', *sorted(windows), file=sys.stderr)
        errors += 1
    for key, task in rows.items():
        states[task['state']] += 1
        issues = check(task, key in ids)
        if not issues:
            continue
        # Registration-only old drafts cannot be promoted with missing locks.
        if task['state'] == 'new' and issues == ['lock'] and key not in ids:
            legacy.append(key)
        else:
            print(key, *issues, file=sys.stderr)
            errors += 1
    print('checked', len(rows), dict(states), 'errors', errors)
    if legacy:
        print('registration only, no lock:', len(legacy), *legacy)
    return int(bool(errors))


if __name__ == '__main__':
    try:
        data = json.loads(subprocess.check_output(
            ['taskboard', 'list', '--cwd', str(ROOT), '--json'], cwd=ROOT, timeout=15))
        if data['ok'] is not True:
            raise ValueError('taskboard list failed')
        sys.exit(audit(data['tasks'], set(sys.argv[1:])))
    except (OSError, ValueError, KeyError, TypeError, subprocess.SubprocessError) as err:
        sys.exit(f'queue not verified: {err}')
