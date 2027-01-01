#!/usr/bin/env python3
"""Summarise isolated host output-withdraw / input_surface lifecycle runs.

Input directory contains `official/` and `trace/` trees produced by run.py's
lifecycle cases with --trace-lifecycle (trace also uses the logging-only build).
Only derived TSVs are written; raw logs stay in the private fixture directory.
"""
import argparse
import csv
import re
import sys
from pathlib import Path

TS = re.compile(r'(?:\[(\d\d):(\d\d):(\d\d)\.(\d{6})\]|(?:^|: )(\d\d):(\d\d):(\d\d)\.(\d{3}):)')
EVENTS = [
    ('dbs-uname', re.compile(r'Has DBus name: (\d)')),
    ('maybe-create', re.compile(r'maybe_create_input_surface: (.*)$')),
    ('create-announce', re.compile(r'Creating new input surface')),
    ('create-trace', re.compile(r'create_input_surface: (.*)$')),
    ('closed-wire', re.compile(r'\.closed\(\)$')),
    ('closed-layer', re.compile(r'layer_surface_closed: (.*)$')),
    ('destroy-layer', re.compile(r"Destroying layer surface '([^']+)'")),
    ('destroy-widget', re.compile(r'Destroying PosInputSurface (0x[0-9a-f]+)')),
    ('finalize-widget', re.compile(r'Finalizing PosInputSurface (0x[0-9a-f]+)')),
    ('weak-gone', re.compile(r'Input surface gone, recreating(?:: (.*))?$')),
    ('clear-ptr', re.compile(r'Cleared self->input_surface after DBus name loss')),
    ('signal', re.compile(r'Caught signal, shutting down')),
    ('assert', re.compile(r'assertion failed:')),
    ('dispose', re.compile(r'dispose_input_surface: (self=.*)$')),
]


def ts_us(line):
    m = TS.search(line)
    if not m:
        return None
    groups = m.groups()
    if groups[0] is not None:
        h, mi, s, frac = groups[:4]
        return ((int(h) * 60 + int(mi)) * 60 + int(s)) * 1_000_000 + int(frac)
    h, mi, s, frac = groups[4:]
    return ((int(h) * 60 + int(mi)) * 60 + int(s)) * 1_000_000 + int(frac.ljust(6, '0'))


def ms_between(a, b):
    return '-' if a is None or b is None else f'{(b - a) / 1000:.3f}'


def parse_steps(d):
    rows = []
    for line in (d / 'steps.tsv').read_text().splitlines():
        p = line.split('\t')
        if len(p) == 3:
            rows.append((p[0], int(p[1]), int(p[2])))
    return rows


def randr_last(text):
    blocks = []
    cur = None
    for line in text.splitlines():
        if line.startswith('wlr-randr'):
            if cur is not None:
                blocks.append(cur)
            cur = (line, [])
        elif line.startswith(('wlrctl', 'gsettings')) or '/click' in line:
            if cur is not None:
                blocks.append(cur)
                cur = None
        elif cur is not None:
            cur[1].append(line)
    if cur is not None:
        blocks.append(cur)
    if not blocks:
        return 'none', '-'
    cmd, block = blocks[-1]
    names = []
    transform = '-'
    enabled = False
    for line in block:
        m = re.match(r'^(WL-[12]|HEADLESS-1)\b', line)
        if m:
            names.append(m[1])
        if 'Enabled: yes' in line:
            enabled = True
        m = re.search(r'Transform: (\w+)', line)
        if m:
            transform = m[1]
    if not names and enabled:
        mm = re.search(r'(WL-[12]|HEADLESS-1)', cmd)
        if mm:
            names.append(mm[1])
    return (','.join(names) if names else 'none'), transform

