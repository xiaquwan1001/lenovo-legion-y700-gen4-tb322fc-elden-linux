#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""B17: distinguish cached SCSI LU evidence from an active UFS query. QEMU only."""
from collections import Counter
import json
import os
from pathlib import Path
import re
import subprocess as sp
import tempfile
from uuid import UUID, uuid4

from h2_early_root import lu_naa
from h2_early_unit import IMAGE, V2
from h2_ufs_recovery import Q, ROOT, digest, need, sha, ufs

PCI = ROOT / 'device/out' / V2['bundle_dir'] / 'pci/ufshcd-pci.ko'
SLIM = ROOT / 'device/out/initramfs-slim.cpio.gz'
BUSYBOX = 'c295c2377ba3fca9fd64def93744b07fa11b17a64ca9f38cc5e5557d111ee502'
ARMS = ('ufs', 'ufs-serial', 'ufs-drive', 'usb', 'usb-lu', 'usb-port', 'usb-other')
BARRIERS = ('before', 'first', 'second', 'end')
EMPTY = digest(bytes(1 << 20))


USB = r'''test "$(tr -d '\000' </proc/device-tree/compatible)" = linux,dummy-virt
for _ in 1 2 3 4 5; do [ -b /dev/sda ] && break; sleep 1; done
test -b /dev/sda
test "$(cat /sys/block/sda/device/model | tr -d ' ')" = B17DISK
test "$(cat /sys/class/scsi_host/host0/proc_name)" = usb-storage
'''
# Only the PCI guest reads the active attribute; neither fixture accesses a host disk.
PROBE = r'''
[ "$$" = 1 ] && [ "$(cat /sys/block/sda/ro)" = 1 ] || exit 1
[ "$(cat /sys/block/sda/queue/logical_block_size)" = 4096 ]
s=$(readlink -f /sys/block/sda/device)
[ "${s##*/}" = 0:0:0:0 ]
[ "$(readlink -f /sys/block/sda)" = "$s/block/sda" ]
barrier() {
    echo "B17 $1 $challenge"
    # shellcheck disable=SC3045
    read -r -t 8 ack <&3
    [ "$ack" = "$1" ]
}
attr() {
    if [ ! -f "$1" ]; then
        echo "${1##*/} absent"
    elif cat "$1" >/val; then
        hex=$(hexdump -ve '1/1 "%02x"' /val)
        echo "${1##*/} $hex"
    else
        echo "${1##*/} error"
    fi
}
echo "B17 boot $boot $(uname -r) ro $s"
barrier before
for phase in first second; do
    for name in vpd_pg0 vpd_pg80 vpd_pg83 wwid serial; do attr "$s/$name"; done
    barrier "$phase"
done
if [ -n "${pci:-}" ]; then attr "$pci/string_descriptors/serial_number"; fi
barrier end
exec poweroff -nf
'''


def plan(arm, challenge):
    need(arm in ARMS and UUID(challenge).int and str(UUID(challenge)) == challenge, 'plan')
    args = Q['cmdline']('poweroff', challenge)
    drive = 'b17b' if arm == 'ufs-drive' else 'b17a'
    if arm.startswith('ufs'):
        serial = 'B17UFS02' if arm == 'ufs-serial' else 'B17UFS01'
        devices = ['-device', 'ufs,id=ufs0,serial=' + serial, '-device',
                   f'ufs-lu,bus=ufs0,drive={drive},lun=0', '-trace', 'enable=ufs_exec_scsi_cmd',
                   '-trace', 'enable=ufs_err_*', '-trace', 'enable=ufs_exec_query_cmd']
    else:
        # Only the synthetic B17DISK. Never set a default flag or probe real USB devices.
        if arm != 'usb':
            args += ' scsi_mod.dev_flags=B17:B17DISK:0x10000000'
        lu = '5000cc000022000' + ('2' if arm == 'usb-other' else '1')
        port = '5000cc000033000' + ('2' if arm == 'usb-port' else '1')
        devices = ['-device', 'qemu-xhci,id=ctrl', '-device', 'usb-bot,bus=ctrl.0,id=bot,serial=B17USB',
                   '-device', f'scsi-hd,bus=bot.0,lun=0,drive={drive},logical_block_size=4096,'
                   f'physical_block_size=4096,vendor=B17,product=B17DISK,serial=TEST001,wwn=0x{lu},'
                   f'port_wwn=0x{port}', '-trace', 'enable=scsi_req_parsed']
    return drive, devices, args


