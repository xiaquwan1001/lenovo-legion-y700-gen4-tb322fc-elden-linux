# libssc message 130 (firmware error event) — 补丁备料（2026-12-27）

状态：**已发送（2026-12-27）**：PR [#143](https://codeberg.org/DylanVanAssche/libssc/pulls/143) 已创建（open，来源分支 `xuqianhui:fix-message-130`，`f80b7e8`/`3b90734`）；issue #141 回复已发（comment `30815876` + `30815915`）。草稿/回执存 `../../drafts/libssc-upstream-20261224/`（`SENT.md`、`POLISH.md`）。
基线：上游 `main` `61d3f46`（Codeberg `DylanVanAssche/libssc`，issue #141）。

> 约束：维护者 Dylan 要求 PR 必须由人撰写并测试（Codeberg 不接受 LLM 项目）。
> 本目录只是本地草稿/证据，不能直接自动提交；最终由人改写、复跑、提交。

## 补丁

| 文件 | 内容 |
|---|---|
| `0001-sensor-fail-pending-task-on-firmware-error-event.patch` | `data/ssc-common.proto` 增加 `SscErrorEvent`；`src/libssc-common-private.h` 增加 message 130 与错误码常量；`src/libssc-sensor.c` 在 `report_received()` 处理 130：按传感器/SUID/未发现阶段匹配，解包错误码，断开 report 监听并用 `SSC_SENSOR_ERROR_FIRMWARE` 完成 pending task；`src/libssc-sensor.h` 新增错误码。 |
| `0002-mocking-add-test-for-firmware-error-event.patch` | mock server 支持在 enable 时回 message 130（JSON `enable_error`）；新增 `sensor-firmware-error.json`；`tests/general.c` 新增 `/libssc/sensor/firmware-error`，断言 `open` 返回 `FALSE` 且 `GError` 为 `SSC_SENSOR_ERROR_FIRMWARE`。 |

## Host 验证（已完成）

- 干净树 `git apply --check`（`/tmp/libssc-fork` @ `61d3f46`）：rc=0。
- 交叉编译（`aarch64-linux-gnu-gcc` + `cross.ini` + `/tmp/b34-fix/sysroot`）：meson setup rc=0，ninja rc=0。
- mock 集成测试（`qemu-aarch64` + host `ssc-server`；见 `artifacts/host-tests-summary.txt`）：
  - `tests-general` 4/4：新增 `ok 4 /libssc/sensor/firmware-error`（日志出现 `Message 130` → `WARNING: SSC error event ... 3 (invalid type)`，随后返回错误，不再挂起）。
  - `tests-proximity` 2/2、`tests-light` 2/2、`tests-accelerometer` 3/3、`tests-compass` 2/2、`tests-magnetometer` 2/2、`tests-no-service` 1/1：全部 rc=0。
  - 运行方式：在 `build-cross/` 下 `QEMU_LD_PREFIX=/tmp/b34-fix/sysroot ./mocking/ssc_server/ssc-server ./tests/<test>`（`meson test` 本体对 mock 包装器返回 77 skip，未计为通过）。

## 上机结果（2026-12-27 10:03 CST，已收集）

- 设备：TB322FC/elden，内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`。
- 临时目录 `/tmp/ssc-msg130-exp/` 上传交叉编译的 `libssc.so.2`（sha256 `5826a207…`）与 `ssccli`（`c0d61074…`）；只走 `LD_LIBRARY_PATH`，未改 `/usr`；临时测试构建额外带 `SSC_TEST_STREAM_TYPE` 覆盖钩子（**不在补丁内**）。
- on-change 复现（`SSC_TEST_STREAM_TYPE=on-change`，`--sensor accelerometer --timeout 10`）：
  - 10:03:33.511 收到 `Message 130 for sensor 7037810611998542250 6360260105974108950`；
  - 立即输出 `Unable to open accelerometer sensor: Sensor firmware error: invalid type (3)`；
  - `ssccli` 退出码 `253`（即 `-3 = OPEN_FAIL_EXIT_CODE`），**不是**旧版的 `timeout` rc=124；全程约 33 ms。
- continuous 对照（`SSC_TEST_STREAM_TYPE=continuous`）：收到 30 条测量后正常关闭，rc=0。
- 结束后恢复/核对：`ssc-udp-relay.service` active（5 个 `ssccli` 子进程在位）、`iio-sensor-proxy.service` active；`/tmp/ssc-msg130-exp` 已删除；系统 `/usr/lib/aarch64-linux-gnu/libssc.so.2` 与 `/usr/bin/ssccli` sha256 未变。
- 证据：`artifacts/device-baseline.txt`、`artifacts/device-test.sh`、`artifacts/device-test-onchange.log`、`artifacts/device-after-cleanup.txt`。

## 证据 artifacts

- `artifacts/host-tests-summary.txt`：7 个 host mock 测试结果摘要。
- `artifacts/host-tests-general.log`：`tests-general` 完整日志（含新增用例）。
