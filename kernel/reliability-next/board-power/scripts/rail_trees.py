#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Compare resolved supply endpoints, not the numbers assigned by dtc."""
import argparse
import hashlib
import os
from pathlib import Path
import re
import struct
import subprocess as sp
import sys
import tempfile

import libfdt
from rails import (DRIVERS, G_BANK, HC, HERE, HS, INPUTS, NXP, PHY, PMIC, ROOT,
                   S4G, SAMPLE, require, snapshot)

BASE = 'ca0eb21c27772d08352fa34281a7991ab1aaa898'
BOARD = Path('arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dts')
PATCHES = ROOT / 'kernel/dts/drafts/elden-dts-boot-draft-20261216'
DELTA = HERE / 'patches/0001-elden-pmih0108-supplies.patch'
B01 = ROOT / 'kernel/build/reports/artifacts/daily-elden-20261231T050528Z/B01/identity.tsv'
RPMH = 'drivers/regulator/qcom-rpmh-regulator.c'
SCHEMA = 'Documentation/devicetree/bindings/phy/qcom,snps-eusb2-repeater.yaml'


def verified(path, sha):
    data = path.read_bytes()
    require(hashlib.sha256(data).hexdigest() == sha, f'wrong input: {path.name}')
    return data


def active(dt, node):
    while node > 0:
        if dt.hasprop(node, 'status'):
            require(dt.getprop(node, 'status').as_str() in ('ok', 'okay'), dt.get_path(node))
        node = dt.parent_offset(node)


def endpoint(dt, node, key):
    val = dt.getprop(node, key)
    require(len(val) == 4, f'{dt.get_path(node)}:{key}: expected a single phandle')
    target = dt.node_offset_by_phandle(val.as_uint32())
    active(dt, target)
    return target


def resource(name):
    # RPMh resource names use the PMIC id before the output number.
    match = re.fullmatch(r'vreg_([ls])(\d+)([a-z])_\w+', name)
    require(match, f'unexpected rail: {name}')
    kind, number, bank = match.groups()
    return ('ldo' if kind == 'l' else 'smp') + bank + number


def children(dt, parent):
    node = dt.first_subnode(parent, quiet=(libfdt.NOTFOUND,))
    while node >= 0:
        yield node
        node = dt.next_subnode(node, quiet=(libfdt.NOTFOUND,))


