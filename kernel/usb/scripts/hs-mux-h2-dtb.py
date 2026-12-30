#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Check the compiled elden S1 USB DT graph. Descriptions are not wire measurements."""
import argparse
import hashlib
from pathlib import Path
import struct

import libfdt


def require(value, what):
    if not value:
        raise ValueError(what)


def audit(blob):
    dt = libfdt.Fdt(blob)

    def prop(path, name):
        return dt.getprop(dt.path_offset(path), name)

    def strings(path, name):
        return bytes(prop(path, name)).rstrip(b'\0').decode().split('\0')

    def cells(path, name):
        data = prop(path, name)
        return struct.unpack('>' + 'I' * (len(data) // 4), data)

    def target(path, name, index=0):
        return dt.get_path(dt.node_offset_by_phandle(cells(path, name)[index]))

    def compat(path, expected):
        require(expected in strings(path, 'compatible'), f'{path}: expected {expected}')
        if dt.hasprop(dt.path_offset(path), 'status'):
            require(strings(path, 'status')[0] in ('ok', 'okay'), f'{path}: disabled')

    def absent(path, names):
        for name in names:
            require(not dt.hasprop(dt.path_offset(path), name), f'{path}: review new {name}')
        print(path, 'not-described=' + ','.join(names))

    def link(a, b):
        require(target(a, 'remote-endpoint') == b and target(b, 'remote-endpoint') == a,
                f'nonreciprocal edge: {a} <-> {b}')
        print('LINK', a, '<->', b)

    def ep(node, port):
        return f'{node}/ports/port@{port}/endpoint'

    print('dtb_sha256=' + hashlib.sha256(blob).hexdigest())
    compat('/', 'lenovo,elden')
    usb, mux = '/soc@0/usb@a600000', '/usb-hs-mux'
    compat(usb, 'qcom,sm8750-dwc3')
    compat(mux, 'usb-hs-mux')
    provider = target(mux, 'mux-controls')
    compat(provider, 'gpio-mux')
    gpio = target(provider, 'mux-gpios')
    require(cells(provider, 'mux-gpios')[1:] == (29, 0), 'not single active-high GPIO29')
    require(cells(gpio, '#gpio-cells') == (2,), 'GPIO format')
    pin = target(provider, 'pinctrl-0')
    require(pin == target(usb, 'pinctrl-0') and strings(pin, 'pins') == ['gpio29'], 'default states')
    print('SELECT', provider, gpio, 'gpio=29 active-high states=2')
    print('SHARED_PINCTRL', usb, provider, pin, 'bias-pull-down=' + str(dt.hasprop(dt.path_offset(pin), 'bias-pull-down')))
    absent(provider, ['idle-state', 'enable-gpios', 'oe-gpios'])
    absent(mux, ['enable-gpios', 'oe-gpios', 'vbus-supply'])
    connectors = ['/pmic-glink/connector@0', '/pmic-glink/connector@1']
    for i, c in enumerate(connectors):
        compat(c, 'usb-c-connector')
        require(strings(c, 'data-role') == strings(c, 'power-role') == ['dual'], c)
        absent(c, ['vbus-supply'])
        link(ep(c, 0), ep(mux, i))
        sbu = ep(c, 2 - i)
        remote = target(sbu, 'remote-endpoint')
        compat(remote.rsplit('/port/', 1)[0], 'fcs,fsa4480')
        link(sbu, remote)
    link(ep(mux, 2), ep(usb, 0))
    require(strings(usb, 'phy-names') == ['usb2-phy', 'usb3-phy'], 'PHY order')
    hs = target(usb, 'phys')
    compat(hs, 'qcom,sm8750-m31-eusb2-phy')
    ss = target(usb, 'phys', 1 + cells(hs, '#phy-cells')[0])
    compat(ss, 'qcom,sm8750-qmp-usb3-dp-phy')
    repeater = target(hs, 'phys')
    compat(repeater, 'nxp,ptn3222')
    print('HS_PHY', hs, 'repeater=' + repeater, 'reset-provider=' + target(repeater, 'reset-gpios'),
          'reset-cells=' + str(cells(repeater, 'reset-gpios')[1:]))
    link(ep(usb, 1), ep(ss, 1))
    link(ep(ss, 0), ep(connectors[0], 1))
    print('SUMMARY reciprocal_links=7 mux_GPIOs=1 SS_bypasses_HS_mux=yes electrical_safety=unproven')


if __name__ == '__main__':
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument('dtb', type=Path)
    audit(ap.parse_args().dtb.read_bytes())
