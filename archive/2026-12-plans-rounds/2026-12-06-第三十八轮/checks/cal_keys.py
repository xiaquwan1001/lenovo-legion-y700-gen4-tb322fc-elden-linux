#!/usr/bin/env python3
"""门禁辅助：频率键不相交校验（域 / 邮件列表 / 系列族；同一天多稿必须键全不相交）。"""
import collections, sys

def keys(to, cc, series):
    ks = set()
    for a in (to + ',' + cc).split(','):
        a = a.strip()
        if not a:
            continue
        a = a.split('<')[-1].rstrip('>').strip().lower()
        if '@' not in a:
            continue
        ks.add('domain:' + a.split('@')[-1])
        lname = a.split('@')[0]
        if lname.startswith('linux-') or 'lists.' in a or 'vger' in a:
            ks.add('list:' + a)
    if series:
        ks.add('family:' + series)
    return ks

days = collections.defaultdict(list)
for line in open(sys.argv[1], encoding='utf-8'):
    line = line.rstrip('\n')
    if not line.strip() or line.lstrip().startswith('#'):
        continue
    f = line.split('\t')
    if len(f) != 6:
        continue
    days[f[1]].append((f[0].split('/')[-1], keys(f[2], f[3], f[4])))

bad = 0
for d, items in sorted(days.items()):
    if len(items) > 1:
        print("同一天多稿：%s = %s" % (d, [p for p, _ in items]))
    for i in range(len(items)):
        for j in range(i + 1, len(items)):
            inter = items[i][1] & items[j][1]
            if inter:
                print("%s 键冲突：%s × %s → %s" % (d, items[i][0], items[j][0], sorted(inter)[:4]))
                bad += 1
print("天数=%d 冲突=%d" % (len(days), bad))
sys.exit(1 if bad else 0)
