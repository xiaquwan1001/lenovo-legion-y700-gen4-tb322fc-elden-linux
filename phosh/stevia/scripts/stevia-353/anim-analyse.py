#!/usr/bin/env python3
"""Per-surface/serial extraction for the !353 animation/rotation fixtures.

Reads only isolated host fixture directories produced by run.py's anim-* cases.
Timing groups use byte-offset marks captured at action time, not sleeps.
"""
import argparse
import csv
import re
import sys
from pathlib import Path

TS_CLIENT = re.compile(r'^\[(\d\d):(\d\d):(\d\d)\.(\d{6})\]')
TS_SERVER = re.compile(r'^(?:\(phoc:\d+\): [^:]+-DEBUG: |\(phoc:\d+\): [^:]+-(?:WARNING|CRITICAL) \*\*: |[^ ]*:\s*)(\d\d):(\d\d):(\d\d)\.(\d{3}):')


def us_of(h, m, s, frac):
    return ((int(h) * 60 + int(m)) * 60 + int(s)) * 1_000_000 + int(frac.ljust(6, '0')[:6])


def line_us(line):
    m = TS_CLIENT.match(line)
    if m:
        return us_of(*m.groups())
    m = TS_SERVER.match(line)
    if m:
        return us_of(*m.groups()) * 1000
    m = re.match(r'^\[(\d\d):(\d\d):(\d\d)\.(\d{6})\]', line)
    return us_of(*m.groups()) if m else None


def fmt(buf, scale):
    return f'{buf[0]}x{buf[1]}@{scale}' if buf else '-'


def parse_steps(d):
    rows = []
    for line in (d / 'steps.tsv').read_text().splitlines():
        p = line.split('\t')
        if len(p) == 3:
            rows.append((p[0], int(p[1]), int(p[2])))
    return rows


def step_at(rows, offset, col):
    tag = '-'
    for row in rows:
        if row[col] <= offset:
            tag = row[0]
        else:
            break
    return tag


def parse_actions(d):
    out = []
    p = d / 'actions.tsv'
    if p.exists():
        for line in p.read_text().splitlines()[1:]:
            tag, wall, ob, pb = line.split('\t')
            h, m, s = wall.split(':')
            sec, frac = s.split('.')
            out.append((tag, us_of(h, m, sec, frac), int(ob), int(pb)))
    return out


