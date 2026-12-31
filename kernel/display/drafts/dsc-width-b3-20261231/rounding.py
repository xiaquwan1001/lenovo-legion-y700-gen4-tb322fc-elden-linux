#!/usr/bin/env python3
"""RGB DSC arithmetic only; not a kernel, clock or hardware test."""
from fractions import Fraction
from itertools import product
from math import ceil


def up(n, d):
    return (n + d - 1) // d


def video(full, links, slices, sw, bpp16, bpc, wide, ready=True):
    # Symmetric links; one descriptor per host. No native 4:2:x.
    width = full // links
    chunk = up(sw * bpp16, 8 * 16) if ready else 0
    size = slices * chunk
    depth = 3 * bpc
    nominal = width * (bpp16 >> 4)
    old = up(nominal, depth)
    daily = up(size * 8, depth)
    use_bytes = size and slices * sw == width and (wide or bpc == 8)
    draft = up(size * 8 if use_bytes else nominal, depth)
    # Synthetic fractional input shows the math, not a successful setup.
    host = up(size * 8, depth if wide else 24) if ready and not bpp16 % 16 else None
    return old, daily, draft, host


def main():
    # name, (full width, hosts, slices per host, slice width, Q4 bpp,
    #        bpc, widebus[, ready]), expected (base, daily, draft, DSI)
    examples = [
        ('nt36536', (1904, 2, 2, 476, 128, 10, True), (254, 254, 254, 254)),
        ('nt36532', (3000, 2, 2, 750, 128, 8, True), (500, 500, 500, 500)),
        ('single', (1080, 1, 2, 540, 128, 8, False), (360, 360, 360, 360)),
        ('pad-single', (924, 1, 2, 462, 160, 8, False), (385, 386, 386, 386)),
        ('pad-bonded', (1848, 2, 2, 462, 160, 10, True), (308, 309, 309, 309)),
        ('pad-12bpc', (932, 1, 2, 466, 160, 12, True), (259, 260, 260, 260)),
        ('no-wide-10', (1904, 2, 2, 476, 128, 10, False), (254, 254, 254, 318)),
        ('count-full', (1904, 2, 4, 476, 128, 10, True), (254, 508, 254, 508)),
        ('empty', (1080, 1, 2, 540, 128, 8, True, False), (360, 0, 360, None)),
        ('8.5-reject', (1080, 1, 2, 540, 136, 8, True), (360, 383, 383, None)),
    ]
    print('case          base daily draft DSI-video')
    for name, inputs, expected in examples:
        actual = video(*inputs)
        if actual != expected:
            raise ValueError((name, actual, expected))
        print(f'{name:13}', *actual)

    # Widebus command transfer and data-valid width are not video timing.
    if (up(952 * 8, 48), up(952, 6), up(952 * 8, 30)) != (159, 159, 254):
        raise ValueError('widebus')
    if (2 * up(950 * 8, 30), up(1900 * 8, 30)) != (508, 507):
        raise ValueError('split before rounding')

    # Independent exact-rational oracle for supported denominator cases.
    total = changed = 0
    for links, n, sw, bpp, bpc, wide in product(
            (1, 2), (1, 2, 4), range(456, 557), (8, 10, 12, 15),
            (8, 10, 12), (False, True)):
        if not wide and bpc != 8:
            continue
        args = (links * n * sw, links, n, sw, 16 * bpp, bpc, wide)
        old, _, draft, host = video(*args)
        bits = 8 * n * ceil(Fraction(sw * bpp, 8))
        target = ceil(Fraction(bits, 3 * bpc))
        if not old <= draft == host == target:
            raise ValueError((args, old, draft, host, target))
        total += 1
        changed += old != draft
    print(f'{len(examples)} examples; {total} synthetic cases; {changed} changed')


if __name__ == '__main__':
    main()
