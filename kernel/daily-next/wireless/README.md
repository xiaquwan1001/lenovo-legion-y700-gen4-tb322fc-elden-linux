# 日用无线（daily-next/wireless）

本叶是 D04 无线/蓝牙/重连的日用入口，和 D01 启动健康线相互独立。路线依据是[内核路线](../../upstream/reports/elden-kernel-roadmap-20261231.md)，验收标准直接见[日用验收表](../../build/drafts/vk214-daily-acceptance.md)。本轮扫描 60 篇剩余一级报告后，迁出 **0 篇**；无线原件及其证据簇继续原位，已移除 `.gitkeep` 占位。

## 当前入口

- [D04 无线、蓝牙与重连](../../build/drafts/vk214-daily-acceptance.md#d04-无线蓝牙与重连)
- [D01 三轮启动、服务和恢复前置](../../build/drafts/vk214-daily-acceptance.md#d01-预部署三轮独立-ram-启动与恢复)
- [D09 性能收益 A/B](../../build/drafts/vk214-daily-acceptance.md#d09-性能收益-ab非阻断) · [R00 独立复核和放行建议](../../build/drafts/vk214-daily-acceptance.md#r00-独立复核和放行建议)
- [vk217 首轮 PERI 超时](../../wifi-bt/reports/vk217-bt-peri-timeout-20261231.md) · [vk218 分段诊断](../../wifi-bt/reports/vk218-bt-peri-20261231.md)
- [D01 直接消费 vk218 的记录](../../build/reports/artifacts/daily-elden-20261231T050528Z/D01/result.md) · [日用差距与无线边界](../../build/reports/vk214-daily-gap-20261230.md)

## 原位冻结映射

- [vk217](../../wifi-bt/reports/vk217-bt-peri-timeout-20261231.md) 与 [vk218](../../wifi-bt/reports/vk218-bt-peri-20261231.md) 是同一 WCN7861 PERI 诊断簇；vk218 被 D01 结果反链，且两篇有 artifacts/scripts/patches 相对链接。诊断只标出等待阶段，不能写成修复或 D04 通过。
- [ath12k 关联重调](../../wifi-bt/reports/ath12k-assoc-retune-20261217.md) 被补丁 README 与版本产物台账引用；[P40 热点长窗](../../wifi-bt/reports/ath12k-p40-hotspot-test-r125-20261217.md) 被冻结回执引用；[P40 VHT 复现](../../wifi-bt/reports/ath12k-vht-p40-20261216.md) 被脚本、配方、补丁和产物台账引用；[P40 rescue](../../wifi-bt/reports/ath12k-wifi-rescue-r123-20261217.md) 与该活动簇不拆分。
- [WCN v5 triage](../../wifi-bt/reports/wcn-bot-v5-triage-20261215.md) 仍被 bot-review 台账、draft README/SENT 消费，保留原位。

## 迁移扫描结论

复核集合为 **60 篇**（59 篇 c24 基线剩余报告 + vk218）。任务板旧路径/旧 basename、脚本与配方字面量、版本/哈希台账、活动 Markdown 入链、同簇互链及相对链接均已重扫；WCN 相关报告存在 D01 反链、诊断簇互链或脚本/台账消费者，四叶本轮迁出 **0 篇**。本叶不复制诊断输入，不把 UART 初始化完成、QEMU 启动或一次未复现写成无线功能通过；真实关联、数据传输和重连按 D04，当前不足时保持**未证实**。
