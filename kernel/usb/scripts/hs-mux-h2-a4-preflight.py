#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""A4.1 offline text review. Never authorizes or runs a device operation."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import runpy
import sys
import uuid

from h2_ufs_late_frame import ARM, LINE, decode

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
FORENSIC = ROOT / 'forensic/reports/artifacts'
PAIR = FORENSIC / 'h2-c1-a3-ufs-pair'
A3 = runpy.run_path(str(HERE / 'hs-mux-h2-a3-replay.py'))
need = A3['need']
UTS = '7.4.0-rc7-h2-c1-ufs1+'
IMAGE = '2bfa6a63203cbcef6270100ea48c2d80b3c03185cdb57a4bbe5989a62d433525'
MANIFEST = 'fb2d80637de9f655dd8098d8d95bc4aa3e31957b34ff1d36cdb793147407a331'
BOOT = '42f0bc4ab3ff40a19af8a48258258d2e4286c65ab6c2c4aaf47f3818cb378424'
# No reviewed C1 byte comparison / digest yet. Never learn this from a run.
IGNORE_BOOT = None
IGNORE = 'plymouth.ignore-serial-consoles'
CMD = ('console=ttyGS0,115200 console=tty0 loglevel=8 ignore_loglevel printk.devkmsg=on '
       'panic=15 clk_ignore_unused pd_ignore_unused arm-smmu.disable_bypass=0 '
       'elden_root=LABEL=linux androidboot.slot_suffix=_b systemd.mask=gpu-devfreq-tune.service')
PINS = {
    'kernel/usb/patches/h2-ufs-late/0001-h2-ufs-late-variant.patch': 'c8ee0412eb8157cd761c79528b9f667c817ae452973b62ae87e6f3e0b6a70d14',
    'kernel/general/drafts/h2-ufs-late/h2_blk_late.c': '85e58e31e4b42d5377e962f73275b5a39c44754caf1bbcd880e62c5266fce8bc',
    'kernel/general/drafts/h2-ufs-late/Kbuild': '02700ff9fe34b1b821c55a4e8a39d7da8015e0f43394588a21d3924f353ef91a',
    'kernel/usb/scripts/hs-mux-h2-ufs-late.sh': '4f7d6034e47594a98f9c00c0bf0c9e6ec1a4851ef47cbca18778d20df007a12e',
    'kernel/usb/scripts/h2-ufs-late-verify.py': '5910dcfb378aa28f3366cbbcf256e448103d2a7d3a3567b8acfb043bf5ac79f2',
    'kernel/usb/scripts/h2_ufs_late_frame.py': '391608fa56bf7df55c8d92d813f7bf6a08c527efa9244dbca8085ff677392a03',
    'kernel/usb/scripts/hs-mux-h2-shutdown-trace.c': 'd9c56fce1c50746886c40e5f9194136e560d526e485e44abc83bdca857810aa3',
    'kernel/usb/scripts/hs-mux-h2-shutdown-trace.sh': '5f4e24bd7a888a397132dac1f818ab7e3d9ef74dae0674f46adc4ac8010dabca',
    'forensic/scripts/shutdown-sample.c': 'c7d82b9f980a1e9439dc7183f6003b01fc528e642680bd7faf20ae1a91374ba3',
    'forensic/scripts/shutdown-sample.sh': 'c8ee190ba80fde128f03b8796734f928bbc44a8e96b8e487a3aefbc7d3dc107f',
    'forensic/scripts/boot-shutdown-history.sh': '59e6175702e26297e0378a355df6c7067ff1751bec09a6ab4e86cf0ef0503108',
}


def sha(data):
    return hashlib.sha256(data).hexdigest()


def unique(pairs):
    need(len(dict(pairs)) == len(pairs), 'duplicate key')
    return dict(pairs)


def load(path):
    return json.loads(path.read_text(), object_pairs_hook=unique)


def manifest(bundle):
    raw = (bundle / 'SHA256SUMS').read_bytes()
    need(sha(raw) == MANIFEST, 'not the frozen UFS bundle')
    files = unique([(name, digest) for digest, name in (s.split() for s in raw.decode().splitlines())])
    need(files['boot-h2-ufs1.img'] == BOOT and len(files) == 7, 'UFS boot')
    contents = (bundle / 'h2.sha256').read_bytes()
    need(sha(contents) == files['h2.sha256'], 'mixed module list')
    names = {s.split()[1] for s in contents.decode().splitlines()}
    need(len(names) == 1516 and sum(s.endswith('.ko') for s in names) == 1513, 'module names')
    return files


