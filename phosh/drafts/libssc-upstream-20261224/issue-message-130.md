Opening a sensor with `stream-type: on-change` makes the firmware answer with SSC message 130 (error event), and `ssc_sensor_*_open_sync()` never returns.

Environment: Debian sid arm64, `libssc2 0.4.4-2.1` and current `main` (61d3f467), `iio-sensor-proxy 3.9-1`, `hexagonrpcd`, SM8750P (Lenovo TB322FC).

Repro:
- Accelerometer `icm4x6xa` has attributes `stream-type: continuous`, `sample-rate: 25.000000 Hz`.
- Send enable report message 514 (`on-change`) instead of 513 (`continuous`).
- After `Sensor enable request sent successfully`, firmware sends `Message 130 for sensor 7037810611998542250 6360260105974108950`, payload `0803`. No message 768 (`SSC_MSG_RESPONSE_ENABLE_REPORT`) and no 1025 (`SSC_MSG_REPORT_MEASUREMENT`) follows.
- `ssccli` blocks in `open_sync` until killed by `timeout` (rc=124).

In `src/libssc-sensor.c:277` `report_received()` only completes the task for messages 128, 768, 769 and 1025; message 130 has no branch. `src/libssc-common-private.h:30-37` has no constant for it either. The pending task keeps `ssc_common_wait_sync_context()` in the default main context with no timeout, so the caller hangs.

Payload `08 03` is protobuf field 1 varint 3. In Qualcomm's `sns_std.proto`, message 130 is `SNS_STD_MSGID_SNS_STD_ERROR_EVENT` and error 3 is `SNS_STD_ERROR_INVALID_TYPE`. Any sensor or request that the firmware rejects this way leaves `*_open_sync()` pending; handling 130 by failing the matching pending task with a GError would surface the firmware error instead of hanging.

Assisted-by: pi coding agent (LLM)
