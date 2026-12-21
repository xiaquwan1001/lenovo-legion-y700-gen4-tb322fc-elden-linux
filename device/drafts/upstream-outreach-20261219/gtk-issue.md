# GNOME/gtk issue 草稿 — 未发送 / 待批准（NOT SENT, pending approval）

- 落点：GNOME/gtk（GitLab）**新 issue**（不是 MR；libadwaita 被其 CONTRIBUTING 的 LLM 禁令排除）
- 状态：**未发送 / 待批准**。发送前需用户批准 + `upstream-gate check --kind issue --channel gitlab --repo GNOME/gtk` receipt（4h TTL）；本轮零外发、不登录、不写凭据
- 账号：GNOME GitLab `xuqianhui1001` 已登录（r134 现查，无需新账号/邮件列表）
- 正文字符数 / 行数：**1592 chars / 16 lines**（硬线 ≤1600 chars / ≤40 lines；只计下方「Issue 正文」，不含本头部与非正文段）。r143 lane B 修订前为 1582 chars / 14 lines
- GTK 政策遵循（`GNOME/gtk CONTRIBUTING.md`「AI Contribution Policy」，r134 现查）：**LLM 使用披露写在 issue 正文**（不是 commit message）；commit message **不得**加任何 AI 署名 trailer（`Co-authored-by` / AI 署名类均禁）；**不得**把评审反馈喂给 LLM 再生成回复（后续回帖需人工手写）；**不**向 issue 附 diff/patch（GTK CONTRIBUTING 明文要求，patch 只能走 MR）

## 建议标题

Wayland: compositor navigation intent (back/forward) is not exposed in GDK

（备选疑问式：`Wayland: compositor navigation intent (back/forward) — which layer should own it?`。GNOME/gtk 2026-12-19 现查 100 条 opened issue 里仅 1 条标题含 `?`（且为括号内），前缀写法以 `Wayland:` / `GTK4:` / `X11:` / `GtkTextView:` 等为主 ⇒ 主标题改陈述式 + `Wayland:` 前缀）

## Issue 正文（提交内容：1592 chars / 16 lines）

Goal: let a compositor tell an app the user asked for back or forward (back key, mouse back button, edge gesture), and let the app say whether it can honour that, so the compositor can fall back to closing the window.

Protocol: wayland-protocols issue #343 proposes wp_navigation_intent_v1, a per-wl_surface object with intent(direction) S->C and set_availability(direction, available) C->S.

Prior art: libadwaita AdwNavigationView holds the back stack; GTK core only has KEY_Back (gtk/gtkaccelgroup.c:1536). KWin !10590 adds a private back/forward touchscreen action with no client availability; mutter #5261 shows a claimed gesture never sends wl_touch.cancel.

GDK hooks (4.25.2): registry gdk/wayland/gdkdisplay-wayland.c:512; per-surface create gdk/wayland/gdksurface-wayland.c:1088, teardown :1152; state gdk/wayland/gdksurface-wayland-private.h:27; gdk/wayland/meson.build proto_sources; gdk/gdkevents.h:104.