def parse_run(d, variant):
    name = d.name
    m = re.match(r'([AC])-(normal-exit|busname|withdraw-zero|withdraw-name|withdraw)-(\d+)$', name)
    if not m:
        raise ValueError(f'bad run dir name: {name}')
    arm, case, sample = m.groups()
    osk = (d / 'osk.log').read_text(errors='replace')
    phoc = (d / 'phoc.log').read_text(errors='replace')
    control = (d / 'control.txt').read_text(errors='replace')
    exit_lines = dict(line.split() for line in (d / 'exit.txt').read_text().splitlines() if line.strip())
    osk_rc = int(exit_lines.get('osk', '999'))
    status_rc = None
    status_path = d.parent.parent / 'status.tsv'
    if status_path.exists():
        with status_path.open() as f:
            for row in csv.DictReader(f, delimiter='\t'):
                if (row['variant'], row['arm'], row['case'], row['sample']) == (variant, arm, case, sample):
                    status_rc = int(row['rc'])
                    break

    events = []
    for lineno, line in enumerate(osk.splitlines(), 1):
        t = ts_us(line)
        for kind, rx in EVENTS:
            mm = rx.search(line)
            if mm:
                events.append(dict(time=t, line=lineno, kind=kind,
                                   detail=(mm.group(1) if mm.lastindex else ''),
                                   raw=line.strip()))
                break

    def matching(*kinds):
        return [e for e in events if e['kind'] in kinds]

    def first_time(*kinds):
        xs = matching(*kinds)
        return xs[0]['time'] if xs else None

    closed_time = first_time('closed-wire', 'closed-layer')
    weak = matching('weak-gone')
    weak_time = weak[0]['time'] if weak else None
    weak_same = '-'
    if weak and weak[0]['detail']:
        mm = re.search(r'same=(\d)', weak[0]['detail'])
        if mm:
            weak_same = mm.group(1)
    weak_obj = '-'
    if weak and weak[0]['detail']:
        mm = re.search(r'weak_object=(0x[0-9a-f]+)', weak[0]['detail'])
        if mm:
            weak_obj = mm.group(1)
    clear = matching('clear-ptr')
    clear_time = clear[0]['time'] if clear else None
    name_loss = [e for e in events if e['kind'] == 'dbs-uname' and e['detail'] == '0']
    name_loss_time = name_loss[0]['time'] if name_loss else None
    signal = matching('signal')
    signal_time = signal[0]['time'] if signal else None
    assert_lines = [e for e in events if e['kind'] == 'assert']
    dispose_lines = matching('dispose')
    assert_present = bool(assert_lines)
    dispose_detail = dispose_lines[-1]['detail'] if dispose_lines else '-'
    dispose_time = dispose_lines[-1]['time'] if dispose_lines else None
    if assert_lines and dispose_time is not None:
        assert_time = dispose_time
    elif assert_lines:
        # Untraced builds have no timestamp on the assertion; anchor is the last
        # lifecycle event before it (signal for stop, name loss for name-loss).
        if signal_time is not None and signal_time >= (name_loss_time or 0):
            assert_time = signal_time
        else:
            assert_time = name_loss_time
    else:
        assert_time = None
    if not assert_present:
        assert_stage = 'none'
    elif signal_time is not None and assert_time is not None and assert_time >= signal_time:
        assert_stage = 'stop-after-SIGTERM'
    elif name_loss_time is not None and assert_time is not None and assert_time >= name_loss_time:
        assert_stage = 'name-loss'
    else:
        assert_stage = 'other'
    is_input_surface = '-'
    if dispose_detail != '-':
        mm = re.search(r'is_input_surface=(\d)', dispose_detail)
        if mm:
            is_input_surface = mm.group(1)

    creation_count = len(matching('create-announce'))
    create_trace = matching('create-trace')
    generation = '-'
    surface_obj = '-'
    if create_trace:
        mm = re.search(r'input_surface=(0x[0-9a-f]+) generation=(\d+)', create_trace[0]['detail'])
        if mm:
            surface_obj, generation = mm.groups()
    if surface_obj == '-':
        mm = re.search(r'Configured osk \((0x[0-9a-f]+)\)', osk)
        if mm:
            surface_obj = mm.group(1)
    destroy_widgets = matching('destroy-widget')
    finalize_widgets = matching('finalize-widget')

    # Input window: bytes between input and input-done marks.
    steps = parse_steps(d)
    marks = {tag: (ob, pb) for tag, ob, pb in steps}
    input_strings = 0
    input_click = 0
    input_result = 'not-run'
    if 'input' in marks:
        input_click = len(re.findall(r'/click\b', control))
        ob = marks['input'][0]
        end = marks.get('input-done', (len((d / 'osk.log').read_bytes()), 0))[0]
        data = (d / 'osk.log').read_bytes()[ob:end]
        input_strings = len(re.findall(rb'\.commit_string\(', data))
        input_result = f'click_ok={int(input_click > 0)};strings={input_strings}'

    remaining, transform = randr_last(control)
    pre_close_timeouts = '-'
    # No timeout timestamps are needed for negative control when count is zero;
    # keep the raw counts split by closed line order in phoc.log.
    timeouts = phoc.count('Timeout (3000ms)')
    phoc_asserts = phoc.count('assertion ')

    # maybe_create conditions summary (trace only).
    maybe_conditions = '; '.join(
        f"{e['raw'].split('maybe_create_input_surface: ', 1)[1]}"
        for e in events if e['kind'] == 'maybe-create'
    ) or '-'

    row = dict(
        variant=variant, arm=arm, case=case, sample=sample,
        run_rc=status_rc if status_rc is not None else '-',
        osk_rc=osk_rc, creation_count=creation_count, generation_trace=generation,
        surface_obj=surface_obj, closed_present=int(closed_time is not None),
        closed_time='-' if closed_time is None else f'{closed_time}',
        weak_present=len(weak), weak_object=weak_obj, weak_same=weak_same,
        weak_time='-' if weak_time is None else f'{weak_time}',
        destroy_widget_count=len(destroy_widgets),
        finalize_widget_count=len(finalize_widgets),
        destroy_widget_time='-' if not destroy_widgets else f"{destroy_widgets[0]['time']}",
        finalize_widget_time='-' if not finalize_widgets else f"{finalize_widgets[0]['time']}",
        cleared_present=int(bool(clear)),
        cleared_time='-' if clear_time is None else f'{clear_time}',
        name_loss_time='-' if name_loss_time is None else f'{name_loss_time}',
        signal_time='-' if signal_time is None else f'{signal_time}',
        assert_present=int(assert_present),
        assert_stage=assert_stage,
        assert_time='-' if assert_time is None else f'{assert_time}',
        dispose_count=len(dispose_lines),
        dispose_time='-' if dispose_time is None else f'{dispose_time}',
        dispose_is_input_surface=is_input_surface,
        closed_to_weak_ms=ms_between(closed_time, weak_time),
        closed_to_signal_ms=ms_between(closed_time, signal_time),
        closed_to_name_loss_ms=ms_between(closed_time, name_loss_time),
        closed_to_assert_ms=ms_between(closed_time, assert_time),
        name_loss_to_assert_ms=ms_between(name_loss_time, assert_time),
        name_loss_to_clear_ms=ms_between(name_loss_time, clear_time),
        phoc_timeouts=timeouts, phoc_assertions=phoc_asserts,
        remaining_outputs=remaining, remaining_transform=transform,
        input_click_cmds=input_click, input_strings=input_strings,
        input_result=input_result, maybe_create_conditions=maybe_conditions,
    )
    event_rows = []
    for seq, e in enumerate(events, 1):
        event_rows.append(dict(
            variant=variant, arm=arm, case=case, sample=sample, seq=seq,
            time='-' if e['time'] is None else e['time'], event=e['kind'],
            detail=e['detail'], line=e['line'],
        ))
    return row, event_rows


