#!/usr/bin/env python3
"""Render one elden kernel acceptance assignment. No dispatch or device access."""

import argparse
from dataclasses import dataclass
from hashlib import sha256
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[3]
PLAN = ROOT / 'kernel/build/drafts/vk214-daily-acceptance.md'
CARD = re.compile(r'^### ([A-Z]\d{2}) (.+)\n域：(主机|适配|真机|复核) · 预算：([1-9]\d*) min · 前置：([-A-Z0-9,]+)$', re.M)


@dataclass
class Task:
    title: str
    kind: str
    minutes: int
    needs: tuple[str, ...]
    body: str


def parse(doc):
    headings = list(CARD.finditer(doc))
    if not headings or len(headings) != len(re.findall('^### ', doc, re.M)):
        raise ValueError('任务标题或元数据格式错误')
    intro = doc[:headings[0].start()]
    sections = {part.split('\n', 1)[0]: part.strip() for part in intro.split('\n## ')[1:]}
    if not {'共约', '适配共约', '真机共约', '任务卡'} <= sections.keys():
        raise ValueError('缺少共约或任务卡章节')
    tasks = {}
    for i, h in enumerate(headings):
        key, title, kind, minutes, deps = h.groups()
        needs = () if deps == '-' else tuple(deps.split(','))
        # Require topological order: also rejects cycles and unknown keys.
        if key in tasks or len(needs) != len(set(needs)) or set(needs) - tasks.keys():
            raise ValueError(f'{key}: 重复卡号、重复依赖或前置未定义: {deps}')
        end = headings[i+1].start() if i+1 < len(headings) else len(doc)
        body = doc[h.start():end].strip()
        if not all(f'**{s}**' in body for s in ('执行', '通过', '交付')):
            raise ValueError(f'{key}: 缺执行、通过或交付')
        tasks[key] = Task(title, kind, int(minutes), needs, body)
    if set(tasks['R00'].needs) != tasks.keys() - {'R00', 'D09'}:
        raise ValueError('R00 必须覆盖除 D09 外的所有前置卡')
    for name in re.findall(r'\]\(([^)#]+)(?:#[^)]*)?\)', doc):
        if not (PLAN.parent / name).exists():
            raise ValueError(f'缺少引用: {name}')
    return tasks, sections


def accepted(directory, tasks):
    ledger = directory / 'accepted.tsv'
    done = set()
    if not ledger.exists():
        return done
    for n, line in enumerate(ledger.read_text().splitlines(), 1):
        fields = line.split('\t')
        key = fields[0]
        if len(fields) != 2 or key not in tasks or key in done:
            raise ValueError(f'签收表第 {n} 行错误或重复')
        missing = set(tasks[key].needs) - done
        if missing:
            raise ValueError(f'{key} 越过前置: {sorted(missing)}')
        report = (directory / key / 'result.md').read_bytes()
        if not report.strip() or sha256(report).hexdigest() != fields[1]:
            raise ValueError(f'{key} 报告为空或摘要已变；请父会话复核并撤销失效签收')
        done.add(key)
    return done


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('action', choices=('check', 'list', 'ready', 'prompt'))
    p.add_argument('task', nargs='?')
    p.add_argument('--run')
    args = p.parse_args()
    if (args.action == 'prompt') != bool(args.task):
        p.error('只有 prompt 需要卡号')
    if args.action in ('ready', 'prompt') and not args.run:
        p.error('请指定 --run')
    if args.run is not None and not re.fullmatch('[A-Za-z0-9][A-Za-z0-9_-]{0,63}', args.run):
        p.error('非法 RUN')
    try:
        tasks, sections = parse(PLAN.read_text())
        if args.action == 'check':
            print(f'{len(tasks)} 张卡；{len(tasks["R00"].needs)} 个必需前置；依赖、字段、本地链接通过')
            return
        directory = ROOT / 'kernel/build/reports/artifacts' / f'daily-{args.run}'
        done = accepted(directory, tasks) if args.action != 'list' else set()
    except (ValueError, KeyError, OSError) as exc:
        p.error(str(exc))
    if args.action != 'prompt':
        for key, t in tasks.items():
            if args.action == 'list' or (key not in done and done.issuperset(t.needs)):
                print(f'{key}\t{t.kind}\t{t.minutes}min\t{",".join(t.needs) or "-"}\t{t.title}')
        return
    key = args.task
    if key not in tasks or key in done:
        p.error('卡号不存在或已签收')
    t = tasks[key]
    if not done.issuperset(t.needs):
        p.error(f'等待父会话签收: {sorted(set(t.needs) - done)}')
    print(f'只执行 {key}：{t.title}。预算 {t.minutes} 分钟，任务原文 {PLAN.relative_to(ROOT)}。')
    print(f'仓根：{ROOT}\n先在仓根设 export RUN={args.run} TASK={key}，命令均在同一环境执行。')
    print('不要修改 accepted.tsv。缺输入或超预算先交证据，不接手其他卡。')
    if t.kind != '真机':
        print('本卡禁止真机操作。涉及设备的步骤只供准备或审查。')
    else:
        print('此提示不授权设备窗口。必须另获父会话指定目标、时间和授权，所有 D 卡串行。')
    print('\n## ' + sections['共约'])
    if t.kind == '适配':
        print('\n## ' + sections['适配共约'])
    if t.kind == '真机' or key == 'H09':
        print('\n## ' + sections['真机共约'])
    print('\n' + t.body)


if __name__ == '__main__':
    main()
