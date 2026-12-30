#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Compile S1 DWC3/UDC lifecycle functions on the host with explicit register,
IRQ, PM, callback and lock stubs.  No kernel tree is modified."""
import argparse
import os
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory

FILES = {
    'gadget': 'drivers/usb/dwc3/gadget.c',
    'core': 'drivers/usb/dwc3/core.c',
    'core_h': 'drivers/usb/dwc3/core.h',
    'gadget_h': 'drivers/usb/dwc3/gadget.h',
    'qcom': 'drivers/usb/dwc3/dwc3-qcom.c',
    'udc': 'drivers/usb/gadget/udc/core.c',
}
GROUPS = {
    'inlines.inc': [
        ('core_h', 'static inline void dwc3_pre_set_role'),
        ('core_h', 'static inline void dwc3_pre_run_stop'),
        ('gadget_h', 'static inline void dwc3_gadget_dctl_write_safe'),
    ],
    'qcom.inc': [
        ('qcom', 'static void dwc3_qcom_vbus_override_enable'),
        ('qcom', 'static void dwc3_qcom_set_role_notifier'),
        ('qcom', 'static void dwc3_qcom_run_stop_notifier'),
    ],
    'dwc.inc': [
        ('gadget', 'static void dwc3_stop_active_transfers'),
        ('gadget', 'static void dwc3_ep0_reset_state'),
        ('gadget', 'static int dwc3_gadget_run_stop'),
        ('gadget', 'static int dwc3_gadget_soft_disconnect'),
        ('gadget', 'static int dwc3_gadget_soft_connect'),
        ('gadget', 'static int dwc3_gadget_pullup'),
        ('gadget', 'static int __dwc3_gadget_start(struct dwc3 *dwc)'),
        ('gadget', 'static int dwc3_gadget_start(struct usb_gadget *g,'),
        ('gadget', 'static int dwc3_gadget_stop'),
        ('gadget', 'int dwc3_gadget_suspend'),
        ('gadget', 'int dwc3_gadget_resume'),
        ('gadget', 'static void dwc3_err_recovery_work'),
        ('core', 'int dwc3_core_soft_reset'),
        ('core', 'void dwc3_set_prtcap'),
        ('core', 'static void __dwc3_set_mode'),
        ('core', 'static int dwc3_suspend_common'),
        ('core', 'static int dwc3_resume_common'),
    ],
    'udc.inc': [
        ('udc', 'static int usb_gadget_connect_locked'),
        ('udc', 'static int usb_gadget_disconnect_locked'),
        ('udc', 'int usb_gadget_deactivate'),
        ('udc', 'int usb_gadget_activate'),
        ('udc', 'static int usb_udc_connect_control_locked'),
        ('udc', 'static void vbus_event_work'),
        ('udc', 'void usb_udc_vbus_handler'),
        ('udc', 'static inline int usb_gadget_udc_start_locked'),
        ('udc', 'static inline void usb_gadget_udc_stop_locked'),
        ('udc', 'static inline void usb_gadget_udc_set_speed'),
        ('udc', 'static inline void usb_gadget_enable_async_callbacks'),
        ('udc', 'static inline void usb_gadget_disable_async_callbacks'),
        ('udc', 'static int gadget_bind_driver'),
        ('udc', 'static void gadget_unbind_driver'),
        ('udc', 'static ssize_t soft_connect_store'),
    ],
}


def extract_function(src, signature):
    """Return the definition verbatim, skipping forward declarations."""
    start = 0
    while True:
        pos = src.find(signature, start)
        if pos < 0:
            raise ValueError(f'function not found: {signature}')
        start = pos + 1
        if pos and src[pos - 1] != '\n':
            continue
        i = pos + len(signature)
        # Scan the declaration tail up to either a definition brace or ';'.
        while i < len(src):
            if src.startswith('//', i):
                i = src.find('\n', i) + 1
            elif src.startswith('/*', i):
                i = src.find('*/', i + 2) + 2
            elif src[i] in '"\'':
                quote = src[i]
                i += 1
                while src[i] != quote:
                    i += 1 if src[i] != '\\' else 2
                i += 1
            elif src[i] == ';':
                break
            elif src[i] == '{':
                return src[pos:scan_braces(src, i) + 1]
            else:
                i += 1
        if i >= len(src):
            raise ValueError(f'unparsable declaration: {signature}')


def scan_braces(src, opening):
    depth = 0
    i = opening
    while i < len(src):
        if src.startswith('//', i):
            i = src.find('\n', i) + 1
            continue
        if src.startswith('/*', i):
            i = src.find('*/', i + 2) + 2
            continue
        if src[i] in '"\'':
            quote = src[i]
            i += 1
            while src[i] != quote:
                i += 1 if src[i] != '\\' else 2
            i += 1
            continue
        if src[i] == '{':
            depth += 1
        elif src[i] == '}':
            depth -= 1
            if depth == 0:
                return i
        i += 1
    raise ValueError(f'unclosed brace at {opening}')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--tree', required=True, type=Path,
                        help='git tree containing S1/upstream DWC3 and UDC sources')
    parser.add_argument('--rev', default='HEAD')
    args = parser.parse_args()

    def git(*cmd):
        return subprocess.check_output(['git', '-C', str(args.tree), *cmd], text=True)

    commit = git('rev-parse', '--verify', f'{args.rev}^{{commit}}').strip()
    sources = {}
    print(f'SOURCE commit={commit}')
    for key, path in FILES.items():
        sources[key] = git('show', f'{commit}:{path}')
        blob = git('rev-parse', f'{commit}:{path}').strip()
        print(f'BLOB {path} {blob}')

    with TemporaryDirectory() as tmp:
        tmp = Path(tmp)
        total = 0
        for inc, entries in GROUPS.items():
            chunks = []
            for key, sig in entries:
                body = extract_function(sources[key], sig)
                chunks.append(f'/* verbatim: {FILES[key]} :: {sig} */\n{body}\n')
                total += 1
            (tmp / inc).write_text('\n'.join(chunks))
        bundle = Path(__file__).with_suffix('.c')
        binary = tmp / 'h2-dd-interface'
        cc = os.environ.get('HOST_CC', 'cc')
        subprocess.run([
            cc, '-std=gnu11', '-O2', '-Wall', '-Werror',
            '-Wno-unused-parameter', '-Wno-unused-variable',
            '-Wno-unused-but-set-variable', '-Wno-missing-braces',
            '-I', str(tmp), str(bundle), '-o', str(binary),
        ], check=True)
        print(f'COMPILED functions_extracted={total}', flush=True)
        subprocess.run([str(binary)], check=True)


if __name__ == '__main__':
    main()
