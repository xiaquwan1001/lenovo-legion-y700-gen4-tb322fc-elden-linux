# 2026-12-21 退役脚本归档（47 件）

> 证据层 · 只增不改。权威登记条目在 `../../PITFALLS/sessions/15-过时废弃功能缺陷登记.md` §15.1。
> 判据：`versions/retired-scripts.tsv` 47 条台账行（均已带 `# RETIRED` 头标记）＋ 本轮复核零活引用
> （除生成物 `scripts/README.md` 外无活文档/门禁/活脚本引用；doctor §4 R1/R2 + §24 绿）。
> 处置：**2026-12-21 起从「保留原位 + RETIRED 头」改为 git mv 到本目录**（用户指示删除过时脚本；
> 保留归档副本以可回滚/可追溯）。逐件 sha256/字节/行数/原路径/退役日/取代者 = `MANIFEST.tsv`。

- 复原单件：`git mv archive/2026-12-21-retired-scripts/<名> <orig_path>`（orig_path 见 MANIFEST 第 2 列）
- 复原后重生索引：`python3 scripts/gen-scripts-index.py && python3 scripts/static-scan.py --inventory > versions/scripts-inventory.tsv`
- 47 件体积合计：`du -sb archive/2026-12-21-retired-scripts` 现查；台账行保留（`versions/retired-scripts.tsv` 第 5 列 `archived_to`）
