# Stevia issue 草案：旋转时 OSK 的二次 configure

未外发。标题候选：**Rotating with the OSK open can leave a phoc transaction waiting for three seconds**

```text
With a terminal and the on-screen keyboard visible on a single-output Lenovo Y700, phoc 0.59.0-1 sometimes logs “Timeout (3000ms) expired with 1 configures pending” and a layout transaction assertion during rotation.

Starting at normal orientation, change the DSI-1 transform every 3.5 seconds:
90 270 normal 90 normal 180 normal 270 90 180 normal

The existing Stevia build with stock phoc logged three timeouts in those eleven rotations. The OSK acknowledges a second configure matching the size it has already drawn, but there is no following wl_surface.commit before the timeout. The request is sent; the serial is not applied to the surface's current state. A configure that requires no redraw should not hold up the transaction.

Assisted-by: pi coding agent (LLM)
```

## 内部核对

- [在役件与候选对照](../../reports/stevia-osk-ack-commit-device-20261228.md)：在役件 `13b74d18`，不应称作与候选仅差一行的同源构建。E0 的三次超时在第 0、3、7 次变换（从 0 计）。
- [旧件归因](../../../phoc/phoc-838/reports/phoc-3s-osk-ack-attribution-20261226.md)与[候选 E3 文本轨迹](../../reports/artifacts/stevia-osk-ack-commit-device-20261228/data/e3-trace11/wayland-trace-excerpt.txt)：不要把候选轨迹当旧件原文。`ack_configure` 属于 `zwlr_layer_surface_v1`，`commit` 属于 `wl_surface`。
- 先查 Stevia、Phoc 和 Phosh 的完整 issue/MR 历史；有同题则在原讨论增补。评审[独立 MR 候选](MR-DESCRIPTION.md)前先由本人确认目标基线、维护者意见、披露和授权。
