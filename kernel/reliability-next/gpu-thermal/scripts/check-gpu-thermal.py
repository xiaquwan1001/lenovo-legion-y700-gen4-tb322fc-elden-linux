#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Replay Elden gpuss bindings and check the fixed-state table against each OPP bin."""
import argparse
from collections import defaultdict
from hashlib import sha256
from pathlib import Path
import re
from struct import unpack
import sys

ZONES = {f'gpuss{i}-thermal' for i in range(8)}
TEMPS = (70000, 82000, 90000, 105000)
# a8xx_catalog.c, chip 0x44050001 at vk218 5cedc06ef711; NOT a generic fuse map.
FUSES = {0: 0, 252: 0, 242: 1, 232: 2, 221: 3, 190: 4}


def require(test, reason):
    if not test:
        raise ValueError(reason)


def table(opps, maps):
    """Model devfreq's OPP-count path only, not EM or actual thermal response."""
    require(opps and all(hz > 0 and 0 < mask <= 31 for hz, mask in opps), 'invalid OPP')
    require(set(maps) == ZONES, 'missing GPU zones')
    for name, trips in maps.items():
        require(len(trips) == 4, name + ': map count')
        for i, (trip, temp, low, high) in enumerate(sorted(trips)):
            require(trip == f'passive{i}' and temp == TEMPS[i] and 0 <= low == high < 0xffffffff,
                    name + ': unexpected fixed map')
    for bit in range(5):
        freqs = sorted(hz for hz, mask in opps if mask & (1 << bit))
        require(freqs and len(freqs) == len(set(freqs)), 'missing/duplicate active OPP')
        invalid = [(zone, trip) for zone, trips in maps.items()
                   for trip, _, _, high in trips if high >= len(freqs)]
        yield freqs, sorted(invalid)


def snapshot(text):
    lines = [s.split('\t') for s in text.splitlines()]
    board, uts, slot, compatible, fuse = lines[0]
    require(board == 'board' and slot == '_b' and uts and compatible in
            ('qcom,adreno-44050000', 'qcom,adreno-44050001'), 'unexpected board')
    require(lines[1][0] == 'available' and len(lines[1]) == 2 and
            lines[-1] == ['end', 'same-boot', 'pstore-empty'], 'missing boundaries')
    available = list(map(int, lines[1][1].split()))
    opps, zones, maps, binds = [], {}, defaultdict(list), defaultdict(list)
    for kind, name, *v in lines[2:-1]:
        if kind == 'opp':
            mask, = v
            opps.append((int(name), int(mask)))
        elif kind == 'zone':
            policy, temp = v
            require(policy == 'step_wise' and name not in zones, 'zone identity or policy')
            zones[name] = int(temp)
        elif kind == 'map':
            trip, temp, low, high = v
            maps[name].append((trip, int(temp), int(low), int(high)))
        elif kind == 'bind':
            idx, temp, device, maximum = v
            require(re.fullmatch(r'cooling_device[0-9]+', device), 'cdev name')
            binds[name].append((int(idx), int(temp), device, int(maximum)))
        else:
            raise ValueError('unknown record')
    require(set(zones) == set(binds) == ZONES, 'missing live zone')
    bins = list(table(opps, maps))
    # Infer from actual frequencies even if two bins have the same count.
    matches = [i for i, (freqs, _) in enumerate(bins) if freqs == available]
    require(len(matches) == 1, 'ambiguous active frequency set')
    bit, = matches
    devices = {(dev, maximum) for group in binds.values() for _, _, dev, maximum in group}
    require(len(devices) == 1, 'different cooling devices or maxima')
    device, maximum = devices.pop()
    for name, trips in maps.items():
        # Alert0 is also 105 C passive. Never match purely on temperature.
        require(sorted(binds[name]) == [(i + 2, t, device, maximum) for i, t in enumerate(TEMPS)],
                name + ': wrong trip index, temperature or link count')
        require(all(high <= maximum for _, _, _, high in trips), 'live state out of range')
    print(f'live {uts} {compatible} fuse={int(fuse)} frequency_mask_bit={bit} '
          f'frequencies={len(available)} {device} max_state={maximum} '
          f'bindings=32/32 temp_mC={min(zones.values())}..{max(zones.values())}')
    return int(fuse), bit, sorted(opps), {k: sorted(v) for k, v in maps.items()}


