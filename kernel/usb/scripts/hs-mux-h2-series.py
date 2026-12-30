#!/usr/bin/env python3
"""Audit a complete H2-B series, including boot continuity and IRQ/EP evidence."""
import re
import runpy
import sys
from collections import Counter, defaultdict
from contextlib import redirect_stdout
from io import StringIO
from pathlib import Path

lab = runpy.run_path(str(Path(__file__).with_name('hs-mux-h2-lab-check.py')))
require = lab['require']
MODES = ('normal', 'connect', 'rebind', 'pm', 'race', 'stale')


def audit(path, mode):
    trace = (path / 'device/trace.txt').read_text()
    events = re.findall(r' (\d+)\.(\d{6}): (\w+): (.*)', trace)
    times = [int(s + us) for s, us, _, _ in events]
    require(len(events) == int(re.search(r'entries-written: (\d+)', trace)[1]), 'timestamps')
    names = [name for _, _, name, _ in events]
    counts = Counter(names)

    def indices(name, prefix=''):
        return [i for i, (_, _, e, msg) in enumerate(events) if e == name and msg.startswith(prefix)]

    def mark(prefix):
        i, = indices('tracing_mark_write', prefix)
        return i

    # Recheck all five hardware reads in each successful quiet(), not just
    # the two userspace snapshots. The last one must precede any restart.
    starts = indices('dwc3_h2_quiet')
    ends = indices('dwc3_h2_quiet_ret')
    require(len(starts) == len(ends) == 4, 'quiet count')
    for i, j in zip(starts, ends):
        reads = [msg.split('offset ')[1].split(' value ') for _, _, e, msg in events[i+1:j]
                 if e == 'dwc3_readl']
        require([k for k, _ in reads] == ['c704', 'c70c', 'c708', 'c720', 'c40c'], 'quiet reads')
        ctl, sts, enable, ep, count = (int(v, 16) for _, v in reads)
        require(not (ctl & 0xc0000000 or enable or ep or count & 0xfffc) and sts & 0x400000, 'quiet bits')
    stopped, test, done = mark('SNAP stopped '), mark('TEST '), mark('DONE ')
    drop = mode in ('rebind', 'stale')
    end = mark('BEGIN drop ' if drop else 'BEGIN release ')
    authorize = mark('BEGIN restore') if drop else ends[-1]
    require(ends[0] < stopped < starts[1] < ends[1] < test < done < starts[2] < ends[2]
            < end < starts[3] < ends[3] <= authorize, 'quiet order')
    forbid = {'dwc3_interrupt', 'dwc3_thread_interrupt', 'dwc3_event', 'dwc3_gadget_giveback',
              'dwc3_prepare_trb', 'dwc3_complete_trb', 'dwc3_ep_queue', 'dwc3_gadget_ep_enable',
              'dwc3_gadget_run_stop', 'dwc3_writel', 'dwc3_runtime_suspend', 'dwc3_runtime_resume',
              'dwc3_gadget_resume', 'dwc3_err_recovery_work', '__dwc3_set_mode'}
    require(not forbid.intersection(names[ends[0]:authorize]), 'activity between quiet and authorization')
    off, on = indices('dwc3_gadget_run_stop')
    require(off < ends[0] and authorize < on < mark('SNAP restart ') and
            events[off][-1].endswith('arg2=0') and events[on][-1].endswith('arg2=1'), 'run/stop order')
    final = mark('SNAP final ')
    require('udc=configured' in events[final][-1] and mark('SNAP restart ') < final, 'final UDC')
    for key in ('dwc3_interrupt', 'dwc3_thread_interrupt', 'dwc3_event', 'dwc3_prepare_trb',
                'dwc3_complete_trb', 'dwc3_gadget_giveback'):
        require(key in names[on:final], 'missing restart control: ' + key)
    expected = {'connect': ('soft_connect_store_ret', 1), 'race': ('soft_connect_store_ret', 8),
                'rebind': ('gadget_bind_driver_ret', 1), 'stale': ('dwc3_h2_command_ret', 3)}
    if mode in expected:
        key, n = expected[mode]
        require(names[test:done].count(key) == n, 'challenge outside held')
    if mode == 'pm':
        auto = indices('tracing_mark_write', 'AUTO ')
        require([events[i][-1].split()[1] for i in auto] == list('12345678') and
                test < auto[0] < auto[-1] < done and times[done] - times[test] >= 8_000_000, 'PM duration')
    require(times[end] - times[stopped] >= 2_000_000, 'short hold')

    # Join only inside this trace and before any re-enumeration / pointer reuse.
    ep = indices('usb_ep_dequeue', 'ep3in:')
    prior = 'none'
    if ep:
        i, = ep
        req, length, status = re.search(r'ep3in: req (R\d+) length \d+/(\d+) .*status (-?\d+) --> -22$',
                                       events[i][-1]).groups()
        match = f'ep3in: req {req} '
        before = [(e, msg) for _, _, e, msg in events[:i] if match in msg and e != 'dwc3_ep_dequeue']
        require(off < i < ends[0] and any(e == 'dwc3_free_request' and match in msg
                                          for _, _, e, msg in events[i+1:ends[0]]), 'EP lifetime')
        if before:
            name, msg = before[-1]
            require(name == 'dwc3_gadget_giveback' and msg.endswith('==> ' + status), 'last EP event')
        prior = ('giveback' if before else 'not-seen') + ':' + status + ':len=' + length
    return (times[end] - times[stopped], times[final] - times[authorize], counts, prior)


