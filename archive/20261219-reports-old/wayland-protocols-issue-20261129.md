# wayland-protocols 讨论 issue 投递报备（2026-11-29）

## 结果

- **Issue URL**: <https://gitlab.freedesktop.org/wayland/wayland-protocols/-/issues/343>
  （API 返回的 `web_url` 为 `/-/work_items/343`，同一对象）
- **iid**: 343（project id 2891）
- **Title**: `Navigation/“back” intent on touchscreens: is there a protocol-level answer?`
- **labels**: 无（见下「标签尝试」）
- **state**: opened；**created_at**: 2026-11-29T12:16:32.171Z
- **作者身份**: gitlab.freedesktop.org `xuqianhui`（id 1271298，keyring token，全程未落盘/未回显）

## 目标仓读数（投前只读核实，带 token）

- `GET /projects/wayland%2Fwayland-protocols` → HTTP 200：`id=2891`、`default_branch=main`、
  `issues_enabled=True`、`visibility=public`、`open_issues_count=233`。
- 模板：`GET /projects/2891/issue_templates` → HTTP 404；
  `repository/tree?path=.gitlab/issue_templates` → 404（目录不存在）⇒ **无模板可用**，直开 issue（仓库惯例，见草稿 §0）。

## 同主题既有 issue 复查（opened，per_page=100）

| 查询串 | 命中 | 同主题判定 |
|---|---|---|
| `search=navigation` | #16（tablet pointer confinement） | 否 |
| `search=back` | 32 条（background/background-effect 等词干命中） | 无同主题 |
| `search=gesture` | #289 / #119 / #56 | 否 |
| `search=back gesture` | #289（shortcut 权限管理） | 否 |
| `search=swipe` | #289 | 否 |

⇒ **同主题 0 命中，不构成重复**（与 `patches/upstream/wayland-navigation-intent-20261129/issue-draft.md` §0 匿名查重结论一致）。

## 外发纪律三件核对

1. **AI 披露**：正文尾部一行 `Assisted-by: custom.ustc-pool/ustc-glm`（作者本人校对，内容/测量/决定归作者）✅
2. **可复现证据**：Chromium keysym 映射带源码路径；wayland-devel 线程带归档 URL + Message-ID；
   phoc#125 / !829 带规范 URL ✅
3. **逐条回应既有讨论**：投前回读 hyperkitty 线程 `RQIUIRIBTEWWBUV7S7JTVWLLIB5XSUY2`，
   线程内**仅我方 2026-11-29 原信一封、暂无回复** ⇒ 无既有论点遗漏；issue 即以该信为交叉引用起点 ✅

## 标签尝试（未成功，如实记录）

`GET /labels` 列出仓库现存标签，择 **`Needs review`**（协商类；备选 `New Protocol` 因尚非正式提案而未选）：

- `POST /issues`（`labels=Needs review`）→ 201，但回读 `labels: []`；
- `PUT /issues/343`（`labels=`）→ 200，`labels: []`；
- `PUT /issues/343`（`add_labels=`）→ 200，`labels: []`。

三试均静默不生效 ⇒ 该账号对 2891 的访问层级**不可设标签**（可建 issue、不可改元数据），按纪律停手，
**issue 保持无标签**；未自造标签、未再重试。

## 回读读数（投后）

- `GET /projects/2891/issues/343` → HTTP 200：iid 343、state opened、title 逐字一致、
  `description` 3087 字节、尾部为 AI 披露行（完整落库）。
- 网页 URL：curl 直取 302 → Anubis「Verification Required」挑战（本实例对一切自动化网页访问统一拦截，
  含 phoc 页面；API 为官方认可通道，读数以上为准）。真人浏览器不受影响。

## 正文全文（与 issue description 逐字一致）

