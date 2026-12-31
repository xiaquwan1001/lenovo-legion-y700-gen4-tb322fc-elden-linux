#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Check the Elden high-speed USB snapshot; no live access or kernel tree needed."""
from pathlib import Path
import argparse
import re
import sys

HERE = Path(__file__).resolve().parent.parent
ROOT = HERE.parents[2]
SAMPLE = HERE / 'reports/artifacts/rails-20270101/vk212.txt'
UTS = '7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb'
HS, NXP, PMIC = '88e3000.phy', '5-004f', 'c400000.spmi:pmic@7:phy@fd00'
HC, PHY = '1d84000.ufs', '1d80000.phy'
DRIVERS = {
    HS: ('qcom-m31eusb2-phy', '/soc@0/phy@88e3000'),
    NXP: ('ptn3222', '/soc@0/geniqup@ac0000/i2c@a94000/redriver@4f'),
    PMIC: ('qcom-eusb2-repeater', '/soc@0/spmi@c400000/pmic@7/phy@fd00'),
    HC: ('ufshcd-qcom', '/soc@0/ufs@1d84000'),
    PHY: ('qcom-qmp-ufs-phy', '/soc@0/phy@1d80000'),
}
S4G = 'vreg_s4g_0p75'
G_BANK = '/soc@0/rsc@16500000/regulators-3'
# Key by consumer, not by voltage, aggregate use_count or phandle number.
INPUTS = {
    (HS, 'vdd'): ('vreg_l2d_0p88', 'vreg_s1d_0p97'),
    (HS, 'vdda12'): ('vreg_l3g_1p2', 'vreg_s7i_1p2'),
    (NXP, 'vdd1v8'): ('vreg_l15b_1p8', 'vreg_s3g_1p8'),
    (NXP, 'vdd3v3'): ('vreg_l5b_3p1', 'vreg_bob1'),
    (PMIC, 'vdd18'): ('vreg_l15b_1p8', 'vreg_s3g_1p8'),
    (PMIC, 'vdd3'): ('vreg_l5b_3p1', 'vreg_bob1'),
    (HC, 'vcc'): ('vreg_l17b_2p5', 'vreg_bob2'),
    (HC, 'vccq'): ('vreg_l1d_1p2', 'vreg_s7i_1p2'),
    (PHY, 'vdda-phy'): ('vreg_l1j_0p91', 'vreg_s1d_0p97'),
    (PHY, 'vdda-pll'): ('vreg_l3g_1p2', 'vreg_s7i_1p2'),
}


def require(test, reason):
    if not test:
        raise ValueError(reason)


def summary(raw):
    # regulator_summary_show_subtree: indent = 1 + 3*level. Regulator rows
    # have use/open/bypass; ordinary voltage consumers have enable_count.
    header, line, *rows = raw.splitlines()
    require(header.split()[:4] == ['regulator', 'use', 'open', 'bypass'] and
            set(line) == {'-'}, 'bad summary header')
    stack, parents, votes = [], {}, {}
    for row in rows:
        fields = row.split()
        depth, rem = divmod(len(row) - len(row.lstrip(' ')) - 1, 3)
        require(not rem and 0 <= depth <= len(stack) and len(fields) >= 5 and
                fields[1].isdigit() and fields[0] not in parents and fields[0] not in votes,
                f'bad summary row: {row}')
        stack = stack[:depth]
        name = fields[0]
        if fields[2].isdigit():
            require(len(fields) >= 7 and fields[3].isdigit(), f'bad regulator: {name}')
            parents[name] = stack[-1] if stack else None
            if name == S4G:
                require(fields[1:3] == ['0', '0'], 'S4G use/open changed')
            stack.append(name)
        else:
            require(stack and len(fields) == 5 and re.fullmatch(r'\d+mA\*?', fields[2]),
                    f'bad consumer: {name}')
            votes[name] = (stack[-1], int(fields[1]))
    require(parents.get(S4G) == 'regulator-dummy' and S4G not in parents.values() and
            all(parent != S4G for parent, _ in votes.values()), 'S4G topology changed')
    rpmh = {k: v for k, v in parents.items() if re.match(r'vreg_(?:[ls]\d|bob)', k)}
    require(len(rpmh) == 40 and parents['vph_pwr'] is None and
            parents['regulator-dummy'] is None, 'incomplete regulator set')
    for name in rpmh.keys() - {S4G}:
        root = name
        while root in rpmh:
            root = rpmh[root]
        require(root == 'vph_pwr', f'{name}: unexpected root {root}')
    return rpmh, votes


def snapshot(text):
    meta, data = text.split('\nsummary\n')
    first, second, *items = meta.splitlines()
    require(first == f'board\t{UTS}\t_b' and second == 'udc\tconfigured\thigh-speed',
            'expected vk212 / Linux b / configured HS')
    body, end, restore, tail = data.rsplit('\n', 3)
    require(end == 'end\tsame-boot\tpstore-empty' and not tail and
            restore == 'restore\tlinux_b\tsame-boot\tscratch-absent', 'missing restore')
    drivers, rail, cells = {}, {}, {}
    missing = []
    for item in items:
        kind, name, *fields = item.split('\t')
        if kind == 'driver':
            require(name not in drivers, item)
            drivers[name] = tuple(fields)
        elif kind == 'missing':
            missing.append((name, *fields))
        elif kind == 'rail':
            value, = fields
            require(name not in rail, item)
            rail[name] = int(value)
        else:
            key, value = fields
            require(kind == 'cell' and name in DRIVERS and (name, key) not in cells, item)
            cells[name, key] = int(value)
    require(drivers == DRIVERS and missing == [(S4G, G_BANK + '/smps4', 'vdd-s4-supply')],
            'driver, OF node or G bank mismatch')
    require(set(rail) == {pair[0] for pair in INPUTS.values()}, 'rail set')
    expected = {(dev, key + '-supply') for dev, key in INPUTS}
    expected.update((dev, 'phandle') for dev in (HS, NXP, HC, PHY))
    expected.update(((HS, 'phys'), (HC, 'phys')))
    require(cells.keys() == expected, 'unexpected or missing DT cells')
    handles = list(rail.values()) + [v for (_, k), v in cells.items() if k == 'phandle']
    require(len(handles) == len(set(handles)) and all(0 < v < 0xffffffff for v in handles),
            'duplicate or invalid phandle')
    for dev, peer in [(HS, NXP), (HC, PHY)]:
        require(cells[dev, 'phys'] == cells[peer, 'phandle'], f'{dev}: unexpected PHY')
    parents, votes = summary(body)
    out = ['consumer\trail\tparent\troot\tenable_count']
    for (dev, key), (ldo, parent) in INPUTS.items():
        consumer = f'{dev}-{key}'
        supply, count = votes[consumer]
        require(cells[dev, key + '-supply'] == rail[ldo] and supply == ldo and
                parents[ldo] == parent and parents[parent] == 'vph_pwr', consumer)
        # Reproduce this configured HS snapshot, not a rule for runtime suspend.
        require(count == (0 if dev == PMIC else 1), f'{consumer}: vote changed')
        out.append(f'{consumer}\t{ldo}\t{parent}\tvph_pwr\t{count}')
    return parents, '\n'.join(out) + '\n'


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('sample', type=Path, nargs='?', default=SAMPLE)
    try:
        sys.stdout.write(snapshot(parser.parse_args().sample.read_text())[1])
    except (OSError, KeyError, ValueError) as error:
        sys.exit(f'FAIL: {error}')
