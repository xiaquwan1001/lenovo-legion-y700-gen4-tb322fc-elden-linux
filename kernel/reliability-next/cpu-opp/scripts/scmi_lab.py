#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Replay vk212 SCMI levels against vk215 OPPs in diskless QEMU virt guests."""
import argparse
import gzip
import hashlib
import os
from pathlib import Path
import re
import shutil
import struct
import subprocess as sp
import sys

import libfdt

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
B01 = ROOT / 'kernel/build/reports/artifacts/daily-elden-20261230T044140Z/B01'
SAMPLE = HERE.parent / 'reports/artifacts/scmi-20270101/vk212.txt'
PATCH = HERE.parent / 'patches/0001-scmi-check-icc-before-registration.patch'
ARMS = ('ready', 'preloaded', 'late', 'preflight', 'no-icc', 'no-table', 'rollback', 'static',
        'auto', 'auto-guard', 'auto-dt', 'auto-guard-dt', 'rollback-guard', 'auto-big', 'auto-guard-big',
        'no-icc-guard', 'no-table-guard')
QEMU = ['qemu-system-aarch64', '-cpu', 'cortex-a72', '-m', '2048', '-smp', '8',
        '-display', 'none', '-nic', 'none', '-nodefaults', '-no-reboot']


def require(ok, msg):
    if not ok:
        raise ValueError(msg)


def digest(path):
    with path.open('rb') as f:
        return hashlib.file_digest(f, 'sha256').hexdigest()


def command(*args, **kwargs):
    return sp.run(args, check=True, **kwargs)


def inputs():
    meta = dict(line.split('\t', 1) for line in (B01 / 'identity.tsv').read_text().splitlines())
    paths = {}
    for key in ('DT', 'IMAGE', 'SLIM'):
        paths[key] = ROOT / meta[key]
        require(digest(paths[key]) == meta[key + '_SHA256'], key + ' hash')
    tree = paths['IMAGE'].parents[3]
    head = command('git', '-C', tree, 'rev-parse', 'HEAD', capture_output=True, text=True)
    require(head.stdout.strip() == meta['HEAD'], 'wrong B01 tree')
    config = [line.split()[0] for line in (B01 / 'SHA256SUMS.txt').read_text().splitlines()
              if line.endswith('  final.config')]
    require(config == [digest(tree / '.config')], '.config')
    require((tree / 'include/config/kernel.release').read_text().strip() == meta['UTS'], 'UTS')
    command('git', '-C', tree, 'diff', '--quiet', 'HEAD', '--')
    return paths, tree, meta['UTS']


def read_levels(text):
    lines = text.splitlines()
    require(len(lines) >= 3 and lines[0].split()[:3] == [
        'board', '7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb', '_b'], 'board')
    require(lines[-2:] == ['end same-boot pstore-empty', 'restore\tlinux_b\tsame-boot\tscratch-absent'], 'restore')
    require([s for s in lines if s.startswith('cpu ')] == [
        f'cpu cpu{i} policy{0 if i < 6 else 6} no-opp-no-icc' for i in range(8)], 'mapping')
    require(not any(s.startswith('request ') for s in lines), 'unexpected CPU vote')
    require(all(re.match(r'^(?:(?:policy|opp|ticks|current) [06] |cpu |node )', s) for s in lines[1:-2]),
            'unexpected sample line')
    nodes = [s.split()[1:] for s in lines if s.startswith('node ')]
    require(all(len(row) == 3 and all(v.isdigit() for v in row[1:]) for row in nodes), 'ICC totals')
    require(sorted(row[0].split('@')[0] for row in nodes) == ['chm_apps', 'ebi', 'llcc_mc', 'qns_llcc'],
            'ICC nodes')
    result = []
    for cpu in (0, 6):
        def rows(kind):
            return [s.split()[2:] for s in lines if s.startswith(f'{kind} {cpu} ')]
        pol = {k: v for k, *v in rows('policy')}
        require(len(pol) == len(rows('policy')) == 8 and pol['scaling_driver'] == ['scmi']
                and pol['boost'] == ['0'] and pol['scaling_governor'] == ['schedutil'], 'policy')
        require(pol['related_cpus'] == ('0 1 2 3 4 5' if not cpu else '6 7').split(), 'mask')
        normal, boost = [list(map(int, pol['scaling_' + k + '_frequencies']))
                         for k in ('available', 'boost')]
        levels = normal + boost
        require(len(levels) == 16 and levels == sorted(set(levels)), 'levels')
        require([int(pol[k][0]) for k in ('scaling_min_freq', 'scaling_max_freq')] ==
                [normal[0], normal[-1]], 'limits')
        require([(int(k), int(v) >= 0) for k, v in rows('ticks')] == [(k, True) for k in levels], 'stats')
        expect = [[str(k * 1000), str(k), 'Y', 'Y', 'Y' if k in boost else 'N', 'no-path'] for k in levels]
        require(sorted(rows('opp')) == sorted(expect), 'OPP data')
        require([(int(i), int(v) in normal) for i, v in rows('current')] ==
                [(i, True) for i in range(1, 7)], 'current')
        result.append((normal, boost))
    return result


