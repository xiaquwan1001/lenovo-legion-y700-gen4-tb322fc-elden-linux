# LANE P1 · 报告契约库（只写本表列出的文件）

- 父计划：`.pi/plans/2026-12-08-仓库重整/PLAN.md` §5；验收门 = `gate-b3.sh`（P1 段）。
- 写面：`scripts/lib-gate-report.sh`；5 处定义点：
  `.pi/plans/2026-12-05-第十五轮-门禁拆分与上机复验/gate.sh`
  `.pi/plans/2026-12-05-第十七轮-ATL-OpenSLES与WCN7861-v2/gates/_common.sh`
  `.pi/plans/2026-12-05-第十八轮-精简-文档核实-ATL-与-limbus/gates/_common.sh`
  `.pi/plans/2026-12-05-第十九轮-limbus单键-ATL-Vulkan-WSI-精简2-上游批次/gates/_common.sh`
  `.pi/plans/2026-12-05-第二十轮-limbus三键-ATL默认档-sessions指针-DTS-delta/gates/_common.sh`
  `.pi/plans/2026-12-05-ATL-P2沙箱与D12裁定/gates/_common.sh`（6 个文件、5 个不同口径 + 1 个同构）
- gate：`bash scripts/lib-gate-report.sh --selftest` rc=0；`grep -rc 'a_check_report() {' .pi/plans` = 0；`grep -rl 'lib-gate-report.sh' .pi/plans/*.sh .pi/plans/*/gate.sh .pi/plans/*/gates/*.sh | wc -l` ≥ 5。
- 行为不变判据：改前对每个旧函数喂同一组夹具（1 个满足全部要素的正样本 + 每个要素各缺 1 的负样本），记录 rc；改后同夹具 rc 逐条相同。夹具与两次输出留在 `out/gate-b3-p1/`。
