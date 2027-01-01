#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Check the vk215 initcall boundary against the two archived boot logs."""
from collections import defaultdict
import csv
import gzip
import hashlib
import re
import struct
import tempfile
from pathlib import Path

import libfdt
from scmi_lab import B01, ROOT, SAMPLE, command, digest, dt_tables, inputs, read_levels, require

PRIVATE = ROOT / 'device/out/daily-elden-20261230T044140Z-hw/parent'
CASES = {
    'nowdt': ('diag/nowdt/diag-boot.img', 'diag/nowdt/diag-kernel-boot.log',
              '547e85a09fadf25ed15c1e364990eb0b3fb5b861786eab388b3c6fb56ec46985'),
    'last': ('nowdt-test/boot-vk215-nowdt.img', 'nowdt-test/candidate-w/node/dmesg.txt',
             'df0219eaf87b3318621aa693d0d845ff008b672600c7e8b88a5c8d3f3290c0ef'),
}
CALLS = ('dt_cpufreq_platdrv_init', 'scmi_cpufreq_drv_init', 'scmi_mailbox_driver_init',
         'scmi_driver_init', 'smccc_soc_init', 'qcom_icc_bcm_voter_driver_init')


def check_order(image, symbols):
    def unique(name):
        addr, = symbols[name]
        return addr

    base = unique('_text')
    prev = base
    # Many SoCs have a static qnoc_driver_init. Select the SM8750 *slot*
    # by module name, then resolve its pointer, not the last nm match.
    for fn in ('qnoc_driver_init', *CALLS):
        qnoc = fn == 'qnoc_driver_init'
        level = 1 if qnoc else 6
        prefix = '__initcall__kmod_qnoc_sm8750__' if qnoc else '__initcall__'
        key, = [k for k in symbols if k.startswith(prefix) and k.endswith(f'_{fn}{level}')]
        entry = unique(key)
        require(prev < entry and unique(f'__initcall{level}_start') <= entry < unique(f'__initcall{level+1}_start'),
                fn + ' order')
        offset = entry - base
        target = entry + struct.unpack_from('<i', image, offset)[0]
        require(target in symbols[fn] and (qnoc or len(symbols[fn]) == 1), fn + ' PREL32')
        label = 'sm8750:' + fn if qnoc else fn
        print(f'initcall{level} slot=0x{offset:08x} dest=0x{target-base:08x} {label}')
        prev = entry


def timeline(text):
    t1 = r'^\[\s*(\d+\.\d+)\]\s*\[\s*T1\] '
    matches = re.findall(t1 + r'cpu cpu(\d+): \[(\d+)\]\[NCC(\d+)\]: Failed to add OPP\[0\] (\d+)$', text, re.M)
    require([row[1:] for row in matches] == [(str(i), str(int(i >= 6)), str(int(i >= 6)),
                                             '384000000' if i < 6 else '1017600000') for i in range(8)], 'OPP[0]')
    reg, = re.findall(t1 + r'scmi-cpufreq .*: scmi_cpufreq_probe: registering cpufreq failed, err: -19$', text, re.M)
    marker, = re.findall(t1 + r'SMCCC: SOC_ID: ARCH_SOC_ID not implemented, skipping \.\.\.\.$', text, re.M)
    task = r'^\[\s*(\d+\.\d+)\]\s*\[\s*T\d+\] '
    clocks = re.findall(task + r'cpu cpu(\d+): cpufreq_init: failed to get clk: -2$', text, re.M)
    require([cpu for _, cpu in clocks] == ['0'] * 6 + ['6'] * 2, 'generic clock failures')
    generic, = re.findall(task + r'cpufreq-dt cpufreq-dt: failed register driver: -19$', text, re.M)
    times = [float(r[0]) for r in matches] + [float(reg), float(marker)]
    times.extend(float(stamp) for stamp, _ in clocks)
    times.append(float(generic))
    require(all(a < b for a, b in zip(times, times[1:])), 'SMCCC marker order')
    print(f'T1 OPP[0] x8 {matches[0][0]}..{matches[-1][0]} register=-19@{reg} SMCCC@{marker} '
          f'clk=-2 x8 {clocks[0][0]}..{clocks[-1][0]} generic=-19@{generic}')


def boot_dt(blob, sha):
    def u32(off):
        return struct.unpack_from('<I', blob, off)[0]
    require(blob[:8] == b'ANDROID!' and u32(40) == 2 and u32(36) == 4096 and u32(1632) == 0, 'boot v2')
    start = 4096
    kernel = gzip.decompress(blob[start:start+u32(8)])
    require(hashlib.sha256(kernel).hexdigest() == sha, 'Image mismatch')
    start += sum((u32(off) + 4095) & ~4095 for off in (8, 16, 24))
    return libfdt.Fdt(blob[start:start+u32(1648)])


def main():
    paths, tree, uts = inputs()
    levels = read_levels(SAMPLE.read_text())
    sha = digest(paths['IMAGE'])
    with tempfile.TemporaryDirectory(dir=ROOT / 'device/out') as tmp:
        image = Path(tmp) / 'Image'
        command('aarch64-linux-gnu-objcopy', '-O', 'binary', '-R', '.note', '-R', '.note.gnu.build-id',
                '-R', '.comment', '-S', tree / 'vmlinux', image)
        require(digest(image) == sha, 'vmlinux is not the B01 image')
        print('Image', sha)
        nm = command('aarch64-linux-gnu-nm', '-n', tree / 'vmlinux', capture_output=True, text=True)
        symbols = defaultdict(list)
        for line in nm.stdout.splitlines():
            fields = line.split()
            if len(fields) == 3:
                symbols[fields[2]].append(int(fields[0], 16))
        check_order(image.read_bytes(), symbols)
    with (B01.parents[1] / 'vk215-regressions-20261230/rounds.tsv').open() as f:
        trials = {r['trial']: r for r in csv.DictReader(f, delimiter='\t')}
    tables = dt_tables(libfdt.Fdt(paths['DT'].read_bytes()), levels)
    for arm, (img, log, expected_log) in CASES.items():
        img, log = PRIVATE / img, PRIVATE / log
        require(digest(img) == trials[arm]['image_sha256_at_boot'], 'image identity')
        require(digest(log) == expected_log, 'log identity')
        text = log.read_text()
        require('Linux version ' + uts + ' ' in text and 'initcall_blacklist=' not in text, 'kernel identity')
        print(arm, 'boot', digest(img), 'log', digest(log))
        require(dt_tables(boot_dt(img.read_bytes(), sha), levels) == tables, 'DT mismatch')
        timeline(text)
        for line in text.splitlines():
            if any(token in line for token in ('Failed to add OPP[0]', 'scmi_cpufreq_probe: registering',
                                                'SMCCC: SOC_ID: ARCH_SOC_ID not implemented',
                                                'cpufreq_init: failed to get clk:', 'cpufreq-dt: failed register')):
                print(line)


if __name__ == '__main__':
    main()
