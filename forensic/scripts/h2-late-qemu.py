#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Guest only: C1 printk witness vs PL011, with an independent ivshmem-plain BAR."""
import argparse
import gzip
import hashlib
import json
import mmap
import os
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
A1 = runpy.run_path(str(ROOT / 'kernel/usb/scripts/hs-mux-h2-qemu.py'))
IMAGE = 'dec4385db8001ab118db026ae9bde0b0b609035f6cb2b2ccc671ec4e28b37b72'
BASE = '9fbd6451ecf65a9c9d8fafc7067ec0baf40d50568286e4adb39dacba347b709a'
PAIR = ('ignore-serial', 'disconnected')
CASES = ('restart', 'busy', 'poweroff', 'command', 'no-time', 'no-console', *PAIR)
FRAME = struct.Struct('<BBH16s16sQQQQ88sI')
BUSY = bytes(160) + b'BUSY' + bytes(92)
PLAIN = rb'\[( {0,4}[1-9][0-9]{0,4})\.([0-9]{6})\]\[    T1\] reboot: Restarting system\n'
IDENTITY = rb'^H2-ARM ([0-9a-f-]{36}) ([0-9a-f]{64}) ([0-9a-f]{64}) (.+)\r?\n'


def require(condition, why):
    if not condition:
        raise ValueError(why)


def sha(data):
    return hashlib.sha256(data).hexdigest()


def decode(slot, kind, boot, challenge):
    require(len(slot) == 256 and slot[160:] == b'H2C1' + bytes(92), 'slot size/commit')
    version, typ, n, b, c, floor, seq, end, ns, data, crc = FRAME.unpack_from(slot)
    require(zlib.crc32(slot[:156]) == crc, 'CRC')
    require((version, typ) == (1, kind) and kind in (1, 2), 'version/type')
    require(b == uuid.UUID(boot).bytes and c == uuid.UUID(challenge).bytes and
            bytes(16) not in (b, c), 'boot/challenge')
    require(n <= len(data) and not any(data[n:]), 'length/padding')
    if kind == 1:
        require(floor == seq == end and n == ns == 0, 'ARM fields')
    else:
        require(0 < end - floor <= 16 and seq == end - 1 and ns < 5000000, 'snapshot/budget')
        m = re.fullmatch(b'<0>' + PLAIN, data[:n])
        require(m and m[1] == b'%5d' % int(m[1]), 'not a complete T1 kernel emerg line')
    return floor, seq, end, ns, data[:n]


def cmdline(case):
    if case in PAIR:
        return ('console=ttyAMA0,115200 ' + A1['ARMS'][case] +
                ' console=tty0 loglevel=8 ignore_loglevel panic=-1 a1_guest')
    action = case if case in ('poweroff', 'command') else 'restart'
    console = 'tty0' if case == 'no-console' else 'ttyAMA0,115200'
    return (f'console={console} loglevel=8 ignore_loglevel console_msg_format=syslog '
            'panic=-1 rdinit=/late-init late_action=' + action +
            (' printk.time=0' if case == 'no-time' else ''))


def identity(serial, meta):
    found = re.findall(IDENTITY, serial, re.M)
    require(len(found) == 1, 'unique PL011 identity')
    boot, module, fdt, cmd = (v.decode() for v in found[0])
    cmd = cmd.rstrip('\r')
    require(str(uuid.UUID(boot)) == boot and module == meta['module'] and
            cmd == cmdline(meta['case']), 'guest identity/module/cmdline')
    return boot, fdt, sha(cmd.encode())


