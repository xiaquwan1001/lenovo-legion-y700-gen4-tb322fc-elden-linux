# iio-sensor-proxy · 独立 libssc CI · Draft !422（2026-12-29 UTC）

**1 次新分支推送，1 个 [Draft !422](https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/merge_requests/422)，2 条流水线均失败。** [MR 流水线](https://gitlab.freedesktop.org/xuqianhui/iio-sensor-proxy/-/pipelines/1832873)中普通 trixie 两轮各 21/21，libssc 正确调用安装后的 mock，但 QIPCRTR 探测退出 77，未进入 Meson 测试。[push 流水线](https://gitlab.freedesktop.org/xuqianhui/iio-sensor-proxy/-/pipelines/1832872)两项在取源码前均被权限检查拒绝。[4 个 job 回读与日志摘录](../../reports/artifacts/iio-ci-ssc-server-20261229/mr/pipelines.json)。

12:12 UTC 按用户许可在 [!421 留言](https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/merge_requests/421#note_3881798)，附 !415 同类日志、基线对照及 QRTR 问题；未改 !421，未在 !415 重复评论。[回读](../../reports/artifacts/iio-ci-ssc-server-20261229/reply/readback.json)与[正文](../iio-442-mr-20261229/ci-comment.md)一致；[投前门禁](../../reports/artifacts/iio-ci-ssc-server-20261229/reply/preflight.json) 17 PASS / 3 WARN / 0 FAIL，[投后 U22](../../reports/artifacts/iio-ci-ssc-server-20261229/reply/postflight.json) 通过。无 reviewer 待答；U13 无 thread、U10 不代签、U15 不代填复核人。

## 改动与证据

- [最小补丁](../../patches/iio-ci-ssc-server-20261229/0001-ci-run-installed-ssc-server.patch)只改 `.gitlab-ci.yml` 一处 job（+2/−5）：用已安装的 `ssc-server` 包裹 `meson dist` 与 `meson test`，不继续后台启动旧路径。不改 runner 权限，不跳过测试，不引入虚拟机或延长超时。无 !415、!421 源码改动。
- [新一轮本地日志及命令](../../reports/artifacts/iio-ci-ssc-server-20261229/local.txt)：使用 YAML 原依赖（trixie amd64，软件包镜像改为 USTC）、[libssc cbc71759](https://codeberg.org/DylanVanAssche/libssc/commit/cbc717593c6f7b8c3c1c8cf7530803e750ed3e65)，重新构建。QRTR 可用且无其他服务，master + 候选、再叠加 !415 源码差量各跑一次，均 dist 25/25 + test 25/25；compass/light 实际执行，accel/proximity 保留上游 unittest skip。独立网络命名空间返回 77，模拟命令 `exit 23` 返回 23。首次负对照以只读挂载重装 libssc，Meson 无法写 install log（errno 30）；改为可写构建目录后才执行上述两个探针。远端退出码与本地隔离对照相同，具体环境限制未证实。[远端结果及 QEMU 对照](../../reports/iio-442-ci-421-20261229.md)。
- [查重](dedup.json)：379 issues、185 MRs、8 分支，全历史；复用当日未变化已关闭/合入文件清单，其余 23 份 diff 重新拉取。首次 U20 因 3 个关闭的空 diff 拒绝，逐一回读 !32/!286/!404 确为空，单列，182 个有差量。唯一开放重叠 !378 只增 `python3-packaging`。另查 [libssc](libssc-scan.json)。[MR 投前门禁](../../reports/artifacts/iio-ci-ssc-server-20261229/mr/preflight.json) 19 PASS / 3 WARN / 0 FAIL（U4 单独提的理由、U10 正文无个人署名、U15 未填人工复核）。投前 [24 h 频率](flood.json)：1 MR、1 评论。

## 12:24 UTC 投递与回读

[提交说明底稿](commit-message.txt) · [标题](mr-title.txt) · [正文](mr-description.md) · [MR 回读](../../reports/artifacts/iio-ci-ssc-server-20261229/mr/readback.json) · [投后门禁](../../reports/artifacts/iio-ci-ssc-server-20261229/mr/postflight.json) 20 PASS / 3 WARN / 0 FAIL，U22 通过。

原样推送 [427c5ded](https://gitlab.freedesktop.org/xuqianhui/iio-sensor-proxy/-/commit/427c5ded9b626f28e3f5a228d8fe03e097c11daa) 到 fork 的 `ci-run-installed-ssc-server`，目标 `hadess/iio-sensor-proxy:master`。签署前测试版 `c72607e8` 与发布版父提交 `ca0d5b08`、已测 tree `ba068e14a40b4a916377a42d3bc1949da41b709c` 相同；提交说明只多已有签署行，匹配作者及提交者。未代签，未向 MR 正文复制个人署名。远端 1 提交、1 文件，提交说明、差量和正文与本地一致。

[libssc job](https://gitlab.freedesktop.org/xuqianhui/iio-sensor-proxy/-/jobs/120408324) 在创建服务和执行测试前退出，未检验 !415 启动竞态。保留失败，不把 77 当成功。已在 !421 询问可用的 QRTR runner；未重试，未向 !415 或 !421 追加相同问题。
