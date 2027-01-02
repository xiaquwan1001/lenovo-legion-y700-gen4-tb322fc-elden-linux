#!/usr/bin/env python3
"""Strict gate for candidate/Probe.java only. No ignored events or first-response wins."""
from pathlib import Path
import re
import sys


# Expect cumulative counters across the second show of instance 1. The marker
# precedes hide-return, but follows both performClick and direct dismiss returns.
EXPECTED = b"""T383 1 1 show -1 visible=false
T383 1 2 act -1 visible=true
T383 1 3 click -1 same=true
T383 1 4 returned=true
on_close_request
T383 1 5 callback 1 same=true
T383 1 6 counts 1 1 visible=false
T383 1 7 reshow visible=false
T383 1 8 act dismiss visible=true
T383 1 9 dismiss-return
on_close_request
T383 1 10 callback 2 same=true
T383 1 11 counts 1 2 visible=false
T383 2 1 show -2 visible=false
T383 2 2 act -2 visible=true
T383 2 3 click -2 same=true
T383 2 4 returned=true
on_close_request
T383 2 5 callback 1 same=true
T383 2 6 counts 1 1 visible=false
T383 3 1 show 0 visible=false
T383 3 2 act 0 visible=true
on_close_request
T383 3 3 hide-return
T383 3 4 callback 1 same=true
T383 3 5 counts 0 1 visible=false
T383 3 6 end
"""


def check(data):
    lines = iter(data.split(b'\n'))
    for n, expected in enumerate(EXPECTED.splitlines(), 1):
        if next(lines, None) != expected:
            raise ValueError(f'line {n}: expected {expected.decode("ascii")}')
    # The existing dismiss log is before the guard: 3 direct + 4 GTK entries.
    if not re.fullmatch(rb'show=4 hide=1 dismiss_call=7 close_request=4 fatal=0 diagnostics=[0-9]+',
                        next(lines, b'')) or list(lines) != [b'']:
        raise ValueError('missing, extra, fatal or inconsistent receipt')


if __name__ == '__main__':
    if len(sys.argv) != 2:
        sys.exit('usage: check.py receipt.txt')
    try:
        check(Path(sys.argv[1]).read_bytes())
    except (OSError, ValueError) as exc:
        sys.exit(f'reject: {exc}')
    print('OK, reshow/dismiss, Cancel, hide: one callback each and not showing')
