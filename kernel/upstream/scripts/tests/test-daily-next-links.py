#!/usr/bin/env python3
"""离线核对 daily-next 一级报告的唯一入口；附件、历史 RUN 和网络不在扫描范围。

运行：python3 -B kernel/upstream/scripts/tests/test-daily-next-links.py
报告和占位由索引枚举，正文及按叶推导的 README 读工作树，便于入库前复核。
"""
from collections import Counter, defaultdict
from pathlib import Path
import re
import subprocess
import unittest
from urllib.parse import unquote, urlsplit

ROOT = Path(__file__).resolve().parents[4]
DAILY = Path('kernel/daily-next')


def index(*specs):
    data = subprocess.check_output(
        ['git', 'ls-files', '--stage', '-z', '--', *specs], cwd=ROOT)
    result = {}
    for record in data.split(b'\0')[:-1]:
        meta, name = record.split(b'\t', 1)
        result[Path(name.decode())] = meta.split()[1]
    return result


def read(path):
    # 不跟随报告、README 或中间目录的兼容软链。
    for part in reversed([path, *path.parents]):
        if (ROOT / part).is_symlink():
            raise ValueError(f'软链：{part}')
    return (ROOT / path).read_text(encoding='utf-8')


def links(text):
    # 只认正文行内链接；旧路径映射、代码示例、图片和注释均不能充当入口。
    text = re.sub(r'(?ms)^ {0,3}(`{3,}|~{3,}).*?^ {0,3}\1 *$|<!--.*?-->|`[^`\n]*`', ' ', text)
    text = re.sub(r'(?m)^(?:    |\t).*$', '', text)
    return re.findall(r'(?<![!\\])\[[^\]\n]+\]\(\s*<?([^\s<>)]*)>?(?:\s+"[^"]*")?\s*\)', text)


def audit(files, load):
    reports = defaultdict(set)
    placeholders, occupied = set(), set()
    bodies, names, blobs = {}, {}, {}
    for path, blob in files.items():
        if not path.is_relative_to(DAILY):
            # 只比较原位一级报告的索引身份，不打开整棵旧目录。
            names[path.name] = blobs[blob] = path
            continue
        rel = path.relative_to(DAILY)
        if len(rel.parts) == 2 and path.name == '.gitkeep':
            placeholders.add(path.parent)
            continue
        if len(rel.parts) >= 2:
            occupied.add(DAILY / rel.parts[0])
        if len(rel.parts) == 3 and rel.parts[1] == 'reports' and path.suffix == '.md':
            reports[path.parent.parent].add(path)

    for leaf in placeholders & occupied:
        raise ValueError(f'占位冲突：{leaf}/.gitkeep')
    external = set()
    for leaf, paths in reports.items():
        entry = leaf / 'README.md'
        text = load(entry)
        counts = Counter()
        for href in links(text):
            url = urlsplit(href)
            if url.scheme or url.netloc or not url.path:
                continue
            dest = Path(unquote(url.path))
            if leaf / dest in paths:
                counts[leaf / dest] += 1
                continue
            # 允许 ../../主题/... 直达保留原件，但不能绕道回到本叶或别叶。
            parts = dest.parts
            if (len(parts) < 4 or parts[:2] != ('..', '..') or '..' in parts[2:]
                    or parts[2] in ('cache', DAILY.name)):
                raise ValueError(f'{entry}：失效或出叶链接 {href}')
            external.add(Path('kernel', *parts[2:]))
        for path in sorted(paths):
            if counts[path] != 1:
                raise ValueError(f'{entry} → {path}：直链 {counts[path]} 次，应为 1 次')
            body = load(path).strip()
            if not body or body in text:
                raise ValueError(f'{entry}：报告为空或复制正文 {path}')
            blob = files[path]
            other = names.get(path.name) or blobs.get(blob) or bodies.get(body)
            if other:
                raise ValueError(f'同名或复制报告：{other} 与 {path}')
            names[path.name] = blobs[blob] = bodies[body] = path
    for target in external:
        if target.name in names and names[target.name].is_relative_to(DAILY):
            raise ValueError(f'错误同名链接：{target}')
    return len(reports), len(bodies), len(placeholders), external