def parse_run(d):
    name = d.name
    parts = name.split('-')
    arm = parts[0]
    if parts[-1].isdigit():
        sample = parts[-1]
        case = '-'.join(parts[1:-1])
    else:
        sample = '-'
        case = '-'.join(parts[1:])
    steps = parse_steps(d)
    actions = parse_actions(d)
    osk = (d / 'osk.log').read_bytes()
    phoc = (d / 'phoc.log').read_bytes()
    exit_txt = (d / 'exit.txt').read_text()
    rc = int(re.search(r'osk (-?\d+)', exit_txt)[1])

    # Client protocol state.
    buffers, surfaces, roles = {}, {}, {}
    serials = {}  # (surface, serial) -> row
    order = []
    commits = []
    cur_margin = {}
    active_ack = {}
    pending_new_surface = None
    margin_by_role = {}

    pos = 0
    for raw in osk.splitlines(keepends=True):
        line = raw.decode(errors='replace').rstrip('\n')
        off = pos
        pos += len(raw)
        if not line:
            continue
        t = line_us(line)
        step = step_at(steps, off, 1)
        if m := re.search(r'create_buffer\(new id wl_buffer#(\d+), \d+, (\d+), (\d+),', line):
            buffers[m[1]] = (int(m[2]), int(m[3]))
        if m := re.search(r'create_surface\(new id wl_surface#(\d+)', line):
            surfaces[m[1]] = dict(scale=1, current=None, next_scale=None, next=None, role=None,
                                  margin='-', ack_active=None, cfg_pending=None)
        if m := re.search(r'get_layer_surface\(new id zwlr_layer_surface_v1#(\d+), wl_surface#(\d+), .*"osk"', line):
            rid, sid = m[1], m[2]
            roles[rid] = sid
            surfaces[sid]['role'] = rid
            if step == 'remap' or (actions and off >= next((a[2] for a in actions if a[0] == 'remap'), 10**18)):
                pending_new_surface = sid
        if m := re.search(r'zwlr_layer_surface_v1#(\d+)\.set_margin\(([-0-9]+), ([-0-9]+), ([-0-9]+), ([-0-9]+)\)', line):
            rid = m[1]
            val = ','.join(m.groups()[1:])
            margin_by_role[rid] = val
            sid = roles.get(rid)
            if sid:
                surfaces[sid]['margin'] = val
        if m := re.search(r'zwlr_layer_surface_v1#(\d+)\.configure\((\d+), (\d+), (\d+)\)', line):
            rid, serial, w, h = m[1], m[2], int(m[3]), int(m[4])
            sid = roles[rid]
            st = surfaces[sid]
            row = dict(run=name, arm=arm, case=case, sample=sample, step=step,
                       surface=sid, role=rid, serial=serial, cfg_w=w, cfg_h=h,
                       before=fmt(st['current'], st['scale']),
                       before_scale=st['scale'],
                       pending_scale=st.get('next_scale') if st.get('next_scale') is not None else '-',
                       margin=st['margin'],
                       cfg_time=line[1:16] if line.startswith('[') else '-',
                       ack_time='-', ack_step='-',
                       first_commit_after_cfg='-', first_commit_after_cfg_attach='-',
                       first_commit_after_cfg_eff='-', first_commit_after_cfg_when='-',
                       first_commit_after_ack='-', first_commit_after_ack_attach='-',
                       first_commit_after_ack_eff='-', first_commit_after_ack_class='-',
                       first_matching_attach='-', first_matching_attach_buf='-',
                       phoc_pending='-', phoc_current='-', phoc_end='-',
                       phoc_note='-', commit_class='-')
            serials[(sid, serial)] = row
            order.append((sid, serial))
            st['cfg_pending'] = row
        if m := re.search(r'zwlr_layer_surface_v1#(\d+)\.ack_configure\((\d+)\)', line):
            rid, serial = m[1], m[2]
            sid = roles[rid]
            st = surfaces[sid]
            row = serials.get((sid, serial))
            if row is not None:
                row['ack_time'] = line[1:16] if line.startswith('[') else '-'
                row['ack_step'] = step
                st['ack_active'] = row
                active_ack[(sid, serial)] = row
        m = re.search(r'wl_surface#(\d+)\.(\w+)\((.*)\)', line)
        if m and m[1] in surfaces:
            sid, meth, args = m[1], m[2], m[3]
            st = surfaces[sid]
            if meth == 'set_buffer_scale':
                st['next_scale'] = int(args)
            elif meth == 'attach':
                bid = args.split(',')[0]
                st['next'] = None if bid in ('nil', 'null') else buffers[bid.split('#')[1]]
            elif meth == 'commit' and st['role']:
                attached = 'next' in st
                buf = st['current'] = st.pop('next', st['current'])
                ns = st.pop('next_scale', None)
                scale = st['scale'] = st['scale'] if ns is None else ns
                tstr = line[1:16] if line.startswith('[') else '-'
                eff = fmt(buf, scale)
                c = dict(run=name, arm=arm, case=case, sample=sample, step=step,
                         surface=sid, role=st['role'], time=tstr, attach=int(attached),
                         effective=eff, margin=st['margin'], serial='-', **{'class': '-'})
                # Attribute to active ack first, then to pending configure.
                row = st['ack_active']
                if row is not None:
                    row['first_commit_after_ack'] = tstr
                    row['first_commit_after_ack_attach'] = int(attached)
                    row['first_commit_after_ack_eff'] = eff
                    desired = (row['cfg_w'] * scale, row['cfg_h'] * scale)
                    if buf is None:
                        cls = 'no-image/' + ('attach' if attached else 'no-attach')
                    elif buf == desired:
                        cls = 'correct-image/' + ('attach' if attached else 'no-attach')
                    elif row['before'] != '-' and eff == row['before']:
                        cls = 'stale-orientation/' + ('attach' if attached else 'no-attach')
                    else:
                        cls = 'other-size/' + ('attach' if attached else 'no-attach')
                    row['commit_class'] = cls
                    row['first_commit_after_ack_class'] = cls
                    c['serial'] = row['serial']
                    c['class'] = cls
                    st['ack_active'] = None
                cfgrow = st['cfg_pending']
                if cfgrow is not None and cfgrow['first_commit_after_cfg'] == '-':
                    cfgrow['first_commit_after_cfg'] = tstr
                    cfgrow['first_commit_after_cfg_attach'] = int(attached)
                    cfgrow['first_commit_after_cfg_eff'] = eff
                    cfgrow['first_commit_after_cfg_when'] = 'after-ack' if tstr >= cfgrow['ack_time'] else 'before-ack-or-no-ack'
                # First matching non-null attach after each active/pending configure.
                if attached and buf:
                    for key, row in serials.items():
                        if row['surface'] != sid or row['first_matching_attach'] != '-':
                            continue
                        if row['ack_time'] == '-' or tstr < row['ack_time']:
                            continue
                        # use latest scale after this commit
                        if buf == (row['cfg_w'] * scale, row['cfg_h'] * scale):
                            row['first_matching_attach'] = tstr
                            row['first_matching_attach_buf'] = fmt(buf, scale)
                commits.append(c)

    # Input after the input mark.
    input_spans = []
    for tag, wall, ob, pb in actions:
        if tag == 'input':
            end = next((a[2] for a in actions if a[0] == 'input-done' and a[2] >= ob), len(osk))
            input_spans.append((ob, end))
    input_strings = []
    for a, b in input_spans:
        for m in re.finditer(rb'\.commit_string\("(.*?)"\)', osk[a:b]):
            input_strings.append(m.group(1).decode(errors='replace'))
    input_detail = ','.join(repr(x) for x in input_strings)

    for row in serials.values():
        row['later_input'] = input_detail or '-'
        row['input_ok'] = int(bool(input_strings))

    # Phoc pending serials and transaction finish.
    pending = None
    phoc_pos = 0
    phoc_stats = dict(timeouts=0, assertions=0, protocol=0)
    phoc_assert_seen = []
    for raw in phoc.splitlines(keepends=True):
        off = phoc_pos
        phoc_pos += len(raw)
        line = raw.decode(errors='replace').rstrip('\n')
        if m := re.search(r'new pending serial (\d+)', line):
            new = m[1]
            # mark previous pending superseded if it never got current/finish
            if pending is not None and pending != new:
                for k, row in serials.items():
                    if row['serial'] == pending and row['phoc_end'] == '-':
                        row['phoc_note'] = f'superseded-by-{new}'
            pending = new
            for row in serials.values():
                if row['serial'] == new and row['phoc_pending'] == '-':
                    row['phoc_pending'] = line[1:16] if line.startswith('[') else '-'
                    break
        if m := re.search(r"layer-surface ack'ed serial (\d+)", line):
            serial = m[1]
            for row in serials.values():
                if row['serial'] == serial:
                    row['phoc_current'] = 'current'
                    row['phoc_note'] = 'ack-current'
        if m := re.search(r'finished after (\d+)ms', line):
            if pending is not None:
                for row in serials.values():
                    if row['serial'] == pending and row['phoc_end'] == '-':
                        row['phoc_end'] = m[1] + 'ms'
        if 'Timeout (3000ms)' in line:
            phoc_stats['timeouts'] += 1
            if pending is not None:
                for row in serials.values():
                    if row['serial'] == pending and row['phoc_end'] == '-':
                        row['phoc_end'] = 'timeout'
        if m := re.search(r"assertion '([^']+)' failed", line):
            phoc_stats['assertions'] += 1
            phoc_assert_seen.append(m[1])
            if pending is not None:
                for row in serials.values():
                    if row['serial'] == pending:
                        if row['phoc_end'] == '-':
                            row['phoc_end'] = 'assert'
                        row['phoc_note'] = (row['phoc_note'] + ';assert' if row['phoc_note'] != '-' else 'assert')
    protocol = (osk + phoc).count(b'wl_display#1.error(')

    # Actual interleaving classification from byte-offset marks.
    act = {tag: (wall, ob, pb) for tag, wall, ob, pb in actions}
    trig = act.get('trigger')
    remap = act.get('remap')
    new_sids = []
    remap_get_pos = None
    first_cfg_pos = None
    first_attach_pos = None
    # find remapped role/surface and key positions using line offsets
    pos = 0
    role_infos = {}
    for raw in osk.splitlines(keepends=True):
        off = pos
        pos += len(raw)
        line = raw.decode(errors='replace').rstrip('\n')
        if m := re.search(r'get_layer_surface\(new id zwlr_layer_surface_v1#(\d+), wl_surface#(\d+), .*"osk"', line):
            role_infos[m[1]] = (m[2], off)
    if case != 'anim-vis' and remap is not None:
        after = [(r, sid, off) for r, (sid, off) in role_infos.items() if off >= remap[1]]
        if after:
            r, sid, remap_get_pos = after[0]
            new_sids = [sid]
        # first nonempty attach on new surface after remap
        pos = 0
        for raw in osk.splitlines(keepends=True):
            off = pos
            pos += len(raw)
            line = raw.decode(errors='replace').rstrip('\n')
            if first_attach_pos is None and new_sids and off >= remap_get_pos:
                if re.search(rf'wl_surface#{new_sids[0]}\.attach\(wl_buffer#', line):
                    first_attach_pos = off
            if first_cfg_pos is None and new_sids and off >= remap_get_pos:
                if re.search(rf'zwlr_layer_surface_v1#{r}\.configure\(', line):
                    first_cfg_pos = off
    # rotation configure after trigger on the active surface
    rot_cfg_pos = None
    rot_serial = '-'
    if trig is not None:
        pos = 0
        for raw in osk.splitlines(keepends=True):
            off = pos
            pos += len(raw)
            line = raw.decode(errors='replace').rstrip('\n')
            if off < trig[1]:
                continue
            if m := re.search(r'zwlr_layer_surface_v1#(\d+)\.configure\((\d+), (\d+), (\d+)\)', line):
                if m[3] == '950' or m[4] == '950':
                    rot_cfg_pos = off
                    rot_serial = m[2]
                    break
    if case == 'anim-vis':
        group = 'visible-control'
    elif trig is None:
        group = 'no-trigger'
    elif first_attach_pos is not None and rot_cfg_pos is not None and rot_cfg_pos < first_attach_pos:
        group = 'remap-rotcfg-before-first-attach'
    elif first_attach_pos is not None and trig[1] < first_attach_pos:
        group = 'remap-trigger-before-attach-rotcfg-after'
    elif first_attach_pos is not None:
        group = 'remap-rotcfg-after-first-attach'
    else:
        group = 'remap-no-first-attach'

    # Stable gap for remap: derive offset between action wall and client log clock.
    stable_gap_ms = '-'
    if remap is not None and trig is not None and remap_get_pos is not None:
        # find timestamp of get_layer_surface line and last log timestamp before trigger
        pos = 0
        remap_log_us = None
        last_before_trig = None
        for raw in osk.splitlines(keepends=True):
            off = pos
            pos += len(raw)
            line = raw.decode(errors='replace').rstrip('\n')
            tu = line_us(line)
            if off == remap_get_pos:
                remap_log_us = tu
            if off < trig[1] and tu is not None:
                last_before_trig = tu
        if remap_log_us is not None and last_before_trig is not None:
            offset = remap[0] - remap_log_us
            trig_log = trig[0] - offset
            stable_gap_ms = round((trig_log - last_before_trig) / 1000.0, 3)

    run = dict(run=name, arm=arm, case=case, sample=sample, rc=rc,
               timeouts=phoc_stats['timeouts'], assertions=phoc_stats['assertions'],
               protocol=protocol,
               input_strings=input_detail or '-', input_ok=int(bool(input_strings)),
               actual_group=group,
               trigger_osk_off=trig[1] if trig else '-',
               first_cfg_osk_off=first_cfg_pos if first_cfg_pos is not None else '-',
               first_attach_osk_off=first_attach_pos if first_attach_pos is not None else '-',
               rot_cfg_osk_off=rot_cfg_pos if rot_cfg_pos is not None else '-',
               rot_serial=rot_serial,
               remap_stable_gap_ms=stable_gap_ms,
               assertion_text=';'.join(phoc_assert_seen) or '-')
    return run, [serials[k] for k in order], commits


