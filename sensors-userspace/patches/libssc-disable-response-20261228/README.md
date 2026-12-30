# libssc disable 应答 0x11 检查 — 补丁草稿与 QEMU mock 对照（2026-12-28）

状态：**草稿/备料；未外发、未部署、未上机**。真机 disable 非零 0x11 **未证实**（前一份报告 21/21 次真机 disable 的 SSC Response 均为 0）。本目录只存档补丁与 host-only 测试，不改在役件、不改既有报告/证据。

基线：PR [#143](https://codeberg.org/DylanVanAssche/libssc/pulls/143) HEAD `3b90734dfee3207632d0450d044b8e5aecd4a4c9`（`src`/`meson.build` 未改）。

## 补丁

| 文件 | 内容 |
|---|---|
| `0001-client-check-ssc-response-status-for-disable.patch` | `src/libssc-client.c`：`ssc_client_send()` 把 `message_id` 存入 GTask 的 task data；`request_ready()` 先保持原有 QMI 错误传播，随后仅当 `message_id == SSC_MSG_REQUEST_DISABLE_REPORT` 时读取可选 SSC Response TLV（0x11）：缺失按兼容成功；值为 0 成功；非零返回 `SSC_CLIENT_ERROR_DISABLE_RESPONSE` GError，消息含十进制数值（`SSC disable request failed: response N`）。`src/libssc-client-private.h` 增加该私有错误码；`meson.build` 把 libqmi 最低版本由 `1.33.4` 提到 `1.34`（`qmi_message_ssc_control_output_get_response()` Since 1.34）。 |

未改 discovery/attributes/open 的应答与事件处理，未引入固定延时，未把 message 130 当作 disable 应答。

## Host 验证（QEMU mock，零设备动作）

- 复跑入口：`replay.sh`（环境变量 `LIBSSC_SRC` 源树、`LIBSSC_BUILD` 打过补丁的 Meson 交叉构建、`QEMU_SYSROOT` Debian arm64 sysroot；可选 `LIBSSC_BASE_BUILD` 为未打补丁的 PR HEAD 构建做阴性对照）。
- 用例：`mock-disable.py` 沿用 `scripts/libssc-pr143-close/mock-close.py` 的 QRTR mock 方式，固定 14 个 case：`absent`、`success`、`ssc-failure`（0x11=1）、`ssc-failure-7`（0x11=7）、`qmi-failure`、`qmi-failure-response`、`early-130`、`late-130`、`early-130-failure`、`late-130-failure`、`duplicate-reply`、`duplicate-reply-failure`、`discovery-response-nonzero`、`enable-response-nonzero`。探针 `close-probe.c` 只调用公共加速度计 API，`G_DEBUG=fatal-criticals` 下运行。
- 结果（`artifacts/mock-disable.txt`）：打补丁后 14/14 × 3 轮 PASS；未打补丁阴性对照 14/14 × 3 轮按“忽略 0x11”的旧期望 PASS，其中 0x11=1/7 均返回 `ok=1`、而补丁后返回 `ok=0 domain=ssc-client code=2 error=...response 1/7`。QMI 失败两版均保留 `qmi_protocol_error_quark code=3`。
- 回归（`artifacts/upstream-tests.txt`）：补丁构建跑上游 7 个 mock 测试二进制 16/16 ok（覆盖 discovery/open/close 基本路径与 0x11 缺失兼容）。

## Local-only upstream handoff (2026-12-28)

- The original evidence patch remains based on commit `55bcc5d3db676c88fe3376fc7d6e3da3a3729192` and is intentionally unchanged: `0001-client-check-ssc-response-status-for-disable.patch`.
- A separate local-only upstream branch, `xuqianhui/disable-response-0x11-20261228`, is based on PR #143 HEAD `3b90734dfee3207632d0450d044b8e5aecd4a4c9` and has commit `1462ad88f0a35625f319327990b591aa5a197194` (with `Signed-off-by` and `Assisted-by`). It was not pushed.
- The format-patch for that amended local commit is kept separately at `../../drafts/libssc-upstream-20261224/libssc-disable-response-20261228/0001-client-check-ssc-response-status-for-disable.patch`; it must not replace the original evidence patch.
- English title/body draft (including before/after readings, AI disclosure, and a Signed-off-by placeholder) is at `../../drafts/libssc-upstream-20261224/libssc-disable-response-20261228.md`.
## 复跑命令（仓根或本目录）

```bash
# 需要宿主 aarch64-linux-gnu-gcc、qemu-aarch64、QRTR 与 libqrtr；
# 构建目录的 mocking/ssc_server/qrtr/_build/lib/libqrtr.so 需存在。
LIBSSC_SRC=/tmp/libssc-disable-src \
LIBSSC_BUILD=/tmp/libssc-disable-build \
LIBSSC_BASE_BUILD=/tmp/libssc-disable-base-build \
QEMU_SYSROOT=/tmp/libssc-deb-20261228/sysroot \
REPEATS=3 bash replay.sh
```

原 `/tmp/b34-fix/sysroot` 已断链；使用该路径会在编译 `close-probe.c` 时失败，不能作为当前复跑环境。

完整说明与边界见 [报告](../../reports/libssc-disable-response-20261228.md)。