class DailyLinks(unittest.TestCase):
    leaf = DAILY / 'demo'
    report = leaf / 'reports/a.md'
    entry = leaf / 'README.md'
    link = '[正文](reports/a.md)'

    def fixture(self, text, extra=None):
        contents = {self.report: '独立正文 A', self.entry: text, **(extra or {})}
        return audit(contents, contents.__getitem__)

    def test_direct_and_frozen(self):
        keep = DAILY / 'empty/.gitkeep'
        other = self.leaf / 'reports/b.md'
        text = self.link + ' [B](./reports/b.md#note) [保留](../../power/reports/c.md)'
        self.assertEqual(self.fixture(text, {other: '独立正文 B', keep: '',
                         self.leaf / 'reports/artifacts/log.md': '附件'}),
                         (1, 2, 1, {Path('kernel/power/reports/c.md')}))
        self.assertEqual(audit({keep: ''}, self.fail), (0, 0, 1, set()))

    def test_not_a_direct_link(self):
        for text in ('reports/a.md', '`' + self.link + '`', '!' + self.link,
                     '    ' + self.link, '[正文](https://example.org/reports/a.md)',
                     '<!-- ' + self.link + ' -->', '```md\n' + self.link + '\n```',
                     '[同名](../../power/reports/a.md)', '[跳转](../../power/README.md)'):
            with self.subTest(text=text), self.assertRaisesRegex(ValueError, '直链 0'):
                self.fixture(text)

    def test_bad_extra_link(self):
        for dest in ('reports/missing.md', '../other/reports/a.md',
                     '../demo/reports/a.md', 'reports/%2e%2e/reports/a.md',
                     '../../daily-next/demo/reports/a.md', '../../power/reports/a.md',
                     '../../cache/x.md', '/reports/a.md', './reports/a.md#other'):
            with self.subTest(dest=dest), self.assertRaises(ValueError):
                self.fixture(self.link + f' [多余]({dest})')

    def test_missing_files(self):
        for missing in (self.report, self.entry):
            contents = {self.report: '独立正文 A', self.entry: self.link}
            tracked = contents.copy()
            del contents[missing]
            with self.subTest(missing=missing), self.assertRaises(KeyError):
                audit(tracked, contents.__getitem__)

    def test_same_name_in_another_leaf(self):
        other = DAILY / 'other'
        with self.assertRaisesRegex(ValueError, '同名'):
            self.fixture(self.link, {other / 'README.md': self.link,
                                     other / 'reports/a.md': '另一篇报告'})

    def test_copy_and_placeholder(self):
        for path, body in ((self.leaf / '.gitkeep', ''),
                           (Path('kernel/audio/reports/a.md'), '另一版本'),
                           (Path('kernel/power/reports/renamed.md'), '独立正文 A'),
                           (self.leaf / 'reports/b.md', '独立正文 A')):
            text = self.link + (' [B](reports/b.md)' if path.name == 'b.md' else '')
            with self.subTest(path=path), self.assertRaisesRegex(ValueError, '占位|复制'):
                self.fixture(text, {path: body})
        with self.assertRaisesRegex(ValueError, '复制正文'):
            self.fixture(self.link + '\n独立正文 A')

    def test_acceptance_cards(self):
        plan = Path('kernel/build/drafts/vk214-daily-acceptance.md')
        headings = re.findall(r'^### (D\d\d .+)$', read(plan), re.M)
        for leaf, card in (('audio-haptics', 'D03'), ('media', 'D06'), ('suspend', 'D08')):
            with self.subTest(leaf=leaf):
                title, = [h for h in headings if h.startswith(card + ' ')]
                anchor = title.lower().replace(' ', '-')
                targets = links(read(DAILY / leaf / 'README.md'))
                self.assertEqual(targets.count(f'../../build/drafts/{plan.name}#{anchor}'), 1)

    def test_worktree(self):
        files = index(str(DAILY) + '/', ':(glob)kernel/*/reports/*.md',
                      ':(exclude)kernel/cache/**')
        leaves, reports, empty, external = audit(files, read)
        self.assertGreater(reports, 0, '未发现已入库的日用报告')
        if external:
            self.assertEqual(set(index(*(f':(literal){p}' for p in external))), external)
            for path in external:
                read(path)
        print(f'daily-next：{leaves} 叶，{reports} 篇唯一直链，{empty} 叶占位，'
              f'{len(external)} 个原位文件')


if __name__ == '__main__':
    unittest.main()