def dt_tables(dt, levels):
    result = []
    def get(name, key):
        return dt.getprop(dt.path_offset(name), key)

    voter = get('/soc@0/rsc@16500000/bcm-voter', 'phandle')
    require(get('/soc@0/rsc@16500000/bcm-voter', 'compatible').as_str() == 'qcom,bcm-voter', 'voter')
    for name, compatible in [('/soc@0/interconnect@24100000', 'gem-noc'), ('/interconnect-1', 'mc-virt')]:
        require(get(name, 'compatible').as_str() == 'qcom,sm8750-' + compatible, name)
        require(get(name, '#interconnect-cells').as_uint32() == 2 and get(name, 'qcom,bcm-voters') == voter,
                'voter link')
    require(get('/firmware/scmi/protocol@13', '#power-domain-cells').as_uint32() == 1, 'perf cells')
    gem, mc = [get(n, 'phandle').as_uint32() for n in ('/soc@0/interconnect@24100000', '/interconnect-1')]
    for cpu, (normal, boost) in zip((0, 6), levels):
        name = f'/opp-table-cpu{cpu}'
        require(get(name, 'compatible').as_str() == 'operating-points-v2' and not get(name, 'opp-shared'), name)
        for addr in (range(0, 0x600, 0x100) if not cpu else (0x10000, 0x10100)):
            n = f'/cpus/cpu@{addr:x}'
            require(get(n, 'operating-points-v2') == get(name, 'phandle'), 'sharing')
            require(get(n, 'interconnects').as_uint32_list() == [gem, 2, 3, gem, 15, 3, mc, 0, 3, mc, 1, 3], 'endpoints')
            domains = get(n, 'power-domains').as_uint32_list()
            psci = dt.node_offset_by_phandle(domains[0])
            require(dt.getprop(psci, '#power-domain-cells').as_uint32() == 0 and
                    get(n, 'power-domain-names').as_stringlist() == ['psci', 'perf'] and domains[1:] ==
                    [get('/firmware/scmi/protocol@13', 'phandle').as_uint32(), int(cpu != 0)], 'domain')
            require(dt.getprop(dt.path_offset(n), 'clocks', quiet=(libfdt.NOTFOUND,)) == -libfdt.NOTFOUND,
                    'unexpected CPU clock')
        table = []
        off = dt.first_subnode(dt.path_offset(name))
        while off >= 0:
            hz = dt.getprop(off, 'opp-hz').as_uint64()
            a, b = dt.getprop(off, 'opp-peak-kBps').as_uint32_list()
            require(a and b, 'zero peak')
            table.append((hz, a, b))
            off = dt.next_subnode(off, quiet=(libfdt.NOTFOUND,))
        require([r[0] for r in table] == [k * 1000 for k in normal], 'normal frequencies vs DT')
        print(f'policy{cpu} DT={len(table)} normal={len(normal)} extra_boost_kHz={boost}')
        result.append(table)
    return result


