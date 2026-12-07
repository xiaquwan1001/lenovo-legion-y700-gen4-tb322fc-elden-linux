# 历史轮次计划目录归档（2026-12-08，仓库重整 lane C B2）

纳入判据（机械）：`.pi/plans/<dir>` 在**活面语料**里 0 引用——语料 = `git ls-files` 扣掉
`.pi/plans/`、`.pi/sessions/`、`reports/`、`archive/`、`HISTORY/`、`SESSIONS/`、`dl-cam/`、`wt/`、`out/`
（命令见 `reports/reorg-obsolete-20261208.md` §2）。`lane-*` 活跃 lane 与 `next/` 不在扫描面，永不入此目录。

处置：整目录 `git mv`（含其 `gate.sh`/`gates/`）；**判据已被提升**的轮次门见 `scripts/doctor/50–54`
（2026-12-08 lanes B/A），进程叙事与当轮读数仍在本目录正文。恢复 = `git mv` 回 `.pi/plans/`。

清单（13 个目录）：见 `MANIFEST.tsv`。
