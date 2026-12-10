# 上游正文草案：OSK 在「拖拽滚动」时反复弹起（2026-12-10，未投递）

> 投递形态二选一（issue 先问、MR 后写）。风格硬线 =
> `~/.pi/agent/skills/software-development/upstream-kernel-style/SKILL.md`；机检 = `./check.sh`。
> **不写 AI 披露行**（按项目口径，披露在发信环节加）。两份正文里不出现机型/产品名，也不出现本仓内部编号。

## 落点与查重（现状，2026-12-10）

- 目标仓：`https://gitlab.gnome.org/World/Phosh/phoc`（issue 或 MR 均可）。
- 查重结果：phoc **#409「OSK unfolds too often in chromium」**（open，2025-06-23）= 同一族的「不该弹却弹了」；
  phoc **#430「text-input protocol 3.2 support」**（open，2026-04-01，tracking）= 「`{show,hide}_input_panel` 语义仍不清楚」的既有落点。
  没有任何一条 issue 讲「用户手动收起后拖拽滚动又弹回来」⇒ 不构成重复，但正文必须引这两条，否则会被并进 #409。

## A. issue 正文（草案，含标题 ≤25 行）

```text
<!-- issue:begin -->
Title: OSK reopens on every drag-to-scroll while a text field keeps focus

Focus a text field in a long page, dismiss the OSK, then drag the page to
scroll: the OSK is shown again on every touch, not once.

The touch down that starts a scroll and the touch down of a tap are the same
event, and scrolling does not move keyboard focus, so the client sends no
disable/enable and nothing in the event distinguishes the two cases.

The client cannot fix this by itself: text-input-v3 has no event telling it
that the panel was hidden (hide_input_panel is client to compositor only), and
show_input_panel is a hint whose "repeated calls will be ignored", so a client
that still has focus owns neither the information that the panel is gone nor a
permitted way to ask for it again. Whatever the compositor does on the next
touch is a guess, and so is the input method hiding itself.

Where it could be fixed:
1. phoc: re-send activate only for a touch that ends as a tap (short, small
   displacement). Works for every client; the thresholds are a heuristic.
2. text-input v3: let a client that still has focus learn the panel was hidden
   and ask again - today neither exists.
3. The input method: ignore activate for a moment after a manual dismissal,
   which also swallows the first intentional re-open.

Related: #409 (OSK unfolds too often), #430 (text-input 3.2 tracking).
<!-- issue:end -->
```

## B. MR 正文（草案，含标题 ≤30 行）

```text
<!-- mr:begin -->
Title: cursor: Activate the input method on tap, not on touch down

A press on a surface the input method is enabled for re-sends `activate`, so
that tapping a text field brings the OSK back after it was hidden - a client
that keeps keyboard focus never sends `enable` again. For touch this fired on
touch down, where a tap and the start of a scroll are the same event, so
dragging a page with the OSK hidden popped it up on every scroll.

Record the touch down and activate only when the touch ends within
PHOC_TAP_MAX_DISTANCE logical pixels of where it started and within
PHOC_TAP_MAX_DURATION_MS. A mouse press still activates on press: a click is
an unambiguous request, a touch down is not.

This is in the compositor because the client has no channel for it.
`zwp_input_method_v2` carries no visibility state: `deactivate` is not sent when
the input method hides itself, so `activate` is the only thing the compositor
can send to say "the user wants to type again", and the input method keeps the
right to ignore it. `zwp_text_input_v3.show_input_panel` would express the same
intent from the client side, but a client that still has focus has no reason to
send it, and the request is a hint that is ignored when repeated.

To test: focus an entry in a scrolling view, swipe the OSK away, drag three
screens - the OSK stays hidden; then tap the entry - the OSK shows again.
10 logical px is well below a deliberate scroll and 400 ms below a long press.
<!-- mr:end -->

## 待核实的上游事实（每行一条：查什么 + 去哪查）

- phoc 是否已有可复用的 tap/press 判定或工具函数 → `git log -S'PHOC_TAP' -S'tap_' -- src/` on `main`，以及 `src/gesture*.c`（本地 main 快照里 `src/cursor.c` 只有一处 `TODO: Use press gesture`）。
- `PhocGesture`/`PhocGestureSingle` 能否直接表达「tap」→ `src/gesture.h`、`src/gesture-single.h`（现只有 drag/swipe/zoom 派生类，无 press/tap 类）。
- 上游是否已有 `PHOC_TAP_*` 或等价阈值常量（避免我们自己造名字）→ `grep -rn 'MAX_DISTANCE\|MAX_DURATION' src/` on `main`。
- `ZWP_TEXT_INPUT_V3_SHOW_INPUT_PANEL_SINCE_VERSION` 的实际值（决定 `relay.c:253` 的 early return 覆盖哪些客户端）→ wayland-protocols `1.48`+ 生成的 `text-input-unstable-v3-client-protocol.h`。
- 「repeated calls will be ignored」的确切边界（是「面板已显示时重复无效」还是「同一焦点下只认一次」）→ wayland-protocols MR 282 的讨论（phoc #430 引用其 note）与 `text-input-unstable-v3.xml` v2 段。
- GTK4 是否会在「焦点未变、用户重新点同一个 entry」时再发 `show_input_panel` → GTK `gtk/gtkentry.c`/`gtkimcontextwayland.c`，或 `WAYLAND_DEBUG=1` 实测。
- phoc #409 的现有结论（是否已有「别在非文本处激活」的定论，避免与其重复）→ `https://gitlab.gnome.org/World/Phosh/phoc/-/issues/409`。
- phosh #1269「Don't popup keyboard when interacting with spinners」当日 closed 的裁决理由（是否有「这类抑制该由谁做」的先例）→ 该 issue 的 notes。
- 上游 phoc 0.59 之后是否已有 tap 相关提交（`main` 与 `v0.59.0` 之间）→ `git log --oneline v0.59.0..main -- src/cursor.c`。
- 本机侧：真机 `Visible` 表（收起后拖拽仍 false、点击 true）**尚未取得** → 投递前用 `busctl --user get-property sm.puri.OSK0 /sm/puri/OSK0 sm.puri.OSK0 Visible` 补测，MR 正文的「To test」才可换成实测结论。