def guest(row, case, module):
    boot, challenge = row['boot'], row['challenge']
    need(row['image'] == IMAGE and row['case'] == case and
         0 < row['start_ns'] < row['arm_ns'] < row['ack_ns'] < row['stop_ns'], 'guest order')
    serial = row['pl011']
    cmd = ['console=ttyAMA0,115200', 'console=ttyGS0,115200']
    cmd += {'ignore-serial': [IGNORE], 'nosplash': ['nosplash'], 'disconnected': []}[case]
    cmd += ['console=tty0', 'loglevel=8', 'ignore_loglevel', 'console_msg_format=syslog',
            'panic=-1', 'a1_guest', 'h2challenge=' + challenge]
    mark = f"H2-ARM {boot} {module} {row['fdt']} " + ' '.join(cmd) + '\n'
    go = f'H2-GO {boot}\n'
    need([s for s in serial if s.startswith('H2-')] == [mark, go], 'guest ARM/GO')
    arm, final = (bytes.fromhex(row[k]) for k in ('arm', 'final'))
    end = decode(arm, ARM, boot, challenge).end
    need(end == row['arm_end'], 'guest ARM sequence')
    restart = [s for s in serial if 'reboot: Restarting system' in s]
    if case == 'disconnected':
        need(row['cutoff'] and row['rc'] == -9 and not row['qmp'] and not restart and
             final == arm, 'unexpected disconnected result')
    else:
        need(not row['cutoff'] and row['rc'] == 0 and row['qmp'] == [{'guest': True, 'reason': 'guest-reset'}]
             and len(restart) == 1 and serial.index(restart[0]) > serial.index(go), 'guest reset')
        decode(final, LINE, boot, challenge, restart[0].encode(), arm_end=end)
    return boot, challenge


def audit(bundle):
    files = manifest(bundle)
    for name, digest in PINS.items():
        need(sha((ROOT / name).read_bytes()) == digest, 'source drift')
    ids = historical_ids(files['h2_blk_late.ko'])
    print(f'TEXT ONLY: UFS manifest 7; module list 1516; sources {len(PINS)}; '
          'guest ARM/GO 3, strict LINE 2, ARM unchanged 1; device controls 0')
    return ids


def historical_ids(witness):
    inputs = PAIR / 'inputs.json'
    need(sha(inputs.read_bytes()) == '38af0bf9f7317185c1617741c91234ed0498dd4492da068a88adb578cea66ea1',
         'guest inputs')
    pins = load(inputs)['sha256']
    need(pins['Image'] == IMAGE and pins['h2_blk_late.ko'] == witness and
         pins['shutdown-sample.c'] == PINS['forensic/scripts/shutdown-sample.c'], 'guest identity')
    ids = set()
    for case in ('ignore-serial', 'disconnected', 'nosplash'):
        row = load(PAIR / (case + '.json'))
        need(row['guest'] == pins['guest.cpio.gz'], 'guest root')
        ids.update(guest(row, case, witness))
    need(len(ids) == 6, 'duplicate guest identity')
    # Never let a real but historical A2 LINE be presented as a new C0.
    request = (A3['CONTROL'] / 'reboot-request.txt').read_text()
    old = re.fullmatch(r'request=\S+ boot=(\S+) via=wlan0 challenge=(\S+)\n', request)
    need(old and all(uuid.UUID(s).int for s in old.groups()), 'historical control identity')
    ids.update(old.groups())
    for d in [*(A3['A1'] / f'a1-{g}-pulse{i}' for g in ('f0', 'f1') for i in (1, 2)),
              A3['A2'] / 'nosplash1']:
        ids.add(A3['one'](r'^boot_id=(\S+)$', (d / 'ram.txt').read_text(), 'legacy boot'))
    need(len(ids) == 13, 'historical identity reuse')
    return ids


def digest(value):
    need(re.fullmatch('[0-9a-f]{64}', value) and int(value, 16), 'missing digest')
    return value