Questions (checked issues and MRs for navigation intent, back gesture, edge swipe: no duplicate):
1. Which layer: (A) a new GdkEvent, (B) a GdkSurface signal plus gdk_surface_set_navigation_availability(), or (C) GtkWindow/libadwaita above GDK?
2. Availability per GdkSurface (matches the protocol's wl_surface object) or aggregated on GdkToplevel?
3. Core GTK or libadwaita? (Asking here because libadwaita CONTRIBUTING bans LLM-assisted issues.)

I have a ~347-line local GDK patch and a toy client (not attached, per CONTRIBUTING); happy to open a Draft MR once the layer question is answered.

This issue was written with an LLM coding agent and reviewed by the author.

## 非正文：证据与查重指针（提交时不要粘贴，仅供审批/复核）

### `file:line` 锚点（本机 GTK 4.25.2 树 `~/src/gtk10010/gtk`，HEAD `856140ec`；出处 `reports/gtk-nav-hook-surface-20261219.md:8-14`）
- global 绑定：`gdk/wayland/gdkdisplay-wayland.c:512`（registry；同型先例 `:700-706` fractional-scale、`:708-712` viewporter）
- per-surface 对象：`gdk/wayland/gdksurface-wayland.c:1088`（`gdk_wayland_surface_create_wl_surface`；先例 `:1101-1106`）
- 销毁：`gdk/wayland/gdksurface-wayland.c:1152-1162`
- 状态存放：`gdk/wayland/gdksurface-wayland-private.h:27-40`
- 既有事件类型：`gdk/gdkevents.h:104-115`（`GDK_TOUCH_CANCEL` 先例 `:203`）
- 协议注册表：`gdk/wayland/meson.build` `proto_sources`
- 现有 back 语义：`gtk/gtkaccelgroup.c:1536`（全树仅 `KEY_Back`，无导航栈 API）

### 形状依据（r143 lane B，2026-12-19 只读现查；原始 JSON `out/upstream-shape-20261219/`、报告 `reports/upstream-shape-preferences-20261219.md`）
- GTK CONTRIBUTING「Features and enhancements」要求 actionable proposal 列三项：① what you're trying to achieve ② prior art, in other toolkits or applications ③ design and theming changes ⇒ 正文首段改 `Goal:`、`Prior art:` 段补 KWin !10590 与 mutter #5261（跨 toolkit/application 先例）。
- GTK CONTRIBUTING：`Do not attach a diff or a patch file to a GitLab issue`（原文 `Important:` 段）⇒ 正文只写「not attached, per CONTRIBUTING」。
- GTK 只有两套 issue 模板（`.gitlab/issue_templates/{Bug,Crash}.md`，均 `## Steps to reproduce` 类 bug 模板，无 feature 模板）⇒ feature 提案走自由格式，保持短段 + 编号问题。
- GNOME/gtk 现查 100 条 opened issue：标题中位 78.5 chars，`Wayland:`/`GTK4:`/`GTK3:`/`X11:`/`GtkTextView:` 等组件前缀是主流写法，仅 1 条含 `?`；正文长度中位 2174 chars（p25=1225, p75=4908）⇒ 我们的 ≤1600 chars 硬线是自加更严约束，非上游限制。
- GTK 项目有 `LLM Assisted` label：2026-12-19 查 `labels=LLM Assisted` 得 15 条 issue（最新 #8599 2026-12-05）；维护者会给 LLM 协助的 issue 打该标签 ⇒ 正文末行披露与 label 预期一致（发送后若维护者加 label，属正常流程）。
- GTK commit message 明令不得加任何 AI 署名 trailer（CONTRIBUTING 原文举两类 trailer 字面量）⇒ 本文件全文不出现任何 AI 署名 trailer。
- AI 披露写在 issue 正文（CONTRIBUTING「Always disclose the use of LLM/GenAI tools when creating an issue or a merge request」）；且「Do NOT feed the review feedback to an LLM/GenAI tool」⇒ 回帖需人工手写。

### 本地补丁 / toy 证据
- 补丁：`patches-userland/wayland-nav-gdk-20261219/0001-gdk-wayland-add-wp-navigation-intent-v1.patch`（10 文件 +347/-0：代码 9 文件 +161、vendored XML +186）
- 编译实证：`out/wayland-nav-gdk-20261219/`（`ninja` 1673/1673 链接成功、`nm -D` 三符号导出、系统 GTK 阴控 0）；摘要 `reports/gtk-nav-gdk-patch-20261219.md`
- toy GTK（不改 GDK）：`patches-userland/wayland-nav-toy-gtk-20261219/`；headless 冒烟 `manager=absent nav_object=unbound` 不崩溃
- 用 GDK 新 API 的客户端（A3，r142 lane B）：`patches-userland/wayland-nav-gdk-client-20261219/`（若已落地，见 `reports/gtk-nav-client-upstreamize-20261219.md`）

### 查重记录（2026-12-19 只读现查，`state=all`）
- 本次新查（`out/wayland-outreach-20261219/`，`in=title`）：
  - `gtk-issues-navigation_intent.json` = 0 条；`gtk-mrs-navigation_intent.json` = 0 条
  - `gtk-issues-back_gesture.json` = 1 条无关（#4148 stylus backlog）；`gtk-mrs-back_gesture.json` = 2 条无关（!9652、!2998）
  - `gtk-issues-edge_swipe.json` = 0 条；`gtk-mrs-edge_swipe.json` = 0 条
  - `gtk-issues-navigation_availability.json` = 1 条无关（#1399）
- r141 既有全历史证据（`out/wayland-toolkit-design-20261219/gtk-issues-*.json`，20:21；全文松匹配逐条核过）：无同题 issue/MR
- 相邻件（不作落点）：`gtk!10010` `Draft: Add GdkCustomSurface interface`（guidog，与本题正交）；`libadwaita#1060`（嵌套视图 back 手势，不能去那儿发帖因 LLM 禁令）；`#8309`/`#7855`（鼠标 back/forward 键焦点问题，非协议）
- `upstream-gate dedup --forge gitlab --repo GNOME/gtk` rc=2：该脚本调 `glab` 默认 host（gitlab.com）→ GNOME%2Fgtk 404；改由直接只读 GitLab API 查询并落 JSON（见 `out/wayland-outreach-20261219/README.md`）

### 发送前待办
- [ ] 用户批准（C5）
- [ ] `upstream-gate prefs --repo GNOME/gtk`（现查为空）/ `dedup` / `check --kind issue --channel gitlab --repo GNOME/gtk` 出 receipt（4h 内有效）
- [ ] 等 r142 lane A 的 phoc v2 原型 + lane B 的 GDK-API 客户端往返结果后，再决定正文「prototype」是否补一句真实往返读数
