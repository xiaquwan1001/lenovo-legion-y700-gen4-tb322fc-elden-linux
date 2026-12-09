# pipewire-sbc-channel-mode-20261209 — 上游化立项备料（T112）

**状态（2026-12-09）：用户已放行「可以投」，但 API 实投被反垃圾拦** —— `POST /projects/pipewire%2Fpipewire/issues` = **HTTP 409 `needs_captcha_response`（spam_log_id 58022）**，需网页 reCAPTCHA。
⇒ 改由用户在浏览器一键发（`TASKS/HUMAN.md` H29）：标题 = `issue-draft.md` 首行去 `# `，正文 = 其余全文（含 AI 披露行）。发完把 iid/URL 记回本文件与 `TASKS/next/T112.md`。

## 内容
- `issue-draft.md` — 拟提交到 gitlab.freedesktop.org/pipewire/pipewire 的新 issue 草稿（正文不含机型名，型号只在 evidence 附录）。
- `evidence/evidence.md` — 空口证据表、源码行号定证、查重记录、复现命令。实际抓包文件在仓库 `out/bt-a2dp-r69c/`（未复制，按 md5 引用）。

## 技术定证（pipewire 1.6.11 tag，逐行核过）
- `a2dp-codec-sbc.c` L121–126 `sbc_channel_modes[]` JOINT_STEREO 优先；L175–179 `codec_select_config()` 无条件取最高分。
- settings 传入但被 SBC 忽略（`bluez5-dbus.c` L806/L4855 传 `global_settings`/device settings；`a2dp-codec-sbc.c` 不读）。
- 全目录唯一被读的 codec settings：`bluez5.a2dp.aac.bitratemode` / `ldac.quality` / `opus.pro.*`。
  **结论：目前没有任何 env/SPA key 能影响 SBC channel mode ——「没有」。**

## 查重结论（GET only，2026-12-09）
无直接撞车。最近缘：pipewire#5545（AirPods Max 单耳在 SBC-XQ，方向相反）、#5608（per-device features 讨论，可交叉引用）、MR#430（endpoint 排序）。**属新开 issue。**

## 三形态取舍
| 形态 | 改动面 | 对其它耳机影响 | 维护者可能反对 | 答复 |
|---|---|---|---|---|
| (a) 暴露 `bluez5.a2dp.sbc.channel-mode`（推荐） | `a2dp-codec-sbc.c`：`codec_init_props`（仿 AAC L280–291）+ `codec_select_config` 一处偏置；文档一行 | 默认行为不变；显式配置者自担风险 | 「又一个旋钮」「应做 per-device 表」 | AAC/ldac/opus 已有同类 key 的先例；quirk 表无法表达「用户想换 mode」的场景 |
| (b) quirk 表加条目 | `bluez-hardware.conf` + `no-features` 语义扩展（加 `no-sbc-joint` 之类） | 需按名字匹配，覆盖不了同型号不同批次；机制要扩 | 「按型号黑名单不可扩展」，且需要新 feature 位 | 仅作 (a) 被否时的退路或补充 |
| (c) 只写文档 | `spa/plugins/bluez5/README-SBC-XQ.md` 提一句 workaround | 无 | — | 不解决用户侧无 API 的问题，仅作 issue 附注 |

**推荐 (a)**；被否退路：退到 (b) 或并入 #5608 的 per-device settings 框架。

## 投递闸
- 本条属**新开 issue**（不是既有线程回帖）⇒ 投递前须用户一句话放行。
- 现口径：`.pi/AGENT-OPS.md`「send-approval」/外发审批节（外发动作一律先经用户批准，mail-io 角色执行）；本目录 README 即投递前检查点，批准后由 mail-io/总管按 issue-draft.md 原文 POST。

## AI 披露
草稿末行已含：「Prepared with AI assistance (Claude); verified against local reproductions by a human.」
