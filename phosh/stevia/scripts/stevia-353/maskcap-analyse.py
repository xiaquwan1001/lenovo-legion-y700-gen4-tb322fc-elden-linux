#!/usr/bin/env python3
"""Analyse stevia-353 capture-mode raw device data (host only, no device access).

Raw layout: DATA/<arm>-<off|on><N>-run/{actions.tsv,phoc.log,cpu,capture/...}
Classifies each synthetic-output frame by its 64x48 luminance fingerprint against
stable target fingerprints (taken from C capture-on rounds) and reports action ->
shield black -> fade -> target / stable correct frame timing.
"""
import argparse, csv, os, statistics, sys
from collections import Counter, defaultdict
from pathlib import Path
import numpy as np

FP_W, FP_H = 64, 48
ORI = {'normal': 0, '90': 1, '180': 2, '270': 3}
NAME = {v: k for k, v in ORI.items()}

def parse_meta(run_dir):
    meta = {}
    for line in (run_dir / 'capture' / 'capture-meta.tsv').read_text().splitlines():
        if '=' in line:
            k, v = line.split('=', 1); meta[k] = v
    return meta

def load_run(run_dir):
    cap = run_dir / 'capture'
    has_cap = (cap / 'frames.tsv').is_file()
    rows = []
    if has_cap:
        for line in (cap / 'frames.tsv').read_text().splitlines():
            if line.startswith('FAILED') or line.startswith('idx\t'):
                continue
            p = line.split('\t')
            rows.append(dict(idx=int(p[0]), t_req=float(p[1]), t_ready=float(p[2]),
                             t_present=float(p[3]), w=int(p[4]), h=int(p[5]),
                             fmt=p[6], mean=float(p[7]), blackfrac=float(p[8]),
                             sha=p[9], roi=p[10], transform=int(p[11])))
        fp = np.fromfile(cap / 'frames-roi.bin', dtype=np.uint8)
        n = len(rows)
        if fp.size != n * FP_W * FP_H:
            raise SystemExit(f'{run_dir}: fingerprint size {fp.size} != {n}*{FP_W*FP_H}')
        fp = fp.reshape(n, FP_H, FP_W).astype(np.float64)
        meta = parse_meta(run_dir)
    else:
        fp = np.empty((0, FP_H, FP_W), dtype=np.float64)
        meta = {}
    raw_acts = []
    for x in csv.DictReader((run_dir / 'actions.tsv').open(), delimiter='\t'):
        raw_acts.append(dict(step=x['step'], raw_t0=float(x['start']), raw_end=float(x['end']),
                             actual=x['actual'], scale=x['scale'], rc=int(x['rc'])))
    cpu = (run_dir / 'cpu').read_text().split()
    runs = dict(opened=float(cpu[0]), t_end=float(cpu[1]),
                cpu_start_ns=int(cpu[2]), cpu_end_ns=int(cpu[3]))
    phoc_events = []
    scale_events = []
    for line in (run_dir / 'phoc.log').read_text().splitlines():
        if 'Timeout (3000ms)' in line:
            t = float(line.split(']')[0].lstrip('[ '))
            phoc_events.append(('timeout', t))
        elif 'phoc_layout_transaction_notify_layer_configured: assertion' in line:
            t = float(line.split(']')[0].lstrip('[ '))
            phoc_events.append(('assertion', t))
        elif 'Adjusting output scale' in line:
            t = float(line.split(']')[0].lstrip('[ '))
            # two lines per transform commit; keep unique timestamps
            if not scale_events or abs(t - scale_events[-1]) > 1e-4:
                scale_events.append(t)
    if 't_start_mono' in meta:
        offset = float(meta['t_start_mono']) - float(meta['t_start_uptime'])
    else:
        diffs = []
        for a in raw_acts:
            nxt = [t for t in scale_events if a['raw_t0'] <= t <= a['raw_t0'] + 0.3]
            if nxt:
                diffs.append(nxt[0] - a['raw_t0'])
        offset = statistics.median(diffs) if diffs else 0.0
    acts = [dict(step=a['step'], t0=a['raw_t0'] + offset, t_end=a['raw_end'] + offset,
                 actual=a['actual'], scale=a['scale'], rc=a['rc']) for a in raw_acts]
    failed = (sum(1 for l in (cap / 'frames.tsv').read_text().splitlines() if l.startswith('FAILED'))
              if has_cap else 0)
    return dict(rows=rows, fp=fp, meta=meta, offset=offset, acts=acts, cpu=runs,
                phoc_events=phoc_events, failed=failed, has_cap=has_cap)


