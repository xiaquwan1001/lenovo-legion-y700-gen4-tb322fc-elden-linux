# 2026-12-09 §62 内核树地契门整改：/tmp 遗留树回收 + 在用树留存判据

- **日期**：2026-12-09 09:5x CST
- **pi 会话 id**：`$PI_SESSION_ID`
- **主题**：按「已收口任务线 ⇒ 回收、在用树 ⇒ 留存点名」逐棵裁决五个 base 仓的遗留 worktree：回收 17 棵 / 18.92 GiB，§62 ③ 22 → 5、① 8 → 6，剩余全落在任务硬约束（并行 lane 在用树）与脏树上
- **结论**：§62 两条 WARN 未归零但已收敛到「不可动的那几棵」——③ 只剩 `/tmp/up-pristine-736`、`/tmp/r65f-ath12k`、`/tmp/t82-r65-pristine`、`/tmp/gtboard/wt`、`out/phoc-stack-r65/phoc-src`；① 剩硬约束 3 棵 + 09:52 才由并行 lane 建出的 `lf-check`/`lf-submit` + dirty=12 的 `proof2`；6 棵不可达 HEAD 已在 base 仓钉 `refs/archive/tmp-20261209/*`，逐棵可 `worktree add` 复原
- **证据指针**：`reports/tree-lease-migration-20261209.md`（逐棵表格：路径 / base 仓 / HEAD / dirty 行数 / 字节 / 判定依据）；租约复核 = `bash scripts/tree-lease.sh gc`（0 回收 1 跳过 `wifivht` 脏树）
- **★SSOT 待并入**：`TASKS/README.md` 台账 `B18`（12-10 之后那 21 项）本轮已提前执行 17 棵，需 L0 按本报告 §7 改口径；`INDEX.md §0` 若需一句「/tmp 遗留内核树已收口」