def linux(dt, driver, parents, arm):
    require(arm in ('sent', 'delta', 'vk218'), 'unknown Linux variant')
    require(bytes(dt.getprop(0, 'compatible')) == b'lenovo,elden\0qcom,sm8750\0', 'board')
    tables = {model: dict(re.findall(r'RPMH_VREG\("(\w+)".*"([\w-]+)"', body))
              for model, body in re.findall(r'(pm8550\w*)_vreg_data\[\] = \{(.*?)\n\};',
                                            driver, re.S)}
    nodes = {'vph_pwr': dt.path_offset('/regulator-vph-pwr')}
    require(dt.getprop(nodes['vph_pwr'], 'regulator-name').as_str() == 'vph_pwr', 'root')
    active(dt, nodes['vph_pwr'])
    sources = {}
    for bank in children(dt, dt.path_offset('/soc@0/rsc@16500000')):
        if not dt.get_name(bank).startswith('regulators-'):
            continue
        active(dt, bank)
        model = dt.getprop(bank, 'compatible').as_str().split(',')[1].split('-')[0]
        letter = dt.getprop(bank, 'qcom,pmic-id').as_str()
        for node in children(dt, bank):
            active(dt, node)
            name = dt.getprop(node, 'regulator-name').as_str()
            kind = dt.get_name(node)
            key = tables[model][kind] + '-supply'
            require(name not in nodes, name)
            nodes[name] = node
            if kind.startswith('bob'):
                require(letter == 'b' and name == 'vreg_' + kind, name)
            else:
                prefix = 'ldo' if kind.startswith('ldo') else 'smp'
                require(resource(name) == prefix + letter + re.search(r'\d+$', kind)[0], name)
            if name == S4G:
                require(dt.get_path(node) == G_BANK + '/smps4' and key == 'vdd-s4-supply'
                        and not dt.hasprop(bank, key), 'review S4G parent')
                require(parents[name] == 'regulator-dummy', 'S4G runtime parent changed')
            else:
                sources[name] = endpoint(dt, bank, key)
    require(nodes.keys() - {'vph_pwr'} == parents.keys(), 'RPMh set changed')
    for name, source in sources.items():
        require(source == nodes[parents[name]], f'{name}: unexpected parent {dt.get_path(source)}')
    devices = {dev: dt.path_offset(path) for dev, (_, path) in DRIVERS.items()
               if dev != NXP or arm == 'vk218'}
    for dev, node in devices.items():
        if dev != HS or arm == 'vk218':
            active(dt, node)
    require(endpoint(dt, devices[HC], 'phys') == devices[PHY], 'wrong UFS PHY')
    require(dt.getprop(devices[PMIC], 'compatible').as_str() == 'qcom,pm8550b-eusb2-repeater',
            'wrong PMIC repeater')
    if arm == 'vk218':
        require(endpoint(dt, devices[HS], 'phys') == devices[NXP] and
                dt.getprop(devices[NXP], 'compatible').as_str() == 'nxp,ptn3222', 'wrong USB peer')
    else:
        require(not dt.hasprop(devices[HS], 'phys') and
                dt.getprop(devices[HS], 'status').as_str() == 'disabled', 'changed USB routing')
        chosen = dt.path_offset('/chosen')
        require(not list(children(dt, chosen)) and
                all(dt.getprop(chosen, prop).as_uint32() == 2
                    for prop in ('#address-cells', '#size-cells')) and
                not dt.getprop(chosen, 'ranges'), 'changed /chosen layout')
    for (dev, key), (name, _) in INPUTS.items():
        if dev not in devices:
            continue
        if ((dev == HS and arm != 'vk218') or (dev == PMIC and arm == 'sent')):
            require(not dt.hasprop(devices[dev], key + '-supply'), f'{dev}: baseline changed')
            continue
        node = endpoint(dt, devices[dev], key + '-supply')
        require(node == nodes[name], f'{dev}-{key}')
    ids = [dt.getprop(devices[dev], key + '-supply').as_uint32()
           for dev, key in INPUTS if dev in (HC, PHY)]
    print(arm, f'rpmh={len(sources)}+S4G-missing',
          'pmic=' + ('missing' if arm == 'sent' else 'ldob15,ldob5'),
          'hs=' + ('ptn3222+ldod2,ldog3' if arm == 'vk218' else 'disabled'),
          'ufs=ldob17,ldod1,ldoj1,ldog3', 'cells=' + ','.join(map(hex, ids)))


