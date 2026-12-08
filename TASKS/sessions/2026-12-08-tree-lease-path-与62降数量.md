# 2026-12-08 第六十四轮 — tree-lease `--path` + §62 降数量

> 本轮的产物与读数 = `reports/tree-lease-path-and-62-cleanup-20261208.md`（本文件只留「做了什么 / 下一步」，
> 免得同一批数字写两遍又漂）。

## 做了什么

1. **`scripts/tree-lease.sh` 加额外租约根**：`list/brief/json/gc/renew/release --path <根>`（可重复）+
   `TREE_LEASE_EXTRA_ROOTS`；`gc` 按根逐个扫、日志落各根 `gc.log`；`TREE_LEASE_DIR` 不在 `TREE_LEASE_ROOT`
   下则忽略并提示（只换 ROOT 忘换 DIR 会把租约写进另一个根，自测 N5 首次即红）。`--selftest` 6/6。
2. **`scripts/doctor/62-tree-lease.sh` 接线**：判据 ② 委托 `gc --path` 扫 `TREE_GATE_EXTRA_ROOTS`
   （默认 `/dev/shm/elden`），白名单补额外根 `active/`；`--selftest` 4/4（新增 X4）。
   ⇒ 台账 `B18` 原注「rambuild tmpfs 租约不可见」这条前提已消解。
3. **`/tmp` 6 棵树回收 2.79 GiB**（laneghead / median-r3-gateproof / median-r4-proof / pf-copy /
   pub-snap2 / v2rc5chk），按 lane K 同一套判据、**排除** §6.1 的 21 项（那批归 `B18`，12-10 之后）；
   MANIFEST 在 `backup/tmp-archive-20261208/<名>-k/`。§62 ① 判据 8 → 2。
4. **裸 `worktree add` 复查**：只剩三处显式兜底分支（`gate-upstream-dtbs.sh`、
   `gate-board-dts-pure-upstream.sh`、`patch-claim-check.sh`），都在 `say`「不登记租约」的兼容路上 ⇒ 无偷建。

## 下一步

- `B18`（12-10 之后）：21 项 / 20.42 GiB + §6.4 的四桶外内核树（判据再加「HEAD 在本地对象库」）。
- 与 `B19` 无关：发信排期见 `out/mail-20261209/RUNBOOK-20261209.md`（12-09 回 Loic / 12-10 测试者 / 12-11 Konrad）。
