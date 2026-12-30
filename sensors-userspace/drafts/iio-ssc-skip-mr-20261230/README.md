# iio-sensor-proxy #443 · SSC 跳过计数 MR（2026-12-30 UTC）

**已外发：[!424](https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/merge_requests/424)（opened，非 Draft）。** Guido（`agx`）在 [#443](https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/work_items/443) 回复支持：`Marking skipped tests as skipped would be good.`（note 3882868，2026-12-30T07:00:43Z）；用户随后授权外发与推送。按用户指示，fdo 非内核上游不要求 `Signed-off-by`，签名是内核线专有的；本次未签署直接推送。

## 投递

- 分支：`xuqianhui/iio-sensor-proxy` · `ssc-skip-counting` · `cd923d1aac3d181f9100985ea6f7c659e9355c51`（无 `Signed-off-by`）
- 基线：master `6715cb6c931d1d832a0194aaf9b37803207719ae`；树 `6919babdaaa506d85cfb68c9c52a55147aa29cb8` 与前轮验证树一致
- 改动：`tests/ssc-test.py` +12/−1（`sensors-userspace/patches/iio-ssc-skip-20261230/meson-only-v2.patch`）
- MR 标题 / 正文 / commit 说明：`mr-title.txt`、`mr-description.md`、`commit-message.txt`
- 投递与回读：[SENT.md](SENT.md)、`../reports/artifacts/iio-ssc-skip-mr-20261230/{push.txt,mr-create.json,mr-readback.json,posted-body.txt}`
- 门禁：预检 `receipts/preflight.json` 18 PASS / 5 WARN / 0 FAIL（U4/U10/U12×2/U15，U12 项目级 advisory）；发后 `postflight.json` 同结果，U22 posted body 一致；`record` 已记账
- 查重/频率/通道：`../reports/artifacts/iio-ssc-skip-mr-20261230/{dedup,flood,channel}.json`（380 issues / 187 MRs / 8 分支，无同题件）

## 主机验证（同一树 `6919babd`）

- 新跑无 QRTR：Trixie（Python 3.13.5 Meson 1.7.0）与 Forky（Python 3.14.11 Meson 1.12.1）均 22 OK / 4 SKIP，四个 `Tests.test_ssc_*` 均 `SKIP exit status 77`；日志 `../reports/artifacts/iio-ssc-skip-mr-20261230/{trixie,forky}-nossl.log`
- 有 QRTR 对照（Forky，前轮同树）：24 OK / 2 SKIP；注入 `test_ssc_light` 失败：23 OK / 2 SKIP / 1 FAIL，job 退出 1（`../reports/artifacts/iio-421-integration-20261230/compat.txt`）
