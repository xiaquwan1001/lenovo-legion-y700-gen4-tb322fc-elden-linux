#!/usr/bin/env python3
"""多重集行保持校验：基线每一行都必须在「新 D10.md ∪ 下沉归档件」里按出现次数找回。

用法：python3 checks/lines_kept.py <baseline> <new.md> <archive.md> [<archive2.md> ...]
退出码：0 = 全部行按多重集找回；1 = 有行丢失/次数不足（打印前 10 条）
"""
import collections
import sys


def counts(path):
    c = collections.Counter()
    with open(path, encoding='utf-8') as f:
        for line in f.read().split('\n'):
            c[line] += 1
    return c


def main(argv):
    if len(argv) < 4:
        print('用法：lines_kept.py <baseline> <new.md> <archive.md> [...]', file=sys.stderr)
        return 2
    base = counts(argv[1])
    got = collections.Counter()
    for p in argv[2:]:
        got.update(counts(p))
    missing = []
    for line, n in base.items():
        if got[line] < n:
            missing.append((line, n, got[line]))
    print('baseline lines=%d distinct=%d | union distinct=%d | missing=%d'
          % (sum(base.values()), len(base), len(got), len(missing)))
    for line, n, g in missing[:10]:
        print('  MISSING need=%d got=%d: %r' % (n, g, line[:160]))
    return 0 if not missing else 1


if __name__ == '__main__':
    sys.exit(main(sys.argv))
