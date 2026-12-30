#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Build an isolated host harness from the actual role, graph and mux functions."""
import argparse
import os
from pathlib import Path
import subprocess
import tempfile

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('tree', type=Path)
parser.add_argument('--rev', help='read from git rather than working tree')
args = parser.parse_args()


def source(path):
    if args.rev:
        return subprocess.check_output(['git', '-C', args.tree, 'show', f'{args.rev}:{path}'], text=True)
    return (args.tree / path).read_text()


def extract(text, start, end):
    first = text.index(start)
    return text[first:text.index(end, first)]


role = source('include/linux/usb/role.h')
prop = source('drivers/base/property.c')
cls = source('drivers/usb/roles/class.c')
mux = source('drivers/usb/roles/usb-hs-mux.c')
parts = {
    'descriptor': extract(role, 'struct usb_role_switch;', '#if IS_ENABLED'),
    'connections': extract(prop, 'static unsigned int fwnode_graph_devcon_matches(',
                           'EXPORT_SYMBOL_GPL(fwnode_connection_find_match)'),
    'role_type': extract(cls, 'struct usb_role_switch {', 'static int connector_bind('),
    'role_api': extract(cls, 'int usb_role_switch_set_role(', 'static umode_t'),
    'registration': extract(cls, 'static const struct device_type usb_role_dev_type',
                            'static int __init usb_roles_init('),
    'driver': extract(mux, '#define USB_HS_MUX_PORTS', 'static const struct of_device_id'),
}
with tempfile.TemporaryDirectory() as work:
    for name, part in parts.items():
        Path(work, name + '.inc').write_text(part)
    binary = Path(work, 'test')
    subprocess.run([os.environ.get('HOST_CC', 'cc'), '-std=gnu11', '-Wall', '-Werror',
                    '-Wno-unused-function', '-Wno-format-truncation', '-I', work,
                    Path(__file__).with_name('hs-mux-test.c'), '-o', binary], check=True)
    raise SystemExit(subprocess.run([binary]).returncode)
