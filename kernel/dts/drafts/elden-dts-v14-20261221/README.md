# elden 板 DTS v14 = v13 的 v2（补 board firmware-name + 删 GMU 段）

投递前置：2026-12-21 Konrad 回复 `<01b59b62-1dbd-4a51-9b7e-0e3e4f13204a@oss.qualcomm.com>`
（回复线程 `<20261221081350.822168-1-xiaqinghuan@mail.ustc.edu.cn>`）提两条：

1. `firmware-name` override 必须有（同一 rootfs 跨多设备），照别的 board DTS；
2. commit message 的 GMU 段与本 patch 无关 ⇒ 删。

sashiko-bot（`<sashiko-outbox-281211@kernel.org>`）同两条（Medium firmware-name / Low GMU 段），无其他 finding。

## 件（1 枚，无 cover letter）

| 文件 | 内容 |
|---|---|
| `v14-0001-arm64-dts-qcom-sm8750-lenovo-elden-enable-iris-video.patch` | `&iris { firmware-name = "qcom/sm8750/LENOVO/elden/vpu35_4v.mbn"; status = "okay"; };`；Subject = `[PATCH v2] ...`（SEND.conf `PATCH_VERSION=2`） |

## 名字与口径依据

- 路径前缀 `qcom/sm8750/LENOVO/elden/`：本板参考 DTS 的 adsp/cdsp 用同一前缀，且 Lenovo 上游板
  （x1e80100/sc8280xp）都用 `LENOVO/<型号>/` 大写厂商目录。
- 文件名 `vpu35_4v.mbn` = 厂商签名件原名（`kernel/display/reports/artifacts/hwdec-iris-20261127/vpu-firmware-sha256.log`）；
  上游别的板同样用厂商文件名做板级路径（如 milos fp6 的 `vpu20_2v.mbn`）。
- 驱动侧 `iris_load_firmware()` 优先读 DT `firmware-name`；内容（VPU 3.5 / Gen2）不变 ⇒ 行为不变，仅是路径。
- 本机设备动作：把 `/lib/firmware/qcom/vpu/vpu35_p4.mbn`（同内容，改名装过）复制到
  `/lib/firmware/qcom/sm8750/LENOVO/elden/vpu35_4v.mbn`；旧路径保留（当前跑的内核 DT 仍用默认名）。

## 门禁（2026-12-21）

| 门 | 结果 |
|---|---|
| `gate-upstream-dtbs.sh --base ca0eb21c2777` | G1 GREEN / G2 GREEN（0E/0W/0C）/ G3 SKIP（无 binding）/ G4 4 条（= v13 同 4 条存量，无新增）/ G5 md5 与 GATES.md 一致 |
| `send-preflight` | 待投递日（2026-12-23 起）跑；本周 v13 已投，同族间隔 ≥2 天 |
| 频率门 | 最早 2026-12-23 08:13:50Z 之后（v13 实发 2026-12-21 08:13:50Z） |
