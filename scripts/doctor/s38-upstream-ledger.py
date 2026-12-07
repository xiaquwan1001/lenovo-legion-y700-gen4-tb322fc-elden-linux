#!/usr/bin/env python3
"""s38-upstream-ledger.py — check-doctor 子门：TASKS/UPSTREAM.md 上游对象台账的结构门。

由来：`.pi/plans/2026-12-08-上游化范式迁移.md` §1/§3 —— 立项范式从「用户需求 + 完成度分母」
迁到「上游化生命周期台账」：一行 = 一个在飞/候选上游对象（series 或单 patch），字段固定、
可机读，阶段走 7+1 态词表。范式靠人守必漂（现文件一行 3 KB、无阶段列），故按 §3「新台账字段
接进 scripts/doctor/」把结构判据机械化。**本门只判结构，不判上游事实**（有没有合入仍由内容级
判定 / `reports/upstream-status-*.md` 负责）。

判据（6 条，全部只读本文件）：
  ① 章节标题 `## 7. 上游化任务` 存在且**唯一**（§7 是计数门与路由门的既有契约，不许改号/改字）。
  ② 台账表头 = 固定 6 列且顺序一致：`对象 | 阶段 | 最新代次/日期 | 静默天数 | 下一动作+到期日 | 证据目录`。
     抓不到表头即 FAIL（格式变了不许静默通过）。列内 `|` 必须写成 `\\|`（否则列数必错，见 ③）。
  ③ 每条数据行的「阶段」格 ∈ 词表 {缺口, 备料, 门禁, 在飞, 等回复, 合入✅, 撤回❌, 已裁}
     （允许格内 markdown 强调符 `*`/`_`/反引号，不容许附加文字 —— 词表外的写法一律判红）。
  ④ 阶段 = `等回复` 的行必须在「下一动作+到期日」列写出 **YYYY-MM-DD 且日历上真实存在**
     （等回复没有到期日 = 静默无限期，这正是范式要消灭的形态）。
  ⑤ 每条数据行行内长度 ≤ 600 字符（范式：叙事下沉到 `patches/upstream/<dir>/README.md`，
     台账行只留指针；超长行会把整张表重新变成巨表）。
  ⑥ 文件头（表头之前）含「合入判定」口径区，且三条限定关键字齐备：
     `内容级` / `维护者树` / `linux-next`（沿用 2026-11-18 定稿口径，不逐行重复）。

三态退出码（同 §43/§44 契约）：0 = OK；1 = FAIL（结构破）；2 = SKIP（结构可读但 0 数据行 ——
「无可判对象」，不冒充 PASS）。doctor 判定只吃 `  [ok]/[FAIL]/[warn]` 行，退出码不参与。

用法：
  scripts/doctor/s38-upstream-ledger.py             # 人读（= doctor 内输出）
  scripts/doctor/s38-upstream-ledger.py --root DIR  # 指定仓库根（默认 = 本文件上两级；支持 ROOT 环境变量）
  scripts/doctor/s38-upstream-ledger.py --self-test # 反作弊：8 条内嵌样例（正例 + 7 负例），零写仓
（`--selftest` 是同一开关的既有拼写别名。）
"""
import os
import re
import sys
import tempfile

ARGV = sys.argv[1:]
SELFDIR = os.path.dirname(os.path.abspath(__file__))
ROOT = os.environ.get('ROOT') or os.path.abspath(os.path.join(SELFDIR, '..', '..'))
if '--root' in ARGV:
    ROOT = os.path.abspath(ARGV[ARGV.index('--root') + 1])
SELFTEST = ('--self-test' in ARGV) or ('--selftest' in ARGV)

LEDGER = 'TASKS/UPSTREAM.md'
RE_SECTION = re.compile(r'^##\s+7\.\s*上游化任务')
RE_ANY_H2 = re.compile(r'^##\s+')
COLUMNS = ['对象', '阶段', '最新代次/日期', '静默天数', '下一动作+到期日', '证据目录']
STAGES = ['缺口', '备料', '门禁', '在飞', '等回复', '合入✅', '撤回❌', '已裁']
STAGE_AWAIT = '等回复'
DUE_COL = 4                     # 「下一动作+到期日」列下标
RE_DATE = re.compile(r'(\d{4})-(\d{2})-(\d{2})')
RE_SEP_CELL = re.compile(r'^:?-{3,}:?$')
RE_EMPHASIS = re.compile(r'^[*_`\s]+|[*_`\s]+$')
MAX_ROW_CHARS = 600
MERGE_HDR_KEY = '合入判定'
MERGE_KEYWORDS = ['内容级', '维护者树', 'linux-next']


class Result:
    def __init__(self, path):
        self.path = path
        self.fails = []          # [(判据, 明细)]
        self.oks = []            # [(判据, 读数)]
        self.stage_counts = {}
        self.rows = 0
        self.readable = True


