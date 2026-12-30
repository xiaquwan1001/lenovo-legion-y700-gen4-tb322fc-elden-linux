#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Replay H2 from a v19 trace and/or the actual S1 and DWC3 C functions."""
import argparse
from collections import Counter
from decimal import Decimal
import os
from pathlib import Path
import re
import subprocess
from tempfile import TemporaryDirectory


def events(path, pattern):
    for n, line in enumerate(path.read_text().splitlines(), 1):
        match = re.search(pattern, line)
        if match:
            time, task, name = match.group('time', 'task', 'name')
            yield n, Decimal(time), task, name


def spans(stream, start, end):
    """Only pair non-overlapping events on the same task. Never mix clocks."""
    entry = None
    for n, time, task, name in stream:
        if name == start:
            if entry:
                raise ValueError(f'overlapping {start} at {n}')
            entry = n, time, task
        elif name == end and entry:
            i, then, owner = entry
            if owner != task or time < then:
                raise ValueError(f'bad pairing at {i}-{n}')
            yield i, n, then, time, (time - then) * 1000
            entry = None
    if entry:
        raise ValueError(f'missing {end} after {entry[0]}')


def trace(folder):
    rows = (folder / 'watch.tsv').read_text().splitlines()[1:]
    pairs = Counter((r[4], r[6]) for r in (line.split('\t') for line in rows))
    print('watch.tsv', len(rows), ' '.join(f'{a}/{b}={pairs[a, b]}' for a in '01' for b in '01'))
    kp = list(events(folder / 'kprobe.log',
                     r'-(?P<task>\d+)\s+\[\d+\]\s+\S+\s+(?P<time>\d+\.\d+): (?P<name>\w+):'))
    # Two root hubs: pair the *first* remove in each cycle with the last deregistration.
    # Require two removes and the 2 -> 1 deregistration order in this particular capture.
    dm = list(events(folder / 'dmesg-full.txt',
                     r'^\[\s*(?P<time>\d+\.\d+)\] \[\s*T(?P<task>\d+)\] '
                     r'xhci-hcd \S+: (?P<name>remove, state|USB bus [12] deregistered)'))
    order = ['remove, state', 'USB bus 2 deregistered', 'remove, state', 'USB bus 1 deregistered']
    if not dm or [x[3] for x in dm] != order * (len(dm) // 4):
        raise ValueError('unexpected root hub removal sequence')
    for title, seq, start, end in (
        ('kprobe.log', kp, 'dwc3_host_exit', 'dwc3_set_prtcap'),
        ('dmesg-full.txt', [x for i, x in enumerate(dm) if i % 4 in (0, 3)], order[0], order[3]),
    ):
        times = list(spans(seq, start, end))
        if not times or len(times) != len(dm) // 4:
            raise ValueError(f'unpaired removals in {title}')
        print(f'{title}: {start} -> {end} (not line-level timing)')
        for a, b, t0, t1, ms in times:
            print(f'  L{a}-{b} {t0} -> {t1}  {ms:.3f} ms')
        print(f'  >100 ms: {sum(row[-1] > 100 for row in times)}/{len(times)}')


def litmus(tree, rev):
    def git(*args):
        return subprocess.check_output(['git', '-C', tree, *args], text=True)

    def extract(path, start, end):
        src = git('show', f'{commit}:{path}')
        pos = src.index(start)
        return src[pos:src.index(end, pos)]

    commit = git('rev-parse', '--verify', f'{rev}^{{commit}}').strip()
    print('C litmus:', commit, flush=True)
    parts = {
        'role': extract('include/linux/usb/role.h', 'enum usb_role {', 'typedef int'),
        'mux': extract('drivers/usb/roles/usb-hs-mux.c', '#define USB_HS_MUX_PORTS',
                       'static int usb_hs_mux_set_role('),
        'qcom': extract('drivers/usb/dwc3/dwc3-qcom.c', 'static void dwc3_qcom_set_role_notifier(',
                        'static struct dwc3_glue_ops'),
        'core': extract('drivers/usb/dwc3/core.c', 'static void __dwc3_set_mode(',
                        'u32 dwc3_core_fifo_space('),
        'drd': extract('drivers/usb/dwc3/drd.c', 'static int dwc3_usb_role_switch_set(',
                       'static int dwc3_setup_role_switch('),
    }
    with TemporaryDirectory() as tmp:
        for name, code in parts.items():
            Path(tmp, name + '.inc').write_text(code)
        binary = Path(tmp, 'litmus')
        subprocess.run([os.environ.get('HOST_CC', 'cc'), '-std=gnu11', '-Wall', '-Werror',
                        '-I', tmp, Path(__file__).with_suffix('.c'), '-o', binary], check=True)
        subprocess.run([binary], check=True)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--trace', type=Path, help='v19 window device/ directory')
    parser.add_argument('--tree', type=Path, help='git tree containing S1')
    parser.add_argument('--rev', default='HEAD')
    args = parser.parse_args()
    if not (args.trace or args.tree):
        parser.error('provide --trace and/or --tree')
    if args.trace:
        trace(args.trace)
    if args.tree:
        litmus(args.tree, args.rev)