def guest_dt(base, tables, arm):
    dt = libfdt.Fdt(base)
    dt.resize(len(base) + 16384)
    dt.setprop_str(0, 'elden,opp-lab', arm)
    # Rebind the two paths and domain IDs, never boot virt with the board DT.
    gem, mc, perf, little, big = range(0x7100, 0x7105)
    for num, name in enumerate(('lab-gem', 'lab-mc', 'lab-perf', 'lab-little', 'lab-big'), gem):
        require(dt.node_offset_by_phandle(num, quiet=(libfdt.NOTFOUND,)) < 0, 'phandle collision')
        off = dt.add_subnode(0, name)
        dt.setprop_u32(off, 'phandle', num)
        if num == perf:
            dt.setprop_u32(off, '#power-domain-cells', 1)
        elif num < perf:
            dt.setprop_u32(off, '#interconnect-cells', 2)
        else:
            dt.setprop_str(off, 'compatible', 'operating-points-v2')
            dt.setprop(off, 'opp-shared', b'')
            for hz, a, b in reversed(tables[num - little]):
                child = dt.add_subnode(off, f'opp-{hz}')
                dt.setprop_u64(child, 'opp-hz', hz)
                dt.setprop(child, 'opp-peak-kBps', struct.pack('>II', a, b))
    # Match elden's zero-cell PSCI entry before the one-cell SCMI entry.
    for i in range(8):
        psci = big + 1 + i
        require(dt.node_offset_by_phandle(psci, quiet=(libfdt.NOTFOUND,)) < 0, 'phandle collision')
        off = dt.add_subnode(0, f'lab-psci{i}')
        dt.setprop_u32(off, 'phandle', psci)
        dt.setprop_u32(off, '#power-domain-cells', 0)
        off = dt.path_offset(f'/cpus/cpu@{i}')
        dt.setprop(off, 'power-domain-names', b'psci\0perf\0')
        dt.setprop(off, 'power-domains', struct.pack('>III', psci, perf, int(i >= 6)))
        if not arm.startswith(('no-table', 'rollback')):
            dt.setprop_u32(off, 'operating-points-v2', little if i < 6 else big)
        if not arm.startswith(('no-icc', 'rollback')) and (i >= 6 or not arm.endswith('-big')):
            dt.setprop(off, 'interconnects', struct.pack('>12I', gem, 2, 3, gem, 15, 3, mc, 0, 3, mc, 1, 3))
    dt.pack()
    return dt.as_bytearray()


def build(work, tree, levels, uts, guard):
    # Keep source slices in the private build directory. No edits in the B01 tree.
    work.mkdir()
    source = Path('drivers/cpufreq/scmi-cpufreq.c')
    if guard:
        (work / source).parent.mkdir(parents=True)
        shutil.copyfile(tree / source, work / source)
        command('patch', '-p1', '--batch', '--fuzz=0', '-i', PATCH, cwd=work, stdout=sys.stderr)
        blob = command('git', 'hash-object', work / source, capture_output=True, text=True)
        require(blob.stdout.strip() == '3054ad21ab669fc508d46f98585ae23f274def83', 'guard source')
    scmi = ((work if guard else tree) / source).read_text()
    perf = (tree / 'drivers/firmware/arm/scmi/perf.c').read_text()
    (work / 'scmi.inc').write_text(scmi[:scmi.index('static void scmi_cpufreq_remove')])
    (work / 'perf.inc').write_text(perf[perf.index('static int scmi_dvfs_device_opps_add('):
                                         perf.index('static int\nscmi_dvfs_transition_latency_get(')])
    with (work / 'levels.inc').open('w') as f:
        print('#define MAX_OPPS 64', file=f)
        for struct_name in ('scmi_opp', 'perf_dom_info'):
            pos = perf.index('struct ' + struct_name + ' {')
            print(perf[pos:perf.index('\n};', pos) + 3], file=f)
        print('static struct perf_dom_info domains[] = {', file=f)
        for i, (normal, boost) in enumerate(levels):
            print('{ .id = %d, .info.name = "NCC%d", .mult_factor = 1000UL,' % (i, i), file=f)
            print('.sustained_freq_khz = %d, .sustained_perf_level = %d,' % (normal[-1], normal[-1]), file=f)
            print('.opp_count = %d, .opp = {' % len(normal + boost), file=f)
            for k in normal + boost:
                print('{ .perf = %d },' % k, file=f)
            print('} },', file=f)
        print('};', file=f)
    shutil.copyfile(HERE / 'scmi-lab.c', work / 'scmi-lab.c')
    (work / 'Kbuild').write_text('obj-m := scmi-lab.o\n')
    env = dict(os.environ, KDIR=str(tree), JOBS='2', ELDEN_SLOT_STRICT='1', ELDEN_NO_SLOT='0',
               BUILD_SLOT_OWNER='elden:scmi-lab')
    command(ROOT / 'kernel/build/scripts/build-kernel.sh', 'M=' + str(work), 'modules', env=env, stdout=sys.stderr)
    magic = command('modinfo', '-F', 'vermagic', work / 'scmi-lab.ko', capture_output=True, text=True)
    require(magic.stdout.split()[0] == uts, 'module release')


