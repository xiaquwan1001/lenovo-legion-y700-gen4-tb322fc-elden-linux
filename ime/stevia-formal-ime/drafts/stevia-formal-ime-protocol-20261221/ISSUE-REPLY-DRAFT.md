# ISSUE-REPLY-DRAFT — stevia #131（**未发出；粘贴前先读 NEXT-STEPS §1**）

- 目标：`World/Phosh/stevia` work item #131（`closed_by=guidog`，2026-12-20）。**注意**：2026-12-20T12:50Z 已有一条接受口径并收尾的回帖
  （note `2972063`，见 `patches-userland/zh-ime-pipe-selection-20261220/SENT.md`）。本条是**后续指向正式设计草案**的候选；是否再发 /
  合并进 #57 / 不发，由用户裁决（NEXT-STEPS §1）。
- 正文（12 行，含披露行）：

```
Agreed - pipe is an experiment hook, not the right base for this; I'm dropping the pipe patch
and not sending it.

For the real thing I'd follow #57 (a DBus completer). I wrote up a design sketch: one
completer backend stevia talks to over the session bus with GetCapabilities / SetContext /
SetSurroundingText / Process / Select / Reset, reusing the existing PosCompleter vtable and
input-method-v2 semantics for surrounding text, content type and the 4000-byte limits. No
new Wayland protocol, no change to pipe or uim.

Before code: is #57 the right place, and is a request/reply shape (one Process per key,
serial, handled flag, a{sv} result) the shape you would accept?
Assisted-by: pi coding agent (LLM); reviewed and edited by the author.
```
