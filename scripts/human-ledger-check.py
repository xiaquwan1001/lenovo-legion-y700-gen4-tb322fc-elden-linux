#!/usr/bin/env python3
"""human-ledger-check.py — 「人工待办」多入口一致性门（判据本体，2026-12-12 r90）。

## 为什么存在
`TASKS/HUMAN.md` 声称是人工项唯一真源，但实测（`reports/human-entries-audit-20261212.md`）：
- 人工项/放行项的写入面 = **8 个物理文件 + 1 个 ledger**（HUMAN / INDEX §0 / NEXT 轮次段 / NEXT §4 /
  UPSTREAM §7 / TASKS-README / GAPS+PROGRESS / ledger.jsonl / CALENDAR.tsv）；
- 编号空间 **3 套**（H 人工门 / B ledger / T 任务）+ **2 处同名不同义**（NEXT §4 的 H1/H2、
  GAPS/PROGRESS 的「q24 h1」）；
- HUMAN.md 内部 **3 种行格式**、**1 处编号复用**（H30/H31/H32 新旧口径）；
- **0 道一致性门**：唯一读 HUMAN.md 的 `no-send-claim-check.py` 只查「文中自述已发 vs SENT/台账」。

于是「已办项留在 §A 当月待办」、「INDEX §0 里的『待你 = Hxx』当做现状」都不会被任何门抓到。

## 三条判据（只读，全部可在纯文本上机检）
A 格式：`§A`/`§B`/`§C` 段内的待办行必须写成 `| **Hnn** |`。其他形态（`| Hnn |` 等）⇒ **FAIL**
  （历史原因：已完成段用 `| Hnn | 日期 |`，两段格式混用会让人把已完成行读成待办）。
B 归档律：`§A`/`§B`/`§C` 段内**表格行**若出现「整项已办」措辞（`✅ **(已发|已提|已完成|已办|已执行|已整|
  已放行|已批)`、`⛔`、`已发全`、`已评估 HOLD`）⇒ **FAIL**（已办项必须搬进 `§D`/「已完成」，不能留在在办段）。
  注意：句中「✅ 2026-12-09 用户裁定 A」这类**部分裁定**不算整项已办 ⇒ 不判红（有专门反例）。
C 跨入口（WARN 级）：`INDEX.md` / `TASKS/NEXT.md` / `TASKS/UPSTREAM.md` / `TASKS/README.md` 里出现
  **现在时**措辞且带 H 编号（`待你`/`上机 =`/`行为 =`/`放行 =`/`等 H`/`需你`/`待放行`），而该编号不在
  `§A/§B/§C` 的在办集合里 ⇒ WARN + 行号（历史轮段允许存在，所以不判红；但必须可见）。
  退化形（防假绿）：整轮 **一个现在时措辞都没扫到** ⇒ 该判据按「未核」warn 报出，不当绿。
  降级口径：该文件若写了一条「口径声明」（含 `口径` 且指向 `TASKS/HUMAN.md`），其历史引用降级为
  `[info]` 计数（条数照打，不静默消失）—— 对应「历史轮段不改写」纪律。

## 三态退出码
0 = A/B 全绿（C 只可能 WARN）；1 = A 或 B 判红；2 = 不可判（HUMAN.md 缺失/不可读/三段都找不到）。

## 用法
  python3 scripts/human-ledger-check.py --check [--root <repo>]
  python3 scripts/human-ledger-check.py --selftest   # 6 条样本（绿含「部分裁定」反例 / 格式漂移红 / 已办未归档红 /
                                                     #   跨入口 WARN / 有口径声明则降级 / 缺件 rc=2）
"""
import os
import re
import sys

ROW_OK = re.compile(r'^\|\s*\*\*(H\d+)\*\*\s*\|')
ROW_ANY = re.compile(r'^\|\s*\*{0,2}(H\d+)\*{0,2}\s*\|')
DONE = re.compile(r'✅\s*\*\*(已发|已提|已完成|已办|已执行|已整|已放行|已批)|⛔|已发全|已评估\s*HOLD')
NOW = re.compile(r'(待你|需你|待放行|上机 =|行为 =|放行 =|等 H\d|待批)')
# 「口径声明」= 该文件显式声明「本文件里的 Hxx 是当日快照，现状只读 TASKS/HUMAN.md」
# 有了它，C 类的历史引用降级为 info 计数（仍打印条数，不静默）；没有就照旧 WARN。
COVENANT = re.compile(r'口径.*(TASKS/HUMAN\.md|HUMAN\.md).*|(TASKS/)?HUMAN\.md.*口径')
SECTIONS = ('A', 'B', 'C')


def split_sections(lines):
    """返回 {'A': [(lineno, text)], 'B': [...], 'C': [...]}：每段 = `## X.` 头到下一个 `## ` 头。"""
    out = {k: [] for k in SECTIONS}
    cur = None
    for i, ln in enumerate(lines, 1):
        m = re.match(r'^##\s+([A-Z])[.、]', ln)
        if m:
            cur = m.group(1) if m.group(1) in SECTIONS else None
            continue
        if ln.startswith('## '):
            cur = None
            continue
        if cur:
            out[cur].append((i, ln))
    return out


