#!/usr/bin/env python3
"""Offline elden DPU trace and selected journal summaries. No device or network I/O."""
import argparse
import csv
import gzip
import json
import re
import statistics
from collections import defaultdict
from pathlib import Path

PROD = '7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb'
TEST = '7.4.0-debug-vk216-suspend-rustbinder-g69c52fc03802'
EVENT = re.compile(r'-(\d+)\s+\[\d+\]\s+\S+\s+(\d+)\.(\d{6}): (\w+): (.*)')
FLUSH = re.compile(r'id=(\d+), intf_mode=INTF_MODE_VIDEO, intf_idx=(\d+), wb_idx=-1, '
                   r'pending_kickoff_cnt=(\d+) ctl_idx=(\d+) extra_flush_bits=0x0 pending_flush_ret=0x([0-9a-f]+)')


def require(ok, reason):
    if not ok:
        raise ValueError(reason)


def table(dest, rows):
    with dest.open('w', encoding='utf8') as out:
        w = csv.DictWriter(out, fieldnames=list(rows[0]), delimiter='\t', lineterminator='\n')
        w.writeheader()
        w.writerows(rows)


def history(root, dest):
    # Kernel events use their original timestamp, not journald receipt time.
    boots = json.load(gzip.open(root / 'boots.json.gz'))
    data = defaultdict(list)
    with gzip.open(root / 'journal.jsonl.gz') as f:
        for line in f:
            j = json.loads(line)
            t = int(j.get('_SOURCE_MONOTONIC_TIMESTAMP', j['__MONOTONIC_TIMESTAMP']))
            data[j['_BOOT_ID']].append((t, j['MESSAGE'], j.get('_TRANSPORT'), j.get('_COMM')))
    rows = []
    for boot in boots:
        key = boot['boot_id']
        events = sorted(data[key])
        uts = [m.split()[2] for t, m, tr, _ in events if tr == 'kernel' and m.startswith('Linux version ')]
        if uts not in ([PROD], [TEST]):
            continue
        kernel = [(t, m) for t, m, tr, _ in events if tr == 'kernel' and t < 60000000]
        mode = [t for t, m, _, comm in events if comm == 'phoc' and 'DSI-1: Modesetting' in m and t < 60000000]
        panel = [t for t, m in kernel if 'panel prepared:' in m]
        err = [(t, m.split()[-1]) for t, m in kernel if 'vblank timeout:' in m]
        wait = [t for t, m in kernel if 'wait for commit done returned -110' in m]
        rows.append(dict(index=boot['index'], boot=key[:8], kernel='prod' if uts == [PROD] else 'vk216',
                         last_selected_us=events[-1][0], covers60=int(events[-1][0] >= 60000000),
                         pll=sum('DSI PLL' in m for t, m in kernel), panel_us=panel[0] if panel else '-',
                         phoc_mode_us=mode[0] if mode else '-', n_modes=len(mode),
                         panel_fail=sum('Failed to initialize panel' in m for t, m in kernel),
                         timeouts=len(err), wait110=len(wait),
                         errors_us_hex=','.join(f'{t}:{v}' for t, v in err) or '-',
                         wait110_us=','.join(map(str, wait)) or '-'))
    require(len({x['boot'] for x in rows}) == len(rows), 'ambiguous boot key')
    table(dest / 'history.tsv', rows)
    print('inventory', len(boots), 'selected', len(rows))
    for k in ['prod', 'vk216']:
        for full in [0, 1]:
            a = [r for r in rows if r['kernel'] == k and r['covers60'] == full]
            print(k, 'covers60', full, 'boots', len(a), 'affected', sum(bool(x['timeouts']) for x in a),
                  'timeouts', sum(x['timeouts'] for x in a), 'wait110', sum(x['wait110'] for x in a))


def pair_stats(events):
    require(events and len(events) % 2 == 0, 'missing trigger')
    lags, master, slave = [], [], []
    for a, b in zip(events[::2], events[1::2]):
        t, pid, enc, idx, pending, ctl, bits = a
        t2, pid2, enc2, idx2, pending2, ctl2, bits2 = b
        require((pid, enc, ctl, bits) == (pid2, enc2, ctl2, bits2) and (idx, idx2) == (2, 3)
                and ctl == 1 and 0 <= t2 - t < 1000, 'not a shared CTL pair')
        require(bits & (1 << 22), 'missing DSC flush')
        lags.append(t2 - t)
        master.append(pending)
        slave.append(pending2)
    return dict(pairs=len(lags), typical_us=statistics.median_low(lags), max_us=max(lags),
                master_max=max(master), slave_first=slave[0], slave_last=slave[-1],
                slave_steps_nonunit=sum(b-a != 1 for a, b in zip(slave, slave[1:])))


