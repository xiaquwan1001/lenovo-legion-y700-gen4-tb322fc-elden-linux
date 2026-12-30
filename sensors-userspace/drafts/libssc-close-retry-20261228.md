# libssc 连续关闭：独立问题备忘，供本人复核、改写和重测

[实验与边界](../reports/libssc-disable-device-20261228.md) · [main 上的诊断](../reports/artifacts/libssc-disable-device-20261228/retry-1.txt#L8-L24) · [独立实现草稿](../patches/libssc-close-retry-20261228/clear-report-id.patch)。主线即可复现，不依赖 #143 或 0x11 改动；不要在 #143 追加此内容。2026-12-29 已补真机 A/B（72 例，未部署）：[报告](../reports/libssc-close-retry-device-20261229.md)。未外发。

**Title:** sensor: a second close disconnects an already removed report handler

> With libssc at 61d3f46 and GLib 2.84.4, calling `ssc_sensor_accelerometer_close_sync()` twice after one successful open produces a GLib-GObject critical: “instance … has no handler with id …”. With `G_DEBUG=fatal-criticals`, the process stops before the second disable reaches the mock.
>
> To reproduce with the existing accelerometer probe-sync test, repeat its close assertion immediately after the first, without reopening. Both disable replies can be successful. A retry after a failed disable hits the same disconnect path.
>
> The subclass disconnects the report handler before sending disable, but leaves the ID set. Would you accept clearing it with `g_clear_signal_handler()`, as in the parent class? This would still send the second disable and report its own result.
>
> AI assistance: a coding agent found the stale ID, tested a separate reproducer against the QRTR mock under QEMU and drafted this note.

上文修改 probe-sync 是给维护者的最短复现建议，并非声称跑过改写的上游测试；实测使用[独立探针](../scripts/libssc-disable-device/retry.c)。失败后仍送样本是 mock 设定；真机直接二次 close 已在 2026-12-29 补测（真实固件 192 次 disable 应答全零，未制造真实拒绝）。维护者[要求本人编写与测试](https://codeberg.org/DylanVanAssche/libssc/issues/141#issuecomment-30773708)，未代签或代发。
