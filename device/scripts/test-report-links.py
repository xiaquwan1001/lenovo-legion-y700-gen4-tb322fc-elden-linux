#!/usr/bin/env python3
"""离线核对主题页和报告内的相对链接。目标必须入 Git，不能只在本机存在。

从仓库运行 python3 -B device/scripts/test-report-links.py。只查下列索引及其
一级报告的行内链接；不访问网络，不检查锚点或 Markdown 引用式链接。
"""
from fnmatch import fnmatchcase
import posixpath
from pathlib import Path
import re
import subprocess
import unittest
from urllib.parse import unquote, urlsplit

ROOT = Path(__file__).resolve().parents[2]
# 按路径收集报告，README 不必逐篇登记。
INDEXES = {
    'device/reports/README.md': 'device/reports/*.md',
    'forensic/README.md': 'forensic/reports/*.md',
    'kernel/reliability-next/usb-recovery/README.md': 'kernel/reliability-next/usb-recovery/reports/*.md',
    'phosh/README.md': 'phosh/stevia/reports/stevia-353-*.md',
}


def targets(name, text):
    text = re.sub(r'(?ms)^ {0,3}(```|~~~).*?^ {0,3}\1 *$|<!--.*?-->|`[^`\n]*`', ' ', text)
    for href in re.findall(r'\[[^\]\n]*\]\(\s*<?([^\s<>)]*)', text):
        url = urlsplit(href)
        if not url.scheme and not url.netloc and url.path:
            yield posixpath.normpath(posixpath.join(posixpath.dirname(name), unquote(url.path)))


class ReportLinks(unittest.TestCase):
    def test_targets(self):
        sample = ('[正文](../a%20b.md#section) ![图](artifacts/a.png) [页内](#id) '
                  '[外部](https://example.org) `[示例](missing)`\n```sh\n[x](y)\n```\n')
        self.assertEqual(list(targets('t/reports/b.md', sample)),
                         ['t/a b.md', 't/reports/artifacts/a.png'])

    def test_indexes_and_evidence(self):
        data = subprocess.check_output(['git', 'ls-files', '-z'], cwd=ROOT)
        files = set(data.decode().split('\0')[:-1])
        tracked = files | {str(d) for f in files for d in Path(f).parents}
        docs = {'README.md', *INDEXES}
        for pattern in INDEXES.values():
            docs.update(f for f in files if f.count('/') == pattern.count('/')
                        and fnmatchcase(f, pattern))
        for doc in sorted(docs):
            with self.subTest(doc=doc):
                self.assertIn(doc, files)
                links = targets(doc, (ROOT / doc).read_text(encoding='utf-8'))
                self.assertEqual(sorted(set(links) - tracked), [], '目标未入 Git')


if __name__ == '__main__':
    unittest.main()
