#!/usr/bin/env python3
"""核对 vk216 回移试验的实际落点。仅用于指定补丁臂，不是日用准入条件。"""
import argparse
from pathlib import Path
import re
import sys

import libfdt


def tnoc(dt):
    """PW 14995782: repeated clock/port context also matches several TPDAs."""
    path = '/soc@0/tn@109ab000'
    compat = dt.getprop(dt.path_offset(path), 'compatible').as_stringlist()
    if compat != ['qcom,coresight-tnoc', 'arm,primecell']:
        raise ValueError(f'{path}: not the AMBA traceNoC variant')
    owners = []
    offset, depth = -1, 0
    while True:
        offset, depth = dt.next_node(offset, depth, quiet=(libfdt.NOTFOUND,))
        if offset < 0:
            break
        if dt.hasprop(offset, 'arm,primecell-periphid'):
            if dt.getprop(offset, 'arm,primecell-periphid').as_uint32() == 0xf0c00:
                owners.append(dt.get_path(offset))
    if owners != [path]:
        raise ValueError(f'0xf0c00: expected only {path}, got {owners}')


def reserved(dt):
    """PW 15026471: board status overrides the SoC include, even if both skip probe."""
    node = dt.path_offset('/soc@0/watchdog@16410000')
    if 'qcom,apss-wdt-sm8750' not in dt.getprop(node, 'compatible').as_stringlist():
        raise ValueError('unexpected APSS watchdog compatible')
    if not dt.hasprop(node, 'status') or dt.getprop(node, 'status').as_str() != 'reserved':
        raise ValueError('APSS watchdog status is not reserved')


def iris_suspend(source):
    """PW 15068364 only: verify placement, not IRQ balance or runtime safety."""
    source = re.sub(r'/\*.*?\*/|//[^\n]*', '', source, flags=re.S)
    for name in ('iris_pm_resume', 'iris_pm_suspend'):
        match = re.search(r'^static int [^\n]*\b' + name + r'\([^;{]*\)\s*\{(.*?)^\}',
                          source, re.M | re.S)
        if not match:
            raise ValueError(f'cannot locate {name}')
        body = ''.join(match[1].split())
        irq = ['disable_irq(core->irq);', 'enable_irq(core->irq);']
        if name == 'iris_pm_resume':
            if any(call in body for call in irq):
                raise ValueError('IRQ pair targets iris_pm_resume, not suspend')
            continue
        calls = [irq[0], 'mutex_lock(&core->lock);', 'iris_hfi_pm_suspend(',
                 'mutex_unlock(&core->lock);', irq[1]]
        pos = 0
        for call in calls:
            index = body.find(call, pos)
            if index < 0:
                raise ValueError(f'{name}: missing or misplaced {call}')
            pos = index + len(call)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('check', choices=['tnoc', 'reserved', 'iris-suspend'])
    parser.add_argument('files', nargs='+', type=Path, help='DTB；iris-suspend 传 iris_probe.c')
    args = parser.parse_args()
    failed = False
    for path in args.files:
        try:
            if args.check == 'iris-suspend':
                iris_suspend(path.read_text())
            else:
                check = tnoc if args.check == 'tnoc' else reserved
                check(libfdt.Fdt(path.read_bytes()))
        except (OSError, ValueError, libfdt.FdtException) as exc:
            print(f'FAIL {args.check} {path}: {exc}', file=sys.stderr)
            failed = True
        else:
            print(f'PASS {args.check} {path}')
    return int(failed)


if __name__ == '__main__':
    sys.exit(main())
