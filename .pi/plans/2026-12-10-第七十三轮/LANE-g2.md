# LANE-g2 — phoc #436 代码逻辑对照 + guidog 质疑回应（撤回口径）— 2026-12-10

状态：**完成**（第七十三轮；全程只读上游快照，零 push / 零评论 / 零改动 `out/gitlab-r73-phoc/phoc-main`）。

## 判据结论（一句）

上游 `v0.59.0` 与 `main`(`5180895`) 的 `src/cursor.c` 里**没有任何 `im_activate`**
（`git grep -n im_activate v0.59.0 -- src` 空；只有 `im_submit` @1389/1594），
`activate_osk()` 唯二入口 = 客户端 `enable`(`input-method-relay.c:263`) /
`show_input_panel`(`:284`) ⇒ #436 描述的「拖拽滚动反复弹 OSK」= **我方 T98 本地补丁**
（`patches-userland/phoc-t98-20261203/0001-input-method-activate-on-press.patch`）引入的回归，
不是上游行为。**guidog 判断方向正确。**

## 产物

- `.pi/sessions/subagent-artifacts/outputs/00cbbb63-…/reports/osk-code-logic-r73-20261210.md`
  （触发链编号 + 每步行号；`issue-body.md` 逐句核 = **5 句 [错误] + 2 句 [过度概括]**；
  MR 正文 4 处同类问题；GTK 4.22.4 反例的代码解释与判定实验；`## 6 自查：我们错在哪`；A/B/C 三种「收起」可能 + 判定方法）
- `out/gitlab-r73-phoc/reply-guidog-draft.md`（25 行，英文，含 AI 披露；口径 = **撤回**，
  给 (a) 关 #436+!830 / (b) 只留 tap helper 作 opt-in 两个选项，真缺口明写「未在干净基线实测，不作断言」）

## 顺带查出的两处我方补丁缺陷（代码级，无需上机）

1. 客户端发 `hide_input_panel` 后 `is_enabled()` **仍为 true**（wlroots `wlr_text_input_v3.c:245-251`
   只 emit 信号、不改 `current_enabled`）⇒ !830 会在「客户端明确请求隐藏」后重新弹起。
2. 重复 `enable` 被 wlroots 吞（`:225-233` 只在翻转时 emit）⇒ MR 里「客户端 never re-sends enable」
   结论方向对、机制写错（GTK 4.22.4 `gtk/gtktext.c:3092-3107` 在点击**释放**上重发）。

## 下一手（待总管/H25 裁定，本 lane 不外发）

1. 在**发行版原件** phoc（本机 `/usr/bin/phoc.dpkg-dist` = Debian 0.59.0-1，`0f2b6bd8…`）跑
   「聚焦→收键盘→拖三屏→点一下」取 `sm.puri.OSK0 Visible` 阴性读数（唯一能定「真缺口」的样本）。
2. 收键盘瞬间用 `G_MESSAGES_DEBUG=phoc-input-method-relay` + 应用侧 `WAYLAND_DEBUG=1` 分辨 A/B/C。
3. 投递门补两条：提上游 issue/MR 前必做 ① 上游 tag `git grep` 引用符号 ② 发行版原件阴性对照
   （建议落 `scripts/`；建议 PITFALLS 记「本地补丁行为 ≠ 上游行为」）。