```markdown
### Problem

On touchscreens, swiping in from the screen edge is the conventional "back" gesture. A compositor can claim the touch sequence so the client never sees it -- then has nothing meaningful to deliver: "back" is not a concept any Wayland protocol exposes. The only shell-side action left is closing the view, wrong for clients with their own history (browsers, e-book readers, nested navigation).

Today: `wl_pointer_gesture_swipe` is touchpad-only, with no navigation semantics; XF86Back/XF86Forward exist as keysyms and some clients act on them (Chromium maps XF86XK_Back to VKEY_BROWSER_BACK in `ui/events/keycodes/keyboard_code_conversion_x.cc`), but nothing says a compositor should synthesize them; toolkit-side swipe helpers (libhandy/GTK) cannot claim the touch sequence, so the page also scrolls mid-gesture.

### Why this belongs at the protocol layer, not in compositor-private policy

Only the client knows whether "back" is meaningful (does it have history?) and what a fallback means. A compositor-side gesture has to guess, and the guess is wrong exactly for clients with the richest internal state. The signal needed -- "this client handles navigation events / opts out" -- crosses the compositor/client boundary, so it belongs in the protocol; otherwise every shell grows its own heuristic that neither toolkits nor clients can rely on.

### Candidate shapes

1. **Convention**: the compositor delivers a normal key event with XF86Back. No protocol change; client-side opt-in. But a synthesized gesture is indistinguishable from a real keypress (matters for animation/velocity), and support is per-toolkit guesswork.
2. **Protocol**: a back/navigation hint event on `xdg_toplevel`; the client handles it or ignores it, and the compositor falls back. Needs xdg-shell plus toolkit support, but is the only shape where a client with its own stack can be asked *and* answer.
3. **Nothing at the protocol level**: toolkits own it entirely. The compositor still must claim the sequence to stop scrolling, so the client never learns the gesture happened.

My leaning is 2. Is there prior art I should be reading (threads, rejected proposals)? Which direction would maintainers consider worth pursuing? If 2 has a chance, I'm happy to write the proposal text and prototypes in phoc and GTK.

### Context / cross-references

- wayland-devel discussion (started 2026-11-29, no replies yet -- corrections welcome):
  <https://lists.freedesktop.org/hyperkitty/list/wayland-devel@lists.freedesktop.org/thread/RQIUIRIBTEWWBUV7S7JTVWLLIB5XSUY2/>
  (Message-ID `<179595257914.1626367.8014580324938627817@mail.ustc.edu.cn>`)
- phoc#125 -- edge-gesture / "back" intent discussion: <https://gitlab.freedesktop.org/phosh/phoc/-/issues/125>
- phoc!829 (Draft, waiting on a protocol-level answer): <https://gitlab.freedesktop.org/phosh/phoc/-/merge_requests/829>

---

Assisted-by: custom.ustc-pool/ustc-glm -- drafted with an LLM coding agent, proofread by the author; content, measurements and decisions are the author's. The Chromium keysym mapping was checked against the source.
```

（正文三段 + 问题陈述共 **346 词**，纯 ASCII；引用块/披露行不计入正文词数。）

## 未做清单

- **只建了这一个 issue（#343）**：未改任何既有 issue/MR、未评论他帖、未推代码、未开 MR。
- **未设标签**：API 三试静默不生效（见上），保持无标签，未自造。
- **未动** `TASKS/**` 与 `reports/**` 既有文件；本文件为今日唯一新增报告。
- **未改草稿原件**：`patches/upstream/wayland-navigation-intent-20261129/issue-draft.md` 保持原样（其 §0「无账号」判定已被本批凭据推翻，待后续轮次回填）。
- phoc#125 / !829 今日未能经 API/网页复核（Anubis 挑战 + API 404 Project Not Found，疑为实例反爬行为）；
  以草稿 §0 的 2026-11-29 匿名 HTTP 200 记录为证据引用。

## 后续观察点（不在本批执行）

- 盯 wayland-devel 线程与 issue #343 的维护者回应；有回复后逐条回应（用户放行后投递）。
- phoc !829 的 un-draft 与协议层结论联动。
