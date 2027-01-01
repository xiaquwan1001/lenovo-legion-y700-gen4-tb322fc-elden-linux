#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""QEMU-only validation of the C1 UFS-defer variant + h2_blk_late block witness.

Uses a disposable initramfs, a fresh raw disk, and normal reboot controls.
Use --ufs-pci with the matching external ufshcd-pci.ko for UFS WLUN traces;
otherwise the storage stand-in is virtio-blk (no UFS shutdown assertion).
"""
import argparse
import gzip
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import socket
import subprocess as sp
import sys
import tempfile
import time
import uuid

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'kernel/usb/scripts'))
sys.path.insert(0, str(Path(__file__).resolve().parent))
from h2_ufs_late_frame import ARM, LINE, SLOT_BYTES, decode
import h2_ufs_pci as ufs

MUSL = os.environ.get('MUSL_CC', str(Path.home() / 'toolchains/aarch64-linux-musl-cross/bin/aarch64-linux-musl-gcc'))
# PL011 is an independent witness, never synthesized from the frame or run.json.
PLAIN = rb'\[( {0,4}[1-9][0-9]{0,4})\.([0-9]{6})\]\[    T1\] reboot: Restarting system\n'
IDENTITY = rb'^H2-ARM ([0-9a-f-]{36}) ([0-9a-f]{64}) ([0-9a-f]{64}) (.+)\r?\n'


def sha(path):
    with Path(path).open('rb') as f:
        return hashlib.file_digest(f, 'sha256').hexdigest()


def require(cond, why):
    if not cond:
        raise ValueError(why)


def cmdline(case, challenge, pci=False):
    action = case if case in ('poweroff', 'command') else 'restart'
    return (f'console=ttyAMA0,115200 loglevel=8 ignore_loglevel console_msg_format=syslog '
            f'panic=-1 rdinit=/init h2_action={action} h2challenge={challenge}'
            + (' printk.time=0' if case == 'no-time' else '') + (' tp_printk' if pci else ''))


INIT_BASE = '''#!/bin/busybox sh
set -e
/bin/busybox --install -s /bin
mount -t devtmpfs devtmpfs /dev
mount -t proc proc /proc
mount -t sysfs sysfs /sys
exec 3<>/dev/ttyAMA0
exec </dev/null >&3 2>&1
boot=$(cat /proc/sys/kernel/random/boot_id)
challenge=$(tr ' ' '\\n' </proc/cmdline | sed -n 's/^h2challenge=//p')
'''

ACK = '''action=$(tr ' ' '\\n' </proc/cmdline | sed -n 's/^h2_action=//p')
printf 'H2-ARM %s %s %s %s\\n' "$boot" "$mod" "$(sha256sum /sys/firmware/fdt | cut -d' ' -f1)" "$(cat /proc/cmdline)"
# The pinned BusyBox ash, unlike dash, implements read -t.
# shellcheck disable=SC3045
read -r -t 8 ack <&3
[ "$ack" = ok ]
printf 'H2-GO %s\\n' "$boot" >&3
exec /late-pid1 "$action"
'''


def build(work, module, out, pci=None, *, init=None, extras=None):
    bb = work / 'busybox'
    if not bb.exists():
        data = gzip.decompress((ROOT / 'device/out/initramfs-slim.cpio.gz').read_bytes())
        r = sp.run(['cpio', '--quiet', '-i', '--to-stdout', 'bin/busybox'], input=data,
                   check=True, stdout=sp.PIPE)
        bb.write_bytes(r.stdout)
        bb.chmod(0o755)
    with tempfile.TemporaryDirectory(dir=out) as tmp:
        root = Path(tmp)
        (root / 'bin').mkdir()
        (root / 'dev').mkdir()
        (root / 'proc').mkdir()
        (root / 'sys').mkdir()
        shutil.copy(bb, root / 'bin/busybox')
        (root / 'bin/busybox').chmod(0o755)
        if module:
            shutil.copy(module, root / 'h2_blk_late.ko')
        if pci:
            shutil.copy(pci, root / 'ufshcd-pci.ko')
        if init is None:
            init = INIT_BASE + (ufs.SETUP + '\nblk=/dev/sda' if pci else 'blk=/dev/vda') + '''
insmod /h2_blk_late.ko boot_id="$boot" challenge="$challenge" blkdev="$blk" offset=0
mod=$(sha256sum /h2_blk_late.ko | cut -d' ' -f1)
''' + (ufs.PROBES if pci else '') + '\n' + ACK
        (root / 'init').write_text(init)
        (root / 'init').chmod(0o755)
        if module:
            sp.run([MUSL, '-static', '-O2', '-Wall', '-Wextra', '-Werror', '-o', root / 'late-pid1',
                    Path(__file__).with_name('h2-ufs-late-pid1.c')], check=True)
        for name, data in (extras or {}).items():
            (root / name).write_bytes(data)
        for p in root.iterdir():
            if p.is_file():
                os.utime(p, (0, 0))
        files = ['bin', 'bin/busybox']
        if module:
            files.extend(['h2_blk_late.ko', 'late-pid1'])
        files.extend(['init', 'dev', 'proc', 'sys'])
        files.extend(extras or {})
        if pci:
            files.append('ufshcd-pci.ko')
        overlay = sp.run(['cpio', '--quiet', '-o', '--format=newc', '--owner=0:0', '--reproducible'],
                         cwd=root, input=('\n'.join(files) + '\n').encode(), check=True,
                         stdout=sp.PIPE).stdout
    initrd = out / 'guest.cpio.gz'
    initrd.write_bytes(gzip.compress(overlay, mtime=0))
    return initrd


def verify_result(meta, raw, slot, *, scsi=None):
    """Check a completed run without starting QEMU or trusting saved LINE text."""
    if 'pci' in meta:
        ufs.check_shutdown(meta, raw, slot, scsi)
    return check_reset(meta, raw, slot)


def check_reset(meta, raw, slot):
    """PL011, QMP and frame only; storage checks belong to the disk fixture."""
    case, boot, challenge = meta['case'], meta['boot'], meta['challenge']
    require(case in ('restart', 'command', 'poweroff', 'no-time'), 'unknown case')
    require(type(meta['arm_end']) is int and 0 <= meta['arm_end'] < 2**64, 'ARM sequence')
    require(meta['start_ns'] < meta['arm_ns'] < meta['go_ns'] < meta['stop_ns'],
            'host order')
    reason = 'guest-shutdown' if case == 'poweroff' else 'guest-reset'
    require(meta['shutdown'] == [reason] and meta['rc'] == 0 and
            meta['qmp'] == [{'guest': True, 'reason': reason}], 'QMP disposition')
    require(not re.search(rb'Kernel panic|BUG:|WARNING:|Oops:|turning off the locking', raw), 'guest fault')
    normal = raw.replace(b'\r\n', b'\n')
    go = b'H2-GO ' + boot.encode() + b'\n'
    before, marker, after = normal.partition(go)
    require(marker and before.endswith(b'\n') and normal.count(b'H2-GO ') == 1, 'GO boundary')
    identity = (boot, meta['module'], meta['fdt'], cmdline(case, challenge, 'pci' in meta))
    require(re.findall(IDENTITY, before, re.M) == [tuple(s.encode() for s in identity)]
            and not re.search(IDENTITY, after, re.M), 'identity/cmdline')
    after_lines = after.splitlines(True)
    truth = [s for s in normal.splitlines(True) if re.fullmatch(b'<0>' + PLAIN, s)]
    expect_line = case == 'restart'
    require(len(truth) == int(expect_line) and (not truth or truth[0] in after_lines),
            'PL011 true-line count/order')
    # The user-facility imitation must be visible, but must never count as truth.
    fake = rb'<8>' + (PLAIN if case != 'no-time' else rb'\[    T1\] reboot: Restarting system\n')
    require(sum(bool(re.fullmatch(fake, s)) for s in after_lines) == 1, 'PID1 imitation')
    if expect_line:
        return decode(slot, LINE, boot, challenge, truth[0], arm_end=meta['arm_end'])
    suffix = {'command': b"reboot: Restarting system with command 'h2-test'\n",
              'poweroff': b'reboot: Power down\n',
              'no-time': b'<0>[    T1] reboot: Restarting system\n'}
    require(sum(s.startswith(b'<0>') and s.endswith(suffix[case])
                for s in after_lines) == 1, 'PL011 negative control')
    return decode(slot, ARM, boot, challenge, arm_end=meta['arm_end'])


def boot_vm(image, initrd, dest, devices, append, meta, handshake=None, *, prefix='', observe=None,
            readonly_id=None):
    """Boot once with the fixture's local blk.raw. Never attach a host block device."""
    require((dest / 'blk.raw').is_file() and not (dest / 'blk.raw').is_symlink(), 'not a fixture disk')
    drive = 'file=blk.raw,format=raw,if=none,id='
    if readonly_id is None:
        drive += 'blk'
    else:
        # VPD controls vary only the virtual drive ID, never the file or its access mode.
        require(re.fullmatch('[a-z][a-z0-9_]{0,31}', readonly_id), 'invalid read-only fixture ID')
        drive += readonly_id + ',readonly=on'
    channel = prefix + 'qmp'
    args = ['qemu-system-aarch64', '-M', 'virt,acpi=off', '-cpu', 'cortex-a72', '-m', '1536', '-smp', '4',
            '-kernel', str(image), '-initrd', str(initrd), '-no-reboot', '-nic', 'none',
            '-display', 'none', '-monitor', 'none', '-serial', 'stdio',
            '-qmp', f'unix:{channel},server=on,wait=off',
            '-drive', drive, *devices, '-append', append]
    serial = dest / (prefix + 'serial.log')
    stderr = dest / (prefix + 'stderr')
    with serial.open('xb') as log, stderr.open('xb') as err, socket.socket(socket.AF_UNIX) as qmp:
        meta['start_ns'] = time.monotonic_ns()
        deadline = time.monotonic() + meta['limit']
        proc = sp.Popen(args, cwd=dest, stdin=sp.PIPE, stdout=log, stderr=err)
        try:
            while not (dest / channel).exists() and time.monotonic() < deadline and proc.poll() is None:
                time.sleep(.01)
            require(proc.poll() is None and (dest / channel).exists(), 'QEMU did not start QMP')
            qmp.settimeout(3)
            qmp.connect(f'/proc/{proc.pid}/cwd/{channel}')
            qmp.sendall(b'{"execute":"qmp_capabilities"}\n')
            sent = handshake is None
            while proc.poll() is None:
                if time.monotonic() >= deadline:
                    proc.kill()
                    require(False, 'timeout')
                if not sent:
                    sent = handshake(proc, serial.read_bytes())
                elif observe is not None:
                    observe(proc)
                time.sleep(.005)
            require(sent, 'no ARM handshake')
            meta['rc'] = proc.wait(timeout=4)
            with qmp.makefile('rb') as events:
                messages = [json.loads(msg) for msg in events]
            require(any(m.get('return') == {} for m in messages), 'QMP not negotiated')
            for obj in messages:
                if obj.get('event') in ('SHUTDOWN', 'RESET'):
                    meta['qmp'].append(obj['data'])
                    meta['shutdown'].append(obj['data']['reason'])
        finally:
            if proc.poll() is None:
                proc.kill()
                proc.wait(timeout=4)
            proc.stdin.close()
            meta['stop_ns'] = time.monotonic_ns()


