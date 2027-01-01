#!/usr/bin/env python3
"""Summarize occ-offscreen.py probe runs: inner layer vs outer window frames."""
import argparse
import csv
import importlib.util
import re
from pathlib import Path


def load_occ():
    p = Path(__file__).with_name('occ-analyse.py')
    spec = importlib.util.spec_from_file_location('occ_analyse', p)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('raw', type=Path)
    ap.add_argument('out', type=Path)
    args = ap.parse_args()
    oa = load_occ()
    rows = []
    for d in sorted(args.raw.iterdir()):
        if not d.is_dir() or not (d / 'probe.log').exists():
            continue
        txt = (d / 'probe.log').read_text(errors='replace')
        summary = re.search(r'PROBE summary margin=(-?\d+) configured=(\d+) closed=(\d+) '
                            r'first_done_ms=(-?\d+) second_done_ms=(-?\d+)', txt)
        osk_sids = {int(m[2]) for m in re.finditer(
            r'get_layer_surface\(new id zwlr_layer_surface_v1#(\d+), wl_surface#(\d+), .*"occprobe"', txt)}
        inner = oa.parse_frames(d / 'phoc.log', 'server', osk_sids)
        outer_sid = oa.inner_surface_parent(d / 'parent.log')
        outer = oa.parse_frames(d / 'parent.log', 'server', {outer_sid} if outer_sid else set())
        row = dict(run=d.name,
                   margin=summary[1], configured=summary[2], closed=summary[3],
                   probe_first_done_ms=summary[4], probe_second_done_ms=summary[5],
                   probe_surface=','.join(map(str, sorted(osk_sids))) or '-',
                   inner_reqs=len(inner),
                   inner_dones=sum(r['done'] is not None for r in inner),
                   inner_pending=','.join(str(r['callback']) for r in inner if r['done'] is None) or '-',
                   outer_surface=outer_sid if outer_sid is not None else '-',
                   outer_window_reqs=len(outer),
                   outer_window_dones=sum(r['done'] is not None for r in outer),
                   outer_max_ms=max([(r['done'] - r['req']) % 86400000000 // 1000
                                     for r in outer if r['done'] is not None] or [0]))
        rows.append(row)
    args.out.mkdir(parents=True, exist_ok=True)
    with (args.out / 'occ-offscreen.tsv').open('w') as f:
        w = csv.DictWriter(f, list(rows[0]), delimiter='\t', lineterminator='\n')
        w.writeheader()
        w.writerows(rows)
    print(f'probe_runs={len(rows)} -> {args.out / "occ-offscreen.tsv"}')


if __name__ == '__main__':
    main()
