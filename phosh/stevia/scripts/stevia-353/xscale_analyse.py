#!/usr/bin/env python3
"""Extract cross-scale animation overlap runs produced by run.py x{1050,1171}-* cases.

Reads only isolated host fixture directories. Timing groups use byte offsets
recorded at action time; nothing here assumes a preset sleep equals overlap.
"""
import argparse
import csv
import re
import sys
from collections import Counter
from pathlib import Path

TS_CLIENT = re.compile(r'^\[(\d\d):(\d\d):(\d\d)\.(\d{6})\]')
TS_SERVER = re.compile(r'^(?:\([^)]+\): [^:]+-DEBUG: |\([^)]+\): [^:]+-(?:WARNING|CRITICAL) \*\*: |[^ ]*:\s*)(\d\d):(\d\d):(\d\d)\.(\d{3}):')
TARGETS = {'1050': (2.0, 2.101562), '1171': (2.75, 1.25)}
TARGET_WL_SCALE = {'1050': ('2', '3'), '1171': ('3', '2')}


def us_of(h, m, s, frac):
    return ((int(h) * 60 + int(m)) * 60 + int(s)) * 1_000_000 + int(frac.ljust(6, '0')[:6])


def line_us(line):
    m = TS_CLIENT.match(line)
    if m:
        return us_of(*m.groups())
    m = TS_SERVER.match(line)
    if m:
        return us_of(*m.groups()) * 1000
    return None


def fmt(buf, scale):
    return f'{buf[0]}x{buf[1]}@{scale}' if buf else '-'


def parse_steps(d):
    rows = []
    p = d / 'steps.tsv'
    if not p.exists():
        return rows
    for line in p.read_text().splitlines():
        parts = line.split('\t')
        if len(parts) == 3:
            rows.append((parts[0], int(parts[1]), int(parts[2])))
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
            parts = line.split('\t')
            if len(parts) >= 4:
                tag, wall, ob, pb = parts[:4]
                out.append((tag, wall, int(ob), int(pb)))
    return out


def dedupe(values):
    out = []
    for v in values:
        if not out or out[-1] != v:
            out.append(v)
    return out


