# battmgr 恢复为何重发旧输入限流值（2026-12-31）

**3/3 份固定源码通过主机断言；其中 D、W 两份都复现新请求 100 mA 被拒、恢复后发送 500000 µA，T 无恢复 SET。** 这是请求序列，不是测得的充电电流。真机未上机，未部署，不据此撤 #11 或向主线报告同一重放故障。

## 复现与归属

从仓根执行 `python3 -B kernel/reliability-next/charge-limit/scripts/run.py`。需本地 Git 具备三个提交（可传 `--repo`）和宿主 cc。预期三次 `PASS (host stubs only)`。[提取器](../scripts/run.py)钉住提交和六个原始 blob，禁自动取回和 replace；临时目录编译[串行主机桩](../scripts/replay.c)。这是在[原静态核对](../../../upstream/reports/artifacts/vk216-p12-20261231/p1-a/README.md)基础上执行实际 C 控制流，不是重写一个假定会重放的状态机。

| 树 | 驱动分支 | 同一输入结果 |
|---|---|---|
| D 日用 69c52fc03802 | SM8750 | SET 500000；仅头部 SET 响应超时 |
| W 窗口重放 9766fd32f903 | SM8750 | SET 500000；仅头部 SET 响应 -ENODATA |
| T 窗口基线 f69035c81d74 | SM8550 回落的通用接口 | UP 不重发；独立注入 SET result=1 仍返回 0，不能由此声称写入成功 |

1. 正常 SDP 先由 dwc3_vbus_draw_work 把 500 mA 乘千写入已有的 psy。D/W 的 qcom_battmgr_usb_set_property 只有成功后才更新 requested_current_limit 和 current_limit_set。
2. PDR DOWN 后再报 100 mA，返回 -EAGAIN，没有发 SET。DWC3 worker 只记 debug，不在这里重新排队。DWC3 当前值已经是 100，battmgr 缓存仍是 500000。
3. UP 后 qcom_battmgr_enable_worker 先开通知，再核 adapter type；SDP 允许 SET，重发缓存中的 **500000**，此时限流 GET 数为 **0**。这和尚未拿到 psy 时等待 notifier 不是同一路径。
4. GET 注入 100000 或超时均不会替换缓存；再一次 DOWN/UP 仍可重发 500000。显式重试 100 成功后才重放 100000。上次成功 250 mA、离线报 0 被拒、改接 CDP 时仍发 250000。首次无缓存不会发；已接受的 0 会重发 0。

D/W 还覆盖通知超时、类型查询拒绝或超时、DCP/PPS 不发、PD SET 被拒、CDP SET 超时、恢复 SDP、错误属性和短回复。主机同步生成完成事件，独立记录尝试、状态、返回值与 GET。只截取 USB 分支和公共尾部，锁、work、响应及电源类型由桩提供，不模拟晚到 ACK、并发重排、真实固件、电源协商或电气限流。T 的注入结果是单独议题；固件协议未证实。

## 取舍

先在下游分清最近一次意图、最后一次有效应答和实际读回，并将供电来源与连接代次带入恢复判定。旧代次或新低限额尚未处理时，不应仅凭旧 ACK 放大请求；同代次重试应能区分 0 和无值。不能简单把失败写记为成功，也不能在未知来源无条件重放。下一步对照[现有上游系列](https://patchwork.kernel.org/series/1218921/)的 pending 语义，复核并发换源、重复通知、超时应答和读回后再拟改动；本轮不推定该系列已合入。

首轮工作进程在生成夹具后退出，由父会话核对写者退出、原始类型常量、脚本和复跑结果后补齐本文。没有另派同一工作。
