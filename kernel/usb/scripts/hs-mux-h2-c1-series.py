#!/usr/bin/env python3
"""Audit C1 RAM runs: two separate boots, each with observe/normal/high and one fault."""
import runpy
import sys
from pathlib import Path

lab = runpy.run_path(str(Path(__file__).with_name('hs-mux-h2-lab-check.py')))
c1 = runpy.run_path(str(Path(__file__).with_name('hs-mux-h2-c1-check.py')))
require = lab['require']


def series(roots):
    require(len(roots) == 2, 'need pulse and timeout runs')
    ram_boots, prod_boots, faults = set(), set(), set()

    for root in roots:
        window = (root / 'window.txt').read_text()
        require('PASS restored production _b experiment_rc=0' in window and 'FAIL' not in window,
                'window ' + str(root))
        require('device lock=1 fd=9 pid=' in window, 'lock provenance')
        dirs = {p.name for p in root.iterdir() if p.is_dir() and
                p.name not in ('preflight', 'restore', 'logs')}
        expected = {'observe', 'normal1', 'high1', 'pulse1', 'timeout1'}
        require({'observe', 'normal1', 'high1'} <= dirs and len(dirs) == 4 and
                dirs <= expected, 'round set')
        ram = c1['gate'](root, 'ram')
        (fault,) = dirs - {'observe', 'normal1', 'high1'}
        require(f'variant=c1 plan={fault[:-1]}\n' in window, 'fault plan')
        for gen, label in enumerate(('observe', 'normal1', 'high1')):
            c1['lockdep'](root / label)
            require(lab['check'](root / label) == (ram, gen), 'boot/generation in ' + label)
        require(c1['check'](root / fault, trace_only=True) == (ram, 3), 'boot/generation in fault')
        restored = c1['recovery'](root, ram)
        require('screen_teardown=PASS' in window and 'drm_dpms=Off' in window and
                'bl_power=4' in window, 'screen off')
        ram_boots.add(ram)
        prod_boots.add(restored)
        faults.add(fault.rstrip('1'))
        print(root.name, fault, 'ram', ram, 'restored', restored)
    require(faults == {'pulse', 'timeout'} and len(ram_boots | prod_boots) == 4,
            'independent boots and both faults')
    print('PASS C1 series: 2 RAM boots, 2 distinct restores, pulse and timeout each on their own boot')
    print('PASS rounds per boot: observe + normal + blocked high + terminal fault')


if __name__ == '__main__':
    if len(sys.argv) != 3:
        sys.exit('usage: hs-mux-h2-c1-series.py PULSE_RUN_DIR TIMEOUT_RUN_DIR')
    try:
        series([Path(x) for x in sys.argv[1:]])
    except (OSError, ValueError, TypeError, AttributeError, IndexError, KeyError, StopIteration) as exc:
        sys.exit(f'FAIL: {exc}')