def candidate(blob):
    import libfdt
    dt = libfdt.Fdt(blob)

    def children(node):
        n = dt.first_subnode(node, quiet=(libfdt.NOTFOUND,))
        while n >= 0:
            yield n
            n = dt.next_subnode(n, quiet=(libfdt.NOTFOUND,))

    def ref(node, key):
        return dt.node_offset_by_phandle(dt.getprop(node, key).as_uint32())

    def enabled(node):
        status = dt.getprop(node, 'status', quiet=(libfdt.NOTFOUND,))
        return status == -libfdt.NOTFOUND or status.as_str() in ('ok', 'okay')

    gpu = dt.path_offset('/soc@0/gpu@3d00000')
    require(enabled(gpu) and bytes(dt.getprop(gpu, 'compatible')).startswith(b'qcom,adreno-44050001\0'),
            'candidate GPU')
    opps = [(dt.getprop(o, 'opp-hz').as_uint64(), dt.getprop(o, 'opp-supported-hw').as_uint32())
            for o in children(ref(gpu, 'operating-points-v2')) if enabled(o)]
    maps = defaultdict(list)
    for name in sorted(ZONES):
        zone = dt.path_offset('/thermal-zones/' + name)
        require(enabled(zone), name + ': disabled')
        trips = list(children(dt.subnode_offset(zone, 'trips')))
        for m in children(dt.subnode_offset(zone, 'cooling-maps')):
            cells = bytes(dt.getprop(m, 'cooling-device'))
            require(len(cells) == 12, name + ': expected one legacy cooling spec')
            phandle, low, high = unpack('>III', cells)
            t = ref(m, 'trip')
            require(dt.node_offset_by_phandle(phandle) == gpu and t in trips and
                    dt.getprop(t, 'type').as_str() == 'passive' and
                    dt.get_name(t) == f'passive{trips.index(t)-2}', name + ': wrong trip or GPU')
            maps[name].append((dt.get_name(t), dt.getprop(t, 'temperature').as_uint32(), low, high))
    return sorted(opps), {k: sorted(v) for k, v in maps.items()}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('snapshot', type=Path)
    parser.add_argument('--dtb', type=Path, help='compare vk218 GPU OPP masks and trips (needs pylibfdt)')
    parser.add_argument('--require-all-bins', action='store_true', help='exit 1 on modeled out-of-range bindings')
    args = parser.parse_args()
    fuse, bit, opps, maps = snapshot(args.snapshot.read_text())
    if args.dtb:
        raw = args.dtb.read_bytes()
        require(candidate(raw) == (opps, maps), 'candidate OPP or cooling table differs')
        require(FUSES.get(fuse) == bit, 'vk218 fuse projection disagrees with live frequency set')
        print(f'candidate DTB sha256={sha256(raw).hexdigest()} OPP masks and maps match; not booted here')
    count = 0
    for bit, (freqs, invalid) in enumerate(table(opps, maps)):
        print(f'OPP model bit={bit} n={len(freqs)} top_Hz={freqs[-1]} max_state={len(freqs)-1} '
              f'invalid={len(invalid)}/32 trips={sorted({t for _, t in invalid})}')
        count += bool(invalid)
    print(f'OPP model out_of_range_bins={count}/5; EM and thermal response not tested')
    return int(args.require_all_bins and count > 0)


if __name__ == '__main__':
    try:
        sys.exit(main())
    except (OSError, ValueError, IndexError, ImportError) as exc:
        sys.exit(f'invalid input: {exc}')
