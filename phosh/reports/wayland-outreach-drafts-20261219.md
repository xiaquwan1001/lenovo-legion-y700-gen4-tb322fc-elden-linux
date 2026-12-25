# Wayland 外发草稿备料（GNOME/gtk issue + QTBUG Suggestion + MR 描述 related-work）— 第 142 轮 lane C

**结论先行**：两份只写不发的草稿已落盘（GTK issue 正文 1582 chars / 14 lines，Qt QTBUG 正文 1595 chars / 16 lines，均含「未发送/待批准」）；`mr-description.md` 已补 `!229` / `!526` related-work 并把全文件压到 1199 chars / 22 lines（≤1200 / ≤30）；查重现查无同题、4 个 QTBUG 交叉 key 已核实。**零外发、零登录、零凭据写入、零设备动作**。

- 角色：第 142 轮 lane C（researcher）。承接 r141 lane B 的 A5+A6；用户已注册 Qt 账号（C1 解除）后的 Qt 投递备料。
- 写面（仅）：`patches-userland/upstream-outreach-20261219/**`、`out/wayland-outreach-20261219/**`、`patches/upstream/wayland-navigation-intent-20261129/draft-20261219/mr-description.md`、本报告（+ 子代理产物路径）。未改其它、未 commit、未外发、未碰设备。

## 1. 产物清单

| 文件 | 说明 |
|---|---|
| `patches-userland/upstream-outreach-20261219/gtk-issue.md` | GNOME/gtk issue 草稿（未发送/待批准）：头部元信息 + 建议标题 + 正文（1582/14）+ 非正文证据/查重/发送前待办 |
| `patches-userland/upstream-outreach-20261219/qtbug-suggestion.md` | QTBUG Suggestion 草稿（未发送/待批准）：头部元信息 + 建议标题 + 正文（1595/16）+ 非正文 key 核实/查重/待办 |
| `out/wayland-outreach-20261219/README.md` | 只读现查命令（无 token 明文）与读数摘要 |
| `out/wayland-outreach-20261219/jira-QTBUG-{153353,113404,143971,143558}.json` | 四个 key 的匿名 JQL 现查原始 JSON |
| `out/wayland-outreach-20261219/jira-dedup-q{1,2,3}.json` | Qt 侧三组查重原始 JSON |
| `out/wayland-outreach-20261219/gtk-{issues,mrs}-*.json` | GNOME/gtk `in=title, state=all` 现查 JSON（4 组词） |
| `patches/upstream/wayland-navigation-intent-20261129/draft-20261219/mr-description.md` | 已补 `!229`/`!526`（见 §4） |

## 2. GTK issue 草稿要点（只写不发）

- 落点 GNOME/gtk 新 issue（非 MR）；libadwaita 被其 CONTRIBUTING 的 LLM 全面禁令排除（正文第 3 问已注明「因此在此问」）。
- **正文实测：1582 chars / 14 lines**（硬线 ≤1600 / ≤40，用 python `len(body)`/`splitlines()` 量；头部与非正文段不计入）。标题：`Wayland: compositor navigation intent (back/forward) — which layer should own it?`
- 三问齐全：① A/B/C 挂点层（A 新 `GdkEvent` / B `GdkSurface` signal + `gdk_surface_set_navigation_availability()` / C 上移 `GtkWindow`/libadwaita）；② availability 挂 per `GdkSurface`（贴协议 `wl_surface` 对象）还是聚到 `GdkToplevel`；③ 核心 GTK 还是 libadwaita。
- `file:line` 锚点（正文内，全部来自本机 GTK 4.25.2 `~/src/gtk10010/gtk` HEAD `856140ec`，出处 `reports/gtk-nav-hook-surface-20261219.md:8-14`）：`gdk/wayland/gdkdisplay-wayland.c:512`（registry）、`gdk/wayland/gdksurface-wayland.c:1088`（create）/`:1152`（teardown）、`gdk/wayland/gdksurface-wayland-private.h:27`（state）、`gdk/wayland/meson.build` `proto_sources`、`gdk/gdkevents.h:104`（event types）、`gtk/gtkaccelgroup.c:1536`（仅 `KEY_Back`）、`gtk/gtkaccelgroup.c` 先例。
- 本地补丁/toy 证据指针（放在**非正文**段，正文只说「~347-line local GDK patch and a toy GTK client (not attached, per CONTRIBUTING)」）：`patches-userland/wayland-nav-gdk-20261219/0001-gdk-wayland-add-wp-navigation-intent-v1.patch`（10 文件 +347/-0；`ninja` 1673/1673、`nm -D` 三符号）、`patches-userland/wayland-nav-toy-gtk-20261219/`、以及 r142 lane B 的 `patches-userland/wayland-nav-gdk-client-20261219/`（若已落地）。
- 查重记录：正文一句「Checked issues and MRs for navigation intent, back gesture, edge swipe: no duplicate」；详细读数在非正文段（§3）。
- **GTK CONTRIBUTING 政策遵循**：AI 披露写在 **issue 正文**（最后一行 `This issue was written with an LLM coding agent and reviewed by the author.`）；草稿**不含**任何 `Assisted-by:` trailer 要求（该字面量为 0 次；commit message 明令不得加 AI 署名 trailer）；注明不得把评审反馈喂给 LLM、不得向 issue 附 patch。

