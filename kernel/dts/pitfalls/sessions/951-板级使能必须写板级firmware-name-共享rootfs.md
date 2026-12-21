# #951 板级使能 iris 必须写板级 `firmware-name`（同一 rootfs 跨多设备），commit message 只写本 patch 相关

- **日期**：2026-12-21（Konrad Dybcio 回复 `<01b59b62-1dbd-4a51-9b7e-0e3e4f13204a@oss.qualcomm.com>`，回复线程 `<20261221081350.822168-1-xiaqinghuan@mail.ustc.edu.cn>`；sashiko-bot `<sashiko-outbox-281211@kernel.org>` 同两条）
- **场景**：`[PATCH 1/1] arm64: dts: qcom: sm8750-lenovo-elden: enable iris video codec` 只写 `&iris { status = "okay"; };`，并依赖驱动默认固件名 `qcom/vpu/vpu35_p4.mbn`；commit message 另带一段与 patch 无关的 GMU 说明。
- **Konrad 原话（要求）**：
  1. "This very much needs an override, so that you can have the same rootfs shared across many devices. See other board DTs." ⇒ 板级必须写 `firmware-name` 指向板专属路径。
  2. "How is this relevant?"（对 GMU 段）⇒ commit message 只留本 patch 直接相关的内容。
- **判据/口径**：
  - 同为 SM8750 的 `sm8750-mtp.dts`/`sm8750-qrd.dts` 用默认名只是因为参考板通常共用 Qualcomm 固件；第三方板不能照抄。
  - 上游同类板（x1e80100 Lenovo、milos fp6、lemans 等）全部在 `&iris` 里写 `firmware-name = "qcom/<soc>/<VENDOR>/<model>/<vendor-fw-file>.mbn";`。
  - `&iris`/其它带固件的节点（adsp/cdsp/gpu_zap_shader）板级覆盖必须带板级 `firmware-name`；驱动默认名只作参考板兼容，不作新板依赖。
  - 提交正文只描述本 diff 的硬件/软件事实；无关子系统说明（如本板未改的 gmu reg）移出 commit message。
- **实例修法**：v14（`kernel/dts/drafts/elden-dts-v14-20261221/`）= v13 的 v2：
  `firmware-name = "qcom/sm8750/LENOVO/elden/vpu35_4v.mbn";`（厂商签名件原名），commit message 删 GMU 段。
  设备侧固件同时装到新路径 `/lib/firmware/qcom/sm8750/LENOVO/elden/vpu35_4v.mbn`（sha256 `9f6352d5…e6c7`）。
- **链接**：线程邮件见 `kernel/dts/drafts/elden-dts-v14-20261221/SENT.md`；patch v2 门禁见同目录 `GATES.md`。
