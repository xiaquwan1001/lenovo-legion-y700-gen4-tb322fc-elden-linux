#!/usr/bin/env python3
"""Optional format check: replay synthetic events through evtest 1.36 in a private /dev.

No uinput, host input devices, real ioctl recordings, or D02 acceptance output.
--prefix is either /usr or the usr directory of privately unpacked amd64 packages.
"""
import argparse
from decimal import Decimal
from pathlib import Path
import re
import runpy
import struct
import subprocess
import tempfile

HERE = Path(__file__).resolve().parent
FIXTURE = runpy.run_path(str(HERE / 'test-d02-touch.py'))
TOUCH = runpy.run_path(str(HERE / 'd02-touch.py'))
DEV = '/dev/input/event19'


def prepare(root):
    (root / 'device').write_text(f'''P: {FIXTURE['PATH']}/event19
N: input/event19
E: DEVNAME={DEV}
E: ID_INPUT=1
E: ID_INPUT_TOUCHSCREEN=1
E: MAJOR=13
E: MINOR=83
E: SUBSYSTEM=input
A: dev=13:83
''')
    name = b'NVTCapacitiveTouchScreen\x00'
    with (root / 'ioctl').open('w') as out:
        def emit(code, data, result=0):
            print(code, result, data.hex().upper(), file=out)
        emit('EVIOCGVERSION', struct.pack('<I', 0x10001))
        emit('EVIOCGID', struct.pack('<4H', 0x1c, 0, 0, 0))
        emit('EVIOCGNAME(0)', name.ljust(256, b'\0'), len(name))
        for typ, bits in [(0, 11), (1, 1 << 330), (3, 0x661800001000003)]:
            emit(f'EVIOCGBIT({typ})', bits.to_bytes(96, 'little'), 96 if typ == 1 else 8)
        # 1.36 requests sizeof(unsigned long[INPUT_PROP_MAX]), NOT the
        # returned bitmap length. umockdev matches the actual ioctl size.
        emit('EVIOCGPROP(0)', (2).to_bytes(31 * 8, 'little'), 8)
        for axis, (_, maximum) in FIXTURE['AXES'].items():
            code = f'EVIOCGABS({axis})' if axis else 'EVIOCGABS'
            emit(code, struct.pack('<6i', 2 if axis == 47 else 0, 0, maximum, 0, 0, 0))
    with (root / 'events').open('w') as out:
        for line in FIXTURE['trace']().splitlines():
            if not line.startswith('Event: '):
                continue
            stamp, detail = line.removeprefix('Event: time ').split(', ', 1)
            if 'SYN_REPORT' in detail:
                typ = code = value = 0
            else:
                typ, code, value = map(int, re.findall(r'-?\d+', detail))
            print(f'E: {stamp} {typ:04x} {code:04x} {value}', file=out)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--prefix', type=Path, default=Path('/usr'))
    prefix = parser.parse_args().prefix.resolve(strict=True)
    with tempfile.TemporaryDirectory() as name:
        root = Path(name)
        prepare(root)
        argv = ['bwrap', '--unshare-all', '--die-with-parent', '--new-session', '--clearenv',
                '--cap-drop', 'ALL', '--ro-bind', '/usr', '/usr', '--proc', '/proc', '--dev', '/dev',
                '--symlink', 'usr/lib', '/lib', '--symlink', 'usr/lib64', '/lib64', '--tmpfs', '/tmp',
                '--ro-bind', str(prefix / 'lib/x86_64-linux-gnu'), '/mock/lib',
                '--ro-bind', str(prefix / 'bin/umockdev-run'), '/mock/bin/umockdev-run',
                '--ro-bind', str(prefix / 'bin/evtest'), '/mock/bin/evtest',
                '--ro-bind', name, '/in', '--chdir', '/in', '--setenv', 'LD_LIBRARY_PATH', '/mock/lib',
                '--setenv', 'PATH', '/mock/bin:/usr/bin', '--setenv', 'LC_ALL', 'C',
                '--setenv', 'HOME', '/tmp', '--setenv', 'USER', 'fixture',
                'umockdev-run', '-d', 'device', '-i', DEV + '=ioctl', '-e', DEV + '=events', '--',
                'gnutimeout', '-k', '1', '6', 'evtest', DEV]
        result = subprocess.run(argv, stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=12)
        if result.returncode != 124 or result.stderr:
            raise SystemExit(f'isolated evtest exit {result.returncode}: {result.stderr[:500]}')
        lines = result.stdout.splitlines()
        gestures = list(TOUCH['gestures'](iter(lines), Decimal(1900000000), Decimal(1900000120)))
        for target, (frames, release) in zip(TOUCH['TARGETS'], gestures, strict=True):
            TOUCH['measure'](target, frames, release)
        print('evtest synthetic only:', len(lines), 'lines,', len(gestures), 'gestures')


if __name__ == '__main__':
    main()
