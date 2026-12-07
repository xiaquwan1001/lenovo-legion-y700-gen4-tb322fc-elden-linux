#!/usr/bin/env python3
"""⚠ 已退役（2026-12-08，仓库重整批次 3 · lane P2）：**一次性搬运器，已执行**。

本件 2026-12-07 按行切片，把 `TASKS/dim/D10.md`「复扫轮次读数」的早期行逐字搬进
`TASKS/sessions/2026-12-07-D10轮次读数下沉.md`（第四十轮）/ `…-b.md`（第四十三轮，第 8 刀），
搬完即完成使命（证据：`reports/doc-trim6-20261207.md`、`reports/doc-trim8-20261207.md`）。
搬运**不可重放**（现 `D10.md` 早已不是基线态，且本件按前缀/行号切片），留着可执行体只会诱人误跑。

取代者 = `scripts/doc-sink-verify.py`（多重集回找真值件，`--selftest` 自检；
门 = `scripts/doctor/58-doc-sink.sh`；`checks/lines_kept.py` 已成它的薄壳）。
判据 = 「基线每一行都能在 现文件 ∪ 归档件 里按出现次数找回」。

执行本件：rc=2 + 一句说明（不再是可用搬运器）。
"""
import sys

print('已退役：一次性搬运器（2026-12-07 已执行），不可重放。', file=sys.stderr)
print('取代者 = scripts/doc-sink-verify.py（多重集回找真值件；门 = scripts/doctor/58-doc-sink.sh）。',
      file=sys.stderr)
sys.exit(2)