def verify(meta, serial, slots):
    case, nonce = meta['case'], meta['challenge']
    require(case in CASES and meta['image'] == IMAGE and meta['base'] == BASE, 'C1 inputs')
    require(sha(serial) == meta['serial_sha256'] and sha(slots) == meta['slots_sha256'], 'artifact digest')
    require(len(slots) == 528 and slots[512:] == uuid.UUID(nonce).bytes, 'mailbox layout')
    boot, fdt, cmd_sha = identity(serial, meta)
    require((boot, fdt, cmd_sha) == (meta['boot'], meta['fdt'], meta['cmd_sha256']), 'saved identity')
    arm = decode(slots[:256], 1, boot, nonce)
    require(meta['start_ns'] < meta['arm_ns'] <= meta['go_ns'] < meta['stop_ns'], 'host ordering')
    require(serial.count(b'H2-ARM ') == 1 and serial.count(b'H2-GO ') == 1 and
            serial.index(b'H2-ARM ') < serial.index(b'H2-GO '), 'ARM before GO')
    require(not re.search(rb'Kernel panic|BUG:|WARNING:|Oops:|turning off the locking', serial), 'guest fault')
    normal = serial.replace(b'\r\n', b'\n')
    require(normal.count(b'H2-GO ' + boot.encode() + b'\n') == 1, 'one request boundary')
    after = normal.split(b'H2-GO ' + boot.encode() + b'\n')[1]
    prefix = b'' if case in PAIR else b'<0>'
    truth = [s for s in normal.splitlines(True) if re.fullmatch(prefix + PLAIN, s)]
    if case == 'no-console':
        require(not after and b'reboot: Restarting system' not in normal, 'PL011 must be silent after GO')
    elif case not in PAIR:
        fake = rb'<8>' + (PLAIN if case != 'no-time' else rb'\[    T1\] reboot: Restarting system\n')
        require(sum(bool(re.fullmatch(fake, s)) for s in after.splitlines(True)) == 1, 'PID1 imitation')
    expect = case in ('restart', 'ignore-serial', 'busy')
    require(len(truth) == int(expect) and (not expect or after.endswith(truth[0])), 'PL011 restart count/tail')
    require(meta['qmp'] == [dict(guest=True, reason=r) for r in meta['shutdown']], 'QMP event data')
    if case == 'disconnected':
        require(meta['cutoff'] and meta['rc'] == -9 and meta['limit'] == 144 and
                meta['stop_ns'] - meta['start_ns'] >= 144_000_000_000 and
                not meta['shutdown'] and b'reboot: Restarting system' not in after,
                'expected bounded host cutoff')
    else:
        reason = 'guest-shutdown' if case == 'poweroff' else 'guest-reset'
        require(not meta['cutoff'] and meta['rc'] == 0 and meta['shutdown'] == [reason], 'QMP disposition')
    suffix = {'command': b"reboot: Restarting system with command 'h2-test'\n",
              'poweroff': b'reboot: Power down\n', 'no-time': b'<0>[    T1] reboot: Restarting system\n'}
    if case in suffix:
        expected = re.escape(suffix[case])
        if case != 'no-time':
            expected = rb'<0>\[ *[0-9]+\.[0-9]{6}\]\[    T1\] ' + expected
        require(after and re.fullmatch(expected, after.splitlines(True)[-1]), 'negative control PL011 tail')
    if case not in ('restart', 'ignore-serial', 'no-console'):
        require(slots[256:512] == (BUSY if case == 'busy' else bytes(256)) and
                meta['line_ns'] is None, 'unexpected LINE or modified busy slot')
        return 'ARM only'
    floor, seq, end, ns, line = decode(slots[256:512], 2, boot, nonce)
    require(meta['line_ns'] is not None and meta['go_ns'] < meta['line_ns'] <= meta['stop_ns'] and
            floor >= arm[2], 'stale or missing line')
    if case != 'no-console':
        require(line == (b'<0>' if case in PAIR else b'') + truth[0], 'PL011 byte mismatch')
    return f'ARM={arm[2]} window=[{floor},{end}) seq={seq} scan_ns={ns} len={len(line)} {line.decode().rstrip()}'


