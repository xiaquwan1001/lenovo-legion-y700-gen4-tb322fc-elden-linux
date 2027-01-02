# phoc#438 回帖与 !838 转正式 MR 外发回读（2027-01-02）

- 授权：2027-01-02 用户明确放行「允许外发，以及从 draft 变正式 MR，按建议动作处理」。
- 凭据：从系统 keyring 读取 `gitlab.gnome.org`（`xuqianhui1001` OAuth token），直连 GitLab API，未打印、未落盘凭据。
- 边界：本轮无设备操作、无分支 push/rebase、无代码改动；未在 `!838` 发催审评论。

## 1. 数字结论（API 回读确认）

| 目标 | 链接 | 动作 | 回读结果 | 状态词 |
|---|---|---|---|---|
| `World/Phosh/phoc!838` | https://gitlab.gnome.org/World/Phosh/phoc/-/merge_requests/838 | `PUT` 标题去除 `Draft: ` → 获授权后 `PUT /rebase` 服务端 rebase 到 `main` `0aea1d6d` | `draft=false`，`state=opened`，`has_conflicts=false`，`head_sha=b964a1d3`（保留原 commit 信息与 trailers），新 `pipeline=1177721/success`（14/16 success，必填 job 全绿，仅 `check-format` allow_failure 警告 + `sanitizers:arm64` manual） | 未解（等维护者评审） |
| `World/Phosh/phoc#438` | https://gitlab.gnome.org/World/Phosh/phoc/-/issues/438#note_2981682 | `POST` 回复 `kramer650` 与 `guidog` 2027-01-01 新评论 | HTTP 201；note `2981682`（`created_at=2027-01-02T02:22:44.069Z`）；回读 `body` 逐字符匹配 | 未解（等后续讨论；动画系列待 `!838` 落地后提 MR） |
| `World/Phosh/phoc#438`（实机补充） | https://gitlab.gnome.org/World/Phosh/phoc/-/issues/438#note_2981718 | `POST` 补充四档真机对照、预算路径实测与 150 ms 默认值结论（2027-01-02 获用户授权补充） | HTTP 201；note `2981718`（`created_at=2027-01-02T03:43:06.705Z`，`author=xuqianhui1001`）；回读 `body` 逐字符匹配 | 未解（等后续讨论与 `!838` 评审） |

## 2. 触发背景（2027-01-01 新评论）

- `kramer650`（note `2981256`，15:13Z）：在 FuriLabs FLX1s（MT6877 / Mali-G68 / libhybris，GTK3 phosh 0.58 + phoc 0.44 / wlroots 0.17）用 `WAYLAND_DEBUG=server` 实测旋转等待——phosh 恒为最慢客户端，所有 layer surface 达到最终尺寸中位 245–300 ms（锁屏 296 ms，范围 266–365 ms），top panel 多一次旧高度重排往返（+30–60 ms）；提出愿意测试后续系列。
- `guidog`（notes `2981265` / `2981266`，15:43–15:44Z）：澄清 FLX\* 出现错位/半成品帧是 phoc 0.44 太老所致，上游自 phoc 0.45（`!619`）已有黑盾牌过渡，#438 仅改变过渡类型。

## 3. 回帖正文（note `2981682`）