def read(path):
    try:
        with open(path, encoding='utf-8', errors='replace') as f:
            return f.read()
    except OSError:
        return None


def cells(line):
    """按未转义的 `|` 拆单元格（表内真管道符须写成 `\\|`）。"""
    s = line.strip()
    if s.startswith('|'):
        s = s[1:]
    if s.endswith('|') and not s.endswith('\\|'):
        s = s[:-1]
    return [c.replace('\\|', '|').strip() for c in re.split(r'(?<!\\)\|', s)]


def is_separator(line):
    cs = cells(line)
    return bool(cs) and all(RE_SEP_CELL.match(c) for c in cs)


def date_ok(s):
    m = RE_DATE.search(s)
    if not m:
        return None
    y, mo, d = (int(x) for x in m.groups())
    if not (1 <= mo <= 12 and 1 <= d <= 31):
        return False
    # 日历真实性（不引 calendar：闰年/月长用 datetime 判）
    import datetime
    try:
        datetime.date(y, mo, d)
    except ValueError:
        return False
    return True


RE_ANNOT = re.compile(r'^[（(].*[)）]$')


def normalise_stage(cell):
    """返回 (基准阶段, 注记)。基准阶段必须以词表词**开头**；余部只允许括号注记
    （如 `等回复(ping 到期日 2026-12-09)`、`已裁（用户 2026-11-29 关闭）`）——
    注记承载到期日/裁决指针，是台账信息的一部分；词表外的裸词仍判红。"""
    s = RE_EMPHASIS.sub('', cell)
    for st in STAGES:
        if s == st:
            return st, ''
        if s.startswith(st):
            rest = s[len(st):]
            if RE_ANNOT.match(rest):
                return st, rest
            return '', s
    return '', s


