# ATL !383 / !379：真机证据增量草案

未外发。[快照核对](../../../reports/atl-dialog-click-closure-gap-20261229.md)确认两处遗漏。每个 MR 优先选描述替换，**或**只发备选评论，不能两处重复。保留 Draft，不改代码、不重复询问已发的 !379 设计问题。下列文字不代签；原署名、最终措辞和 DCO 由本人复核。

## !383：描述候选

```text
AlertDialog.Builder lacks setOnDismissListener(), so applications that register a dismissal listener can abort with NoSuchMethodError. Forward the listener to the builder's existing AlertDialog using Dialog.setOnDismissListener(). This change does not depend on !379.

The build passed (144/144) and javap confirmed the forwarding call. On arm64 with !379, Accelerrace 0.12 reached the dialog without aborting. Closing the window via AT-SPI without pressing a button dismissed it once and did not hit the 30 s JsResult timeout during a 40 s wait. In this app only the dismissal listener can answer on that path. This does not isolate listener calls after OK or Cancel, since the first answer wins.

Assisted-by: pi coding agent (LLM)
```

## !379：描述候选

```text
WebChromeClient declares the JavaScript dialog callbacks, but ATL does not deliver them. Add the missing result types and route script-dialog through the client. If the client handles the dialog without replying synchronously, WebView waits in a nested main loop for up to 30 seconds. The first answer wins.

Is a main-thread nested GMainLoop acceptable here? !377 was closed over concerns about the same pattern.

The build passed (144/144) and the probe exercised alert, confirm and prompt. Accelerrace 0.12 needs !383 to register a dismissal listener. With it, on an arm64 tablet under headless Weston, activating OK via AT-SPI led to a reload and another dialog after 13 s. Cancel produced no second dialog in 40 s. Neither timed out, consistent with JavaScript confirm returning true and false respectively.

Assisted-by: pi coding agent (LLM)
```

## !383：备选评论

```text
On arm64, closing the dialog via AT-SPI window.close without pressing either button dismissed it once. There was no JsResult timeout in 40 seconds. Only the dismissal listener can cancel the request on this path. Its effect after a button click remains indistinguishable because the first reply wins.

Assisted-by: pi coding agent (LLM)
```

## !379：备选评论

```text
With !383 applied, the arm64 test now covers both choices via AT-SPI: OK led to a reload and another dialog after 13 seconds; Cancel produced no second dialog in 40 seconds. Neither timed out. This is consistent with JavaScript confirm returning true and false respectively. The nested-loop question remains open.

Assisted-by: pi coding agent (LLM)
```

## 人工门

按[实测报告](../../../reports/atl-dialog-click-closure-20261226.md)核对回值是行为推断而非直接打印；确认线上 head、描述和讨论没有漂移。本人按项目要求改写，保留 AI 披露，重查门禁与授权，获用户二次确认后才可投。旧回执不可复用。若更新描述，保留原互链和设计问题，回读正文、Draft 状态及评论 ID。