```markdown
Thanks @kramer650 for the FLX1s measurements — they line up closely with what I measured on SM8750 (1904×3040 @ 165 Hz, phoc 0.59 / wlroots 0.20.2, clean lock screen via `wlr-randr --transform`, n=11 per arm under a 65 Hz `wlr-screencopy` probe):

- Freeze/transaction wait (`commit` to first new frame): **174–424 ms** on logical-size-changing rotations (portrait↔landscape), and **2.5–15 ms** on same-size flips (90↔270, 180↔normal).
- A/B of the early 350 ms prototype vs freeze-only: the transition did not slow down the layout transaction itself (paired Δfreeze median **-5 ms**), but running a fixed 350 ms fade afterwards added **+321 ms** median to total time to settle (217 ms → 553 ms). That's lock-screen only and includes screencopy load, so absolute numbers are heavier than normal use.

Since upstream phoc already runs a 150 ms `phoc_output_lower_shield()` fade after the layout transaction finishes (`T_txn + 150 ms`), replacing the shield raise with a frozen frame + crossfade replaces that 150 ms tail rather than stacking on top of it. To avoid adding a regression on slower setups (like the Moto G10 numbers in phosh!1986), I reworked the local transition patch to:

- lower the default `output-transition-duration` (200 ms, or even 150 ms to stay at 0 ms net delta vs the current shield fade; `0` = freeze-only);
- cap the fade to 150 ms when the frozen transaction already took ≥400 ms, and skip the fade completely at ≥1000 ms (which also covers the 3 s transaction timeout).

That budget adjustment is build-tested only so far; I haven't re-run an on-device A/B against stock shield yet.

Re testing on FLX1s: the per-output transaction prep is in !838 (now marked ready for review). Once that lands (or settles), I'll rebase the freeze/transition series on upstream `main` and post it — testing against current phoc with embedded wlroots makes much more sense than backporting to 0.44.

Assisted-by: pi coding agent (LLM)
```

## 4. 证据来源与未上机边界

- SM8750 A/B 实测来源：[t136-latency-ab-r122-20261217.md](../../rotation/reports/t136-latency-ab-r122-20261217.md)（锁屏 + 65 Hz screencopy 探针，n=11/臂）。
- 预算收敛补丁整理（2027-01-02 本地准备）：已将 `0001`–`0005`+`0006` 重基到当前 `main` `0aea1d6d` + `!838` (`b964a1d3`)，把 `0006` 并入 `0005`、修复多输出 `committed` 误清过渡、抽出 `phoc_output_transition_budget_ms()` 并新增 5 项 GLib 单元测试 `tests/test-output-transition.c`；补丁导出至 [phoc-anim-budget-20270102/](../../rotation/patches/phoc-anim-budget-20270102/README.md)。arm64 chroot 静态内嵌 wlroots 0.20.2 两件（基线黑盾牌 `bcf8fcfdf34f5839…` 与过渡预算件 `57e800705d066e11…`）均构建 PASS、`meson test` 4/4 PASS（`output-transition` 5/5），预置于 `device/out/phoc-438-ab-prep-20270102/`。
- **真机四档对照与预算阈值实测（2027-01-02 已完成，`t-20270102-bbc6a5`）**：详报见 [phoc-438-budget-ab-20270102.md](../../rotation/reports/phoc-438-budget-ab-20270102.md)。四档（A/B/C1/C2）× 三场景（锁屏 + 解锁前台 `foot` + 解锁前台 `firefox`，各 11 次旋转）+ 5 组 `phoc-layer-stall`（`550/1200/never`）。按[归档 CSV](../../rotation/reports/phoc-438-ab-20270102-data/summary.csv)复核为 251 次（主对照 132、预算 20、首轮另存 99），0 crash/assertion/GPU reset；原回执 260 次中多出的 9 次未证实。主对照 A 录得 779 帧纯黑、B/C1/C2 全部 **0 黑帧**；竖↔横旋转上 C1（150 ms）事务后尾段比 A 快 18–66 ms（3 s Stevia 超时自动跳过快 90 ms）；`≥400 ms` 封顶 150 ms 与 `≥1000 ms` / 3 s 超时跳过 20/20 命中预期（含 journal `g_debug` 读数）。据此定稿推荐默认值为 **`150 ms`**（待 `!838` 落地后提 MR 前调 schema 默认与单测）。
- `!838` 现态：已服务端 rebase 到 `0aea1d6d`（新 head `b964a1d3`），`pipeline=1177721/success`，无冲突；多输出与物理热插拔 HIL 仍 **未上机**。
