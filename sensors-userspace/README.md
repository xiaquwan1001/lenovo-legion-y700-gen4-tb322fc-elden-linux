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
- `patches/`、`scripts/`、`pitfalls/`：预留落点。当前本地补丁仍在 `kernel/sensors/patches/{libssc-20261221,iio-sensor-proxy-20261128,iio-sensor-proxy-20261128-v2}/`，探针/部署脚本仍在 `kernel/sensors/scripts/` 与 `distro/packaging/elden-userland/`，踩坑仍在 `kernel/sensors/pitfalls/`、`device/pitfalls/sessions/`。
- `archive/`：归档（默认检索跳过）。

## 迁移来源（旧路径 → 新路径）

| 旧路径 | 新路径 |
|---|---|
| `phosh/reports/iio-437-441-libssc-background-20261224.md` | `sensors-userspace/reports/iio-437-441-libssc-background-20261224.md` |
| `phosh/reports/iio-claim-release-25s-20261224.md` | `sensors-userspace/reports/iio-claim-release-25s-20261224.md` |
| `phosh/reports/iio-sensor-proxy-contract-20261224.md` | `sensors-userspace/reports/iio-sensor-proxy-contract-20261224.md` |
| `phosh/reports/libssc-firmware-rate-device-test-20261224.md` | `sensors-userspace/reports/libssc-firmware-rate-device-test-20261224.md` |
| `phosh/reports/libssc-firmware-sample-rate-research-20261224.md` | `sensors-userspace/reports/libssc-firmware-sample-rate-research-20261224.md` |
| `phosh/reports/libssc-message130-research-20261224.md` | `sensors-userspace/reports/libssc-message130-research-20261224.md` |
| `phosh/reports/libssc-sample-rate-research-20261224.md` | `sensors-userspace/reports/libssc-sample-rate-research-20261224.md` |
| `device/drafts/freedesktop-upstream-20261221/iio-sensor-proxy/INDEX.md` | `sensors-userspace/drafts/iio-sensor-proxy/INDEX.md` |

- `phosh/reports/sensorproxy-*.md`：迁移时不存在。
- `device/reports/`、`distro/` 文档：迁移时未发现纯属传感器用户态/上游投递的独立 `.md` 报告（`device/reports/` 命中仅跨主题索引或附带提及；`distro/` 命中均为部署/打包说明，已在上述边界保留）。
- 报告内的 `phosh/reports/artifacts/...` 取证路径仍指向原处（本次未移动 artifacts）；旧 `phosh/reports/` 报告引用已在文件内更新为新路径。
