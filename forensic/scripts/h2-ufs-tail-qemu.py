#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""K3: run the K2 witness in disposable UFS-PCI guests, never on a host disk."""
import argparse
import json
import os
from pathlib import Path
import re
import shutil
import subprocess as sp
import tempfile
import time
import uuid

from h2_ufs_recovery import Q, ROOT, need, sha, ufs
from h2_ufs_bundle import VARIANTS
from h2_ufs_inspection import classify
from h2_ufs_late_frame import ARM, FRAME, LINE, SLOT_BYTES, decode
from h2_ufs_tail_debug import decode_tail

HERE = Path(__file__).resolve().parent
OUT = ROOT / 'device/out'
K = OUT / VARIANTS['v2']['image_tree']
IMAGE = K / 'arch/arm64/boot/Image'
BASE = OUT / VARIANTS['v2']['bundle_dir']
OLD = BASE / 'bundle/h2_blk_late.ko'
PCI = BASE / 'pci/ufshcd-pci.ko'
PATCH = ROOT / 'kernel/usb/patches/h2-ufs-late/0003-h2-tail-debug.patch'
PATCHED = 'e2df3190127c4ea5be96fc3c1174ed17022e001cb535e7b1dfb826d02cc02828'
CASES = ('last', 'old', 'next', 'duplicate', 'after', 'no-time', 'off', 'gap', 'timeout')
FAULT = ('gap', 'timeout')


def build(work):
    src = ROOT / 'kernel/general/drafts/h2-ufs-late'
    module = work / 'h2_blk_late.c'
    shutil.copyfile(src / module.name, module)
    shutil.copyfile(HERE / 'h2_tail_writer.c', work / 'h2_tail_writer.c')
    sp.run(['patch', '--batch', '--forward', '-F0', '-p1', '-i', PATCH], cwd=work, check=True)
    need(sha(module) == PATCHED, 'unexpected patched source')
    fault = work / 'fault'
    fault.mkdir()
    shutil.copyfile(module, fault / 'witness.inc')
    shutil.copyfile(HERE / 'h2_tail_fault.c', fault / module.name)
    shutil.copyfile(src / 'Kbuild', fault / 'Kbuild')
    (work / 'Kbuild').write_text('obj-m := h2_blk_late.o h2_tail_writer.o\n')
    for d in (work, fault):
        sp.run(['bash', ROOT / 'kernel/build/scripts/build-kernel.sh', 'M=' + str(d), 'modules'],
               cwd=ROOT, check=True, env=dict(os.environ, KDIR=str(K), JOBS='2', ELDEN_SLOT_STRICT='1'))
    need(sha(IMAGE) == VARIANTS['v2']['image'] and sha(K / '.config') == VARIANTS['v2']['config'],
         'frozen inputs changed')


def guest(work, dest, case, module, writer):
    # Only the QEMU test writer prints. Its place in the dumper list controls
    # which side of the observer's frozen end the same PL011 sequence lands on.
    extra = ''
    if case not in ('last', 'no-time'):
        extra = f'insmod /writer.ko duplicate={int(case == "duplicate")}\n'
    opts = f'debug={int(case != "off")}' + (' gap=1' if case == 'gap' else '')
    witness = f'insmod /h2_blk_late.ko boot_id="$boot" challenge="$challenge" blkdev=/dev/sda {opts}\n'
    order = witness + extra if case == 'after' else extra + witness
    init = Q['INIT_BASE'] + ufs.SETUP + '\n' + order + r'''mod=$(sha256sum /h2_blk_late.ko | cut -d' ' -f1)
printf 'H2-WRITER %s\n' "$(sha256sum /writer.ko | cut -d' ' -f1)"
printf 'H2-UFS %s sda 4096 0:0:0:49488\n' "$(sha256sum /ufshcd-pci.ko | cut -d' ' -f1)"
''' + Q['ACK']
    return Q['build'](work, module, dest, PCI, init=init, extras={'writer.ko': writer.read_bytes()})


