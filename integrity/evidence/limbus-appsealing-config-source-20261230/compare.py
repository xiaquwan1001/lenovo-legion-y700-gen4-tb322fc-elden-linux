#!/usr/bin/env python3
"""Offline, read-only comparison for t-20261230-5defc2. No APK extraction to disk."""
import csv
import hashlib
import math
import re
import runpy
import struct
import subprocess
import zipfile
from collections import Counter
from pathlib import Path

EVID = Path(__file__).resolve().parents[1]
OUT = EVID.parents[1] / 'device/out/limbus-apk-20261230'
DEVICE = EVID / 'device-readonly-apk-lib-20261230'
ROM = EVID / 'zuxos-app-seccomp-host-20261230'
CELL = EVID / 'cell-readonly-compare-20261230'
TRACE = EVID / 'cell-uprobe-gates-20261230/device-results/capture/trace-raw.txt'
NATIVE = 'lib/arm64-v8a/libcovault-appsec.so'
BPF = runpy.run_path(str(ROM / 'analyze-libandroid-runtime-seccomp.py'))
KEYS = ('Emulator_Detection', 'Root_Detection', 'Emulator_ProductName',
        'HoudiniSystem', 'ENV_CPU_ABI', 'ALL_DEVICE', 'AppSealing', '.sPK',
        'sealing', 'policy', 'config')


def check(ok, msg):
    if not ok:
        raise ValueError(msg)


def sha(data):
    return hashlib.sha256(data).hexdigest()


def policies():
    # verify-host.py checks both device hash records and the cell ELF Build ID.
    lib = (OUT / 'cell-libandroid_runtime.so').read_bytes()
    secs = BPF['read_elf_sections'](lib)
    syms = BPF['parse_dynsym'](lib, secs)
    arrays = []
    for name in ('arm64_app_filter', 'arm_app_filter'):
        _, raw, ins, count = BPF['decode_array'](lib, secs, syms, name)
        check(count == len(ins) and count > 0, name)
        print('cell', name, 'bytes', len(raw), 'insns', count, 'sha256', sha(raw))
        arrays.append(ins)
    log = (ROM / 'analyze-output.txt').read_text()
    device = (DEVICE / 'raw/zuxos-lib-info.txt').read_text()
    digest = re.search(r'^sha256: (\w{64})$', log, re.M)[1]
    check('lr_sha256=' + digest + '  /system/lib64/libandroid_runtime.so' in device, 'ROM runtime')
    raw = bytes.fromhex(''.join(s for s in (ROM / 'arm64-app-filter.hex').read_text().splitlines()
                                if not s.startswith('#')))
    for name in ('arm64_app_filter', 'arm_app_filter'):
        line = next(s for s in log.splitlines() if s.startswith('=== ' + name + ' @'))
        print('ROM', line)
        if name == 'arm64_app_filter':
            check(len(raw) == 552 and 'sha256=' + sha(raw) in line, name)
    # Only AArch64 is evaluated here. ROM ARM32 bytes were not archived.
    rom = list(struct.iter_unpack('<HBBI', raw))
    sets = {}
    for label, primary, secondary in [('cell', *arrays), ('ZUXOS', rom, [])]:
        check(all(op in (0x15, 0x35, 0x06) for op, *_ in primary), 'unexpected opcode')
        prog = BPF['build_program'](primary, secondary)
        run = BPF['run_bpf']
        ret, trace = run(prog, 198, args=(16, 3, 0, 0, 0, 0))
        check(ret == BPF['SECCOMP_RET_ALLOW'], label + ' socket')
        sets[label] = {n for n in range(2048) if run(prog, n)[0] == BPF['SECCOMP_RET_ALLOW']}
        print(label, 'arm64 app arg_loads=0 nr198(16,3,0)', BPF['action_name'](ret),
              'steps', len(trace), 'allowed[0,2047]', len(sets[label]))
    for a, b in [('cell', 'ZUXOS'), ('ZUXOS', 'cell')]:
        print('arm64 app [0,2047] only', a, sorted(sets[a] - sets[b]))


