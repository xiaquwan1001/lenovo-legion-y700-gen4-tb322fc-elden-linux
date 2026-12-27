# armlinux-ime — TRAJECTORY（方向 / 判据 / 未决）

> 本文只保留方向决策、判据与未决；提交/文件/报告计数与阶段流水不入本文，统一用 `git log` / `git ls-files` 现场生成。
> 旧版流水可从 git 历史复核：`git log -p -- TRAJECTORY.md`。

## 1. 方向与边界

- 中文输入法 / 虚拟键盘通用跟进仓：zh-ime、fcitx5/Rime、phosh-osk-stevia、OSK focusd 与 completer。
- 设备 profile/包装件留源仓（溯源与边界用 `git log -3 -- ime/MIGRATION.md ime/README.md` 复核）；stevia 源码补丁与上游 MR 台账归 `armlinux-phosh`，本仓负责输入法栈语义、规格与验收判据。

## 2. 关键决策与路线

1. **候选条自画 → 放弃**：自编 layer-shell 候选条对 ack_configure 有竞态会崩，候选窗由 `fcitx5-gtk` 自己画。
2. **抢 `zwp_input_method_v2` 槽位 → 放弃**：会挤掉 squeekboard 导致没有键盘，改用 focusd 读 kimpanel 聚焦信号再调 `sm.puri.OSK0.SetVisible`。
3. **OSK 不弹的根因路线**：phoc 版本门 → `GTK_IM_MODULE=fcitx` 遮蔽 text-input-v3 → 候选窗 classicui/IC 问题 → 焦点超时与候选条分层。
4. **双栈 → 单栈收敛**：fcitx5 与 OSK 在 input-method-v2 槽位互斥，收敛到 phosh-osk-stevia + completer（pipe/rime），fcitx5 路径退出。
5. **OSK 后端与版本路线**：squeekboard → phosh-osk-stub 0.46 补丁系列 → 0.59 整批上机（根因 = 缺 `mobi.phosh.phoc` gschema）→ schema/补丁对齐。
6. **中文候选引擎**：pipe completer 首落 → GB2312 一级字 → CC-CEDICT + jieba 词频 → 简拼 + 声调归一 → 简拼前缀 v5.1。
7. **判据从人工到机器**：体检脚本 → `ime-single-stack.sh` C1–C9 → `osk-flows.sh`（含 selftest 打桩与变异剧本）→ r73 三面实测驱动 `osk-face-run.sh`。
8. **上游交互**：Mobian MR !46、fd.o #343 回复、phoc #436 / MR !830 从证伪到撤回稿、上游 ping 与 GitLab 投递。

## 3. 判据与红线

- 机判优先：`scripts/ime-single-stack.sh`（C1–C9）、`scripts/osk-flows.sh` + `osk-flows-selftest.sh`、`scripts/ime-pipe-proto-selftest.sh` 等，报告读数可复核。
- 通用代码/文档不写产品/机型特例。

## 4. 未决与后续

- **报告记录的未收口项**：T49 真手指验证、语音键面板点击、0.59 下 RIME schema 缺失、foot 等非文本客户端收起后回调、#436 上游争议与撤回稿、上游 osk-stub 改名 stevia 后补丁 rebase（短命资产）。
- **上游跟进**：phoc/stevia 新版本 rebase 与补丁重打、上游反馈回帖；`stevia-formal-ime/drafts/zh-ime-pipe-selection-20261220/` 为 pipe 协议草稿（留档不投），正式方向见 `stevia-formal-ime/drafts/stevia-formal-ime-protocol-20261221/`，投递归 `armlinux-phosh`。
- **路线 4 收口进度（2026-12-20 路线）**：N1 补丁映射（11/11 判词）与 N3 上游只读复核**已收口**（`reports/ime-osk-patch-inventory-20261220.md`、`reports/ime-osk-upstream-recheck-20261220.md`，后者裁定 `!348` 已合并、不得再投 cleanup）；pipe 协议提案已改走正式 D-Bus completer 方向，2026-12-22 在开放 `stevia#57` 发了短评 note `2973691`（`#131` 保持 closed 未碰）；N4 判据脚本「stock 0.59 / overlay 两态」主机侧适配**已收口**（`reports/ime-osk-criteria-stock-059-20261220.md`；离线自检：`osk-flows-selftest.sh` 62/62、`ime-single-stack.sh --check` 无设备 SKIP）；**未收口**：N5 `stevia#120` grab 设计笔记、真机 D-Bus 往返延迟（未上机）；证据 `stevia-formal-ime/drafts/stevia-formal-ime-protocol-20261221/NEXT-STEPS.md` §3。

## 5. 时间线入口与证据指针

- 完整提交史：`git log --reverse --date=short --pretty='%h %ad %s'`；文件级改动：`git log --reverse --stat`。
- 迁移 provenance：`MIGRATION`、`README`（tag 名用 `git log -3 -- ime/MIGRATION.md` 复核）。
- 报告与补丁：`zh-ime/{patches,reports,scripts}`、`phoc-ime/{patches,drafts,reports}`、`stevia-formal-ime/{drafts,scripts,reports}` 各 README/BUILD；主题根 `reports/` `scripts/`；源仓证据在源仓（溯源用 `git log -3 -- ime/MIGRATION.md` 复核）。
