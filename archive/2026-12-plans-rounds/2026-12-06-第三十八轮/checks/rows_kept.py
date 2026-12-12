#!/usr/bin/env python3
"""门禁辅助：M 台账行 / G-E·N 缺口行必须逐字留在活动文件里。"""
import sys

base = open(sys.argv[1], encoding='utf-8').read().splitlines()
live = set(open(sys.argv[2], encoding='utf-8').read().splitlines())
prefixes = ('| M', '| **M', '| **G-E', '| **N')
rows = [l for l in base if l.startswith(prefixes)]
lost = [l for l in rows if l not in live]
if lost:
    print("台账行被搬走/改写 %d 条：%s" % (len(lost), lost[0][:90]))
    sys.exit(1)
print("台账行 %d 条全部逐字留在活动文件" % len(rows))
