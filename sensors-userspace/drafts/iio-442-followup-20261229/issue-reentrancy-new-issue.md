# 驱动轮询状态更新：独立稳健性议题

拟投 hadess/iio-sensor-proxy。未查重、未开单。标题候选：**Polling state changes can overlap an outstanding driver call**。

```text
A driver that processes main-context events while changing polling state can receive another state change before the previous call returns. The SSC accelerometer on a Lenovo Y700 showed a loss of service during overlapping updates. This is separate from how long a pending Claim waits for a reply.

The expected behaviour is that calls into a driver do not overlap and its final polling state matches the latest request. Should drivers be able to rely on serialization here, or must every intermediate state transition be delivered?

Assisted-by: pi coding agent (LLM)
```

## 内部评审，不随正文提交

- [回归报告](../../reports/iio-442-reentrancy-20261229.md)：主机假驱动 30/30，防护下嵌套深度为 1。原 #442 对照脚本另跑 48/48，**不是**防护单独通过 #442 的证据。
- [设备记录](../../reports/artifacts/iio-442-reentrancy-20261229/device/final-readback.txt)：6elden 包含 #442 改动及驱动防护；该窗口进程不变、没有新增 coredump。滞留请求的错误返回归前一补丁，不归防护。
- [防护候选](../../patches/iio-442-reentrancy-20261229/0001-drivers-defer-reentrant-set-polling.patch)只改 `src/drivers.h`（+33）。未验证不含 #442 的组合、其他驱动的中间态要求及 libssc 0004b；未分析 core。不声称 libssc 根因已确认或消除。
- 按[前次报告 §9.5](../../reports/iio-442-20261229.md)限定公开范围，不附故障触发步骤。提交前由本人复核，查重后若已有讨论则不另开。
