#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Run UFS2 request, storage and evidence code on ordinary files. No transport."""
from importlib.util import module_from_spec, spec_from_file_location
import io
import json
import os
from pathlib import Path
import re
import runpy
import subprocess
import tempfile
import unittest
from unittest.mock import patch

import h2_ufs_healthy_test as vectors

HERE = Path(__file__).resolve().parent
RUN = HERE / 'hs-mux-h2-ufs-healthy.sh'
DEVICE = HERE / 'hs-mux-h2-ufs-healthy-device.sh'
HOST = RUN.read_text()
A = runpy.run_path(str(HERE / 'hs-mux-h2-ufs-late-test.py'))
spec = spec_from_file_location('receipt', HERE / 'hs-mux-h2-ufs-healthy-check.py')
r = module_from_spec(spec)
spec.loader.exec_module(r)
put = A['put']


def section(a, b):
    start = HOST.index(a)
    return HOST[start:HOST.index(b, start)]


def private(text, tmp):
    if not re.fullmatch(r'/[\w./-]+', str(tmp)):
        raise ValueError('unsafe test directory')
    return re.sub(r'(?<![\w/])/(?:tmp|dev|sys|proc|run|var)/', lambda m: str(tmp) + m[0], text)


def isolated(tmp, script, case, *args):
    path = tmp / 'script'
    put(path, private(script, tmp))
    env = dict(D=str(tmp), VERIFY=str(HERE), PATH=str(tmp / 'bin'), CASE=case,
               OLD=A['OLD'], RAM=A['RAM'], NEW=A['PROD'], TOKEN=A['TOKEN'],
               LC_ALL='C', PYTHONDONTWRITEBYTECODE='1')
    return subprocess.run(['bash', 'script', *args], cwd=tmp, env=env, timeout=60, text=True,
                          stdout=subprocess.PIPE, stderr=subprocess.STDOUT)


# Only transports, host link gates and the two collectors are stubs. Use the
# actual runner phase ordering, go reader, strict decoder and storage library.
STUB = r'''
ramdir=$D/ramdir
mkdir "$ramdir"
module_sha=$(digest "$MODULE")
arm_observers() { echo S >>"$D/events"; test "$CASE" != observer-start; }
read_observers() { echo B >>"$D/events"; test "$CASE" != observer-readback; }
gate() { test "$1" = restored && test "$CASE" != wrong-production; }
oob() {
    [[ $3 = reboot && $4 = "$RAM" && $5 = "$TOKEN" && $6 = "$arm_sha" ]] || return 90
    [[ $(head -1 "$ramdir/arm.receipt") = "$RAM $TOKEN $arm_sha" ]] || return 91
    echo R >>"$D/events"
    case $CASE in
        no-go|offline) ;;
        stale-go) echo "GO $OLD $TOKEN wlan0" ;;
        duplicate-go) echo "GO $RAM $TOKEN wlan0"; echo "GO $RAM $TOKEN wlan0" ;;
        *) echo "GO $RAM $TOKEN wlan0" ;;
    esac
    if [[ $CASE != arm-only && $CASE != offline ]]; then
        echo L >>"$D/events"
        dd-real if="$D/line" of="$P" conv=notrunc status=none
    fi
    [[ $CASE != request-error ]] || return 255
}
wait_new() {
    [[ $1 = "$RAM" && $2 = "$requested" && $CASE != offline ]] || return 1
    now=$NEW; returned=$(clock)
    echo "$now" >"$D/proc/sys/kernel/random/boot_id"
    echo "$PROD" >"$D/uts"
    rmdir "$D/sys/module/h2_blk_late"
}
backup_part
unstage
ram=$RAM; echo "$UTS" >"$D/uts"; echo "$ram" >"$D/proc/sys/kernel/random/boot_id"
transaction
echo 'transaction complete'
'''


def transaction(tmp, case):
    size = r.SIZE if case == 'normal' else 1 << 20
    A['fixtures'](tmp, case, size)
    script = ('set -euo pipefail\nOUT=$D/out; here=$VERIFY; CHALLENGE=$TOKEN\nmkdir "$OUT"\n' +
              section('UTS=', 'BOOT=') + section('check() {', 'prepare() {') +
              section('exec > >(tee "$OUT/raw.txt")', 'mapfile -t pins') +
              r.storage() + section('unstage() {', 'watch_port() {') +
              section('request_once() {', 'boot_control() {') + A['TRANSPORT'].split('run() {')[0] + STUB)
    if script.count('[ -b ') != 2 or re.search(r'\b(?:ssh |scp |fastboot |deploy-modules|device-ctl)', script):
        raise ValueError('unmocked control path')
    script = script.replace('[ -b ', '[ -f ').replace(str(r.SIZE), str(size))
    return isolated(tmp, script, case)


