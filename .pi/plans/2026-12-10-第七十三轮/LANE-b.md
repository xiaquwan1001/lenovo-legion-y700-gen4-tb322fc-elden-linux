# lane b — Mobian sm8750 内核包 7.2.15→7.3.8 本地 rebase 预演（R73）

- 结论：**能迁**。6 枚自有提交（任务书「3 枚」为误，supervisor 裁决按 tag 后全部自有提交重放）全落 `wip/mobian-sm8750-7.3`（HEAD `122410ba15e9`），冲突 8+2 处全部按 7.3 现状裁决，未倒退 7.3 API；未 push、未动 7.2 指针、未编译。
- tag：salsa 无 `v7.3.8`；真源 = tag `upstream/7.3.8`（peeled `5c9866169944…`，2026-12-06），从上游公开仓一次 fetch 成功（未触发 300 s 打包坑）；本地另建别名 `salsa-upstream/7.3.8`。
- 读数：`salsa-v7.3.8..wip` = **183 files, +40710/−655**（7.2 期 186/+41212/−719；差项 = panel 已上游 A→M、Kconfig/Makefile/gen1 no-op，全部解释）；`debian/` 22 文件清单与 7.2 逐文件一致，版本串仍 7.2.15-1（MR 前须出 7.3.8-1）。
- 冲突：8 处全在 payload 基座重放（gcc.yaml/pdu/dsi_manager/msm_iommu/panel 取 payload 或 payload+7.3 API 重接；qmi.h union 补回上游 enum+dynamic-DDR；rpmhpd 取 7.3.8+presync_floor（skip_retention_level 7.3.8 已无条件化，不恢复）；codecs Makefile union）；watch 无 7.3 模板冲突原样保留；panel 提交改写（7.3 保留 DSC flag）。
- 风险：全分支未编译；ath12k qmi.c/h 混合态、quilt series 去重（对 lane a 的 quilt 调查见报告 §6，初判 ~45–60 枚 patch）。
- 报告：`reports/mobian-7.3-rebase-preflight-r73-20261210.md`；取数留档 `out/mobian-r73/rebase/`。
