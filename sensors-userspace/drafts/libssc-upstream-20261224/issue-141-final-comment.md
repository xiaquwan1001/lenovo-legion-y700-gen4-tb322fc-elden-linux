# libssc issue #141 · 历史草稿（请勿发送）

> **2026-12-28 更正**：以下为首轮历史文字，不再执行其中的发送或 resolve 步骤。12 条真机测量均在 514 前；close 已检查通用 QMI 结果。以 [复测报告](../../reports/libssc-pr143-close-followup-20261228.md) 和 [本轮备稿](pr-143-close-followup-20261228.md) 为准。

- 状态：**未外发**；发送前由用户润色。
- 落点：https://codeberg.org/DylanVanAssche/libssc/issues/141
- 目的：给 issue 留一条收束性更新；细节证据在 PR #143 的 inline 回复与本地报告。

## 正文

```markdown
Follow-up after more testing with the PR #143 build:

- Message 130 is `sns_std_error_event`; Qualcomm's open proto documents the error codes (`sns_std_type.proto`, `enum sns_std_error`): the 0803 we see is INVALID_TYPE, and 0802 is NOT_SUPPORTED.
- The original hang is fixed: forcing the 514 on-change request on the continuous accelerometer makes the firmware return 130 and `open_sync()` now fails immediately with a firmware error instead of waiting forever.
- While streaming, sending the same invalid 514 request produced two 130 events (0803 then 0802); libssc ignored them and measurements continued. I could not get a 130 on disable with this firmware (normal/repeated disable, non-enabled sensor, malformed payload, bogus UID/SUID — all sent, no 130).
- PR #143 intentionally only handles the pending `open()` task; runtime/disable error reporting would need a separate API change.
```

## 可选披露行（按用户裁定是否保留/改写）

```markdown
Assisted-by: pi coding agent (LLM); reviewed, tested and edited by the author.
```