class Device(unittest.TestCase):
    """Run the exact POSIX checks and mkdir claim with a synthetic sysfs."""

    def setUp(self):
        tmp = self.tmp = Path(self.enterContext(tempfile.TemporaryDirectory()))
        A['fixtures'](tmp, 'normal', 1 << 20)
        boot, token = A['RAM'], A['TOKEN']
        data = (tmp / 'arm').read_bytes()
        self.sha = r.sha(data)
        for filename, value in {
            'uts': r.UTS, 'proc/sys/kernel/random/boot_id': boot,
            'proc/cmdline': 'androidboot.slot_suffix=_b androidboot.serialno=TESTONLY',
            'sys/kernel/debug/usb/a600000.usb/h2_hold': 'state=idle owner=0 gen=2 error=0 role_lost=0',
            'sys/kernel/debug/gpio': ' gpio29  : out low  func0',
            'sys/bus/platform/devices/a600000.usb/power/control': 'on',
            'sys/bus/platform/devices/a600000.usb/power/runtime_status': 'active',
            'sys/kernel/config/usb_gadget/g1/UDC': 'a600000.usb',
            'sys/class/udc/a600000.usb/function': 'g1',
            'sys/kernel/tracing/instances/h2_shutdown/tracing_on': '1',
            'sys/kernel/tracing/instances/h2_shutdown/trace_marker': '',
            f'var/tmp/elden-h2-trace-{boot}': f'boot={boot} clock=mono format=1',
            f'var/tmp/elden-shutdown-{boot}/samples': f'boot={boot} clock=MONOTONIC_us format=1',
            'arm.receipt': f'{boot} {token} {self.sha}', 'dev/sda15': data,
            'probe.sh': private(DEVICE.read_text(), tmp), 'armed': '',
        }.items():
            put(tmp / filename, value)
        (tmp / 'run').mkdir()
        self.module = tmp / 'sys/module/h2_blk_late'
        self.module.mkdir()
        # No unmocked transport, reboot, timer, dd or module tools in PATH.
        for name, body in {
            'systemctl': '''case $1 in
                is-active) [ "$3" != "$FAIL" ] ;;
                list-units) [ "$FAIL" != timer ] || echo h2b-outer-active ;;
                reboot) echo R >>"$D/events"; [ "$FAIL" != reboot ] ;;
                *) exit 97 ;;
            esac''',
            'dd': '[ "$1" = "if=$D/dev/disk/by-partlabel/pstoredump" ]; exec dd-real "$@"',
            'ip': 'echo "host dev $NIC"',
        }.items():
            path = tmp / 'bin' / name
            put(path, '#!/bin/sh\nset -eu\n' + body + '\n')
            path.chmod(0o700)
        self.env = dict(PATH=str(tmp / 'bin'), D=str(tmp), SSH_CONNECTION='host port tablet port',
                        NIC='wlan0', FAIL='')

    def invoke(self, mode, **env):
        return subprocess.run(['sh', 'probe.sh', mode, A['RAM'], A['TOKEN'], self.sha], cwd=self.tmp,
                              env=self.env | env, timeout=3, text=True, capture_output=True)

    def test_claim_even_on_error(self):
        p = self.invoke('reboot', FAIL='reboot')
        self.assertNotEqual(p.returncode, 0)
        self.assertEqual(p.stdout, f"GO {A['RAM']} {A['TOKEN']} wlan0\n", p.stderr)
        self.assertEqual((self.tmp / 'sys/kernel/tracing/instances/h2_shutdown/trace_marker').read_text(),
                         'H2-reboot\n')
        self.assertEqual(self.invoke('reboot').returncode, 8)
        self.module.rmdir()
        for mode in ('rollback', 'outer'):
            self.assertEqual(self.invoke(mode).returncode, 8)
        self.assertEqual((self.tmp / 'events').read_text(), 'R\n')

    def test_no_go_on_bad_input(self):
        for env in [dict(NIC='usb0'), dict(FAIL='timer'), dict(FAIL='elden-h2-drain.service'),
                    dict(FAIL='elden-shutdown-sample.service')]:
            p = self.invoke('reboot', **env)
            self.assertNotEqual(p.returncode, 0)
            self.assertEqual(p.stdout, '')
        for mode in ('outer', 'rollback'):
            self.assertNotEqual(self.invoke(mode).returncode, 0)
        put(self.tmp / 'dev/sda15', bytes(512))
        self.assertNotEqual(self.invoke('reboot').returncode, 0)
        self.assertEqual((self.tmp / 'events').read_text(), '')
        self.assertFalse(list((self.tmp / 'run').iterdir()))

    def test_timer_wins_before_arm(self):
        self.module.rmdir()
        p = self.invoke('rollback')
        self.assertEqual(p.returncode, 0, p.stderr)
        self.assertEqual(self.invoke('outer').returncode, 8)
        self.module.mkdir()
        p = self.invoke('reboot')
        self.assertEqual((p.returncode, p.stdout), (8, ''))
        self.assertEqual((self.tmp / 'events').read_text(), 'R\n')