def pending_ids(secs):
    ids = set()
    for k in SECTIONS:
        for _, ln in secs[k]:
            m = ROW_OK.match(ln)
            if m:
                ids.add(m.group(1))
    return ids


def check(root, human_rel='TASKS/HUMAN.md', extra_files=('INDEX.md', 'TASKS/NEXT.md',
                                                          'TASKS/UPSTREAM.md', 'TASKS/README.md')):
    """返回 (rc, fails, warns, infos)。纯函数式，selftest 复用。"""
    fails, warns, infos = [], [], []
    hp = os.path.join(root, human_rel)
    if not os.path.isfile(hp):
        return 2, fails, warns, ['不可判：缺 %s' % human_rel]
    try:
        lines = open(hp, encoding='utf-8', errors='replace').read().split('\n')
    except OSError as e:
        return 2, fails, warns, ['不可判：读不到 %s（%s）' % (human_rel, e)]

    secs = split_sections(lines)
    if not any(secs[k] for k in SECTIONS):
        return 2, fails, warns, ['不可判：%s 里找不到 §A/§B/§C 任何一段' % human_rel]

    # ---- A 格式 ----
    for k in SECTIONS:
        for no, ln in secs[k]:
            if not ln.startswith('|'):
                continue
            if re.match(r'^\|\s*#\s*\|', ln) or re.match(r'^\|\s*-+', ln) or re.match(r'^\|\s*#\s*\|', ln):
                continue  # 表头 / 分隔行
            m = ROW_ANY.match(ln)
            if not m:
                continue
            if not ROW_OK.match(ln):
                fails.append('A 格式：%s §%s L%d 待办行不是 `| **%s** |` 形态（会被读成「已完成」行）'
                             % (human_rel, k, no, m.group(1)))
    # ---- B 归档律 ----
    for k in SECTIONS:
        for no, ln in secs[k]:
            if not ln.startswith('|'):
                continue
            m = ROW_ANY.match(ln)
            if not m:
                continue
            hit = DONE.search(ln)
            if hit:
                fails.append('B 归档律：%s §%s L%d `%s` 已带「整项已办」标记（`%s`）却留在在办段 ⇒ 搬进 §D'
                             % (human_rel, k, no, m.group(1), hit.group(0)[:24]))
    # ---- C 跨入口（WARN） ----
    pend = pending_ids(secs)
    infos.append('在办集合 = %d 条（%s）' % (len(pend), ' '.join(sorted(pend, key=lambda x: int(x[1:])))))
    scanned = 0
    for rel in extra_files:
        p = os.path.join(root, rel)
        if not os.path.isfile(p):
            warns.append('C 跨入口：缺 %s（未核，不当绿）' % rel)
            continue
        flines = open(p, encoding='utf-8', errors='replace').read().split('\n')
        has_cov = any(COVENANT.search(x) for x in flines)
        cov_hits = []
        for no, ln in enumerate(flines, 1):
            if not NOW.search(ln):
                continue
            ids = re.findall(r'\bH(\d{1,2})\b', ln)
            if not ids:
                continue
            scanned += 1
            stale = ['H' + n for n in ids if 'H' + n not in pend]
            if stale:
                msg = ('C 跨入口：%s L%d 用现在时措辞提到 `%s`（不在在办集合）⇒ 加口径行或改指针'
                       % (rel, no, '/'.join(sorted(set(stale), key=lambda x: int(x[1:])))))
                if has_cov:
                    cov_hits.append(msg.replace('C 跨入口：', ''))
                else:
                    warns.append(msg)
        if cov_hits:
            infos.append('C 跨入口：%s 已声明口径 ⇒ %d 处历史引用降级为计数（不是缺失判据）：%s'
                         % (rel, len(cov_hits), '；'.join(cov_hits)))
    if scanned == 0:
        warns.append('C 跨入口：**一条现在时措辞都没扫到** ⇒ 本判据未核，不是绿（语料/正则失效？）')

    rc = 1 if fails else 0
    return rc, fails, warns, infos


# --------------------------------------------------------------------------- selftest
FIX_GOOD = """# 需要人做的事

## A. 放行类
| # | 动作 |
|---|---|
| **H4** | 放行某件（在办） |
| **H19** | 放行 v5：✅ 2026-12-09 用户裁定 A = 现案（**部分裁定，不整项已办**） |

## B. 真手指
| **H5** | evtest 验收（在办） |

## C. 需外部回复
| **H10** | 等上游发布 |

## D. 归档
| **H1** | ✅ **已发** |
"""
FIX_FORMAT = FIX_GOOD.replace('| **H5** | evtest 验收（在办） |', '| H5 | evtest 验收（在办） |')
FIX_DONE = FIX_GOOD.replace('| **H5** | evtest 验收（在办） |', '| **H40** | ✅ **已完成**（用户验收通过） |')
FIX_NOIDX = FIX_GOOD  # 与 FIX_GOOD 同内容，但语料里放一条现在时引用