def builds(tree, tmp, parents):
    def show(path):
        return sp.check_output(['git', '-C', tree, 'show', f'{BASE}:{path}'],
                               env=dict(os.environ, GIT_NO_LAZY_FETCH='1'))

    # Export only actual includes. A sparse checkout may lack the target of
    # dt-bindings/input/linux-event-codes.h; do not substitute host headers.
    def export(path):
        dest = tmp / path
        if dest.exists():
            return
        src = show('include/uapi/linux/input-event-codes.h' if str(path) ==
                   'include/dt-bindings/input/linux-event-codes.h' else path)
        dest.parent.mkdir(parents=True, exist_ok=True)
        dest.write_bytes(src)
        includes(path, src)

    def includes(path, src):
        for kind, name in re.findall(r'^\s*#\s*include\s*([<"])([^>"]+)', src.decode(), re.M):
            export((Path('include') if kind == '<' else path.parent) / name)

    def apply(patch):
        sp.run(['git', 'apply', '--whitespace=error', patch], cwd=tmp, check=True,
               env={'PATH': os.environ['PATH'], 'GIT_CEILING_DIRECTORIES': str(tmp.parent)})

    def validate(dtb):
        return sp.run(['dt-validate', '-s', schema, '-l', 'qcom,snps-eusb2-repeater', dtb],
                      stdout=sp.PIPE, stderr=sp.STDOUT)

    sp.run(['git', '-C', tree, 'cat-file', '-e', BASE + '^{commit}'], check=True,
           env=dict(os.environ, GIT_NO_LAZY_FETCH='1'))
    export(BOARD)
    for num in ('0001', '0002'):
        mail, = PATCHES.glob(num + '-*.patch')
        apply(mail)
    includes(BOARD, (tmp / BOARD).read_bytes())
    driver = show(RPMH).decode()
    schema = tmp / Path(SCHEMA).name
    schema.write_bytes(show(SCHEMA))
    for arm, blob in [('sent', '188c18655158bc324561466086e29b296f9cd50f'),
                      ('delta', 'e722a193683db21efbf6995b5f4af90cd837bf38')]:
        if arm == 'delta':
            apply(DELTA)
        actual = sp.check_output(['git', 'hash-object', BOARD], cwd=tmp, text=True).strip()
        require(actual == blob, f'{arm}: wrong board blob')
        source = sp.check_output(['cpp', '-nostdinc', '-Iinclude', '-undef', '-D__DTS__',
                                  '-x', 'assembler-with-cpp', BOARD], cwd=tmp)
        dtb = tmp / (arm + '.dtb')
        result = sp.run(['dtc', '-Wno-unique_unit_address', '-I', 'dts', '-O', 'dtb', '-o', dtb],
                        cwd=tmp, input=source, stderr=sp.PIPE, check=True)
        if arm == 'sent':
            diagnostics = result.stderr
        require(result.stderr == diagnostics, 'dtc diagnostics changed')
        check = validate(dtb)
        require(check.returncode == 0 and not check.stdout, check.stdout.decode())
        linux(libfdt.Fdt(dtb.read_bytes()), driver, parents, arm)

    # Both properties present is not sufficient: a valid but wrong phandle
    # still passes the binding. Check that the board-level test rejects it.
    wrong = libfdt.Fdt(dtb.read_bytes())
    pmic = wrong.path_offset(DRIVERS[PMIC][1])
    wrong.setprop(pmic, 'vdd3-supply', bytes(wrong.getprop(pmic, 'vdd18-supply')))
    negative = tmp / 'wrong-rail.dtb'
    negative.write_bytes(wrong.as_bytearray())
    check = validate(negative)
    require(check.returncode == 0 and not check.stdout, check.stdout.decode())
    try:
        linux(wrong, driver, parents, 'delta')
    except ValueError as error:
        require(str(error) == PMIC + '-vdd3', f'unexpected failure: {error}')
    else:
        raise ValueError('wrong rail accepted')
    print('vdd3=L15B control: repeater schema=0 board=rejected')
    # A missing mandatory cell must produce a diagnostic even when the tool exits 0.
    bad = libfdt.Fdt(dtb.read_bytes())
    bad.delprop(bad.path_offset(DRIVERS[PMIC][1]), '#phy-cells')
    negative = tmp / 'missing-cells.dtb'
    negative.write_bytes(bad.as_bytearray())
    check = validate(negative)
    require(b'phy@fd00' in check.stdout and b'#phy-cells' in check.stdout and
            b'required' in check.stdout, 'schema negative control did not fire')
    print('dtc: unchanged warnings:', diagnostics.count(b'Warning ('),
          'repeater schema: sent=0 delta=0 negative=missing-phy-cells')
    identity = dict(line.split('\t', 1) for line in B01.read_text().splitlines())
    require(identity['VK'] == 'vk218' and identity['HEAD'] ==
            '5cedc06ef711fef3d1fe7f1d0ebad79a466f3273', 'wrong B01')
    daily = libfdt.Fdt(verified(ROOT / identity['DT'], identity['DT_SHA256']))
    driver = sp.check_output(['git', '-C', (ROOT / identity['IMAGE']).parents[3],
                              'show', identity['HEAD'] + ':' + RPMH], text=True,
                             env=dict(os.environ, GIT_NO_LAZY_FETCH='1'))
    linux(daily, driver, parents, 'vk218')


def stock(dt):
    symbols = dt.path_offset('/__symbols__')

    def symbol(key):
        node = dt.path_offset(dt.getprop(symbols, key).as_str())
        active(dt, node)
        return node

    def rail(node, name):
        bank = dt.parent_offset(node)
        require(dt.getprop(bank, 'qcom,resource-name').as_str() == resource(name), name)

    devices = {HS: symbol('eusb2_phy0'), NXP: symbol('nxp_eusb2_repeater'),
               PMIC: symbol('pmih010x_eusb2_repeater'), HC: symbol('ufshc_mem'),
               PHY: symbol('ufsphy_mem')}
    require(endpoint(dt, devices[HS], 'usb-repeater') == devices[NXP], 'vendor PHY peer')
    # Extra vendor input, not one of the two requested by phy-qcom-m31-eusb2.
    rail(endpoint(dt, devices[HS], 'vdd_refgen-supply'), 'vreg_l1f_0p88')
    for (dev, key), (name, _) in INPUTS.items():
        key = {'vdd1v8': 'vdd18', 'vdd3v3': 'vdd3'}.get(key, key)
        node = endpoint(dt, devices[dev], key + '-supply')
        if dev in (NXP, PMIC):
            require(node == symbol('L15B' if key == 'vdd18' else 'L5B'), key)
        rail(node, name)
    g = symbol('S4G')
    rail(g, S4G)
    # Search the merged tree, not just the overlay's external fixup list.
    refs = []
    phandle = dt.getprop(g, 'phandle')
    bank = dt.parent_offset(g)
    node, depth = 0, 0
    while depth >= 0 and node >= 0:
        pos = dt.first_property_offset(node, quiet=(libfdt.NOTFOUND,))
        while pos >= 0:
            p = dt.get_property_by_offset(pos)
            if p.name.endswith('-supply'):
                require(node not in (g, bank), 'S4G input present')
                if p == phandle:
                    refs.append((node, p.name))
            pos = dt.next_property_offset(pos, quiet=(libfdt.NOTFOUND,))
        node, depth = dt.next_node(node, depth, quiet=(libfdt.NOTFOUND,))
    require(refs == [(symbol('regulator_ocp_notifier'), 'periph-6a4-supply')], 'S4G consumer')