def corr(a, b):
    a = a.ravel(); b = b.ravel()
    if a.std() == 0 or b.std() == 0:
        return 0.0
    return float(np.corrcoef(a, b)[0, 1])

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('raw_data', type=Path)
    ap.add_argument('out_dir', type=Path)
    args = ap.parse_args()
    raw = args.raw_data.resolve(); out = args.out_dir.resolve()
    out.mkdir(parents=True, exist_ok=True)
    run_dirs = sorted([p for p in raw.glob('*-run') if p.is_dir()])
    runs = {}
    for p in run_dirs:
        name = p.name[:-4]
        if ('-on' in name or '-off' in name):
            runs[name] = load_run(p)
    if not runs:
        raise SystemExit('no capture runs found')
    # Canonical stable fingerprint per orientation, derived from C capture-on rounds.
    ref_candidates = defaultdict(list)
    for name, d in runs.items():
        arm, part = name.split('-')[0], name.split('-')[1]
        mode = part[:2]
        # take last non-mask frame of each step (target orientation) in C capture-on
        if arm != 'C' or not mode.startswith('on'):
            continue
        for i, a in enumerate(d['acts']):
            t1 = d['acts'][i + 1]['t0'] if i + 1 < len(d['acts']) else a['t_end'] + 4.0
            cand = [r for r in d['rows'] if a['t0'] <= r['t_ready'] <= t1 and r['blackfrac'] < 0.2]
            if not cand:
                continue
            r = cand[-1]
            ref_candidates[ORI[a['actual']]].append((name, a['step'], r, d['fp'][r['idx']]))
    refs = {}
    ref_info = []
    for t in sorted(ref_candidates):
        vals = ref_candidates[t]
        # require all candidates agree by sha256 fingerprint
        shas = Counter(v[2]['sha'] for v in vals)
        sha, cnt = shas.most_common(1)[0]
        if cnt != len(vals):
            raise SystemExit(f'reference mismatch for {NAME[t]}: {shas}')
        arr = vals[0][3]
        refs[t] = arr
        ref_info.append((t, NAME[t], sha, float(arr.mean()),
                         ','.join(f'{v[0]}:{v[1]}' for v in vals)))
    with (out / 'refs.tsv').open('w', newline='') as f:
        w = csv.writer(f, delimiter='\t')
        w.writerow(['orientation', 'transform', 'stable_fp_sha256', 'fp_mean', 'sources'])
        for t, nm, sha, mean, src in ref_info:
            w.writerow([nm, t, sha, f'{mean:.3f}', src])
    for t in range(4):
        if t not in refs:
            raise SystemExit(f'missing reference for transform {t}')

    all_frames = []
    steps_rows = []
    runs_rows = []
    events_rows = []
    for name in sorted(runs, key=lambda n: run_dirs.index(raw / (n + '-run'))):
        d = runs[name]
        parts = name.split('-'); arm = parts[0]; capture = parts[1].startswith('on')
        sample = parts[1][3:] if parts[1].startswith('off') else parts[1][2:]
        # assign frames to steps by [t0, next_t0), last step through +4.0s
        step_windows = []
        for i, a in enumerate(d['acts']):
            t1 = d['acts'][i + 1]['t0'] if i + 1 < len(d['acts']) else a['t_end'] + 4.0
            src = 'normal' if i == 0 else d['acts'][i - 1]['actual']
            step_windows.append((i, a, t1, ORI[src], ORI[a['actual']]))
        frame_cls = {}
        for r in d['rows']:
            f = d['fp'][r['idx']]
            if r['blackfrac'] >= 0.999 or f.mean() < 0.5:
                cls = 'mask'; best = None; cors = {}; ratios = {}; alpha = 1.0
            else:
                cors = {t: corr(f, refs[t]) for t in refs}
                ratios = {t: float(f.mean() / refs[t].mean()) for t in refs}
                best = max(cors, key=cors.get)
                alpha = 1.0 - ratios[best]
                if r['sha'] == next(row[2] for row in ref_info if row[0] == best):
                    cls = 'target'
                elif cors[best] >= 0.90 and ratios[best] <= 1.05:
                    cls = 'fade'
                elif cors[best] >= 0.60 and ratios[best] <= 1.05:
                    cls = 'fade-low'
                else:
                    cls = 'other'
            frame_cls[r['idx']] = (cls, best, cors, ratios, alpha)
        for i, a, t1, src, tgt in step_windows:
            if not d['has_cap']:
                ev_to = sum(1 for k, t in d['phoc_events'] if k == 'timeout' and a['t0'] <= t < t1)
                ev_as = sum(1 for k, t in d['phoc_events'] if k == 'assertion' and a['t0'] <= t < t1)
                steps_rows.append(dict(
                    run=name, arm=arm, capture=0, sample=sample, step=i,
                    label=a['step'], source=NAME[src], target=NAME[tgt], action_t0=round(a['t0'], 6),
                    frames='', failed='', has_mask='', mask_frames='',
                    action_to_mask_up='', action_to_first_content='', action_to_mask_cleared='',
                    action_to_first_exact='', action_to_first_stable='',
                    first_exact_present='', first_stable_present='',
                    wrong_orientation_frames='', missed='',
                    timeouts_in_step=ev_to, assertions_in_step=ev_as,
                    target_sha=next(row[2] for row in ref_info if row[0] == tgt),
                ))
                continue
            fr = [r for r in d['rows'] if a['t0'] <= r['t_ready'] < t1]
            ev_to = sum(1 for k, t in d['phoc_events'] if k == 'timeout' and a['t0'] <= t < t1)
            ev_as = sum(1 for k, t in d['phoc_events'] if k == 'assertion' and a['t0'] <= t < t1)
            # classify relative to this step's source/target
            mask_fr = [r for r in fr if frame_cls[r['idx']][0] == 'mask']
            nonmask = [r for r in fr if frame_cls[r['idx']][0] != 'mask']
            target_rows = [r for r in fr if frame_cls[r['idx']][0] == 'target'
                           and frame_cls[r['idx']][1] == tgt]
            exact = [r for r in target_rows if r['sha'] == next(row[2] for row in ref_info if row[0] == tgt)]
            first_exact = exact[0] if exact else None
            # first stable correct = first exact target frame such that all later non-mask frames
            # in the step are exact target (allow no frame gap)
            stable = None
            if exact:
                first_idx = min(r['idx'] for r in exact)
                later = [r for r in fr if r['idx'] >= first_idx and frame_cls[r['idx']][0] != 'mask']
                if all(r['sha'] == first_exact['sha'] for r in later):
                    stable = first_exact
                else:
                    # scan from the end backwards to find run start of exact sha
                    run_start = None
                    for r in reversed(fr):
                        if r['sha'] == first_exact['sha']:
                            run_start = r
                        elif frame_cls[r['idx']][0] != 'mask':
                            break
                    stable = run_start
            # wrong orientation: visible frame matching any non-target reference strongly
            wrong = []
            for r in fr:
                cls, best, cors, ratios, alpha = frame_cls[r['idx']]
                if cls == 'mask':
                    continue
                if best is not None and best != tgt and cors.get(best, 0) >= 0.95 and ratios.get(best, 0) <= 1.05:
                    wrong.append(r)
            # shield alpha cleared: first non-mask frame at >=95% of target mean (and target orientation corr>=0.9)
            cleared = None
            for r in nonmask:
                cls, best, cors, ratios, alpha = frame_cls[r['idx']]
                if best == tgt and cors.get(tgt, 0) >= 0.9 and ratios.get(tgt, 1) >= 0.95:
                    cleared = r; break
            # first visible target content (corr >=0.6 after last black mask)
            last_black = max([r['idx'] for r in mask_fr]) if mask_fr else None
            first_content = None
            for r in nonmask:
                if last_black is not None and r['idx'] <= last_black:
                    continue
                cls, best, cors, ratios, alpha = frame_cls[r['idx']]
                if best == tgt and cors.get(tgt, 0) >= 0.60 and ratios.get(tgt, 1) <= 1.05:
                    first_content = r; break
            def rel(r):
                return None if r is None else round(r['t_ready'] - a['t0'], 6)
            def rel_present(r):
                return None if r is None or r['t_present'] < 0 else round(r['t_present'] - a['t0'], 6)
            steps_rows.append(dict(
                run=name, arm=arm, capture=int(capture), sample=sample, step=i,
                label=a['step'], source=NAME[src], target=NAME[tgt], action_t0=round(a['t0'], 6),
                frames=len(fr), failed=0,
                has_mask=int(bool(mask_fr)), mask_frames=len(mask_fr),
                action_to_mask_up=rel(mask_fr[0]) if mask_fr else None,
                action_to_first_content=rel(first_content),
                action_to_mask_cleared=rel(cleared),
                action_to_first_exact=rel(first_exact),
                action_to_first_stable=rel(stable),
                first_exact_present=rel_present(first_exact),
                first_stable_present=rel_present(stable),
                wrong_orientation_frames=len(wrong),
                missed=int(len(fr) == 0),
                timeouts_in_step=ev_to, assertions_in_step=ev_as,
                target_sha=next(row[2] for row in ref_info if row[0] == tgt),
            ))
        # phoc events with step window attribution
        for kind, t in d['phoc_events']:
            step_lbl = None; delta = None
            for i, a, t1, src, tgt in step_windows:
                if a['t0'] <= t < t1:
                    step_lbl = a['step']; delta = round(t - a['t0'], 6)
            events_rows.append(dict(run=name, arm=arm, capture=int(capture), kind=kind,
                                    t_mono=f'{t:.6f}', step=step_lbl or '-',
                                    delta_from_step_start=delta if delta is not None else '-'))
        # all frames table
        for r in d['rows']:
            cls, best, cors, ratios, alpha = frame_cls[r['idx']]
            step_lbl = None; t0 = None; tgt = None; src = None
            for i, a, t1, s, tg in step_windows:
                if a['t0'] <= r['t_ready'] < t1:
                    step_lbl = a['step']; t0 = a['t0']; tgt = NAME[tg]; src = NAME[s]
            all_frames.append(dict(
                run=name, arm=arm, capture=int(capture), idx=r['idx'],
                t_req=f"{r['t_req']:.6f}", t_ready=f"{r['t_ready']:.6f}",
                t_present=('-' if r['t_present'] < 0 else f"{r['t_present']:.6f}"),
                w=r['w'], h=r['h'], fmt=r['fmt'], transform=r['transform'],
                mean=f"{r['mean']:.3f}", blackfrac=f"{r['blackfrac']:.4f}",
                fp_sha256=r['sha'][:16],
                step=step_lbl or '-', step_source=src or '-', step_target=tgt or '-',
                rel_action=('-' if t0 is None else f"{r['t_ready']-t0:.6f}"),
                cls=cls, best_orientation=('-' if best is None else NAME[best]),
                corr=('-' if not cors else f"{cors.get(best,0):.3f}"),
                brightness_ratio=('-' if not ratios else f"{ratios.get(best,0):.3f}"),
                shield_alpha_est=('-' if not ratios or best is None else f"{max(0.0,min(1.0,1.0-ratios.get(best,0))):.3f}"),
            ))
        # per run summary
        to = sum(1 for k, t in d['phoc_events'] if k == 'timeout')
        asrt = sum(1 for k, t in d['phoc_events'] if k == 'assertion')
        cap_dir = raw / (name + '-run') / 'capture'
        n_frames_meta = int(d['meta'].get('n_frames', '0'))
        runs_rows.append(dict(
            run=name, arm=arm, capture=int(capture), sample=sample,
            trace=0, timeout=to, assertion=asrt,
            cpu_ms=f"{(d['cpu']['cpu_end_ns']-d['cpu']['cpu_start_ns'])/1e6:.3f}",
            duration_s=f"{d['cpu']['t_end']-d['cpu']['opened']:.3f}",
            capture_frames=len(d['rows']), meta_frames=n_frames_meta,
            missing_present=sum(1 for r in d['rows'] if r['t_present'] < 0),
            failed_rows=d['failed'],
            failed_frames=d['failed'], capture_failures=d['meta'].get('failures', ''),
            w=d['meta'].get('pool_w', '-'), h=d['meta'].get('pool_h', '-'),
            frame_clock=d['meta'].get('frame_clock', '-'),
            t_start_mono=d['meta'].get('t_start_mono', '-'),
            t_start_uptime=d['meta'].get('t_start_uptime', '-'),
            offset=f"{d['offset']:.6f}",
        ))

    def write_tsv(path, rows, fields=None):
        if not rows: return
        if fields is None:
            fields = []
            for k in rows[0]:
                if k not in fields: fields.append(k)
        with path.open('w', newline='') as f:
            w = csv.DictWriter(f, fieldnames=fields, delimiter='\t', extrasaction='ignore')
            w.writeheader()
            for r in rows: w.writerow(r)

    write_tsv(out / 'runs.tsv', runs_rows)
    write_tsv(out / 'steps.tsv', steps_rows)
    write_tsv(out / 'frames.tsv', all_frames)
    write_tsv(out / 'events.tsv', events_rows)

    # summary
    lines = []
    lines.append(f'runs={len(runs)} capture_on_runs={sum(1 for r in runs_rows if r["capture"])}')
    for arm in ('A', 'C'):
        for cap in (0, 1):
            rs = [r for r in runs_rows if r['arm'] == arm and r['capture'] == cap]
            if not rs: continue
            to = [r['timeout'] for r in rs]; asr = [r['assertion'] for r in rs]
            cpus = [float(r['cpu_ms']) for r in rs]
            lines.append(f'{arm} capture={cap} runs={len(rs)} timeout={to} assertion={asr} '
                         f'cpu_ms=[{min(cpus):.3f},{max(cpus):.3f}] mean={statistics.mean(cpus):.3f}')
    for arm in ('A', 'C'):
        for cap in (0, 1):
            ss = [s for s in steps_rows if s['arm'] == arm and s['capture'] == cap and s['capture'] == 1]
            if not ss: continue
            for source, target in (('normal', '90'), ('90', 'normal'),
                                   ('normal', '180'), ('180', '270'),
                                   ('270', '180'), ('180', 'normal')):
                ss2 = [s for s in ss if s['source'] == source and s['target'] == target]
                if not ss2: continue
                vals = lambda k: [s[k] for s in ss2 if s[k] is not None]
                clear = vals('action_to_mask_cleared'); stable = vals('action_to_first_stable')
                content = vals('action_to_first_content'); exact = vals('action_to_first_exact')
                line = (f'{arm} capture={cap} {source}->{target} n={len(ss2)} '
                        f'mask_steps={sum(s["has_mask"] for s in ss2)} ')
                if clear:
                    line += f'action_to_mask_cleared_ms=[{min(clear)*1000:.1f},{max(clear)*1000:.1f}] '
                if stable:
                    line += f'action_to_first_stable_ms=[{min(stable)*1000:.1f},{max(stable)*1000:.1f}] '
                if content:
                    line += f'action_to_first_content_ms=[{min(content)*1000:.1f},{max(content)*1000:.1f}] '
                line += (f'wrong={sum(s["wrong_orientation_frames"] for s in ss2)} '
                         f'missed={sum(s["missed"] for s in ss2)}')
                lines.append(line)
    (out / 'summary.txt').write_text('\n'.join(lines) + '\n')
    print('\n'.join(lines))

if __name__ == '__main__':
    main()
