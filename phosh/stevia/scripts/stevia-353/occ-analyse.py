#!/usr/bin/env python3
"""Correlate both nested Wayland layers' frame callbacks with occlusion actions.

Reads one run.py result directory per arm/case.  Log timestamps from
WAYLAND_DEBUG/Phoc are UTC; actions.tsv uses local wall time, so action
times are converted to UTC before interval comparison.
"""
import argparse
import csv
import datetime
import re
import sys
from pathlib import Path

LINE = re.compile(r'^\[(\d\d):(\d\d):(\d\d)\.(\d{6})\]')
F_REQ = re.compile(r'wl_surface#(\d+)\.frame\(new id wl_callback#(\d+)\)')
F_DONE = re.compile(r'wl_callback#(\d+)\.done\(')
COMMIT = re.compile(r'wl_surface#(\d+)\.commit\(')
GET_XDG = re.compile(r'get_xdg_surface\(new id xdg_surface#(\d+), wl_surface#(\d+)\)')
GET_TOP = re.compile(r'xdg_surface#(\d+)\.get_toplevel\(new id xdg_toplevel#(\d+)\)')
SET_TITLE = re.compile(r'xdg_toplevel#(\d+)\.set_title\("([^"]*)"\)')
LAYER = re.compile(r'get_layer_surface\(new id zwlr_layer_surface_v1#(\d+), wl_surface#(\d+), .*"osk"')


def ts_us(line):
    m = LINE.match(line)
    if m:
        h, mi, s, fr = m.groups()
    else:
        m = re.search(r'\b(\d\d):(\d\d):(\d\d)\.(\d{3,6}):', line)
        if not m:
            return None
        h, mi, s, fr = m.groups()
    us = int(fr) * (10 ** (6 - len(fr)))
    return ((int(h) * 60 + int(mi)) * 60 + int(s)) * 1000000 + us


def fmt_us(us):
    if us is None:
        return '-'
    us %= 86400000000
    h, rem = divmod(us, 3600000000)
    mi, rem = divmod(rem, 60000000)
    s, us = divmod(rem, 1000000)
    return f'{h:02d}:{mi:02d}:{s:02d}.{us:06d}'


def local_offset_us():
    off = datetime.datetime.now().astimezone().utcoffset()
    return int(off.total_seconds() * 1000000) if off else 0


def read_actions(path, offset):
    rows = []
    if not path.exists():
        return rows
    with path.open() as f:
        for line in f:
            cols = line.rstrip('\n').split('\t')
            if cols[0] == 'tag':
                continue
            t = cols[1]
            m = re.match(r'(\d\d):(\d\d):(\d\d)\.(\d{6})$', t)
            if not m:
                continue
            h, mi, s, us = map(int, m.groups())
            local = ((h * 60 + mi) * 60 + s) * 1000000 + us
            rows.append(dict(tag=cols[0], local_us=local,
                             utc_us=(local - offset) % 86400000000,
                             osk=int(cols[2]), phoc=int(cols[3]),
                             parent=int(cols[4]) if len(cols) > 4 else -1))
    return rows


def parse_frames(path, mode, surfaces):
    """mode='server' for Phoc logs, 'client' for OSK. surfaces=None means all."""
    recs = []
    pending = {}
    if not path.exists():
        return recs
    for line in path.read_text(errors='replace').splitlines():
        t = ts_us(line)
        if t is None:
            continue
        is_event = ' -> ' in line
        if mode == 'server':
            if not is_event:
                m = F_REQ.search(line)
                if m and (surfaces is None or int(m[1]) in surfaces):
                    sid, cid = int(m[1]), int(m[2])
                    if cid in pending:
                        pending[cid]['done'] = None
                        recs.append(pending.pop(cid))
                    pending[cid] = dict(surface=sid, callback=cid, req=t, done=None)
            else:
                m = F_DONE.search(line)
                if m:
                    cid = int(m[1])
                    if cid in pending:
                        r = pending.pop(cid)
                        r['done'] = t
                        recs.append(r)
        else:
            if is_event:
                m = F_REQ.search(line)
                if m and (surfaces is None or int(m[1]) in surfaces):
                    sid, cid = int(m[1]), int(m[2])
                    if cid in pending:
                        pending[cid]['done'] = None
                        recs.append(pending.pop(cid))
                    pending[cid] = dict(surface=sid, callback=cid, req=t, done=None)
            else:
                m = F_DONE.search(line)
                if m:
                    cid = int(m[1])
                    if cid in pending:
                        r = pending.pop(cid)
                        r['done'] = t
                        recs.append(r)
    recs.extend(pending.values())
    return recs


