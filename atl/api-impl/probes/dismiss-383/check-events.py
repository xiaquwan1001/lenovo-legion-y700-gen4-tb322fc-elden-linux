#!/usr/bin/env python3
"""Audit a complete stage.sh receipt, not the device or its recovery status."""
from pathlib import Path
import re
import sys


def check(data):
    if not data.endswith(b'\n') or b'\0' in data or b'\r' in data:
        raise ValueError('not a complete LF receipt')
    lines = iter(data.decode('utf-8')[:-1].split('\n'))

    def expect(want):
        if next(lines, None) != want:
            raise ValueError(f'expected {want}')

    for name in ('api-impl.jar', 'probe.apk', 'headless.sh'):
        if next(lines, None) not in (f'{name}: OK', f'{name}: 成功'):
            raise ValueError(f'missing input verification for {name}')
    counts = []
    for button in (-1, -2):
        prefix = f'D383 {button} '
        expect(prefix + 'perform')
        expect(prefix + f'click={button} same=true')
        expect(prefix + 'returned=true')
        n = 0
        line = next(lines, None)
        while line == prefix + f'dismiss={n + 1} same=true':
            n += 1
            line = next(lines, None)
        if not n or line != prefix + f'counts=1,{n}':
            raise ValueError(f'button {button}: missing, mismatched or out-of-order callback')
        counts.append(n)
    expect('D383 end')
    summary = re.fullmatch(r'show=2 dismiss_call=([0-9]+) fatal=0 diagnostics=([0-9]+)',
                           next(lines, ''))
    if not summary or next(lines, None) is not None:
        raise ValueError('missing, fatal or extra events')
    print(f'OK dismiss={counts[0]} Cancel dismiss={counts[1]} '
          f'dismiss_call={summary[1]} diagnostics={summary[2]}')
    return 0 if counts == [1, 1] else 10


if __name__ == '__main__':
    if len(sys.argv) != 2:
        sys.exit('usage: check-events.py events.txt')
    try:
        sys.exit(check(Path(sys.argv[1]).read_bytes()))
    except (ValueError, OSError) as exc:
        sys.exit(f'inconclusive: {exc}')
