#!/usr/bin/env python3
"""Audit bonded-video boot traces offline, grouped by the MSM flush on the same task."""
import argparse
import csv
import gzip
import hashlib
import re
import runpy
import sys
from collections import Counter, defaultdict
from pathlib import Path

common = runpy.run_path(str(Path(__file__).with_name('dpu-flush-report.py')))
EVENT, FLUSH, require = (common[k] for k in ('EVENT', 'FLUSH', 'require'))


def analyze(path, uts, boot):
    raw = gzip.open(path, 'rt').read()
    lines = raw.splitlines()
    require(lines[0] == f'# arm=boot boot={boot} uts={uts}', 'wrong boot or UTS')
    require(lines[-1].startswith('# cleanup=0 ') and '# lost=0' in lines, 'cleanup/loss')
    total, written = map(int, re.search(r'entries-in-buffer/entries-written: (\d+)/(\d+)', raw).groups())
    require(total == written, 'trace wrapped')
    hits = re.findall(r'^# hits (\w+) (\d+) (\d+)$', raw, re.M)
    require(sorted(h[0] for h in hits) == ['dsc_set', 'vid_wait'], 'probe profile')
    counts, groups, marks = Counter(), Counter(), {}
    current, waiting, last_flush, phase = {}, {}, {}, {}
    wait_type = Counter()
    pending, vsync, errors, partial = defaultdict(list), [], [], 0
    nonzero, bad_mask = 0, 0
    ids, masks = set(), Counter()
    for line in lines:
        match = EVENT.search(line)
        if not match:
            continue
        pid, sec, us, ev, args = match.groups()
        t = int(sec) * 1000000 + int(us)
        counts[ev] += 1
        if ev == 'tracing_mark_write':
            marks[args] = t
        elif ev in ('msm_atomic_commit_tail_start', 'msm_atomic_async_commit_start'):
            phase[pid] = 'pre'
            last_flush.pop(pid, None)
        elif ev in ('msm_atomic_commit_tail_finish', 'msm_atomic_async_commit_finish'):
            phase.pop(pid, None)
            last_flush.pop(pid, None)
        elif ev == 'msm_atomic_flush_commit':
            phase[pid] = 'post'
            require(pid not in current, 'nested flush')
            current[pid] = ([], [])
            last_flush[pid] = t
        elif ev in ('dsc_set', 'dpu_enc_trigger_flush'):
            if pid not in current:  # capture can begin inside a flush
                partial += 1
                continue
            dsc, triggers = current[pid]
            if ev == 'dsc_set':
                dsc.append(int(args.split('idx=')[-1]))
            else:
                m = FLUSH.fullmatch(args)
                require(m, 'unknown trigger format')
                enc, intf, count, ctl = map(int, m.groups()[:4])
                bits = int(m[5], 16)
                ids.add((enc, ctl))
                pending[intf].append(count)
                triggers.append((intf, bits))
                masks[bits] += 1
                bad_mask += not bits & (1 << 22)
        elif ev == 'msm_atomic_wait_flush_start':
            waiting.pop(pid, None)
            if pid in current:
                dsc, triggers = current.pop(pid)
                key = tuple(i for i, _ in triggers)
                if dsc != [1, 2] or len({bits for _, bits in triggers}) > 1:
                    key = ('mismatch',)
                groups[key] += 1
        elif ev == 'dpu_crtc_vblank_cb':
            vsync.append(t)
        elif ev == 'dpu_hw_ctl_clear_pending_flush':
            nonzero += int(args.split('CTL_FLUSH=')[-1], 16) != 0
        elif ev == 'dpu_kms_wait_for_commit_done':
            waiting[pid] = t
        elif ev == 'vid_wait':
            kind = phase.get(pid, 'unknown')
            wait_type[kind] += 1
            if not args.endswith(' ret=0'):
                errors.append((kind, waiting.get(pid), t, args.split()[-1], last_flush.get(pid)))
    require(sum(counts.values()) == total and marks['start'] < marks['finish'], 'missing events')
    for name, n, missed in hits:
        require(0 < counts[name] <= int(n) and int(missed) == 0, 'missing probe hits')
    require(len(ids) == 1 and vsync, 'not a single video encoder or no VSYNC')
    enc, ctl = ids.pop()
    slave = pending[3]
    abnormal = sum(groups.values()) - groups[2,] - groups[2, 3]
    result = dict(boot=boot[:8], uts=uts, start_us=marks['start'], finish_us=marks['finish'], events=total,
                  encoder=enc, ctl=ctl, atomic=counts['msm_atomic_flush_commit'], single=groups[2,],
                  double=groups[2, 3], other=abnormal, partial_events=partial, unfinished=len(current),
                  triggers=counts['dpu_enc_trigger_flush'], dsc_sets=counts['dsc_set'], no_bit22=bad_mask,
                  master_max=max(pending[2], default='-'), slave_first=slave[0] if slave else '-',
                  slave_last=slave[-1] if slave else '-', vsync=len(vsync), waits=counts['vid_wait'],
                  wait_pre=wait_type['pre'], wait_post=wait_type['post'], wait_partial=wait_type['unknown'],
                  errors=len(errors), nonzero_clear=nonzero, underruns=counts['dpu_enc_underrun_cb'],
                  frame_timeout=counts['dpu_enc_frame_done_timeout'],
                  masks=','.join(f'{m:x}:{n}' for m, n in sorted(masks.items())),
                  sha256=hashlib.sha256(path.read_bytes()).hexdigest())
    for kind, start, t, rc, flush in errors:
        n = sum(start <= v <= t for v in vsync) if start is not None else '-'
        print(f'{boot[:8]} {kind} same_commit_flush={flush} kms_wait={start} return={t} {rc} vsync={n}', file=sys.stderr)
    return result


def kv(path):
    return dict(line.split('\t', 1) for line in path.read_text().splitlines())


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('reports', type=Path, help='daily-RUN report directory, from repository root')
    parser.add_argument('--control', type=Path, help='private dpu-flush run containing bootN directories')
    args = parser.parse_args()
    rows = []
    if args.control:
        for d in sorted(args.control.glob('boot[0-9]*')):
            if d.is_dir():
                uts, bid = (d / 'post').read_text().splitlines()[:2]
                require(uts == common['PROD'], 'control UTS')
                rows.append(analyze(d / 'trace.gz', uts, bid))
    uts = kv(args.reports / 'B01/identity.tsv')['UTS']
    for folder in sorted((args.reports / 'D01').glob('round-*')):
        bid = kv(folder / 'sample-180.tsv')['BOOT_ID']
        require(bid == kv(folder / 'sample-60.tsv')['BOOT_ID'], 'sample boot mismatch')
        path = Path('device/out') / args.reports.name / 'D01' / folder.name / 'candidate/trace.gz'
        rows.append(analyze(path, uts, bid))
    require(rows and len({r['boot'] for r in rows}) == len(rows), 'missing or ambiguous boot')
    writer = csv.DictWriter(sys.stdout, fieldnames=list(rows[0]), delimiter='\t', lineterminator='\n')
    writer.writeheader()
    writer.writerows(rows)


if __name__ == '__main__':
    main()
