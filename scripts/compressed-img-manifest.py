#!/usr/bin/env python3
"""compressed-img-manifest.py — 压缩态官方包的「还原可信性」判据（§18 委托件）。

为什么需要
----------
2026-12-08 仓库重整批次 4 lane B2 把 `backup/official-rom-15.10.259/*.img` 逐件 `zstd -19`
压缩（校验 = 解压回读 sha256 与原件一致才删原件），净省 ~10 GB。代价：§18 的
`rawprogram-preflight.py` 几何检查必须带 `--allow-missing`（镜像不在盘上，尺寸/跨度判不了）。
**降级必须可判**：缺件只有在「有压缩件 + 台账里记了原件 sha256 且校验通过」时才算可接受，
否则压缩就等于悄悄把几何门关掉。

判据（三态）
------------
A1 每个 `*.img.zst` 在台账 `COMPRESS-MANIFEST.tsv` 里恰好一条对应行（第一列 = 原件名）。
A2 该行含一个「校验通过」标记（任一列 `pass` / `ok` / `一致` / `OK`，大小写不敏感）。
A3 该行含原件 sha256（64 位十六进制）；缺失 ⇒ 无法证明还原件与原件同字节。

退出码：0 全过 / 1 有未验证件（逐条打印）/ 2 用法错。

--selftest 内置 4 条夹具：正例绿、删行必红、校验列改坏必红、sha 缺失必红。
"""
import argparse
import glob
import os
import re
import sys
import tempfile

SHA = re.compile(r'\b[0-9a-f]{64}\b')
PASS = re.compile(r'pass|ok|一致', re.I)


def rows(manifest):
    out = []
    if not os.path.exists(manifest):
        return out
    with open(manifest, encoding='utf-8', errors='replace') as fh:
        for i, ln in enumerate(fh, 1):
            ln = ln.rstrip('\n')
            if not ln.strip() or ln.startswith('#'):
                continue
            cols = ln.split('\t')
            if i == 1 and ('原文件' in ln or 'file' in ln.lower()):
                continue
            out.append((i, cols))
    return out


def check(pkg):
    manifest = os.path.join(pkg, 'COMPRESS-MANIFEST.tsv')
    zsts = sorted(glob.glob(os.path.join(pkg, '*.img.zst')))
    rs = rows(manifest)
    bad = []
    if zsts and not rs:
        return [f'台账缺失或为空：{manifest}（存在 {len(zsts)} 个 .img.zst）']
    for z in zsts:
        name = os.path.basename(z)[:-4]  # strip .zst
        hit = [c for _, c in rs if c and c[0] == name]
        if len(hit) != 1:
            bad.append(f'{name}: 台账命中 {len(hit)} 行（期望 1）')
            continue
        cols = hit[0]
        if not any(PASS.search(c) for c in cols[1:]):
            bad.append(f'{name}: 台账无「校验通过」标记')
        if not any(SHA.fullmatch(m) for c in cols for m in SHA.findall(c)):
            bad.append(f'{name}: 台账无 64 位 sha256（无法证明还原件与原件同字节）')
    return bad


def selftest():
    ok = True
    h = 'a' * 64
    with tempfile.TemporaryDirectory() as d:
        open(os.path.join(d, 'x.img.zst'), 'wb').write(b'z')
        man = os.path.join(d, 'COMPRESS-MANIFEST.tsv')

        def write(body):
            open(man, 'w', encoding='utf-8').write(body)

        write(f'原文件\t字节\tsha256\t压缩后\t校验\t还原\nx.img\t100\t{h}\t50\tpass\tzstd -d\n')
        if check(d):
            ok = False
            print('FAIL: 正例被判红', check(d))
        write('原文件\t字节\tsha256\t压缩后\t校验\t还原\n')
        if not check(d):
            ok = False
            print('FAIL: 删行后仍绿（空转）')
        write(f'原文件\t字节\tsha256\t压缩后\t校验\t还原\nx.img\t100\t{h}\t50\tFAIL\tzstd -d\n')
        if not check(d):
            ok = False
            print('FAIL: 校验列改坏后仍绿')
        write('原文件\t字节\tsha256\t压缩后\t校验\t还原\nx.img\t100\t(none)\t50\tpass\tzstd -d\n')
        if not check(d):
            ok = False
            print('FAIL: sha 缺失后仍绿')
    print(f'SELFTEST {"PASS" if ok else "FAIL"}')
    return 0 if ok else 1


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--pkg', help='官方包目录')
    ap.add_argument('--selftest', action='store_true')
    a = ap.parse_args()
    if a.selftest:
        return selftest()
    if not a.pkg:
        ap.error('需要 --pkg <dir> 或 --selftest')
    if not os.path.isdir(a.pkg):
        print(f'not a dir: {a.pkg}')
        return 2
    bad = check(a.pkg)
    for b in bad:
        print('FAIL ' + b)
    n = len(glob.glob(os.path.join(a.pkg, '*.img.zst')))
    print(f'checked {n} compressed images, {len(bad)} failures')
    return 1 if bad else 0


if __name__ == '__main__':
    sys.exit(main())