def parse_run(d):
    parts = d.name.split('-')
    arm = parts[0]
    if parts[-1].isdigit():
        sample = parts[-1]
        case = '-'.join(parts[1:-1])
    else:
        sample, case = '-', '-'.join(parts[1:])
    fixture = case[1:5] if case.startswith('x') else '-'
    start_scale, target_scale = TARGETS.get(fixture, (0.0, 0.0))
    steps = parse_steps(d)
    actions = parse_actions(d)
    osk = (d / 'osk.log').read_bytes() if (d / 'osk.log').exists() else b''
    phoc = (d / 'phoc.log').read_bytes() if (d / 'phoc.log').exists() else b''
    exit_txt = (d / 'exit.txt').read_text() if (d / 'exit.txt').exists() else ''
    m = re.search(r'^osk (-?\d+)', exit_txt, re.M)
    osk_rc = int(m[1]) if m else -999
    run_rc = -999
    status_path = d.parent / 'status.tsv'
    if status_path.exists():
        for line in status_path.read_text().splitlines():
            parts = line.split('\t')
            if len(parts) >= 4 and parts[0] == arm and parts[1] == case and parts[2] == sample:
                try:
                    run_rc = int(parts[3])
                except ValueError:
                    pass

    # Readback values from the fixture's wlr-randr calls.
    control = (d / 'control.txt').read_text() if (d / 'control.txt').exists() else ''
    readbacks = re.findall(r'^\s*Scale: ([0-9.]+)\s*$', control, re.M)
    target_readback = readbacks[1] if len(readbacks) > 1 else '-'
    back_readback = readbacks[-1] if len(readbacks) > 1 else '-'

    def near(value, expected):
        try:
            return abs(float(value) - float(expected)) <= 0.002
        except (TypeError, ValueError):
            return False

    sequence_ok = int(near(target_readback, target_scale) and near(back_readback, start_scale))

    # Output scale events observed by the client and advertised by Phoc.
    client_wl_scales = dedupe(re.findall(r'wl_output#\d+\.scale\((\d+)\)', osk.decode(errors='replace')))
    client_pref_scales = dedupe(re.findall(r'preferred_scale\((\d+)\)', osk.decode(errors='replace')))
    client_pref_buf = dedupe(re.findall(r'preferred_buffer_scale\((\d+)\)', osk.decode(errors='replace')))
    phoc_txt = phoc.decode(errors='replace')
    phoc_head_scales = dedupe(re.findall(r'-> zwlr_output_head_v1#\d+\.scale\(([0-9.]+)\)', phoc_txt))
    server_wl_scales = dedupe(re.findall(r'-> wl_output#\d+\.scale\((\d+)\)', phoc_txt))
    server_pref_scales = dedupe(re.findall(r'-> wp_fractional_scale_v1#\d+\.preferred_scale\((\d+)\)', phoc_txt))
    server_pref_buf = dedupe(re.findall(r'-> wl_surface#\d+\.preferred_buffer_scale\((\d+)\)', phoc_txt))

    # Client protocol state.
    buffers, surfaces, roles = {}, {}, {}
    serials, order, commits = [], [], []
    serials_by_key = {}
    action_off = {tag: ob for tag, wall, ob, pb in actions}
    action_wall_us = {}
    for tag, wall, ob, pb in actions:
        try:
            h, m, sec = wall.split(':')
            ss, frac = sec.split('.')
            action_wall_us[tag] = us_of(h, m, ss, frac)
        except ValueError:
            pass
    latest_wl_scale = client_wl_scales[0] if client_wl_scales else '-'
    latest_pref_scale = client_pref_scales[0] if client_pref_scales else '-'
    latest_pref_buf = client_pref_buf[0] if client_pref_buf else '-'
    pos = 0
    for raw in osk.splitlines(keepends=True):
        line = raw.decode(errors='replace').rstrip('\n')
        off = pos
        pos += len(raw)
        if not line:
            continue
        t = line_us(line)
        tstr = line[1:16] if line.startswith('[') else '-'
        step = step_at(steps, off, 1)
        if m := re.search(r'wl_output#\d+\.scale\((\d+)\)', line):
            latest_wl_scale = m[1]
        if m := re.search(r'preferred_scale\((\d+)\)', line):
            latest_pref_scale = m[1]
        if m := re.search(r'preferred_buffer_scale\((\d+)\)', line):
            latest_pref_buf = m[1]
        if m := re.search(r'create_buffer\(new id wl_buffer#(\d+), \d+, (\d+), (\d+),', line):
            buffers[m[1]] = (int(m[2]), int(m[3]))
        if m := re.search(r'create_surface\(new id wl_surface#(\d+)', line):
            surfaces[m[1]] = dict(scale=1, current=None, next=None, next_scale=None,
                                  next_buf_id='-', role=None, margin='-', ack_active=None,
                                  cfg_pending=None)
        if m := re.search(r'get_layer_surface\(new id zwlr_layer_surface_v1#(\d+), wl_surface#(\d+), .*"osk"', line):
            rid, sid = m[1], m[2]
            roles[rid] = sid
            surfaces.setdefault(sid, dict(scale=1, current=None, next=None, next_scale=None,
                                          next_buf_id='-', role=None, margin='-', ack_active=None,
                                          cfg_pending=None))
            surfaces[sid]['role'] = rid
        if m := re.search(r'zwlr_layer_surface_v1#(\d+)\.set_margin\(([-0-9]+), ([-0-9]+), ([-0-9]+), ([-0-9]+)\)', line):
            rid = m[1]
            sid = roles.get(rid)
            if sid and sid in surfaces:
                surfaces[sid]['margin'] = ','.join(m.groups()[1:])
        if m := re.search(r'zwlr_layer_surface_v1#(\d+)\.configure\((\d+), (\d+), (\d+)\)', line):
            rid, serial, w, h = m[1], m[2], int(m[3]), int(m[4])
            sid = roles[rid]
            st = surfaces[sid]
            row = dict(run=d.name, arm=arm, fixture=fixture, case=case, sample=sample,
                       step=step, surface=sid, role=rid, serial=serial, cfg_w=w, cfg_h=h,
                       cfg_time=tstr, cfg_off=off,
                       cfg_output_scale_wl=latest_wl_scale,
                       cfg_preferred_scale=latest_pref_scale,
                       cfg_preferred_buffer_scale=latest_pref_buf,
                       before=fmt(st['current'], st['scale']), before_scale=st['scale'],
                       pending_scale=st.get('next_scale') if st.get('next_scale') is not None else '-',
                       margin=st['margin'], ack_time='-', ack_step='-',
                       first_commit_after_cfg='-', first_commit_after_cfg_attach='-',
                       first_commit_after_cfg_eff='-', first_commit_after_cfg_when='-',
                       first_commit_after_ack='-', first_commit_after_ack_attach='-',
                       first_commit_after_ack_eff='-', first_commit_after_ack_class='-',
                       first_matching_attach='-', first_matching_attach_buf='-',
                       phoc_pending='-', phoc_current='-', phoc_end='-', phoc_note='-',
                       commit_class='-')
            serials.append(row)
            order.append(row)
            serials_by_key[(sid, serial)] = row
            st['cfg_pending'] = row
        if m := re.search(r'zwlr_layer_surface_v1#(\d+)\.ack_configure\((\d+)\)', line):
            rid, serial = m[1], m[2]
            sid = roles[rid]
            st = surfaces.get(sid)
            if st is not None:
                row = st['cfg_pending'] if st['cfg_pending'] and st['cfg_pending']['serial'] == serial else serials_by_key.get((sid, serial))
                if row is not None:
                    row['ack_time'] = tstr
                    row['ack_step'] = step
                    st['ack_active'] = row
        m = re.search(r'wl_surface#(\d+)\.(\w+)\((.*)\)', line)
        if m and m[1] in surfaces:
            sid, meth, args = m[1], m[2], m[3]
            st = surfaces[sid]
            if meth == 'set_buffer_scale':
                st['next_scale'] = int(args)
            elif meth == 'attach':
                bid = args.split(',')[0]
                st['next'] = None if bid in ('nil', 'null') else buffers.get(bid.split('#')[1])
                st['next_buf_id'] = bid if bid not in ('nil', 'null') else 'nil'
            elif meth == 'commit' and st['role']:
                attached = 'next' in st
                attach_buf = st.get('next_buf_id', '-') if attached else '-'
                buf = st['current'] = st.pop('next', st['current'])
                ns = st.pop('next_scale', None)
                scale = st['scale'] = st['scale'] if ns is None else ns
                eff = fmt(buf, scale)
                divisible = int(bool(buf and buf[0] % scale == 0 and buf[1] % scale == 0))
                logical = (f'{buf[0] // scale}x{buf[1] // scale}' if buf and divisible
                           else (f'{buf[0] / scale:g}x{buf[1] / scale:g}' if buf else '-'))
                c = dict(run=d.name, arm=arm, fixture=fixture, case=case, sample=sample,
                         step=step, surface=sid, role=st['role'], time=tstr,
                         attach=int(attached), attach_buf=attach_buf,
                         buffer=f'{buf[0]}x{buf[1]}' if buf else '-',
                         buffer_w=buf[0] if buf else '-', buffer_h=buf[1] if buf else '-',
                         buffer_scale=scale, logical=logical, divisible=divisible,
                         effective=eff, output_scale_wl=latest_wl_scale,
                         preferred_scale=latest_pref_scale,
                         preferred_buffer_scale=latest_pref_buf,
                         margin=st['margin'], serial='-', **{'class': '-'},
                         scale_alert=int(bool(buf and not divisible)),
                         phoc_current='-', phoc_end='-', phoc_note='-')
                row = st['ack_active']
                if row is not None:
                    row['first_commit_after_ack'] = tstr
                    row['first_commit_after_ack_attach'] = int(attached)
                    row['first_commit_after_ack_eff'] = eff
                    desired = (row['cfg_w'] * scale, row['cfg_h'] * scale)
                    if buf is None:
                        cls = 'no-image/' + ('attach' if attached else 'no-attach')
                    elif not divisible:
                        cls = 'non-divisible/' + ('attach' if attached else 'no-attach')
                    elif buf == desired:
                        cls = 'correct-image/' + ('attach' if attached else 'no-attach')
                    elif row['before'] != '-' and eff == row['before']:
                        cls = 'stale-image/' + ('attach' if attached else 'no-attach')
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
                    cfgrow['first_commit_after_cfg_when'] = ('after-ack' if cfgrow['ack_time'] != '-' and tstr >= cfgrow['ack_time'] else 'before-ack-or-no-ack')
                if attached and buf:
                    for row in order:
                        if row['surface'] != sid or row['first_matching_attach'] != '-':
                            continue
                        if row['ack_time'] == '-' or tstr < row['ack_time']:
                            continue
                        if buf == (row['cfg_w'] * scale, row['cfg_h'] * scale):
                            row['first_matching_attach'] = tstr
                            row['first_matching_attach_buf'] = fmt(buf, scale)
                commits.append(c)

    # Action-free input span.
    input_strings = []
    if 'input' in action_off:
        end = action_off.get('input-done', len(osk))
        span = osk[action_off['input']:end]
        input_strings = [m.group(1).decode(errors='replace')
                         for m in re.finditer(rb'\.commit_string\("(.*?)"\)', span)]
    input_detail = ','.join(repr(x) for x in input_strings)

    # Phoc transaction state and errors.
    pending = None
    phoc_stats = Counter()
    assert_seen = []
    protocol_texts = []
    for raw in osk.splitlines(keepends=True):
        line = raw.decode(errors='replace').rstrip('\n')
        if m := re.search(r'wl_display#\d+\.error\([^,]+, \d+, "(.*)"\)', line):
            protocol_texts.append(m[1])
            phoc_stats['client_protocol'] += 1
    for raw in phoc.splitlines(keepends=True):
        line = raw.decode(errors='replace').rstrip('\n')
        if m := re.search(r'wl_display#\d+\.error\([^,]+, \d+, "(.*)"\)', line):
            phoc_stats['server_protocol'] += 1
            if m[1] not in protocol_texts:
                protocol_texts.append(m[1])
        if m := re.search(r'new pending serial (\d+)', line):
            new = m[1]
            if pending is not None and pending != new:
                for row in serials:
                    if row['serial'] == pending and row['phoc_end'] == '-':
                        row['phoc_note'] = f'superseded-by-{new}'
            pending = new
            for row in serials:
                if row['serial'] == new and row['phoc_pending'] == '-':
                    row['phoc_pending'] = line[1:16] if line.startswith('[') else '-'
                    break
        if m := re.search(r"layer-surface ack'ed serial (\d+)", line):
            serial = m[1]
            for row in serials:
                if row['serial'] == serial:
                    row['phoc_current'] = 'current'
                    row['phoc_note'] = 'ack-current'
        if m := re.search(r'finished after (\d+)ms', line):
            if pending is not None:
                for row in serials:
                    if row['serial'] == pending and row['phoc_end'] == '-':
                        row['phoc_end'] = m[1] + 'ms'
        if 'Timeout (3000ms)' in line:
            phoc_stats['timeouts'] += 1
            if pending is not None:
                for row in serials:
                    if row['serial'] == pending and row['phoc_end'] == '-':
                        row['phoc_end'] = 'timeout'
        if m := re.search(r"assertion '([^']+)' failed", line):
            phoc_stats['assertions'] += 1
            assert_seen.append(m[1])
            if pending is not None:
                for row in serials:
                    if row['serial'] == pending:
                        if row['phoc_end'] == '-':
                            row['phoc_end'] = 'assert'
                        row['phoc_note'] = (row['phoc_note'] + ';assert' if row['phoc_note'] != '-' else 'assert')

    # Copy Phoc state onto each attributed commit.
    for c in commits:
        if c['serial'] != '-':
            row = next((r for r in serials if r['serial'] == c['serial'] and r['surface'] == c['surface']), None)
            if row is not None:
                c['phoc_current'] = row['phoc_current']
                c['phoc_end'] = row['phoc_end']
                c['phoc_note'] = row['phoc_note']

    # Actual interleaving classification from log byte offsets.
    trig_off = action_off.get('trigger')
    remap_off = action_off.get('remap')
    group, first_attach_off, remap_get_off = 'stable-control', None, None
    scale_cfg_off, scale_cfg_serial = None, '-'
    target_wl = TARGET_WL_SCALE.get(fixture, (None, None))[1]
    if case != f'x{fixture}-vis':
        role_infos = []
        pos = 0
        for raw in osk.splitlines(keepends=True):
            off = pos
            pos += len(raw)
            line = raw.decode(errors='replace').rstrip('\n')
            if m := re.search(r'get_layer_surface\(new id zwlr_layer_surface_v1#(\d+), wl_surface#(\d+), .*"osk"', line):
                role_infos.append((m[1], m[2], off))
        if remap_off is not None:
            after = [(r, sid, off) for r, sid, off in role_infos if off >= remap_off]
            if after:
                new_role, new_sid, remap_get_off = after[0]
                pos = 0
                for raw in osk.splitlines(keepends=True):
                    off = pos
                    pos += len(raw)
                    line = raw.decode(errors='replace').rstrip('\n')
                    if first_attach_off is None and off >= remap_get_off:
                        if re.search(rf'wl_surface#{new_sid}\.attach\(wl_buffer#', line):
                            first_attach_off = off
        if trig_off is not None:
            for row in serials:
                if (row['cfg_off'] >= trig_off and row['cfg_output_scale_wl'] == target_wl
                        and row['role'] == (new_role if remap_get_off is not None else row['role'])):
                    scale_cfg_off = row['cfg_off']
                    scale_cfg_serial = row['serial']
                    break
            if scale_cfg_off is None:
                for row in serials:
                    if row['cfg_off'] >= trig_off and row['cfg_output_scale_wl'] == target_wl:
                        scale_cfg_off = row['cfg_off']
                        scale_cfg_serial = row['serial']
                        break
            if scale_cfg_off is None:
                for row in serials:
                    if row['cfg_off'] >= trig_off:
                        scale_cfg_off = row['cfg_off']
                        scale_cfg_serial = row['serial']
                        break
        if trig_off is None:
            group = 'no-trigger'
        elif first_attach_off is not None and scale_cfg_off is not None and scale_cfg_off < first_attach_off:
            group = 'remap-scalecfg-before-first-attach'
        elif first_attach_off is not None and trig_off < first_attach_off:
            group = 'remap-trigger-before-attach-scalecfg-after'
        elif first_attach_off is not None:
            group = 'remap-scalecfg-after-first-attach'
        else:
            group = 'remap-no-first-attach'
    else:
        if trig_off is not None:
            for row in serials:
                if row['cfg_off'] >= trig_off and row['cfg_output_scale_wl'] == target_wl:
                    scale_cfg_off = row['cfg_off']
                    scale_cfg_serial = row['serial']
                    break
            if scale_cfg_off is None:
                for row in serials:
                    if row['cfg_off'] >= trig_off:
                        scale_cfg_off = row['cfg_off']
                        scale_cfg_serial = row['serial']
                        break

    valid = int(trig_off is not None and scale_cfg_off is not None and
                near(target_readback, target_scale) and sequence_ok)
    remap_stable_gap_ms = '-'
    if remap_off is not None and trig_off is not None and remap_get_off is not None:
        remap_log_us = last_us = None
        pos = 0
        for raw in osk.splitlines(keepends=True):
            off = pos
            pos += len(raw)
            line = raw.decode(errors='replace').rstrip('\n')
            tu = line_us(line)
            if off == remap_get_off:
                remap_log_us = tu
            if off < trig_off and tu is not None:
                last_us = tu
        if remap_log_us is not None and last_us is not None and 'remap' in action_wall_us and 'trigger' in action_wall_us:
            offset = action_wall_us['remap'] - remap_log_us
            trig_log = action_wall_us['trigger'] - offset
            remap_stable_gap_ms = round((trig_log - last_us) / 1000.0, 3)

    protocol_error = int(bool(protocol_texts))
    disconnect = int(osk_rc != 0 or protocol_error or b'Error 71' in osk or b'Protocol error' in osk)
    for c in commits:
        c['protocol_error'] = protocol_error
        c['protocol_error_text'] = ';'.join(dict.fromkeys(protocol_texts)) or '-'
        c['disconnect'] = disconnect
        c['timeouts'] = phoc_stats['timeouts']
        c['assertions'] = phoc_stats['assertions']
        c['assertion_text'] = ';'.join(assert_seen) or '-'
        c['input_strings'] = input_detail or '-'
        c['input_ok'] = int(bool(input_strings))
    run = dict(run=d.name, arm=arm, fixture=fixture, case=case, sample=sample,
               run_rc=run_rc, osk_rc=osk_rc, client_rc=osk_rc, disconnect=disconnect,
               protocol_error=protocol_error,
               protocol_total=phoc_stats['client_protocol'] + phoc_stats['server_protocol'],
               protocol_error_text=';'.join(dict.fromkeys(protocol_texts)) or '-',
               timeouts=phoc_stats['timeouts'], assertions=phoc_stats['assertions'],
               assertion_text=';'.join(assert_seen) or '-',
               input_strings=input_detail or '-', input_ok=int(bool(input_strings)),
               valid_overlap=valid, actual_group=group,
               trigger_osk_off=trig_off if trig_off is not None else '-',
               remap_osk_off=remap_off if remap_off is not None else '-',
               remap_get_osk_off=remap_get_off if remap_get_off is not None else '-',
               first_attach_osk_off=first_attach_off if first_attach_off is not None else '-',
               scalecfg_osk_off=scale_cfg_off if scale_cfg_off is not None else '-',
               scalecfg_serial=scale_cfg_serial,
               remap_log_gap_ms=remap_stable_gap_ms,
               start_readback=readbacks[0] if readbacks else '-',
               target_readback=target_readback, back_readback=back_readback,
               readbacks=';'.join(readbacks) or '-',
               sequence_ok=sequence_ok,
               phoc_head_scales=';'.join(phoc_head_scales) or '-',
               client_wl_scales=';'.join(client_wl_scales) or '-',
               client_pref_scales=';'.join(client_pref_scales) or '-',
               client_pref_buf_scales=';'.join(client_pref_buf) or '-',
               server_wl_scales=';'.join(server_wl_scales) or '-',
               server_pref_scales=';'.join(server_pref_scales) or '-',
               server_pref_buf_scales=';'.join(server_pref_buf) or '-')
    return run, serials, commits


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
    cfields = ['run', 'arm', 'fixture', 'case', 'sample', 'step', 'surface', 'role', 'time',
               'attach', 'attach_buf', 'buffer', 'buffer_w', 'buffer_h', 'buffer_scale',
               'logical', 'divisible', 'effective', 'output_scale_wl', 'preferred_scale',
               'preferred_buffer_scale', 'margin', 'serial', 'class', 'scale_alert',
               'phoc_current', 'phoc_end', 'phoc_note', 'protocol_error',
               'protocol_error_text', 'disconnect', 'timeouts', 'assertions',
               'assertion_text', 'input_strings', 'input_ok']
    write_tsv(args.out / 'commits.tsv', commits, fields=cfields)
    # Aggregate per fixture/case/arm.
    summary = []
    keys = sorted({(r['fixture'], r['case'], r['arm']) for r in runs})
    for fixture, case, arm in keys:
        rr = [r for r in runs if r['fixture'] == fixture and r['case'] == case and r['arm'] == arm]
        cc = [c for c in commits if c['fixture'] == fixture and c['case'] == case and c['arm'] == arm]
        groups = Counter(r['actual_group'] for r in rr)
        summary.append(dict(
            fixture=fixture, case=case, arm=arm, samples=len(rr),
            valid_overlaps=sum(r['valid_overlap'] for r in rr),
            sequence_ok=sum(r['sequence_ok'] for r in rr),
            rc_nonzero=sum(r['run_rc'] != 0 or r['osk_rc'] != 0 for r in rr),
            disconnects=sum(r['disconnect'] for r in rr),
            protocol_error_runs=sum(r['protocol_error'] for r in rr),
            timeouts=sum(r['timeouts'] for r in rr),
            assertions=sum(r['assertions'] for r in rr),
            input_ok=f"{sum(r['input_ok'] for r in rr)}/{len(rr)}",
            actual_groups=';'.join(f'{k}:{v}' for k, v in sorted(groups.items())),
            target_readbacks=','.join(r['target_readback'] for r in rr),
            back_readbacks=','.join(r['back_readback'] for r in rr),
            buffer_scales=';'.join(sorted({str(c['buffer_scale']) for c in cc if c['buffer_scale'] != '-'})),
            nondivisible_commits=sum(c['scale_alert'] for c in cc),
            nondivisible_samples=','.join(sorted({c['sample'] for c in cc if c['scale_alert']})) or '-',
            protocol_texts=';'.join(sorted({r['protocol_error_text'] for r in rr if r['protocol_error_text'] != '-'})) or '-',
        ))
    write_tsv(args.out / 'summary.tsv', summary)
    print(f'runs={len(runs)} serials={len(serials)} commits={len(commits)}')
    return int(any(r['run_rc'] or r['osk_rc'] or r['protocol_error'] for r in runs))


if __name__ == '__main__':
    sys.exit(main())
