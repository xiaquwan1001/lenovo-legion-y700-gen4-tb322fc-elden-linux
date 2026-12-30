# iio-sensor-proxy #443 · SSC 跳过计数（2026-12-30 UTC）

**已外发 [!424](https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/merge_requests/424)（opened，非 Draft，2026-12-30T08:46:14Z）。** Guido（`agx`）在 [#443](https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/work_items/443) 回复「Marking skipped tests as skipped would be good.」（note 3882868，07:00:43Z）。按用户指示，fdo 非内核上游不要求 `Signed-off-by`，签名只属内核线；提交 `cd923d1a` 未签名。投递详情见 [SENT](../drafts/iio-ssc-skip-mr-20261230/SENT.md)。

## 投递与门禁

- 候选/分支：`cd923d1aac3d181f9100985ea6f7c659e9355c51`（`ssc-skip-counting`，基于 master `6715cb6c`），树 `6919babdaaa506d85cfb68c9c52a55147aa29cb8` 与前轮 v2 验证树一致；仅改 `tests/ssc-test.py`（+12/−1）。
- 回读：标题与正文逐字一致（[mr-readback.json](../reports/artifacts/iio-ssc-skip-mr-20261230/mr-readback.json)）；[push.txt](../reports/artifacts/iio-ssc-skip-mr-20261230/push.txt)、[mr-create.json](../reports/artifacts/iio-ssc-skip-mr-20261230/mr-create.json)。
- 门禁：预检 [preflight.json](../drafts/iio-ssc-skip-mr-20261230/receipts/preflight.json) 18 PASS / 5 WARN / 0 FAIL；发后 [postflight.json](../reports/artifacts/iio-ssc-skip-mr-20261230/postflight.json) 同结果且 U22 posted body 一致；`upstream-gate record` 已记账。WARN 为 U4、U10（无签署）、U12×2（项目级 advisory）、U15。
- 全量查重（380 issues / 187 MRs / 8 分支，state=all，不限时间，文件级）：[dedup.json](../reports/artifacts/iio-ssc-skip-mr-20261230/dedup.json)；[flood.json](../reports/artifacts/iio-ssc-skip-mr-20261230/flood.json)、[channel.json](../reports/artifacts/iio-ssc-skip-mr-20261230/channel.json)。
- CI：MR 流水线 [1833572](https://gitlab.freedesktop.org/xuqianhui/iio-sensor-proxy/-/pipelines/1833572) **success**（两 job 均成功）；libssc job [120475857](https://gitlab.freedesktop.org/xuqianhui/iio-sensor-proxy/-/jobs/120475857) 日志确认四个 `Tests.test_ssc_*` 均 `SKIP exit status 77`，汇总 22 OK / 0 FAIL / 4 Skipped（[日志](../reports/artifacts/iio-ssc-skip-mr-20261230/job-120475857.log)、[jobs](../reports/artifacts/iio-ssc-skip-mr-20261230/pipeline-jobs.json)）。

## 验证

同一树 `6919babd` 在无 QRTR 容器重新构建（libssc 固定源码树，`--network=none`）：

| 环境 | 结果 | 证据 |
|---|---|---|
| Trixie · Python 3.13.5 · Meson 1.7.0 | 22 OK / 4 SKIP，四个 SSC 测试 `exit status 77` | [trixie-nossl.log](../reports/artifacts/iio-ssc-skip-mr-20261230/trixie-nossl.log) |
| Forky · Python 3.14.11 · Meson 1.12.1 | 22 OK / 4 SKIP，四个 SSC 测试 `exit status 77` | [forky-nossl.log](../reports/artifacts/iio-ssc-skip-mr-20261230/forky-nossl.log) |
| Forky 有 QRTR（前轮同树） | 24 OK / 2 SKIP | [compat.txt](../reports/artifacts/iio-421-integration-20261230/compat.txt) |
| 注入 `test_ssc_light` 失败（前轮同树） | 23 OK / 2 SKIP / 1 FAIL，job 退出 1 | 同上 |

## 边界

- 未改 mock 启动、QRTR 策略、!421 或 #442 内容；未在 #443 追加评论。
- 按用户指示更新 `AGENTS.md`：DCO/`Signed-off-by` 约束仅内核线或明确要求 DCO 的仓，fdo 非内核上游不要求签名。
