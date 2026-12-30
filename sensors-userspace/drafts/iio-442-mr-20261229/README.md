# iio-sensor-proxy #442 MR 备料（2026-12-29）

**2026-12-29 10:39 UTC：本人认可并允许提交，已开 [Draft !421](https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/merge_requests/421)，关联 [#442](https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/work_items/442)。** [首次回读](mr-readback.json)确认正文、目标 master、1 提交、1 文件均一致。12:12 UTC 按用户许可补充 [CI 对照评论](https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/merge_requests/421#note_3881798)，已[回读一致](../../reports/artifacts/iio-ci-ssc-server-20261229/reply/readback.json)。

- 外发时本地分支已 amend 至 `2fa11b7f818beb6817822e6ffe7038e7889bb24c`，与下方原候选同父、同树，提交说明只多了已有署名。原样推送该对象，远端提交说明回读一致，未代签、未向正文复制签署行。未代填人工逐字复核声明。
- [投前门禁](receipt-mr-approved.json)：21 PASS / 2 WARN（U10 正文无签署、U15 未填复核人）/ 0 FAIL，U22 通过。非内核不再仅凭 MR 类型推定强制 DCO；内核与显式 `--dco` 仍强制，自测 56/56。
- [MR 流水线 1832823](https://gitlab.freedesktop.org/xuqianhui/iio-sensor-proxy/-/pipelines/1832823)：普通 trixie 通过，libssc 失败，日志有 `./ssc-server: No such file or directory`、`QRTR bus unavailable`，compass/light 启动等待 10 s 超时。另一次分支 push 流水线 1832822 两项均报 curl 404。[首次回读](../../reports/artifacts/iio-442-mr-20261229/ci-421.json)；[后续对照](../../reports/iio-442-ci-421-20261229.md)：基线和 !421 同为 23/25，两个失败均在 Claim 前；push 在取源码前被 runner 拒绝。隔离内核 + !415 是单独实验，未改 !421，未重试远端。

## 原候选及首次预检（历史快照）

- 干净补丁（基于上游 `master` = `ca0d5b08bd647afc5f8ead3ce00a44018fbc633f`）：
  `sensors-userspace/patches/iio-442-mr-20261229/0001-main-fail-delayed-claims-when-last-client-releases.patch`（1 文件，+18 行）
- 本地分支：`/tmp/iio-mr-442` 分支 `fix-442-client-release`，commit `c299252c046ba03518c81e00af8cc48e5de1d075`（**无 Signed-off-by**，等待作者本人签署）
- 导出补丁：`sensors-userspace/patches/iio-442-mr-20261229/0001-iio-sensor-proxy-fail-delayed-claims.patch`
- MR 标题/正文/commit 文字：`mr-title.txt`、`mr-description.md`、`commit-message.txt`
- 主机回归：`sensors-userspace/patches/iio-442-mr-20261229/run-regression.sh`
  - 结果：基线/候选各 `8/8 PASS`；基线复现 25 s 超时（`25000.61 ms`），候选 `Failed` 拒绝滞留 Claim 耗时 `1.10–3.78 ms`
  - 证据：`sensors-userspace/reports/artifacts/iio-442-mr-20261229/run.ahMMIB7k/`
- 查重（全量）：`dedup.json`（379 issues + 184 MRs，state=all/全历史，12 组同义词，扫分支与 181 个有 diff MR 的文件；3 个空 diff 关闭 MR 单列）
  - 相关命中：issue #442（本题）、#441（SSC discovery race，另一缺陷）、MR !382（merged，引入 delayed reply）、MR !415（open，boot race，未改 `client_release`）；无同题既有 MR 或开放分支
  - 47 个历史/现存 MR 触及 `src/iio-sensor-proxy.c`，已核对 !415/!410/!408 的 diff；无冲突改动 `client_release()`
- 门禁复算：`receipt-mr.json`（rc=1，`PASS=21 / WARN=1 / FAIL=1 / SKIP=0`）
  - 唯一 FAIL `U10`：缺 `Signed-off-by`（DCO 硬门）
  - WARN `U15`：未给 `--reviewed-by`（作者逐字核对）
  - 其余 U1–U9/U11–U26 全 PASS（含查重、单主题、披露、长度 10 行/1061 字符）
- 通道/频率：`channel.json`（非归档、issue/MR 开启；fork `xuqianhui/iio-sensor-proxy` 存在，分支 `fix-442-client-release` 尚未创建）、`flood.json`（手填：近 24h/7d 无我方 MR/评论）

## 后续

[CI 说明存档](ci-comment.md)已发至 !421，不向 #442、!415 重复贴文。[独立 CI Draft !422](https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/merge_requests/422) 仅改 mock 启动方式，不含 !421、!415 或 QEMU。[远端 libssc](https://gitlab.freedesktop.org/xuqianhui/iio-sensor-proxy/-/jobs/120408324) 调用已安装的 mock 后因 QIPCRTR 不可用退出 77；未执行测试。
- 未包含未充分验证的驱动重入/其它议题（6elden 的 `drivers.h` 防护、#441 等）。
