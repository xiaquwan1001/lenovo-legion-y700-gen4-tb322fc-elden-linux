#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Apply the lab patch to a temporary copy of S1 and exercise its actual C paths."""
import argparse
import hashlib
import os
from pathlib import Path
import runpy
import subprocess
import tempfile

HERE = Path(__file__).resolve().parent
BASE = 'd369dafbe5e4a262f19df396cfe648a32e539383'
PATCH = HERE.parent / 'patches/h2-held-a/0001-dwc3-h2-lab.patch'


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--tree', required=True, type=Path, help='git tree with the S1 commit')
    ap.add_argument('--patch', type=Path, default=PATCH)
    ap.add_argument('--followup', type=Path, help='optional H2-C delta on top of --patch')
    ap.add_argument('--inject', type=Path, help='C1 lab injection patch on top of --followup')
    ap.add_argument('--stress', action='store_true', help='run H2-C host stress instead of the 57 H2-A cases')
    ap.add_argument('--sanitize', action='store_true', help='instrument the host fixture with ASan/UBSan')
    args = ap.parse_args()
    if args.inject and not args.followup:
        ap.error('--inject requires --followup')
    patch = args.patch.resolve()
    lib = runpy.run_path(str(HERE / 'hs-mux-h2-dd-interface.py'))
    groups, files = lib['GROUPS'], lib['FILES']
    groups['inlines.inc'] += [('core_h', 'static inline bool dwc3_h2_blocked'),
                              ('core_h', 'static inline bool dwc3_h2_no_start'),
                              ('udc', 'static inline bool usb_udc_h2_blocked')]
    groups['dwc.inc'] += [('gadget', 'static int dwc3_h2_' + f + '(')
                          for f in ('arm', 'quiet', 'finish', 'prepare', 'end')]
    groups['dwc.inc'] += [('gadget', 'int dwc3_h2_command('),
                          ('core', 'static int __dwc3_queue_mode('),
                          ('core', 'int dwc3_set_role('), ('core', 'int dwc3_set_mode(')]
    groups['udc.inc'] += [('udc', 'int usb_gadget_h2_hold('), ('udc', 'int usb_gadget_h2_release(')]
    print(f'SOURCE commit={BASE} patch_sha256={hashlib.sha256(patch.read_bytes()).hexdigest()}')
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        paths = set(files.values()) | {'include/linux/usb/gadget.h'} | {
            'drivers/usb/dwc3/' + name for name in ('Kconfig', 'debugfs.c', 'drd.c', 'io.h', 'ep0.c')}
        for path in sorted(paths):
            dest = root / path
            dest.parent.mkdir(parents=True, exist_ok=True)
            dest.write_bytes(subprocess.check_output(['git', '-C', str(args.tree), 'show', f'{BASE}:{path}']))
        subprocess.run(['git', 'apply', '--no-index', '--whitespace=error', str(patch)], cwd=root, check=True)
        if args.followup:
            delta = args.followup.resolve()
            print(f'FOLLOWUP sha256={hashlib.sha256(delta.read_bytes()).hexdigest()}')
            subprocess.run(['git', 'apply', '--no-index', '--whitespace=error', str(delta)], cwd=root, check=True)
            groups['inlines.inc'].append(('udc', 'static bool usb_udc_h2_vbus('))
        if args.inject:
            inject = args.inject.resolve()
            print(f'INJECT sha256={hashlib.sha256(inject.read_bytes()).hexdigest()}')
            subprocess.run(['git', 'apply', '--no-index', '--whitespace=error', str(inject)], cwd=root, check=True)
            groups['udc.inc'].append(('udc', 'int usb_gadget_h2_notify('))
            if args.stress:
                files['debugfs'] = 'drivers/usb/dwc3/debugfs.c'
                groups['teardown.inc'] = [
                    ('debugfs', 'void dwc3_h2_debug_exit('),
                    ('gadget', 'static void dwc3_gadget_async_callbacks('),
                ]
        src = {key: (root / path).read_text() for key, path in files.items()}
        hdr = src['core_h']
        start = hdr.index('enum dwc3_h2_state {')
        types = hdr[start:hdr.index('};', start) + 2] + '\n'
        if args.followup:
            udc = src['udc']
            start = udc.index('enum h2_vbus_op {')
            types += udc[start:udc.index('};', start) + 2] + '\n'
        (root / 'h2-lab.inc').write_text(types)
        for inc, entries in groups.items():
            bodies = [lib['extract_function'](src[key], signature) for key, signature in entries]
            (root / inc).write_text('\n\n'.join(bodies) + '\n')
        binary = root / 'held'
        extra = ['-DH2_STRESS'] if args.stress else []
        if args.inject:
            extra.append('-DH2_INJECT')
        if args.sanitize:
            extra += ['-fsanitize=address,undefined', '-fno-sanitize-recover=all',
                      '-fno-omit-frame-pointer', '-no-pie']
        subprocess.run([os.getenv('HOST_CC', 'cc'), '-std=gnu11', '-O2', '-Wall', '-Werror', *extra,
                        '-Wno-unused-parameter', '-Wno-unused-variable', '-Wno-unused-but-set-variable',
                        '-Wno-missing-braces', '-I', str(root), str(Path(__file__).with_suffix('.c')),
                        '-o', str(binary)], check=True)
        print('COMPILED functions_extracted=' + str(sum(map(len, groups.values()))), flush=True)
        raise SystemExit(subprocess.run([str(binary)]).returncode)


if __name__ == '__main__':
    main()