def initramfs(work, slim):
    init = work / 'lab-init'
    init.write_text('''#!/bin/sh
export PATH=/bin
mount -t devtmpfs devtmpfs /dev
exec >/dev/ttyAMA0 2>&1
insmod /scmi-lab.ko && echo LAB-INSMOD-OK >/dev/kmsg
poweroff -f
''')
    init.chmod(0o755)
    cpio = command('cpio', '-o', '-H', 'newc', '--owner=0:0', cwd=work,
                   input=b'lab-init\nscmi-lab.ko\n', capture_output=True).stdout
    (work / 'lab.gz').write_bytes(gzip.compress(gzip.decompress(slim.read_bytes()) + cpio, mtime=0))


def boot(work, paths, tables, arm, uts):
    dtb = work / (arm + '.dtb')
    dtb.write_bytes(guest_dt((work / 'virt.dtb').read_bytes(), tables, arm))
    log = work / (arm + '.log')
    variant = 'guard' if 'guard' in arm or arm == 'preflight' else 'base'
    isolate = '' if arm.endswith('-dt') else 'initcall_blacklist=cpufreq_dt_platdev_init '
    with log.open('wb') as out:
        command(*QEMU, '-M', 'virt,acpi=off', '-serial', 'stdio', '-dtb', dtb,
                '-kernel', paths['IMAGE'], '-initrd', work / variant / 'lab.gz', '-append',
                'console=ttyAMA0,115200 loglevel=8 panic=-1 rdinit=/lab-init cpufreq.default_governor=performance '
                + isolate + 'dyndbg="func __dev_probe_failed +p"',
                timeout=60, stdout=out, stderr=sp.STDOUT)
    text = log.read_text()
    checked, rows = check_log(arm, text, tables, uts)
    print(arm, checked, rows[-1], flush=True)
    # Archive only the evidence consumed by the verifier, plus the full log's hash.
    selected = ('Linux version ', 'Machine model:', 'Run /lab-init', 'LAB ', 'LAB-INSMOD-OK', 'Power down',
                'initcall cpufreq_dt_platdev_init blacklisted', 'Failed to add OPP', 'Unable to get path',
                'Waiting for CPU', 'registering cpufreq failed', 'failed to get clk:', 'failed register driver:')
    excerpt = '\n'.join(s for s in text.splitlines() if any(k in s for k in selected))
    require(check_log(arm, excerpt, tables, uts) == (checked, rows), 'incomplete excerpt')
    return f'=== {arm} {digest(log)}\n{excerpt}\n'


