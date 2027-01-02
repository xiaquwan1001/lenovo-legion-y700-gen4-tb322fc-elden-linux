# 日用验收（daily-next/acceptance）

本叶集中日用验收编排、分母和放行边界；它不是第二份验收表。唯一验收原表是[日用验收表](../../build/drafts/vk214-daily-acceptance.md)，路线依据是[内核路线](../../upstream/reports/elden-kernel-roadmap-20261231.md)。本轮对 60 篇剩余一级报告重扫后，迁出 **0 篇**；原件仍在原路径，已移除 `.gitkeep` 占位。

## 直接验收入口

[验收编排](../../build/drafts/vk214-daily-acceptance.md#验收编排) · [交接限制复核](../../../device/reports/experiments-review-20261224.md#交接限制复核2027-01-02)

[1 月 2 日真机待测卡与依赖](../../../device/reports/experiments-review-20261224.md#日用核先审新执行器再测同一批10-张)：原批 15/22 不变。[H09 离线重建](../../build/reports/daily-h09-review-20270102.md)核对 12/12 个历史摘要，4 个新启动/恢复入口均不可直接使用。[D00 外层与独立撤销](../../build/reports/daily-d00-window-20270102.md)隔离回归 41/41，[写操作回执](../../build/pitfalls/sessions/986-d00-guard-receipt.md)另核有效 1、拒收 8；[超时持锁反例及后继](../../build/pitfalls/sessions/983-d00-transport-lock.md)另测原版控制器 5/5，只证本机进程和双锁退场。[独立写者对照](../../build/reports/daily-d00-window-20270102.md#双锁可取时写者仍在)中控制端退出时仅落位 1/3，随后写到 3/3，无回执仍保留隔离。[对端互斥候选](../../build/reports/daily-d00-window-20270102.md#同一标记上的写者互斥)只验合成写者，未起、写完均能取锁；远端恢复未证实，新基线 0/4。本次[D00 与 D02 原型对同一窗口的摘要、清单要求不兼容](../../build/reports/daily-h09-review-20270102.md#同一批的窗口不能同时满足两个原型)，新 RUN 先审同批入口、制品与恢复，再重验 D00、D01。旧批 D02–07 的依赖满足不代表新批可上机。

- [D00 生产基线与恢复预演](../../build/drafts/vk214-daily-acceptance.md#d00-生产基线与恢复预演)
- [D01 预部署、三轮独立 RAM 启动与恢复](../../build/drafts/vk214-daily-acceptance.md#d01-预部署三轮独立-ram-启动与恢复)
- [D02 内屏、GPU、触控和桌面](../../build/drafts/vk214-daily-acceptance.md#d02-gpu内屏触控和桌面) · [H09 候选窗口串联渲染、亮度、触控与 DPMS](../../build/reports/daily-d02-window-20270101.md)（隔离 238/238，含[单包钩子 15/15](../../build/reports/daily-d02-window-20270101.md#钩子单包与独立恢复)及[四段失联与独立恢复 28/28](../../build/reports/daily-d02-window-20270101.md#四段失联与独立恢复)，4 例恢复后释放，原错均保留；另验[控制器退出与控制目录清理](../display-input/reports/d02-touch-20270101.md#控制器退出与控制目录清理) H09 私有 GTK B 24/24、双 UID QEMU 两次各 30/30，异常退出或清理未证实不重启；真机渲染 0/2、亮度 0/3、触点 0/10、灭亮 0/20；不改 D00/D01 签收，无实机启动模式）
- [D03 声学链与触觉](../../build/drafts/vk214-daily-acceptance.md#d03-声学链与触觉)
- [D04 无线、蓝牙与重连](../../build/drafts/vk214-daily-acceptance.md#d04-无线蓝牙与重连)
- [D05 充放电、温控、双口 USB 与 DP](../../build/drafts/vk214-daily-acceptance.md#d05-充放电温控双口-usb-与-dp)
- [D06 相机出帧与视频硬解](../../build/drafts/vk214-daily-acceptance.md#d06-相机出帧与视频硬解)
- [D07 传感器、Binder、存储与取证服务](../../build/drafts/vk214-daily-acceptance.md#d07-传感器binder存储与取证服务)
- [D08 真挂起与唤醒](../../build/drafts/vk214-daily-acceptance.md#d08-真挂起与唤醒)
- [D09 性能收益 A/B（非阻断）](../../build/drafts/vk214-daily-acceptance.md#d09-性能收益-ab非阻断)
- [R00 独立复核和放行建议](../../build/drafts/vk214-daily-acceptance.md#r00-独立复核和放行建议)
- [最新 D00 4/4 记录](../../build/reports/artifacts/daily-elden-20261231T090126Z/D00/result.md) · [最新 D01 3/3 记录](../../build/reports/artifacts/daily-elden-20261231T090126Z/D01/result.md)
- [验收前置差距](../../build/reports/vk214-daily-gap-20261230.md) · [vk216 窗口与回归边界](../../build/reports/vk216-window-75-20261231.md)

## 迁移扫描结论

复核集合固定为 **60 篇**：`c24fd58d7a` 的 59 篇未迁一级报告，加 `kernel/wifi-bt/reports/vk218-bt-peri-20261231.md`。按冻结判据重扫任务板、脚本/配方字面量、版本/哈希台账、活动 Markdown 入链、同簇互链和报告相对链接；任务板、活动入链、脚本/配方、台账/产物分别触及 20、27、20、9 篇。报告簇和共享构建证据仍有消费者，故四叶本轮迁出 **0 篇**，无报告副本、无软链、无冻结原件改写。

## 保留原位的验收证据

- D00/D01 的 `kernel/build/reports/artifacts/daily-elden-*` 是按 RUN、boot_id、模块哈希和恢复读回组织的签收证据，直接留在 `build/reports/artifacts/`；其路径不改写成叶内别名。
- [D01 早期蓝牙分析](../../wifi-bt/reports/vk218-bt-peri-20261231.md)与构建卡有相对链接，且仍连接 `vk217` 诊断簇；保留在 `wifi-bt/reports/`，不在验收叶复制。
- [D05 的 USB 交叉口参考](../../usb/reports/dwc3-v19-hwtest-result-20261229.md)是验收表直接引用的原位报告，保留在 `usb/reports/`；对应冻结和任务消费者登记见 [USB 日用电源叶](../usb-power/README.md)。

D09 当前仅是性能对照入口，样本不足或未做时写**未证实**；R00 只读核对签收、证据和恢复状态，不能把 README、历史 RUN 或单次临时启动当作放行。