# Keep the A1 unit chain; arm before the 34-probe coexistence check, host ACK before reboot.
ARM = '''set -eu
boot=$(cat /proc/sys/kernel/random/boot_id)
insmod /h2_late.ko boot_id="$boot"
exec 3<>/dev/ttyAMA0
mod=$(sha256sum /h2_late.ko)
fdt=$(sha256sum /sys/firmware/fdt)
printf 'H2-ARM %s %s %s %s\\n' "$boot" "${mod%% *}" "${fdt%% *}" "$(cat /proc/cmdline)" >&3
read -r -t 8 ack <&3
test "$ack" = ok
printf 'H2-GO %s\\n' "$boot" >&3
exec 3>&-
'''
MINIMAL = '''#!/bin/sh
set -eu
/bin/busybox --install -s /bin
mount -t devtmpfs devtmpfs /dev
exec </dev/null >/dev/ttyAMA0 2>&1
mount -t proc proc /proc
mount -t sysfs sysfs /sys
''' + ARM + '''exec /late-pid1 "$late_action"
'''


def build(base, module, out):
    require(A1['sha'](base) == BASE, 'use the archived trace-overlap cpio')
    original = base.read_bytes()
    fixture = sp.check_output(['cpio', '--quiet', '-i', '--to-stdout', 'fixture'],
                              input=gzip.decompress(original)).decode()
    anchor = '/bin/sh -e /arm.sh '
    require(fixture.count(anchor) == 1, 'fixture shape')
    with tempfile.TemporaryDirectory(dir=out) as tmp:
        root = Path(tmp)
        shutil.copyfile(module, root / 'h2_late.ko')
        A1['put'](root / 'fixture', fixture.replace(anchor, ARM + anchor))
        A1['put'](root / 'late-init', MINIMAL, 0o755)
        sp.run([A1['MUSL'], '-static', '-O2', '-Wall', '-Wextra', '-Werror', '-o', root / 'late-pid1',
                Path(__file__).with_name('h2-late-pid1.c')], check=True)
        for p in root.iterdir():
            os.utime(p, (0, 0))
            p.chmod(0o755 if p.name.startswith('late-') else 0o644)
        overlay = sp.check_output(['cpio', '--quiet', '-o', '--format=newc', '--owner=0:0', '--reproducible'],
                                  cwd=root, input=b'fixture\nh2_late.ko\nlate-init\nlate-pid1\n')
    initrd = out / 'guest.cpio.gz'
    initrd.write_bytes(original + gzip.compress(overlay, mtime=0))
    return initrd


