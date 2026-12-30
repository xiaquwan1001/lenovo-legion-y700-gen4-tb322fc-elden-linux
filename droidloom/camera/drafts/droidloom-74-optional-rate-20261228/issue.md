# PipeWire: libcamera sources without a framerate are skipped and facing can be lost

On Droidloom 0.1.0-74 (268b2283), Android lists zero cameras after the Camera portal grants access. I expected one rear and one front camera. This is the desktop webcam path from #119, before the frame conversion discussed in #201.

Host: Lenovo TB322FC, Linux arm64, Phosh, PipeWire 1.6.12, libcamera 0.8.0, xdg-desktop-portal 1.22.1.

1. On a host using PipeWire rather than braun, enable Webcams and allow camera access. The `AccessCamera` request succeeded here (response 0) and the broker called `OpenPipeWireRemote`.
2. In `pw-dump`, check `EnumFormat` on the two libcamera `Video/Source` nodes. All 364 entries (192 rear, 172 front) have a raw pixel format and size but no `framerate`.
3. Run `adb shell dumpsys media.camera`. It reports `Number of camera devices: 0`.

`parse_format()` in `webcam/pipewire.c` drops every such entry. Keeping those modes reveals a second problem: both `Facing:` lines say Front, although the nodes report `api.libcamera.location` as `back` and `front`.

Assisted-by: pi coding agent (LLM)
