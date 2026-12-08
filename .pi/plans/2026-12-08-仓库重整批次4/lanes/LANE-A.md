# LANE A · 文档精简（worker）
- 边界（只写）：`INDEX.md`（仅头部 `> **★` 轮次日志段）、`TASKS/NEXT.md`（仅 §4.0a 表内行内叙事）、`TASKS/sessions/2026-12-08-INDEX轮次日志下沉.md`（新建）、`scripts/check-doc-assets.sh`（仅 ALL-sessions 追加 1 行）。
- 判据：`doc-sink-verify.py --baseline-rev aa89c652a0:<file> --current <file> --sink <sink>` missing=0 ×2；`INDEX.md` ≤ 35 000 B 且首行/§0 标题保留；`check-doc-assets.sh` rc=0；`docs-health --brief` 0 FAIL；`check-doctor --fast` FAIL=0。
- 禁：改 §0 内容与 §1/§2 阶梯、改状态数字、改 `TASKS/README.md`。
- 回报：≤15 行（读前读后字节、下沉段数、三对 verify 读数、门结果）。
