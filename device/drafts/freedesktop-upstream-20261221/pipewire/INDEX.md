# pipewire（`pipewire/pipewire`）

## 现状（2026-12-21 只读现查）

- 上游：<https://gitlab.freedesktop.org/pipewire/pipewire>。
- issue **#5659**：`opened`，作者 `xuqianhui`，`created_at=2026-12-15T12:28:14.314Z`，`updated_at=2026-12-21T03:11:42.151Z`，`notes=0`，label `bluetooth`：
  - 标题：`bluez5: SBC channel mode is not selectable; TWS headset renders joint-stereo stream in one ear only`
  - URL：<https://gitlab.freedesktop.org/pipewire/pipewire/-/work_items/5659>
  - 正文与本地草稿 `kernel/audio/drafts/pipewire-sbc-channel-mode-20261209/issue-draft.md` 基本一致（12-09 草稿 2775 字符 vs 线上 2822 字符；差异仅表格分隔符、段落换行与 AI 披露用 `_..._` 斜体；技术内容一致）。
  - 线上正文已含根因行号（`a2dp-codec-sbc.c` L121–126 / L175–179，`bluez5-dbus.c` L806/L4855）、证据表、推荐方案（暴露 `bluez5.a2dp.sbc.channel-mode`）。

## 本地改动分类

- **只有 issue 提案，没有代码补丁**：本地目录 `kernel/audio/patches/pipewire-sbc-channel-mode-20261209/` 只有 `README.md` + `evidence/evidence.md`；草稿在 `kernel/audio/drafts/pipewire-sbc-channel-mode-20261209/issue-draft.md`。
- 变更面（待维护者接受后再写代码）：`a2dp-codec-sbc.c` 读 `bluez5.a2dp.sbc.channel-mode`（仿 AAC `codec_init_props`）+ `codec_select_config()` 偏置 + 文档一行；默认行为不变。
- 先前（12-09）API 投递被 `409 needs_captcha_response` 拦；后已由用户/浏览器路线发出（现查 #5659 在线上）。

## 是否可投 / 阻塞

- **本轮无 patch 可投**（未编写代码补丁，不能伪造测试读数/未验证补丁）。
- 阻塞：等维护者回应（是否走 per-codec setting vs 并入 #5608 per-device 框架）；维护者接受后再按方案 (a) 写补丁并做本机复现验证。
- 查重（12-09 GET + 12-21 现查）：无同题；最近缘 `#5545`（AirPods Max SBC-XQ 单耳，方向相反）、`#5608`（per-device configurable features，可交叉引用）、`#5656`（新开，不相关）。

## 后续前置

1. 等 #5659 回复。
2. 若接受：写 pipewire 代码补丁（针对当前上游版本；附 `pipewire` 构建/测试读数），不要与机型名绑定；按上游惯例披露 AI 辅助。
3. 不需要额外 fork（用户已有 fd.o 账号；fork 视需要再建）。

## 证据指针

- `kernel/audio/patches/pipewire-sbc-channel-mode-20261209/README.md`（三形态取舍/查重/投递闸）
- `kernel/audio/patches/pipewire-sbc-channel-mode-20261209/evidence/evidence.md`
- `kernel/audio/drafts/pipewire-sbc-channel-mode-20261209/issue-draft.md`
- `device/out/bt-a2dp-r69c/`（抓包/证据原件，README 按 md5 引用）
- 本轮只读读数：`../EVIDENCE/readonly-checks-20261221.md`
