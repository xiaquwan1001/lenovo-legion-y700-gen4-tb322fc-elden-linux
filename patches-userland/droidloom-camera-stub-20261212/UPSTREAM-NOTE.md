# 待投草稿 —— droidloom issue #119 评论（Host Camera Forwarding on Desktop Linux）

> 状态：**已投递（2026-12-12 09:35 UTC，issue #119 comment 7649240748）**，台账 `SENT.md`、报告 `reports/droidloom-119-comment-r89-20261212.md`；正文不再改动。
>
> 口径：`.pi/AGENT-OPS.md` §7（外发默认允许、发完立刻报备）+ 技能 `upstream-pr-etiquette`（短、只写直接相关、不泄漏机型/产品名）。
> 起点读数 = `reports/h49-h50-land-r88-20261212.md`、`reports/droidloom-cam-sensor-feasibility-r87-20261212.md` §2.1。
> 投递前核对口径（保留备查）：① 是否仍只有 0 评论（无重复）；② 链接不含本机私有路径；③ AI 披露行在位。

---

I hit this on a desktop-Linux host and did the smallest experiment that isolates where the gap is. Result: on a host with no `braun`, the cell side is already complete and only enumeration is missing; a ~150-line stub is enough to take `Number of camera devices` from 0 to 1.

Setup: droidloom 0.1.0-61 image (`aosp_cf_arm64_only_phone`, sdk 37), host is plain Debian-like arm64. In the cell, the camera provider (`android.hardware.camera.provider` V4) is installed, its VINTF entry and init service are present, and the droidloom camera broker endpoint (`/dev/socket/droidloom/camera`) exists. The broker log repeated `no cameras from braun: ... ServiceUnknown` every 2 s, i.e. the only missing piece was the host-side `org.braun.Camera1`.

What I implemented: a small Python 3 + PyGObject/GDBus service that owns `org.braun` on the system bus and answers only `Properties.Get("org.braun.Camera1", "Cameras")` with an `aa{sv}` holding one record (`id`, `name`, `facing`, `width`, `height`, `zoom`, `lens`). `Connect()` returns `org.freedesktop.DBus.Error.NotSupported`.

Measured, `adb shell dumpsys media.camera`:

- before: `Number of camera devices: 0`, provider `static info: 0 devices`
- after: `Number of camera devices: 1`, provider `static info: 1 devices`, plus a `Camera HAL device device@1.1/internal/0` section
- negative control: stopping the stub and restarting `droidloom.service` takes it back to 0; starting it again returns to 1

One timing detail that cost me a round: the provider only retries ~30 times at 2 s, so the stub has to be owned before `droidloom.service` starts (I ordered the unit with `Before=droidloomd.service`).

So enumeration is cheap; what is actually missing for this feature request is the data path — a real `braun` equivalent: libcamera capture, a shared buffer, and the private `SOCK_SEQPACKET` protocol the cell's broker speaks (`braun.rs`), with `Connect()`/`Frame` instead of `NotSupported`. If it is useful I can post the stub and its D-Bus policy as a starting point for a host-side backend; it is deliberately dumb (no frames, no focus/zoom).

Note: this experiment was carried out by me with AI assistance; the measurements above are mine and reproducible.

---

## 投递方式（确认后执行）

```sh
cd /home/xuqianhui/y700-elden
# 1) 查重（应仍为 0 评论）
timeout -k 20 120 gh issue view 119 -R denialwm/droidloom --json comments --jq '.comments|length'
# 2) 取草稿正文（本文件两条 `---` 之间）后发
timeout -k 20 120 gh issue comment 119 -R denialwm/droidloom --body-file <(sed -n '/^---$/,/^---$/p' \
  patches-userland/droidloom-camera-stub-20261212/UPSTREAM-NOTE.md | sed '1d;$d')
# 3) 回读 + 记 SENT
```