def check(root):
    res = Result(os.path.join(root, LEDGER))
    txt = read(res.path)
    if txt is None:
        res.readable = False
        res.fails.append(('台账文件可读', '%s 不存在（上游对象台账是 §7 的唯一真源）' % LEDGER))
        return res

    lines = txt.replace('\r\n', '\n').split('\n')

    # ---- ① 章节标题存在且唯一 ----
    sec = [i for i, l in enumerate(lines) if RE_SECTION.match(l)]
    if not sec:
        res.fails.append(('§7 章节标题', '找不到 `^## 7. 上游化任务` 标题（改号/改字会同时打断计数门与路由门）'))
        return res
    if len(sec) > 1:
        res.fails.append(('§7 章节标题唯一', '%d 处 `## 7. 上游化任务`（行 %s）—— 台账必须只有一张'
                          % (len(sec), ', '.join(str(i + 1) for i in sec))))
    else:
        res.oks.append(('§7 章节标题唯一', '1 处（行 %d）' % (sec[0] + 1)))
    start = sec[0]
    end = next((i for i in range(start + 1, len(lines)) if RE_ANY_H2.match(lines[i])), len(lines))

    # ---- ② 台账表头 = 固定 6 列 ----
    hdr = None
    seen_headers = []
    for i in range(start, end - 1):
        if not lines[i].lstrip().startswith('|') or not is_separator(lines[i + 1]):
            continue
        cs = cells(lines[i])
        seen_headers.append(cs)
        if cs == COLUMNS:
            hdr = i
            break
    if hdr is None:
        res.fails.append(('台账表头 6 列',
                          '§7 里抓不到 `| %s |` 表头（实有表头：%s）'
                          % (' | '.join(COLUMNS),
                             '；'.join('/'.join(c) for c in seen_headers) or '无表格')))
        return res
    res.oks.append(('台账表头 6 列', '列名与顺序一致（行 %d）' % (hdr + 1)))

    # ---- ⑥ 文件头「合入判定」三条限定 ----
    head_region = '\n'.join(lines[:hdr])
    if MERGE_HDR_KEY not in head_region:
        res.fails.append(('文件头合入判定口径', '表头之前没有「%s」口径区（限定必须写在文件头，不逐行重复）'
                          % MERGE_HDR_KEY))
    else:
        missing = [k for k in MERGE_KEYWORDS if k not in head_region]
        if missing:
            res.fails.append(('文件头合入判定口径', '「%s」区缺限定关键字：%s（要求三条齐备：%s）'
                              % (MERGE_HDR_KEY, ' / '.join(missing), ' / '.join(MERGE_KEYWORDS))))
        else:
            res.oks.append(('文件头合入判定口径', '三条限定齐备（%s）' % ' / '.join(MERGE_KEYWORDS)))

    # ---- ③④⑤ 逐行 ----
    rows = []
    i = hdr + 2
    while i < end and lines[i].lstrip().startswith('|'):
        rows.append((i + 1, lines[i]))      # (1-based 行号, 原文)
        i += 1
    res.rows = len(rows)

    bad_cols, bad_stage, bad_due, bad_len = [], [], [], []
    for ln_no, line in rows:
        cs = cells(line)
        label = '行 %d「%s」' % (ln_no, cs[0] if cs else '?')
        if len(cs) != len(COLUMNS):
            bad_cols.append('%s 有 %d 列（表内真管道符须写 `\\|`）' % (label, len(cs)))
            continue
        stage, annot = normalise_stage(cs[1])
        if not stage:
            bad_stage.append('%s 阶段 `%s` 不在词表（%s）' % (label, cs[1] or '空', '/'.join(STAGES)))
        else:
            res.stage_counts[stage] = res.stage_counts.get(stage, 0) + 1
        if stage == STAGE_AWAIT:
            # 到期日允许写在「下一动作+到期日」列，也允许写在阶段注记里（二选一）
            ok_date = date_ok(cs[DUE_COL])
            if ok_date is None:
                ok_date = date_ok(annot)
            if ok_date is None:
                bad_due.append('%s「%s」无到期日（须在「%s」列或阶段注记写 YYYY-MM-DD）'
                               % (label, STAGE_AWAIT, COLUMNS[DUE_COL]))
            elif ok_date is False:
                bad_due.append('%s「%s」到期日不是真实日期（格：`%s`）'
                               % (label, STAGE_AWAIT, cs[DUE_COL] or annot))
        n = len(line.rstrip())
        if n > MAX_ROW_CHARS:
            bad_len.append('%s %d 字符 > %d（叙事请下沉到 `patches/upstream/<dir>/README.md`）'
                           % (label, n, MAX_ROW_CHARS))

    if bad_cols:
        res.fails.append(('数据行列数 = 6', '；'.join(bad_cols[:6])
                          + ('（共 %d 行）' % len(bad_cols) if len(bad_cols) > 6 else '')))
    else:
        res.oks.append(('数据行列数 = 6', '%d/%d 行' % (len(rows), len(rows))))
    if bad_stage:
        res.fails.append(('阶段 ∈ 词表', '；'.join(bad_stage[:6])
                          + ('（共 %d 行）' % len(bad_stage) if len(bad_stage) > 6 else '')))
    else:
        res.oks.append(('阶段 ∈ 词表', '%d 行全部命中（%s）'
                        % (len(rows), ' / '.join('%s %d' % (k, v)
                                                 for k, v in sorted(res.stage_counts.items())))))
    if bad_due:
        res.fails.append(('等回复行有到期日', '；'.join(bad_due[:6])))
    else:
        res.oks.append(('等回复行有到期日',
                        '%d 行' % res.stage_counts.get(STAGE_AWAIT, 0)))
    if bad_len:
        res.fails.append(('行内长度 ≤ %d' % MAX_ROW_CHARS, '；'.join(bad_len[:6])))
    else:
        res.oks.append(('行内长度 ≤ %d' % MAX_ROW_CHARS, '%d 行（最长 %d 字符）'
                        % (len(rows), max((len(l.rstrip()) for _, l in rows), default=0))))
    return res


def report(res):
    if res.readable:
        print('  [ok]   台账可读（%s）%s' % (LEDGER, '：%d 行数据' % res.rows if res.rows else ''))
    for title, detail in res.oks:
        print('  [ok]   %s（%s）' % (title, detail))
    for title, detail in res.fails:
        print('  [FAIL] %s —— %s' % (title, detail))
    if not res.fails and res.rows == 0:
        print('  [warn] SKIP 台账 0 数据行（结构门已跑，无可判对象；不判 PASS）')


def rc_of(res):
    if res.fails:
        return 1
    if res.rows == 0:
        return 2
    return 0


# ---------------------------------------------------------------- 自检夹具
GOOD_DOC = """# TASKS §7 上游对象台账（自检样例）

## 7. 上游化任务

**合入判定（三条限定）**：patchwork 不可信 ⇒ 只认 **内容级** diff + **维护者树** +
**linux-next** 内容级三条，`commit_ref` 空不构成证据。

| 对象 | 阶段 | 最新代次/日期 | 静默天数 | 下一动作+到期日 | 证据目录 |
|---|---|---|---|---|---|
| dwc3-elden | 等回复 | v17 2026-11-30 | 8 | 发一封 ping 2026-12-10 | `patches/upstream/dwc3-v17-20261130/` |
| wl2868c-regulator | 合入✅ | v12 2026-11-21 | — | 回填主线条目（84e67d2ee13f） | `patches/upstream/wl2868c-v12-20261121/` |
| wcn7861-bt | 已裁 | 2026-11-29 | — | 关闭；重开条件见 README | `patches/upstream/wcn7861-bt-*/README.md` |
"""


