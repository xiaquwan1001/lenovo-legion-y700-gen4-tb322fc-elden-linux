# GNOME/gtk issue 草稿 — 未发送 / 待批准（NOT SENT, pending approval）

- 落点：GNOME/gtk（GitLab）**新 issue**（不是 MR；libadwaita 被其 CONTRIBUTING 的 LLM 禁令排除）
- 状态：**未发送 / 待批准**。发送前需用户批准 + `upstream-gate check --kind issue --channel gitlab --repo GNOME/gtk` receipt（4h TTL）；本轮零外发、不登录、不写凭据
- 账号：GNOME GitLab `xuqianhui1001` 已登录（r134 现查，无需新账号/邮件列表）
- 正文字符数 / 行数：**1582 chars / 14 lines**（硬线 ≤1600 chars / ≤40 lines；只计下方「Issue 正文」，不含本头部与非正文段）
- GTK 政策遵循（`GNOME/gtk CONTRIBUTING.md`「AI Contribution Policy」，r134 现查）：**LLM 使用披露写在 issue 正文**（不是 commit message）；commit message **不得**加任何 AI 署名 trailer（`Co-authored-by` / AI 署名类均禁）；**不得**把评审反馈喂给 LLM 再生成回复（后续回帖需人工手写）；**不**向 issue 附 diff/patch（GTK CONTRIBUTING 明文要求，patch 只能走 MR）

## 建议标题

Wayland: compositor navigation intent (back/forward) — which layer should own it?

## Issue 正文（提交内容：1582 chars / 14 lines）

Context: wayland-protocols issue #343 proposes wp_navigation_intent_v1: the compositor recognises a back/forward request (hardware key, mouse button, edge gesture) and sends intent(direction) to a per-wl_surface object; the client answers set_availability(direction, available) so the compositor can close the view instead. I have a small GDK prototype and toy client; glad to hear guidance on shape first.

Questions:
1. Which layer should own this in GTK: (A) a new GdkEvent type, (B) a GdkSurface signal plus gdk_surface_set_navigation_availability(), or (C) leave it to GtkWindow/libadwaita above GDK?
2. Should availability be per GdkSurface (matches the wl_surface object; multi-surface views would broadcast) or aggregated on GdkToplevel?
3. Should this live in core GTK at all, or in libadwaita? (Asking here because libadwaita CONTRIBUTING bans LLM-assisted issues.)

Where it hooks in gdk/wayland: registry binding gdk/wayland/gdkdisplay-wayland.c:512; per-surface create gdk/wayland/gdksurface-wayland.c:1088, teardown :1152; state gdk/wayland/gdksurface-wayland-private.h:27; meson.build proto_sources. Event types: gdk/gdkevents.h:104.

Prior art: libadwaita AdwNavigationView holds the back stack; GTK core has only KEY_Back (gtk/gtkaccelgroup.c:1536). Checked issues and MRs for navigation intent, back gesture, edge swipe: no duplicate.

I have a ~347-line local GDK patch and a toy GTK client (not attached, per CONTRIBUTING); happy to open a Draft MR once the layer question is answered.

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
