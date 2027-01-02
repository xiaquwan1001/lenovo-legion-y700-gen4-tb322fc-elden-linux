#!/usr/bin/env python3
"""List tracked material carried across a 14-day window. No writes or checkout.

Compare trees rather than path mtimes or last-touch dates: moving a report
must not renew it. A matching round label or a partial rename is a review
hint, not evidence that a whole file is unchanged or safe to remove.
"""
import argparse
from collections import Counter
from datetime import date, timedelta
import re
import subprocess
import sys


def git(*args):
    return subprocess.check_output(['git', *args]).decode('utf-8', 'surrogateescape')


def round_date(path):
    # An archive bucket often has its own date. Prefer the innermost dated
    # component; within one name the newest date wins (e.g. rebase or run).
    parts = path.split('/')
    for i in reversed(range(len(parts))):
        # A collection date is not the observation date of its contents.
        if i and parts[i - 1] == 'archive' and i < len(parts) - 1:
            continue
        part = parts[i]
        dates = []
        for y, m, d in re.findall(r'(?<!\d)(20\d\d)[-_]?(\d\d)[-_]?(\d\d)(?!\d)', part):
            try:
                dates.append(date(int(y), int(m), int(d)))
            except ValueError:
                continue
        if dates:
            return max(dates)
    return None


def classify(base, tip, cutoff):
    # A diff can pair unrelated empty files or duplicate logs across topics.
    # Match exact content by (basename, object) before trusting a rename.
    def tree(rev):
        for record in git('ls-tree', '-rz', '--full-tree', rev).split('\0')[:-1]:
            meta, path = record.split('\t', 1)
            yield path, (path.rsplit('/', 1)[-1], meta.split()[-1])

    before = set(dict(tree(base)).values())
    diff = iter(git('diff', '--name-status', '-z', '-M', '-l0', base, tip, '--').split('\0')[:-1])
    moved = set()
    for op in diff:
        next(diff)
        if op.startswith('R'):
            moved.add(next(diff))
    for path, obj in tree(tip):
        day = round_date(path)
        if day and day < cutoff:
            reason = 'round'
        elif day:
            reason = 'in-window'
        elif obj in before:
            reason = 'carried'
        elif path in moved:
            reason = 'review-move'
        else:
            reason = 'changed'
        yield path, reason


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--as-of', type=date.fromisoformat, default=date.today())
    parser.add_argument('--rev', default='HEAD')
    parser.add_argument('--list', action='store_true', help='print candidates as reason<TAB>path')
    args = parser.parse_args()
    cutoff = args.as_of - timedelta(days=14)
    tip = git('rev-parse', '--verify', '--end-of-options', args.rev + '^{commit}').strip()
    last = cutoff - timedelta(days=1)
    base = git('rev-list', '-1', '--first-parent', f'--before={last}T23:59:59', tip).strip()
    if not base:
        parser.error('history does not cover the window')
    counts = Counter()
    for path, reason in classify(base, tip, cutoff):
        counts[reason] += 1
        if args.list and reason not in ('changed', 'in-window'):
            print(reason, path, sep='\t')
    print(f'cutoff={cutoff} base={base} tip={tip} tracked={sum(counts.values())}',
          *[f'{k}={n}' for k, n in sorted(counts.items())], file=sys.stderr)


if __name__ == '__main__':
    main()