def apk_records():
    cell = (CELL / 'logs/01-capture.log').read_text().splitlines()
    zuxos = (EVID / 'zuxos-readonly-20261230/pull/apk-sha256.txt').read_text().splitlines()
    with (CELL / 'raw/apk-compare.tsv').open() as f:
        rows = list(csv.DictReader(f, delimiter='\t'))
    check({r['path'] for r in rows} == {'base.apk', 'split_config.arm64_v8a.apk',
                                        'split_UnityDataAssetPack.apk'} and len(rows) == 3, 'APK list')
    for r in rows:
        name, h = r['path'], r['sha256_cell']
        check(h == r['sha256_zuxos'] and r['size_cell'] == r['size_zuxos'], name)
        for lines in (cell, zuxos):
            check(any(s.startswith(h + '  ') and s.endswith('/' + name) for s in lines), name)
        print('APK pair', name, r['size_cell'], h)
        if name != 'split_UnityDataAssetPack.apk':
            path = OUT / name
            with path.open('rb') as f:
                check(path.stat().st_size == int(r['size_cell']) and
                      hashlib.file_digest(f, 'sha256').hexdigest() == h, name)
            yield path


def markers():
    raw = TRACE.read_bytes()
    rows = re.findall(rb'b63_entry: [^\n]*? name="([^"]+)" v8=(\d+) v12=(\d+)', raw)
    names = sorted({n.decode('ascii') for n, _, _ in rows})
    check(len(rows) == raw.count(b'b63_entry:') == 139 and len(names) == 30, 'trace reference')
    print('trace sha256', sha(raw), 'rows', len(rows), 'unique names', len(names))
    patterns = {key: (key.lower().encode('ascii'), key.lower().encode('utf-16le'))
                for key in [*KEYS, *names]}
    # Test only literal, same-order u32 pairs; leave the other 12 bytes unconstrained.
    pairs = [struct.pack('<II', int(v8), int(v12)) for _, v8, v12 in rows]
    return patterns, pairs


def scan(stream, patterns, pairs):
    # Match across read boundaries, not across unrelated ZIP members.
    overlap = max(20 * len(pairs), max(len(b) for pair in patterns.values() for b in pair)) - 1
    tail = b''
    found = set()
    ordered = False
    while chunk := stream.read(4 << 20):
        block = tail + chunk
        start = block.find(pairs[0])
        while start != -1 and not ordered:
            ordered = all(block.startswith(p, start + i * 20) for i, p in enumerate(pairs))
            start = block.find(pairs[0], start + 1)
        tail = block[-overlap:]
        block = block.lower()
        for name, (a, w) in patterns.items():
            if name not in found and (a in block or w in block):
                found.add(name)
    return found, ordered


def details(info, data):
    n = len(data)
    entropy = -sum((v/n) * math.log2(v/n) for v in Counter(data).values())
    print('member', info.filename, 'local_header', info.header_offset, 'method', info.compress_type,
          'compressed', info.compress_size, 'bytes', n, 'H=%.3f' % entropy, 'sha256', sha(data))
    if info.filename == NATIVE:
        check(data == (EVID / 'uprobe-recon-20261230/bin/libcovault-appsec.so').read_bytes(), NATIVE)
        for key in KEYS[:5]:
            offsets = [hex(m.start()) for m in re.finditer(re.escape(key.encode()), data)]
            print('  literal', key, 'file_offsets', ','.join(offsets))
        for s in BPF['read_elf_sections'](data):
            if s['name'] in ('.rodata', '.data.rel.ro', '.data'):
                print('  section', s['name'], 'file_offset', s['offset'], 'bytes', s['size'])


def packages():
    patterns, pairs = markers()
    hits = Counter()
    ordered_hits = []
    native_count = 0
    for path in apk_records():
        with zipfile.ZipFile(path) as z:
            files = z.infolist()
            print('scanned', path.name, len(files), 'uncompressed', sum(i.file_size for i in files),
                  'AppSealing assets', sum(i.filename.startswith('assets/AppSealing/') for i in files))
            for info in files:
                name = info.filename
                if name.startswith(('assets/AppSealing/', 'assets/sealed')) or name == NATIVE:
                    details(info, z.read(info))
                    native_count += name == NATIVE
                with z.open(info) as stream:
                    found, ordered = scan(stream, patterns, pairs)
                if ordered:
                    ordered_hits.append((path.name, name))
                if found:
                    print('content', name, ','.join(sorted(found)))
                hits.update(found)
    check(native_count == 1, 'expected one native library matching reference')
    print('ordered v8/v12 LE32 stride=20 matching members', ordered_hits)
    print('members by keyword', ' '.join(f'{k}={hits[k]}' for k in KEYS))
    print('unique model substrings', len(set(hits) - set(KEYS)), '/ 30')


if __name__ == '__main__':
    subprocess.run(['python3', str(DEVICE / 'scripts/verify-host.py')], check=True)
    policies()
    packages()
