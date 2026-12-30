#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Validate the effective schema, including diagnostics that exit with status 0."""
import argparse
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('bindings', type=Path, help='built Documentation/devicetree/bindings')
parser.add_argument('--board', type=Path, help='also require a clean board DTB')
args = parser.parse_args()
node = '/example-0/usb-hs-mux'
ports = node + '/ports'
flag = 'usb-role-switch'
example = args.bindings / 'usb/usb-hs-mux.example.dtb'
schema = args.bindings / 'processed-schema.json'
failures = []


def check(label, dtb, diagnostic=None):
    result = subprocess.run(['dt-validate', '-s', schema, '-l', 'usb/usb-hs-mux.yaml', dtb],
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, check=True)
    message = result.stdout.strip().replace(str(dtb), dtb.name)
    ok = re.search(diagnostic, message) if diagnostic else not message
    print(f'{"PASS" if ok else "FAIL"} {label}: rc={result.returncode} '
          f'{message.splitlines()[0] if message else "no diagnostics"}')
    if not ok:
        failures.append(label)


check('example', example)
if args.board:
    compatible = subprocess.check_output(['fdtget', args.board, '/usb-hs-mux', 'compatible'], text=True)
    if compatible.strip() != 'usb-hs-mux':
        raise SystemExit(f'Unexpected /usb-hs-mux compatible: {compatible.strip()!r}')
    check('board', args.board)
with tempfile.TemporaryDirectory() as work:
    dtb = Path(work) / 'case.dtb'
    for name, pattern, mutations in [
        ('extra port', r'port@3', [('-c', ports + '/port@3'), ('', ports + '/port@3', 'reg', '3'),
                                   ('-c', ports + '/port@3/endpoint')]),
        ('wrong reg', r'port@1.*reg|reg.*expected', [('', ports + '/port@1', 'reg', '2')]),
        ('missing endpoint', r'endpoint.*required', [('-r', ports + '/port@2/endpoint')]),
        ('missing flag', r'usb-role-switch.*required', [('-d', node, flag)]),
        ('u32 flag', r'usb-role-switch.*error for type flag', [('', node, flag, '42')]),
        ('string flag', r'usb-role-switch.*error for type flag', [('-ts', node, flag, 'arg')]),
    ]:
        shutil.copyfile(example, dtb)
        for option, *values in mutations:
            subprocess.run(['fdtput', *([option] if option else []), dtb, *values], check=True)
        check(name, dtb, pattern)
if failures:
    raise SystemExit('Failed: ' + ', '.join(failures))