def run(image, initrd, module, dest, case, challenge, pci=None):
    dest.mkdir()
    meta = dict(case=case, challenge=str(challenge), image=sha(image), module=sha(module),
                initrd=sha(initrd), limit=45, shutdown=[], qmp=[], line_ns=None)
    devices = ['-device', 'virtio-blk-device,drive=blk', '-device', 'virtio-rng-device']
    if pci:
        meta['pci'] = sha(pci)
        meta['variant'] = ufs.variant(meta)
        devices = ufs.DEVICES
    blk = dest / 'blk.raw'
    with blk.open('xb') as f:
        f.write(b'QEMU-H2-UFS-SENTINEL'.ljust(SLOT_BYTES, b'\0'))
        if pci:
            f.write(ufs.TAIL)
        else:
            f.truncate(1 << 20)

    def handshake(proc, raw):
        nonlocal arm_slot, arm_trace
        if not re.search(IDENTITY, raw, re.M):
            return False
        found = re.findall(IDENTITY, raw, re.M)
        require(len(found) == 1, 'unique identity')
        boot, mod, fdt, cmd = (v.decode() for v in found[0])
        cmd = cmd.rstrip('\r')
        require(sha(module) == mod and cmd == cmdline(case, challenge, pci), 'identity/cmdline')
        disk = blk.read_bytes()
        arm_slot = ufs.slot(disk) if pci else disk[:SLOT_BYTES]
        arm = decode(arm_slot, ARM, boot, str(challenge))
        if pci:
            ufs.check_arm(raw, meta['pci'])
            arm_trace = (dest / 'stderr').read_bytes()
        meta.update(boot=boot, fdt=fdt, arm_ns=time.monotonic_ns(), arm_end=arm.end)
        proc.stdin.write(b'ok\n')
        proc.stdin.flush()
        meta['go_ns'] = time.monotonic_ns()
        return True

    arm_slot = arm_trace = None
    boot_vm(image, initrd, dest, devices, cmdline(case, challenge, pci), meta, handshake)
    serial, stderr = dest / 'serial.log', dest / 'stderr'
    raw = serial.read_bytes()
    meta['serial_sha256'] = hashlib.sha256(raw).hexdigest()
    disk = blk.read_bytes()
    final = ufs.slot(disk) if pci else disk[:SLOT_BYTES]
    trace = None
    if pci:
        trace = stderr.read_bytes()
        require(trace.startswith(arm_trace), 'QEMU UFS trace prefix changed')
        # Export independent text streams, not summaries reconstructed from the frame.
        (dest / 'pl011.txt').write_bytes(ufs.check_arm(raw, meta['pci']))
        (dest / 'scsi.txt').write_bytes(trace)
        meta.update(arm_hex=arm_slot.hex(), final_hex=final.hex(), scsi_arm_bytes=len(arm_trace),
                    disk_sha256=hashlib.sha256(disk).hexdigest())
    frame = verify_result(meta, raw, final, scsi=trace)
    meta['line'] = frame.line.decode() if frame.line else None
    if frame.line:
        meta['window'] = [frame.floor, frame.seq, frame.end]
    (dest / 'run.json').write_text(json.dumps(meta, indent=2) + '\n')
    backend = {'v1': 'ufs1 (skip control)', 'v2': 'ufs2 (WLUN shutdown)'}.get(meta.get('variant'), 'virtio')
    print('PASS', backend, case, meta['boot'], meta['shutdown'], meta.get('line'), flush=True)


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--ufs-pci', type=Path, metavar='KO', help='QEMU-only ufshcd-pci.ko; use UFS, not virtio')
    p.add_argument('image', type=Path)
    p.add_argument('module', type=Path)
    p.add_argument('out', type=Path)
    p.add_argument('cases', nargs='+', choices=('restart', 'command', 'poweroff', 'no-time'))
    a = p.parse_args()
    a.out.mkdir(parents=True)
    work = a.out / 'work'
    work.mkdir()
    guest = build(work, a.module.resolve(), a.out.resolve(), a.ufs_pci)
    for i, case in enumerate(a.cases, 1):
        run(a.image.resolve(), guest, a.module.resolve(), a.out.resolve() / f'{i:02d}-{case}',
            case, uuid.uuid4(), a.ufs_pci)


if __name__ == '__main__':
    main()
