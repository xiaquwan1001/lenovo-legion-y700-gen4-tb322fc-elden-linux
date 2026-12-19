# PLAN: lane-waydroid-camera — 2026-12-08

> 判类 = **B（工程面）**。来源 = `reports/paradigm-migration-inventory-20261208.md` §3 行 `C5`
> （报告注：与 `D4` 开放项③ 合并，见 §1；本文件按报告点名的 `lane-waydroid-camera` 建档）。
> 本文件只登记该 B 项的剩余工程动作；本次迁移轮不动 `TASKS/` 下任何文件（指针行由 Lane E 统一处理）。

## 1. 现状一句话

②b 已达成（2026-10-19）：容器 `dumpsys media.camera` → **`Number of camera devices: 1`**（`Device 0 maps to "200"`，Facing Front）、
`camera-provider-2-4-ext` 由 crash-loop 转 `running` 稳定、端到端真帧 **10 帧 / Y mean 107**；
`config_nodes` 已持久绑 `/dev/video100`（`lxc.mount.entry`，optional）⇒ 重启后复现 1 个设备。

## 2. 开放项清单

- ① **U7 = App 预览**（唯一剩余主项）：宿主链路 = `gst → fdsink → v4l2-ctl --stream-out-mmap=8`（写端控 buffer 数、stock v4l2loopback 零补丁）；
  源格式必须 **NV12**、`exclusive_caps=1`。源：`TASKS/G2.md` C5 行（L14）「★2026-10-27（U7 推进）」段。
- ② 前后摄切换语义：external HAL 只有 1 个 external 设备，「切换」= 换 loopback 生产者（`cam-loopback.sh start front/rear`）；
  两路均出帧（前 Y mean 51.6→54.3、后 19.6）。源：同 C5 行收尾复核段。
- ③ JPEG 能力缺口（未解）：HAL **只在 MJPEG 源**下广告 JPEG(BLOB)，NV12 源只有 2 条 YUV 流、格式 33 缺席
  ⇒ OpenCamera `no picture sizes` 即退出。源：同 C5 行「★2026-10-28 第二轮（推翻上一版结论）」段。
- ④ 前置固件面：`v4l2loopback` 已升上游 v0.15.4（`/dev/video100` 在 vk184 重新可用）；旧 EFAULT 真根因 = `.config` 改动致
  `struct video_device` 布局漂移 56 字节（不是版本）。升级路径不得回退。源：同 C5 行「★2026-11-12」段 + `archive/20261219-reports-old/v4l2loopback-73-upgrade-20261112.md`。
- ⑤ 边界：C5 行「剩余 = U7 + C3 身份/DRM 实测」中的 **C3 已 D 类收口**（`deviceRecognitionVerdict=[]`，见 `lane-compat-scorecard` 的已知读数），
  本 lane 不再承载 C3。源：`TASKS/G2.md` C3 行（L12）+ 报告 §3。

## 3. 判据

- 设备面判据：容器内 `dumpsys media.camera` → `Number of camera devices: 1`，且**容器重启后仍复现**（2026-10-23 收尾复核口径）。
- U7 判据：容器内 App 出预览（真帧到达）+ `camera-provider-2-4-ext` 保持 `running`。
  缓冲区判据 = `REQBUFS expected 4, got 3` 不得复现（`--stream-out-mmap=8` 即为此）。
- 切换判据：`scripts/cam-loopback.sh start front` / `rear` 两路各自出帧，Y mean 落在上表区间。
- 假阳性纪律：`cam-loopback.sh start` 旧判据曾命中内核线程 `[disp_snapshot]` 致 100% 假阳性拒启动（`PITFALLS #373`）⇒ 判据必须按该修正版。
- 构建面：`scripts/waydroid-camera-bake.sh` + `patches/waydroid-camera-64bit-20261018/`（四层缺陷的修复件，改动即须重跑本判据）。

## 4. 指针

- 源：`TASKS/G2.md` C5 行（L14，含 2026-10-23 / 10-27 / 10-28 / 11-12 各段）；同族 `TASKS/dim/D4.md` L7 开放项④。
- 报告：`archive/20261219-reports-old/v4l2loopback-73-upgrade-20261112.md`、`archive/20261219-reports-old/container-audio-20261011.md`（同批容器面口径参照）；
  逐段原文 `TASKS/sessions/2026-11-03-TASKS行81-C5.md`；`PITFALLS #373`。
- 件：`scripts/waydroid-camera-bake.sh`、`scripts/cam-loopback.sh`、`patches/waydroid-camera-64bit-20261018/`。
- 迁移盘点：`reports/paradigm-migration-inventory-20261208.md` §3（C5 行）、§1（D4 行，报告注「与 C5 合并」）。
- 未决（不由本文件裁定）：报告 §1 D4 行与本 §3 C5 行分别点名 `lane-android-coexist` 与 `lane-waydroid-camera`，合并/并存待 L0 裁决。
