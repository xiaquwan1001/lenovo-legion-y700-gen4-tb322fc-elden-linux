#!/usr/bin/env python3
"""Read-only board inventory or per-ID batch check. Never dispatch or probe."""
from collections import Counter
import json
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
MARK = '[需后续上机]'


def check(task, selected=False):
    issues = []
    device = [c for c in task['constraints'] if c.split(':', 1)[0] == 'device']
    if device != ['device:y700']:
        issues.append('target')
    if not (task['acceptance'] or '').strip():
        issues.append('acceptance')
    if selected:
        if task['state'] not in ('new', 'todo') or task['waiting_on'] or task['stale'] or task['overdue']:
            issues.append('state/deps')
        if not 0 <= task['attempt'] < task['max_attempts']:
            issues.append('attempt-limit')
    return issues


def audit(tasks, ids):
    # The marker discovers inventory only. Explicit requests are independent
    # of the titles, resource reservations and states of unrelated cards.
    rows = {t['id']: t for t in tasks}
    if ids:
        if not ids.issubset(rows):
            raise ValueError('missing task')
        rows = {key: rows[key] for key in sorted(ids)}
    else:
        rows = {key: t for key, t in rows.items() if MARK in t['title']}
        if not rows:
            raise ValueError('empty inventory')
    states = Counter()
    errors = 0
    for key, task in rows.items():
        states[task['state']] += 1
        issues = check(task, selected=bool(ids))
        if issues:
            print(key, *issues, file=sys.stderr)
            errors += 1
    print('checked', len(rows), dict(states), 'errors', errors)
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
