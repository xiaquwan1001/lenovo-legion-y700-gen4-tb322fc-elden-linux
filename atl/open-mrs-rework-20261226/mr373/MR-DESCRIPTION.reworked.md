media: honour the (offset, size) payload of queueInputBuffer

Problem: MediaCodec.queueInputBuffer(index, offset, size, pts, flags) documents the payload as data[offset .. offset + size), but the Java proxy drops offset and size. The native side reads the NIO buffer window instead (get_nio_buffer() starts at position, get_nio_buffer_size() returns limit - position, src/api-impl-jni/util.c), so the AOSP call pattern reaches libav with the zero padding: "No start code is found" / "Error splitting the input into NAL units", and no frame comes out.

Fix: before queuing, set the buffer window to [offset, offset + size); when a buffer returns to the free list, clear it so dequeueInputBuffer() hands out a clean buffer as on Android. The native_queueInputBuffer() JNI signature is unchanged. 1 file, +10/-1.

Verification (single-frame H.264 testsrc, 3882 B, 320x240, surface attached, x86-64): unpatched with put() only gives no frame in 20 s, window 67 colours (blank) plus the libav errors above; patched with put() only renders the frame, first_frame_ms=6, window 3030 colours; patched with put()+flip() still renders (workaround unaffected).

AI assistance: drafted with an AI assistant and reviewed by the author.

Assisted-by: pi coding agent (LLM)
Signed-off-by: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>
