# phoc#438 回帖与 !838 转正式 MR 外发回读（2027-01-02）

- 授权：2027-01-02 用户明确放行「允许外发，以及从 draft 变正式 MR，按建议动作处理」。
- 凭据：从系统 keyring 读取 `gitlab.gnome.org`（`xuqianhui1001` OAuth token），直连 GitLab API，未打印、未落盘凭据。
- 边界：本轮无设备操作、无分支 push/rebase、无代码改动；未在 `!838` 发催审评论。

## 1. 数字结论（API 回读确认）

| 目标 | 链接 | 动作 | 回读结果 | 状态词 |
|---|---|---|---|---|
| `World/Phosh/phoc!838` | https://gitlab.gnome.org/World/Phosh/phoc/-/merge_requests/838 | `PUT` 标题去除 `Draft: ` 前缀 → `layout-transaction: Track transactions per output` | HTTP 200；`draft=false`，`state=opened`，`has_conflicts=false`，`head_sha=1f0e7515`，`pipeline=1174023/success`（非 `allow_failure` job 全绿；仅 `check-format` allow_failure 警告），`detailed_merge_status=need_rebase`（落后 `main` 1 笔 `0aea1d6d deco-test`） | 未解（等维护者评审；是否 server-side rebase 待定） |
| `World/Phosh/phoc#438` | https://gitlab.gnome.org/World/Phosh/phoc/-/issues/438#note_2981682 | `POST` 回复 `kramer650` 与 `guidog` 2027-01-01 新评论 | HTTP 201；note `2981682`（`created_at=2027-01-02T02:22:44.069Z`）；回读 `body` 逐字符匹配 | 未解（等后续讨论；动画系列待 `!838` 落地与上机三臂对照后再提 MR） |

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
- 预算收敛补丁来源：[t136-anim-strategy-r122-20261217.md](../../rotation/reports/t136-anim-strategy-r122-20261217.md) 与 [0006 补丁](../../rotation/patches/phoc-anim-strategy-r122-20261217/0006-output-Keep-the-transition-within-the-shield-fade-budget.patch)（**未上机**：仅 chroot 构建验证，尚未与上游 150 ms 黑盾牌做真机三臂对照）。
- `!838` 现态：仍为单 commit `1f0e7515`（per-output transaction），无冲突但 `detailed_merge_status=need_rebase`（落后 `main` 1 笔 `0aea1d6d`）；多输出与物理热插拔 HIL 仍 **未上机**。
