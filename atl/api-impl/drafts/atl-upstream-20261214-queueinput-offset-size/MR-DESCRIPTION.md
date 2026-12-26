<!-- 目标：gitlab.com/android_translation_layer/android_translation_layer，MR，目标分支 master
     基线：b87f0455fda749b8138eba52dee45e0105861656（本机 pin）
     分支名建议：fix/queueinput-offset-size（fork 到个人命名空间后 push）
     标题：media: honour the (offset, size) payload of queueInputBuffer
     描述正文（可直接粘贴，`---` 之后不要贴）： -->

`MediaCodec.queueInputBuffer(index, offset, size, pts, flags)` takes the payload as
`data[offset .. offset + size)`, but the proxy drops both arguments. The native side
derives the payload from the Java NIO buffer window instead
(`get_nio_buffer()` starts at `position`, `get_nio_buffer_size()` returns `limit - position`,
`src/api-impl-jni/util.c`), so the documented call pattern is handed the wrong bytes.

Reproduce (any 1-frame H.264 payload; `idx` obtained from `dequeueInputBuffer()`):

```
ByteBuffer buf = codec.getInputBuffer(idx);
buf.clear(); buf.put(h264);                  // AOSP idiom: no flip()
codec.queueInputBuffer(idx, 0, h264.length, 0, 0);
```

`position == h264.length` and `limit == max-input-size` at that point, so libav gets the zero
padding after the payload: `No start code is found.` / `Error splitting the input into NAL units.`
/ `Error while sending packet: -1094995529 = Invalid data found when processing input`, and no
frame is ever produced. Calling `buf.flip()` before `queueInputBuffer()` hides the bug, which is
why it is easy to miss.

Measured at b87f0455f, H.264 `testsrc` single frame (3882 B), 320×240, `h264` codec, surface attached:

| ATL prefix | probe writes stream as | verdict | log / window |
|---|---|---|---|
| unpatched | `put()` only (AOSP idiom) | **no frame in 20 s** | `No start code is found` + `-1094995529` in the ATL log; window 67 colours (blank) |
| patched | `put()` only (AOSP idiom) | **frame rendered** | no libav error; `first_frame_ms=6`, `rendered frame#1`; window 3030 colours (= the decoded `testsrc` frame) |
| patched | `put()` + `flip()` (workaround) | **frame rendered** | `first_frame_ms=5`; window 3030 colours ⇒ the workaround keeps working |

The patch maps `(offset, size)` onto the buffer window the native side reads
(`position = offset`, `limit = offset + size`) and clears the buffer when it is returned to the
free list, so `dequeueInputBuffer()` hands out a clean buffer as on Android. The JNI signature of
`native_queueInputBuffer()` is unchanged, so nothing outside the Java proxy has to be updated.

Evidence: raw logs and pixel captures in the sender's `out/atl-offset-size-20261214/`
(`run-aosp-fail-*/` = unpatched, `run-aosp/` = patched, `compat-decode/run-decode/` = flip
workaround on the patched prefix).

Assisted-by: pi coding agent (LLM)

---
<!-- 发后核对（写进报告，不贴进 MR）
  · MR iid + pipeline lint job 状态（`.gitlab-ci.yml` 的 clang-format 只在 MR 上跑）
  · 上游仓无 CONTRIBUTING/`.gitlab` 模板；commit 惯例 `<subsystem>: <祈使句>`、不带 SOB（见 ../atl-upstream-20261206/README.md）
  · 本补丁只动 Java（`src/api-impl/android/media/MediaCodec.java`），clang-format 门不适用
-->