class Runner(unittest.TestCase):
    def test_no_live_route(self):
        tmp = Path(self.enterContext(tempfile.TemporaryDirectory()))
        for args in (['--device', 'C0', tmp], ['--device', 'C1', tmp], ['--prepare', 'F1', tmp],
                     ['C0', tmp], ['--device', 'C0', tmp, 'again']):
            p = subprocess.run([RUN, *args], text=True, capture_output=True, env={'PATH': os.defpath})
            self.assertEqual(p.returncode, 2, p.stderr)
            if args[0] == '--device' and len(args) == 3:
                # A missing lease would also exit 2; require the earlier, unconditional veto.
                self.assertTrue(p.stderr.startswith('VETO: '), p.stderr)
            self.assertEqual(list(tmp.iterdir()), [])
        for mode in ('pulse', 'timeout', 'connect', 'go', 'rebind', 'drop'):
            p = subprocess.run(['sh', DEVICE, mode, A['RAM']], env={'PATH': os.defpath}, capture_output=True)
            self.assertEqual(p.returncode, 2)
        self.assertNotIn('test-pulse', DEVICE.read_text())
        self.assertIn('command_h2 test-high "$owner" "$gen"', DEVICE.read_text())
        self.assertIn('device/scripts/fb-boot.sh "$BOOT"', HOST)
        self.assertEqual(HOST.count('oob sh "$ramdir/probe.sh" reboot'), 1)

    def test_frozen_storage_scope(self):
        self.assertTrue(r.storage().startswith('write_guard() {'))
        self.assertTrue(r.storage().endswith('}\n'))
        self.assertNotRegex(r.storage(), r'\b(?:ssh|scp|reboot|fastboot|deploy-modules)\b')
        self.assertEqual(r.storage().count('dd if=sector of="$p"'), 1)

    def test_transactions(self):
        cases = [
            (0, 'ASRLDB', ['normal']),
            (1, '', ['wrong-label', 'split-gpt', 'changed-plan', 'stale-part']),
            (1, 'A', ['bad-arm', 'insmod-error']), (1, 'AS', ['observer-start']),
            (1, 'ASR', ['offline']), (4, 'ASRDB', ['arm-only']),
            (4, 'ASRLDB', ['bad-line', 'diagnostic', 'before-arm', 'wide']),
            (5, 'ASRLDB', ['no-go', 'duplicate-go', 'stale-go', 'request-error']),
            (1, 'ASRL', ['wrong-production', 'wrong-uuid', 'wrong-token', 'bad-crc',
                          'late-backup', 'drift-gpt', 'drift-tail', 'drift-serial']),
            (8, 'ASRLD', ['dd-error']), (1, 'ASRLD', ['readback']),
            (1, 'ASRLDB', ['observer-readback'])]
        for rc, events, names in cases:
            for name in names:
                with self.subTest(case=name), tempfile.TemporaryDirectory() as t:
                    tmp = Path(t)
                    proc = transaction(tmp, name)
                    out = tmp / 'out'
                    actual = ''.join((tmp / 'events').read_text().split())
                    self.assertEqual((proc.returncode, actual), (rc, events), proc.stdout)
                    self.assertEqual((out / 'STOP.txt').exists(), rc != 0)
                    self.assertEqual('transaction complete' in proc.stdout, not rc)
                    if 'B' in actual:
                        self.assertEqual(r.digest(tmp / 'dev/sda15'), r.digest(out / 'part.backup.img'))
                    if 'R' in actual:
                        self.assertEqual((out / 'window.txt').read_text().count('request='), 1)
                    if name in ('no-go', 'duplicate-go', 'stale-go'):
                        self.assertNotIn('AUTO ', (out / 'window.txt').read_text())
                    if name == 'request-error':
                        self.assertEqual((out / 'request-status.txt').read_text(), 'ssh=255 go=0\n')
        print('isolated UFS2 transactions:', sum(len(c[2]) for c in cases))

    def test_first_line_not_process_exit(self):
        tmp = Path(self.enterContext(tempfile.TemporaryDirectory()))
        line = f"GO {A['RAM']} {A['TOKEN']} wlan0\n".encode()
        stream = io.BytesIO(line)
        def clock():
            self.assertEqual(stream.tell(), len(line))
            return 123
        r.receive_go(tmp, A['RAM'], A['TOKEN'], stream, clock)
        self.assertEqual((tmp / 'go.ns').read_text(), '123\n')
        for bad in (line + b'x', b'\n' + line, line[:-1], b'', line + line):
            with self.assertRaises(ValueError):
                r.receive_go(tmp, A['RAM'], A['TOKEN'], io.BytesIO(bad))
            self.assertEqual((tmp / 'go.txt').read_bytes(), bad)

    def test_poll_deadline_and_permission_failure(self):
        # No ssh binary in this PATH. Feed the actual poll loop a new UUID
        # on the inclusive boundary, one ns late, or an authentication error.
        tmp = Path(self.enterContext(tempfile.TemporaryDirectory()))
        A['fixtures'](tmp, 'normal', 1 << 20)
        script = ("set -euo pipefail\nOUT=$D; TAB=target; idcmd=id; opts=()\n" +
                  section('event() {', 'clock() {') + section('uuid_re=', 'export TAB=') +
                  section('wait_new() {', 'wait_wlan() {') + r'''
clock() {
    if [[ ! -s $D/events ]]; then echo 50000001; else echo "$CASE"; fi
}
timeout() {
    echo P >>"$D/events"
    if [[ $CASE = permission ]]; then echo 'Permission denied' >&2; return 255; fi
    echo "$NEW"
}
wait_new "$RAM" 1
''')
        for case, expected in [('190000000002', 1), ('permission', 2), ('190000000001', 0)]:
            put(tmp / 'events', '')
            p = isolated(tmp, script, case)
            self.assertEqual(p.returncode, expected, p.stdout)
            self.assertEqual((tmp / 'events').read_text(), 'P\n')
            self.assertEqual((tmp / 'window.txt').exists(), not expected)
        self.assertEqual((tmp / 'window.txt').read_text(), f"NCM SSH boot={A['PROD']} after 190 s\n")

    def test_host_deadline(self):
        tmp = Path(self.enterContext(tempfile.TemporaryDirectory()))
        for ack, end, ok in [(2, 190000000001, True), (1, 3, False), (2, 2, False), (2, 190000000002, False)]:
            for k, v in zip(('request', 'go', 'return'), (1, ack, end)):
                put(tmp / (k + '.ns'), str(v))
            if ok:
                self.assertIn(f'return_ns={end}', r.timing(tmp, 'a', 'b', 'c'))
            else:
                with self.assertRaises(ValueError):
                    r.timing(tmp, 'a', 'b', 'c')


