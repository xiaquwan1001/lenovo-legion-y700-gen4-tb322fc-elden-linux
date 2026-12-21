#!/usr/bin/env python3
# T83-A #16: awinic/y700-gen4-speakers.bin (AW88461 speaker ACF, 1792 B) parser + REG-only re-serializer.
#
# Container format (per kernel/cache/build/replay-20261129/pristine-7.3.6/sound/soc/codecs/aw88395/
# aw88395_data_type.h + aw88395_lib.c, verified against the vendor file):
#   struct aw_cfg_hdr (76 B, hdr_offset=0x50): id=0x0a15f908 (ACF_FILE_ID), project[24],
#     custom[16], version[4], author_id, ddt_size, ddt_num, hdr_offset, hdr_version=1
#     (AW88395_CFG_HDR_VER -> V2 check/parse path).
#   ddt_num * struct aw_cfg_dde (64 B each): type, dev_name[16], dev_index(=channel),
#     dev_bus, dev_addr, dev_profile, data_type, data_size, data_offset, data_crc
#     (crc8 over [data_offset, data_offset+data_size) with kernel crc8_populate_lsb
#     table, polynomial 0x8C), reserved[5].
#   Sections: here data_type=4 = ACF_SEC_TYPE_HDR_REG -> aw_dev_parse_reg_bin_with_hdr:
#     each section is a 60-byte aw "bin" header + payload:
#       u32 checksum (byte-sum of section[4:len]), u32 header_version=0x01000000,
#       u32 bin_data_type=0 (DATA_TYPE_REGISTER), u32 bin_data_ver=1, u32 bin_data_len,
#       ..., char name[?] at +24 ("AW88461"), u32 reg_num at +60,
#       payload from +64: reg_num * (u16 addr, u16 val).
#
# Usage:
#   aw88461-acf.py parse <acf.bin> [--json]
#   aw88461-acf.py emit <acf.bin> --sections reg[,dsp] -o <out.bin>
#   aw88461-acf.py verify <acf.bin>   # emit(reg) must be byte-identical to input
import argparse
import json
import hashlib
import struct
import sys

ACF_FILE_ID = 0x0A15F908
HDR_VERSION_V2 = 0x00000001  # AW88395_CFG_HDR_VER

SEC_TYPE_REG = 0          # ACF_SEC_TYPE_REG
SEC_TYPE_DSP = 1          # ACF_SEC_TYPE_DSP
SEC_TYPE_DSP_CFG = 2      # ACF_SEC_TYPE_DSP_CFG
SEC_TYPE_DSP_FW = 3       # ACF_SEC_TYPE_DSP_FW
SEC_TYPE_HDR_REG = 4      # ACF_SEC_TYPE_HDR_REG
SEC_TYPE_HDR_DSP_CFG = 5  # ACF_SEC_TYPE_HDR_DSP_CFG
SEC_TYPE_HDR_DSP_FW = 6   # ACF_SEC_TYPE_HDR_DSP_FW
SEC_TYPE_MULTIPLE_BIN = 7 # ACF_SEC_TYPE_MULTIPLE_BIN

REG_TYPES = {SEC_TYPE_REG, SEC_TYPE_HDR_REG}
DSP_TYPES = {SEC_TYPE_DSP, SEC_TYPE_DSP_CFG, SEC_TYPE_DSP_FW,
             SEC_TYPE_HDR_DSP_CFG, SEC_TYPE_HDR_DSP_FW, SEC_TYPE_MULTIPLE_BIN}

HDR_FMT = '<I24s16s4sIIIII'   # sizeof = 76
HDR_SIZE = struct.calcsize(HDR_FMT)
DDE_FMT = '<I16sHHHHIIII5I'   # sizeof = 64
DDE_SIZE = struct.calcsize(DDE_FMT)
HDR_OFFSET = 0x50
# aw bin sub-header (aw_dev_parse_reg_bin_with_hdr path)
BIN_HDR_SIZE = 60
BIN_HEADER_VERSION_V1 = 0x01000000
BIN_DATA_TYPE_REGISTER = 0
BIN_DATA_VERSION_V1 = 1

# Valid AW88461 register window (aw88461.c aw88461_load_profile validation)
AW88461_REG_RANGES = [(3, 0x1f), (0x30, 0x38), (0x3a, 0x3f), (0x50, 0x6d)]


def crc8_lsb(data, poly=0x8C):
    """crc8 identical to kernel crc8_populate_lsb(polynomial) + crc8(table, data, len, 0)."""
    table = [0] * 256
    t = 1
    i = 128
    while i:
        t = (t >> 1) ^ (poly if t & 1 else 0)
        for j in range(0, 256, 2 * i):
            table[i + j] = table[j] ^ t
        i >>= 1
    crc = 0
    for b in data:
        crc = table[crc ^ b]
    return crc


