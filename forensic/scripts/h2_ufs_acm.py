#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Offline pilot: systemd/Plymouth, dummy_hcd ACM and a synthetic QEMU UFS LU.

This records observations, not a pass/fail verdict on the cause of a stall.
"""
import argparse
import gzip
import json
from pathlib import Path
import re
import runpy
import shutil
import subprocess as sp
import tempfile
import time
import uuid

import h2_ufs_recovery as recovery
from h2_ufs_recovery import Q, ROOT, digest, need, sha, ufs
from h2_ufs_late_frame import ARM, LINE, decode

HERE = Path(__file__).resolve().parent
A1 = runpy.run_path(str(ROOT / 'kernel/usb/scripts/hs-mux-h2-qemu.py'))
H = ROOT / 'device/out/h2-ufs-late-v2'
K = H.with_name(H.name + '-k')
IMAGE = K / 'arch/arm64/boot/Image'
PCI = H / 'pci/ufshcd-pci.ko'
MODULE = H / 'bundle/h2_blk_late.ko'
ACM = K / 'drivers/usb/class/cdc-acm.ko'
GUEST = HERE / 'h2-ufs-acm-guest.sh'
PTY = HERE / 'h2-ufs-acm-pty.sh'
DUMMY_SHA = 'bd900e02aa7e932b81326215b0be56a46f7e92ed78fb44cc86286a9068580ece'
ACM_SHA = '0937386c967d3d9ef33b9109d3ecc9f624d97fd0ad4260cd6af2084de47806b6'
ROOT_SHA = '6e8c1866c410ee82a63cb93fe405418154af1aa3d9787ad88b216dbb7ff65f0f'
GUEST_SHA = '2c13ae5b6a63ad66add5ade48164b3b94bd51e247762dbc46e00c8f13563379d'
PTY_SHA = '862af31f4009b124b864a287bebc0fa15aeea68ecd3b719e2f91f93cae3fcd54'
CASES = ('keep', 'keep-ignore', 'drop-ignore', 'drop', 'rebind', 'drop-nolog')
DEVICES = ufs.DEVICES + ['-device', 'virtio-rng-device', '-device', 'virtio-serial-device',
                         '-chardev', 'file,id=obs,path=hvc0.log', '-device', 'virtconsole,chardev=obs']


# Same cmdline and guest in both timed arms: only the four-byte command differs.
AT = (112, 130)
CUTOFFS = (145, 165)


def cmdline(case, challenge, paired=False, pty=False):
    need(case in CASES, 'unknown configuration')
    need(not pty or paired, 'PTY probes require a timed arm')
    need(case != 'drop-nolog' or pty, 'nolog requires timed PTY probes')
    arm = 'ignore-serial' if case.endswith('-ignore') else 'disconnected'
    flags = A1['ARMS']['nolog' if case == 'drop-nolog' else arm]
    link = 'keep' if case.startswith('keep') else 'drop'
    if paired:
        need(case in ('drop', 'rebind', 'drop-nolog'), 'paired arms require initial disconnect')
        flags += ' h2pair' + (' h2pty' if pty else '')
    return (f'console=ttyAMA0,115200 {flags} console=tty0 loglevel=8 ignore_loglevel '
            f'console_msg_format=syslog panic=-1 tp_printk a1_guest h2link={link} h2challenge={challenge}')


def build(dest, cache, dummy, m):
    need(ufs.variant(m) == 'v2' and sha(dummy) == DUMMY_SHA and sha(ACM) == ACM_SHA, 'guest modules')
    base = dest / 'base'
    base.mkdir()
    for name in A1['DEBS']:
        src = cache / (Path(name).name + '_arm64.deb')
        shutil.copyfile(src, base / src.name)
    A1['build'](base)
    need(sha(base / 'root.sha256') == ROOT_SHA, 'A1 root changed')
    with tempfile.TemporaryDirectory(dir=dest) as temp:
        path = Path(temp)
        for src, name in ((ACM, 'cdc-acm.ko'), (dummy, 'dummy_hcd.ko'), (MODULE, 'h2_blk_late.ko'),
                          (PCI, 'ufshcd-pci.ko')):
            shutil.copyfile(src, path / name)
        shutil.copyfile(GUEST, path / 'fixture')
        (path / 'setup').write_text(ufs.SETUP + '\n')
        (path / 'guard').write_bytes(recovery.control_parts()[1])
        backup = m['backup']
        args = (f"'{recovery.GEOMETRY}' {backup['gpt0-primary.bin']} {backup['gpt0-backup.bin']} "
                f"{backup['part.backup.img']} {m['module']}")
        probes = ufs.PROBES.replace('mkdir /trace\nmount -t tracefs tracefs /trace\ncd /trace',
                                    'cd /sys/kernel/tracing')
        (path / 'arm').write_text(f'''sh /guard - - "$boot" arm {args} "$challenge"
''' + probes + ' >&3\n' + (PTY.read_text() if 'pty' in m else ''))
        files = sorted(p.name for p in path.iterdir())
        overlay = sp.check_output(['cpio', '--quiet', '-o', '--format=newc', '--owner=0:0', '--reproducible'],
                                  cwd=temp, input=('\n'.join(files) + '\n').encode())
    initrd = dest / 'guest.cpio.gz'
    initrd.write_bytes((base / 'a1.cpio.gz').read_bytes() + gzip.compress(overlay, mtime=0))
    return initrd


def check_capture(m, serial, scsi, slot):
    """Cross-check the recorded sector against PL011 and controller I/O, not ACM causality."""
    boot, challenge = m['boot'], m['challenge']
    arm = bytes.fromhex(m['arm_hex'])
    decode(arm, ARM, boot, challenge, arm_end=m['arm_end'])
    recovery.check_channels(m, serial, scsi)
    pre, post = scsi[:m['scsi_arm_bytes']], scsi[m['scsi_arm_bytes']:]
    need(digest(pre) == m['scsi_arm_sha256'], 'ARM controller prefix changed')
    raw = serial.replace(b'\r\n', b'\n')
    go = b'H2-GO ' + boot.encode() + b'\n'
    acm = f'H2-ACM {boot} {challenge} configured high-speed\n'.encode()
    need(not m.get('pty') or m['pty'] == PTY_SHA, 'PTY probe input')
    identity = (boot, m['module'], m['fdt'], cmdline(m['scenario'], challenge, 'at' in m, 'pty' in m))
    before, marker, after = raw.partition(go)
    need(marker and raw.count(b'H2-GO ') == raw.count(b'H2-ACM ') == raw.count(b'H2-ARM ') == 1
         and acm in before and before.index(acm) < before.index(b'H2-ARM ')
         and re.findall(Q['IDENTITY'], before, re.M) == [tuple(x.encode() for x in identity)],
         'ACM/ARM/GO identity')
    lines = [s for s in raw.splitlines(True) if re.fullmatch(b'<0>' + Q['PLAIN'], s)]
    if 'cut_ns' in m:
        ufs.arm_commands(pre)
        need((m['scenario'] == 'drop' or 'at' in m) and not post and not lines and slot == arm
             and m['rc'] == -9 and not m['qmp'], 'cut disposition')
        return 'ARM at host cutoff'
    need(m['qmp'] == [{'guest': True, 'reason': 'guest-reset'}] and m['rc'] == 0,
         'missing guest reset')
    need(len(lines) == 1 and lines[0] in after.splitlines(True), 'missing unique PL011 line after GO')
    decode(slot, LINE, boot, challenge, lines[0], arm_end=m['arm_end'])
    ufs.check_scsi(pre, post, ufs.variant(m), 'restart')
    return 'LINE and guest reset'


def run(dest, cache, dummy, case, at=None, cutoff=None, *, pty=False):
    cmdline(case, '', at is not None, pty)  # Reject invalid combinations before creating a disk.
    if at is not None:
        cutoff = CUTOFFS[0] if cutoff is None else cutoff
        need(at in AT and cutoff in CUTOFFS, 'invalid timed arm')
    else:
        need(cutoff is None, 'cutoff is for paired arms only')
    dest.mkdir(mode=0o700)
    m = dict(scenario=case, image=sha(IMAGE), module=sha(MODULE), pci=sha(PCI), challenge=str(uuid.uuid4()),
             limit=165 if case in ('drop', 'rebind') else 45, shutdown=[], qmp=[])
    if at is not None:
        m.update(at=at, cutoff=cutoff, limit=cutoff + 45)
    if pty:
        m['pty'] = sha(PTY)
    disk = recovery.synthetic(m['challenge'])
    m.update(backup=recovery.backup(dest, disk), original=digest(disk))
    initrd = build(dest, cache, dummy, m)
    m.update(initrd=sha(initrd), acm=sha(ACM), dummy=sha(dummy), fixture=sha(GUEST), root=ROOT_SHA)
    append = cmdline(case, m['challenge'], at is not None, pty)
    hvc = dest / 'hvc0.log'
    scsi = dest / 'stderr'
    blk = dest / 'blk.raw'

    def arm(proc, serial):
        need(b'fixture.service: Failed' not in serial and b'Kernel panic' not in serial, 'fixture failed')
        found = re.findall(Q['IDENTITY'], serial, re.M)
        if not found:
            return False
        need(len(found) == 1 and b'H2-GO ' not in serial, 'multiple ARM or early GO')
        boot, mod, fdt, cmd = (s.decode().rstrip('\r') for s in found[0])
        need(mod == m['module'] and cmd == append and boot != m['challenge'], 'identity')
        slot = recovery.match_slot(blk, disk)
        frame = decode(slot, ARM, boot, m['challenge'])
        trace = scsi.read_bytes()
        ufs.arm_commands(trace)
        m.update(boot=boot, fdt=fdt, arm_end=frame.end, arm_hex=slot.hex(), arm_ns=time.monotonic_ns(),
                 scsi_arm_bytes=len(trace), scsi_arm_sha256=digest(trace), arm_disk=digest(disk))
        m['request_ns'] = time.monotonic_ns()
        proc.stdin.write(b'ok\n')
        proc.stdin.flush()
        print('ARM', boot, flush=True)
        return True

    def observe(proc):
        elapsed = time.monotonic_ns() - m['request_ns']
        if at is not None:
            if elapsed >= cutoff * 10**9:
                if 'cut_ns' not in m:
                    m['cut_ns'] = time.monotonic_ns()
                    proc.kill()
            elif 'step_ns' not in m and elapsed >= at * 10**9:
                # Freeze both prefixes before sending; do not include the response
                # or any part of a later sample in the pre-intervention evidence.
                for name, path in (('hvc', hvc), ('serial', dest / 'serial.log')):
                    data = path.read_bytes()
                    m[name + '_before'] = len(data)
                    m[name + '_before_sha256'] = digest(data)
                m['step_ns'] = time.monotonic_ns()
                proc.stdin.write(b'bind\n' if case == 'rebind' else b'sham\n')
                proc.stdin.flush()
            return
        if case == 'drop' and 'cut_ns' not in m and elapsed >= 135_000_000_000:
            m['cut_ns'] = time.monotonic_ns()
            proc.kill()
        if case == 'rebind' and 'bind_ns' not in m and elapsed >= 130_000_000_000:
            m['bind_ns'] = time.monotonic_ns()
            m['before_bind'] = hvc.stat().st_size
            proc.stdin.write(b'bind\n')
            proc.stdin.flush()

    try:
        Q['boot_vm'](IMAGE, initrd, dest, DEVICES, append, m, arm, observe=observe)
        m.update(final_hex=recovery.match_slot(blk, disk).hex(), writer_disk=digest(disk))
        serial, trace = (dest / 'serial.log').read_bytes(), scsi.read_bytes()
        m.update(serial_sha256=digest(serial), scsi_sha256=digest(trace), hvc_sha256=sha(hvc))
        print(check_capture(m, serial, trace, bytes.fromhex(m['final_hex'])))
    finally:
        (dest / 'run.json').write_text(json.dumps(m, indent=2) + '\n')


if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('cache', type=Path)
    p.add_argument('dummy', type=Path)
    p.add_argument('dest', type=Path)
    p.add_argument('case', choices=CASES)
    p.add_argument('--at', type=int, choices=AT,
                   help='seconds from host ACK: rebind sends bind, drop/drop-nolog send sham if still running')
    p.add_argument('--cutoff', type=int, choices=CUTOFFS, help='paired arms only; default: 145s from ACK')
    p.add_argument('--pty', action='store_true', help='trace TIOCCONS and PTY writes in both timed arms')
    a = p.parse_args()
    run(a.dest.resolve(), a.cache.resolve(), a.dummy.resolve(), a.case, a.at, a.cutoff, pty=a.pty)