def _write_case(d, human, idx=None, nextmd=None):
    os.makedirs(os.path.join(d, 'TASKS'), exist_ok=True)
    open(os.path.join(d, 'TASKS', 'HUMAN.md'), 'w').write(human)
    if idx is not None:
        open(os.path.join(d, 'INDEX.md'), 'w').write(idx)
    if nextmd is not None:
        open(os.path.join(d, 'TASKS', 'NEXT.md'), 'w').write(nextmd)
    # 其余入口给空文件，免得「缺件未核」噪声盖住被测判据
    for rel in ('TASKS/UPSTREAM.md', 'TASKS/README.md'):
        fp = os.path.join(d, rel)
        os.makedirs(os.path.dirname(fp), exist_ok=True)
        if not os.path.exists(fp):
            open(fp, 'w').write('')
    return d


def selftest():
    import tempfile
    cases = []

    def run(name, expect_rc, human, expect_fail=0, expect_warn_min=0, idx=None, nextmd=None, extra=None):
        with tempfile.TemporaryDirectory() as d:
            _write_case(d, human, idx=idx, nextmd=nextmd or '')
            for rel, txt in (extra or {}).items():
                os.makedirs(os.path.dirname(os.path.join(d, rel)) or d, exist_ok=True)
                open(os.path.join(d, rel), 'w').write(txt)
            rc, f, w, i = check(d)
            ok = (rc == expect_rc and len(f) == expect_fail and len(w) >= expect_warn_min)
            cases.append((name, ok, rc, len(f), len(w)))
            if not ok:
                print('  ✗ %s：期望 rc=%d/fail=%d/warn>=%d，实际 rc=%d/fail=%d/warn=%d'
                      % (name, expect_rc, expect_fail, expect_warn_min, rc, len(f), len(w)))
                for x in f + w:
                    print('      · ' + x)

    # 1 绿：格式对 + 部分裁定反例不判红 + 跨入口提到在办编号
    run('绿样本（含「✅ 部分裁定」反例）', 0, FIX_GOOD,
        idx='> 待你 = H4（在办）\n', expect_warn_min=0)
    # 2 红：§B 待办行格式漂移（`| H5 |`）
    run('红样本（格式漂移）', 1, FIX_FORMAT, expect_fail=1, idx='> 待你 = H4\n')
    # 3 红：§B 已办项没归档（✅ 已完成 留在在办段）
    run('红样本（已办项未归档）', 1, FIX_DONE, expect_fail=1, idx='> 待你 = H4\n')
    # 4 WARN：跨入口现在时引用已归档编号
    run('WARN样本（跨入口过期引用）', 0, FIX_GOOD, idx='> **待你** = H43（phoc#436 关/不关）\n',
        expect_warn_min=1)
    # 5 WARN 降级：同一条过期引用，文件里有「口径声明」⇒ 不报 WARN（只计数），没有就报
    run('WARN降级样本（有口径声明）', 0, FIX_GOOD,
        idx='> **口径（2026-12-12）**：本文件 Hxx 是当日快照，现状只读 `TASKS/HUMAN.md`。\n'
            '> **待你** = H43（phoc#436 关/不关）\n', expect_warn_min=0)
    # 6 SKIP：HUMAN.md 不存在 ⇒ rc=2（不可判，不当绿）
    with tempfile.TemporaryDirectory() as d:
        rc, f, w, i = check(d)
        ok = (rc == 2 and any('不可判' in x for x in i))
        cases.append(('SKIP样本（缺 HUMAN.md ⇒ rc=2）', ok, rc, len(f), len(w)))
        if not ok:
            print('  ✗ SKIP 样本：rc=%d info=%s' % (rc, i))

    npass = sum(1 for c in cases if c[1])
    for name, ok, rc, nf, nw in cases:
        print('  %s %-32s rc=%d fail=%d warn=%d' % ('PASS' if ok else 'FAIL', name, rc, nf, nw))
    print('== selftest %d/%d PASS ==' % (npass, len(cases)))
    return 0 if npass == len(cases) else 1


def main(argv):
    root = '.'
    if '--root' in argv:
        root = argv[argv.index('--root') + 1]
    if '--selftest' in argv:
        return selftest()
    if '--check' not in argv and len(argv) == 1:
        print(__doc__)
        return 0
    rc, fails, warns, infos = check(root)
    for x in infos:
        print('  [info] ' + x)
    for x in fails:
        print('  [FAIL] ' + x)
    for x in warns:
        print('  [warn] ' + x)
    if rc == 2:
        print('  [warn] SKIP：不可判（缺件/不可读）—— 不是绿')
    elif rc == 0:
        print('  [ok]   A 格式 0 违例 / B 归档律 0 违例 / C 跨入口 WARN %d 条' % len(warns))
    else:
        print('  FAIL=%d WARN=%d' % (len(fails), len(warns)))
    return rc


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