def aw_bin_checksum(section):
    """Byte-sum check of an aw bin: sum(section[4:]) must equal u32 at section[0]."""
    stored = struct.unpack_from('<I', section, 0)[0]
    return sum(section[4:]) & 0xFFFFFFFF == stored, stored


def parse_acf(blob):
    if len(blob) < HDR_SIZE:
        raise ValueError(f'file too small for aw_cfg_hdr: {len(blob)}')
    hdr = dict(zip(
        ('id', 'project', 'custom', 'version', 'author_id', 'ddt_size',
         'ddt_num', 'hdr_offset', 'hdr_version'),
        struct.unpack_from(HDR_FMT, blob, 0)))
    hdr['project'] = hdr['project'].rstrip(b'\0').decode()
    hdr['custom'] = hdr['custom'].rstrip(b'\0').decode()
    hdr['id_ok'] = hdr['id'] == ACF_FILE_ID
    if hdr['hdr_version'] != HDR_VERSION_V2:
        raise ValueError(f'unsupported hdr_version {hdr["hdr_version"]:#x} '
                         '(only AW88395_CFG_HDR_VER/V2 handled)')
    base = hdr['hdr_offset']
    ddt_len = hdr['ddt_num'] * DDE_SIZE
    if base + ddt_len > len(blob):
        raise ValueError('ddt overflows file')
    sections = []
    act = base + hdr['ddt_size']
    for i in range(hdr['ddt_num']):
        (typ, dev, idx, bus, addr, prof, dtype, dsz, doff, dcrc,
         *_) = struct.unpack_from(DDE_FMT, blob, base + i * DDE_SIZE)
        sec = blob[doff:doff + dsz]
        crc_ok = crc8_lsb(sec) == dcrc
        info = {
            'index': i, 'type': typ, 'dev_name': dev.rstrip(b'\0').decode(),
            'dev_index': idx, 'dev_bus': f'{bus:#x}', 'dev_addr': f'{addr:#x}',
            'dev_profile': prof, 'data_type': dtype, 'data_size': dsz,
            'data_offset': doff, 'data_crc': dcrc, 'crc_ok': crc_ok,
        }
        # ACF_SEC_TYPE_HDR_REG -> inner aw bin
        if dtype == SEC_TYPE_HDR_REG:
            chk_ok, chk = aw_bin_checksum(sec)
            bin_hver, bin_dtype, bin_dver, bin_dlen = struct.unpack_from('<IIII', sec, 4)
            regnum = struct.unpack_from('<I', sec, BIN_HDR_SIZE)[0]
            pairs = []
            bad_addr = 0
            for k in range(0, bin_dlen - 4, 4):
                a, v = struct.unpack_from('<HH', sec, BIN_HDR_SIZE + 4 + k)
                if a == 0xFF and v == 0:
                    continue  # PID 2308 sentinel (aw88461.c)
                if not any(lo <= a <= hi for lo, hi in AW88461_REG_RANGES):
                    bad_addr += 1
                pairs.append((a, v))
            info.update({
                'bin_checksum': chk, 'bin_checksum_ok': chk_ok,
                'bin_header_version': bin_hver, 'bin_data_type': bin_dtype,
                'bin_data_ver': bin_dver, 'bin_data_len': bin_dlen,
                'reg_num': regnum, 'reg_num_ok': regnum == (bin_dlen - 4) // 4,
                'pairs': pairs, 'pairs_out_of_range': bad_addr,
                'is_pure_reg_pairs': True,
            })
        sections.append(info)
        act += dsz
    hdr['size_sum_ok'] = act == len(blob)
    hdr['size'] = len(blob)
    hdr['sections'] = sections
    return hdr


def emit(blob, class_names):
    """Rebuild the container with only REG and/or DSP-class sections.

    Header fields (id/project/custom/version raw/author_id) are copied verbatim;
    ddt_size/ddt_num/data offsets are recomputed and section placement is compacted
    (ddt immediately followed by sections in original order). data_crc is copied
    unchanged -- sections are byte-identical so crc8 stays valid.
    """
    hdr = parse_acf(blob)
    keep = set()
    for name in class_names:
        keep |= {'reg': REG_TYPES, 'dsp': DSP_TYPES}[name]
    kept = [s for s in hdr['sections'] if s['data_type'] in keep]

    out = bytearray(HDR_OFFSET)
    ddt = bytearray()
    data = bytearray()
    off = HDR_OFFSET + len(kept) * DDE_SIZE
    for s in kept:
        ddt += struct.pack(
            DDE_FMT, s['type'], s['dev_name'].encode(), s['dev_index'],
            int(s['dev_bus'], 16), int(s['dev_addr'], 16), s['dev_profile'],
            s['data_type'], s['data_size'], off, s['data_crc'],
            0, 0, 0, 0, 0)
        data += blob[s['data_offset']:s['data_offset'] + s['data_size']]
        off += s['data_size']
    out += ddt
    out += data
    struct.pack_into(HDR_FMT, out, 0, hdr['id'], hdr['project'].encode(),
                     hdr['custom'].encode(), hdr['version'], hdr['author_id'],
                     len(kept) * DDE_SIZE, len(kept), HDR_OFFSET, HDR_VERSION_V2)
    return bytes(out)