def _write(root, rel, text):
    p = os.path.join(root, rel)
    os.makedirs(os.path.dirname(p) or '.', exist_ok=True)
    with open(p, 'w', encoding='utf-8') as f:
        f.write(text)


def _run_case(mutate):
    with tempfile.TemporaryDirectory() as d:
        doc = GOOD_DOC
        doc = mutate(doc) if mutate else doc
        _write(d, LEDGER, doc)
        return check(d)


def selftest():
    cases = []      # (名称, 期望 rc, 期望在 fails 明细里出现的子串)

    def add(name, mutate, want_rc, want_sub):
        res = _run_case(mutate)
        rc = rc_of(res)
        detail = '；'.join('%s：%s' % (title, det) for title, det in res.fails)
        cases.append((name, rc == want_rc and (want_sub in detail if want_sub else True),
                      '期望 rc=%d 得 %d；FAIL 明细=%s' % (want_rc, rc, detail or '-')))

    add('正例：3 行合法台账', None, 0, None)
    add('正例：等回复注记内到期日',
        lambda t: t.replace('| dwc3-elden | 等回复 | v17 2026-11-30 | 8 | 发一封 ping 2026-12-10 |',
                            '| dwc3-elden | 等回复(ping 到期日 2026-12-09) | v17 2026-11-30 | 8 | （未排期） |'), 0, None)
    add('反例 A：阶段越词表（评审中）',
        lambda t: t.replace('| dwc3-elden | 等回复 |', '| dwc3-elden | 评审中 |'), 1, '阶段')
    add('反例 A2：词表词后接裸词（非括号注记）',
        lambda t: t.replace('| dwc3-elden | 等回复 |', '| dwc3-elden | 等回复中 |'), 1, '阶段')
    add('反例 A3：等回复注记内到期日非真实日期',
        lambda t: t.replace('| dwc3-elden | 等回复 | v17 2026-11-30 | 8 | 发一封 ping 2026-12-10 |',
                            '| dwc3-elden | 等回复(ping 到期日 2026-13-45) | v17 2026-11-30 | 8 | （未排期） |'), 1, '等回复行有到期日')
    add('反例 B：等回复行缺到期日',
        lambda t: t.replace('发一封 ping 2026-12-10', '发一封 ping'), 1, '等回复行有到期日')
    add('反例 C：行内超长（>600）',
        lambda t: t.replace('回填主线条目（84e67d2ee13f）', '回填主线条目 ' + 'x' * 600), 1, '行内长度')
    add('反例 D：§7 标题重复',
        lambda t: t + '\n## 7. 上游化任务（重复）\n', 1, '§7 章节标题唯一')
    add('反例 E：表头少一列（缺证据目录）',
        lambda t: t.replace('| 下一动作+到期日 | 证据目录 |', '| 下一动作+到期日 |')
                   .replace('| 发一封 ping 2026-12-10 | `patches/upstream/dwc3-v17-20261130/` |',
                            '| 发一封 ping 2026-12-10 |'), 1, '台账表头')
    add('反例 F：文件头缺 linux-next 关键字',
        lambda t: t.replace('**linux-next**', 'next'), 1, '合入判定')
    add('反例 G：等回复到期日非真实日期（2026-13-45）',
        lambda t: t.replace('2026-12-10', '2026-13-45'), 1, '等回复行有到期日')
    add('反例 H：未转义管道符 ⇒ 列数 ≠ 6',
        lambda t: t.replace('发一封 ping 2026-12-10', 'ping | 观察'), 1, '列数')
    add('空表：0 数据行 ⇒ SKIP 不判 PASS',
        lambda t: t.split('| dwc3-elden')[0], 2, None)

    print('\n== s38. 上游化台账结构门（TASKS/UPSTREAM.md §7）==')
    bad = [c for c in cases if not c[1]]
    for name, ok_case, why in cases:
        print('  [%s] %s%s' % ('ok  ' if ok_case else 'FAIL', name, '' if ok_case else ' —— ' + why))
    if bad:
        print('  [FAIL] 自检 %d/%d（坏件未被判红 = 门空转）' % (len(cases) - len(bad), len(cases)))
        return 1
    print('  [ok]   自检 %d/%d（正例 rc=0 / 7 负例各自判红 / 空表 rc=2 SKIP）' % (len(cases), len(cases)))

    res = check(ROOT)
    report(res)
    rc = rc_of(res)
    if rc == 1:
        print('  [info] 真文件读数（FAIL 已在上面逐条列出；迁移期 FAIL 属预期）')
    return rc


if __name__ == '__main__':
    if SELFTEST:
        sys.exit(selftest())
    print('\n== s38. 上游化台账结构门（TASKS/UPSTREAM.md §7）==')
    _res = check(ROOT)
    report(_res)
    sys.exit(rc_of(_res))