def vendor(rom, tmp):
    manifest = ROOT / 'Android/archive/manifests/android-a-slot-r110-20261215/pre/sha256.txt'
    hashes = dict(line.split()[:2] for line in manifest.read_text().splitlines()
                  if line.startswith(('vendor_boot_a ', 'dtbo_a ')))
    image, table = [verified(rom / (name + '.img'), hashes[name + '_a'])
                    for name in ('vendor_boot', 'dtbo')]
    magic, ver, page, _, _, rd = struct.unpack_from('<8s5I', image)
    header, length = struct.unpack_from('<II', image, 2096)
    require((magic, ver, page, header) == (b'VNDRBOOT', 4, 4096, 2128), 'vendor_boot v4')
    magic, total, hdr, size, n, off, _, version = struct.unpack_from('>8I', table)
    require((magic, hdr, size, n, off, version) == (0xd7b7ab1e, 32, 32, 76, 32, 0), 'DTBO v0')
    size, offset = struct.unpack_from('>II', table, off + 51 * size)
    overlay = table[offset:offset + size]
    dtbo = libfdt.Fdt(overlay)
    require(offset + size <= total and dtbo.totalsize() == size and
            dtbo.getprop(0, 'qcom,board-id').as_uint64() == 0x0002000b00000000, 'entry 51')
    ids = set(struct.iter_unpack('>II', dtbo.getprop(0, 'qcom,msm-id')))
    print('DTBO[51]', hashlib.sha256(overlay).hexdigest())
    (tmp / '51.dtbo').write_bytes(overlay)
    pos = page + ((rd + page - 1) // page) * page
    end, i, used = pos + length, 0, set()
    while pos < end:
        magic, size = struct.unpack_from('>II', image, pos)
        require(magic == 0xd00dfeed and 40 <= size <= end - pos, 'bad vendor DTB')
        blob = image[pos:pos + size]
        msm = struct.unpack('>II', libfdt.Fdt(blob).getprop(0, 'qcom,msm-id'))
        if msm in ids:
            require(msm not in used, 'duplicate msm-id')
            used.add(msm)
            (tmp / 'base.dtb').write_bytes(blob)
            sp.run(['fdtoverlay', '-i', 'base.dtb', '-o', 'merged.dtb', '51.dtbo'],
                   cwd=tmp, check=True)
            stock(libfdt.Fdt((tmp / 'merged.dtb').read_bytes()))
            print(f'base[{i}] {msm[0]:08x}:{msm[1]:08x} {hashlib.sha256(blob).hexdigest()} OK')
        pos += size
        i += 1
    require(i == 13 and used == ids and len(ids) == 8, 'unexpected base coverage')
    print('8/8 hs=nxp+ldod2,ldog3,ldof1(refgen) pmic=nxp=ldob15,ldob5',
          'ufs=ldob17,ldod1,ldoj1,ldog3 smpg4=ocp-only')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--linux', type=Path, help='git repository with the original series base')
    parser.add_argument('--stock', type=Path, help='official 15.10.259 directory, read only')
    args = parser.parse_args()
    if not args.linux and not args.stock:
        parser.error('need --linux and/or --stock')
    try:
        with tempfile.TemporaryDirectory() as directory:
            work = Path(directory)
            if args.linux:
                builds(args.linux, work, snapshot(SAMPLE.read_text())[0])
            if args.stock:
                vendor(args.stock, work)
    except (OSError, ValueError, KeyError, libfdt.FdtException, sp.CalledProcessError) as e:
        sys.exit(f'FAIL: {e}')
