#!/usr/bin/env python3
"""Replay the fixed !353 matrix through both analysis modes, without a compositor."""
import csv
from pathlib import Path
import sys
import tempfile

import analyse


REF = Path(__file__).resolve().parents[2] / 'reports/artifacts/stevia-353-host-20261229'


def read(path):
    with path.open() as f:
        return list(csv.DictReader(f, delimiter='\t'))


def check(raw, tmp):
    # The negative cases are intentional. Failure alone is NOT a passing check.
    assert analyse.main(raw, tmp) == 1
    for name in ('runs.tsv', 'serials.tsv', 'samples.txt'):
        assert (tmp/name).read_bytes() == (REF/name).read_bytes(), name
        print(f'byte-identical: {name}')
    runs, serials = read(REF/'runs.tsv'), read(REF/'serials.tsv')
    assert (len(runs), len(serials)) == (43, 301)
    for expected in runs:
        name = expected['run']
        d = tmp/name
        d.mkdir()
        (d/'osk.log').symlink_to(raw/name/'osk.log')
        marks = [line.split()[:2] for line in (raw/name/'steps.tsv').read_text().splitlines()]
        (d/'steps.tsv').write_text(''.join(f'{tag}\t{offset}\n' for tag, offset in marks))
        commits = []
        rows, stats = analyse.analyse(d, commits=commits)
        assert 'timeouts' not in stats and 'assertions' not in stats
        assert all(str(stats[k]) == expected[k] for k in stats if k in expected), name
        assert len(commits) == stats['commits']
        ref = [r for r in serials if r['run'] == name]
        assert len(rows) == len(ref)
        for row, exp in zip(rows, ref):
            assert row['phoc'] == row['end'] == '-'
            assert all(str(row[k]) == v for k, v in exp.items() if k not in ('phoc', 'end')), row
            assert (row['response'] == 'committed') == (exp['commit'] != '-')
        if name == 'A-rot':
            assert sum(r['response'] == 'superseded' for r in rows) == 3
        if name == 'C-cross':
            assert rows[-1]['response'] == 'no-commit'
        if name == 'C-nresume':
            assert rows[1]['commit_step'] == 'uncover-WL-1' and stats['ack_to_commit_ge_3s'] == 1
        if name == 'C-life':
            assert rows[2]['before'] == '-' and stats['maps'] == 2
    print('client-only matches: 43 runs, 301 configure rows; server fields unknown')
    print('verified: superseded / no commit / delayed commit across steps / remap')

    for marks in (['start 0', 'run 3'], ['start 0', 'run 2', 'stop 5'],
                  ['start 0', 'run 5', 'stop 3'], ['start 0', 'run 1', 'stop 3'],
                  ['start 0', 'run 2', 'run 2', 'stop 2']):
        try:
            list(analyse.client_steps([m.split() for m in marks], b'a\nb\n'))
        except ValueError:
            continue
        raise AssertionError(marks)
    print('rejected: missing stop / beyond EOF / decreasing / partial line / duplicate tag')


if __name__ == '__main__':
    if not __debug__ or len(sys.argv) != 2:
        sys.exit('usage: python3 -B check-replay.py WORKDIR/matrix (without -O)')
    with tempfile.TemporaryDirectory() as tmp:
        check(Path(sys.argv[1]).resolve(), Path(tmp))