def observer(d, ram, prod, sampler, drain, *, uts=UTS):
    """Check real text exports, not a boolean claiming the sampler ran."""
    for kind, name, header, prefix, ready in (
        ('sample', 'samples', 'MONOTONIC_us', f'uts={uts} sampler={sampler}', 'sampler'),
        ('trace', 'trace', 'mono', f'collector={drain} functions=', 'trace'),
    ):
        arm = (d / (kind + '-arm.txt')).read_text().splitlines()
        header_line = f'boot={ram} {prefix}'
        identity = (arm[0] == header_line if kind == 'sample' else
                    arm[0].startswith(header_line) and len(arm[0]) > len(header_line))
        required = ('Before=', 'Conflicts=', 'DefaultDependencies=no', 'StandardOutput=null',
                    'StandardError=null', 'ActiveState=active')
        need(identity and arm[-1] == f'PASS {ready} armed' and
             all([s for s in arm if s.startswith(k.split('=')[0] + '=')] == [k] for k in required),
             'observer unit')
        raw = (d / (name + '.txt')).read_bytes()
        need(raw.startswith(f'boot={ram} clock={header} format=1\n'.encode()), 'observer boot')
        need((d / (kind + '-readback.txt')).read_text().splitlines() == [
            f'boot={ram} current={prod} unit=absent bytes={len(raw)} sha256={sha(raw)}',
            f'PASS cleanup boot={ram} current={prod} sha256={sha(raw)}'], 'observer readback')
    final, last, stopped = A3['history'](d, ram, prod)
    history = (d / 'sample-history.txt').read_text().split('\nboot=')[1]
    start, started = [A3['us'](A3['one'](r'^(\d+\.\d{6}) ' + k + '$', history, k))
                      for k in ('plymouth-starting', 'plymouth-started')]
    need(stopped and start < started < final and 'plymouth-failure' not in history, 'milestones')
    samples = d / 'samples.txt'
    need(len(A3['A1_CHECK']['rows'](samples)) == len(samples.read_text().splitlines()) - 1,
         'sample format')
    need(A3['waits'](d, final, last, 'control')[2] == 0, 'unexpected dual wait')
    # Healthy controls need not have the fenced DCTL stop. Require shutdown coverage.
    trace = (d / 'trace.txt').read_text()
    events = [A3['us'](A3['one'](r'^(\d+\.\d{6}) ' + k + '$', trace, k))
              for k in ('H2-armed', 'H2-reboot')]
    end = A3['one'](r'^end_us=(\d+) reason=signal signal=15 invalid=0 partial=0$', trace, 'trace end')
    need(events[0] < events[1] < start and final < int(end) <= last and
         not re.search(r'invalid=[1-9]|partial=[1-9]', trace) and trace.count('end_us=') == 1 and
         any(events[1] < A3['us'](t) < int(end) for t in re.findall(r'^(\d+\.\d{6}) ksys_sync$', trace, re.M)),
         'trace coverage')
    return last


def control(d, label, expected_boot):
    return review(d, load(d / 'control.json'), label, expected_boot, UTS, MANIFEST, IMAGE)