def run(image, initrd, module, dest, case):
    dest.mkdir()
    pair = case in PAIR
    limit = 144 if case == 'disconnected' else 45
    challenge = uuid.uuid4()
    meta = dict(case=case, challenge=str(challenge), image=IMAGE, base=BASE, module=A1['sha'](module),
                initrd=A1['sha'](initrd), limit=limit, cutoff=False, shutdown=[], qmp=[], line_ns=None)
    args = ['qemu-system-aarch64', '-M', 'virt,acpi=off', '-cpu', 'cortex-a72', '-m', '1536', '-smp', '4',
            '-kernel', str(image), '-initrd', str(initrd), '-no-reboot', '-nic', 'none', '-display', 'none',
            '-monitor', 'none', '-serial', 'stdio', '-qmp', 'unix:qmp,server=on,wait=off',
            '-object', 'memory-backend-file,id=mb,size=1M,mem-path=bar,share=on',
            '-device', 'ivshmem-plain,memdev=mb', '-device', 'virtio-rng-device', '-append', cmdline(case)]
    if pair:
        with (dest / 'trace.ext4').open('xb') as f:
            f.truncate(32 << 20)
        sp.run(['mkfs.ext4', '-q', dest / 'trace.ext4'], check=True)
        args.extend(['-device', 'virtio-serial-device', '-chardev', 'file,id=obs,path=trace.samples',
                     '-device', 'virtconsole,chardev=obs', '-drive', 'file=trace.ext4,format=raw,if=none,id=trace',
                     '-device', 'virtio-blk-device,drive=trace'])
    print('QEMU', case, challenge, flush=True)
    # AF_UNIX has a short path limit, independent of the project root length.
    serial = dest / 'trace.log'
    with (dest / 'bar').open('x+b') as f:
        f.truncate(1 << 20)
        bar = mmap.mmap(f.fileno(), 0)
    with bar, serial.open('xb') as log, (dest / 'stderr').open('xb') as err, socket.socket(socket.AF_UNIX) as qmp:
        bar[512:528] = challenge.bytes
        if case == 'busy':
            bar[256:512] = BUSY
        meta['start_ns'] = time.monotonic_ns()
        deadline = time.monotonic() + limit
        proc = sp.Popen(args, cwd=dest, stdin=sp.PIPE, stdout=log, stderr=err)
        try:
            while not (dest / 'qmp').exists() and time.monotonic() < deadline and proc.poll() is None:
                time.sleep(.01)
            require(proc.poll() is None and (dest / 'qmp').exists(), 'QEMU did not start QMP')
            qmp.settimeout(3)
            qmp.connect(f'/proc/{proc.pid}/cwd/qmp')
            qmp.sendall(b'{"execute":"qmp_capabilities"}\n')
            while proc.poll() is None:
                if time.monotonic() >= deadline:
                    meta['cutoff'] = True
                    proc.kill()
                    break
                if 'go_ns' not in meta and bar[160:164] == b'H2C1':
                    raw = serial.read_bytes()
                    if re.search(IDENTITY, raw, re.M):
                        boot, fdt, cmd_sha = identity(raw, meta)
                        decode(bar[:256], 1, boot, str(challenge))
                        meta.update(arm_ns=time.monotonic_ns(), boot=boot, fdt=fdt, cmd_sha256=cmd_sha)
                        meta['go_ns'] = time.monotonic_ns()
                        proc.stdin.write(b'ok\n')
                        proc.stdin.flush()
                if not meta['line_ns'] and bar[416:420] == b'H2C1':
                    meta['line_ns'] = time.monotonic_ns()
                time.sleep(.005)
            meta['rc'] = proc.wait(timeout=4)
            # A single commit can occur between the final poll and QEMU exit.
            if not meta['line_ns'] and bar[416:420] == b'H2C1':
                meta['line_ns'] = time.monotonic_ns()
                meta['line_after_exit'] = True
            with qmp.makefile('rb') as events:
                for msg in events:
                    obj = json.loads(msg)
                    if obj.get('event') == 'SHUTDOWN':
                        meta['qmp'].append(obj['data'])
                        meta['shutdown'].append(obj['data']['reason'])
        finally:
            if proc.poll() is None:
                proc.kill()
                proc.wait(timeout=4)
            proc.stdin.close()
            meta['stop_ns'] = time.monotonic_ns()
            slots = bar[:528]
            meta.update(slots_sha256=sha(slots), serial_sha256=A1['sha'](serial))
            (dest / 'mailbox.hex').write_text(slots.hex() + '\n')
            (dest / 'run.json').write_text(json.dumps(meta, indent=2) + '\n')
    result = verify(meta, serial.read_bytes(), slots)
    if pair:
        A1['check_trace'](dest, 'timeout' if meta['cutoff'] else 'exit', case == 'disconnected')
        require(re.search(r'^ +debug_locks: +1$', (dest / 'trace.samples').read_text(), re.M), 'debug_locks')
        require((dest / 'trace.txt').read_text().startswith('boot=' + meta['boot'] + ' '), 'A1 boot UUID')
    print('PASS', case, meta['boot'], meta['shutdown'], result, flush=True)


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('image', type=Path)
    p.add_argument('base', type=Path)
    p.add_argument('module', type=Path)
    p.add_argument('out', type=Path)
    p.add_argument('cases', nargs='+', choices=CASES)
    a = p.parse_args()
    require(A1['sha'](a.image) == IMAGE, 'not C1 Image')
    a.out.mkdir()
    guest = build(a.base, a.module, a.out)
    for i, case in enumerate(a.cases, 1):
        run(a.image.resolve(), guest.resolve(), a.module, a.out.resolve() / f'{i:02d}-{case}', case)


if __name__ == '__main__':
    main()
