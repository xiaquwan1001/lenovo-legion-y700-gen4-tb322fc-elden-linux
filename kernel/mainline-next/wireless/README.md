# WCN7861 主线替换

**4 项，0 项可以整撤。** [拆分决策与复跑](reports/wcn7861-decision-20270101.md) · [英文评审提纲](drafts/wcn7861-review.md) · [宿主桩读数](reports/artifacts/wcn7861-20270101/results.txt)

按[路线 C](../../upstream/reports/elden-kernel-roadmap-20261231.md#L42)先审共享 PMU，再分别审 PCIe → ath12k Peach 和 UART 蓝牙。SM8750 已有板级挂点，不等 SoC 新增无线子节点。[蓝牙 v6](../../dts/drafts/wcn7861-bt-v6-20261215/0001-dt-bindings-bluetooth-qcom-wcn7850-bt-add-WCN7861-fallback.patch)只改绑定，不能证明 8 Mbaud、控制器启动或双无线并发。

本叶不参与构建或投递。[日用 #8](../../wifi-bt/patches/daily-elden-20261230T044140Z/H04/0001-wcn7861-peach.patch)、[板级接线](../../dts/patches/daily-elden-20261230T044140Z/H08/0001-elden-board-dts-integration.patch#L1383-L1430)和[日用验收表](../../build/drafts/vk214-daily-acceptance.md#L279-L284)仍用原件；本轮离线，未上机、未部署。
