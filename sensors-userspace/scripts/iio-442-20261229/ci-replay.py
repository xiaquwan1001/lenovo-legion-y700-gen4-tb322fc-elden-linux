#!/usr/bin/env python3
"""Replay the !421 libssc job from pinned local objects, without the host QRTR bus."""
import argparse
import re
import subprocess as sp
import tempfile
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parents[3]
PATCH = ROOT / 'sensors-userspace/patches/iio-442-mr-20261229/ci/0001-ci-run-libssc-tests-with-a-private-qrtr-bus.patch'
BASE = 'ca0d5b08bd647afc5f8ead3ce00a44018fbc633f'
MR = '2fa11b7f818beb6817822e6ffe7038e7889bb24c'
STARTUP = 'a0d7a3568140ec418c89de2ea01090d114b8edd6'
SSC = '3b90734dfee3207632d0450d044b8e5aecd4a4c9'


def git(repo, *args, **kwargs):
    return sp.run(['git', '-C', repo, *args], check=True, stdout=sp.PIPE, **kwargs).stdout


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('iio', type=Path, help='local repository containing master and MR heads')
    parser.add_argument('libssc', type=Path, help='local libssc repository')
    parser.add_argument('--base', action='store_true', help='omit !421')
    parser.add_argument('--with-415', action='store_true', help='apply only the !415 source diff')
    parser.add_argument('--image', help='local trixie image with job dependencies; omit to print Containerfile')
    opts = parser.parse_args()
    rev = BASE if opts.base else MR
    with tempfile.TemporaryDirectory() as tmp:
        work = Path(tmp)
        src = work / 'iio'
        src.mkdir()
        git(src, 'init', '-q')
        git(src, 'fetch', '-q', '--depth=1', '--no-tags', opts.iio.resolve(), rev)
        git(src, 'checkout', '-q', '--detach', rev)
        git(src, 'apply', '--index', PATCH)
        if opts.with_415:
            delta = git(opts.iio, 'diff', STARTUP + '^', STARTUP, '--', 'src/iio-sensor-proxy.c')
            git(src, 'apply', '--index', '-', input=delta)
        git(src, 'diff', '--cached', '--check')
        # meson dist archives HEAD, not an uncommitted working-tree diff.
        git(src, '-c', 'user.name=Local CI replay', '-c', 'user.email=replay@invalid.example',
            '-c', 'commit.gpgsign=false', 'commit', '-qm', 'Disposable CI control')
        config = yaml.safe_load((src / '.gitlab-ci.yml').read_text())
        job = config['build-debian-trixie-libssc']
        before = job['before_script']
        start = before.index('cd libssc')
        if not opts.image:
            print('FROM ' + config['image'])
            print('ARG DEBIAN_FRONTEND=noninteractive')
            print('ARG DEPENDENCIES="' + config['variables']['DEPENDENCIES'] + '"')
            print('RUN ' + ' && '.join(before[:start - 1]))  # exclude git clone
            return
        print('iio:', rev, 'startup:', STARTUP if opts.with_415 else '-', 'libssc:', SSC)
        print('tree:', git(src, 'rev-parse', 'HEAD^{tree}').decode().strip(), flush=True)
        (src / 'libssc').mkdir()
        sp.run(['tar', '-xf', '-', '-C', src / 'libssc'], check=True,
               input=git(opts.libssc, 'archive', SSC))
        # Keep the generated mock's Python build directory visible inside virtme.
        script = work / 'job.sh'
        script.write_text('\n'.join(['set -ex', *before[start:], *job['script'], '']))
        dest = '/builds/group/iio-sensor-proxy'
        result = sp.run(['podman', 'run', '--rm', '--network=none', '--pull=never',
                         '-v', f'{src}:{dest}:rw', '-v', f'{script}:/job.sh:ro', '--workdir', dest,
                         opts.image, 'timeout', '-k5', '820', 'bash', '/job.sh'],
                        stdout=sp.PIPE, stderr=sp.STDOUT, text=True)
        print(result.stdout, end='')
        if result.returncode:
            raise SystemExit(result.returncode)
        # Both dist and the explicit suite must have run, including the two active SSC tests.
        for pattern in (r'^Ok: +25\b', r'^Fail: +0\b', r'Tests.test_ssc_compass +OK\b',
                        r'Tests.test_ssc_light +OK\b'):
            if len(re.findall(pattern, result.stdout, re.M)) != 2:
                raise SystemExit(f'expected two runs matching {pattern!r}')


if __name__ == '__main__':
    main()
