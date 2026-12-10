# T124 复现 lane（r72）— Firefox GPU 挂死可复现触发路径 + 归因分层读数

日期：2026-12-10　执行：physical-exec lane J　设备：`ssh elden-root`（全程 `scripts/device-lock.sh` + `timeout -k`）
在机内核：`7.3.6-debug-vk189-suspend-ga6726a2def8f`（当前 boot 自 00:27:57 起）。
**注意：历史现场（hangcheck 事故）在 boot -2 = 内核 `7.3.1-debug-vk189-suspend-g4da9a8b69fc8-dirty`；本轮全部在 7.3.6 上做。**

## 1. 复现表（拿到 hangcheck 即停；全程 0 命中）

| # | 手段 | 时长 | hangcheck/GMU OOB/gpu fault | 读数摘录 |
|---|---|---|---|---|
| 基线 | 只读：dmesg 计数 / gpu_busy / debugfs | — | **0** | `gpu_busy_percent` 不存在（msm 无此节点，改 devfreq）；`/sys/kernel/debug/dri/` 可读（0 = msm_dpu，含 `gpu`/`hangcheck_period_ms`/`hangrd`）；devfreq `simple_ondemand` cur 525 MHz |
| 1 | `glmark2-es2-wayland --size 480x800`（scale=3 拒绝后回退默认尺寸跑完） | ~60 s | 0 | Score 2331（FrameTime 0.429 ms） |
| 2 | `glmark2-es2-wayland`（默认尺寸，同回退路径） | ~60 s | 0 | Score 2747；cur_freq 仍 525（采样滞后） |
| 3 | `es2gears_wayland` + 每 5 s 采样 devfreq | 45 s | 0 | freq 525×5 次 → **1100 MHz**（升档正常，/devfreq `load` 节点不存在） |
| 4 | 贴近现场：会话环境 + `systemd-run --user --uid=1001 --collect` 让**已在跑的用户 Firefox 实例**（10:09 起）开 `file:///tmp/glstress.html`（WebGL2 + rAF 持续 40 迭代分形绘制，全屏） | 240 s，每 60 s 采样 | 0 | freq 1100→967→734→660 MHz（正常降档）；firefox-bin CPU 4.9→10.7% |

未复现 hangcheck。**但复现了事故先兆**：压力窗口 10:33:03–10:34:33 内 phoc 7 次
`connector DSI-1: Atomic commit failed: Device or resource busy`（`backend/drm/atomic.c:82`），
与 boot -2 事故前 90 s 的前兆**同一签名、同一来源**（phoc KMS atomic 路径），且本次**未**尾随任何 GMU/hangcheck 错误。

## 2. 归因三读数

1. **GMU 固件**：boot 内 journal（dmesg 环形缓冲已回绕，GMU 行只在 journal）：
   `qcom/gen80000_sqe.fw` + `gen80000_gmu.bin` + `gen80000_aqe.fw` 均自 new location 加载，
   **`Loaded GMU firmware v5.1.25`**（00:27:58）；`3d37000.gmu` 在 iommu group 1。
   当前 boot 内核侧 `hangcheck|gmu_set_oob|gpu fault` 计数 = **0**。
2. **mesa/驱动栈**：`libegl-mesa0 / libgl1-mesa-dri / mesa-libgallium = 26.2.7-1`（Debian hi hold）；
   **无 turnip 包**——phoc 走的是内核 msm DRM 的 **EGL driver `msm`**，
   `GL renderer: Adreno (TM) 830v1`（00:27:59 与 09:40:50 两次会话均同）。
   即：渲染栈 = Mesa msm_dri（非 turnip/Freedreno 用户态直连），GMU OOB 超时属**内核 a6xx/GMU 侧**，
   phoc 的 `GPU reset (guilty)` 只是事后受害重建，不是用户态编译错误。
3. **会话 MESA_EXTENSION_OVERRIDE**（`/usr/local/sbin/elden-session-user:36`）：
   `export MESA_EXTENSION_OVERRIDE="-EGL_EXT_image_dma_buf_import_modifiers${MESA_EXTENSION_OVERRIDE:+ …}"`
   ——与 T124 判据 ③ 一致，dma-buf modifier 关闭策略在位；本轮压力未触发相关路径差异（无法证伪其与冻结的关联）。

## 3. 判读与下一手建议

- **分层结论**：① 内核 a6xx/GMU（OOB 超时 → hangcheck → CP TRANSLATION fault）是冻结的直接机制，
  本轮在 7.3.6 上 4 种手段 / ~7 min GPU 负载**未触发**；② EBUSY 先兆**独立可复现**（负载下 7 次/90 s），
  建议不再视其为「瞬态噪声」，而是与事故**时间强相关**的 KMS 提交争用信号（DSI bonded + dsc，`PITFALLS #292` 口径需按 T124 修订）；
  ③ 用户态无 turnip，归因不指向 Mesa 包版本。
- 下一手（按性价比）：
  1. **长时窗现场采样**：给用户日常使用挂后台 `journalctl -f -t phoc` + 每分钟 devfreq 采样，等自然复现（历史为夜间使用中触发，脚本化守株待兔优于主动压测）；
  2. **EBUSY 精确定位**：在 phoc `atomic.c:82` 失败分支加临时日志（drm_error 回传 errno 来源 atomic commit 的具体 object）或开 `drm.debug=0x2`（若下个 boot 可带 cmdline），区分是 crtc/plane 还是 mode-set 争用；
  3. **内核侧对表**：GMU OOB `GPU_SET: 0x0` 对上游 a6xx_gmu.c `a6xx_gmu_set_oob`，检查本树 7.3.1→7.3.6 diff 中 gmu/oob/hangcheck 相关提交是否已带回（事故在 7.3.1，当前 7.3.6 未复现，**不排除已被 7.3.6 缓解**——需在 7.3.6 上再跑一次长时窗才能下此结论）；
  4. 复现脚本留档：压力页 `/tmp/glstress.html`（设备侧，重启即失）；本轮 Firefox 标签仍开着该页（rAF 页面失焦后会被 Firefox 节流，不影响判读，可手动关掉）。

## 4. 复现命令（最小）

```
scripts/device-lock.sh bash -c 'timeout -k 5 90 ssh elden-root "export XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0; timeout -k 5 60 glmark2-es2-wayland 2>&1 | tail -4; dmesg | grep -cE \"hangcheck|gmu_set_oob|gpu fault\""'
scripts/device-lock.sh bash -c "timeout -k 10 40 ssh elden-root 'journalctl -b -k | grep -iE \"Loaded GMU\"'"
```