def private_control(tmp, label, n):
    # Synthetic exports, including real-sized sparse backup, never retained.
    d = tmp / label
    row = vectors.synthetic(d, label, vectors.CONTROLS[int(label[1])], n)
    pre, ram, prod, token = (row[k] for k in ('pre', 'ram', 'prod', 'challenge'))
    (d / 'control.json').unlink()
    for name in r.h.C1['ROUNDS']:
        path = d / name / 'host.txt'
        put(path, re.sub(r'^[a-f0-9]{64}$', r.digest(DEVICE), path.read_text(), flags=re.M))
    put(d / 'port.txt', row['host_port'] + '\n')
    put(d / 'input.txt', f"{r.UTS} {row['boot']} {row['image']} {row['manifest']}\n")
    put(d / 'challenge.txt', token + '\n')
    put(d / 'final.txt', (d / 'restored.txt').read_text().replace('PASS restored', 'PASS final'))
    put(d / 'qemu.txt', '== FULL-CHAIN PASS (4/4)\n')
    for name in ('sampler', 'drain'):
        put(d / name, name)
    for k, value in zip(('request', 'go', 'return'), (1000000000, 1030000000, 191000000000)):
        put(d / (k + '.ns'), str(value) + '\n')
    arm, line = ((d / (k + '.bin')).read_bytes() for k in ('arm', 'line'))
    put(d / 'arm.receipt', f'{ram} {token} {r.sha(arm)}\n')
    put(d / 'request-status.txt', 'ssh=0 go=0\n')
    put(d / 'result.txt', f'reboot_rc=0 verify_rc=0 arm={r.sha(arm)} line={r.sha(line)}\n')
    (tmp / 'dev').mkdir(exist_ok=True)
    disk = tmp / 'dev/sda'
    if not disk.exists():
        A['make_disk'](tmp, 'normal', r.SIZE)
    with disk.open('rb') as f:
        put(d / 'gpt0-primary.bin', f.read(6 * 4096))
        f.seek(-5 * 4096, 2)
        put(d / 'gpt0-backup.bin', f.read())
    (d / 'part.backup.img').hardlink_to(tmp / 'dev/sda15')
    put(d / 'sector', b'original' * 512)
    put(d / 'guard.sh', r.storage().split("<<'GUARD'\n")[1].split('\nGUARD\n')[0] + '\n')
    full = r.digest(d / 'part.backup.img')
    put(d / 'post-arm.txt', r.digest(d / 'part.backup.img', r.SIZE, arm) + '  -\n')
    current = r.digest(d / 'part.backup.img', r.SIZE, line)
    put(d / 'restore.txt', f'pre_restore_expected={current}\nreadback={full} expected={full}\n')
    header = [f'# prod={r.PROD} slot=_b boot={pre} serial_sha256={r.sha(b"TESTONLY")} challenge={token}',
              '# geometry', f'# /dev/sda15 8:15 15 64 {r.SIZE} /dev/sda {disk.stat().st_size} 4096',
              '# disk_guid= 47474747-4747-4747-4747-474747474747 partuuid= 50505050-5050-5050-5050-505050505050']
    hashes = [f'{r.digest(d / k)}  {k}' for k in ('part.backup.img', 'sector', 'gpt0-primary.bin',
                                                'gpt0-backup.bin', 'guard.sh')]
    put(d / 'rollback.txt', '\n'.join(header + hashes) + '\n')
    window = (d / 'window.txt').read_text().splitlines()[:-1]
    text = '\n'.join(window) + '\n'
    put(d / 'window.txt', text.replace(row['backup']['plan'], r.digest(d / 'rollback.txt')).replace(
        row['backup']['full'], full))
    return d


