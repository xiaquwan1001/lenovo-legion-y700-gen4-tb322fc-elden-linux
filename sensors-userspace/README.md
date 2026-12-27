# sensors-userspace/ — 传感器用户态（libssc / iio-sensor-proxy / sensorspd / hexagonrpcd 用户态）

本主题收口「Linux 用户态传感器栈」的研究报告、上游投递归档与后续补丁/脚本落点。

## 边界（什么在别处）

- **内核态**：SSC/ADSP 驱动、DTS、内核补丁与真机证据在 `kernel/sensors/`（`patches/`、`reports/`、`drafts/`、`pitfalls/`），不在本主题。
- **实际部署文件**：`distro/packaging/elden-userland/`（`files/`、`hooks/`、`build/`、`extra/`）与 `distro/rootfs/`、`distro/mobian/`，不在本主题。
- **容器/安卓侧**：`droidloom/`（Android sensors HAL）、`waydroid/`（容器 sensors UDP），不在本主题。
- **`phosh/` 侧**：phosh 旋转/Claim 生命周期代码与 `phosh/reports/` 其它文件由 phosh 主题管理；本主题两份上游草稿已归位 `sensors-userspace/drafts/`（`iio-sensor-proxy-upstream-20261224/`、`libssc-upstream-20261224/`）。

## 目录

- `reports/`：2026-12-24 传感器用户态调查报告（iio-sensor-proxy 3.9 契约 / #437/#441 / 25 s Claim 超时 / libssc 采样率与 Message 130、SSC 固件 rate 上机实验）。
- `drafts/iio-sensor-proxy/INDEX.md`：iio-sensor-proxy 上游投递归档（原 `device/drafts/freedesktop-upstream-20261221/iio-sensor-proxy/`）。
- `patches/`：`libssc-message130-20261227`（新）；旧批仍在 `kernel/sensors/patches/{libssc-20261221,iio-sensor-proxy-20261128,iio-sensor-proxy-20261128-v2}/`。`scripts/`、`pitfalls/` 为预留落点，探针/部署脚本仍在 `kernel/sensors/scripts/` 与 `distro/packaging/elden-userland/`，踩坑仍在 `kernel/sensors/pitfalls/`、`device/pitfalls/sessions/`。
- 历史迁移：原 `device/drafts/freedesktop-upstream-20261221/iio-sensor-proxy/` → `drafts/iio-sensor-proxy/`；`phosh/reports/` 传感器报告 → `reports/`。
- `archive/`：归档（默认检索跳过）。

- 报告内的 `phosh/reports/artifacts/...` 取证路径仍指向原处（本次未移动 artifacts）；旧 `phosh/reports/` 报告引用已在文件内更新为新路径。
