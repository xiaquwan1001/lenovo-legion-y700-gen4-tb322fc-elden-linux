# lane b — 仓库精简第二刀（reports/artifacts 去重 + 老证据件 zstd）

## 命令（全部在仓根，`timeout -k` 包裹）
```
python3 out/repo-slim2-r29/slim-artifacts.py            # dry-run：dedupe groups=2, 200 件, 预估 698.3 MiB
{ date -Is; df -h .; df --output=used -B1 .; } > out/repo-slim2-r29/df-before.txt
timeout -k10 1800 python3 out/repo-slim2-r29/slim-artifacts.py --apply
{ date -Is; df -h .; df --output=used -B1 .; } > out/repo-slim2-r29/df-after.txt
python3 scripts/reports-index.py && python3 scripts/reports-index.py --check
python3 scripts/reports-orphan-check.py --check
~/.pi/agent/bin/docs-health --brief
bash .pi/plans/2026-12-06-第二十九轮-通信收尾-精简二刀-supervisor复现/gate.sh --lane b
```

## 原始读数
- df before `762858319872`（711G/179G）→ after `762258563072`（710G/180G）⇒ **−599 756 800 B = −572.0 MiB**
- reclaim2.tsv：203 行，合计 **618 554 393 B = 589.9 MiB**（zstd-rm 200 行 600 728 601 B / hardlink 3 行 17 825 792 B）
- 压缩面：200 件，表观 951.9 MiB → `.zst` 270.6 MiB；`du -sh reports/artifacts` 1.6G→1.1G（`du -sb` −861.9 MB 表观）
- 完整性：`verify-zst.txt` `checked=200 bad=0`（逐个解压回算 sha256）；单件还原 smoke `build.log: OK`
- 门：index rc=0（1188 篇）、orphan rc=0（0 孤儿）、docs-health `0 FAIL`、`git status | grep -c '^ D '` = 0
- 幂等：`--apply` 后重跑 dry-run = `dedupe groups=0 / candidates=0`

## 判据
- 回收目标 ≥300 MiB：**实测 572.0 MiB（df）/ 589.9 MiB（台账）**，达标 1.9×。
- 只动未跟踪件 + 未被动路径引用件（`git grep -F` 对 `<dir>/<file>` 反查，37 件被引用 ⇒ 保留），跟踪件 0 触碰。
- 记账用分配块 `st_blocks*512`（不用表观大小）：20 件稀疏 `logfs-*` 行记 0，故台账 589.9 < 表观预估 698.3。

## 回滚
- 单件：`cd '<dir>' && zstd -d --rm '<f>.zst' -o '<f>' && sha256sum -c '<f>.sha256'`（sha256 已留旁车）
- 整批：`bash out/repo-slim2-r29/restore.sh`（按 reclaim2.tsv 倒序；压缩还原后再做 3 行硬链接还原）
- 硬链接 3 件：`rm '<path>' && cp --reflink=auto '<master>' '<path>'`（master 见 TSV 第 4 列）

## 未做（判据见报告 §7）
- ② reports 同题序列合并：现查最大 3 篇（5 组 / 0.2 MB），已无可回收；且全为跟踪件 ⇒ 撞 gate b6。
- ③ `.pi/plans` 孤儿归档：86/88 条目含跟踪文件，非跟踪的只有本轮在用的 r28/r29 目录 ⇒ 撞 gate b6，需授权 + commit。
