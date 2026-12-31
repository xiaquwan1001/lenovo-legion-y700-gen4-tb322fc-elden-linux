#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Check Elden's flash NTC wiring, not calibration, electrical limits or driver behaviour."""
import argparse
from pathlib import Path
import struct


def snapshot(path):
    rows = [line.split('\t') for line in path.read_text().splitlines()]
    if (not rows or len(rows[0]) != 5 or rows[0][0] != 'board' or not rows[0][1]
            or rows[0][2:] != ['_b', 'leds-qcom-flash', 'white:flash']
            or rows[-1] != ['end', 'same-boot', '_b', 'pstore-empty', 'brightness=0', 'flash_strobe=0']):
        raise ValueError('wrong device or incomplete snapshot')
    fields = {}
    for group, key, value in rows[1:-1]:
        if (group, key) in fields or not value:
            raise ValueError(f'duplicate or empty {group}/{key}')
        fields[group, key] = value
    if fields['sysfs', 'brightness'] != '0' or fields['sysfs', 'flash_strobe'] != '0':
        raise ValueError('not idle')
    if fields['controller', 'io-channels'] == 'absent':
        raise ValueError('flash controller has no io-channels')
    if fields['thermal', 'flash-zones'] != '1' or fields['thermal', 'zone'] != 'flash-ntc-thermal':
        raise ValueError('expected one exported flash-ntc-thermal zone')

    def cells(group, key):
        return tuple(map(int, fields[group, key].split()))

    return (cells('adc', 'phandle'), cells('adc', 'channel@145/reg'),
            fields['controller', 'io-channel-names'], cells('controller', 'io-channels'),
            cells('zone', 'thermal-sensors'), cells('led-0', 'led-sources'))


def dtb(path):
    import libfdt
    tree = libfdt.Fdt(path.read_bytes())
    spmi = '/soc@0/spmi@c400000'
    flash = spmi + '/pmic@1/led-controller@ee00'
    adc = spmi + '/pmic@0/adc@9000'
    zone = '/thermal-zones/flash-ntc-thermal'

    def prop(node, key):
        offset = tree.path_offset(node)
        parent = offset
        while True:
            if tree.hasprop(parent, 'status') and tree.getprop(parent, 'status').as_str() not in ('ok', 'okay'):
                raise ValueError(f'disabled path: {node}')
            if not parent:
                break
            parent = tree.parent_offset(parent)
        return tree.getprop(offset, key)

    def cells(node, key):
        data = prop(node, key)
        return struct.unpack(f'>{len(data) // 4}I', data)

    try:
        if (bytes(prop('/', 'compatible')).split(b'\0')[0] != b'lenovo,elden'
                or b'qcom,spmi-flash-led' not in bytes(prop(flash, 'compatible')).split(b'\0')
                or b'qcom,spmi-adc5-gen3' not in bytes(prop(adc, 'compatible')).split(b'\0')
                or cells(adc, '#io-channel-cells') != (1,) or cells(adc, '#thermal-sensor-cells') != (1,)):
            raise ValueError('unexpected board, controller or ADC specifier')
        return (cells(adc, 'phandle'), cells(adc + '/channel@145', 'reg'),
                prop(flash, 'io-channel-names').as_str(), cells(flash, 'io-channels'),
                cells(zone, 'thermal-sensors'), cells(flash + '/led-0', 'led-sources'))
    except libfdt.FdtException as exc:
        raise ValueError(f'invalid or incomplete DTB: {exc}') from exc


def main():
    p = argparse.ArgumentParser(description=__doc__)
    source = p.add_mutually_exclusive_group(required=True)
    source.add_argument('--dtb', type=Path)
    source.add_argument('--snapshot', type=Path)
    args = p.parse_args()
    try:
        ph, reg, name, io, thermal, leds = dtb(args.dtb) if args.dtb else snapshot(args.snapshot)
        if (len(ph) != 1 or not 0 < ph[0] < 0xffffffff or reg != (0x145,) or name != 'flash-ntc'
                or io != ph + reg or thermal != io or leds != (1, 4)):
            raise ValueError(f'wiring mismatch: {ph=} {reg=} {name=} {io=} {thermal=} {leds=}')
    except (KeyError, OSError, ValueError, struct.error) as exc:
        print(f'cannot confirm flash NTC binding: {exc}')
        return 1
    print(f'{"DTB" if args.dtb else "live snapshot"}: sources 1,4; ADC {ph[0]:#x} channel 0x145 shared; wiring only')
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