def discovery(arm, trace):
    """Require evidence that tracing actually saw discovery, before the first ack."""
    need(trace.endswith(b'\n'), 'short discovery')
    # Frozen QEMU 10.2.1 controls, not general HBA expectations. Reject an
    # extra cache-phase command even if it was spliced into discovery.
    if arm.startswith('ufs'):
        query = rb'^ufs_exec_query_cmd slot 0, opcode 0x([0-9a-f]+)\n'
        ops = re.findall(query, trace, flags=re.M)
        need([int(x, 16) for x in ops] == [6, 5, 1, 1, 1, 1, 3, 3, 5, 4, 7, 4, 1, 4, 1, 1],
             'UFS discovery queries')
        commands = ufs.commands(re.sub(query, b'', trace, flags=re.M))
        ufs.check_probe_ops(commands)
        need(Counter(op for _, op in commands) ==
             {0: 3, 0x12: 31, 0x28: 1, 0x5a: 8, 0x9e: 2, 0xa0: 1}, 'UFS discovery commands')
    else:
        ops = []
        for line in trace.splitlines():
            m = re.fullmatch(rb'scsi_req_parsed target 0 lun 0 tag \d+ command (\d+) dir [01] length \d+', line)
            need(m, 'unexpected USB trace')
            ops.append(int(m[1]))
        expected = {0: 3, 3: 1, 18: 1, 26: 4, 37: 2, 40: 3}
        if arm != 'usb':
            expected.update({3: 3, 18: 22, 90: 2})
        need(Counter(ops) == expected, 'USB discovery commands')


def check(row, arm, challenge):
    """Replay PL011 from the first marker, and all four traced intervals plus discovery."""
    drive, devices, args = plan(arm, challenge)
    need(row['arm'] == arm and row['challenge'] == challenge and row['devices'] == devices and
         row['append'] == args and row['drive'] == drive and row['disks'] == [EMPTY, EMPTY] and
         re.fullmatch('[0-9a-f]{64}', row['initrd']) and type(row['rc']) is int and row['rc'] == 0 and
         row['qmp'] == [{'guest': True, 'reason': 'guest-shutdown'}], 'run identity')
    pci = arm.startswith('ufs')
    discovery(arm, row['discovery'].encode())
    need(digest((row['discovery'] + ''.join(row['intervals'])).encode()) == row['trace_sha256'],
         'controller trace digest')
    query = 'ufs_exec_query_cmd slot 0, opcode 0x1\n'
    cache1, cache2, active, tail = row['intervals']
    need(cache1 == cache2 == '' and active == (query*2 if pci else '') and
         (re.fullmatch(r'ufs_exec_scsi_cmd slot \d+, lun 0xd0, opcode 0x1b\n', tail)
          if pci else not tail), 'controller intervals')
    lines = iter(row['serial'].split('\n'))
    head = next(lines).split(' ')
    base = '/sys/devices/platform/4010000000.pcie/pci0000:00/0000:00:01.0/'
    scsi = base + ('' if pci else 'usb2/2-1/2-1:1.0/') + 'host0/target0:0:0/0:0:0:0'
    need(len(head) == 6 and head[:2] == ['B17', 'boot'] and
         head[3:] == [V2['uts'].decode(), 'ro', scsi], 'guest header')
    boot = head[2]
    need(str(UUID(boot)) == boot and UUID(boot).int and boot != challenge, 'boot')
    missing = 'cat: read error: No such device or address'
    if pci:
        attrs = ['vpd_pg0 000000050083000000', 'vpd_pg80 absent',
                 'vpd_pg83 0083000802000004' + drive.encode().hex(),
                 'cat: read error: Invalid argument', 'wwid error', missing, 'serial error']
    elif arm == 'usb':
        attrs = ['vpd_pg0 absent', 'vpd_pg80 absent', 'vpd_pg83 absent',
                 missing, 'wwid error', missing, 'serial error']
    else:
        lu, port = re.findall(r'wwn=0x([0-9a-f]{16})', devices[5])
        attrs = ['vpd_pg0 00000006008083b0b1b2', 'vpd_pg80 0080000754455354303031',
                 'vpd_pg83 00830023020000075445535430303101030008' + lu + '61930008' + port,
                 'wwid ' + f'naa.{lu}\n'.encode().hex(), 'serial 544553543030310a']
    expect = []
    for phase in BARRIERS:
        if phase in ('first', 'second'):
            expect.extend(attrs)
        if phase == 'end' and pci:
            expect.append('serial_number 286e756c6c290a')  # literal (null) + LF
        expect.extend([f'B17 {phase} {challenge}', phase])
    need([next(lines, None) for _ in expect] == expect, 'sysfs evidence or barrier')
    need(re.fullmatch(r'<0>\[ *\d+\.\d{6}\]\[    T1\] reboot: Power down', next(lines, ''))
         and list(lines) == [''], 'guest end')
    naa = None
    if not pci and arm != 'usb':
        page, wwid = (bytes.fromhex(re.search('^' + attr + ' ([0-9a-f]+)$', row['serial'], re.M)[1])
                      for attr in ('vpd_pg83', 'wwid'))
        naa = lu_naa(page, wwid)
        need(naa.hex() == lu, 'wrong LU')
    return boot, naa