def write_tsv(path, rows):
    fieldnames = list(rows[0].keys())
    with path.open('w', newline='') as f:
        w = csv.DictWriter(f, fieldnames=fieldnames, delimiter='\t', lineterminator='\n')
        w.writeheader()
        w.writerows(rows)


def main(raw, out):
    raw = raw.resolve()
    out = out.resolve()
    out.mkdir(parents=True, exist_ok=True)
    runs, events = [], []
    for variant in ('official', 'trace'):
        root = raw / variant
        if not root.is_dir():
            continue
        for d in sorted(root.iterdir()):
            if not d.is_dir():
                continue
            row, ev = parse_run(d, variant)
            runs.append(row)
            events.extend(ev)
    if not runs:
        raise SystemExit('no runs found')
    write_tsv(out / 'runs.tsv', runs)
    write_tsv(out / 'events.tsv', events)
    fields = ['variant', 'arm', 'case', 'samples', 'run_rcs', 'osk_rcs', 'creation_counts',
              'weak_counts', 'weak_same_values', 'assert_counts', 'assert_stages',
              'remaining_outputs', 'remaining_transforms', 'input_results',
              'closed_to_weak_ms_range', 'closed_to_assert_ms_range',
              'phoc_timeouts_total', 'phoc_assertions_total', 'dispose_is_input_surface_values']
    summary = []
    keys = sorted({(r['variant'], r['arm'], r['case']) for r in runs})
    def uniq(rs, key):
        return ','.join(sorted({str(r[key]) for r in rs}))
    def rng(rs, key):
        vals = [float(r[key]) for r in rs if r[key] != '-']
        return '-' if not vals else (f'{min(vals):.3f}' if min(vals) == max(vals) else f'{min(vals):.3f}..{max(vals):.3f}')
    for v, a, c in keys:
        rs = [r for r in runs if (r['variant'], r['arm'], r['case']) == (v, a, c)]
        summary.append(dict(
            variant=v, arm=a, case=c, samples=len(rs),
            run_rcs=uniq(rs, 'run_rc'), osk_rcs=uniq(rs, 'osk_rc'),
            creation_counts=uniq(rs, 'creation_count'), weak_counts=uniq(rs, 'weak_present'),
            weak_same_values=uniq(rs, 'weak_same'), assert_counts=uniq(rs, 'assert_present'),
            assert_stages=uniq(rs, 'assert_stage'), remaining_outputs=uniq(rs, 'remaining_outputs'),
            remaining_transforms=uniq(rs, 'remaining_transform'), input_results=uniq(rs, 'input_result'),
            closed_to_weak_ms_range=rng(rs, 'closed_to_weak_ms'),
            closed_to_assert_ms_range=rng(rs, 'closed_to_assert_ms'),
            phoc_timeouts_total=sum(r['phoc_timeouts'] for r in rs),
            phoc_assertions_total=sum(r['phoc_assertions'] for r in rs),
            dispose_is_input_surface_values=uniq(rs, 'dispose_is_input_surface'),
        ))
    write_tsv(out / 'summary.tsv', summary)
    bad = [r for r in runs if r['creation_count'] != 1]
    if bad:
        print(f'creation count anomaly: {len(bad)} runs', file=sys.stderr)
        return 1
    print(f'runs={len(runs)} events={len(events)} summary={len(summary)}')
    return 0


if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('raw', type=Path)
    p.add_argument('out', type=Path)
    a = p.parse_args()
    sys.exit(main(a.raw, a.out))
