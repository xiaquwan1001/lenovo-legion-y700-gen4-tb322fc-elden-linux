# libssc PR #143 后续：disable 应答 0x11 检查补丁草稿与 QEMU mock 对照（2026-12-28）

**补丁后 QEMU mock 14/14 用例 × 3 轮 PASS（本轮接手复跑）；未打补丁阴性对照 3/3 轮复现 0x11=1 被忽略（`close_sync` 返回 `ok=1`），补丁后同一用例 3/3 返回 `ok=0 domain=ssc-client code=2 error=SSC disable request failed: response 1`；QMI 失败 3/3 仍保留 QMI GError；上游 mock 7 个测试二进制 16/16 ok。零设备动作、零外发、未部署；真机 disable 非零 0x11 仍未证实。原始证据补丁保持 commit `55bcc5d`; 独立待发本地 commit 为 `1462ad8`，未 push。**

## 依据与边界

- 依据：[上轮真机/mock 报告](libssc-pr143-close-followup-20261228.md) §「建议后续独立测试」与 [维护者追问备稿](../drafts/libssc-upstream-20261224/pr-143-close-followup-20261228.md)。
- 基线：PR #143 HEAD `3b90734dfee3207632d0450d044b8e5aecd4a4c9`。原始证据补丁文件保持已有 format-patch（commit `55bcc5d3db676c88fe3376fc7d6e3da3a3729192`）；未改在役 libssc、未改既有报告/证据/artifacts、未写 `.sealing_reports`。
- 独立本地上游分支：`xuqianhui/disable-response-0x11-20261228`，commit `1462ad88f0a35625f319327990b591aa5a197194`，仅在 `/tmp/libssc-disable-src`，未 push；对应 format-patch 单独放在 `drafts/libssc-upstream-20261224/libssc-disable-response-20261228/`。
- 边界：仅 host-only（qemu-aarch64 + QRTR mock）；未上平板、未跑 `device-ctl`/ssh/fastboot；未 push/MR/comment/邮件。真机非零 0x11 目前只有 mock 复现，**未证实**。
- 环境：原复跑记录使用 `/tmp/b34-fix/sscbuild/cross.ini` + `/tmp/b34-fix/sysroot`（GLib 2.84.4、libqmi 1.36.0）；该 sysroot 现已断链。本轮改用可用 overlay `/tmp/libssc-deb-20261228/sysroot`，依赖版本不变。


本轮接手复核（2026-12-28 20:56–21:00 CST）：使用可用 overlay sysroot `/tmp/libssc-deb-20261228/sysroot`（GLib 2.84.4、libqmi 1.36.0）运行 `replay.sh`，得到 `PASS mode=new cases=14 repeats=3` 与 `PASS mode=old cases=14 repeats=3`；随后重新运行 7 个上游 mock 二进制，合计 16/16 ok、全部 rc=0。原命令中的 `/tmp/b34-fix/sysroot` 当前为断链 sysroot，首次复跑在编译 `close-probe.c` 时因 `glib-object.h` 不可达 rc=1；该失败已保留为环境残余，不代表补丁失败。


补丁 [0001-client-check-ssc-response-status-for-disable.patch](../patches/libssc-disable-response-20261228/0001-client-check-ssc-response-status-for-disable.patch)：

1. `ssc_client_send()` 将 `message_id` 存入 GTask task data（私有内部任务），不改公开 API。
2. `request_ready()` 先执行原有 `qmi_client_ssc_control_finish()` 与 `qmi_message_ssc_control_output_get_result()` 检查，QMI 错误原样传播。
3. 仅对 `SSC_MSG_REQUEST_DISABLE_REPORT`（10）调用 `qmi_message_ssc_control_output_get_response()` 读取可选 Response TLV（0x11）：
   - 缺失（FALSE）→ 兼容旧固件，按成功；
   - 存在且为 0 → 成功；
   - 存在且非零 → `SSC_CLIENT_ERROR_DISABLE_RESPONSE`（私有 `ssc-client` domain），消息带十进制数值 `SSC disable request failed: response N`。
4. 其他请求（discovery 512、attributes 1、enable 513/514）保持原事件/应答处理；不引入固定延时；不把 message 130 当 disable 应答。
5. `meson.build` 的 `libqmi_version` 从 `1.33.4` 提到 `1.34`（get_response 的 Since 版本）。

补丁在未打补丁的 PR HEAD 树上 `git apply --check` rc=0。

## QEMU mock 对照结果

证据：[artifacts/mock-disable.txt](../patches/libssc-disable-response-20261228/artifacts/mock-disable.txt)（完整 3 轮输出）；探针/mock 源码与复跑脚本在同目录。

