#!/usr/bin/env python3
"""Accept only the complete GTK 4.22.4 observation, NOT a successful ATL close."""
from pathlib import Path
import re
import sys


def expected(hide):
    # (event text, minimum elapsed us since previous event). Three digits:
    # gtk_widget_is_visible / get_mapped / get_realized for both window and child.
    def row(name, vmr=None, top=1, delay=0):
        text = f'r{cycle} {name} same=1 requests={requests}'
        if vmr:
            v, m, r = vmr
            surface = m if r == '1' else '-1'
            text += (f' hide={int(hide)} visible={v} mapped={m} realized={r} surface={surface}'
                     f' top={top} total={1 + top} parent=1 transient=1 child=1 child-vmr={vmr}')
        return text, delay

    requests, state, top = 0, '000', 1
    for cycle in (1, 2):
        yield row('present', state, top)
        if state == '000':
            yield row('realize')
        yield row('map')
        yield row('close', '111', top, 499_000)
        requests += 1
        yield row('close-request', '111', top)
        if hide or cycle == 1:
            yield row('unmap')
        if hide:
            state = '001'
        elif cycle == 1:
            yield row('unrealize')
            state, top = '000', 0
        else:
            # The counterexample: the same window was remapped but not re-registered.
            state = '111'
        yield row('returned', state, top)
        yield row('settled', state, top, 1_499_000)
    yield row('tail', state, top, 999_000)
    cycle = 0
    yield row('teardown', state, top)
    if not hide:
        yield row('unmap')
    yield row('unrealize')
    yield row('release', '000', 0)
    yield row('destroy')
    yield 'r0 end requests=2 weak-window=0 weak-parent=0 weak-child=0 total=0', 249_000


def check(data, arm):
    lines = iter(data.decode('ascii').split('\n'))
    if arm not in ('default', 'hide') or next(lines) != (
            f'arm={arm} gtk=4.22.4 display=X11 bus=connected clock=us'):
        raise ValueError('arm, GTK version or session mismatch')
    last = 0
    for n, (event, delay) in enumerate(expected(arm == 'hide'), 1):
        fields = next(lines, '').split(' ', 2)
        if (len(fields) != 3 or fields[0] != f'{n:02}' or fields[2] != event
                or not re.fullmatch('[1-9][0-9]{0,7}', fields[1])):
            raise ValueError(f'line {n + 1}: expected {event}')
        now = int(fields[1])
        if not last + delay <= now < 12_000_000:
            raise ValueError(f'line {n + 1}: clock or interval mismatch')
        last = now
    if not re.fullmatch(r'probe_rc=0 stderr=0 bus_info=[01] xkb_clipped=[01] '
                        r'xkb_missing=(0|[1-9][0-9]*) servers_reaped=2 cleanup=1',
                        next(lines, '')) or list(lines) != ['']:
        raise ValueError('diagnostics, teardown or trailing data')


if __name__ == '__main__':
    if len(sys.argv) != 3:
        sys.exit('usage: check.py default|hide RECEIPT')
    try:
        check(Path(sys.argv[2]).read_bytes(), sys.argv[1])
    except (OSError, ValueError) as exc:
        sys.exit(f'reject: {exc}')
    print('default: second close still visible, mapped, unregistered' if sys.argv[1] == 'default'
          else 'hide: both closes hidden, unmapped, registered')
