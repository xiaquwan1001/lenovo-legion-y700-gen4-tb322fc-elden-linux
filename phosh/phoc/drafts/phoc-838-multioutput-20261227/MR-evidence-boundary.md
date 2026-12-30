# Phoc !838：多输出软件夹具证据边界

**482 项判据含对照及 S7；主矩阵 390 项。** 不是 482 次硬件热插拔，也不是纯 !838 的成绩。默认留给拆出的行为改动，若维护者询问 !838 多输出覆盖才用下列回复；不重复发送。未外发。

```text
A software-only follow-up on the Y700 used two headless outputs and a nested Wayland compositor. The main matrix tested per-output transactions plus the separate late-ack handling change, not !838 alone.

In the isolation case, output B completed in 3 ms while A waited for a configure and timed out. On the global-transaction control B stalled as well. The late-ack control with only the !838 change still logged two assertions; the combined build logged none in that case.

The 482 passing checks include expected control outcomes and observations with all outputs disabled. Of these, 390 were in the main matrix. No physical DisplayPort, real multi-CRTC hotplug or dynamic output addition was tested.

Assisted-by: pi coding agent (LLM)
```

## 内部核对

- [上机报告](../../phoc-838/reports/t136-mr838-multioutput-20261227.md)及[汇总](../../reports/artifacts/phoc-838-multioutput-sw-20261227T075952Z/summary.json)：P0 8/8；合计 482 PASS、0 FAIL、0 SKIP、20 INFO；主矩阵 390 PASS、11 INFO。主测 `0001 + 0002b`（`bd29f397`），主线对照 `8a2ab037`，纯 `0001` 对照 `9db96256`。
- S3 为主线对照，S3b 为纯 0001 对照；“PASS”表示命中预期，包含预期断言。S4 关开不等于销毁输出；S5/S6 走 nested 销毁；S7 只记录事实。未单跑 S3 单输出、S3b 立即应答、S5 纯 0001；R2 可达性未证实。H1/H2 未上机。
- 保持独立 runtime 和会话总线，未替换在役 phoc。[12-27 回执](../../../reports/outbound-20261227.md)确认 !838 只含 0001，0002b 未推送；[单输出报告](../../phoc-838/reports/t136-mr838-split-device-20261226.md)另计。
