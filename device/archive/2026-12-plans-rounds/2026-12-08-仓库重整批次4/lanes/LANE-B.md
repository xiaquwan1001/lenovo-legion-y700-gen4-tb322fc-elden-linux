# LANE B · 归档与回收（worker，磁盘）
- 边界（只写）：`out/`（仅出候选，删除需 L0 批）、`wt/`、`logs/`、`backup/`（**不动 `backup/<SN>-*/` 与 `out/*.img`**）、`reports/repo-slim4-20261208.{md,tsv}`、`backup/wt-archive-20261208/`。
- 可回滚动作：worktree 先导出 dirty diff + HEAD sha 再 `git worktree remove`；`logs/` 老目录 zstd 进 `archive/logs-20261208/`；`backup/official-rom-15.10.259` 逐件 zstd -T8 + 解压回读 sha256 一致才删原件。
- 判据：`df avail` 增量 ≥ +10 GiB 并成对入 tsv；压缩件 sha256 校验全 pass；`git worktree list` = 1；`check-doctor --fast` FAIL=0。
- 禁：删 `versions/`/`patches/`/`SESSIONS/`/`.pi/sessions/`（`.pi/sessions` 需用户裁决）；删设备备份；对 out/*.img 动手。
- 回报：≤15 行（释放字节、压缩件数与校验、worktree 数、候选清单条数、门结果）。
