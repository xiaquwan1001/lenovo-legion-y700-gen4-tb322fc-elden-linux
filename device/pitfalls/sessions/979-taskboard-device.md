# #979 裸 device 约束可能检查另一台设备

2027-01-02 早班按 [40 张上机待测](../../reports/experiments-review-20261224.md)逐项复核。原约束均为 `device`；对 `t-20270102-f125bd` 做 taskboard check 显示空闲的是另一台外设，不是 elden。不是本机离线的证据，也没有操作那台外设。当时另有 20 张旧草稿因无板锁未提升。原地把 40 张约束收窄至 `device:y700`，复核标题、状态、尝试、依赖和锁均未改变。

[现行检查](../../scripts/check-hw-queue.py)仍要求目标为 `device:y700`。探针只查调度可用性，不证明在线。最初的检查还拒绝无板锁的 `t-20261226-c48902`，这项条件已随[批量选卡](../../reports/experiments-review-20261224.md#批量选卡)撤销。实际访问按[准入边界](../../reports/unattended-device-decision-20261231.md)核租约、桥锁、别名及 who。
