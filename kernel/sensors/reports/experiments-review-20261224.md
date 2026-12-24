# kernel/sensors 上机实验进度梳理（2026-12-24）

## 0. 一页结论

| 路线 | 状态 | 关键数字（读数） | 下一步 |
|---|---|---|---|
| hexagonrpc PR #31 重构（overlay 收进 mapped 后端 + 未声明 registry 项可写） | **已上机通过**（attach PASS / restore OK / 生产基线恢复 OK）；**PR #31 comment 已发**（2026-12-24T08:10Z，note `8026085275`；malformed RPC 测试 worker 进行中） | HEAD `72e90cb`；x86 `meson test` 6/6、`MALLOC_PERTURB_=1/255` 均 6/6、warning 0；aarch64 `hexagonrpcd-patched.static` 151144 B sha `fdbf6097…`；真机 attach：声明项 4 + 未声明 registry 7，三传感器属性 `true`，accelerometer_lines=5，failed=0，NRestarts=0，journal 反例串 0，`Refusing` 0；restore manifest 491/491、原 binary sha `55ac86a0…`；B variant commit `60b097e` x86 6/6（未上机） | ① 外发 review/PR comment 草稿待用户批准 + upstream-gate（`kernel/sensors/drafts/hexagonrpc-pr31-refactor-review-20261224.md`）；② listener 畸形 RPC 专项测试（未做/未上机）；③ 维护者确认 `w` 截断 A vs B；④ B variant 是否上机（当前无触发证据）；⑤ release 交叉构建 2 条测试 warning 可选清理 |
| libssc / iio 固件采样率实验（sensors 相关结论见 phosh 报告） | **已上机** | accel 固件 continuous 25 Hz；低 rate 5/1 Hz 仍 ≈25 Hz；100 Hz 实测 99.68 Hz；on-change Message 130 `0803` 0 测量挂起 rc=124 | 详见 `phosh/reports/experiments-review-20261224.md` |
| sensorspd/hexagonrpcd 生产基线 | 已恢复并验证 | `sensorspd enabled/active`、`iio active`、`hexagonrpcd* masked`、failed=0、`root_files=491`、`overlay_entries=4`；`/tmp/hrpcd*` 已清空 | 无 |

## 1. 报告、补丁与上机脚本指针

- 备料与 review 返工：`kernel/sensors/reports/hexagonrpc-pr31-refactor-20261223.md`；补丁：`kernel/sensors/patches/hexagonrpc-pr31-refactor-20261223/`（`full-series/` 16 枚、`incremental/` 8 枚、`variant-b-deferred-truncate/` 1 枚）。
- 上机与基线恢复：`kernel/sensors/reports/hexagonrpc-pr31-refactor-20261224.md`；脚本与实跑 run：`kernel/sensors/reports/artifacts/hexagonrpc-pr31-refactor-20261224/`（`runs/20261224T113421`、`runs/20261224T113517`）。
- 外发草稿（未发）：`kernel/sensors/drafts/hexagonrpc-pr31-refactor-review-20261224.md`。
- 说明：`reports/artifacts/` 下 `.log`/tar 按根 `.gitignore` 不入库，本目录保留 md/txt/sha256/脚本证据。

## 2. 未验证 / 未证实（不得写成已解决）

1. B variant（deferred truncate）只在主机 x86 测试，**未上机**；默认 HEAD 仍是 A（不截断）。
2. listener 错误 outbuf 形状：真机 attach 未触发异常（NRestarts=0、反例串 0），但未做畸形 RPC 专项测试，**未证实**。
3. `registry/registry` 当文件写仍 `-EISDIR`（按用户决策保持目录形态）。
4. whiteout 保持 A：真机 journal 未出现 lower-only remove/rename（`Refusing` 0 次）；仅当日志出现该串且伴随 DSP assert/reset 才考虑后续 PR。
5. 交叉构建 2 条 `test_overlay.c` `-Wstringop-truncation` 来自既有测试代码，未在本轮 HEAD 清理。
6. 上游投递：PR #31 comment 已于 2026-12-24 外发（`hexagonrpc-pr31-comment-20261224.md`，gate rc=0、回读一致）。
