#!/usr/bin/env python3
"""薄壳：文档下沉多重集回找（旧 CLI `<baseline> <current> <sink>...` 原样转发）。

真值脚本 = `scripts/doc-sink-verify.py`（本仓唯一实现）。2026-12-08 仓库重整批次 3 lane P2
把 4 份 plan-local `lines_kept.py`（原 3 份同 md5 + 1 份不同口径）收成同一份薄壳：
判据改动只改真值件，这里不再持有任何比较逻辑。用法/退出码见真值件 `--help`。
"""
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
VERIFY = os.path.abspath(os.path.join(HERE, '..', '..', '..', '..',
                                     'scripts', 'doc-sink-verify.py'))


def main(argv):
    if len(argv) < 3:
        print('用法：lines_kept.py <baseline> <new.md> <archive.md> [...]', file=sys.stderr)
        return 2
    if not os.path.isfile(VERIFY):
        print('缺真值件 %s' % VERIFY, file=sys.stderr)
        return 2
    return subprocess.call([sys.executable, VERIFY] + list(argv))


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