## 3. Qt QTBUG Suggestion 草稿要点（只写不发）

- 落点：Qt Jira Cloud（`bugreports.qt.io` 301 → `qt-project.atlassian.net`），项目 `QTBUG`，issue type Suggestion；**组件 `QPA: Wayland` + `GUI: Basic Input System (keyboard, mouse, touch)`**，Platform/s Wayland。
- **正文实测：1595 chars / 16 lines**（同样 ≤1600/≤40）。标题：`Wayland: support navigation intent (back/forward) with per-surface availability`。
- 正文含：用例、协议一句话（per-wl_surface；`intent(direction)` / `set_availability(direction, availability)`）、qtbase 挂点 `file:line`（`qwaylanddisplay.cpp:632`、`qwaylandwindow.cpp:220/320`、`qwaylandinputdevice.cpp:1464`、`qplatformwindow_p.h:122`，源自 `reports/qt-nav-hook-surface-20261219.md`）、四 key 交叉引用、一个 API 层问句、LLM 披露。
- **与 153353 的边界（正文明确写）**：`QTBUG-153353`（In Progress）是内部 `QEvent::TouchQuery`，让窗口预先声明「要不要一段原始触摸序列」（平台据此告诉 OS 是否回退）；本 Suggestion 是合成器已识别后的**语义导航意图** + 客户端→合成器 availability，不同层、不抢题。
- 禁止项自检：正文无本地机型/产品名、无私有路径、无本地 commit/时间戳。
- **投递前置缺口**：
  - **C1 = 已解除**：用户 2026-12-19 已注册 Qt 账号（通 Jira/Gerrit/Wiki）；Gerrit 的 CLA/SSH key 仅推 change 时需要，本 Suggestion 不需要。
  - **C2 = 未装**：`qt6-base-dev` / `qt6-base-private-dev` 仍缺（影响 A2 Qt toy 编译，**不阻塞** QTBUG Suggestion）。
  - **C5 = 待批**：需用户批准 + `upstream-gate check` receipt（4h TTL）+ 用户给出认证方式；**不登录、不写凭据**（草稿与 out 内均零凭据/零 token 字面量）。

## 4. `mr-description.md`（A6）diff 与长度

```
git diff --stat patches/upstream/wayland-navigation-intent-20261129/draft-20261219/mr-description.md
 → 1 file changed, 12 insertions(+), 28 deletions(-)
```

- 旧：全文件 **1787 chars / 38 lines**（body 1167 chars / 25 lines；头部声明 body 1165/24）。
- 新：全文件 **1199 chars / 22 lines**（body 1016 chars / 17 lines）→ 满足 ≤1200 字符 / ≤30 行，也满足 gate 的全文件 ≤1300 检查（旧全文件 1787 会直接挂 gate）。
- 新增/改写的 related-work 一句：`Related: !229 (wm-gestures) = C->S decoration gestures, no availability; !526 (ext_input_trigger) = global actions/triggers, no per-window availability.`
  - 依据（`out/wayland-toolkit-design-20261219/wp-mr229.json`、`wp-mr526.json`）：`!229` = `staging/wm-gestures: Add WM "gestures" protocol`（carlosg，opened，updated 2026-12-03，单向上报装饰区手势）；`!526` = `Add extensions that let a client react to global input triggers`（rancell，opened，updated 2026-09-11，全局 action/trigger，无窗口可用性）。
- 为压进硬线同时做了措辞收紧（如 `"Feedback on per-surface availability and naming is welcome."` 删除、Out of scope 合并）；协议语义（两消息、per-surface、default unavailable）未变；**未写产品/机型名**。
- 既有 `draft-20261219/README.md:27` 仍写旧读数「1165 chars / 24 lines」——该文件不在本轮写面白名单，未改，属已知陈旧注记。

## 5. 查重读数（2026-12-19 21:4x CST，只读）

