# LANE c — ATL 线推进：真墙② GLES/SurfaceView（worker）

> 账 = `.pi/plans/2026-12-05-第十八轮-精简-文档核实-ATL-与-limbus/`。判据 = `PLAN.md` §2 lane c + `gate.sh --lane c`。
> 背景：`TASKS/next/T105.md` / `archive/20261219-reports-old/t105-atl-p1-20261204.md` / `reports/atl-opensles-20261205.md`。

## 目标（二选一即可，但必须到「定因级」）
- **A：跨过** —— `gles3jni` 从 `3-native gl`（GLThread 拿不到 EGL surface）前进到 `5-window ran_ok`；或
- **B：定因** —— 给出 ATL 侧**具体 `file:line`** 的缺口（缺哪个 EGL/WSI 路径）+ 上游现状（是否有人在做）+ 最小改动方案，附失败调用栈原文。

**不许**停在「试了几种环境变量都不行」。

## 手法（按代价排，先做最小桩）
1. 只读读 ATL 源码（`~/.local/atl-20261204`，**只读**）：`android/surface*`、`libEGL`/`libGLESv2` 实现、`ATL_DIRECT_EGL`、`GtkGraphicsOffload`、`bionic_vkGetPhysicalDeviceSurfaceCapabilitiesKHR` 附近，弄清 SurfaceView→EGL surface 的真实链路。
2. 在 `out/atl-t108-20261205/` 做**最小可复现桩**（C 或脚本）：surfaceless EGL（`EGL_PLATFORM_SURFACELESS_MESA`）/ gbm (`wl_drm`) 后端各自能不能拿到 context、能不能 draw。
3. 再把可行那条接进夹具：可改 `scripts/atl-run.sh` / `scripts/atl-sandbox.sh`（保留既有 `:0` 隔离断言 `env -u WAYLAND_DISPLAY` ×2 + `REFUSE`），新增 `scripts/atl-gles-surface.sh`（`--help` + `--self-test`）。
4. 顺手（不阻塞主目标）：真库 `~/.local/atl-opensles-20261205` 经 `cfg.d` 映射进沙箱（不装系统），看「64 条 GL 行」能否归因剥离。

## 硬线
- GUI **一律** `vscreen exec lob-remake -- <cmd>`，禁 `:0`、禁 `Xvfb :N`；`vscreen list` 里 `limbus`/`lob-capture` 不是你的。
- `~/.local/atl-20261204` 只读；不装系统包（确需先报父代理）；不碰 `INDEX.md`/`TASKS/**`。
- 不 commit。

## 产出
- `out/atl-t108-20261205/`：stages.tsv、矩阵 tsv（≥4 枚 APK：`demo_app`/`gles3jni`/`sample_sdl2_app`/`ndk_sample_endless_tunnel`）、原始日志。
- `reports/atl-gles-surface-20261205.md`：目标/手法/每枚 APK 读数（stage/attribution）、失败调用栈原文、`git diff --stat`（改动面）、回滚（删哪个前缀/文件即净）、`Re:` 后续一条。
- 不回归：`demo_app` 与 `ndk_sample_endless_tunnel` 必须仍 `ran_ok`；`gles3jni` 至少不退化。

## 验收
`bash .pi/plans/2026-12-05-第十八轮-精简-文档核实-ATL-与-limbus/gate.sh --lane c` → rc=0，rc 与关键数字写进报告末尾。
