# 日用启动（daily-next/boot）

本叶是日用线启动与回生产的直接入口。路线仍以[内核路线](../../upstream/reports/elden-kernel-roadmap-20261231.md)为准；验收口径直接见[日用验收表](../../build/drafts/vk214-daily-acceptance.md)。本轮扫描 60 篇剩余一级报告后，迁出 **0 篇**；原件继续保留在所属主题，已移除 `.gitkeep` 占位。

## 当前入口

- [D00 生产基线与恢复预演](../../build/drafts/vk214-daily-acceptance.md#d00-生产基线与恢复预演)
- [D01 三轮独立 RAM 启动与恢复](../../build/drafts/vk214-daily-acceptance.md#d01-预部署三轮独立-ram-启动与恢复)
- [D09 性能收益 A/B](../../build/drafts/vk214-daily-acceptance.md#d09-性能收益-ab非阻断)
- [R00 独立复核和放行建议](../../build/drafts/vk214-daily-acceptance.md#r00-独立复核和放行建议)
- [最新 D00 记录](../../build/reports/artifacts/daily-elden-20261231T090126Z/D00/result.md) · [最新 D01 记录](../../build/reports/artifacts/daily-elden-20261231T090126Z/D01/result.md)
- [D00/D01 前置差距与边界](../../build/reports/vk214-daily-gap-20261230.md) · [vk216 窗口复核](../../upstream/reports/vk216-downstream-review-20261231.md)

## 本轮扫描与保留判定

`c24fd58d7a` 基线的 86 篇一级报告扣除已迁 27 篇，再加基线后冻结的 `vk218`，复核集合为 **60 篇**（audio 8、camera 2、display 1、dts 2、power 1、sensors 20、usb 19、wifi-bt 7）。重扫了任务板旧路径/旧 basename、脚本与配方字面量、版本与签收/产物路径、活动 Markdown 入链、同簇互链及报告自身相对链接：分别命中 20、20、9、27 篇报告；USB/WCN 簇还存在活动链和未完成任务消费者。四叶没有报告达到“零未解消费者”迁移条件，因此本批迁出 0 篇，不复制、不建兼容软链、不改冻结台账。

与启动入口直接相关但仍原位的共享原件：

- [vk215 APSS watchdog 启动对照](../../build/reports/vk215-apss-wdt-boot-20261230.md) 与 [vk215 CPU 变频对照](../../build/reports/vk215-cpufreq-regression-20261230.md)：由 D01/H08 与性能复核消费，保留在 `build/reports/`。
- [vk216 下游差异复核](../../upstream/reports/vk216-downstream-review-20261231.md)：路线、D01 和 R00 的共享入口，保留在 `upstream/reports/`。
- D00/D01 实跑记录及其 `artifacts/` 属构建验收证据；不把它们改挂到 `daily-next/boot`，也不把临时 RAM 启动写成常驻部署。

## 边界

D00 只建立生产基线，D01 只允许可逆的临时 RAM 启动与恢复；D09 缺同条件样本时保持**未证实**，R00 未完成全套必测卡前不作放行结论。显示、声音、无线、USB、相机、传感器和挂起的实体结论直接回各自 D 卡，不由本叶 README 代签。
