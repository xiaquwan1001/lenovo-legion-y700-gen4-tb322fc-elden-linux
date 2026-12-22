---
status: active
verified_at: 2026-12-22
review_after: 2027-03-22
source_commit: d924173c00b54a36a20c61cbca6bea031f4133e2
---
# armlinux-ime — TRAJECTORY（方向 / 判据 / 未决）

> 本文只保留方向决策、判据与未决；提交/文件/报告计数与阶段流水不入本文，统一用 `git log` / `git ls-files` 现场生成。
> 旧版流水可从 git 历史复核：`git log -p -- TRAJECTORY.md`。

## 1. 方向与边界

- 中文输入法 / 虚拟键盘通用跟进仓：zh-ime、fcitx5/Rime、phosh-osk-stevia、OSK focusd 与 completer。
- 设备 profile/包装件留源仓（见 `MIGRATION.md` 与 `README.md` 边界节）；stevia 源码补丁与上游 MR 台账归 `armlinux-phosh`，本仓负责输入法栈语义、规格与验收判据。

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
- 红线检查：`python3 tools/redline-check.py` 必须 rc=0（基线见 `tools/redline-allowlist.tsv`，只减不增）。
- 轨迹时效：`python3 tools/trajectory-check.py`（front-matter 必填/active 过期），`--selftest` 阴性样本必红。

## 4. 未决与后续

- **红线收敛**：allowlist 仍涵盖历史 `reports/` 与设备侧已安装二进制/服务/包名/环境变量（按约定不改名）；可安全清理脚本/文档里的宿主机绝对路径与 sysroot/slot 参数，逐处 `--update` 收紧。
- **报告记录的未收口项**：T49 真手指验证、语音键面板点击、0.59 下 RIME schema 缺失、foot 等非文本客户端收起后回调、#436 上游争议与撤回稿、上游 osk-stub 改名 stevia 后补丁 rebase（短命资产）。
- **上游跟进**：phoc/stevia 新版本 rebase 与补丁重打、上游反馈回帖；`patches-userland/zh-ime-pipe-selection-20261220/` 为 pipe 协议草稿，投递归 `armlinux-phosh`。

## 5. 时间线入口与证据指针

- 完整提交史：`git log --reverse --date=short --pretty='%h %ad %s'`；文件级改动：`git log --reverse --stat`。
- 迁移 provenance：`MIGRATION.md`、`README.md`（tag 名见 `MIGRATION.md`）。
- 报告与补丁：`reports/`、`patches-userland/` 各 README/BUILD.md；源仓证据在源仓 `reports/`、`TASKS/`、`PITFALLS/`（见 `MIGRATION.md`）。
- 检查入口：`python3 tools/redline-check.py`；`python3 tools/trajectory-check.py`（`--selftest`）。
