# 日用显示与输入（daily-next/display-input）

## 日用验收

- [生产 Linux 实机清点](reports/d02-production-20270101.md)：4/4 采证工具在 PATH，核过 DSI、背光和 SPI 触摸父链；未运行渲染负载，不计候选成绩。
- [D02 准备：DPMS 参考脚本离线复测](reports/dpms-probe-20270101.md)。旧版 4/4 误报，当前升级后隔离回归 32/32；此前 15/15 仅为旧格式快照。真机只读会话探针 1/1，真实灭亮屏 0/20。
- [D02 窗口预检](reports/d02-window-20270101.md)：冻结入口只接 D00/D01；31/31 离线演练，旧时限 200 秒不足以串行覆盖至少 280 秒负载。[独立候选的隔离演练](../../build/reports/daily-d02-window-20270101.md)另计，不是实机入口。
- [D02 二十轮证据复核](reports/d02-dpms-20270101.md)：当前消费端 57/57（3 正、54 负）；此前 53/53 为升级前格式快照。另有真机只读会话探针 1/1。逐轮双读数、进程首错和含收尾的独立内核快照均须核对。

## 已迁报告

- `kernel/display/reports/gpu-old-account-audit-20261227.md` → [reports/gpu-old-account-audit-20261227.md](reports/gpu-old-account-audit-20261227.md)

## 未迁原位

- [route-plan-20261220-hw.md](../../sensors/reports/route-plan-20261220-hw.md) 仍被 GPU 压力复现任务 `t-20261226-8c761c` 引用，保留原位；映射见[第三批迁移报告](../../upstream/reports/kernel-layout-wave3-20261231.md)。
