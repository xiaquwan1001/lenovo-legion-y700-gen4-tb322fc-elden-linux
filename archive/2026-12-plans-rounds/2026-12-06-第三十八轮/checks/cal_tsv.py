#!/usr/bin/env python3
"""门禁辅助：CALENDAR.tsv 结构校验（列数 6 / 文件存在 / 日期形态 / rc 列）。"""
import os, sys

bad = n = 0
for i, line in enumerate(open(sys.argv[1], encoding='utf-8'), 1):
    line = line.rstrip('\n')
    if not line.strip() or line.lstrip().startswith('#'):
        continue
    f = line.split('\t')
    n += 1
    if len(f) != 6:
        print("第 %d 行列数 %d≠6：%s" % (i, len(f), line[:80])); bad += 1; continue
    p, day, rc = f[0], f[1], f[5]
    if not os.path.exists(p):
        print("第 %d 行文件不存在：%s" % (i, p)); bad += 1
    if len(day) != 10 or day[4] != '-':
        print("第 %d 行日期形态不对：%s" % (i, day)); bad += 1
    if rc.strip() != '0':
        print("第 %d 行 rc≠0：%s" % (i, rc)); bad += 1
print("行数=%d 问题=%d" % (n, bad))
sys.exit(1 if bad else 0)
