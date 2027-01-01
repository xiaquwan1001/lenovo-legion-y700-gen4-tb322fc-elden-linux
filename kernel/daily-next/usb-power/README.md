# 日用 USB 与电源（daily-next/usb-power）

本叶是 D05 双口、充放电、温控与 DP 的日用入口。路线依据是[内核路线](../../upstream/reports/elden-kernel-roadmap-20261231.md)，验收标准直接见[日用验收表](../../build/drafts/vk214-daily-acceptance.md)。本轮扫描 60 篇剩余一级报告后，迁出 **0 篇**；USB/DWC3 报告簇全部原位保留，已移除 `.gitkeep` 占位。

## 当前入口

- [D05 充放电、温控、双口 USB 与 DP](../../build/drafts/vk214-daily-acceptance.md#d05-充放电温控双口-usb-与-dp)
- [D01 前置启动与恢复](../../build/drafts/vk214-daily-acceptance.md#d01-预部署三轮独立-ram-启动与恢复)
- [D09 性能收益 A/B](../../build/drafts/vk214-daily-acceptance.md#d09-性能收益-ab非阻断) · [R00 独立复核](../../build/drafts/vk214-daily-acceptance.md#r00-独立复核和放行建议)
- [D05 直接引用的 USB v19 交叉口记录](../../usb/reports/dwc3-v19-hwtest-result-20261229.md)
- [vk216 USB/电源替换边界](../../build/reports/vk216-window-75-20261231.md) · [下游差异优先级](../../upstream/reports/vk216-downstream-review-20261231.md)

## 原位冻结映射

以下报告不是本叶的副本，因任务板、活动入链、脚本/草稿、验收表或同簇相对链接仍消费旧路径，继续原位：

- [v18 host-role 准备](../../usb/reports/dwc3-v18-host-role-ready-20261220.md)、[v18 host-role 实测](../../usb/reports/dwc3-v18-host-role-result-20261220.md)、[v18 host-role 计划](../../usb/reports/dwc3-v18-host-role-test-plan-20261218.md)、[v18 hwtest 事故](../../usb/reports/dwc3-v18-hwtest-incident-20261216.md)、[v18 hwtest 计划](../../usb/reports/dwc3-v18-hwtest-plan-20261216.md)、[v18 rework](../../usb/reports/dwc3-v18-rework-20261216.md)、[v18 往来](../../usb/reports/dwc3-v18-thinh-correspondence-20261216.md)、[v18 复核](../../usb/reports/review-dwc3v18-20261220.md)：投递/脚本/完整簇消费者仍在。
- [v19 hwtest 计划](../../usb/reports/dwc3-v19-hwtest-plan-20261229.md)、[v19 hwtest 结果](../../usb/reports/dwc3-v19-hwtest-result-20261229.md)、[v19 Sashiko 反馈](../../usb/reports/dwc3-v19-sashiko-20261229.md)：D05 验收表和活动上游复核直接入链，附件与 v19 草稿也按原路径取件。
- [H2-C1 主报告](../../usb/reports/dwc3-v19-h2-c1-20261229.md)、[A1 结果](../../usb/reports/dwc3-v19-h2-c1-a1-20261230.md)、[A1 因果计划](../../usb/reports/dwc3-v19-h2-c1-a1-causal-plan-20261230.md)、[A1 上机记录](../../usb/reports/dwc3-v19-h2-c1-a1-device-20261230.md)、[A1 ignore-serial 对照](../../usb/reports/dwc3-v19-h2-c1-a1-ignore-serial-20261230.md)、[A1 stacks/QEMU 对照](../../usb/reports/dwc3-v19-h2-c1-a1-stacks-20261230.md)、[H2 交接调研](../../usb/reports/dwc3-v19-h2-handover-research-20261229.md)、[Held-B](../../usb/reports/dwc3-v19-h2-held-b-20261229.md)：未完成 HW-01/02/04/05/06/07 任务和报告互链仍在，Held-B 还被脚本附件路径依赖。

[USB 恢复叶](../../reliability-next/usb-recovery/README.md)只承载已经迁入的恢复/反例原件；本叶不重复复制。D05 仍需实际两端角色、DP、充放电和温控读数；QEMU 或历史 v19 结果不能代签，缺附件或独立控制链路时保持**未证实**。
