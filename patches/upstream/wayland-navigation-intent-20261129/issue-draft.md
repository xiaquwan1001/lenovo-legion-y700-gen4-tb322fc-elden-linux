# wayland-protocols 讨论 issue 草稿（备料，未投递 — 2026-11-29）

## 0. 状态与前置判定（本节非 issue 正文，投递时删除）

- **账号判定：无可用 gitlab.freedesktop.org 账号。**
  - `glab auth status`：已登录主机只有 gitlab.com / git.ustc.edu.cn / gitlab.gnome.org，**无 freedesktop.org**；
    且三台现有 token glab 均报 `! Invalid token provided in configuration file.`（gitlab.com 的也失效）。
  - 环境无 `GITLAB_TOKEN`；`~/.gitconfig`、`~/.netrc` 均无 freedesktop 配置。
  - 匿名 `curl --noproxy '*' https://gitlab.freedesktop.org/api/v4/user` → `401 Unauthorized`（预期，未带 token）。
  - fd.o GitLab 注册需邮箱验证，属用户动作 ⇒ **本任务不注册、不匿名投递，只交付本草稿**。
- **目标仓核实（匿名 API，2026-11-29）**：
  - `projects/wayland%2Fwayland-protocols` → id 2891，visibility public，default branch main；
  - issue 区**开放**：`issues?state=all` 匿名可读、存在多条 opened（#341、#340、#334 …）；
  - issue 模板：`/api/v4/projects/2891/issue_templates` 匿名返回 404（该端点通常需 token，或该仓未配模板）；
    wayland-protocols 惯例是直接开 issue、后续以 staging 目录 + MR 走流程（见 CONTRIBUTING）。
- **既有 issue 查重（search=navigation / "back gesture" / back）**：无同主题。最接近的是
  #190（drag-and-drop 滚轮，closed）、#16（tablet pointer confinement）、#289（shortcut 权限管理）——均不同问题。
  ⇒ 不构成重复，可开新 issue。
- **交叉引用（新 MID，B 已发出）**：邮件线程
  `<179595257914.1626367.8014580324938627817@mail.ustc.edu.cn>` 已投 wayland-devel
  （2026-11-29T11:42Z，归档 = lists.freedesktop.org hyperkitty，非 lore；旧 MID
  `<179585895673.2877352.14872169215361909869@mail.ustc.edu.cn>` 因当时未订阅仍在 moderator 队列）。
- **本地实现侧证据**：phoc issue #125 <https://gitlab.freedesktop.org/phosh/phoc/-/issues/125>；
  phoc MR !829（Draft）<https://gitlab.freedesktop.org/phosh/phoc/-/merge_requests/829>（两链接匿名可达，HTTP 200）。

---

## 1. 投递字段（拟）

- **Target**: https://gitlab.freedesktop.org/wayland/wayland-protocols （new issue，无模板可用）
- **Title**: `Back / navigation intent on touchscreens: protocol, keysym, or toolkit?`

## 2. 正文（拟，三段结构）

---

### Problem statement

On a phone or tablet, swiping in from the screen edge is the conventional way
to go back. A compositor can claim such a touch sequence so the client never
sees it, but then it has nothing meaningful to do with it: "back" is not a
concept any Wayland protocol exposes. The only action left to the shell is
closing the view, which is wrong for any client that has its own history
(browser, e-book reader, nested navigation).

What exists today:

- `wl_pointer_gesture_swipe` is touchpad only and has no navigation semantics.
- XF86Back / XF86Forward exist as keysyms, and some clients do act on them:
  Chromium maps XF86XK_Back to VKEY_BROWSER_BACK
  (ui/events/keycodes/keyboard_code_conversion_x.cc); Firefox and GTK vary.
  Nothing in Wayland says a compositor should synthesize them from a gesture.
- libhandy/GTK have client-side swipe helpers, but they cannot claim the touch
  sequence, so a page also scrolls while the gesture is in progress.

A search of the wayland-devel list archive turns up no prior discussion of
back gestures (I asked there on 2026-11-29, Message-ID
<179595257914.1626367.8014580324938627817@mail.ustc.edu.cn>; if older threads
exist, pointers are welcome).

### Why this belongs at the protocol layer, not in the compositor

Only the client knows whether "back" is meaningful (does it have history? is
it at the root of its stack?) and what fallback means (nothing? close? show a
drawer?). A compositor-side gesture therefore has to guess, and its guess is
wrong precisely for the clients with the richest internal state. The
information needed to make edge-swipe safe — "this client wants navigation
events / this client opts out" — crosses the compositor/client boundary, so it
has to live in the protocol; anything else pushes every shell into its own
heuristic, which is how we ended up with per-compositor behaviour that neither
toolkits nor clients can rely on.

### Three candidate shapes and their trade-offs

1. **Convention**: the compositor delivers a normal key event with XF86Back.
   No protocol change; opt-in on the client side. Downside: ambiguous when
   several clients are mapped at once, and nothing distinguishes a real key
   from a synthesized gesture, so clients cannot tell a user keypress from an
   edge swipe (relevant for animation/velocity).
2. **Protocol**: an event on xdg_toplevel (e.g. a back/forward navigation
   hint); the client either handles it or ignores it, and the compositor does
   something else as fallback. Needs xdg-shell plus toolkit support, but it is
   the only shape where a client with its own stack can both be asked and
   answer, and the compositor gets a well-defined fallback path.
3. **Nothing at the protocol level**; toolkits own it entirely. Downside: the
   compositor still has to claim the touch sequence to stop scrolling, so
   without a protocol signal the client cannot know the gesture even happened;
   this degrades to shape 1 or to compositor guesses.

My leaning is direction 2. I'm happy to write the proposal text and prototypes
in phoc and GTK if there is interest — work so far: phoc#125, phoc!829 (Draft)
at gitlab.freedesktop.org/phosh/phoc.

Is there prior art I should be reading (threads, rejected proposals), and
which direction would maintainers consider worth pursuing?

---

**Assisted-by: custom.ustc-pool/ustc-glm (pi coding agent 1.7.0)** — drafted
with an LLM coding agent and edited/proofread by the author; the content,
measurements and decisions are the author's. The Chromium keysym mapping was
checked against the source.

## 3. 投递前 checklist（用户放行后）

- [ ] 用户在 fd.o GitLab 注册/给出可用账号（邮箱验证为用户动作）
- [ ] 回看 wayland-devel 线程有无回复，把新论点并入正文
- [ ] 核对新 MID 已进 hyperkitty 归档后，把归档 URL 一并贴进 issue
- [ ] 标签（若可选）：未配模板则不加；不开 MR，只开 issue