def parse_commits(path, surfaces):
    out = []
    if not path.exists():
        return out
    for line in path.read_text(errors='replace').splitlines():
        t = ts_us(line)
        if t is None or ' -> ' not in line:
            continue
        m = COMMIT.search(line)
        if m and (surfaces is None or int(m[1]) in surfaces):
            out.append(t)
    return sorted(out)


def inner_surface_osk(path):
    if not path.exists():
        return set()
    return {int(m[2]) for m in LAYER.finditer(path.read_text(errors='replace'))}


def inner_surface_parent(path):
    if not path.exists():
        return None
    txt = path.read_text(errors='replace')
    xdg_to_surface = {int(a): int(b) for a, b in GET_XDG.findall(txt)}
    top_to_xdg = {int(b): int(a) for a, b in GET_TOP.findall(txt)}
    top_title = {}
    for line in txt.splitlines():
        m = SET_TITLE.search(line)
        if m:
            top_title[int(m[1])] = m[2]
    for top, title in top_title.items():
        if title.startswith('wlroots - WL'):
            xdg = top_to_xdg.get(top)
            if xdg is not None:
                return xdg_to_surface.get(xdg)
    return None


def count_pat(path, pat):
    if not path.exists():
        return 0, []
    hits = []
    for line in path.read_text(errors='replace').splitlines():
        if pat in line:
            hits.append((ts_us(line), line.strip()))
    return len(hits), hits


def first_after(times, t):
    vals = sorted(x for x in times if x is not None and x >= t)
    return vals[0] if vals else None


