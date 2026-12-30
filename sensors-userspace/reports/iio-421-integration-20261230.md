# iio-sensor-proxy · !421 原生集成测试与 SSC 跳过计数（2026-12-30 UTC）

**[!421](https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/merge_requests/421) MR 流水线 2/2 通过，新测试实跑 4/4；本地 master 6/6 复现、!421 24/24 通过。** 已新建 [#443](https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/work_items/443) 询问是否接受独立的 SSC 跳过计数 MR。未推送 SSC 补丁、未开新 MR，[!422](https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/merge_requests/422) 保持关闭。

## 12 月 30 日 00:44–00:46 UTC · 外发和回读

- [!421 分支快进](artifacts/iio-421-integration-20261230/outbound/release/push.txt)：从 `1db55653` 追加本人签署的 [c688766e](https://gitlab.freedesktop.org/xuqianhui/iio-sensor-proxy/-/commit/c688766e3ed739d242fc04e7abc1ae3a633a612f)。[回读](artifacts/iio-421-integration-20261230/outbound/release/readback.json)核对父提交、唯一改动文件、完整差量及提交说明，MR 仍为 Draft，保留原正文与 3 条非系统评论。首次 GET 连接重置，仅读重试。独立 issue [创建返回 201](artifacts/iio-421-integration-20261230/outbound/release/issue.txt)，标题和正文与授权稿一致。
- [MR 流水线 1833322](https://gitlab.freedesktop.org/xuqianhui/iio-sensor-proxy/-/pipelines/1833322)：[普通 job](https://gitlab.freedesktop.org/xuqianhui/iio-sensor-proxy/-/jobs/120453725) 的 dist / test 各 23/23，[libssc job](https://gitlab.freedesktop.org/xuqianhui/iio-sensor-proxy/-/jobs/120453726) 各 27/27。新增测试在四轮均为 OK。libssc 的显式测试日志仍有四组 `Ran 0 tests` 和 `OK (skipped=1)`，不把 27/27 当成实际 SSC 覆盖。独立 [push 流水线 1833321](https://gitlab.freedesktop.org/xuqianhui/iio-sensor-proxy/-/pipelines/1833321) 两个 job 在检出前报告权限不足，指向 [FDO #540](https://gitlab.freedesktop.org/freedesktop/freedesktop/-/issues/540)，未重试。[四项结果和日志行号](artifacts/iio-421-integration-20261230/outbound/release/pipelines.json)。
- 用户明确 U12 限频只对内核及有频率反馈的上游生效。本项目无相关偏好或升级记录，!421 / !422 的维护者留言均只要求 rebase。[项目级配置](artifacts/iio-421-integration-20261230/outbound/release/frequency-scope.json)仅将 U12 设为提示，保留[真实频率](artifacts/iio-421-integration-20261230/outbound/release/flood.json)，不改全局门禁。[投前状态](artifacts/iio-421-integration-20261230/outbound/release/before.json)与两条投前检查（[!421](artifacts/iio-421-integration-20261230/outbound/release/421/preflight.json) / [#443](artifacts/iio-421-integration-20261230/outbound/release/ssc/preflight.json)）均已核验。投后 [!421](artifacts/iio-421-integration-20261230/outbound/release/421/postflight.json) 20 PASS / 5 WARN、[#443](artifacts/iio-421-integration-20261230/outbound/release/ssc/postflight.json) 15 PASS / 6 WARN，均 0 FAIL，U22 通过。

## 12 月 30 日 00:38 UTC · 本人签署和独立 issue 授权

- 本人确认已签署，明确允许按下方[标题](../drafts/iio-421-integration-20261230/ssc-issue-title.txt)及[正文](../drafts/iio-421-integration-20261230/ssc-issue.md)新建 **1 条独立 issue**。不发布 SSC 补丁，不给 MR 或 #442 追加评论，不改 !422。
- [签署及远端核验](artifacts/iio-421-integration-20261230/outbound/signed/checks.json)：`/tmp/iio-421-sign.bPUozmT7` 分支 `fix-442-client-release` 的 `c688766e3ed739d242fc04e7abc1ae3a633a612f` 与先前候选同父同树，提交说明只多一条与作者、提交者匹配的签署。签后风格检查通过。只推送该对象，不 amend、不强推。MR 和 fork 分支仍在 `1db55653`；!422 关闭。
- [签后 !421 检查](artifacts/iio-421-integration-20261230/outbound/signed/421/preflight.json) 19 PASS / 4 WARN / 1 FAIL（U10 签署通过，提交中使用完整 issue URL 而非 `#442`，原 MR 正文已有 `Fixes #442`）；[授权问稿检查](artifacts/iio-421-integration-20261230/outbound/signed/ssc/preflight.json) 14 PASS / 5 WARN / 1 FAIL。两项均仅 [U12](artifacts/iio-421-integration-20261230/outbound/signed/flood.json) 拦截。以上是适用范围更正前的检查，未用于投递。

## 12 月 30 日 00:31 UTC · 签署前的首次检查

- [远端回读](artifacts/iio-421-integration-20261230/outbound/state.json)：!421 仍为 Draft，源分支 `fix-442-client-release` 的 head 为 `1db55653`，!422 关闭，!423 已合并。[目标与源分支](artifacts/iio-421-integration-20261230/outbound/channel.json)未变。
- !421：[本地候选](artifacts/iio-421-integration-20261230/outbound/candidate.txt) `39fe90be` 在 `/tmp/iio-421-sign.bPUozmT7`，直接接在远端 head 后。仅改 `tests/integration-test.py`，树 `92317c8f` 等于完整测试用树；不推实验提交。初稿段落过多，缩短标题、合并说明后 `msg-style-check.py` 通过。[提交说明底稿](../drafts/iio-421-integration-20261230/commit-421.txt)含 AI 披露，最初候选未签署，不沿用父提交签署。
- SSC：[全历史查重](artifacts/iio-421-integration-20261230/outbound/dedup.json)覆盖 379 条 issue、187 个 MR、8 分支。未找到专门讨论 SSC 跳过计数的 issue；!422、!423 都没有关联的关闭目标。#442 讨论挂起的 Claim，不向其追加无关问题。备好独立 issue 问稿，后经用户确认。不给 MR 留言，不提交 SSC 补丁。
- [!421 预检](artifacts/iio-421-integration-20261230/outbound/421/preflight.json) 18 PASS / 5 WARN / 1 FAIL；[独立 issue 预检](artifacts/iio-421-integration-20261230/outbound/ssc/preflight.json) 14 PASS / 5 WARN / 1 FAIL。唯一 FAIL 均为 U12。[项目事件](artifacts/iio-421-integration-20261230/outbound/flood.json)中 24 h 内有 3 条评论，[最早一条](artifacts/iio-421-integration-20261230/outbound/comment-times.json)于 12 月 30 日 12:12:09.706 UTC 移出滚动窗口。初检回执未用于发送。

## !421：不用 QRTR 也能验证 #442

[单文件补丁](../patches/iio-421-integration-20261230/0001-tests-release-before-first-reading.patch)（`tests/integration-test.py` +31/−2）提取已有 `test_iio_buffer_accel` 的启动代码，使用原项目的 UMockdev、私有 D-Bus 和真正的 iio-sensor-proxy 进程，不用外部 C 夹具。设备发现时提供正常样本，发现后移除模拟数据文件；同一代理异步 Claim，等 `buffer/enable` 为 1 且尚无回复后 Release。要求缓冲关闭、原 Claim 返回远端 `org.freedesktop.DBus.Error.Failed`，再放回样本并重新 Claim，方向必须为 `normal`。没有新增固定 sleep，也不要求匹配英文错误信息。

| 本地环境 | master + 测试 | !421 + 测试 | !421 + 测试，普通 job 的 `dist` / `test` |
|---|---|---|---|
| Forky · Python 3.14.11 · Meson 1.12.1 | [3/3 复现](artifacts/iio-421-integration-20261230/target.txt) | 12/12 通过 | [各 23/23](artifacts/iio-421-integration-20261230/forky.txt) |
| Trixie · Python 3.13.5 · Meson 1.7.0 | [3/3 复现](artifacts/iio-421-integration-20261230/compat.txt) | 12/12 通过 | 各 23/23 |

- 两棵树的测试文件相同。master 六次都执行到了 Release，随后报 `Claim still pending after Release`。这是 `assertEventually` 约 5 秒的断言上限，不是 Meson 超时；真正的 25 秒默认超时另见 [D-Bus 对照](artifacts/iio-rebase-421-422-20261229/git-dbus.txt)。
- Forky 另跑 libssc job，有、无 QRTR 两种环境的 `dist` / `test` 均显示 27/27。新增用例在两套系统共八轮完整测试中均实际执行。27/27 是 Meson 汇总，不等于 SSC 全部执行：无 QRTR 时 Python 跳过四项，有 QRTR 时跳过 accel、proximity。此补丁没有修改 SSC 测试或 CI。
- 它覆盖公共 `client_release()` 路径，不验证硬件、[!415 启动竞态](iio-415-20261230.md)或[驱动重入](iio-442-reentrancy-20261229.md)。不另开同题 MR，也不重复[原 !421 回复](https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/merge_requests/421#note_3882614)中的主机数字。

两棵干净源码树分别检出 [master 快照](https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/commit/6715cb6c931d1d832a0194aaf9b37803207719ae) 和 [!421](https://gitlab.freedesktop.org/xuqianhui/iio-sensor-proxy/-/commit/1db55653c105a186bc34a1e9eab96783f527811d)。在各树中应用同一测试补丁，按 [Forky CI](https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/blob/6715cb6c931d1d832a0194aaf9b37803207719ae/.gitlab-ci.yml) 安装依赖后执行（普通 job，`N` 在基线为 3，在 !421 为 12）：

```sh
meson setup _build -Dtests=true -Dgtk_doc=true -Dgtk-tests=true
meson compile -C _build
meson test -C _build --print-errorlogs --repeat="$N" --num-processes=3 Tests.test_release_before_first_reading
```

完整 `meson dist` 对照在临时克隆用一次性本地提交纳入测试文件；两套 Debian amd64 均按 Forky 的 job 脚本执行，libssc 固定 [cbc71759](https://codeberg.org/DylanVanAssche/libssc/commit/cbc717593c6f7b8c3c1c8cf7530803e750ed3e65)，Podman `--network=none` 或无其他 QRTR 服务时的 `--network=host`。本地测试提交不是待推送对象。

## !422 之后：只改善计数，不声称恢复覆盖

[v2 补丁](../patches/iio-ssc-skip-20261230/meson-only-v2.patch) 直接基于 master，不叠加 !421 或 v1，仅改 `tests/ssc-test.py`。[Meson 按单例启动 Python](https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/blob/6715cb6c931d1d832a0194aaf9b37803207719ae/tests/meson.build#L20)。v2 只在存在 `MESON_TEST_ITERATION`、选中一个测试、结果无失败且有跳过时返回 77。先数选中的测试，是因为 `setUpClass` 跳过时 `testsRun` 仍为 0。这样 Meson 能单独记为 SKIP，不是让 shell 忽略整个 job 的 77。未改 [!423](https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/merge_requests/423) 的 QRTR 策略或 mock 路径。

**[v1](../patches/iio-ssc-skip-20261230/experiment-meson-ssc-skip.patch) 只留作反例，不外发。** [无 QRTR 的 CLI 实测](artifacts/iio-421-integration-20261230/compat.txt)在两个 Python 版本上一致。命令为 `python3 tests/ssc-test.py` 加表头参数；直接运行时移除 `MESON_TEST_ITERATION`。

| 退出码 | 不带参数 | `Tests.test_ssc_light` | `-k no_such_name` | `Tests.test_unknown` |
|---|---:|---:|---:|---:|
| master，直接运行 | 0 | 0 | 5 | 1 |
| v1，直接运行 | 77 | 77 | 5 | 1 |
| v2，直接运行 | 0 | 0 | 5 | 1 |
| v2，设置 `MESON_TEST_ITERATION=1` | 0 | 77 | 5 | 1 |

两套环境另用合成 `unittest` 用例检查 v2 runner：通过 + 跳过返回 0，失败 + 跳过返回 1；这不是 SSC 实跑。以下是 [v2 完整构建与故障注入](artifacts/iio-421-integration-20261230/compat.txt)，不含 !421 的新增测试：

| 环境 | 本地 Meson 汇总 | job 退出码 |
|---|---|---|
| Forky、Trixie，无 QRTR | 各 22 通过 / 4 跳过，`dist`、`test` 一致 | 0 |
| Forky，有 QRTR | 24 通过 / 2 跳过，两轮均实跑 compass 和 light | 0 |
| Forky，有 QRTR，另在 `test_ssc_light` 取得 `LightLevel == 7` 后注入 `self.fail()` | 23 通过 / 2 跳过 / 1 失败 | 1，停在 `dist` |

已在 [#443](https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/work_items/443) 询问维护者，v2 仅在本地。更早的 Meson 版本未测；不设置该变量时仍走普通 `unittest`。若要恢复 SSC 覆盖，需要能提供 QRTR 的 runner，计数补丁本身不能做到。
