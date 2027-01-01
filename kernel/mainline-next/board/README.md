# 主线板级节点与供电路由（mainline-next/board）

主线对齐 C 的板级叶：只整理**节点/绑定/驱动归属、已知消费者关系和上游拆分备料**。
生产只读取证与轨道原件在[板级供电决策](../../reliability-next/board-power/reports/rails-decision-20270101.md)，本叶不复制读数或补丁。

## 入口

- [板级节点与消费者决策：PTN3222、PMIH0108、S4G 与 UFS 链](reports/board-nodes-decision-20270101.md)
- [节点/消费者矩阵（TSV）](reports/node-consumer-matrix.tsv)
- [上游拆分与评审提纲（无签名草稿）](drafts/upstream-split-review-20270101.md)
- 已投板 DTS 两枚与增量补丁仍在原处：[elden-dts-boot-draft-20261216](../../dts/drafts/elden-dts-boot-draft-20261216/README.md)、[仅补 PMIH0108 两路输入](../../reliability-next/board-power/patches/0001-elden-pmih0108-supplies.patch)。

## 结论边界

- **DT 连接已证**：vk218 成品 DTB 中 M31 USB 高速 PHY 的 `phys` 指向外置 NXP PTN3222（`redriver@4f` phandle），不是 PMIH0108 的 `phy@fd00`；PMIH0108 repeater 与 PTN3222 在日用树共用 L15B/L5B；UFS 四路输入各自追到 `vph_pwr`。
- **投稿缺口**：已投供电/UFS 系列缺 PMIH0108 repeater 的 `vdd18`/`vdd3` 两路；G 组 PM8550VE `vreg_s4g_0p75` 缺 `vdd-s4-supply`，日用树也缺。前者有本地增量备料，后者不猜接。
- **未证实**：硬件供电路由（无原理图/通断实测）、缺项是否造成实际启动或 USB 恢复故障、S4G 的父输入与其它处理器消费者；`enable_count` 不是电压、电流或器件使能证明。

## 离线复核（仓根）

```bash
set -euo pipefail
p=kernel/reliability-next/board-power
python3 -B "$p/scripts/test-rails.py"
python3 -B "$p/scripts/rails.py" | diff -u "$p/reports/artifacts/rails-20270101/votes.tsv" -
shellcheck "$p"/scripts/*.sh
git diff --check -- kernel/mainline-next/board
```

完整 DT/原厂对照命令需要固定内核树与原厂包，见决策报告的“复核与最小验证步骤”；本轮只跑上述离线项与链接检查。
