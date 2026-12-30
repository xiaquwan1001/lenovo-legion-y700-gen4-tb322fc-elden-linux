# Phoc !838：OSK 超时更正草案

未外发。更正[原描述](../../../phoc/phoc-838/drafts/phoc-838-rework-20261226/MR-DESCRIPTION.md)中的 “not acking a second configure” 和 “cause not identified yet”。优先替换测试段中的归因句；若选评论而不改描述，先复核是否已有人更正。保留原有纯 !838 锁屏结果及硬件未测边界。

```text
Correction to the OSK result: Stevia did send the second ack_configure. What was missing was a subsequent wl_surface.commit to apply that serial. With a terminal and the OSK open, the installed keyboard reproduced the three timeouts in eleven rotations even on stock phoc 0.59.0-1. A local Stevia build that commits after the ack had no timeouts or assertions in two runs, and all six second configures in the traced run were followed by a commit. This is separate from the per-output change in !838.

Assisted-by: pi coding agent (LLM)
```

依据：[原始归因](../../../phoc/phoc-838/reports/t136-osk-timeout-attribution-20261226.md)、[设备对照](../../reports/stevia-osk-ack-commit-device-20261228.md)。这是单输出对照，不是纯 !838、外接屏或逐帧验证。不要附本地路径、引用尚未创建的 Stevia 单号，或与[多输出备忘](../../../phoc/drafts/phoc-838-multioutput-20261227/MR-evidence-boundary.md)一并重复评论。若改描述须整篇重新计字，保留一条 AI 披露。
