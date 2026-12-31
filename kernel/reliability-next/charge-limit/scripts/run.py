#!/usr/bin/env python3
"""Run selected, pinned Linux C paths with a synchronous host transport stub."""
import argparse
import os
from pathlib import Path
import subprocess
import tempfile

HERE = Path(__file__).resolve().parent
BATT = 'drivers/power/supply/qcom_battmgr.c'
CORE = 'drivers/usb/dwc3/core.c'
# Commit, unmodified battmgr and DWC3 core blob IDs. Never build the checkout.
PINS = {
    'D': ('69c52fc0380212b626d5ee5d3fe4b1ee96a75790',
          '70f7720d9963f2d806c68cf88b184189be3d9d17', 'd7d250389ad2d437b3449d5e30801ba1af261940'),
    'W': ('9766fd32f9030364d00c436628d95874263870c5',
          '4cc55b0e4544ae8a4031856fa1fa66eef2f4d95f', '5adebbd3f956c0615239a2c09e96c5d3b9263316'),
    'T': ('f69035c81d74357401522b7e4275fa6d7f482a85',
          '9015e735941de74702c219aa0bddfc384946ad02', '46d793d20576cf932d89874dc52c498b5ddf44ba'),
}


def source(repo, rev, path, blob):
    def git(*args):
        return subprocess.check_output(['git', '--no-lazy-fetch', '--no-replace-objects',
                                        '-C', repo, *args], text=True)
    if git('rev-parse', '--verify', f'{rev}:{path}').strip() != blob:
        raise SystemExit(f'unexpected blob: {rev}:{path}')
    return git('cat-file', 'blob', blob)


def block(src, start):
    """Top-level C definition ending at an unindented closing brace."""
    i = src.index('\n' + start) + 1
    return src[i:src.index('\n', src.index('\n}', i) + 2)] + '\n'


def extract(tmp, variant, b, core):
    types = [block(b, 'struct qcom_battmgr_' + name + ' {')
             for name in ('usb', 'enable_request', 'property_request')]
    (tmp / 'types.h').write_text(''.join(types))
    funcs = [block(b, 'static const u8 sm8350_usb_prop_map')]
    for name in ('request', 'request_property', 'usb_sm8350_update', 'usb_get_property',
                 'set_usb_current_limit', 'usb_set_property'):
        if name != 'set_usb_current_limit' or variant != 'T':
            funcs.append(block(b, 'static int qcom_battmgr_' + name + '('))
    for name in ('enable_worker', 'pdr_notify'):
        funcs.append(block(b, 'static void qcom_battmgr_' + name + '('))

    # Keep the common length gate, USB cases, notification and completion tail.
    # T handles SET in the notification group. Drop battery and wireless cases.
    cb = block(b, 'static void qcom_battmgr_sm8350_callback(')
    usb = 'GET' if variant == 'T' else 'SET'
    funcs += [cb[:cb.index('\tcase BATTMGR_BAT_PROPERTY_GET:')],
              cb[cb.index('\tcase BATTMGR_USB_PROPERTY_' + usb + ':'):
                 cb.index('\tcase BATTMGR_WLS_PROPERTY_GET:')],
              cb[cb.index('\tcase BATTMGR_REQUEST_NOTIFICATION:'):],
              block(core, 'static void dwc3_vbus_draw_work(')]
    (tmp / 'driver.h').write_text(''.join(funcs))


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--repo', type=Path, default=HERE.parents[2] / 'cache/src/elden-75-window',
                   help='local Git repository with all three pinned commits')
    args = p.parse_args()
    # mkdtemp, including cc scratch files; remove on success and on test failure.
    # -Wno-unused-variable: the shared callback declares val for a dropped battery case.
    with tempfile.TemporaryDirectory(prefix='icl-') as work:
        tmp = Path(work)
        for variant, (rev, battery, dwc3) in PINS.items():
            print(variant, rev[:12], flush=True)
            extract(tmp, variant, source(args.repo, rev, BATT, battery),
                    source(args.repo, rev, CORE, dwc3))
            subprocess.run(['cc', '-std=c11', '-Wall', '-Werror', '-Wno-unused-variable',
                            f'-DREV_{variant}', '-I', tmp, HERE / 'replay.c', '-o', 'test'],
                           cwd=tmp, env=dict(os.environ, TMPDIR=work), check=True)
            subprocess.run([tmp / 'test'], cwd=tmp, check=True)


if __name__ == '__main__':
    main()