| 用例 | 打补丁后（3/3） | 未打补丁阴性对照（3/3） |
|---|---|---|
| 0x11 缺失 (`absent`) | TRUE，无错 | TRUE，无错 |
| 0x11=0 (`success`) | TRUE，无错 | TRUE，无错 |
| 0x11=1 (`ssc-failure`) | `ok=0` `ssc-client` code=2，message 含 `response 1` | **`ok=1` 无错（遗漏）** |
| 0x11=7 (`ssc-failure-7`) | `ok=0` code=2，message 含 `response 7` | **`ok=1` 无错（遗漏）** |
| QMI 失败 (`qmi-failure`) | `qmi_protocol_error_quark` code=3 `QMI protocol error (3): 'Internal'` | 同左 |
| QMI 失败且 0x11=1 (`qmi-failure-response`) | 仍为 QMI 错误（QMI 检查优先） | 同左 |
| 130 早于成功应答 | 顺序 `130 → Result → Response=0 → RETURN ok=1` | 同左 |
| 130 晚于成功返回 | 顺序 `Result → Response=0 → RETURN ok=1 → 130`（返回耗时约 1 ms，130 在 mock 延迟 100 ms 后到达，未等待） | 同左 |
| 130 早于失败应答 (0x11=1) | 顺序 `130 → Result → Response=1 → RETURN ok=0` response 1 | `ok=1` |
| 130 晚于失败返回 (0x11=1) | `Result → Response=1 → RETURN ok=0 → 130` | `ok=1 → 130` |
| 重复应答 (成功 0x11=0 ×2) | trace 见两条应答，仅一次 `RETURN ok=1`；`G_DEBUG=fatal-criticals` 无 critical | 同左 |
| 重复应答 (先 0x11=1 后 0x11=0) | 仅一次 `RETURN ok=0` response 1；无第二次完成 | `RETURN ok=1` |
| discovery 应答 0x11=1 | open 成功，close 成功（仅 disable 检查） | 同左 |
| enable 应答 0x11=1 | open 成功，close 成功（仅 disable 检查） | 同左 |

- 130 早到的用例，mock 在应答前 sleep 0.1 s 以确保 130 先送达客户端，因此 `close_sync` 耗时约 101 ms（等的是应答）；晚到用例返回耗时约 1 ms 且 `RETURN` 在 130 之前，未加固定延时。
- 重复应答用例在 `G_DEBUG=fatal-criticals` 下运行，未出现 GTask 重复完成 critical。

## 上游测试不回归

补丁构建跑 `/tmp/libssc-disable-build` 上游 mock 测试（`artifacts/upstream-tests.txt`）：`tests-general` 4/4、`tests-accelerometer` 3/3、`tests-proximity` 2/2、`tests-light` 2/2、`tests-compass` 2/2、`tests-magnetometer` 2/2、`tests-no-service` 1/1，共 **16/16 ok**（覆盖 discovery/open/close 基本路径与 0x11 缺失兼容）。

## 复跑

构建目录需含生成的 mock 与 `mocking/ssc_server/qrtr/_build/lib/libqrtr.so`（与上轮 PR #143 复跑前提一致）。从仓根：

```bash
cd sensors-userspace/patches/libssc-disable-response-20261228
LIBSSC_SRC=/tmp/libssc-disable-src \
LIBSSC_BUILD=/tmp/libssc-disable-build \
LIBSSC_BASE_BUILD=/tmp/libssc-disable-base-build \
QEMU_SYSROOT=/tmp/libssc-deb-20261228/sysroot \
REPEATS=3 bash replay.sh
```

原 `/tmp/b34-fix/sysroot` 已断链；使用该路径会在编译 `close-probe.c` 时失败，不能作为当前复跑环境。


本次实测配置：源树 `/tmp/libssc-disable-src`（补丁提交 `55bcc5d`）与 `/tmp/libssc-disable-base`（`3b90734`）均从 PR HEAD 干净树创建；构建 `/tmp/libssc-disable-build`（`libssc.so.2` sha256 `f51eeb4371527cdbfeb375f37c0cf952133c41969d0380c9ebb8908e14f50021`）与 `/tmp/libssc-disable-base-build`（`647aa7fdb61a2db53729703f3e9a1e373721bcb042365bd920d6e1b41a28ddab`）。另用既有 `/tmp/libssc-review143-test/build-review`（sha256 `6aff4333…`）复跑上轮 `scripts/libssc-pr143-close/replay.sh`，6 项行为与归档 `reports/artifacts/libssc-pr143-close-20261228/mock-close.txt` 一致，确认基线环境未漂移。

## 未证实与后续

- 真机 disable 返回非零 0x11 仍未观察到；本补丁只在 mock 验证了客户端会报错并带数值。
- 未在 libqmi <1.34 环境构建；补丁已将 meson 最低版本提到 1.34（宿主实际 1.36.0，平板 1.38.0）。
- 补丁保持草稿状态，是否作为独立提交/PR 由维护者与本人决定；未外发。
