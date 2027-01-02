#!/usr/bin/env python3
"""Check one complete trace/ receipt. 0=one each, 10=duplicate, 1=inconclusive."""
from collections import deque
from pathlib import Path
import re
import sys


def check(data):
    if not data.endswith(b'\n') or b'\0' in data or b'\r' in data:
        raise ValueError('not a complete LF receipt')
    lines = deque(data.decode('ascii')[:-1].split('\n'))
    results = []
    calls = signals = 0
    for instance, (name, which) in enumerate((('OK', -1), ('Cancel', -2), ('hide', 0)), 1):
        seq = requests = callbacks = 0
        paths = []

        def peek():
            return lines[0] if lines else None

        def take(event):
            nonlocal seq
            if peek() != f'T383 {instance} {seq + 1} {event}':
                return False
            seq += 1
            lines.popleft()
            return True

        def expect(event):
            if not take(event):
                raise ValueError(f'{name} #{seq + 1}: expected {event}')

        def direct():
            nonlocal requests
            while take(f'dismiss {requests + 1} parent=-1'):
                paths.append('direct-repeat')
                requests += 1

        def native(request):
            nonlocal requests, signals
            expect(f'native-enter {request}')
            # An untagged C printf alone is NOT evidence of a matching upcall.
            while peek() == 'on_close_request':
                lines.popleft()
                signals += 1
                requests += 1
                expect(f'dismiss {requests} parent={request}')
                paths.append(f'{request}->{requests}')
            expect(f'native-leave {request}')

        def dispatch(request):
            nonlocal callbacks
            expect(f'dispatch {request}')
            before = callbacks
            while take(f'callback {callbacks + 1} same=true'):
                callbacks += 1
            if callbacks == before:
                raise ValueError(f'{name}: missing matching callback for {request}')
            if callbacks > before + 1:
                paths.append('callback-repeat')
            expect(f'dispatched {request}')

        expect(f'show {which}')
        expect(f'act {which} visible=true')
        if which:
            expect(f'button {which}')
            expect(f'click {which} same=true')
            expect(f'button-dismiss {which}')
            expect('dismiss 1 parent=-1')
            requests = 1
            direct()
            expect('returned=true')
        else:
            native(0)  # hide() has no dismiss of its own; require the GTK upcall.
            if not requests:
                raise ValueError('hide: no close-request re-entry')
            expect('hidden')

        # Each dismiss posts a separate runnable, even when nested. Drain in order.
        direct()
        request = 1
        while request <= requests:
            native(request)
            dispatch(request)
            while peek() == f'T383 {instance} {seq + 1} dispatch {request}':
                paths.append('dispatch-repeat')
                dispatch(request)
            request += 1
            direct()
        expect(f'counts {int(bool(which))} {callbacks} visible=false')
        if not which:
            expect('end')
        calls += requests
        results.append((name, requests, callbacks, ','.join(paths) or 'direct'))

    summary = f'show=3 hide=1 dismiss_call={calls} close_request={signals} fatal=0 diagnostics='
    if len(lines) != 1 or not re.fullmatch(summary + '[0-9]+', lines[0]):
        raise ValueError('missing, extra, fatal or inconsistent trace')
    return results


if __name__ == '__main__':
    if len(sys.argv) != 2:
        sys.exit('usage: check.py receipt.txt')
    try:
        rows = check(Path(sys.argv[1]).read_bytes())
    except (ValueError, OSError) as exc:
        sys.exit(f'inconclusive: {exc}')
    for name, requests, callbacks, paths in rows:
        print(f'{name} dismiss={requests} callback={callbacks} path={paths}')
    sys.exit(10 if any(row[2] > 1 for row in rows) else 0)
