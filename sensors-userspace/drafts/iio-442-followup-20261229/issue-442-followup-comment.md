# #442：在最后一次 Release 时处理滞留的 Claim

[原议题](https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/issues/442) 的追加评论草案，未外发。只讨论首次采样前最后一个客户端释放的情况。

```text
On a Lenovo Y700 running Debian arm64 with the SSC accelerometer, a Claim was still pending 1.5 s after the client released the sensor before the first sample. A fresh Claim then let the old one return success at 1527 ms. With a local change, the old Claim instead failed at 20.08 ms; Release, a fresh Claim and two subsequent Claim/Release cycles succeeded.

The change drains the delayed calls for that sensor when the last client releases it, before stopping polling. It replies with org.freedesktop.DBus.Error.Failed rather than waiting for another client to start the sensor.

A host test using a fake driver reproduced the default 25 s timeout in all three baseline runs. The candidate rejected all 24 stale calls. The device comparison used one pair and a 1.5 s observation window, not the 25 s test.

Would an MR limited to client_release() be welcome?

Assisted-by: pi coding agent (LLM)
```

## 内部核对

- [候选补丁](../../patches/iio-442-20261229/0001-main-fail-delayed-claims-when-last-client-releases.patch)只改一个文件（+16）。非最后客户端、其他传感器和 discovery 队列不在改动范围。
- [主机回归](../../reports/iio-442-20261229.md)：3 次 × 2 组 × 8 场景 = 48/48，246 次调用与回包逐一对应。候选 24/24 明确拒绝，1.10–4.14 ms。使用假驱动，不是实机默认超时测量。
- [4elden 记录](../../reports/artifacts/iio-442-20261229/device/base-p1.txt)与[5elden 记录](../../reports/artifacts/iio-442-20261229/device/patched-p1.txt)：设备仅单对加速度计对照，不能外推到光感、长驻留或驱动重入。
