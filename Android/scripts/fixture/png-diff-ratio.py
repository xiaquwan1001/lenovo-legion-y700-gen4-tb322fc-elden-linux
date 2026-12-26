#!/usr/bin/env python3
"""png-diff-ratio.py — 两张同尺寸 PNG 的像素差异比例（纯标准库；screencap -p 产物为 8bit RGB/RGBA）。

用法：png-diff-ratio.py A.png B.png   # stdout: 0.000000 .. 1.000000
无法解码或尺寸不同 → 1.000000（保守判「变了」，避免假绿）；相同 sha 的短路由调用方先做。
"""
import struct
import sys
import zlib


def load(path):
    data = open(path, "rb").read()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise ValueError("not png")
    pos = 8
    idat = b""
    w = h = ct = None
    while pos < len(data):
        ln = struct.unpack(">I", data[pos:pos + 4])[0]
        typ = data[pos + 4:pos + 8]
        chunk = data[pos + 8:pos + 8 + ln]
        pos += 12 + ln
        if typ == b"IHDR":
            w, h, bd, ct, comp, filt, inter = struct.unpack(">IIBBBBB", chunk)
            if bd != 8 or inter != 0 or ct not in (2, 6):
                raise ValueError("unsupported png")
        elif typ == b"IDAT":
            idat += chunk
        elif typ == b"IEND":
            break
    if w is None:
        raise ValueError("no ihdr")
    raw = zlib.decompress(idat)
    bpp = 4 if ct == 6 else 3
    stride = w * bpp
    rows = []
    prev = bytearray(stride)
    p = 0
    for _ in range(h):
        ft = raw[p]
        p += 1
        line = bytearray(raw[p:p + stride])
        p += stride
        if ft == 1:
            for i in range(bpp, stride):
                line[i] = (line[i] + line[i - bpp]) & 0xFF
        elif ft == 2:
            for i in range(stride):
                line[i] = (line[i] + prev[i]) & 0xFF
        elif ft == 3:
            for i in range(stride):
                a = line[i - bpp] if i >= bpp else 0
                line[i] = (line[i] + ((a + prev[i]) >> 1)) & 0xFF
        elif ft == 4:
            for i in range(stride):
                a = line[i - bpp] if i >= bpp else 0
                b = prev[i]
                c = prev[i - bpp] if i >= bpp else 0
                pp = a + b - c
                pa, pb, pc = abs(pp - a), abs(pp - b), abs(pp - c)
                pr = a if (pa <= pb and pa <= pc) else (b if pb <= pc else c)
                line[i] = (line[i] + pr) & 0xFF
        rows.append(bytes(line))
        prev = line
    return w, h, bpp, rows


def main(argv):
    if len(argv) != 3:
        print("usage: png-diff-ratio.py A.png B.png", file=sys.stderr)
        return 2
    try:
        w1, h1, b1, r1 = load(argv[1])
        w2, h2, b2, r2 = load(argv[2])
    except Exception:
        print("1.000000")
        return 0
    if (w1, h1) != (w2, h2):
        print("1.000000")
        return 0
    total = w1 * h1
    diff = 0
    for y in range(h1):
        a, b = r1[y], r2[y]
        if a == b:
            continue
        for x in range(w1):
            if b1 == 4:
                if a[x * 4:x * 4 + 4] != b[x * 4:x * 4 + 4]:
                    diff += 1
            else:
                if a[x * 3:x * 3 + 3] != b[x * 3:x * 3 + 3]:
                    diff += 1
    print("%.6f" % (diff / total if total else 0.0))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
