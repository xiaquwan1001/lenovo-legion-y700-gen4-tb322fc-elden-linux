# ATL 已发正文精简稿 · 2026-12-30

**8 条开放 MR、3 条 issue：16,297 → 5,023 字符，减少 69.2%。** 优先看前 6 条，原文均超 1200 字符。其余 5 条留到有实质更新时再改，不为润色单独催评或刷评论。

这里只比较正文，不替换标题、评论、commit message 或历史回执。下表的编号链接到原帖，主题链接到本页英文候选。

| 原帖 | 候选 | 原文 → 短稿 | 保留与取舍 |
|---|---|---:|---|
| [#129](https://gitlab.com/android_translation_layer/android_translation_layer/-/work_items/129) | [OpenXR 加载失败](#issue-129) | 2943 → 387 | 保留触发条件与应用名，错误码和修法交给 !375。 |
| [#130](https://gitlab.com/android_translation_layer/android_translation_layer/-/work_items/130) | [AndroidX 初始化](#issue-130) | 2263 → 419 | 按两个调用方拆开，删掉已由 !374 提交的示例实现。 |
| [!368](https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/368) | [NDK 输入接口](#mr-368) | 1485 → 541 | 保留桩返回值和验证范围，去掉链接器实现、命令与提交拆分。 |
| [!369](https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/369) | [Vulkan 原生句柄](#mr-369) | 1336 → 374 | 两个后端都检查，只报告 X11 的窗口结果，不声称 Vulkan 渲染成功。 |
| [!373](https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/373) | [MediaCodec 输入范围](#mr-373) | 1257 → 376 | 保留带与不带 `flip()` 两种用法，去掉颜色数、耗时与重复标题。 |
| [!374](https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/374) | [AndroidX 两个桩](#mr-374) | 1290 → 365 | 保留 `Refs #130` 和额外资源修正前提，不声称完整实现。 |
| [!375](https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/375) | [OpenXR 错误返回](#mr-375) | 1192 → 436 | 保留 `Closes #129`、两种返回码和应用仍会崩溃的限制。 |
| [!376](https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/376) | [Fragment 回调时序](#mr-376) | 1190 → 433 | 保留回调先后、恢复结果和仍未解的资源问题。 |
| [#131](https://gitlab.com/android_translation_layer/android_translation_layer/-/work_items/131) | [资源 SDK 的选择](#issue-131) | 1195 → 488 | 只问资源选择依据，不把单个应用的结果推广为通用方案。 |
| [!379](https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/379) | [WebView 对话框（Draft）](#mr-379) | 1090 → 679 | 保留异步等待、超时和实测；不替维护者归因 !377 的关闭。 |
| [!383](https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/383) | [关闭监听器（Draft）](#mr-383) | 1056 → 525 | 保留与 !379 的依赖方向，区分无按钮关闭和点击后的回调。 |

## 核对范围

- [12-28 快照](../../../reports/atl-upstream-check-20261228.md)中的 [MR](../../../reports/artifacts/atl-upstream-check-20261228/project-mrs-all.json) 和 [issue](../../../reports/artifacts/atl-upstream-check-20261228/project-issues-recent.json) 是比较基线。!379、!383 改用 [12-29 回读确认](../../../api-impl/drafts/atl-dialog-click-closure-20261229/SENT-20261229.md)的 [!379 正文](../../../api-impl/drafts/atl-dialog-click-closure-20261229/MR-379-DESCRIPTION-20261229.md) 和 [!383 正文](../../../api-impl/drafts/atl-dialog-click-closure-20261229/MR-383-DESCRIPTION-20261229.md)。[真机结果](../../../reports/atl-dialog-click-closure-20261226.md)已报，不追加评论。
- 原文共 16,468 字符。为免把删署名算成精简，比较时仅剔除 !373、!379、!383 原有的签署行及其前一个换行；新旧都含 AI 披露、内部换行，不含末尾换行。以下不代签，不代表可覆盖原署名。
- [评审记录](../../../reports/atl-maintainer-reply-r133-20261219.md)中对 !374、!375 的批评针对 **commit message**，这次不代写。!377 已关闭，保留原貌。!379 的[补丁](../../../open-mrs-rework-20261226/mr379/0001-webchrome-js-dialog-callbacks.patch)本身新增三种回调，因此删去原文“已声明”的前提。
- #131 只精简旧问题。[后续兼容性验证](../../../api-impl/drafts/atl-upstream-20261228-r139-sdk-guard/RATIONALE.md)显示无条件抬高资源 SDK 会使旧应用回归。若继续讨论，应同时交代反例，不把这份短稿当新验证结论。
- 仅供本人复核，未联网或外发。如采纳，先比对最新描述、讨论和署名，按[上游规范](../../../../upstream/etiquette/SKILL.md)复核并二次确认。保留两条 Draft 与原有 `Refs` / `Closes` 语义。

## Issue 129

```markdown
On a host without `libopenxr_loader.so.1`, `oculus_vr_gl2hittestOXR` and `oculus_vr_gl2tri3dOXR` crash in `bionic_xrCreateInstance()` instead of getting an OpenXR error.

`xr_lazy_call()` calls a null pointer when it cannot load the library or find the symbol. `bionic_xrGetInstanceProperties()` also reads `runtimeName` after a failed call. See !375.

Assisted-by: pi coding agent (LLM)
```

## Issue 130

```markdown
Two missing methods cause `NoSuchMethodError` during AndroidX startup:

- In `spic-v1.4.0`, Compose calls `ViewGroup.setTransitionGroup(boolean)`. ATL has the getter but no setter.
- In `views_widgets_samples_flower_finder`, `WindowInsetsCompat` calls `WindowInsets.inset(int, int, int, int)`. This surfaced after a separate resource lookup fix (#131).

!374 proposes stubs for both.

Assisted-by: pi coding agent (LLM)
```

## MR 368

```markdown
`ndk_sample_endless_tunnel` fails to link because `libgame.so` imports two NDK functions missing from `libandroid`.

ATL only generates touch events and doesn't track input devices. The stubs return `AKEY_EVENT_ACTION_DOWN` for `AKeyEvent_getAction()` and a virtual device ID of 0 for `AInputEvent_getDeviceId()` (-1 for NULL).

`LINKER_DIE_AT_RUNTIME` defers the failure until the first call. These stubs give callers defined results. The sample links and opens a window but doesn't exercise either stub.

Assisted-by: pi coding agent (LLM)
```

## MR 369

```markdown
On X11, `sample_unity_app` can create a Vulkan surface with a null display, then crash in `XGetWindowAttributes()` when querying surface capabilities.

Return `VK_ERROR_INITIALIZATION_FAILED` before calling the driver if either native handle is missing on X11 or Wayland. On X11, the sample now opens a window with `ATL_DIRECT_EGL` unset.

Assisted-by: pi coding agent (LLM)
```

## MR 373

```markdown
`MediaCodec.queueInputBuffer()` ignores `offset` and `size`. When the caller queues a frame right after `put()`, the decoder reads trailing padding instead.

Set the buffer's position and limit to cover `[offset, offset + size)` and reset them with `clear()` before reuse. The x86-64 H.264 test now decodes a frame with or without `flip()`.

Assisted-by: pi coding agent (LLM)
```

## MR 374

```markdown
Refs #130.

Add two stubs to avoid `NoSuchMethodError` during AndroidX startup. `ViewGroup.setTransitionGroup()` does nothing. `WindowInsets.inset()` returns `this` because ATL reports zero insets.

`spic-v1.4.0` now opens a window. `views_widgets_samples_flower_finder` also opens one with a separate resource lookup fix (#131).

Assisted-by: pi coding agent (LLM)
```

## MR 375

```markdown
Closes #129.

`xr_lazy_call()` now returns `XR_ERROR_RUNTIME_UNAVAILABLE` for a missing loader and `XR_ERROR_FUNCTION_UNSUPPORTED` for a missing symbol instead of calling a null pointer. The wrapper appends to `runtimeName` only if `xrGetInstanceProperties()` succeeds.

With the loader absent, both Oculus samples now get an error from `libandroid`. They ignore it and still crash in their own code.

Assisted-by: pi coding agent (LLM)
```

## MR 376

```markdown
`FragmentTransaction.commit()` calls `Fragment.onActivityCreated()` too early. AndroidX's `ReportFragment` moves the lifecycle to `CREATED`, so `performRestore()` throws `IllegalStateException`.

Dispatch the callback from `Activity.onPostCreate()` after `onCreate()` returns. `views_widgets_samples_flower_finder` now reaches `RESUMED` but still hits the separate resource lookup failure in #131.

Assisted-by: pi coding agent (LLM)
```

## Issue 131

```markdown
`views_widgets_samples_flower_finder` targets API 30 but declares a minimum of 21. ATL uses 21 for resource selection, skips `drawable-v24/rose.png` and throws `Resources$NotFoundException` when loading `drawable/rose`.

Setting `RESOURCES_SDK_INT` to 30 avoids the exception, but `Build.java` warns against letting it differ from `SDK_INT`.

Should ATL use the target SDK for `-vNN` resources, use a platform SDK level, or keep the two values in sync?

Assisted-by: pi coding agent (LLM)
```

## MR 379

```markdown
Route WebKit's `script-dialog` signal to `WebChromeClient` so apps can handle `alert`, `confirm` and `prompt`. For asynchronous replies, a nested `GMainLoop` keeps GTK processing input. WebView waits up to 30 s for the first reply and never starts a second wait inside the first.

Is this main-thread wait acceptable, including the timeout? !377 used a similar loop.

The probe exercised all three callbacks. Accelerrace 0.12 needs !383 to register its dismissal listener. On arm64 with !383, activating OK via AT-SPI reloaded the game and brought the dialog back after 13 s. Cancel produced no second dialog in 40 s. Neither choice timed out.

Assisted-by: pi coding agent (LLM)
```

## MR 383

```markdown
Accelerrace 0.12 aborts with `NoSuchMethodError` when registering a dismissal listener. Forward `AlertDialog.Builder.setOnDismissListener()` to the dialog the builder already holds. This change is independent of !379.

On arm64 with !379, AT-SPI `window.close` dismissed the dialog once without a button press. No `JsResult` timeout occurred in 40 s. Only the listener can reply on this path. The test cannot tell whether it also ran after OK or Cancel because only the first reply counts.

Assisted-by: pi coding agent (LLM)
```