class Export(unittest.TestCase):
    def test_release_is_outside_lease_and_pair_is_strict(self):
        tmp = Path(self.enterContext(tempfile.TemporaryDirectory()))
        for label, n in [('C0', 1), ('C1', 3)]:
            d = private_control(tmp, label, n)
            pre = r.h.C1['gate'](d, 'pre')
            token = (d / 'challenge.txt').read_text().strip()
            r.baseline(d, pre, token, '1-7', 'fixture')
            if label == 'C1':
                with self.assertRaisesRegex(ValueError, 'C0 probes or link'):
                    r.baseline(d, pre, token, '1-9', 'fixture')
            r.close_round(d, 'TESTONLY')
            with self.assertRaisesRegex(ValueError, 'transcript'):
                r.h.review(d, label, r.h.inputs()[0])
            real = subprocess.check_output
            def status(argv, **kw):
                if argv[0] == 'dev-lease':
                    self.assertEqual(argv[1:], ['status', '-s', 'TESTONLY', '--json'])
                    return json.dumps(dict(free=int(free), leases=[], queue=[]))
                return real(argv, **kw)
            with patch.object(subprocess, 'check_output', status):
                free = False
                with self.assertRaisesRegex(ValueError, 'lease/bridge busy'):
                    r.close_round(d, 'TESTONLY', release=True)
                self.assertNotIn('RELEASE ', (d / 'window.txt').read_text())
                free = True
                r.close_round(d, 'TESTONLY', release=True)
        r.h.pair(tmp)
        for key in ('input.txt', 'port.txt', 'arm.receipt', 'post-arm.txt', 'request-status.txt',
                    'go.ns', 'final.txt', 'restore.txt', 'gpt0-backup.bin', 'sector', 'guard.sh'):
            p = d / key
            original = p.read_bytes()
            p.write_bytes(b'X' + original[1:])
            with self.subTest(file=key), self.assertRaises((ValueError, IndexError, AttributeError)):
                r.assemble(d, 'TESTONLY')
            p.write_bytes(original)


if __name__ == '__main__':
    unittest.main(verbosity=2)
