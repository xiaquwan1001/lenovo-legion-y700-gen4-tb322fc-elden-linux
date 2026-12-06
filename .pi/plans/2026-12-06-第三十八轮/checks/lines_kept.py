#!/usr/bin/env python3
"""门禁辅助：多重集行保持校验（基线每一行都必须在 新文件 ∪ 归档 中按出现次数找回）。"""
import collections, sys

base, live, arch = sys.argv[1:4]

def lines(p):
    try:
        with open(p, encoding='utf-8') as f:
            return f.read().splitlines()
    except FileNotFoundError:
        return []

b = collections.Counter(lines(base))
have = collections.Counter(lines(live)) + collections.Counter(lines(arch))
missing = b - have
if missing:
    print("丢失/改写了 %d 行（示例 8 条）：" % sum(missing.values()))
    for ln, cnt in list(missing.items())[:8]:
        print("  x%d | %s" % (cnt, ln[:110]))
    sys.exit(1)
print("行多重集校验通过：基线 %d 行全部在 新§7∪归档 中按次数找回" % sum(b.values()))
