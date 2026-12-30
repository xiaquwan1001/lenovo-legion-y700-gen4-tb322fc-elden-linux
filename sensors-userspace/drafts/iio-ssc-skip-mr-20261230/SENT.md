# SENT — iio-sensor-proxy !424（SSC 跳过计数，2026-12-30 UTC）

| 项 | 值 |
|---|---|
| MR | [!424](https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/merge_requests/424)（opened，非 Draft） |
| 创建时间 | 2026-12-30T08:46:14.612Z（API 201，在 fork 项目 `29553` 指定 `target_project_id=5287` 创建；直接对 `5287` POST 返回 403） |
| 源分支 | `xuqianhui/iio-sensor-proxy` · `ssc-skip-counting` · `cd923d1aac3d181f9100985ea6f7c659e9355c51`（无 `Signed-off-by`；按用户 2026-12-30 指示，fdo 非内核线不要求签名） |
| 目标 | `hadess/iio-sensor-proxy` · `master`（`6715cb6c931d1d832a0194aaf9b37803207719ae`） |
| 草稿/回读 | 标题与正文逐字一致（`mr-readback.json`：`title_match=true`、`description_match=true`） |
| 预检 | `receipts/preflight.json` 18 PASS / 5 WARN / 0 FAIL（U12 项目级 advisory），`upstream-gate verify` PASS |
| 发后 | `../reports/artifacts/iio-ssc-skip-mr-20261230/postflight.json` 18 PASS / 5 WARN / 0 FAIL，U22 posted body 一致 |
| 台账 | `upstream-gate record` 已写入 `~/.pi/agent/state/upstream-gate/records.tsv` |
| 证据 | `../reports/artifacts/iio-ssc-skip-mr-20261230/{push.txt,mr-create.json,mr-readback.json,posted-body.txt}` |
| CI | MR 流水线 [1833572](https://gitlab.freedesktop.org/xuqianhui/iio-sensor-proxy/-/pipelines/1833572) **success**：普通 job 120475856，libssc job 120475857；后者 22 OK / 4 SKIP（四个 SSC 测试 `exit status 77`），日志 `../reports/artifacts/iio-ssc-skip-mr-20261230/job-120475857.log` |