def trace(folder):
    raw = gzip.open(folder / 'trace.gz', 'rt').read()
    header = re.search(r'^# arm=(\w+) boot=([\w-]+) uts=(\S+)$', raw, re.M)
    require(header and header[3] == PROD, 'unknown UTS')
    arm, bid = header[1], header[2]
    require((folder / 'post').read_text().splitlines()[1] == bid, 'post identity drift')
    require('screen_teardown=PASS' in (folder / 'blank').read_text().splitlines(), 'teardown')
    require('# lost=0' in raw.splitlines() and '# cleanup=0 ' in raw, 'bad trace cleanup/loss')
    total, written = map(int, re.search(r'entries-in-buffer/entries-written: (\d+)/(\d+)', raw).groups())
    require(total == written, 'buffer wrapped')
    marks, events = {}, defaultdict(list)
    pairs, excerpt, failures, dsc = [], [], [], []
    waits = {}
    for line in raw.splitlines():
        match = EVENT.search(line)
        if not match:
            continue
        pid, sec, us, name, args = match.groups()
        t = int(sec) * 1000000 + int(us)
        events[name].append(t)
        if name == 'tracing_mark_write':
            marks[args] = t
        if name == 'dpu_enc_trigger_flush':
            m = FLUSH.fullmatch(args)
            require(m, args)
            pairs.append((t, pid, *map(int, m.groups()[:4]), int(m[5], 16)))
        if name == 'dsc_set':
            dsc.append(int(args.split('idx=')[-1]))
        if name == 'dpu_kms_wait_for_commit_done':
            waits[pid] = t
        if name == 'vid_wait' and not args.endswith(' ret=0'):
            start = waits[pid]
            failures.append((start, t, args.split()[-1]))
        if name in ('dpu_enc_trigger_flush', 'dpu_kms_wait_for_commit_done', 'msm_atomic_flush_commit',
                    'dpu_crtc_vblank_cb', 'dpu_hw_ctl_clear_pending_flush', 'dsc_set', 'vid_wait',
                    'dpu_enc_underrun_cb', 'dpu_enc_phys_vid_irq_disable', 'dpu_enc_phys_vid_irq_enable'):
            excerpt.append((t, name, args.split()[-1] if name in ('dsc_set', 'vid_wait') else args))
    require(sum(map(len, events.values())) == total, 'unparsed trace lines')
    require(marks['finish'] > marks['start'], 'invalid interval')
    require(arm == ('boot' if folder.name.startswith('boot') else folder.name), 'wrong arm')
    require(dsc == [1, 2] * len(events['msm_atomic_flush_commit']), 'DSC index sequence')
    hits = re.findall(r'^# hits (\w+) (\d+) (\d+)$', raw, re.M)
    for ev, n, lost in hits:
        require(int(lost) == 0 and len(events[ev]) <= int(n), 'probe loss')
    vs = events['dpu_crtc_vblank_cb']
    first = pairs[0][0]
    last = pairs[-1][0]
    sample = [f'{folder.name} boot={bid[:8]}']
    for start, stop, rc in failures:
        sample.append(f'wait={start}..{stop} {rc} vblanks={sum(start <= t <= stop for t in vs)}')
    for t, name, args in excerpt:
        if first-120 <= t <= first+150 or last-120 <= t <= last+150 or any(
                start-10000 <= t <= stop+15000 for start, stop, _ in failures):
            sample.append(f'{t} {name} {args}')
    return dict(arm=folder.name, boot=bid[:8], start_us=marks['start'], finish_us=marks['finish'],
                events=total, vsync=len(vs), atomic=len(events['msm_atomic_flush_commit']),
                **pair_stats(pairs), dsc1=dsc.count(1), dsc2=dsc.count(2), waits=len(events['vid_wait']),
                errors=len(failures), nonzero_ctl=len(re.findall(r'CTL_FLUSH=[1-9a-f]', raw)),
                underruns=len(events['dpu_enc_underrun_cb']),
                before_blank=sum(t < marks.get('blank', marks['finish']) for t in events['dpu_enc_underrun_cb'])), sample


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('root', type=Path)
    parser.add_argument('dest', type=Path)
    args = parser.parse_args()
    args.dest.mkdir(parents=True, exist_ok=True)
    history(args.root, args.dest)
    rows, samples = [], []
    for folder in ['idle', 'egl', 'burst', *sorted(p.name for p in args.root.glob('boot[0-9]*') if p.is_dir())]:
        row, sample = trace(args.root / folder)
        samples.extend(sample)
        rows.append(row)
    table(args.dest / 'trace.tsv', rows)
    (args.dest / 'samples.txt').write_text('\n'.join(samples)+'\n')
    for field in ['atomic', 'pairs', 'vsync', 'waits', 'errors', 'nonzero_ctl', 'underruns', 'before_blank']:
        print(field, sum(row[field] for row in rows))


if __name__ == '__main__':
    main()
