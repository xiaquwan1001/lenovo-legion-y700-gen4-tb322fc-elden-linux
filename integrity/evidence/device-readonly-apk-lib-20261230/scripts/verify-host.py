#!/usr/bin/env python3
"""Offline checks for t-20261230-bee2c1. No device commands or file writes."""
import hashlib
import os
from pathlib import Path
import re
import subprocess

EVID = Path(__file__).resolve().parents[1]
OUT = EVID.parents[2] / 'device/out/limbus-apk-20261230'


def read(name):
    return (EVID / name).read_text(encoding='utf-8')


def check(ok, message):
    if not ok:
        raise SystemExit('FAIL: ' + message)


def section(log, start, end):
    rows = log.splitlines()
    first = rows.index(start) + 1
    names = rows[first:rows.index(end, first)]
    check(names and len(names) == len(set(names)), f'invalid listing after {start}')
    return set(names)


def files():
    cell = read('logs/01-cell-capture.log')
    for name, size, sha in (
        ('base.apk', 34559864, '27ebaf490ddf2a7f3b68744afbdbc957ae698d208d12a170787b1947d6a439df'),
        ('split_config.arm64_v8a.apk', 70592496, 'a37db6006e3055071b39c6ae8f503bca43651d4d8fbc4f2f838b6662837d4c18'),
        ('cell-libandroid_runtime.so', 3049352, 'd1813f941610e745fed17043c58ceb9948dceeaa5c7a4adb7766bc0d6cbaac5f'),
    ):
        path = OUT / name
        with path.open('rb') as src:
            actual = hashlib.file_digest(src, 'sha256').hexdigest()
        check((path.stat().st_size, actual) == (size, sha), f'host size/hash: {name}')
        if name.endswith('.apk'):
            record = f'--- {name} stat + sha256 ---\nsize={size} mode=644 uid=1000\n{sha}  '
        else:
            record = f'stat_s={size}\nstat_Ls={size}\nsha256={sha}  /system/lib64/libandroid_runtime.so'
        check(record in cell, f'cell size/hash: {name}')
        print(name, size, actual)
    notes = subprocess.check_output(['readelf', '-n', OUT / 'cell-libandroid_runtime.so'],
                                    text=True, env={**os.environ, 'LC_ALL': 'C'})
    build = 'c03dc1794674efb0b54099259ed8bfa4'
    check(f'Build ID: {build}' in notes, 'cell ELF Build ID')
    print('cell_build_id=' + build)
    zux = read('raw/zuxos-lib-info.txt')
    apex = '/apex/com.android.runtime/lib64/bionic/libc.so'
    for log, line in (
        (cell, 'system_libc_readlink=' + apex),
        (cell, 'apex_libc_stat=1362528'),
        (cell, 'apex_libc_sha256=ca50882f8f3dd01821378d529740096f177f272f68bcb701759c727d50bcdae6  ' + apex),
        (zux, 'lr_stat_s=3105472'),
        (zux, 'lr_sha256=0bc74694edb1e6beeaf83a5fcef702056a169894185ba472c83534b7685389cf  /system/lib64/libandroid_runtime.so'),
        (zux, 'libc_readlink=' + apex),
        (zux, 'apex_libc_stat=1226152'),
        (zux, 'apex_libc_sha256=62aaee6b74567fcb6c9e604bc3ef5f8b287f15b91fde33a3cbd8a1060a47c970  ' + apex),
    ):
        check(line in log.splitlines(), 'missing device record: ' + line)
    print('cell_libc=match zuxos_runtime=match zuxos_libc=match')


def cleanup(boot):
    # Compare names, never comm diagnostics or counts across different boots.
    baseline = set(read('raw/tablet-tmp-post-return.txt').splitlines())
    before = set(read('raw/tablet-tmp-before-clean.txt').splitlines())
    first = set(read('raw/tablet-tmp-post.txt').splitlines())
    uploads = set(re.findall(r'^put: /tmp/(\S+) sha=', read('logs/09-screen-teardown.log'), re.M))
    check(uploads == {'fixture-screen-teardown.sh', 'fixture-readback-restore.sh'}, 'fixture uploads')
    check(not baseline & uploads and before == baseline | uploads, 'fixture baseline')
    check(first == baseline | {'fixture-screen-teardown.sh'}, 'first cleanup')
    fix = read('logs/11-tmp-cleanup-fix.log')
    check('[lock] acquired' in fix, 'second cleanup lock')
    pre = section(fix, '--- before ---', '--- remove our tool uploads if present ---')
    post = section(fix, '--- after ---', '--- our-pattern residue count ---')
    check(pre - post == {'fixture-screen-teardown.sh'} and not post - pre, 'second cleanup delta')
    prefix = 'systemd-private-' + boot.replace('-', '') + '-'
    check(any(n.startswith(prefix) for n in baseline & post), 'same-boot /tmp baseline')
    check(not post & uploads, 'fixture residue')
    for delta, services in ((post - baseline, {'power-profiles-daemon'}),
                            (baseline - post, {'chrony', 'systemd-localed'})):
        names = {n.removeprefix(prefix).split('.service-')[0] for n in delta if n.startswith(prefix)}
        check(names == services and len(delta) == len(services), 'unexpected /tmp delta')
    print(f'tablet_tmp_counts={len(baseline)}->{len(before)}->{len(first)}->{len(pre)}->{len(post)}')
    print(f'tablet_tmp_fixture_residue=0 systemd_added={len(post-baseline)} systemd_removed={len(baseline-post)}')
    initial = section(read('logs/01-cell-capture.log'),
                      '--- cell /data/local/tmp listing (read-only, residue check later) ---', 'ls_rc=0')
    final = section(read('raw/cell-tmp-post.txt'), '', 'ls_rc=0')
    check(initial == final, 'cell /data/local/tmp delta')
    print(f'cell_tmp_count={len(final)} cell_tmp_delta=0')


def main():
    files()
    pre = read('logs/00-preflight.log')
    android = read('raw/zuxos-identity.txt')
    linux = read('logs/08-linux-post.log')
    screen = read('restore/screen-teardown-device-readonly-apk-lib.txt')
    for log, fields in (
        (pre, ('DEVICE_LOCK_HELD=1', 'BUSY (', 'active槽 : _b')),
        (android, ('slot_suffix=_a', 'ZUXOS_', 'boot_completed=1 boot_ok=1')),
        (linux, ('在线（Linux）', 'active槽 : _b', 'qbootctl_c=Current slot: _b',
                 'SLOT _b: is marked successful', 'SLOT _a: is marked successful')),
        (screen.split('# screen-teardown\n')[1], ('drm_dpms=Off', 'bl_power=4', 'fb_blank=4', 'screen_off=1')),
        (read('logs/09-screen-teardown.log'), ('mode=blank', 'screen_teardown=PASS')),
    ):
        for value in fields:
            check(value in log, 'missing: ' + value)
    boots = [re.search(r'^boot_id=([a-f0-9-]{36})$', log, re.M)[1] for log in (pre, android, linux, screen)]
    check(len(set(boots[:3])) == 3 and boots[2] == boots[3], 'boot sequence and screen identity')
    print('boots=_b->_a->_b screen=Off/4/4')
    cleanup(boots[2])
    lock = read('logs/00-lock-pre.log').strip()
    check(lock.startswith('free (') and lock.replace('free (', 'BUSY (') in pre.splitlines(), 'preflight lock')
    for name in ('00-lock-post', '12-lock-recheck'):
        check(lock in read(f'logs/{name}.log').splitlines(), name)
    print('recorded_lock=free offline_check=PASS')


if __name__ == '__main__':
    main()
