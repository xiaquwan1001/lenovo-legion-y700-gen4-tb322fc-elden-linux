# Codeberg / libssc 投递包（issue #141 回复 + PR）— 已发送

状态（2026-12-27）：**PR [#143](https://codeberg.org/DylanVanAssche/libssc/pulls/143) 已创建（open）**；issue #141 回复已发（comment `30815876`，并追加 `30815915` 回应维护者 LLM 约束提醒）。fork 分支 `xuqianhui:fix-message-130`（`f80b7e8`/`3b90734`）为 PR 来源。以下草稿/门禁保留作存档。

## 1. Codeberg 本轮需要上报什么

仓库：`DylanVanAssche/libssc`（Codeberg）。**不新开 issue**；现有 issue #141 已含 adamw 的质疑和 Dylan 的邀请（`issue-141-thread.txt` 为线程原文）。

| 件 | 落点 | 草稿/材料 |
|---|---|---|
| issue #141 回复 | https://codeberg.org/DylanVanAssche/libssc/issues/141 | `issue-141-reply-draft.md`（9 行 / 1101 字符） |
| PR（代码 + mock 测试） | 基于 `main` `61d3f467` 新分支 | 标题 = `pr-141-description.md` 第 1 行；正文 = 第 3 行起；补丁 = `../../patches/libssc-message130-20261227/0001-*.patch`、`0002-*.patch` |

回复要点：514 on-change 是有意构造固件拒绝路径，不是声称 accel 支持 on-change；bug 是 `report_received()`（`src/libssc-sensor.c:277`）无 message 130 分支导致 `open_sync()` 挂死；补丁把 pending task 以 `SSC_SENSOR_ERROR_FIRMWARE` 失败；附真机与 mock 测试结果。

本轮**不上报**：
- sample-rate / stream-type 可配置能力缺口（证据不足：低 rate 请求被固件忽略、attributes 完整 rate 列表未取到、无功耗实测；且属另一主题，不夹带进本 PR）。
- iio-sensor-proxy 两条评论属 GitLab/freedesktop，已发并归档，不在 Codeberg 范围。

## 1.1 已推送的 fork 分支（2026-12-27）

- fork：`xuqianhui/libssc`（`git@codeberg.org:xuqianhui/libssc.git`），基于 upstream `main` `61d3f46`
- 新分支：`fix-message-130`
- 提交：`f80b7e8` sensor: fail pending task on firmware error event；`3b90734` mocking: add test for firmware error event
- 创建 PR 页面：https://codeberg.org/DylanVanAssche/libssc/compare/main...xuqianhui:fix-message-130
- 页面选择：合并到 `DylanVanAssche:main`，拉取自 `xuqianhui:fix-message-130`；标题/正文按 `pr-141-description.md` 润色后提交。
- 状态：已 push。PR 已创建：https://codeberg.org/DylanVanAssche/libssc/pulls/143（2026-12-27T05:12:53+01:00，open）；issue #141 回复已发（comment `30815876` / `30815915`）。

## 2. 补丁与证据

- `0001-sensor-fail-pending-task-on-firmware-error-event.patch`：`data/ssc-common.proto` 新增 `SscErrorEvent`；`src/libssc-common-private.h` 新增 message 130 与错误码；`src/libssc-sensor.c` 在 `report_received()` 处理 130（传感器/SUID/未发现阶段匹配）并以 `SSC_SENSOR_ERROR_FIRMWARE` 完成 pending task；`src/libssc-sensor.h` 新增错误码。
- `0002-mocking-add-test-for-firmware-error-event.patch`：mock server `enable_error` 支持、新增 `sensor-firmware-error.json`、`tests/general.c` 新增 `/libssc/sensor/firmware-error`。
- 干净树 apply 检查（`/tmp/libssc-fork` @ `61d3f46`）：两枚均 `git apply --check` OK。
- Host 验证：交叉编译 aarch64 + `qemu-aarch64` + host `ssc-server`，7 个测试二进制共 16 个用例全过；新增 `ok 4 /libssc/sensor/firmware-error`。
- 真机验证（TB322FC/SM8750P，2026-12-27）：强制 514 on-change 得到 message 130 / payload `0803`，`open_sync` 立即返回 `Sensor firmware error: invalid type (3)`（`ssccli` rc=253，即 -3），不再超时 rc=124；continuous 对照正常出数 rc=0；临时库/CLI 已清理，系统文件未变。
- 证据目录：`../../patches/libssc-message130-20261227/artifacts/`（`host-tests-summary.txt`、`device-test-onchange.log`、`device-test.sh`、`device-baseline.txt`、`device-after-cleanup.txt`）。

## 3. 门禁状态（2026-12-27T03:52Z 生成，TTL 4h）

- `receipt-issue-141-reply.json`：reply rc=0，19 PASS / 1 WARN(U10 无 Signed-off-by，回帖惯例接受) / 0 FAIL / 0 SKIP。
- `receipt-pr-141.json`：pr rc=0，20 PASS / 1 WARN(U10 无 Signed-off-by，补丁 commit 已有 Signed-off-by) / 0 FAIL / 0 SKIP。
- 注意：发前若草稿一字节改动或超过 TTL，须重跑 gate 并用 `upstream-gate verify` 确认；Codeberg 无专用 channel 选项，沿用 issue 首次投递口径 `--channel gitlab`。命令见 `sensors-userspace/patches/libssc-message130-20261227/README.md`与 receipt 内的 `channel=gitlab`。

重跑示例（在仓根）：

```sh
CPG_MAIL_AUDIT=$PWD/kernel/upstream/scripts/mail-style-audit.py upstream-gate check \
  --channel gitlab --kind reply --repo DylanVanAssche/libssc \
  --draft sensors-userspace/drafts/libssc-upstream-20261224/issue-141-reply-draft.md \
  --thread sensors-userspace/drafts/libssc-upstream-20261224/issue-141-thread.txt \
  --dedup-evidence sensors-userspace/drafts/libssc-upstream-20261224/dedup.json \
  --channel-evidence sensors-userspace/drafts/libssc-upstream-20261224/channel.json \
  --flood-evidence sensors-userspace/drafts/libssc-upstream-20261224/flood.json \
  --placement "libssc: message 130 error event should complete pending sensor task" \
  --motivation "open_sync hangs forever instead of returning firmware error" \
  --reuse "src/libssc-sensor.c report_received task completion; src/libssc-common-private.h message IDs" \
  --attach-decision "attach:https://codeberg.org/DylanVanAssche/libssc/issues/141" \
  --topic-count 1 --reviewed-by "xuqianhui (author)" \
  --env "libssc 0.4.4-2.1 / main 61d3f467, Debian sid arm64, SM8750P Lenovo TB322FC" \
  --repro "force enable report 514 on continuous icm4x6xa accelerometer; firmware returns message 130 payload 0803" \
  --changes "reply to issue #141 with patch and device/mock test results" \
  --attribution-evidence "device log shows Message 130 payload 0803 and open_sync returns SSC_SENSOR_ERROR_FIRMWARE (invalid type 3); test /libssc/sensor/firmware-error ok 4" \
  --receipt-file sensors-userspace/drafts/libssc-upstream-20261224/receipt-issue-141-reply.json
```

PR 同理，`--kind pr --draft .../pr-141-description.md --files-changed 9 --changes "handle SSC message 130 error event and add mock-server test" --receipt-file .../receipt-pr-141.json`。

## 4. 人工门 / 用户润色发送顺序

> **维护者约束**：Dylan 在 issue #141 明确要求 PR 与 issue 由人类撰写并测试，且 Codeberg 不接受 LLM projects（见 `issue-141-thread.txt`）。当前草稿保留仓通用 `Assisted-by` 披露行；发送前请由用户自己改写润色、逐句理解，并决定披露行的最终措辞（本仓规则与维护者要求冲突时以用户裁定为准）。

1. **用户润色两份正文**：改成自己的话，确认能口述每处改动为什么；在回复里可补 PR 链接/编号（当前写 "in the PR"）。
2. **用户复跑**：在干净 `main` `61d3f46` 上 `git am` 两枚补丁 → `meson setup _build && meson compile -C _build` → 跑 host mock 测试（7 个二进制/16 用例）；设备上可复跑 `device-test.sh`（或确认已归档证据）。确认 commit 的 `Signed-off-by` 与邮箱。
3. **先开 PR 再回帖**（或回帖内补链接）：fork/新分支 push 两枚 commit，PR 标题与正文按 `pr-141-description.md`；不要把补丁里的测试钩子/本地路径/Bazel 式私有内容带进去。
4. **发前重跑 gate receipt**（TTL 4h 且绑定 `draft_sha256`），确认 `rc=0`。
5. **发后回读**：GET issue #141 评论与 PR 正文比对草稿；更新本目录 `SENT.md`、`upstream-gate record` 台账，并在需要时更新 `../../patches/libssc-message130-20261227/README.md` 状态。

## 5. 不要外扩的未证实项

补充证据见 `../../reports/libssc-message130-evidence-supplement-20261227.md`（2026-12-27）。

- `0802` 错误码只在前序报告正文出现；扩充检索（12-24 artifacts、仓内定向目录、git 历史、宿主 /tmp、pi 缓存、设备 journal）仍无原始日志，别在 PR/回复里当作已证实（现有草稿只引用已证实的 `0803`）。
- accel attributes 完整 rate 列表已证实：只读 GET_ATTRIBUTES 为 `25, 50, 100, 200, 400 Hz`（最低 25 Hz）；低 rate（5/1 Hz）请求被忽略（实测仍 ≈25 Hz），仍不要宣称可降频。
- 无功耗实测；不要把 message 130 修复说成省电修复。
- accel on-change 被拒只证明本机固件行为，不要说成通用所有传感器；ALS 自然 on-change 另有用例。
