#!/usr/bin/env python3
"""Summarize raw Stevia !353 device-window evidence (host-only, no device access)."""
import argparse
import csv
import re
import shutil
import subprocess
import sys
import tempfile
from collections import Counter
from pathlib import Path

HERE = Path(__file__).resolve().parent
ANALYSE = HERE / 'analyse.py'


def rows(path):
    with path.open() as f:
        return list(csv.DictReader(f, delimiter='\t'))


def write(path, data):
    if not data:
        path.write_text('')
        return
    with path.open('w') as f:
        w = csv.DictWriter(f, list(data[0]), delimiter='\t', lineterminator='\n')
        w.writeheader()
        w.writerows(data)


def window_bounds(actions):
    out = []
    for i, a in enumerate(actions):
        start = float(a['start'])
        nxt = float(actions[i+1]['start']) if i + 1 < len(actions) else float(a['end']) + 3.6
        out.append((a['step'], start, nxt))
    return out


def client_tables(d):
    # A cached summary can outlive a truncated, replaced or missing osk.log.
    with tempfile.TemporaryDirectory() as tmp:
        out = Path(tmp) / 'tables'
        cp = subprocess.run([sys.executable, '-B', ANALYSE, '--client-only', d, out],
                            stdout=subprocess.DEVNULL)
        # rc=1 is a valid trace with negative findings (e.g. superseded acks).
        if cp.returncode not in (0, 1):
            raise ValueError(f'{d.name}: invalid client trace (rc={cp.returncode})')
        run, = rows(out/'runs.tsv')
        return cp.returncode, run, rows(out/'serials.tsv'), rows(out/'commits.tsv')


def transaction_lines(log):
    return Counter(line for line in log.splitlines() if 'Timeout (3000ms)' in line or
                   'phoc_layout_transaction_notify_layer_configured: assertion' in line)


def summarize(data, artifacts):
    run_dirs = sorted(p for p in data.glob('*-run') if p.is_dir())
    if not run_dirs:
        raise ValueError('no device runs')
    window = transaction_lines((data/'phoc.log').read_text(errors='replace'))
    observed = Counter()
    run_rows, event_rows, key_rows, serial_rows, commit_rows = [], [], [], [], []
    for d in run_dirs:
        name = d.name.removesuffix('-run')
        arm = name[0]
        kind = name[2:]
        actions = rows(d/'actions.tsv')
        env = (d/'env').read_text().splitlines()
        traced = 'WAYLAND_DEBUG=client' in env
        if not actions or not (d/'done').is_file() or not any(v.startswith('WAYLAND_DISPLAY=') for v in env):
            raise ValueError(f'{name}: incomplete run')
        if not traced and not kind.startswith(('base', 'smoke')):
            raise ValueError(f'{name}: missing WAYLAND_DEBUG=client')
        phoc = (d/'phoc.log').read_text(errors='replace')
        # A quiet key-only window can legitimately have an empty journal.
        if not phoc.strip() and not all(a['step'].startswith('key') for a in actions):
            raise ValueError(f'{name}: empty Phoc journal for rotation')
        lines = transaction_lines(phoc)
        observed.update(lines)
        bounds = window_bounds(actions)
        events = []
        for line in phoc.splitlines():
            m = re.match(r'\[\s*([0-9.]+)\]\s+.*?(Timeout \(3000ms\).*|phoc_layout_transaction_notify_layer_configured: assertion.*)', line)
            if not m:
                continue
            t, msg = float(m[1]), m[2]
            typ = 'timeout' if msg.startswith('Timeout') else 'assertion'
            step = '-'
            off = '-'
            for label, start, end in bounds:
                if start <= t < end:
                    step, off = label, round(t - start, 3)
                    break
            events.append(dict(run=name, kind=typ, monotonic=m[1], step=step, offset_s=off,
                               message=msg))
        if len(events) != sum(lines.values()):
            raise ValueError(f'{name}: unparsed Phoc transaction event')
        event_rows.extend(events)
        started, ended, cpu_start, cpu_end = (d/'cpu').read_text().split()
        pid, _, _, size = (d/'identity').read_text().split()
        r = dict(run=name, arm=arm, kind=kind, trace=int(traced),
                 steps=len(actions), pid=pid, effective=size,
                 timeouts=sum(e['kind'] == 'timeout' for e in events),
                 assertions=sum(e['kind'] == 'assertion' for e in events),
                 cpu_ns=int(cpu_end) - int(cpu_start),
                 duration_s=round(float(ended) - float(started), 3),
                 client_only_rc='-', configs='-', ack_to_commit_ge_3s='-',
                 maps='-', commits='-', invalid='-', protocol='-', fallback='-',
                 attach='-', full='-', typed='-')
        if traced:
            rc, rr, serials, commits = client_tables(d)
            for key in ('configs', 'ack_to_commit_ge_3s', 'maps', 'commits', 'invalid',
                        'protocol', 'fallback', 'attach', 'full', 'typed'):
                r[key] = rr[key]
            r['client_only_rc'] = rc
            # Preserve the archived serials.tsv run ID (raw directory incl. -run).
            serial_rows.extend(serials)
            commit_rows.extend({'run': name, **row} for row in commits)
        if kind.startswith('keys'):
            counts = (d/'keys').read_text().splitlines()
            if len(counts) != len(actions):
                raise ValueError(f'{name}: incomplete key counts')
            for row in counts:
                i, sent, seen = row.split()
                key_rows.append(dict(run=name, key=i, sent=sent, seen=seen))
        run_rows.append(r)
    if observed != window:
        raise ValueError('Phoc transaction events differ between runs and full window; inspect raw logs')
    write(artifacts/'runs.tsv', run_rows)
    write(artifacts/'events.tsv', event_rows)
    write(artifacts/'keys.tsv', key_rows)
    write(artifacts/'serials.tsv', serial_rows)
    write(artifacts/'commits.tsv', commit_rows)
    # Copy small recovery/identity readbacks; raw logs stay in device/out.
    for f in ('who.txt', 'lock-state.txt', 'lock-final.txt', 'screen.log', 'files.sha256'):
        if (data.parent / f).exists():
            shutil.copy2(data.parent / f, artifacts / f)
    (artifacts/'restore').mkdir(exist_ok=True)
    for f in ('pre.txt', 'post.txt', 'before', 'after'):
        if (data / f).exists():
            shutil.copy2(data / f, artifacts / 'restore' / Path(f).name)
    for f in ('screen-teardown.txt',):
        if (data.parent / 'restore' / f).exists():
            shutil.copy2(data.parent / 'restore' / f, artifacts / 'restore' / f)
    print(f'runs={len(run_rows)} trace={sum(bool(int(r["trace"])) for r in run_rows)} '
          f'events={len(event_rows)} keys={len(key_rows)}')


if __name__ == '__main__':
    ap = argparse.ArgumentParser()
    ap.add_argument('data', type=Path)
    ap.add_argument('artifacts', type=Path)
    a = ap.parse_args()
    a.artifacts.mkdir(parents=True, exist_ok=True)
    try:
        summarize(a.data, a.artifacts)
    except (OSError, ValueError, KeyError) as exc:
        ap.error(str(exc))