def cmd_parse(path, as_json):
    blob = open(path, 'rb').read()
    hdr = parse_acf(blob)
    report = {
        'file': path, 'size': hdr['size'], 'id': f'{hdr["id"]:#x}',
        'id_ok': hdr['id_ok'], 'project': hdr['project'], 'custom': hdr['custom'],
        'version': hdr['version'].hex(), 'author_id': hdr['author_id'],
        'ddt_size': hdr['ddt_size'], 'ddt_num': hdr['ddt_num'],
        'hdr_offset': f'{hdr["hdr_offset"]:#x}', 'hdr_version': hdr['hdr_version'],
        'size_sum_ok': hdr['size_sum_ok'], 'sha256': __import__('hashlib').sha256(blob).hexdigest(),
        'sections': [], 'reg_pairs': [],
    }
    for s in hdr['sections']:
        entry = {k: v for k, v in s.items() if k != 'pairs'}
        report['sections'].append(entry)
        if 'pairs' in s:
            report['reg_pairs'].append({
                'section': s['index'], 'profile': s['dev_profile'],
                'count': len(s['pairs']),
                'pairs': [f'{a:#06x}={v:#06x}' for a, v in s['pairs']]})
    if as_json:
        print(json.dumps(report, indent=1))
    else:
        sha = report.pop('sha256')
        print(f"file: {path}  size={report['size']}  sha256={sha}")
        print(f"id={report['id']} ok={report['id_ok']}  project={report['project']!r} "
              f"custom={report['custom']!r} version={report['version']} "
              f"author_id={report['author_id']:#x}")
        print(f"hdr_offset={report['hdr_offset']} ddt_size={report['ddt_size']} "
              f"ddt_num={report['ddt_num']} hdr_version={report['hdr_version']} "
              f"size_sum_ok={report['size_sum_ok']}")
    pairs_by_sec = {r['section']: r for r in report['reg_pairs']}
    for s in report['sections']:
            line = (f"  #{s['index']} type={s['type']} dev={s['dev_name']!r} "
                    f"idx={s['dev_index']} bus={s['dev_bus']} addr={s['dev_addr']} "
                    f"profile={s['dev_profile']} data_type={s['data_type']} "
                    f"size={s['data_size']} off={s['data_offset']:#x} "
                    f"crc8={s['data_crc']:#04x} crc_ok={s['crc_ok']}")
            if 'bin_checksum_ok' in s:
                line += (f" | bin chk={s['bin_checksum']:#x} chk_ok={s['bin_checksum_ok']} "
                         f"hver={s['bin_header_version']:#x} dtype={s['bin_data_type']} "
                         f"dver={s['bin_data_ver']} len={s['bin_data_len']} "
                         f"reg_num={s['reg_num']} ok={s['reg_num_ok']} "
                         f"pairs={pairs_by_sec[s['index']]['count']} "
                         f"bad_addr={s['pairs_out_of_range']}")
            print(line)


def cmd_emit(path, sections, out):
    blob = open(path, 'rb').read()
    data = emit(blob, sections)
    with open(out, 'wb') as f:
        f.write(data)
    print(f'wrote {out} ({len(data)} B) from {path}, sections={sections}')


def cmd_verify(path):
    blob = open(path, 'rb').read()
    rebuilt = emit(blob, ['reg'])
    if rebuilt == blob:
        print('PASS: emit(reg) round-trip is byte-identical to source '
              f'({len(blob)} B)')
        return 0
    print(f'FAIL: round-trip differs (src {len(blob)} B vs rebuilt {len(rebuilt)} B)')
    return 1


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    sub = ap.add_subparsers(dest='cmd', required=True)
    p = sub.add_parser('parse')
    p.add_argument('file')
    p.add_argument('--json', action='store_true')
    p = sub.add_parser('emit')
    p.add_argument('file')
    p.add_argument('--sections', default='reg',
                   help='comma list of section classes to keep: reg,dsp')
    p.add_argument('-o', '--out', required=True)
    sub.add_parser('verify').add_argument('file')
    a = ap.parse_args()
    if a.cmd == 'parse':
        cmd_parse(a.file, a.json)
    elif a.cmd == 'emit':
        names = [x.strip() for x in a.sections.split(',') if x.strip()]
        bad = set(names) - {'reg', 'dsp'}
        if bad:
            sys.exit(f'unknown section class(es): {sorted(bad)}')
        cmd_emit(a.file, names, a.out)
    else:
        sys.exit(cmd_verify(a.file))


if __name__ == '__main__':
    main()