def check_after_go(after, case):
    stamp = rb'' if case == 'no-time' else rb'\[ *[0-9]+\.[0-9]{6}\]'
    lines = after.splitlines(keepends=True)
    pattern = re.compile(rb'(<[0-8]>)' + stamp + rb'\[    T1\] ([^\n]+\n)')
    plain = []
    for s in lines:
        m = pattern.fullmatch(s)
        need(m, 'missing PL011 level, timestamp or PID 1')
        plain.append(m[1] + m[2])
    hit = b'<0>reboot: Restarting system\n'
    expected = [b'<8>reboot: Restarting system\n', b'<5>sd 0:0:0:0: [sda] Synchronizing SCSI cache\n']
    if case in ('last', 'no-time'):
        expected += [hit]
    else:
        expected += [b'<5>H2-head\n', hit, hit if case == 'duplicate' else b'<5>H2-first\n',
                     b'<5>H2-second\n']
    expected += [b'<6>h2_deferred_shutdown_replay: count=1\n']
    need(plain == expected, 'unexpected PL011 order: ' + repr(plain))
    i = expected.index(hit)
    return lines[i], lines[i+1]


def verify(case, a, x, boot, token, hit, following):
    armed = decode(a, ARM, boot, token)
    label = classify(x, a, boot, token)
    _, _, n, _, _, floor, seq, end, ns, data, _ = FRAME.unpack_from(x)
    width = end - floor
    if case in ('last', 'after'):
        frame = decode(x, LINE, boot, token, hit, arm_end=armed.end)
        need(width == (1 if case == 'last' else 2), 'unexpected strict window')
        return f'LINE scan_ns={frame.scan_ns}'
    if case == 'off':
        need(label == 'ARM' and x == a, 'debug off changed ARM')
        return 'ARM'
    need(label == 'DIAGNOSTIC' and floor >= armed.end and data[:len(hit)] == hit and ns == len(hit),
         'not a diagnostic for this hit')
    try:
        decode(x, LINE, boot, token, arm_end=armed.end)
    except ValueError as e:
        need(str(e) == 'version/kind mismatch', 'unexpected reject reason')
    else:
        raise ValueError('diagnostic accepted as LINE')
    need(width == (1 if case == 'no-time' else 4), 'unexpected diagnostic window')
    if case in ('old', 'no-time'):
        need(seq == 6 and n == len(hit), 'expected old reason 6')
        return 'DIAG6'
    diag = decode_tail(x, a, boot, token)
    need(diag.offset == 1, 'missed syscore prefix')
    if case in FAULT:
        need(diag.status == case and not any(data[54:]), 'fault did not erase successor')
    else:
        need(diag.status == 'observed' and diag.next_length == len(following) and
             diag.next_match == (case == 'duplicate') and diag.truncated == (len(following) > 32)
             and diag.prefix == following[:32], 'successor differs from PL011')
    return f'DIAG9 +{diag.offset} {diag.status} length={diag.next_length} match={diag.next_match}'