def analyse_run(d, offset):
    name = d.name
    arm, case = name.split('-', 1)
    actions = read_actions(d / 'actions.tsv', offset)
    amap = {r['tag']: r for r in actions}
    osk_sids = inner_surface_osk(d / 'osk.log')
    outer_sid = inner_surface_parent(d / 'parent.log')
    outer = parse_frames(d / 'parent.log', 'server', {outer_sid} if outer_sid else set())
    inner_c = parse_frames(d / 'osk.log', 'client', osk_sids)
    inner_s = parse_frames(d / 'phoc.log', 'server', osk_sids)
    commits = parse_commits(d / 'osk.log', osk_sids)
    timeouts_i, thits_i = count_pat(d / 'phoc.log', 'Timeout (3000ms)')
    asserts_i, ahits_i = count_pat(d / 'phoc.log', 'assertion ')
    timeouts_o, thits_o = count_pat(d / 'parent.log', 'Timeout (3000ms)')
    asserts_o, ahits_o = count_pat(d / 'parent.log', 'assertion ')

    start = amap.get('start', {}).get('utc_us')
    uncover = amap.get('uncover', {}).get('utc_us')
    trigger = amap.get('trigger', {}).get('utc_us')
    cover = amap.get('cover', {}).get('utc_us')
    stop = amap.get('stop', {}).get('utc_us')
    occl_start = 0 if case.startswith('occ-start-cover') else cover

    def lat(r):
        return None if r['done'] is None else (r['done'] - r['req']) % 86400000000

    def summarize(recs, pre):
        out = {}
        for r in recs:
            ms = lat(r)
            key = f'{pre}_{r["callback"]}'
            out[key] = ms
        return out

    # Pending callbacks crossing an occluded interval or the recovery action.
    def crossing(recs, a, b):
        rows = []
        for r in recs:
            if a is None or b is None:
                continue
            if r['req'] is not None and a <= r['req'] <= b and (r['done'] is None or r['done'] >= b):
                rows.append(r)
        return rows

    outer_cross = crossing(outer, occl_start, uncover) if uncover is not None else []
    inner_cross = crossing(inner_c, occl_start, uncover) if uncover is not None else []

    outer_uncover_done = None
    inner_uncover_done = None
    outer_uncover_rec = None
    inner_uncover_rec = None
    if uncover is not None:
        cand = [r for r in outer if r['done'] is not None and r['req'] is not None and r['req'] <= uncover <= r['done']]
        if cand:
            outer_uncover_rec = min(cand, key=lambda r: r['done'])
            outer_uncover_done = outer_uncover_rec['done']
        cand = [r for r in inner_c if r['done'] is not None and r['req'] is not None and r['req'] <= uncover <= r['done']]
        if cand:
            inner_uncover_rec = min(cand, key=lambda r: r['done'])
            inner_uncover_done = inner_uncover_rec['done']
    first_commit = first_after(commits, uncover) if uncover is not None else None

    # Largest outer/inner frame latency in the run.
    def max_lat(recs):
        vals = [lat(r) // 1000 for r in recs if lat(r) is not None]
        return max(vals) if vals else None

    row = dict(run=name, arm=arm, case=case,
               outer_surface=outer_sid if outer_sid is not None else '-',
               osk_surfaces=','.join(map(str, sorted(osk_sids))) or '-',
               cover=fmt_us(cover), trigger=fmt_us(trigger),
               rotate_ack=fmt_us(amap.get('rotate-ack', {}).get('utc_us')),
               second_ack=fmt_us(amap.get('second-ack', {}).get('utc_us')),
               uncover=fmt_us(uncover),
               outer_reqs=len(outer), outer_dones=sum(r['done'] is not None for r in outer),
               inner_client_reqs=len(inner_c), inner_client_dones=sum(r['done'] is not None for r in inner_c),
               inner_server_reqs=len(inner_s), inner_server_dones=sum(r['done'] is not None for r in inner_s),
               outer_max_ms=max_lat(outer), inner_max_ms=max_lat(inner_c),
               outer_cross=','.join(f"{r['callback']}:{fmt_us(r['req'])}->{fmt_us(r['done'])}" for r in outer_cross) or '-',
               inner_cross=','.join(f"{r['callback']}:{fmt_us(r['req'])}->{fmt_us(r['done'])}" for r in inner_cross) or '-',
               outer_uncover_done=fmt_us(outer_uncover_done),
               outer_done_after_uncover_ms=None if outer_uncover_done is None else (outer_uncover_done - uncover) % 86400000000 // 1000,
               inner_uncover_done=fmt_us(inner_uncover_done),
               inner_done_after_uncover_ms=None if inner_uncover_done is None else (inner_uncover_done - uncover) % 86400000000 // 1000,
               uncover_to_commit_ms=None if first_commit is None else (first_commit - uncover) % 86400000000 // 1000,
               timeouts_inner=timeouts_i, assertions_inner=asserts_i,
               timeouts_outer=timeouts_o, assertions_outer=asserts_o,
               timeout_times=';'.join(fmt_us(t) for t, _ in thits_i + thits_o) or '-',
               entered_target=('YES' if (uncover is not None and outer_cross and
                                         (outer_uncover_rec is not None or outer_cross[0]['done'] is None))
                               else ('NO' if uncover is not None else 'n/a')))
    frames = []
    for layer, recs in [('outer', outer), ('inner-client', inner_c), ('inner-server', inner_s)]:
        for r in recs:
            frames.append(dict(run=name, layer=layer, surface=r['surface'],
                               callback=r['callback'], req=fmt_us(r['req']),
                               req_us=r['req'], done=fmt_us(r['done']),
                               done_us=r['done'],
                               latency_ms=None if lat(r) is None else lat(r) // 1000,
                               req_after_action=next((a['tag'] for a in reversed(actions)
                                                      if a['utc_us'] <= r['req']), '-'),
                               done_after_action=next((a['tag'] for a in reversed(actions)
                                                       if r['done'] is not None and a['utc_us'] <= r['done']), '-')))
    return row, frames


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('raw', type=Path)
    ap.add_argument('out', type=Path)
    args = ap.parse_args()
    offset = local_offset_us()
    runs, frames = [], []
    for d in sorted(args.raw.iterdir()):
        if not d.is_dir() or not (d / 'actions.tsv').exists():
            continue
        row, fr = analyse_run(d, offset)
        runs.append(row)
        frames.extend(fr)
    args.out.mkdir(parents=True, exist_ok=True)
    for fn, rows in [('occ-runs.tsv', runs), ('occ-frames.tsv', frames)]:
        with (args.out / fn).open('w') as f:
            w = csv.DictWriter(f, list(rows[0]), delimiter='\t', lineterminator='\n')
            w.writeheader()
            w.writerows(rows)
    print(f'runs={len(runs)} frames={len(frames)} -> {args.out}')


if __name__ == '__main__':
    main()
