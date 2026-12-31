#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""QEMU only: fresh A1 build directory + pinned A2 kernel/module -> new work directory.

Run hs-mux-h2-qemu.py IMAGE BASE build first. Only WORK/evidence is for export.
The raw disk and complete PL011/hvc0 streams stay in the temporary workspace.
"""
import argparse
import gzip
import json
from pathlib import Path
import re
import runpy
import shutil
import socket
import struct
import subprocess as sp
import tempfile
import time
import uuid
import zlib

ROOT = Path(__file__).resolve().parents[2]
BUILDER = ROOT / 'kernel/usb/scripts/hs-mux-h2-qemu.py'
A1 = runpy.run_path(str(BUILDER))
sha = A1['sha']
A2 = ROOT / 'device/out/h2-ufs-late'
IMAGE = A2 / 'k/arch/arm64/boot/Image'
MODULE = A2 / 'bundle/h2_blk_late.ko'
KERNEL_SHA = '2bfa6a63203cbcef6270100ea48c2d80b3c03185cdb57a4bbe5989a62d433525'
MODULE_SHA = '8d2414bd668efc8a2fd462b9bbd2e2cffc3dfad413f0cc49205b30c4f207a563'
CASES = ('ignore-serial', 'disconnected', 'nosplash')
SECTOR = struct.Struct('<BBH16s16sQQQQ88sI')
ARM_ID = rb'^H2-ARM ([0-9a-f-]{36}) ([0-9a-f]{64}) ([0-9a-f]{64}) (.+)\n'
RESTART = rb'<0>\[( *[1-9][0-9]{0,4})\.[0-9]{6}\]\[    T1\] reboot: Restarting system\n'
# Before starting the A1 sampler/reboot job. Only the host sees the disk readback.
HANDSHAKE = '''test -d /sys/class/udc && test -z "$(ls -A /sys/class/udc)" || exit 1
test -b /dev/vda
boot=$(cat /proc/sys/kernel/random/boot_id)
challenge=
for arg in $(cat /proc/cmdline); do
    case "$arg" in h2challenge=*) challenge=${arg#*=} ;; esac
done
test -n "$challenge"
insmod /h2_blk_late.ko boot_id="$boot" challenge="$challenge" blkdev=/dev/vda offset=0
mod=$(sha256sum /h2_blk_late.ko)
fdt=$(sha256sum /sys/firmware/fdt)
exec 3<>/dev/ttyAMA0
printf 'H2-ARM %s %s %s %s\\n' "$boot" "${mod%% *}" "${fdt%% *}" "$(cat /proc/cmdline)" >&3
read -r -t 10 ack <&3
test "$ack" = ok
printf 'H2-GO %s\\n' "$boot" >&3
exec 3>&-
'''


def need(ok, why):
    if not ok:
        raise ValueError(why)


def save(path, data):
    path.write_text(json.dumps(data, indent=2) + '\n')


def build(base, work):
    for path, digest in ((IMAGE, KERNEL_SHA), (MODULE, MODULE_SHA)):
        need(path.is_file() and sha(path) == digest, 'wrong A2 input: ' + path.name)
    original = (base / 'a1.cpio.gz').read_bytes()
    fixture = sp.check_output(['cpio', '--quiet', '-i', '--to-stdout', 'fixture'],
                              input=gzip.decompress(original)).decode()
    anchor = 'sampler "'
    request = 'systemctl --no-block --job-mode=replace-irreversibly start reboot.target'
    need(fixture.count(anchor) == fixture.count(request) == 1 and fixture.index(anchor) < fixture.index(request),
         'unexpected A1 fixture')
    fixture = fixture.replace(anchor, HANDSHAKE + anchor).replace(request, 'head -n 1 /run/samples\n' + request)
    with tempfile.TemporaryDirectory(dir=work) as tmp:
        overlay = Path(tmp)
        A1['put'](overlay / 'fixture', fixture)
        shutil.copyfile(MODULE, overlay / MODULE.name)
        addition = sp.check_output(['cpio', '--quiet', '-o', '--format=newc', '--owner=0:0', '--reproducible'],
                                   cwd=tmp, input=b'fixture\nh2_blk_late.ko\n')
    guest = work / 'guest.cpio.gz'
    guest.write_bytes(original + gzip.compress(addition, mtime=0))
    paths = [IMAGE, MODULE, BUILDER, Path(__file__), Path(__file__).with_name('shutdown-sample.c'),
             base / 'a1.cpio.gz', guest, *sorted(base.glob('*.deb'))]
    inputs = {p.name: sha(p) for p in paths}
    for name, digest in A1['DEBS'].items():
        need(inputs[Path(name).name + '_arm64.deb'] == digest, 'A1 package mismatch')
    for row in (base / 'root.sha256').read_text().splitlines():
        digest, name = row.split('  ')
        if name in ('usr/bin/sampler', 'usr/bin/busybox', 'usr/lib/systemd/systemd', 'usr/sbin/plymouthd',
                    'usr/bin/plymouth', 'usr/lib/systemd/systemd-shutdown', 'usr/lib/systemd/system/plymouth-reboot.service'):
            inputs[name] = digest
    save(work / 'evidence/inputs.json', dict(sha256=inputs, qemu=sp.check_output(
        ['qemu-system-aarch64', '--version'], text=True).splitlines()[0]))
    return guest


def cmdline(case, challenge):
    return ('console=ttyAMA0,115200 ' + A1['ARMS'][case] + ' console=tty0 loglevel=8 ignore_loglevel '
            'console_msg_format=syslog panic=-1 a1_guest h2challenge=' + challenge)


def identity(serial, meta):
    matches = re.findall(ARM_ID, serial, re.M)
    need(len(matches) == 1, 'unique ARM')
    boot, module, fdt, cmd = (b.decode() for b in matches[0])
    need(str(uuid.UUID(boot)) == boot and module == MODULE_SHA and
         cmd == cmdline(meta['case'], meta['challenge']), 'ARM UUID/module/cmdline')
    return boot, fdt


def frame(raw, meta, truth=None):
    # h2_blk_late.c v1; apply the stricter reader bound, not the 256/50ms producer ceiling.
    need(len(raw) == 512 and not any(raw[SECTOR.size:]), 'sector size/tail')
    ver, kind, n, boot, nonce, floor, seq, end, ns, data, crc = SECTOR.unpack_from(raw)
    need(ver == 1 and kind == (1 if truth is None else 2) and zlib.crc32(raw[:SECTOR.size-4]) == crc,
         'frame version/kind/CRC')
    need(boot == uuid.UUID(meta['boot']).bytes and nonce == uuid.UUID(meta['challenge']).bytes and
         bytes(16) not in (boot, nonce) and boot != nonce, 'frame identity')
    need(n <= len(data) and not any(data[n:]), 'payload padding')
    if truth is None:
        need(floor == seq == end and ns == n == 0, 'ARM fields')
    else:
        need(meta['arm_end'] <= floor and 0 < end - floor <= 16 and seq == end - 1 and ns < 5_000_000,
             'LINE sequence/budget')
        match = re.fullmatch(RESTART, data[:n])
        need(match and match[1] == b'%5d' % int(match[1]) and data[:n] == truth, 'LINE != PL011')
    return dict(floor=floor, seq=seq, end=end, scan_ns=ns, length=n, crc32=f'{crc:08x}')


def stacks(samples, boot, stalled):
    rows = samples.splitlines()
    header = f'boot={boot} clock=MONOTONIC_us format=1'
    need({header, 'A1 consoles=ttyAMA0 ttyGS0 tty0', 'A1 udc_count=0', 'TimeoutStartUSec=1min 30s',
          'TimeoutStopUSec=15s'} <= set(rows), 'hvc0 UUID/consoles/UDC/service')
    pid = [s for s in rows if re.match(r'^\d+ \d+ 1 0 systemd S wait_woken writev console - '
                                       r'wait_woken,n_tty_write,.*redirected_tty_write,.*__arm64_sys_writev,', s)]
    gs = [s for s in rows if re.match(r'^\d+ \d+ \d+ \d+ plymouthd S wait_woken write ttyGS0 blocking '
                                      r'wait_woken,n_tty_write,.*__arm64_sys_write,', s)]
    live = [s for s in rows if re.match(r'^\d+ \d+ 1 0 systemd ', s)]
    need(live, 'no PID 1 samples')
    evidence = dict(header=rows[:8] + [header], first_pid1=live[0], last_pid1=live[-1])
    if not stalled:
        need('wait_woken write ttyGS0' not in samples and 'wait_woken writev console' not in samples,
             'unexpected write wait')
        return evidence
    need(gs and pid, 'missing both write stacks')
    for name, hits in [('gs', gs), ('pid1', pid)]:
        times = sorted({int(s.split()[0]) for s in hits})
        need(len({s.split()[2] for s in hits}) == 1 and len(times) >= 15, 'short or mixed wait: ' + name)
        evidence[name] = dict(first=hits[0], last=hits[-1], unique=len(times), span_us=[times[0], times[-1]])
    g, p = evidence['gs']['span_us'], evidence['pid1']['span_us']
    need(g[0] < p[0] and g[1] - g[0] > 90_000_000 and min(g[1], p[1]) - p[0] >= 20_000_000,
         'no sustained overlapping waits')
    return evidence


def check(meta, serial, samples, arm, last):
    case = meta['case']
    stalled = case == 'disconnected'
    need(identity(serial, meta) == (meta['boot'], meta['fdt']), 'changed ARM identity')
    need(meta['start_ns'] < meta['arm_ns'] < meta['ack_ns'] < meta['stop_ns'], 'host order')
    need(frame(arm, meta)['end'] == meta['arm_end'], 'changed ARM')
    need(not re.search(rb'Kernel panic|BUG:|WARNING:|Oops:|turning off the locking', serial), 'kernel fault')
    go = b'H2-GO ' + meta['boot'].encode() + b'\n'
    need(serial.count(b'H2-GO ') == serial.count(b'H2-ARM ') == serial.count(go) == 1 and
         serial.index(b'H2-ARM ') < serial.index(go), 'ARM/GO boundary')
    before, after = serial.split(go)
    need(b'systemd[1]: systemd 263-1 running in system mode' in before and
         b'systemd[1]: Reached target final.target' in after, 'real PID1/final target')
    starting = b'systemd[1]: Starting plymouth-reboot.service'
    started = b'systemd[1]: Started plymouth-reboot.service'
    finished = b'systemd[1]: Finished systemd-reboot.service'
    if case == 'nosplash':
        need(starting not in after and started not in after and
             re.search(rb'Plymouth Reboot Screen.*skipped, unmet condition.*nosplash', after), 'nosplash skip')
    else:
        need(starting in after and (started in after) == (not stalled), 'Plymouth startup state')
    obs = stacks(samples, meta['boot'], stalled)
    restart = b'reboot: Restarting system'
    if stalled:
        need(meta['cutoff'] and meta['rc'] == -9 and not meta['qmp'] and
             meta['stop_ns'] - meta['start_ns'] >= 144_000_000_000, 'expected host cutoff, no shutdown')
        need(restart not in serial and finished not in after and b'systemd-shutdown[1]' not in after,
             'unexpected shutdown progress')
        need(last == arm, 'ARM overwritten on stalled guest')
        result = 'ARM unchanged'
    else:
        need(not meta['cutoff'] and meta['rc'] == 0 and meta['qmp'] == [{'guest': True, 'reason': 'guest-reset'}],
             'not a guest reset')
        need(finished in after and b'systemd-shutdown[1]: Rebooting.' in after and
             serial.count(restart) == 1 and after.endswith(restart + b'\n'), 'reboot chain/PL011 tail')
        truth = after.splitlines(keepends=True)[-1]
        result = dict(frame(last, meta, truth), line=truth.decode())
    selected = [s.decode() for s in serial.splitlines(keepends=True) if re.search(
        rb'^H2-(ARM|GO) |systemd\[1\]: (systemd 263|.*(?:Plymouth Reboot Screen|plymouth-reboot.service|'
        rb'final.target|systemd-reboot.service|reboot.target))|systemd-shutdown\[1\]: Rebooting|reboot: Restarting', s)]
    return dict(pl011=selected, hvc0=obs, arm=arm.hex(), final=last.hex(), result=result)


def run(guest, case, seen):
    dest = guest.parent / case
    dest.mkdir()
    limit = 144 if case == 'disconnected' else 60
    meta = dict(case=case, challenge=str(uuid.uuid4()), guest=sha(guest), image=sha(IMAGE),
                limit=limit, cutoff=False, qmp=[])
    need(meta['image'] == KERNEL_SHA, 'A2 Image changed')
    disk = dest / 'blk.raw'
    with disk.open('xb') as f:
        f.write(b'H2-PAIR-EMPTY')
        f.truncate(1 << 20)
    args = ['qemu-system-aarch64', '-M', 'virt,acpi=off', '-cpu', 'cortex-a72', '-m', '1536', '-smp', '4',
            '-kernel', str(IMAGE), '-initrd', str(guest), '-no-reboot', '-nic', 'none', '-display', 'none',
            '-monitor', 'none', '-serial', 'stdio', '-qmp', 'unix:qmp,server=on,wait=off',
            '-device', 'virtio-rng-device', '-device', 'virtio-serial-device',
            '-chardev', 'file,id=obs,path=hvc0.log', '-device', 'virtconsole,chardev=obs',
            '-drive', 'file=blk.raw,format=raw,if=none,id=blk', '-device', 'virtio-blk-device,drive=blk',
            '-append', cmdline(case, meta['challenge'])]
    print('QEMU', case, flush=True)
    serial, hvc = dest / 'pl011.log', dest / 'hvc0.log'
    with serial.open('xb') as log, (dest / 'stderr').open('xb') as err, socket.socket(socket.AF_UNIX) as qmp:
        meta['start_ns'] = time.monotonic_ns()
        deadline = time.monotonic() + limit
        proc = sp.Popen(args, cwd=dest, stdin=sp.PIPE, stdout=log, stderr=err)
        try:
            while not (dest / 'qmp').exists() and time.monotonic() < deadline and proc.poll() is None:
                time.sleep(.01)
            need(proc.poll() is None and (dest / 'qmp').exists(), 'QMP startup')
            qmp.settimeout(3)
            qmp.connect(f'/proc/{proc.pid}/cwd/qmp')
            qmp.sendall(b'{"execute":"qmp_capabilities"}\n')
            while proc.poll() is None:
                if time.monotonic() >= deadline:
                    proc.kill()
                    meta['cutoff'] = True
                    break
                if 'ack_ns' not in meta:
                    data = serial.read_bytes().replace(b'\r\n', b'\n')
                    if re.search(ARM_ID, data, re.M):
                        meta['boot'], meta['fdt'] = identity(data, meta)
                        pair = {meta['boot'], meta['challenge']}
                        need(not seen.intersection(pair) and b'H2-GO ' not in data, 'stale ID/early GO')
                        seen.update(pair)
                        arm = disk.read_bytes()[:512]
                        meta['arm_end'] = frame(arm, meta)['end']
                        meta['arm_ns'] = time.monotonic_ns()
                        (dest / 'arm.hex').write_text(arm.hex() + '\n')
                        proc.stdin.write(b'ok\n')
                        proc.stdin.flush()
                        meta['ack_ns'] = time.monotonic_ns()
                time.sleep(.02)
            meta['rc'] = proc.wait(timeout=4)
            with qmp.makefile('rb') as events:
                messages = [json.loads(s) for s in events]
            need(any(m.get('return') == {} for m in messages), 'QMP capabilities not confirmed')
            meta['qmp'] = [m['data'] for m in messages if m.get('event') in ('SHUTDOWN', 'RESET')]
        finally:
            if proc.poll() is None:
                proc.kill()
                proc.wait(timeout=4)
            proc.stdin.close()
            meta['stop_ns'] = time.monotonic_ns()
            meta['sha256'] = {p.name: sha(p) for p in (serial, hvc, disk) if p.exists()}
            save(dest / 'run.json', meta)
    need('ack_ns' in meta, 'no ARM')
    raw = disk.read_bytes()
    need(len(raw) == 1 << 20 and not any(raw[512:]), 'out-of-slot write')
    proof = check(meta, serial.read_bytes().replace(b'\r\n', b'\n'), hvc.read_text(), arm, raw[:512])
    save(guest.parent / 'evidence' / (case + '.json'), dict(meta, **proof))
    print('PASS', case, 'ARM', meta['arm_end'], 'QMP', meta['qmp'], proof['result'], flush=True)


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('base', type=Path, help='fresh A1 build directory')
    p.add_argument('work', type=Path, help='new temporary output directory')
    args = p.parse_args()
    work = args.work.resolve()
    work.mkdir(mode=0o700)
    (work / 'evidence').mkdir()
    guest = build(args.base.resolve(), work)
    initial, seen = sha(guest), set()
    for case in CASES:
        need(sha(guest) == initial, 'guest changed')
        run(guest, case, seen)


if __name__ == '__main__':
    main()
