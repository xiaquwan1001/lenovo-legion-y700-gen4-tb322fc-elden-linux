#!/usr/bin/env python3
"""D00: inject TERM exactly when the foreground status becomes available."""
import os
from pathlib import Path
import runpy
import signal
import subprocess as sp
import sys
from unittest.mock import patch


HERE = Path(__file__).resolve()
GUEST = Path('/in/interrupt')


def guest():
    fixture = runpy.run_path('/in/d00')
    check = fixture['check']
    check(fixture['inside'](), 'sandbox missing')
    launch = runpy.run_path(str(Path('/in') / fixture['ENTRY']))
    check(launch['no_children'](), 'unexpected child before test')
    for sig in launch['SIGNALS']:
        signal.signal(sig, launch['interrupt'])

    # Exercise the wait and the actual exit-code policy, not the scheduler.
    poll = sp.Popen.poll
    for status, accept in [(0, (0,)), (1, (0, 1)), (255, (0, 255)), (37, (0,))]:
        for interrupt in (False, True):
            seen = []

            def at_exit(proc):
                code = poll(proc)
                if code is not None and not seen:
                    seen.append(code)
                    if interrupt:
                        signal.raise_signal(signal.SIGTERM)
                return code

            with patch.object(sp.Popen, 'poll', at_exit):
                result = launch['timed'](['/bin/sh', '-c', f'exit {status}'], {}, (), 3,
                                         sp.DEVNULL, sp.DEVNULL, lambda: 5, accept)
            expected = 143 if interrupt and status in accept else status
            check(seen == [status] and result == expected and launch['no_children'](),
                  (status, interrupt, seen, result, expected))
            print(f'child={status} TERM={int(interrupt)} result={result}')


if __name__ == '__main__':
    if HERE == GUEST:
        guest()
    else:
        sandbox = runpy.run_path(str(HERE.with_name('test-daily-d00.py')))['sandbox']
        os.chdir(HERE.parents[3])  # Resolve the fixture's repo-relative allowlist.
        cmd = sandbox(Path.cwd())
        flags = '-IOB' if sys.flags.optimize else '-IB'
        sp.run([*cmd, '--ro-bind', str(HERE), str(GUEST), 'python3', flags, str(GUEST)],
               check=True, stdin=sp.DEVNULL, timeout=20)
