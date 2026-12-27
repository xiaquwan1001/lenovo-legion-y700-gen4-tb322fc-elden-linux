# SENT — audioreach-topology PR #99 rework 实际外发（2026-12-27）

- 上游：`linux-msm/audioreach-topology` PR **#99** <https://github.com/linux-msm/audioreach-topology/pull/99>
- 实际 head：`8237a665c7ae24d515900b3ad4010b8d112223ab`；标题：`topology: qcom: add Lenovo Legion Y700 Gen4 topology`
- 本文档记录 **2026-12-27 用户实际外发的精简版 PR 正文 / ping 评论**（从 GitHub API 回读，见下）。
- 本目录 `PR-BODY.md` / `PING-COMMENT.md` 为投前备料**旧稿**（含构建字节数/sha256/时间戳/重复读数/message-id 等），已被实际外发版取代，勿再当现文引用。
- 规则落点：`upstream/etiquette/SKILL.md` §7「PR/MR 正文与 Issue 正文取舍」。

## 实际 PR 正文（回读）

```markdown
Add sm8550/SM8750-Lenovo-Y700-Gen4.m4 and its TPLGS entry.

The Lenovo Legion Y700 Gen4 (TB322FC, SM8750) drives two Awinic AW88461
I2S amplifiers on Secondary MI2S, headset playback on RX_CODEC_DMA_RX_0,
and an analog microphone on TX_CODEC_DMA_TX_3. The kernel requests
qcom/sm8750/Lenovo-Y700-Gen4-tplg.bin (from driver_name and card name),
so the board has no working audio without it.

The board file lives under sm8550/ because SM8750 boards reuse
sm8550/SM8550-HDK.m4 as their base in CMakeLists.txt, like SM8750-MTP
and SM8750-QRD. MultiMedia1 is the playback frontend and MultiMedia3 the
capture frontend.

This replaces a withdrawn linux-firmware submission of the same binary,
per Dmitry Baryshkov's request to keep the firmware copy from drifting
from its source.

Verified on the tablet: the new binary gives 2 PCMs and 129 controls,
bare ALSA playback passes 6/6, AW88461 registers match the baseline, and
an audible tone is present at sink volume 0.55 but not at the default
0.18. Booting the new file requires updating the initramfs copy in the
boot image, since the card probes before switch_root. Headset and TX3
analog capture were not re-tested.

The topology was drafted with an AI assistant; I checked every line and
verified the build and measurements myself.

Assisted-by: pi coding agent (LLM)
```

## 实际评论：rebase + 清理 + 请批 CI（[comment 8114595419](https://github.com/linux-msm/audioreach-topology/pull/99#issuecomment-8114595419)，2026-12-27T07:13:00Z）

```markdown
Rebased onto current main and cleaned up:

- board file is now sm8550/SM8750-Lenovo-Y700-Gen4.m4, since SM8750
  boards reuse sm8550/SM8550-HDK.m4 as base in CMakeLists.txt; say if
  you would rather see a separate sm8750/ directory
- dropped the unused MultiMedia2 playback frontend; MultiMedia1 is
  playback, MultiMedia3 capture

Re-verified on the tablet after the rebase: 2 PCMs, 129 controls, bare
ALSA playback 6/6 rc=0, AW88461 registers match baseline. An audible
tone at sink volume 0.55, not at default 0.18. Booting the new file
needs the initramfs copy updated (card probes before switch_root).
Headset and TX3 capture were not re-tested.

The Builds workflow has not run for this PR; could a maintainer approve
it so CI can run?

Assisted-by: pi coding agent (LLM)
```

## 与旧备料稿的主要删减（按 §7）

- 删构建产物细节（13268 bytes、sha256、main 592149f、旧件 18236 B/sha256）、长 message-id、调试时间戳（6.47 s / 8.07 s）、负对照/stock 恢复现场。
- 删重复测试数据（旧正文与 ping 各写一遍 2 PCM/129 controls/6-6/寄存器/0.55/0.18）；只在正文留摘要、评论留更新摘要。
- 删 `translated the remaining comments to English` 等低价值清理项。
- 正文按「改了什么 → 为什么 → 怎么验证 → 已知限制/风险 → Assisted-by」组织；设备详细测量/原因见报告与旧稿。