def review(d, row, label, expected_boot, uts, manifest_sha, image):
    """Offline receipts only. Pins come from the caller, never from control.json."""
    pre, ram, prod, token = ids = tuple(row[k] for k in ('pre', 'ram', 'prod', 'challenge'))
    need(len(set(ids)) == 4 and all(str(uuid.UUID(s)) == s and uuid.UUID(s).int for s in ids), 'round IDs')
    need(label in ('C0', 'C1') and row['label'] == label and row['uts'] == uts and row['manifest'] == manifest_sha and
         row['image'] == image and digest(row['boot']) == expected_boot and
         row['boot'] not in A3['IMAGES'].values(), 'wrong image or manifest')
    prefix = CMD + (' ' + IGNORE if label == 'C1' else '')
    cmd = (d / 'ram-cmdline.txt').read_text()
    tail = cmd[len(prefix):]
    need(cmd.startswith(prefix) and re.fullmatch(r'(?: +(?:androidboot|msm_drm|hqsysfs|ufsffu)\.[\w.]+=[^\s]+)+\n', tail)
         and 'androidboot.slot_suffix=' not in tail, 'effective cmdline')
    need(row['wiring'] == 'port0:device:sink:480 port1:absent gpio29:low wlan0' and
         re.fullmatch(r'\d+-\d+(?:\.\d+)*', row['host_port']), 'wiring')
    # The private originals stay with the operator. A hash receipt is necessary, never sufficient.
    backup = row['backup']
    need(backup['target'] == 'sda:pstoredump:0:125829120:4096' and backup['pre'] == pre and
         backup['challenge'] == token, 'backup target')
    for k in ('device', 'geometry', 'primary', 'secondary', 'full', 'sector', 'plan'):
        digest(backup[k])
    need(backup['primary'] != backup['secondary'] and backup['full'] != backup['sector'], 'backup collision')
    need(row['restore'] == {'prod': prod, 'plan': backup['plan'], 'readback': backup['full'],
                            'bytes': 125829120, 'method': 'sector-fsync'}, 'restore')
    arm = bytes.fromhex(row['arm'])
    end = decode(arm, ARM, ram, token).end
    need(row['events'] == [f"BACKUP {pre} {token} {backup['plan']}", f'ARM {ram} {token} {sha(arm)}',
                           f'GO {ram} {token} wlan0', f'AUTO {prod}',
                           f"LINE {ram} {token} {sha(bytes.fromhex(row['line']))}",
                           f"RESTORE {prod} {backup['full']}"], 'event order or identity')
    need(re.fullmatch(r'request=\S+ boot=' + ram + ' via=wlan0 challenge=' + token + '\n',
                      (d / 'reboot-request.txt').read_text()), 'single WLAN request')
    window = (d / 'window.txt').read_text()
    for name in ('STOP.txt', 'manual', 'manual.txt', 'pulse1', 'timeout1'):
        need(not (d / name).exists(), 'stopped or non-control')
    need(not re.search(r'manual|No new NCM boot|STOP|FAIL|fenced', window, re.I) and
         window.count('normal reboot SSH rc=') == 1 and window.count('NCM SSH boot=') == 2,
         'manual or failed recovery')
    before, after = window.split('normal reboot SSH rc=0\n')
    need(re.search(r'^NCM SSH boot=' + ram + r' after \d+ s$', before, re.M) and
         re.match(r'^NCM SSH boot=' + prod + r' after \d+ s\n', after) and
         int(A3['one']('^NCM SSH boot=' + prod + r' after (\d+) s$', after, 'new production')) <= 190,
         'automatic recovery deadline')
    last = observer(d, ram, prod, digest(row['sampler']), digest(row['drain']), uts=uts)
    frame = decode(bytes.fromhex(row['line']), LINE, ram, token, arm_end=end)
    # printk and journal clocks are not interchangeable. Retain both boundaries.
    invariant = (tail, row['host_port'], row['sampler'], row['drain'],
                 *(backup[k] for k in ('device', 'geometry', 'primary', 'secondary', 'full', 'sector')))
    return ids, invariant, last, frame.end


def pair(root, excluded):
    a, b = [control(root / k, k, pin) for k, pin in [('C0', BOOT), ('C1', IGNORE_BOOT)]]
    need(IGNORE_BOOT != BOOT, 'no delta')
    compare(a, b, excluded)


def compare(a, b, excluded):
    ids = set(a[0] + b[0])
    need(a[0][2] == b[0][0] and len(ids) == 7 and ids.isdisjoint(excluded), 'boot chain / reuse')
    need(a[1] == b[1], 'different immutable inputs')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--bundle', type=Path, default=ROOT / 'device/out/h2-ufs-late/bundle')
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument('--audit-only', action='store_true', help='historical text consistency only')
    mode.add_argument('--pair', type=Path, help='check proposed C0/ and C1/ text exports; still veto')
    args = parser.parse_args()
    try:
        excluded = audit(args.bundle)
        if args.pair:
            pair(args.pair, excluded)
    except (OSError, ValueError, KeyError, TypeError, AttributeError, IndexError) as exc:
        # Never echo local paths, identifiers, frame contents or log excerpts.
        sys.exit('VETO: invalid or incomplete offline evidence (' + type(exc).__name__ + ')')
    if not args.audit_only:
        sys.exit('VETO: no reviewed UFS C1 delta, healthy-control runner or recovery rehearsal')
    print('NO DEVICE AUTHORIZATION')


if __name__ == '__main__':
    main()