def write_tsv(path, rows, fields=None):
    if not rows:
        path.write_text('')
        return
    if fields is None:
        fields = list(rows[0])
    with path.open('w') as f:
        w = csv.DictWriter(f, fields, delimiter='\t', lineterminator='\n')
        w.writeheader()
        w.writerows(rows)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('raw', type=Path)
    ap.add_argument('out', type=Path)
    args = ap.parse_args()
    runs, serials, commits = [], [], []
    for d in sorted(args.raw.iterdir()):
        if d.is_dir() and (d / 'steps.tsv').exists() and (d / 'actions.tsv').exists():
            r, s, c = parse_run(d)
            runs.append(r)
            serials.extend(s)
            commits.extend(c)
    args.out.mkdir(parents=True, exist_ok=False)
    write_tsv(args.out / 'runs.tsv', runs)
    write_tsv(args.out / 'serials.tsv', serials)
    cfields = ['run', 'arm', 'case', 'sample', 'step', 'surface', 'role', 'time',
               'attach', 'effective', 'margin', 'serial', 'class']
    write_tsv(args.out / 'commits.tsv', commits, fields=cfields)
    print(f'runs={len(runs)} serials={len(serials)} commits={len(commits)}')
    return int(any(r['rc'] or r['protocol'] for r in runs))


if __name__ == '__main__':
    sys.exit(main())