- **GTK**（GitLab API，`state=all&in=title`，JSON 在 `out/wayland-outreach-20261219/`）：
  - issues：`navigation intent` 0、`edge swipe` 0、`navigation availability` 1（#1399 无关）、`back gesture` 1（#4148 无关）
  - MRs：`navigation intent` 0、`edge swipe` 0、`navigation availability` 0、`back gesture` 2（!9652、!2998 无关）
  - 结论：**无同题**；与 r141 既有 `out/wayland-toolkit-design-20261219/gtk-issues-*.json` 一致。
- **Qt Jira**（匿名 JQL，JSON 在 `out/wayland-outreach-20261219/jira-dedup-q*.json`）：q1 20 条 / q2 8 条 / q3 7 条，逐条看标题**无同题**。
- **四个 key 现查核实**（`jira-QTBUG-*.json`，与旧号同 id）：
  - `QTBUG-153353`（id 902045）Add internal QEvent::TouchQuery … / **In Progress** / GUI: Basic Input System / 2026-12-11→2026-12-19
  - `QTBUG-113404`（id 715377）Wayland: Gestures are not delivered to correct top level widget / **Open** / GUI Basic Input + QPA: Wayland / 2023-05-05→2026-04-09
  - `QTBUG-143971`（id 863144）Back swipe gestures are not handled correctly / **Reported** / GUI Basic Input / 2026-02-08→2026-05-11
  - `QTBUG-143558`（id 858434）Add support for the predictive back gesture / **Closed (Done)** / GUI Basic Input + QPA + Quick Mouse Touch Tablet / 2026-01-21→2026-05-19
- **`upstream-gate dedup`**：跑了一次 `--forge gitlab --repo GNOME/gtk --keywords ... --out out/...` → **rc=2**（脚本调 `glab` 默认 host gitlab.com，`projects/GNOME%2Fgtk/...` 404；未绕道登录）。改由直接 curl 只读 API 落 JSON（§2 命令在 `out/README.md`，无 token 明文）。`upstream-gate prefs --repo GNOME/gtk`/`qt/qtbase` 输出为空、rc=0。未生成 check receipt（未批准不投；TTL 4h）。

## 6. 矛盾 / 缺证 / 残余风险

1. `QTBUG-143558` 匿名只见 `Closed / Done`，**评论/resolution 文本匿名读不到**（/issue 匿名 404）；登录后需核是否真 Done。
2. Gerrit 匿名不可枚举 → 无法确认是否有在飞的 navigation 相关 change（与 r141 同）。
3. GTK 查重本轮用 `in=title`（全历史 state=all）；全文松匹配沿用 r141 的逐条核对结论（无同题）。
4. GTK 披露口径冲突仍在（r141 B4 待用户拍板）：本草稿按「正文披露、commit 不加 trailer、评审回复人工」写；若用户不接受该约束，GTK 侧不投。
5. 草稿中「prototype」尚未带真实往返读数（依赖 r142 lane A 的 phoc v2 + lane B 的 GDK client 结果）；发送前若往返成功可换一句硬证据。
6. `upstream-gate dedup` 对 gitlab.gnome.org 不可用（工具限制），投前 receipt 通道需注意（check 的 gitlab 通道可能同源问题，届时应记录 SKIP/改用证据字段）。

## 7. 复现

```sh
cd /home/xuqianhui/y700-elden
python3 - <<'PY'   # 字数/行数实测（正文位于「## Issue 正文」与「## 非正文」之间）
import re
for f in ['patches-userland/upstream-outreach-20261219/gtk-issue.md','patches-userland/upstream-outreach-20261219/qtbug-suggestion.md']:
    s=open(f).read()
    m=re.search(r'## Issue 正文[^\n]*\n\n(.*?)\n\n## 非正文', s, re.S)
    b=m.group(1)
    print(f, len(b), len(b.splitlines()))
PY
python3 -c "s=open('patches/upstream/wayland-navigation-intent-20261129/draft-20261219/mr-description.md').read(); print(len(s), len(s.splitlines()))"
grep -q '!229' patches/upstream/wayland-navigation-intent-20261129/draft-20261219/mr-description.md && grep -q '!526' patches/upstream/wayland-navigation-intent-20261129/draft-20261219/mr-description.md && echo RELATED_OK
grep -rInE 'glpat-|password|token=' patches-userland/upstream-outreach-20261219 out/wayland-outreach-20261219 || echo NO_LEAK
bash .pi/plans/2026-12-19-r142.gate.sh --lane C; echo "gate_rc=$?"
```

**零外发声明**：本轮未评论/未发 issue/MR/QTBUG、未发信、未 push、未 fork、未登录任何账号、未写凭据；仅只读 HTTP GET（Jira 匿名 JQL + GNOME GitLab API）+ 本地文件写入。