def check_log(arm, text, tables, uts):
    log = arm + ': invalid guest log'
    require(arm in ARMS and all(text.count(s) == 1 for s in (
        'Linux version ' + uts + ' ', 'Machine model: linux,dummy-virt',
        'Run /lab-init as init process', 'LAB-INSMOD-OK', 'Power down')), log)
    require(text.count('initcall cpufreq_dt_platdev_init blacklisted') == int(not arm.endswith('-dt')), log)
    require(not re.search('WARNING:|Oops:|Kernel panic|BUG:|Call trace:', text), log)
    rows = [s.split('LAB ', 1)[1] for s in text.splitlines() if 'LAB ' in s]
    require(rows and rows[-1] == f'done {arm} ret=0', log)
    require(text.index('Run /lab-init') < text.index('LAB ') < text.index('LAB-INSMOD-OK') <
            text.index('Power down') and text.rindex('LAB ') < text.index('LAB-INSMOD-OK'), log)
    return verify(arm, text, rows, tables), rows


def verify(arm, text, rows, tables):
    """Reject a successful insmod or a matching headline with a missing witness."""
    guard = 'guard' in arm or arm == 'preflight'
    auto, generic = arm.startswith('auto'), arm.endswith('-dt')
    big = arm.endswith('-big')
    passes = 2 if arm == 'late' else int(auto and not guard)
    adds = [f'add cpu={i} domain={int(i >= 6)} ret=-517' for i in range(8)]
    success = ['add cpu=0 domain=0 ret=0', 'add cpu=6 domain=1 ret=0']
    masks = ['policy=0 related=0-5', 'policy=6 related=6-7']
    ready = not auto or guard
    expected = []
    if auto:
        if big and not guard:
            expected += [success[0], *adds[6:], 'probe=1 ret=0 add=3 failed=2',
                         'suppliers=1 attempts=1 bound=1 users=0,0', 'suppliers=2 attempts=1 bound=1 users=0,0',
                         masks[0]]
        elif guard:
            expected += ['probe=1 ret=-517 add=0 failed=0', 'probe=2 ret=-517 add=0 failed=0',
                         'suppliers=1 attempts=2 bound=0 users=0,0', *success,
                         'probe=3 ret=0 add=2 failed=0',
                         'suppliers=2 attempts=3 bound=1 users=' + ('2,2' if big else '4,4')]
        else:
            expected += [*adds, 'probe=1 ret=-19 add=8 failed=8', 'suppliers=1 attempts=1 bound=0 users=0,0',
                         'suppliers=2 attempts=1 bound=0 users=0,0']
    elif arm == 'static':
        for i, table in enumerate(tables):
            expected.extend(f'vote {i} {hz} {a} {b} {a} {b}' for hz, a, b in table)
            n = len(table)
            expected.append(f'table domain={i} count={n} matched={n} turbo=0 nonzero={2*n}')
        expected.append('final rates=384000000,1017600000 writes=64 votes=60')
    else:
        linked = arm in ('late', 'preflight')
        if linked:
            for i in (0, 1):
                if guard:
                    expected.append(f'stage={i} ret=-517 add=0 failed=0 users=0,0 writes={i} votes=0')
                else:
                    expected.extend(adds)
                    expected.append(f'stage={i} ret=-19 add=8 failed=8 users=0,0 writes={i*8} votes=0')
        writes = (17 if guard else 8) if linked else 0
        preload = arm == 'preloaded'
        with_paths = linked or arm in ('ready', 'preloaded')
        users = '4,4' if with_paths else '0,0'
        if not preload:
            expected.extend(success)
        expected.append(f'stage={2 if with_paths else 0} ret=0 add={0 if preload else 2} failed=0 '
                        f'users={users} writes={writes} votes=0')
        for i, table in enumerate(tables):
            n = len(table)
            count = n if preload else 16
            if preload:
                expected.extend(f'peak {i} {hz} {a} {b}' for hz, a, b in table)
            expected.append(f'table domain={i} count={count} matched={count} '
                            f'turbo={count-n} nonzero={2*n if preload else 0}')
            expected.append(f'sweep domain={i} matched={n} sets={n} icc_writes=0 nr_opp={0 if preload else 16}')
        expected.append(f'final rates=3532800000,4089600000 writes={writes} votes=0')
    if ready and arm != 'static':
        expected.extend(masks)
    expected.append(f'done {arm} ret=0')
    require(rows == expected, (arm, 'counter or sequence mismatch', rows))

    cpu_range = range(6, 8) if big else range(8)
    failures = re.findall(r'cpu cpu(\d+): \[(\d+)\]\[NCC(\d+)\]: Failed to add OPP\[(\d+)\] (\d+)', text)
    require(failures == [(str(i), str(int(i >= 6)), str(int(i >= 6)), '0',
                          '384000000' if i < 6 else '1017600000') for i in cpu_range] * passes, 'OPP first error')
    require(text.count('Failed to add OPP') == len(failures), 'unrecognized OPP failure')
    enodev = 0 if big else passes
    require(text.count('registering cpufreq failed') == text.count('registering cpufreq failed, err: -19') == enodev,
            'SCMI registration')
    clocks = re.findall(r'cpu cpu(\d+): cpufreq_init: failed to get clk: -2', text)
    require(text.count('cpufreq_init: failed to get clk:') == len(clocks) and
            clocks == (['0'] * 6 + ['6'] * 2 if generic else []), 'cpufreq-dt clocks')
    require(text.count('cpufreq-dt: failed register driver:') ==
            text.count('cpufreq-dt: failed register driver: -19') == int(generic), 'cpufreq-dt registration')
    before, after = text.split('Run /lab-init as init process')
    pattern = r'cpu cpu(\d+): error -EPROBE_DEFER: dev_pm_opp_of_find_icc_paths: Unable to get path(\d+)'
    early = re.findall(pattern, before)
    paths = re.findall(pattern, after)
    require(text.count('Unable to get path') == len(early) + len(paths), 'unexpected ICC error')
    # Generic cpufreq-dt may retry before insmod; it waits on CPU0 path 1
    # once more when GEM binds. All other defers belong to the SCMI lab.
    require(bool(early) == generic and all(p == ('0', '0') for p in early), 'early defer')
    lead = '6' if big else '0'
    probes = [(lead, '0'), (lead, '1')] if guard and (auto or arm == 'preflight') else []
    expected_paths = probes + [(str(i), str(j)) for j in range(passes) for i in cpu_range]
    if generic:
        expected_paths.append(('0', '1'))
    require(paths == expected_paths, 'defer locations')
    waits = 2 if guard and (auto or arm == 'preflight') else 0
    require(text.count('Waiting for CPU') == text.count(f'Waiting for CPU{lead} interconnects') == waits,
            'defer to driver core')
    path = 'generic+scmi' if generic else ','.join(f'cpu{c}:{p}' for c, p in paths) or '-'
    return f'first_failures={len(failures)} scmi_enodev={enodev} clk_enoent={len(clocks)} defer={path}'


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('work', type=Path, help='fresh directory under device/out')
    args = parser.parse_args()
    work = args.work.resolve()
    require(work.is_relative_to((ROOT / 'device/out').resolve()), 'output path')
    require(shutil.which('build-slot'), 'add host-budget to PATH for strict build slots')
    work.mkdir()
    paths, tree, uts = inputs()
    levels = read_levels(SAMPLE.read_text())
    for sample in ('vk212-check.txt', 'vk212-final.txt'):
        require(levels == read_levels(SAMPLE.with_name(sample).read_text()), 'sample disagreement')
    tables = dt_tables(libfdt.Fdt(paths['DT'].read_bytes()), levels)
    with (work / 'tables.tsv').open('w') as out:
        for i, table in enumerate(tables):
            for row in table:
                print(i, *row, sep='\t', file=out)
    for variant in ('base', 'guard'):
        build(work / variant, tree, levels, uts, variant == 'guard')
        initramfs(work / variant, paths['SLIM'])
    command(*QEMU, '-M', 'virt,acpi=off,dumpdtb=' + str(work / 'virt.dtb'))
    with (work / 'guests.txt').open('w') as out:
        for arm in ARMS:
            out.write(boot(work, paths, tables, arm, uts))
    require(inputs() == (paths, tree, uts), 'B01 changed during replay')
    print(f'PASS {len(ARMS)}/{len(ARMS)}')


if __name__ == '__main__':
    main()
