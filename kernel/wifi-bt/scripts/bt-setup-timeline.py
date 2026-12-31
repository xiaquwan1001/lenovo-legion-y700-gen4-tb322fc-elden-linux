#!/usr/bin/env python3
"""Reduce journalctl -o json to per-boot WCN setup events in monotonic µs.

Pass --grep to get a journalctl filter. Include _BOOT_ID, _TRANSPORT,
_SOURCE_MONOTONIC_TIMESTAMP and MESSAGE. Kernel records must have source
clock stamps: journal receipt of early printk can be many seconds late.
"""
import argparse
from collections import defaultdict
import csv
import json
import re
import sys


HCI = r'Bluetooth: hci0: '
KERNEL = {
    'start': HCI + 'setting up wcn7850',
    'product': HCI + 'QCA Product ID',
    'bt_fw': HCI + 'QCA Downloading qca/brhbtfw',
    'bt_nv': HCI + 'QCA Downloading qca/brhbtnv',
    'complete': HCI + 'QCA setup on UART is completed',
    'retry': HCI + 'Retry BT power ON:',
    'stage': HCI + r'Peripheral timeout: (wake-version|baud-drain|wake-tme)\b',
    'error': HCI + r'Peripheral setup failed: (-?[0-9]+)',
    'init': 'Run /init as init process',
    'mhi_110': 'ath12k.*failed to start mhi: -110',
    'wifi_fw': 'ath12k.*FW_INIT_DONE',
}
PROVISION = {
    'service': r'Starting elden-vk[0-9]+-bt\.service ',
    'need_addr': 'bt-provision: missing public-address;',
    'powered': 'bt-provision: missing clear;',
    'exit': r'elden-vk[0-9]+-bt\.service: Main process exited, code=exited, status=([0-9]+)',
}
EVENTS = {**KERNEL, **PROVISION}
VERSION = r'Linux version ([a-zA-Z0-9._+-]+) '


def timeline(lines, out):
    boots = defaultdict(lambda: defaultdict(list))
    versions = {}
    for line in lines:
        r = json.loads(line)
        msg = r['MESSAGE']
        boot = r['_BOOT_ID']
        if not re.fullmatch('[0-9a-f]{32}', boot):
            raise ValueError('invalid boot ID')
        kernel = r['_TRANSPORT'] == 'kernel'
        version = re.match(VERSION, msg)
        if version and kernel:
            versions[boot] = version[1]
            continue
        for key, pattern in (KERNEL if kernel else PROVISION).items():
            match = re.match(pattern, msg)
            if not match:
                continue
            clock = '_SOURCE_MONOTONIC_TIMESTAMP' if kernel else '__MONOTONIC_TIMESTAMP'
            stamp = int(r[clock])
            suffix = ':' + match[1] if match.groups() else ''
            boots[boot][key].append((stamp, suffix))
            break

    if len({boot[:8] for boot in boots}) != len(boots):
        raise ValueError('ambiguous boot ID prefixes')
    writer = csv.writer(out, delimiter='\t', lineterminator='\n')
    writer.writerow(['boot_prefix', 'uts', *EVENTS])
    for boot, events in boots.items():
        if not any(k in events for k in ('start', 'product', 'complete', 'error', 'stage')):
            continue
        cells = [','.join(f'{t}{s}' for t, s in sorted(events[key])) or '-' for key in EVENTS]
        writer.writerow([boot[:8], versions.get(boot, '-'), *cells])


if __name__ == '__main__':
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--grep', action='store_true', help='print journalctl -g pattern and exit')
    if ap.parse_args().grep:
        print('^(' + '|'.join([VERSION, *EVENTS.values()]) + ')')
    else:
        timeline(sys.stdin, sys.stdout)
