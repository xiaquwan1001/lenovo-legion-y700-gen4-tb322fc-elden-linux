#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Guest-only A1 experiment. Same arm64 Image, real PID 1 and Plymouth, ACM with no UDC.

python3 kernel/usb/scripts/hs-mux-h2-qemu.py IMAGE WORKDIR build|no-gs|disconnected|ignore-serial|nosplash|nolog|trace-pair
Build once; inputs cached under WORKDIR. No host mounts, physical devices or network in the VM.
"""
import argparse
import gzip
import hashlib
import os
from pathlib import Path
import re
import shutil
import subprocess as sp
import tempfile

ROOT = Path(__file__).resolve().parents[3]
SID = Path(os.environ.get('ARM64_SID', '/opt/elden/arm64-sid'))
MUSL = os.environ.get('MUSL_CC', str(Path.home() / 'toolchains/aarch64-linux-musl-cross/bin/aarch64-linux-musl-gcc'))
DEBS = {
    'p/plymouth/plymouth_26.134.222-3': '34b8def25d98f34f438abe8d682cd2a15ed25bb911cb88a7158f14b99e14c8e7',
    'p/plymouth/libplymouth5_26.134.222-3': 'f44efcc658fc3b9bd9e976c6f8eb08d5003e7bfed62636a048799a5dc101236e',
    's/systemd/systemd_263-1': '7c646f889a0954d1dd837b40ec5f2750483b79d813dd6b6cd7a5932ede7ed55f',
    's/systemd/libsystemd-shared_263-1': 'e02e3574e930d48e92bba18b7f331b99279894442667bf8f8ab8d6f4b8ce0177',
    's/systemd/libsystemd0_263-1': 'dfd01b4049dfda62731d8f70a5c60f31ff1d819fe3b84a58af74e9e02c724d7c',
    's/systemd/libudev1_263-1': 'ab572622ff24f5abc6c6490789292630b5749fdcdb6bdd7d7a9cb3642f9b9d4c',
}
ARMS = {'no-gs': '', 'disconnected': 'console=ttyGS0,115200',
        'nolog': 'console=ttyGS0,115200 plymouth.nolog',
        'ignore-serial': 'console=ttyGS0,115200 plymouth.ignore-serial-consoles',
        'nosplash': 'console=ttyGS0,115200 nosplash'}


def sha(path):
    with path.open('rb') as f:
        return hashlib.file_digest(f, 'sha256').hexdigest()


def put(path, content, mode=0o644):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(content)
    path.chmod(mode)


def trace_overlap():
    """Guest only: load the real event setup without running any H2 command."""
    src = Path(__file__).with_name('hs-mux-h2-lab-device.sh').read_text()
    start = src.index('for ev in dwc3_readl dwc3_writel; do')
    stop = src.index('grep -F "$group/" "$tr/kprobe_events" >probes.txt', start)
    setup = src[start:stop]
    # The guest has no DWC3. Use one shared, callable symbol as a positive
    # control for both tracing paths, then remove only the probe instance.
    return '''tr=/sys/kernel/tracing
variant=c1
group=h2b_guest
i=$tr/instances/$group
events=''
mkdir "$i"
echo 0 >"$i/tracing_on"
echo mono >"$i/trace_clock"
''' + setup + '''test "$(grep -c "$group/" "$tr/kprobe_events")" = 34
probe p overlap_entry ksys_sync
probe r overlap_exit ksys_sync
echo 1 >"$i/tracing_on"
echo 1 >"$i/events/$group/enable"
sync
echo 0 >"$i/events/$group/enable"
echo 0 >"$i/tracing_on"
grep -q ' overlap_entry:' "$i/trace"
grep -q ' overlap_exit:' "$i/trace"
rmdir "$i"
for ev in $events; do echo "-:$group/$ev" >>"$tr/kprobe_events"; done
test -z "$(head -1 "$tr/kprobe_events")"
test "$(ls -A "$tr/instances")" = h2_shutdown
test "$(head -1 "$tr/instances/h2_shutdown/tracing_on")" = 1
grep -E 'debug_locks: +1$' /proc/lockdep_stats
echo 'PASS C1 probes=34 ksys_sync=entry+return probes_left=0 tracer=h2_shutdown'
'''


def build(work, *, trace=False):
    with tempfile.TemporaryDirectory(dir=work) as tmp:
        files = Path(tmp) / 'packages'
        root = Path(tmp) / 'root'
        for name, expected in DEBS.items():
            name += '_arm64.deb'
            deb = work / Path(name).name
            if not deb.exists():
                sp.run(['curl', '-fsSL', '--max-time', '60', 'https://deb.debian.org/debian/pool/main/' + name,
                        '-o', deb], check=True)
            if sha(deb) != expected:
                raise ValueError('wrong package: ' + name)
            sp.run(['dpkg-deb', '-x', deb, files], check=True)
        for d in ('usr/bin', 'usr/sbin', 'usr/lib', 'proc', 'sys', 'run', 'dev', 'etc', 'tmp', 'root', 'var/log'):
            (root / d).mkdir(parents=True, exist_ok=True)
        for d in ('bin', 'sbin', 'lib'):
            (root / d).symlink_to('usr/' + d)
        with gzip.open(ROOT / 'device/out/initramfs-slim.cpio.gz', 'rb') as src:
            bb = sp.run(['cpio', '--quiet', '-i', '--to-stdout', 'bin/busybox'], input=src.read(),
                        check=True, stdout=sp.PIPE).stdout
        (root / 'bin/busybox').write_bytes(bb)
        (root / 'bin/busybox').chmod(0o755)
        (root / 'bin/sh').symlink_to('busybox')
        sp.run([MUSL, '-static', '-O2', '-Wall', '-Wextra', '-Werror', '-o', root / 'bin/sampler',
                ROOT / 'forensic/scripts/shutdown-sample.c'], check=True)

        # Resolve DT_NEEDED from the guest packages/sysroot, never copy host accounts or a device rootfs.
        libs = 'usr/lib/aarch64-linux-gnu'
        seen = set()

        def elf(rel):
            if rel in seen:
                return
            seen.add(rel)
            src = next(p / rel for p in (files, SID) if (p / rel).is_file())
            dst = root / rel
            dst.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy(src, dst)
            dyn = sp.check_output(['readelf', '-d', dst], text=True, env={**os.environ, 'LC_ALL': 'C'})
            for soname in re.findall(r'\(NEEDED\).*?\[(.*?)\]', dyn):
                elf(f'{libs}/' + ('systemd/' if soname.startswith(('libsystemd-shared-', 'libsystemd-core-')) else '') + soname)

        for name in ('lib/ld-linux-aarch64.so.1', 'lib/systemd/systemd', 'lib/systemd/systemd-executor',
                     'lib/systemd/systemd-shutdown', 'bin/systemctl', 'bin/plymouth', 'sbin/plymouthd',
                     'lib/aarch64-linux-gnu/plymouth/details.so', 'lib/aarch64-linux-gnu/plymouth/text.so'):
            elf('usr/' + name)
        for soname in ('libmount.so.1', 'libseccomp.so.2', 'libcap.so.2', 'libacl.so.1', 'libsystemd.so.0'):
            elf(f'{libs}/{soname}')  # PID 1 / service execution also uses dlopen()
        if trace:
            elf('usr/bin/systemd-run')
            here = Path(__file__).resolve().parent
            sp.run([MUSL, '-static', '-O2', '-Wall', '-Wextra', '-Werror', '-o', root / 'drain',
                    here / 'hs-mux-h2-shutdown-trace.c'], check=True)
            shutil.copy(here / 'hs-mux-h2-shutdown-trace.sh', root / 'arm.sh')
            (root / 'var/tmp').mkdir()
        for d in ('usr/share/plymouth', 'etc/plymouth'):
            shutil.copytree(files / d, root / d, symlinks=True)
        units = root / 'usr/lib/systemd/system'
        (units / 'reboot.target.wants').mkdir(parents=True)
        for unit in ('reboot.target', 'shutdown.target', 'umount.target', 'final.target', 'systemd-reboot.service',
                     'plymouth-reboot.service'):
            shutil.copy(files / 'usr/lib/systemd/system' / unit, units / unit)
        (units / 'reboot.target.wants/plymouth-reboot.service').symlink_to('../plymouth-reboot.service')
        put(root / 'etc/os-release', 'ID=debian\nNAME=QEMU-A1\n')
        put(root / 'etc/passwd', 'root:x:0:0:root:/root:/bin/sh\n')
        put(root / 'etc/group', 'root:x:0:\ntty:x:5:\n')
        put(root / 'etc/machine-id', '')
        put(root / 'etc/hostname', 'a1-guest\n')
        put(root / 'etc/systemd/system.conf', '[Manager]\nDefaultTimeoutStopSec=15s\n')
        # Only in the guest. Emulate the parallel shutdown work measured on
        # hardware (Starting Plymouth -> shutdown.target ~2 s). Not part of
        # the observer and no dependency between this job and Plymouth.
        put(units / 'parallel.service', '''[Unit]
DefaultDependencies=no
Before=shutdown.target
[Service]
Type=oneshot
ExecStart=/bin/sleep 2
StandardOutput=null
StandardError=null
''')
        (units / 'reboot.target.wants/parallel.service').symlink_to('../parallel.service')
        put(root / 'init', '''#!/bin/sh
set -eu
/bin/busybox --install -s /bin
mount -t devtmpfs devtmpfs /dev
exec </dev/null >/dev/ttyAMA0 2>&1
mount -t proc proc /proc
mount -t sysfs sysfs /sys
mount -t tmpfs tmpfs /run
mkdir -p /dev/pts
mount -t devpts devpts /dev/pts
mount -t configfs configfs /sys/kernel/config
mkdir /sys/kernel/config/usb_gadget/g1
mkdir /sys/kernel/config/usb_gadget/g1/functions/acm.usb0
printf 'A1 consoles='; cat /sys/class/tty/console/active
ls -l /dev/ttyGS0 /dev/hvc0
exec /usr/lib/systemd/systemd --unit=fixture.service --log-target=kmsg --show-status=yes
''', 0o755)
        put(units / 'fixture.service', '''[Unit]
DefaultDependencies=no
[Service]
ExecStart=/bin/sh /fixture
StandardOutput=null
StandardError=null
''')
        put(root / 'fixture', '''#!/bin/sh
set -eu
exec >/dev/hvc0 2>&1
grep -qw a1_guest /proc/cmdline
printf 'A1 consoles='; cat /sys/class/tty/console/active
printf 'A1 udc_count='; ls /sys/class/udc | wc -l
cat /proc/consoles
systemctl show plymouth-reboot.service -p TimeoutStartUSec -p TimeoutStopUSec -p Before
sampler "$(cat /proc/sys/kernel/random/boot_id)" /run/samples &
sleep 0.2
systemctl --no-block --job-mode=replace-irreversibly start reboot.target
while :; do
    echo 'A1 snapshot'
    tail -n 4 /run/samples
    sleep 1
done
''')
        if trace:
            # Keep the original A1 matrix fixture byte-for-byte unchanged.
            fixture = root / 'fixture'
            put(fixture, fixture.read_text().replace('sampler "', '''mount -t ext4 /dev/vda /var/tmp
if ! test -e /sys/kernel/tracing/trace; then mount -t tracefs tracefs /sys/kernel/tracing; fi
boot=$(head -1 /proc/sys/kernel/random/boot_id)
/bin/sh -e /arm.sh "$boot" "$(sha256sum /drain | cut -d' ' -f1)"
''' + trace_overlap() + '''echo H2-reboot >/sys/kernel/tracing/instances/h2_shutdown/trace_marker
sync
sampler "'''))
        with (work / 'a1.cpio.gz').open('wb') as f:
            paths = [str(p.relative_to(root)) for p in sorted(root.rglob('*'))]
            cpio = sp.run(['cpio', '--quiet', '--format=newc', '--owner=0:0', '-o'], cwd=root,
                          input=('\n'.join(paths) + '\n').encode(), stdout=sp.PIPE, check=True)
            f.write(gzip.compress(cpio.stdout, compresslevel=2, mtime=0))
        print('arm64 guest ELF files:', len(seen), 'busybox:', sha(root / 'bin/busybox'))
        (work / 'root.sha256').write_text(''.join(f'{sha(root / p)}  {p}\n' for p in paths if (root / p).is_file()))


def run(image, work, arm, limit, label, *, trace_disk=None):
    initrd = work / 'a1.cpio.gz'
    if label and not re.fullmatch(r'[a-zA-Z0-9_-]+', label):
        raise ValueError('invalid label')
    prefix = work / (label or arm)
    serial = str(prefix) + '.log'
    channel = str(prefix) + '.samples'
    args = ['qemu-system-aarch64', '-M', 'virt,acpi=off', '-cpu', 'cortex-a72', '-m', '1536', '-smp', '4',
            '-kernel', str(image), '-initrd', str(initrd), '-no-reboot', '-nic', 'none', '-display', 'none',
            '-monitor', 'none', '-serial', 'file:' + serial, '-device', 'virtio-rng-device',
            '-device', 'virtio-serial-device', '-chardev', 'file,id=obs,path=' + channel,
            '-device', 'virtconsole,chardev=obs', '-append',
            'console=ttyAMA0,115200 ' + ARMS[arm] + ' console=tty0 loglevel=8 ignore_loglevel panic=-1 a1_guest']
    append = args[-1]
    if trace_disk is not None:
        # Scratch ext4 made by the shutdown-trace fixture, never a real disk.
        if not trace_disk.is_file() or trace_disk.is_symlink() or trace_disk.parent != work:
            raise ValueError('trace disk must be a local regular file')
        args.extend(['-drive', f'file={trace_disk},format=raw,if=none,id=trace',
                     '-device', 'virtio-blk-device,drive=trace'])
    print('arm=', arm, 'image=', sha(image), 'initrd=', sha(initrd), 'args=', append, flush=True)
    if Path(serial).exists() or Path(channel).exists():
        raise ValueError('choose a new --label')
    try:
        result = sp.run(args, timeout=limit, check=True)
        print('qemu_rc=', result.returncode, '(check serial; not by itself a reboot verdict)')
        return 'exit'
    except sp.TimeoutExpired:
        print('qemu_timeout_s=', limit, '(inspect stacks; not by itself a stall verdict)')
        return 'timeout'


def trace_control(image, work, limit, disconnected):
    """Fresh guest, real ephemeral unit + ext4; no physical DWC3 or NCM."""
    # Both arms use the same cpio, including all archive metadata.
    arm = 'disconnected' if disconnected else 'ignore-serial'
    dest = work / arm
    dest.mkdir()
    (dest / 'a1.cpio.gz').hardlink_to(work / 'a1.cpio.gz')
    disk = dest / 'trace.ext4'
    with disk.open('xb') as f:
        f.truncate(32 << 20)
    sp.run(['mkfs.ext4', '-q', str(disk)], check=True)
    result = run(image, dest, arm, limit, 'trace', trace_disk=disk)
    check_trace(dest, result, disconnected)


def check_trace(work, result, disconnected):
    """Replay the guest ext4 journal only on a disposable copy after a host cutoff."""
    disk = work / 'trace.ext4'
    channel = (work / 'trace.samples').read_text()
    if 'PASS trace armed' not in channel:
        raise ValueError('collector not armed: ' + channel[-900:])
    boot = re.search(r'^boot=([0-9a-f-]{36}) collector=', channel, re.M)[1]
    def extract(image):
        return sp.check_output(['debugfs', '-R', f'cat /elden-h2-trace-{boot}', str(image)], text=True)

    trace = extract(disk)
    if result == 'timeout':
        (work / 'trace-before-replay.txt').write_text(trace)
        with tempfile.TemporaryDirectory(dir=work) as tmp:
            copy = Path(tmp) / 'copy.ext4'
            shutil.copyfile(disk, copy)
            sp.run(['e2fsck', '-E', 'journal_only', '-y', str(copy)], check=True)
            trace = extract(copy)
        print('host cutoff: replayed journal on a copy, source sha256=', sha(disk))
    (work / 'trace.txt').write_text(trace)
    serial = (work / 'trace.log').read_text()
    overlap = 'PASS C1 probes=34 ksys_sync=entry+return probes_left=0 tracer=h2_shutdown'
    if (overlap not in channel.splitlines() or
            not re.search(r' H2-armed\n.* ksys_sync\n.* H2-reboot\n.* ksys_sync\n', trace, re.S)):
        raise ValueError('missing simultaneous probe/function coverage: ' + channel[:1400])
    print(overlap, 'function sync before+after probe removal')
    if (not trace.startswith(f'boot={boot} clock=mono format=1\n') or
            'Kernel panic' in serial or 'A1 udc_count=0' not in channel or
            'Reached target final.target' not in serial or re.search(r'invalid=[1-9]', trace)):
        raise ValueError('missing or invalid guest control coverage')
    if disconnected:
        beats = [int(t) for t in re.findall(r'^alive_us=(\d+) invalid=0$', trace, re.M)]
        gs = [int(t) for t in re.findall(r'^(\d+) .* plymouthd S wait_woken write ttyGS0 blocking .*n_tty_write,', channel, re.M)]
        pid = [int(t) for t in re.findall(r'^(\d+) \d+ 1 0 systemd S wait_woken writev console .*n_tty_write,.*redirected_tty_write,', channel, re.M)]
        if (result != 'timeout' or 'reboot: Restarting system' in serial or 'end_us=' in trace or
                'Finished systemd-reboot.service' in serial or 'Started plymouth-reboot.service' in serial or
                not gs or not pid or not beats or gs[0] >= pid[0] or min(gs[-1], pid[-1], beats[-1]) - pid[0] < 20000000):
            raise ValueError('missing simultaneous collector and dual stack observations')
        print('PASS guest disconnected: host cutoff, no collector end record;',
              'last_alive_us=', beats[-1], 'GS_us=', (gs[0], gs[-1]), 'PID1_us=', (pid[0], pid[-1]))
    else:
        if (result != 'exit' or 'reboot: Restarting system' not in serial or
                'Started plymouth-reboot.service' not in serial or 'Finished systemd-reboot.service' not in serial or
                'wait_woken write ttyGS0 blocking' in channel or 'wait_woken writev console' in channel or
                not re.fullmatch(r'end_us=\d+ reason=signal signal=15 invalid=0 partial=0', trace.splitlines()[-1])):
            raise ValueError('missing SIGTERM boundary or independent serial restart')
        print('PASS guest shutdown observer:', trace.splitlines()[-1], 'serial restart=yes')


if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('image', type=Path)
    p.add_argument('work', type=Path)
    p.add_argument('mode', choices=['build', 'trace-pair', *ARMS])
    p.add_argument('--timeout', type=int, default=135)
    p.add_argument('--label', type=str)
    a = p.parse_args()
    if a.mode == 'trace-pair':
        a.work.mkdir(parents=True, exist_ok=True)
        if (a.work / 'a1.cpio.gz').exists():
            p.error('use a fresh directory for the trace pair')
        build(a.work, trace=True)
        for disconnected in (False, True):
            trace_control(a.image, a.work, a.timeout, disconnected)
    elif a.mode == 'build':
        a.work.mkdir(parents=True, exist_ok=True)
        build(a.work)
    else:
        run(a.image, a.work, a.mode, a.timeout, a.label)