def series(root):
    def boot(file, label):
        data = (root / file).read_text()
        require('PASS ' + label in data and 'pstore=0' in data and 'state=configured speed=high-speed' in data,
                'gate ' + label)
        return re.search(r'^boot_id=(\S+)$', data, re.M)[1]

    ram = boot('ram.txt', 'ram')
    pre = 'reuse' if (root / 'reuse.txt').exists() else 'post'
    require(len({ram, boot(pre + '.txt', pre), boot('restored.txt', 'restored')}) == 3, 'boot transitions')
    window = (root / 'window.txt').read_text()
    require('PASS restored production _b experiment_rc=0' in window and 'FAIL' not in window and
            window.count('PASS 1 rounds') == 60, 'incomplete window')
    expected = [(m, str(i)) for i in range(1, 11) for m in MODES]
    require({p.name for p in root.iterdir() if p.is_dir() and p.name not in ('observe', 'scripts', 'scripts-b')}
            == {m + i for m, i in expected}, 'round directories')
    totals, ep = Counter(), Counter()
    held, elapsed = defaultdict(list), []
    print('round gen held_us restart_to_final_us events ep3in_last:status:length')
    for gen, (mode, i) in enumerate(expected, 1):
        path = root / (mode + i)
        try:
            with redirect_stdout(StringIO()):
                require(lab['check'](path) == (ram, gen), 'boot/generation sequence')
            duration, delay, counts, prior = audit(path, mode)
        except (ValueError, OSError, TypeError, IndexError, KeyError, AttributeError, StopIteration) as exc:
            raise ValueError(f'{path.name}: {exc}') from exc
        held[mode].append(duration)
        elapsed.append(delay)
        totals.update(counts)
        ep[prior.split(':len=')[0]] += 1
        print(path.name, gen, duration, delay, sum(counts.values()), prior)
    print('boot', ram)
    for mode, durations in held.items():
        print(mode, len(durations), 'held_us', min(durations), max(durations))
    print('restart_to_final_us', min(elapsed), max(elapsed))
    print('ep3in', dict(ep))
    print('events', sum(totals.values()))
    for event, n in sorted(totals.items()):
        print(event, n)
    print('PASS 60 rounds')


if __name__ == '__main__':
    if len(sys.argv) != 2:
        sys.exit('usage: hs-mux-h2-series.py SERIES_DIR')
    try:
        series(Path(sys.argv[1]))
    except (ValueError, OSError, TypeError, AttributeError, IndexError) as exc:
        sys.exit(f'FAIL: {exc}')
