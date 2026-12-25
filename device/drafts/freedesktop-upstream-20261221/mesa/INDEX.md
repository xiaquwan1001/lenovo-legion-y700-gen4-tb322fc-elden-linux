# mesa（`mesa/mesa`）

## 现状（2026-12-21 只读现查）

- 上游：<https://gitlab.freedesktop.org/mesa/mesa>。
- 两处本地改动**均已在上游**：
  1. **a830 chip-id（DRM id `0xffff44050001`）**：上游提交 `2061a5ee6184`（2026-08-19，`freedreno: Add chip-id support for A830v1`，MR `!43878`，26.3 起；后续 `712e23c1` 改名为 `"Adreno (TM) 830"`）。26.1/26.2 已 EOL 分支无此行；本地 `kernel/display/patches/mesa-a830-20261203/a830-chip-id.patch` 是给在机 Debian `mesa 26.1.6` 的回移。上游 `main` / `26.3.1` 已有逐字节同行。
  2. **turnip lazy-memory 空指针**：上游 `78f9b71dd7c1`（2026-10-02，`anv, panvk, pvr, radv, tu, v3dv, vn: use new device memory report function`；关联 MR `!42828` merged 2026-10-02T10:33:49Z，sha `9046ec14…`）。本地 `kernel/general/patches/mesa-turnip-lazy-memory-report-20261218/0001-tu-fix-null-deref-for-lazy-memory-in-device-memory-report.patch` 只是 26.1.6 回移。

## 分类

**已上游化 / 本地旧分支回移（backport-only）**。无产品特例需要新上游 patch；不重复投递。

## 是否可投 / 阻塞

- **否（无需投递）**：本地补丁与上游已有提交等价，再投会被直接 close。
- 可选未做动作：将 `2061a5ee` 提名 backport 到 `mesa-26.2`（`kernel/display/drafts/mesa-turnip-830-44050001-20261208/README.md` §3：MR base/target 都指 `26.2`，`git cherry-pick -x 2061a5ee`，需用户批准）；这是 release-manager 流程，不是新代码。26.2 已到维护尾段，拒收无损失。
- 收尾条件（本地撤 divert/hold）：设备 `mesa-libgallium` ≥ 26.3 或 backport 落地后 26.2.9+ 且 §4 上机判据全绿（见 draft README）。

## 另见（非本清单投递项）

- `~/y700-elden/droidloom/external/src/droidloom/android/aosp-patches/` 有 Android AOSP 补丁集（含 `0007-minigbm-amdgpu-platform`、`0011-mesa-zink-kgsl`、`0014-mesa-background-cpu-placement`、`0016-mesa-turnip-hwui-queues`、`0018-mesa-ir3-alias-array-sources`、`0019-mesa-turnip-a722-no-bv`、`0022-mesa-monotonic-gl-names`、`0024-mesa-ir3-cache-source-identity`、`0028-mesa-android-app-shader-cache`、`0042-mesa-panfrost-g78-g710`、`0015-libdrm-empty-version-strings`、`0036-libdrm-2.4.134`、`0037-drm-ffi-syncobj-point` 等），属 droidloom/Android 构建树改动（AOSP 补丁格式、依赖 Android 分支/Soong），不是 freedesktop 上游可投格式，未纳入本整理包。

## 证据指针

- `kernel/display/patches/mesa-a830-20261203/README.md`（上游 26.3.1 已有行，file:line 证据）
- `kernel/display/drafts/mesa-turnip-830-44050001-20261208/README.md`（上游已有 `2061a5ee`/`712e23c1`；可选 26.2 backport 步骤）
- `kernel/general/patches/mesa-turnip-lazy-memory-report-20261218/{SENT.md,0001-*.patch}`（MR `!42828` / 上游 `78f9b71d`）
- 本轮只读读数：`../EVIDENCE/readonly-checks-20261221.md`

## 待办

- [ ] 等 Debian 26.3 进入 unstable/设备升级后，按 `mesa-a830-20261203/README.md` 回滚口径撤 `dpkg-divert`/`apt-mark unhold`（另属设备运维，不在本轮）。
- [ ] 可选：用户批准后做 `26.2` backport 提名（未做）。
