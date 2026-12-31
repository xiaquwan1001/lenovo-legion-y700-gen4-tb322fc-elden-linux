#!/usr/bin/env python3
"""在临时 Git index 探测 vk216 → 7.5；只写树对象，不切分支、不动工作区。"""
import argparse
import csv
import hashlib
import os
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[3]
ART = ROOT / 'kernel/build/reports/artifacts/daily-elden-20261230T152154Z'
WINDOW = 'f69035c81d74357401522b7e4275fa6d7f482a85'
EXPECTED = '4f8a1addca9ea51435575daea93e4567894b89ed'
PORTS = {
    9: ('kernel/usb/patches/window-75-f69035c/0009-dual-role-ucsi.patch',
        '2af5b5f9d2ba55974f700539e39ea08f8d79ef55c14b9ed30443699712bf004d'),
    11: ('kernel/power/patches/window-75-f69035c/0011-sm8750-battmgr.patch',
         'c239ca9611a6fec266b4ca405edd1a64949796278fde252836733362d5201de4'),
}


def checked(path, digest):
    path = ROOT / path
    if hashlib.sha256(path.read_bytes()).hexdigest() != digest:
        raise SystemExit(f'SHA256 mismatch: {path}')
    return path


def patches():
    source = checked(ART / 'H00/source.tsv',
                     'b7365f88f2e151b218b0541a9096f755ccb6771c9b5375cc288fe902e50cc74c')
    v3, = (row for row in csv.DictReader(source.read_text().splitlines(), delimiter='\t')
           if row['key'] == 'V3')
    yield 0, checked(v3['value'], v3['sha256'])
    series = checked(ART / 'B01/series.tsv',
                     '3a7331f4525f94dacbe9382a761143358585887152fb959e9fa7de05987b42fe')
    rows = (line for line in series.read_text().splitlines() if not line.startswith('#'))
    for row in csv.DictReader(rows, delimiter='\t'):
        yield int(row['order']), checked(row['path'], row['sha256'])


def probe(repo, target, index):
    def git(*args, test=False):
        proc = subprocess.run(['git', '-C', repo, *args], text=True,
                              stdout=subprocess.PIPE, stderr=subprocess.PIPE if test else None,
                              env={**os.environ, 'GIT_INDEX_FILE': str(index)})
        if test:
            return proc.returncode == 0
        proc.check_returncode()
        return proc.stdout.strip()

    base = git('rev-parse', '--verify', '--end-of-options', target + '^{commit}')
    git('read-tree', base)
    print(f'base={base}')
    for n, original in patches():
        if git('apply', '--cached', '--check', original, test=True):
            action, patch = 'direct', original
        elif n == 15 and git('apply', '--cached', '--check', '-R', original, test=True):
            # 只有 CTCU + TPDA 两处 alias 均已存在才允许略过。
            print(f'{n:02} upstream {original.name}')
            continue
        elif n in PORTS:
            action, patch = 'port', checked(*PORTS[n])
        else:
            raise SystemExit(f'{n:02} review required: {original.name}')
        print(f'{n:02} {action} {patch.name}', flush=True)
        git('apply', '--cached', patch)
    tree = git('write-tree')
    git('diff', '--check', base, tree)
    if base == WINDOW and tree != EXPECTED:
        raise SystemExit(f'unexpected tree: {tree}')
    print(f'tree={tree}')
    if base != WINDOW:
        print('Non-reference target: review all overlapping changes before building.')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('repo', type=Path, help='包含目标提交的 Linux Git 仓库')
    parser.add_argument('target', nargs='?', default=WINDOW, help='默认固定快照；也可传入新标签')
    args = parser.parse_args()
    with tempfile.TemporaryDirectory(prefix='elden-vk216-') as tmp:
        probe(args.repo, args.target, Path(tmp) / 'index')


if __name__ == '__main__':
    main()
