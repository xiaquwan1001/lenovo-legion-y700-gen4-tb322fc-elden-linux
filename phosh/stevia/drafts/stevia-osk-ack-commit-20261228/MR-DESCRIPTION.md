# Stevia MR 草案：ack 后提交 surface 状态

未外发、未推送。仅拟改 Stevia 的 `src/contrib/layersurface.c`，不并入 !350，也不改合成器。标题候选：**layersurface: Commit surface state after acknowledging a configure**

```text
When the OSK receives a second configure for the size it has already drawn, GTK may have nothing to redraw. Stevia sends ack_configure, but without a surface commit wlroots does not apply the serial and phoc can wait three seconds for the layout transaction.

Call phosh_layer_surface_wl_surface_commit() after acknowledging the configure. This adds no buffer attachment; GTK can still draw the resized buffer later.

The host suite passed 14/14. On a single-output Y700 with stock phoc, the installed OSK logged three timeouts and three assertions in eleven rotations. A local build with this change logged neither in two runs of the same sequence. All six second configures in the traced run had an ack and a commit.

The tested build also included the split-layout work. Transient scaling before the next buffer arrives and multi-monitor behaviour were not checked.

Assisted-by: pi coding agent (LLM)
```

## 内部核对

- [补丁](../../patches/stevia-osk-ack-commit-20261228/0001-contrib-layersurface-Commit-after-ack-configure.patch)：+5 行，含 4 行注释。[主机报告](../../reports/stevia-osk-ack-commit-20261228.md)的基线是 rework `0079e03`，不是上游 main；提交前应在最新目标分支单独验证。
- [设备报告](../../reports/stevia-osk-ack-commit-device-20261228.md)：E0 为在役件，E1/E3 为 `1c22a505`，同 boot、stock phoc 0.59.0-1。E3 首次和二次共 12/12，二次 ack→commit 3–6 µs；[归因表](../../reports/artifacts/stevia-osk-ack-commit-device-20261228/data/e3-trace11/attribution.txt)。旧件已恢复。未测长期使用、其他 OSK 形态或逐帧呈现。
- 不写占位 Closes，不代签。先查重并确认是否适合在该 helper 调用点处理。Phosh 的同名文件是另一个范围。
