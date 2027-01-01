# SPDX-License-Identifier: GPL-2.0-only
"""UFS-PCI backend for h2-ufs-late-qemu.py. No device-side entry point."""
import hashlib
import re

from h2_ufs_late_frame import ARM, SLOT_BYTES, decode

# The two module builds have identical C source but different vermagic.
# Pair the QEMU PCI shim with its Image as strictly as the witness itself.
MODULES = {
    'v1': ('8d2414bd668efc8a2fd462b9bbd2e2cffc3dfad413f0cc49205b30c4f207a563',
           'e81d056c54311dfcb3449664ee3d77ff2382d2222a9819f15a35b2d40f707395'),
    'v2': ('fea26487f9188a5df1e7ee0d7acaa6e257453e0523d44de5832797aecb7f9288',
           '23a8d58ce24521b2782f35786259aee8cb1d8fe5997e469479bd07d6a39bf482'),
}
DEVICES = ['-device', 'ufs,id=ufs0,serial=H2QEMU', '-device', 'ufs-lu,bus=ufs0,drive=blk,lun=0',
           '-trace', 'enable=ufs_exec_scsi_cmd', '-trace', 'enable=ufs_err_*']
# Nonzero neighbours, including the rest of the first 4096-byte logical block.
TAIL = bytes(range(256)) * (((1 << 20) - SLOT_BYTES) // 256)
SETUP = r'''test "$(tr -d '\000' </proc/device-tree/compatible)" = linux,dummy-virt
pci=/sys/bus/pci/devices/0000:00:01.0
test "$(cat "$pci/vendor")" = 0x1b36
test "$(cat "$pci/device")" = 0x0013
insmod /ufshcd-pci.ko
for _ in 1 2 3 4 5; do [ -b /dev/sda ] && break; sleep 1; done
test -b /dev/sda
test -d "$pci/host0/target0:0:0/0:0:0:0/block/sda"
test "$(cat /sys/block/sda/queue/logical_block_size)" = 4096
test -L /sys/bus/scsi/drivers/ufs_device_wlun/0:0:0:49488
test "$(cat /sys/class/scsi_host/host0/proc_name)" = ufshcd'''
# Enable after the ARM write so only a late put_frame() can produce line_result.
# These symbol names (including the compiler clone) are specific to the pinned builds.
PROBES = r'''mkdir /trace
mount -t tracefs tracefs /trace
cd /trace
# Each tracefs command gets a fresh fd. $retval is kprobe syntax, not a shell variable.
# shellcheck disable=SC2016,SC2129
{
    echo 'p:h2/sd_begin sd_shutdown' >> kprobe_events
    echo 'r:h2/line_result h2_blk_late:put_frame ret=$retval:s32' >> kprobe_events
    echo 'p:h2/wl_begin ufshcd_wl_shutdown' >> kprobe_events
    echo 'p:h2/pm_begin __ufshcd_wl_suspend op=%x1:u32' >> kprobe_events
    echo 'p:h2/pwr_begin ufshcd_set_dev_pwr_mode mode=%x1:u32' >> kprobe_events
    echo 'r:h2/pwr_end ufshcd_set_dev_pwr_mode ret=$retval:s32' >> kprobe_events
    echo 'p:h2/link_begin ufshcd_link_state_transition state=%x1:u32' >> kprobe_events
    echo 'r:h2/link_end ufshcd_link_state_transition ret=$retval:s32' >> kprobe_events
    echo 'r:h2/pm_end __ufshcd_wl_suspend ret=$retval:s32' >> kprobe_events
    echo 'r:h2/hba_end ufshcd_suspend.part.0 ret=$retval:s32' >> kprobe_events
    echo 'r:h2/wl_end ufshcd_wl_shutdown locks=@debug_locks:s32' >> kprobe_events
}
echo 1 > events/h2/enable
cd /
printf 'H2-UFS %s sda 4096 0:0:0:49488\n' "$(sha256sum /ufshcd-pci.ko | cut -d' ' -f1)"'''


def variant(meta):
    from h2_ufs_bundle import VARIANTS
    for name, pair in MODULES.items():
        if meta['image'] == VARIANTS[name]['image'] and (meta['module'], meta['pci']) == pair:
            return name
    raise ValueError('unreviewed UFS Image/witness/PCI triple')


def slot(disk):
    if disk[SLOT_BYTES:] != TAIL:
        raise ValueError('UFS size or neighbours changed')
    return disk[:SLOT_BYTES]


def check_arm(raw, pci):
    marker = b'H2-UFS ' + pci.encode() + b' sda 4096 0:0:0:49488\n'
    normal = raw.replace(b'\r\n', b'\n')
    if normal.count(b'H2-UFS ') != 1 or marker + b'H2-ARM ' not in normal:
        raise ValueError('UFS binding/PCI module identity')
    return check_discovery(normal, marker)


def check_discovery(normal, marker):
    # Preserve the model's discovery diagnostics, not just the successful bind.
    start = normal.find(b'ufshcd_pci: loading out-of-tree module')
    if start < 0 or start >= normal.index(marker):
        raise ValueError('UFS PCI load marker')
    discovery = normal[:normal.index(marker)]
    errors = re.findall(rb'^<[0-3]>.*$', discovery, re.M)
    # These probe-time messages are a limitation of the model, not proof of
    # healthy power negotiation. Never exempt errors in the shutdown window.
    expected = [b'Undefined ref clk gating wait time, use default 255us',
                b'dme-get: attr-id 0x1581 failed 0 retries',
                b'dme-get: attr-id 0x1561 failed 0 retries',
                b'ufshcd_get_max_pwr_mode: invalid connected lanes value. rx=0, tx=0',
                b'ufshcd_device_params_init: Failed getting max supported power mode',
                b'ufshcd_query_attr_qword: opcode 0x04 for idn 48 failed, index 0, selector 0, err = 1',
                b'ufshcd_set_timestamp_attr: failed to set timestamp 1']
    if ([line.partition(b'ufshcd 0000:00:01.0: ')[2] for line in errors] != expected or
            any(not line.startswith(b'<3>') for line in errors) or
            re.search(rb'\] (?:\w+_(?:begin|end)|line_result|h2_deferred_shutdown_replay):', discovery)):
        raise ValueError('unexpected UFS discovery diagnostics or early shutdown')
    return normal[normal.rfind(b'\n', 0, start) + 1:]


def commands(trace):
    # QEMU 10.2.1 logs these two unmodelled registers at controller discovery.
    # Do not tolerate new model errors or silently filter failed commands.
    errors = [b'ufs_err_invalid_register_offset Register offset 0x4c is invalid',
              b'ufs_err_unsupport_register_offset Register offset 0x80 is not yet supported']
    rows = trace.splitlines()
    if rows[:2] != errors:
        raise ValueError('unexpected QEMU UFS discovery')

    return parse_ops(rows[2:])


def parse_ops(lines):
    result = []
    for line in lines:
        m = re.fullmatch(rb'ufs_exec_scsi_cmd slot \d+, lun (0x[\da-f]+), opcode (0x[\da-f]+)', line)
        if not m:
            raise ValueError('unexpected QEMU UFS trace: ' + repr(line))
        result.append(tuple(int(v, 16) for v in m.groups()))
    return result


def check_probe_ops(ops):
    discovery = {(0, op) for op in (0, 0x12, 0x28, 0x5a, 0x9e, 0xa0)}
    discovery.update((lun, 0x12) for lun in (0xb0, 0xc4, 0xd0))
    if not {(0xd0, 0x12), (0, 0x28)} <= set(ops) <= discovery:
        raise ValueError('unexpected UFS discovery I/O')


def arm_commands(arm):
    before = commands(arm)
    if before[-2:] != [(0, 0x2a), (0, 0x35)]:
        raise ValueError('UFS ARM write/sync')
    check_probe_ops(before[:-2])


def check_scsi(arm, after, version, case):
    arm_commands(arm)
    write, sync, read = (0, 0x2a), (0, 0x35), (0, 0x28)
    # sd_shutdown() syncs the disk. A LINE needs another write + sync before
    # START STOP UNIT on the device WLUN. A page-cache miss may add READ(10).
    actual = parse_ops(after.splitlines())
    expected = [sync]
    if case == 'restart':
        if actual[1:2] == [read]:
            expected.append(read)
        expected += [write, sync]
    if version == 'v2':
        expected.append((0xd0, 0x1b))
    if actual != expected:
        raise ValueError(f'UFS post-ARM commands: {actual} != {expected}')


def check_shutdown(meta, raw, final, scsi):
    """Check exact PL011 order, including negative controls, and independent QEMU I/O."""
    if variant(meta) != meta['variant'] or hashlib.sha256(final + TAIL).hexdigest() != meta['disk_sha256']:
        raise ValueError('UFS variant or disk identity')
    decode(bytes.fromhex(meta['arm_hex']), ARM, meta['boot'], meta['challenge'], arm_end=meta['arm_end'])
    check_trace(meta, raw, scsi)


def check_trace(meta, raw, scsi):
    """Verify the PCI/PL011 and controller channels independently of the disk layout."""
    version, case = variant(meta), meta['case']
    tail = check_arm(raw, meta['pci'])
    before, go, after = tail[tail.index(b'H2-UFS '):].partition(b'H2-GO ' + meta['boot'].encode() + b'\n')
    if not go or not before.endswith(b'\nok\n') or len(before.splitlines()) != 3 or not after.endswith(b'\n'):
        raise ValueError('UFS ARM/ack/GO order')
    boundary = meta['scsi_arm_bytes']
    if not scsi or not 0 < boundary < len(scsi) or scsi[boundary - 1:boundary] != b'\n':
        raise ValueError('UFS trace missing or bad ARM boundary')
    check_scsi(scsi[:boundary], scsi[boundary:], version, case)
    # Only offsets/sizes and timestamps vary. Do not accept a count printk,
    # a different task, or a void shutdown return in lieu of successful PM calls.
    stamp = rb'' if case == 'no-time' else rb'\[ *\d+\.\d{6}\]'
    prefix = stamp + rb'\[    T1\] '
    lines = []
    for line in after.splitlines():
        match = re.fullmatch(rb'(<\d>)' + prefix + rb'(.+)', line)
        if not match:
            raise ValueError('unexpected UFS shutdown line: ' + repr(line))
        lines.append(re.sub(rb'\+0x[0-9a-f]+/0x[0-9a-f]+', b'', b''.join(match.groups())))
    expected = [b'<8>reboot: Restarting system', b'<4>sd_begin: (sd_shutdown)',
                b'<5>sd 0:0:0:0: [sda] Synchronizing SCSI cache']
    if case != 'poweroff':
        suffix = b" with command 'h2-test'" if case == 'command' else b''
        expected.append(b'<0>reboot: Restarting system' + suffix)
        if case == 'restart':
            expected.append(b'<4>line_result: (commit [h2_blk_late] <- put_frame) ret=0')
        if version == 'v2':
            expected.append(b'<6>h2_deferred_shutdown_replay: count=1')
    if version == 'v2':
        expected += [b'<4>wl_begin: (ufshcd_wl_shutdown)',
                     b'<4>pm_begin: (__ufshcd_wl_suspend) op=2',
                     b'<4>pwr_begin: (ufshcd_set_dev_pwr_mode) mode=3',
                     b'<4>pwr_end: (__ufshcd_wl_suspend <- ufshcd_set_dev_pwr_mode) ret=0',
                     b'<4>link_begin: (ufshcd_link_state_transition) state=0',
                     b'<4>link_end: (__ufshcd_wl_suspend <- ufshcd_link_state_transition) ret=0',
                     b'<4>pm_end: (ufshcd_wl_shutdown <- __ufshcd_wl_suspend) ret=0',
                     b'<4>hba_end: (ufshcd_wl_shutdown <- ufshcd_suspend.part.0) ret=0',
                     b'<4>wl_end: (scsi_bus_shutdown <- ufshcd_wl_shutdown) locks=1']
    if case == 'poweroff':
        expected.append(b'<0>reboot: Power down')
    if lines != expected:
        raise ValueError('UFS shutdown sequence/returns: ' + repr(lines))
