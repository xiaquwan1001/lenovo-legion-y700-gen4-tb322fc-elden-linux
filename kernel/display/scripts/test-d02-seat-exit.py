#!/usr/bin/env python3
"""H09/QEMU only: change the controller's exit *after* it sent its verdict."""
import os
from pathlib import Path
import runpy
import signal
import sys
import time

if not __debug__ or not Path('/in/suite').is_file():
    raise SystemExit('private seat only')
seat = runpy.run_path('/test/d02-seat.py')  # also enforces sandbox and uid checks
fault = sys.argv.pop(1)


def inject(*args):
    rc = seat['controller'](*args)
    assert rc in (0, 65) and Path('final').is_file()
    print('after final:', fault, 'expected', rc, flush=True)
    if fault == 'exit-error':
        return 77
    if fault == 'exit-signal':
        os.kill(os.getpid(), signal.SIGKILL)
    if fault == 'exit-mismatch':
        return 65 - rc
    assert fault == 'exit-delay'
    time.sleep(3.65)
    return rc


try:
    sys.exit(seat['main'](inject))
except (seat['SessionLost'], ValueError, OSError) as exc:
    print('unconfirmed:', exc, flush=True)
    sys.exit(75)