def build(work, pci):
    d = work / ('pci-init' if pci else 'usb-init')
    d.mkdir()
    init = Q['INIT_BASE'] + (ufs.SETUP if pci else USB) + PROBE
    sp.run(['shellcheck', '-s', 'sh', '-'], input=init.encode(), check=True)
    initrd = Q['build'](work, None, d, PCI if pci else None, init=init)
    need(sha(work / 'busybox') == BUSYBOX, 'wrong BusyBox')
    return initrd, sha(initrd)


def run(work, arm, challenge, inputs):
    d = work / arm
    d.mkdir()
    drive, devices, args = plan(arm, challenge)
    pci = arm.startswith('ufs')
    initrd, expected = inputs[pci]
    need(sha(initrd) == expected, 'changed initramfs')
    disk = d / 'blk.raw'
    with disk.open('xb') as f:
        f.truncate(1 << 20)
    trace = d / 'stderr'
    phases = []

    def ack(proc, serial):
        phase = BARRIERS[len(phases)]
        if not serial.endswith(f'B17 {phase} {challenge}\r\n'.encode()):
            return False
        phases.append(trace.read_bytes())
        proc.stdin.write((phase + '\n').encode())
        proc.stdin.flush()
        return phase == 'end'

    before = sha(disk)
    meta = dict(limit=60, qmp=[], shutdown=[])
    Q['boot_vm'](IMAGE, initrd, d, devices, args, meta, ack, readonly_id=drive)
    phases.append(trace.read_bytes())
    serial = (d / 'serial.log').read_bytes().replace(b'\r\n', b'\n')
    first, _, body = serial.partition(b'B17 boot ')
    need(len(phases) == 5 and body and b'B17 boot ' not in body and
         not re.search(rb'Kernel panic|BUG:|WARNING:|Oops:|turning off the locking|I/O error', serial)
         and first.count(b'[sda] Write Protect is on') == 1, 'guest discovery or barriers')
    if pci:
        ufs.check_discovery(serial, b'B17 boot ')
    else:
        need(not re.search(rb'^<[0-3]>', first, re.M), 'USB discovery error')
    intervals = []
    for a, b in zip(phases, phases[1:]):
        need(b.startswith(a) and a.endswith(b'\n'), 'trace drift')
        intervals.append(b[len(a):].decode())
    row = dict(arm=arm, challenge=challenge, drive=drive, devices=devices, append=args,
               disks=[before, sha(disk)], initrd=sha(initrd), qmp=meta['qmp'], rc=meta['rc'],
               trace_sha256=digest(phases[-1]), discovery=phases[0].decode(), intervals=intervals,
               serial='B17 boot ' + body.decode())
    print(json.dumps(row, separators=(',', ':')), flush=True)
    return check(row, arm, challenge)


if __name__ == '__main__':
    need(sha(IMAGE) == V2['image'] and sha(PCI) == ufs.MODULES['v2'][1] and
         sha(SLIM) == '48d950591f75855ee8e735ee6d74811759a6024b1409143660132893466910c8', 'inputs')
    os.sched_setaffinity(0, sorted(os.sched_getaffinity(0))[:4])
    with tempfile.TemporaryDirectory(prefix='b17-', dir='/tmp') as tmp:
        inputs = {flag: build(Path(tmp), flag) for flag in (True, False)}
        ids = set()
        for case in ARMS:
            token = str(uuid4())
            boot, _ = run(Path(tmp), case, token, inputs)
            ids.update((token, boot))
        need(len(ids) == 2*len(ARMS), 'identity reuse')
