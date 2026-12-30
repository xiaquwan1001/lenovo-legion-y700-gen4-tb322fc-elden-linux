# libssc：disable 应答错误，供本人复核后改写

[评审原线程](https://codeberg.org/DylanVanAssche/libssc/pulls/143#issuecomment-30889577) · [原生测试](../reports/libssc-disable-main-20261228.md) · [Y700 A/B 与重试边界](../reports/libssc-disable-device-20261228.md) · [实现](../patches/libssc-disable-main-20261228/0001-client-report-nonzero-SSC-status-on-disable.patch) · [测试](../patches/libssc-disable-main-20261228/0002-mocking-test-the-SSC-response-to-disable-requests.patch)

[维护者要求本人编写与测试](https://codeberg.org/DylanVanAssche/libssc/issues/141#issuecomment-30773708)。以下是 AI 辅助的本地备忘，不代本人声明亲测。本人先审阅、按项目要求自行实现或调整并复跑，保留真实的辅助说明；有疑问先确认可接受范围。不要原样转发未核对的内容。未推送、未外发。

## 1. 原线程：只回答是否接、放哪里

> Yes, happy to. I’ll send a separate PR with a regression test. The status comes back in the disable reply itself, so this doesn’t need the message 130 handling in #143.

若已建新 PR，将第二句改为引用实际 PR 的链接；不必另外回复 #141。披露辅助时可用下方说明，按本人实际工作调整。

## 2. 独立 PR（目标 main）

**Title:** client: report nonzero SSC status on disable

> A successful QMI result can still carry a nonzero [SSC response status](https://github.com/qualcomm/sensinghub/blob/32d44975332769f62cd6ce068a4a3add66f324e3/session/1.0/inc/ISession.h#L64-L76). For disable requests, return a GError with that status instead of reporting success. A missing or zero status still succeeds. QMI errors take precedence.
>
> The mock tests cover a missing status, 0, 1 and 7. On main, `close_sync()` incorrectly succeeds for 1 and 7. With the change, all 19 tests pass on x86_64 and emulated ARM64.
>
> On a Lenovo Y700 (SM8750), all 27 normal closes per build succeeded across the accelerometer, ambient light, magnetometer and rotation vector sensors. The firmware always returned status 0. Nonzero statuses were simulated, not observed on the wire.
>
> Follow-up to [the discussion in #143](https://codeberg.org/DylanVanAssche/libssc/pulls/143#issuecomment-30889577).
>
> AI assistance: a coding agent helped prepare the patch, run the mock and device tests, and draft this description.

不写 `Fixes: #141`、不将 0x11 解读成 130 的枚举、不声称固件已物理停采。本地两提交有 `Assisted-by`，未代签 DCO 或添加 `Tested-by`。以上测试计数针对记录中的版本，改动后以本人复跑为准。
