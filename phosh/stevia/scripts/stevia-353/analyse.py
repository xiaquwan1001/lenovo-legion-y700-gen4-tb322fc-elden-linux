#!/usr/bin/env python3
"""Correlate GTK3 shm buffers with layer acks and Phoc's pending serials."""
import argparse
import csv
import re
import sys
from pathlib import Path
from collections import Counter


def stamp(line):
    h, m, s, us = map(int, re.split('[:.]', line[1:16]))
    return ((h * 60 + m) * 60 + s) * 1000000 + us


def fmt(buf, scale):
    return f'{buf[0]}x{buf[1]}@{scale}' if buf else '-'


def client_steps(steps, osk):
    """One process, byte offsets captured before each action, no journal clock math."""
    if len(steps) < 3 or steps[0] != ['start', '0'] or steps[-1][0] != 'stop':
        raise ValueError('need start 0, at least one action, and stop')
    last = 0
    seen = set()
    for tag, offset in steps:
        pos = int(offset)
        if tag in seen or not last <= pos <= len(osk) or (pos and osk[pos-1] != 10):
            raise ValueError(f'duplicate step or invalid log boundary: {tag} {pos}')
        seen.add(tag)
        last = pos
        yield tag, pos, 0


def analyse(d, samples=None, *, commits=None):
    client_only = commits is not None
    steps = [x.split() for x in (d / 'steps.tsv').read_text().splitlines()]
    osk = (d / 'osk.log').read_bytes()
    if client_only:
        steps = list(client_steps(steps, osk))
        phoc = b''
    else:
        if steps[-1][0] != 'stop':
            raise ValueError(f'{d}: incomplete')
        phoc = (d / 'phoc.log').read_bytes()
    stats = Counter()
    cfg, buffers, surfaces, roles = {}, {}, {}, {}
    pending = None
    for (step, a, b), (_, x, y) in zip(steps, steps[1:]):
        client = osk[int(a):int(x)].decode(errors='replace')
        server = phoc[int(b):int(y)].decode(errors='replace')
        stats['timeouts'] += server.count('Timeout (3000ms)')
        stats['assertions'] += server.count('assertion ')
        stats['protocol'] += (server + client).count('wl_display#1.error(')
        stats['fallback'] += client.count('Animation did not finish')
        stats['typed'] += client.count('.commit_string("e")')
        if not client_only and (d.name.endswith('-rot') and step == '0-90' or
                d.name in ('C-1050', 'C-1171', 'C-life', 'C-cross', 'C-nresume') and
                (step != 'start' or d.name in ('C-cross', 'C-nresume')) or
                'cross' in d.name and step != 'start'):
            print(f'\n## {d.name} {step}', file=samples)
            for txt, pattern in [(client, r'get_layer_surface|\.configure\(|\.ack_configure|\.attach\(|\.set_buffer_scale|\.commit\(|\.closed\(|\.frame\(|wl_callback.*done|create_buffer|set_margin|wl_surface.*destroy|Animation did'),
                                 (server, r'pending serial|ack.ed serial|finished after|Timeout|assertion')]:
                for line in txt.splitlines():
                    if re.search(pattern, line):
                        print(line.rstrip(), file=samples)
        for line in client.splitlines():
            if m := re.search(r'create_buffer\(new id wl_buffer#(\d+), \d+, (\d+), (\d+),', line):
                buffers[m[1]] = (int(m[2]), int(m[3]))
            if m := re.search(r'create_surface\(new id wl_surface#(\d+)', line):
                surfaces[m[1]] = dict(scale=1, current=None, damage=[], role=None, ack=None)
            if m := re.search(r'get_layer_surface\(new id zwlr_layer_surface_v1#(\d+), wl_surface#(\d+), .*"osk"', line):
                roles[m[1]] = m[2]
                surfaces[m[2]]['role'] = m[1]
                stats['maps'] += 1
            if m := re.search(r'zwlr_layer_surface_v1#(\d+)\.configure\((\d+), (\d+), (\d+)\)', line):
                sid = roles[m[1]]
                state = surfaces[sid]
                buf, scale = state['current'], state['scale']
                echo = buf == (int(m[3])*scale, int(m[4])*scale)
                if client_only and m[2] in cfg:
                    raise ValueError('serial reused; do not concatenate multiple sessions')
                cfg[m[2]] = dict(run=d.name, step=step, surface=sid, role=m[1], serial=m[2],
                                 size=m[3]+'x'+m[4], before=fmt(buf, scale), echo=int(echo),
                                 ack='-', commit='-', us='-', attach='-', effective='-', phoc='-', end='-')
                if client_only:
                    cfg[m[2]].update(response='no-ack', commit_step='-')
            if m := re.search(r'zwlr_layer_surface_v1#(\d+)\.ack_configure\((\d+)\)', line):
                state = surfaces[roles[m[1]]]
                if client_only:
                    if cfg[m[2]]['role'] != m[1] or cfg[m[2]]['ack'] != '-':
                        raise ValueError('wrong role or duplicate ack')
                    if state['ack']:
                        state['ack']['response'] = 'superseded'
                    cfg[m[2]]['response'] = 'no-commit'
                state['ack'] = cfg[m[2]]  # only the last ack before a commit counts
                state['ack_time'] = stamp(line)
                state['ack']['ack'] = line[1:16]
            m = re.search(r'wl_surface#(\d+)\.(\w+)\((.*)\)', line)
            if not m or m[1] not in surfaces:
                continue
            state = surfaces[m[1]]
            if client_only and m[2] in ('damage_buffer', 'set_buffer_transform') and state['role']:
                raise ValueError(f'unsupported for this GTK3 damage counter: {m[2]}')
            if m[2] == 'set_buffer_scale':
                state['next_scale'] = int(m[3])
            elif m[2] == 'attach':
                bid = m[3].split(',')[0]
                state['next'] = None if bid in ('nil', 'null') else buffers[bid.split('#')[1]]
            elif m[2] == 'damage':
                state['damage'].append(tuple(map(int, m[3].split(','))))
            elif m[2] == 'commit' and state['role']:
                attached = 'next' in state
                buf = state['current'] = state.pop('next', state['current'])
                scale = state['scale'] = state.pop('next_scale', state['scale'])
                stats['commits'] += 1
                stats['invalid'] += int(bool(buf and (buf[0] % scale or buf[1] % scale)))
                full = int(bool(buf and (0, 0, buf[0]//scale, buf[1]//scale) in state['damage']))
                if client_only:
                    commits.append(dict(step=step, surface=m[1], role=state['role'], time=line[1:16],
                                        serial=state['ack']['serial'] if state['ack'] else '-',
                                        attach=int(attached), effective=fmt(buf, scale), full=full))
                if step != 'start':
                    stats['attach'] += int(attached)
                    stats['full'] += full
                state['damage'].clear()
                if row := state['ack']:
                    if client_only:
                        row.update(response='committed', commit_step=step)
                    row.update(commit=line[1:16], us=(stamp(line)-state['ack_time']) % 86400000000,
                               attach=int(attached), effective=fmt(buf, scale))
                    state['ack'] = None
        for line in server.splitlines():
            if m := re.search(r'new pending serial (\d+)', line):
                pending = m[1]
            if m := re.search(r"layer-surface ack'ed serial (\d+)", line):
                cfg[m[1]]['phoc'] = 'current'
            if pending and (m := re.search(r'finished after (\d+)ms|Timeout \(3000ms\)|assertion ', line)):
                cfg[pending]['end'] = m[1] or ('timeout' if 'Timeout' in line else 'assert')
                pending = None
    if client_only:
        if not cfg or not commits or not any(c['effective'] != '-' for c in commits):
            raise ValueError('no OSK configure or mapped SHM buffer; need trace from startup')
        # This is a client-side lower bound, NOT a compositor timeout count.
        # Phoc's 3 s clock may have started well before the last ack.
        slow = sum(r['us'] != '-' and r['us'] >= 3_000_000 for r in cfg.values())
        return list(cfg.values()), dict(run=d.name, scope='client-only', configs=len(cfg),
                                       ack_to_commit_ge_3s=slow,
                                       **{k: stats[k] for k in
                                          'maps commits invalid protocol fallback attach full typed'.split()})
    rc = int(re.search(r'osk (-?\d+)', (d/'exit.txt').read_text())[1])
    if rc:
        print(d.name, 'cleanup', rc, *[l for l in osk.decode(errors='replace').splitlines() if 'assertion failed' in l][:1], file=samples)
    for r in cfg.values():
        if r['ack'] == '-' or f"zwlr_layer_surface_v1#{r['role']}.ack_configure({r['serial']})".encode() not in phoc:
            raise ValueError(r)
    if '1050' in d.name or '1171' in d.name:
        scales = re.findall(r'Scale: ([0-9.]+)', (d/'control.txt').read_text())
        print(d.name, 'readback:', *scales, file=samples)
    return list(cfg.values()), dict(run=d.name, rc=rc, configs=len(cfg), **{k: stats[k] for k in
        'maps commits invalid protocol timeouts assertions fallback attach full typed'.split()})


def write_tsv(path, rows):
    with path.open('w') as f:
        t = csv.DictWriter(f, list(rows[0]), delimiter='\t', lineterminator='\n')
        t.writeheader()
        t.writerows(rows)


def client_trace(raw, out):
    commits = []
    rows, run = analyse(raw, commits=commits)
    out.mkdir(parents=True, exist_ok=False)
    write_tsv(out/'serials.tsv', rows)
    write_tsv(out/'commits.tsv', commits)
    write_tsv(out/'runs.tsv', [run])
    print('Client only: no server receipt, transaction timing or display confirmation.')
    return int(bool(run['invalid'] or run['protocol'] or run['ack_to_commit_ge_3s'] or
                    any(r['response'] != 'committed' for r in rows)))


def main(raw, out):
    configs, runs = [], []
    out.mkdir(parents=True, exist_ok=True)
    with (out/'samples.txt').open('w') as f:
        for d in sorted(raw.iterdir()):
            if d.is_dir():
                rows, run = analyse(d, f)
                configs.extend(rows)
                runs.append(run)
    write_tsv(out/'serials.tsv', configs)
    write_tsv(out/'runs.tsv', runs)
    return int(any(r['rc'] or r['invalid'] or r['protocol'] or r['timeouts'] or r['assertions'] for r in runs))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--client-only', action='store_true',
                        help='one OSK process: osk.log and two-column steps.tsv (label, byte offset)')
    parser.add_argument('raw', type=Path)
    parser.add_argument('out', type=Path)
    args = parser.parse_args()
    if args.client_only:
        try:
            sys.exit(client_trace(args.raw, args.out))
        except (ValueError, KeyError, IndexError, OSError, ZeroDivisionError) as exc:
            parser.error(f'incomplete or unsupported client log / output directory: {exc}')
    sys.exit(main(args.raw, args.out))