def run(work, case):
    dest = work / case
    dest.mkdir()
    writer = work / 'h2_tail_writer.ko'
    module = OLD if case == 'old' else (work / 'fault' if case in FAULT else work) / 'h2_blk_late.ko'
    initrd = guest(work, dest, case, module, writer)
    token = str(uuid.uuid4())
    cmd = Q['cmdline']('no-time' if case == 'no-time' else 'restart', token, True)
    meta = dict(limit=55, qmp=[], shutdown=[], case=case, image=sha(IMAGE), module=sha(module),
                writer=sha(writer), initrd=sha(initrd), pci=sha(PCI), challenge=token)
    disk = dest / 'blk.raw'
    disk.write_bytes(b'K3'.ljust(SLOT_BYTES, b'\0') + ufs.TAIL)
    trace = dest / 'stderr'
    arm = start = None

    def handshake(proc, raw):
        nonlocal arm, start
        rows = re.findall(Q['IDENTITY'], raw, re.M)
        if not rows:
            return False
        (row,) = rows
        boot, mod, fdt, args = (s.decode().rstrip('\r') for s in row)
        need(mod == meta['module'] and cmd == args and boot != token, 'guest identity')
        ufs.check_arm(raw, meta['pci'])
        need(re.findall(rb'^H2-WRITER ([a-f0-9]{64})\r?$', raw, re.M) == [meta['writer'].encode()],
             'writer identity')
        arm = ufs.slot(disk.read_bytes())
        decode(arm, ARM, boot, token)
        start = trace.read_bytes()
        ufs.arm_commands(start)
        meta.update(boot=boot, fdt=fdt, arm_ns=time.monotonic_ns(), scsi_arm_bytes=len(start))
        proc.stdin.write(b'ok\n')
        proc.stdin.flush()
        meta['go_ns'] = time.monotonic_ns()
        return True

    Q['boot_vm'](IMAGE, initrd, dest, ufs.DEVICES, cmd, meta, handshake)
    need(meta['rc'] == 0 and meta['qmp'] == [{'guest': True, 'reason': 'guest-reset'}] and
         meta['start_ns'] < meta['arm_ns'] < meta['go_ns'] < meta['stop_ns'], 'guest disposition')
    raw = (dest / 'serial.log').read_bytes()
    need(len(re.findall(Q['IDENTITY'], raw, re.M)) == 1, 'duplicate ARM')
    log = raw.replace(b'\r\n', b'\n')
    go = b'H2-GO ' + meta['boot'].encode() + b'\n'
    need(log.count(b'H2-GO ') == log.count(go) == 1 and not re.search(
        rb'Kernel panic|BUG:|WARNING:|Oops:|turning off the locking', log), 'GO or kernel fault')
    before, _, after = log.partition(go)
    need(before.endswith(b'\nok\n') and not re.search(rb'^<0>.*Restarting system', before, re.M),
         'ack or pre-GO reboot')
    hit, following = check_after_go(after, case)
    scsi = trace.read_bytes()
    need(scsi.startswith(start), 'controller trace changed')
    suffix = scsi[len(start):]
    if case == 'off':
        need(ufs.parse_ops(suffix.splitlines()) == [(0, 0x35), (0xd0, 0x1b)], 'unexpected late write')
    else:
        ufs.check_scsi(start, suffix, 'v2', 'restart')
    slot = ufs.slot(disk.read_bytes())
    result = verify(case, arm, slot, meta['boot'], token, hit, following)
    meta.update(result=result, arm_hex=arm.hex(), final_hex=slot.hex(), after_go=after.decode(),
                serial_sha256=sha(dest / 'serial.log'), scsi_sha256=sha(trace), disk_sha256=sha(disk))
    (dest / 'run.json').write_text(json.dumps(meta, indent=2) + '\n')
    print('PASS', case, result, flush=True)
    return meta


def replay(rows):
    """Recheck ARM, sector and independent PL011 excerpts, not full QMP/SCSI."""
    need([r['case'] for r in rows] == list(CASES), 'case order or coverage')
    ids = set()
    for row in rows:
        case, boot, token = (row[k] for k in ('case', 'boot', 'challenge'))
        ids.update((uuid.UUID(boot), uuid.UUID(token)))
        hit, following = check_after_go(row['after_go'].encode('ascii'), case)
        result = verify(case, bytes.fromhex(row['arm_hex']), bytes.fromhex(row['final_hex']),
                        boot, token, hit, following)
        need(result == row['result'], 'unexpected interpretation')
        print(case, result)
    need(len(ids) == len(CASES) * 2, 'repeated ID')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--replay', type=Path, help='check saved QEMU frames and PL011 excerpts only')
    args = parser.parse_args()
    if args.replay:
        replay(json.loads(args.replay.read_text()))
        return
    need(ufs.variant(dict(image=sha(IMAGE), module=sha(OLD), pci=sha(PCI))) == 'v2', 'UFS2 only')
    work = Path(tempfile.mkdtemp(prefix='h2-k3-', dir=OUT))
    print('private output:', work, flush=True)
    build(work)
    rows = [run(work, case) for case in CASES]
    replay(rows)
    (work / 'guests.json').write_text(json.dumps(rows, indent=2) + '\n')
    print('PASS', len(CASES), 'guests; no hardware')


if __name__ == '__main__':
    main()
