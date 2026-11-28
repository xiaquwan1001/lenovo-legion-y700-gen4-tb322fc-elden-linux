<!-- U6 — issue 评论草案（World/Phosh/phoc #385 与 #376）。**未发送，状态 BLOCKED**。
     两条评论分开写，因为关注者/语境不同；且两条的「发前门」不同：
       U6a 发前门 = 用户目视「单手够不到屏幕顶部」（未做）
       U6b 发前门 = 我们真的观察到本机被边缘平铺干扰（未做）
     两条都不许「因为我们有这个 issue 编号所以去说一句」——那会变成 drive-by。 -->

## U6a — comment on https://gitlab.gnome.org/World/Phosh/phoc/-/issues/385

Type: information comment (cross-repo coordination), not a feature request
Trigger to send: this issue becomes active OR the user confirms one-handed reach fails on our device
Length budget: <= 6 lines

Draft:

One data point that may matter if this gets implemented: on the shell side the
draggable area at the bottom is only the home bar itself — the phosh home layer
surface is created with `exclusive`/`exclusive-zone` set to the bar height
(15 px), so a drag that starts anywhere else on the bottom edge does not unfold
the overview. A compositor-side "pull the whole screen down" gesture would
therefore both start in the same place and need a rule for who consumes the
touch sequence first.

Happy to test a branch on a 1904x3040 panel if that's useful.

Assisted-by: pi coding agent (LLM)

### 发前自检（U6a）
- [ ] 用户目视结论 = 「单手够不到屏幕顶部」（否则该诉求对本机不成立 ⇒ 作废）
- [ ] 15 px 的数在 `main` 的 phosh 上复核（本稿取 0.46.0：`src/home.c:725,729`、`src/home.h:16`）
- [ ] 措辞是「信息」不是「要求」；不替 phosh 提设计
- [ ] 不承诺「我会提 MR」

---

## U6b — comment on https://gitlab.gnome.org/World/Phosh/phoc/-/issues/376

Type: (probably) nothing — see below
Trigger to send: we have actually observed edge-tiling interfering with our use
Status: **DO NOT SEND**

Reason (kept in this file so nobody re-opens the question): we have no evidence
whatsoever that edge-tiling affects this device. `sm.puri.phoc auto-maximize` is
`false` and `scale-to-fit` is `false`, and we have never dragged a window onto a
screen edge on this panel. A comment here would be a drive-by on an issue that
the maintainers opened themselves.

If we ever do observe it, the comment should carry: the exact toggle-tiled
keybinding state (`org.gnome.desktop.wm.keybindings toggle-tiled-left/right`),
the view state before/after (`phoc -v` debug log lines around the drag), and the
panel geometry. Without those it adds nothing.

Assisted-by: pi coding agent (LLM)
