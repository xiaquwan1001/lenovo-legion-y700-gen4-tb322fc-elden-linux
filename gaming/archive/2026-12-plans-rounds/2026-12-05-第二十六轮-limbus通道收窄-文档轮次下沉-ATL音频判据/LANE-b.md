# LANE b — 文档：12-05 轮次叙事从 INDEX §0 / TASKS/NEXT §4 下沉（2026-12-05 第二十六轮）

## 目标（一句话）
把 12-05 一天 25 轮的**逐字轮次叙事**从 `INDEX.md` §0 与 `TASKS/NEXT.md` §4 原样搬到
`archive/topics/` 与 `TASKS/sessions/`，主干只留「本轮摘要（≤5 行）+ 一行指针」，
做到**逐字可证、体量可测、门不退化**。

## 第一件事
`cd /home/xuqianhui/y700-elden && git rev-parse --show-toplevel`；然后读：
`.pi/plans/lean-audit-20261203.md` §A/§C/§E、`reports/trim2-20261205.md`、`reports/doc-verify-20261205.md`、
`reports/trim3-pointer-20261205.md`（**PITFALLS 索引正文、reports 同主题并篇、sessions 指针迁移都已做完，别重做**）。

## 现状读数（父代理开工实测，自己复算一遍）
- `INDEX.md` 467 行 / 112 131 B；**第 92 行单行 3577 B**（25 轮日期块串成一行）；>300 B 行累计 ≈ 12 KB。
- `TASKS/NEXT.md` 360 行 / 98 682 B；§4 里 12-05 各轮块（第十五…二十五轮）逐字在主干，**每轮 2–4 KB**。
- `docs-health --brief` = 0 FAIL；`PITFALLS/README.md` 已瘦（>300B 行 5 条 / 2002 B / 台账 476 行）。
- 历史先例：`archive/topics/INDEX-§0-沿革-20261202.md`（父代理做过一次「逐字下沉」）。

## 任务（按序）
1. **INDEX §0 下沉**：从 `git show HEAD:INDEX.md` 抽出 §0（`## 0. 现在一页` 起）里**12-05 各轮块**，
   **逐字节**写入 `archive/topics/INDEX-§0-20261205-轮次下沉.md`（原样，不改写、不重排），
   然后把 INDEX §0 里这些块替换为「本文件一行指针 + 最近 1 轮 ≤5 行摘要」。
   ⚠ INDEX §0 的**数字行/口径行不许动**（`check-progress-counts` 与 doctor s16 会判）。
2. **TASKS/NEXT §4 下沉**：同上法把 12-05 第十五…二十五轮块（含 `★…` 起头的轮次叙事）逐字节搬到
   `TASKS/sessions/2026-12-05-§4-轮次叙事下沉.md`，NEXT.md §4 留「一行指针 + 未关闭开放项短表」。
   ⚠ §4.0 维度总表、§4.0a 短表、Q/T 指针**不许搬**（它们才是派发入口）。
3. **逐字证明**：`out/doc-trim4/verbatim-proof.tsv`，列 `sink<TAB>orig_sha256<TAB>sink_sha256<TAB>orig_range`，
   两条（INDEX / NEXT），两个 sha 必须相等。
4. **体量复核**：INDEX ≤ 90 000 B、NEXT ≤ 55 000 B、INDEX >300 B 行累计 ≤ 20 000 B。
5. **门不退化**：`scripts/check-progress-counts.sh --selftest`、`scripts/check-doc-assets.sh`、
   `~/.pi/agent/bin/docs-health --brief`（0 FAIL）、`scripts/check-doctor.sh --staged-fast`（前/后 FAIL 数不许增加）。
   若某门因「字数/行数硬线」判红，**先修门内可修项**（如 `>300B` 提示）；改不了就落盘说明并回父代理，不许把门改松。
6. **顺手只读**：`TASKS/sessions` 剩余未被任何索引引用的篇目名单 → `out/doc-trim4/sessions-orphans.tsv`
   （列：`file<TAB>bytes<TAB>notes`；**只出名单，不动文件**）。口径 = lean-audit D 表那条反查命令（现算，别照抄 350）。
7. 报告 `reports/doc-trim4-20261205.md`：前后字节/行号、抽出的原段区间、sha 对、四条门 rc、回滚命令
   （`git checkout -- INDEX.md TASKS/NEXT.md && rm <两个下沉件>` 之类，必须真能用）。

## 边界（本轮已获父代理局部豁免，仅此范围）
- 允许写：`INDEX.md`、`TASKS/NEXT.md`（**只删已逐字搬走的段落 + 加一行指针/摘要**）、两个下沉件、
  `reports/doc-trim4-20261205.md`、`out/doc-trim4/`。
- **禁写**：`TASKS/README.md`、`TASKS/GAPS.md`、`TASKS/UPSTREAM.md`、`TASKS/dim/*`、`TASKS/next/T*.md`、
  `DEVICE/*`、`RESOURCES/*`、`PITFALLS/*`、`scripts/doctor/*`、`scripts/reports-index.py`、`PROGRESS.md`、`AGENTS.md`。
- **禁**：删任何 md 文件（`git status` 里 md 只许 M/A）、`git commit`、动设备、外发。

## 回执（四段）
```
结论：<一句话 + PASS/FAIL>
产物：<路径列表>
关键数字：<INDEX/NEXT 前后字节与行数、超长行累计、两条 sha 对、四门 rc、剩余孤儿数>
复现：<逐字证明命令 + 门命令>
```

## 升级条件
下沉会碰到数字行/口径行、某门必须改松才能绿、抽出的段落里含**被其他地方 file:line 引用**的行号锚点
（`INDEX.md:92` 这类外部引用）——任一命中就停手回父代理，不要自行改写外部引用。
