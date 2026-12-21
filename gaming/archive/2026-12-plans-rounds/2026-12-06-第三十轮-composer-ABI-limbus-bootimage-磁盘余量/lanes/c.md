# lane c — 磁盘/文档余量第三刀：`SESSIONS/archive` 出仓 + artifacts 剩余老件压缩

## 目标与基线（父代理开工实测）

- `df -h /`：937G / 已用 711G / 可用 179G（80%）
- `reports/artifacts` = 1.1G（第二刀后，423 个目录项；第二刀压了 200 件未被引用老件）
- `SESSIONS/archive` = 127M（**已 gitignore**：`.gitignore:301 /SESSIONS/archive/`，`git ls-files SESSIONS/archive` = 0）
- `.pi/sessions` = 1.2G —— **本 lane 禁止触碰**（pi 运行时数据，需用户裁决）

## 动作 1：`SESSIONS/archive` 出仓（移不删）

1. 先证无「machine-checked」引用：`git grep -l 'SESSIONS/archive' -- ':!*.md'`（非 md 引用）；md 引用只存在于历史 plan/报告，可接受（见第 4 步）。
2. 目标目录：`~/elden-cache/out-of-repo/SESSIONS-archive-20261206/`（`mkdir -p`）；把 `SESSIONS/archive/` 整体 `mv` 过去（保留 `2026-09/`、`2026-10/`、`MANIFEST.tsv` 结构）。
3. 写 `~/elden-cache/out-of-repo/SESSIONS-archive-20261206/MANIFEST.sha256`（`find . -type f -exec sha256sum {} + | sort`）+
   `README.md`（还原命令 = `mv` 回 `SESSIONS/archive`；来源提交、日期、总字节数、件数）。
4. 仓内新建 `SESSIONS/archive-MOVED.md`（**入库件**）：一句话「载荷已于 2026-12-06 出仓到 `~/elden-cache/out-of-repo/SESSIONS-archive-20261206/`，
   名录仍在 `SESSIONS/ARCHIVE-INDEX.tsv`」+ 还原命令 + 字节数/件数。**不要**改 `SESSIONS/README.md` 的冻结声明正文（只允许在它末尾追加一行指针——若你决定追加，必须同样只加一行）。
5. `SESSIONS/ARCHIVE-INDEX.tsv` **保持原位不动**（名录留仓）。

## 动作 2：`reports/artifacts` 第三刀（复用第二刀脚本，幂等）

1. `cp out/repo-slim2-r29/slim-artifacts.py out/repo-slim3-r30/slim-artifacts3.py`，只改两处常量：
   `OUTDIR = .../out/repo-slim3-r30`、`TSV = .../reclaim3.tsv`（**行为、阈值、跳过规则一律不改**）。
2. 先 `python3 … --apply` 的 dry-run（不带 `--apply`）落 `out/repo-slim3-r30/plan.txt`，若 `candidates=0` 如实写「已无可压件」并跳过。
3. 带 `--apply` 执行；压缩件必须留 `<path>.zst` + `<path>.sha256` + `reclaim3.tsv` 的还原命令列（脚本已做，抽查 3 件 `zstd -t` + 解压回算 sha256）。
4. `df` 前后各落 `df-before.txt`/`df-after.txt`（`df -B1 /`）。

## 动作 3：收尾门（必须全绿才允许收 lane）

```
python3 scripts/reports-index.py --check
python3 scripts/reports-orphan-check.py --check   # 或仓库实际入口，现查 scripts/ 下文件名
bash scripts/docs-health --brief                  # 若在 scripts/ 下
git status --porcelain | grep '^ D '              # 必须为空
```

若 `reports-index` 因新报告需要重新生成：跑它的写入口（`--write` 类），**不要手改** `reports/README.md`。

## 硬边界

- 不删任何 git 跟踪件；`SESSIONS/archive` 只移动（可还原），移动前后 `du -sb` 记录。
- 不动 `.pi/sessions`（1.2G，需用户裁决）、不动 `out/`（14G 是符号链接目标，另有裁决）。
- 不压缩：git 跟踪件、被入库文档按路径引用的件、`.so`/图片/媒体（脚本已内置规则，别放宽）。
- 不改 `TASKS/README.md`、`INDEX.md`、`PITFALLS/*`、`AGENTS.md`。
- 报告 `reports/repo-slim3-r30-20261206.md`：结论数字先行（回收 MiB / 出仓 MiB / 件数 / df 前后），每数指回命令；
  写清「无跟踪件删除」「`.pi/sessions` 未动（待裁决）」。

## 交付

- `out/repo-slim3-r30/{slim-artifacts3.py,plan.txt,reclaim3.tsv,df-before.txt,df-after.txt,verify-zst.txt,archive-move.txt,MANIFEST.sha256.sha256}`
- `SESSIONS/archive-MOVED.md`
- `reports/repo-slim3-r30-20261206.md`

## 验收（`gate.sh --lane c`）

- `SESSIONS/archive` 已不在仓内（或只剩 0 件）且 `~/elden-cache/out-of-repo/SESSIONS-archive-20261206/MANIFEST.sha256` 存在；
  `SESSIONS/ARCHIVE-INDEX.tsv` 仍在；`SESSIONS/archive-MOVED.md` 在；
- `reclaim3.tsv` 存在（或 `plan.txt` 明确 `candidates=0`）；df 差值与 reclaim 合计**同向**且 ≥100 MiB（除非 candidates=0，则 SKIP 并说明）；
- `git status --porcelain | grep '^ D '` = 0；`reports-index --check`、`reports-orphan-check --check` rc=0、`docs-health --brief` 0 FAIL（或 SKIP 并注明原因）。
