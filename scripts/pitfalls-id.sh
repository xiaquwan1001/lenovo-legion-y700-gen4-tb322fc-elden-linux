#!/bin/sh
# pitfalls-id.sh — PITFALLS 条目号分配器 / 校验器（不写任何文件）。
#
# 2026-12-09 立（手工维护面审计 `~/.pi/agent/reports/manual-upkeep-2026-12-09/y700.md` F7）：
# README 明写「条目编号范围不写死，现查 check-doctor §8」，于是新增一条要先跑一轮 doctor 拿到
# 最大号，再回头去插索引行。本脚本把「下一号」和「号的一致性」变成一条命令。
#
# 用法：
#   scripts/pitfalls-id.sh            # 打印下一个可用号（现存最大号 + 1，含 `NNN. **` 内嵌条目）
#   scripts/pitfalls-id.sh --check    # 只校验：跨文件重复号 = 错（rc=1）；打印历史体例统计
#   scripts/pitfalls-id.sh --root DIR # 指定仓库根（默认 = 本脚本上一级）
#
# 号的定义来源与 `pitfalls-index.py` 同一套解析（标题开头 `## #NNN` / `# NNN ·` / `## 中文序号、`），
# 外加早期专题聚合文件里的 `NNN. **标题**` 内嵌条目 —— 只用于求最大值，不用于建索引。
set -eu

ROOT=$(cd "$(dirname "$0")/.." && pwd)
if [ "${1:-}" = "--root" ]; then
    ROOT=$2
    shift 2
fi

case "${1:-}" in
    "") MODE=next ;;
    --check) MODE=check ;;
    -h|--help) sed -n '3,18p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "pitfalls-id: 未知参数 $1（可用：空 / --check / --root DIR）" >&2; exit 2 ;;
esac

exec python3 - "$ROOT" "$MODE" <<'PY'
import glob
import os
import re
import sys
from collections import defaultdict

root, mode = sys.argv[1], sys.argv[2]
sdir = os.path.join(root, 'PITFALLS', 'sessions')
if not os.path.isdir(sdir):
    sys.stderr.write('pitfalls-id: 缺 %s\n' % os.path.join('PITFALLS', 'sessions'))
    sys.exit(2)

CN = {'一': 1, '二': 2, '三': 3, '四': 4, '五': 5, '六': 6, '七': 7, '八': 8, '九': 9}
HASH = re.compile(r'^#{1,4}\s+(?:PITFALLS\s+)?#(\d{1,3})\b')
SEQ = re.compile(r'^#{1,4}\s*§?\s*(\d{1,3})\s*(?:·|—|–|-|：|:)\s*(.*)$')
CNS = re.compile(r'^#{1,4}\s*§?([一二三四五六七八九十]+)[、\s]')
ITEM = re.compile(r'^(\d{1,3})\.\s+\*\*')
PAREN = re.compile(r'（#[^）]*）|\(#[^)]*\)')


def blank(s, pattern):
    """等长遮蔽：反引号里的 `#NNN` 是引用不是定义（doctor §8d 同口径）。"""
    return re.sub(pattern, lambda m: '_' * len(m.group(0)), s)


def cn2int(s):
    if s == '十':
        return 10
    if '十' in s:
        hi, _, lo = s.partition('十')
        return (CN.get(hi, 1) if hi else 1) * 10 + (CN.get(lo, 0) if lo else 0)
    return CN.get(s, 0)


heads = defaultdict(list)   # 号 -> [文件名]（只收「硬定义」：标题开头的 #NNN / 内嵌 NNN. **）
maxnum = 0
soft_num = 0                # 只进最大号、不参与唯一性：`# NNN — 标题` 这类文件序号式标题
mismatch = 0                # 「标题里的号 ≠ 所在文件名前缀」的定义数（2026-10 起的历史体例，非错误）
silent = []                 # 首标题里没有号的文件（号写在正文小节里，非错误）


def hard_heads(text, prefix):
    """返回 (硬定义号列表, 软号列表)。

    硬定义 = 标题开头 `#NNN` / 中文序号且等于文件名前缀（doctor §8d 认的两种）。
    软号 = `# NNN — 标题` 与 `NNN. **…**` 列表项：只进最大号，不参与唯一性判定。
    """
    hard, soft = [], []
    first = True
    for ln in text.split('\n'):
        if ln.startswith('#'):
            s = blank(blank(ln, r'`[^`]*`'), PAREN.pattern)
            m = HASH.match(s)
            if m:
                hard.append(int(m.group(1)))
            else:
                m = SEQ.match(s)
                if m:
                    # `# 100 — …` 这类「文件序号式」标题：doctor §8d 不把它当定义（它不认数字列），
                    # 历史上有整批文件的首标题沿用别人的号（`285-….md` 首标题写 #100）⇒ 只用于求最大值。
                    soft.append(int(m.group(1)))
                elif first and prefix:
                    m = CNS.match(s)
                    if m and cn2int(m.group(1)) == prefix:
                        hard.append(prefix)
            if first and not (hard or soft):
                first = False
        m = ITEM.match(blank(ln, r'`[^`]*`'))
        if m:
            # `NNN. **…**` 是早期专题聚合文件的条目体例，但同一种写法也被当成文件内小节序号
            # 重新从 1 编号（`01-….md` 与 `02-….md` 都有 `2. **…**`）⇒ 只用于求最大值。
            soft.append(int(m.group(1)))
    return hard, soft


for path in sorted(glob.glob(os.path.join(sdir, '*.md'))):
    base = os.path.basename(path)
    if base == 'README.md':
        continue
    m = re.match(r'^(\d+)-', base)
    prefix = int(m.group(1)) if m else 0
    text = open(path, encoding='utf-8', errors='replace').read()
    hard, soft = hard_heads(text, prefix)
    if not hard and not soft:
        silent.append(base)
    for num in hard:
        if base not in heads[num]:      # 同一文件内多处出现不算撞车（一节讲一组号是常态）
            heads[num].append(base)
        maxnum = max(maxnum, num)
        if prefix and num != prefix:
            mismatch += 1
    for num in soft:
        soft_num += 1
        maxnum = max(maxnum, num)

if mode == 'next':
    print(maxnum + 1)
    sys.exit(0)

dups = {n: f for n, f in heads.items() if len(f) > 1}
bad = 0
if dups:
    bad = 1
    print('pitfalls-id: FAIL —— %d 个号被多个文件定义（号必须全局唯一）' % len(dups))
    for n in sorted(dups)[:5]:
        print('  #%d: %s' % (n, ' | '.join(dups[n])))
if silent:
    print('pitfalls-id: 提示 —— %d 个文件的首标题没有条目号（历史体例：号写在正文小节里，非错误）'
          % len(silent))
if bad:
    sys.exit(1)
print('pitfalls-id: OK —— %d 个号 / %d 个文件；最大 #%d，下一号 %d'
      % (len(heads), len(heads) and len({f for v in heads.values() for f in v}), maxnum, maxnum + 1))
if mismatch:
    print('pitfalls-id: 提示 —— %d 条定义的标题号 ≠ 所在文件名前缀（2026-10 起的历史体例：'
          '号以正文标题为准、文件名只是流水号，非错误）' % mismatch)
PY
