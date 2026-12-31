#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Exercise the same downstream flash driver before/after the local stop patch."""
import argparse
import os
from pathlib import Path
import subprocess
import tempfile

HERE = Path(__file__).resolve().parent
SRC = HERE.parents[2] / 'cache/src'
DRIVER = Path('drivers/leds/flash/leds-qcom-flash.c')
PATCH = HERE.parent / 'patches/0001-qcom-flash-retry-stop.patch'
BLOB = 'd8bd7ff1e89b03f24aa43688e4a957200482a108'


def git(repo, *args):
    return subprocess.check_output(['git', '--no-lazy-fetch', '--no-replace-objects',
                                    '-C', repo, *args], text=True).strip()


def extract(tmp, src):
    def section(start, end):
        i = src.index(start)
        return src[i:src.index(end, i)]

    types = section('#define FLASH_REVISION_REG', 'static const struct reg_field')
    types += section('struct qcom_flash_data {', '/* The board thermistor')
    (tmp / 'types.h').write_text(types)

    # Keep the complete transitions, including their error labels and callbacks.
    code = section('static int qcom_flash_check_ntc(', 'struct qcom_flash_supply_match')
    code += section('static int set_flash_mitigation(', 'static int qcom_flash_brightness_set(')
    code += section('static int qcom_flash_strobe_set(', 'static int qcom_flash_fault_get(')
    code += section('static int qcom_flash_led_brightness_set(', 'static const struct led_flash_ops')
    code += section('static int qcom_flash_external_strobe_set(', 'static enum led_brightness\n')
    # Use the driver's actual conditional/unconditional work registration.
    init = section('\t\tflash->ops = &qcom_flash_ops;', '\tflash->led_cdev.flags |= LED_CORE')
    code += '''static int init_work(struct qcom_flash_led *led)
{
    struct qcom_flash_data *flash_data = led->flash_data;
    int rc;
    (void)flash_data;
''' + init.split('\n\t}\n', 1)[1] + '\treturn 0;\n}\n'
    (tmp / 'driver.h').write_text(code)


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--daily', type=Path, default=SRC / 'mail-schedule-linux')
    p.add_argument('--window', type=Path, default=SRC / 'elden-75-window')
    p.add_argument('--cc', default='cc', help='host C compiler (default: cc)')
    p.add_argument('--sanitize', action='store_true', help='optimized ASan/UBSan run (use --cc clang)')
    args = p.parse_args()
    flags = ['-O0']
    if args.sanitize:
        flags = ['-O2', '-fsanitize=address,undefined', '-fno-sanitize-recover=all']
    for repo, commit in [
        (args.daily, '69c52fc0380212b626d5ee5d3fe4b1ee96a75790'),
        (args.daily, '5cedc06ef711fef3d1fe7f1d0ebad79a466f3273'),
        (args.window, '9766fd32f9030364d00c436628d95874263870c5'),
    ]:
        if git(repo, 'rev-parse', '--verify', f'{commit}:{DRIVER}') != BLOB:
            raise SystemExit(f'unexpected flash source: {commit}')
        print(commit[:12], BLOB, flush=True)

    with tempfile.TemporaryDirectory(prefix='flash-stop-') as work:
        tmp = Path(work)
        source = tmp / DRIVER
        source.parent.mkdir(parents=True)
        source.write_bytes(subprocess.check_output(['git', '--no-lazy-fetch', '--no-replace-objects',
                                                    '-C', args.daily, 'cat-file', 'blob', BLOB]))
        for patched in (0, 1):
            if patched:
                git(tmp, 'apply', '--no-index', '--whitespace=error', '--include=' + str(DRIVER), PATCH)
            blob = git(tmp, 'hash-object', DRIVER)
            if (not patched and blob != BLOB) or (patched and blob == BLOB):
                raise SystemExit('unexpected source or skipped patch')
            print('candidate' if patched else 'baseline', blob, flush=True)
            extract(tmp, source.read_text())
            subprocess.run([args.cc, '-std=gnu11', '-Wall', '-Werror', *flags, '-I', tmp,
                            f'-DPATCHED={patched}', HERE / 'stop.c', '-o', 'test'],
                           cwd=tmp, env=dict(os.environ, TMPDIR=work), check=True)
            subprocess.run([tmp / 'test'], cwd=tmp, check=True)


if __name__ == '__main__':
    main()
