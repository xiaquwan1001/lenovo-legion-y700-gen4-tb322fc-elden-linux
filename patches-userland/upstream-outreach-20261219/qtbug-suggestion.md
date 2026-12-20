# QTBUG Suggestion 草稿 — 未发送 / 待批准（NOT SENT, pending approval）

- 落点：Qt Jira Cloud `https://qt-project.atlassian.net/`（`bugreports.qt.io` 301 → 此处），项目 `QTBUG`，issue type = **Suggestion**（wiki：feature request 在 Jira 里叫 Suggestion/Task）
- 状态：**未发送 / 待批准**。本轮零外发、不登录、不写凭据；发送需用户批准 + `upstream-gate check` receipt + 用户给出认证方式（浏览器登录态或 API 访问令牌，由用户本人在场操作，agent 不写凭据）
- 组件（Component/s）：**QPA: Wayland**；**GUI: Basic Input System (keyboard, mouse, touch)**
- Platform/s：Wayland；版本行：Qt 6.10（本地 qtbase 6.10，HEAD `509d587f`）
- 正文字符数 / 行数：**1591 chars / 15 lines**（只计下方「Issue 正文」；≤1600/≤40 硬线一并满足）。r143 lane B 修订前为 1595 chars / 16 lines
- 禁止项自检：正文**无**本地机型/产品名、无私有路径、无本地 commit/时间戳

## 投递前置（2026-12-19 现态）

- **C1（Qt 账号注册）= 已解除**：用户 2026-12-19 告知已注册 Qt 账号（一个账号通 Jira/Gerrit/Wiki；Gerrit 推代码才需 CLA + SSH key，本 Suggestion 不涉及）
- **C2（Qt 开发包 `qt6-base-dev` / `qt6-base-private-dev`）= 未装**：只影响 A2 toy Qt client 的编译，**不阻塞** QTBUG Suggestion 投递
- **C5（用户批准外发）= 待批**：批准后还需 `upstream-gate prefs --repo qt/qtbase`（现查为空）/ `dedup` / `check` receipt（4h TTL）；Jira 评论/watch 需账号登录（匿名只能 JQL 搜）
- 认证：**不登录、不写凭据**；投递动作由用户提供认证方式（或不含凭据的浏览器会话）后再执行

## 建议标题（Summary）

Wayland: support navigation intent (back/forward) with per-surface availability

## Issue 正文（提交内容：1591 chars / 15 lines）

Suggestion: support wayland-protocols wp_navigation_intent_v1 (issue #343) in the Qt Wayland client plugin.

Use case: on a phone, tablet or TV the compositor sees a back/forward request (hardware back key, mouse back button, edge swipe). Core Wayland only lets it claim the touch stream (wl_touch.cancel); a back key has no navigation meaning, and the compositor cannot tell whether the focused window can go back, so it can only close the window. Android asks the app up front (OnBackInvokedCallback); QTBUG-148335 shows a back gesture stealing touch.

Proposal: a per-wl_surface object; the compositor sends intent(direction), the client answers set_availability(direction, availability).

Hook points, qtbase/src/plugins/platforms/wayland/ (Qt 6.10): registry binding qwaylanddisplay.cpp:632; per-surface object qwaylandwindow.cpp:220, teardown qwaylandwindow.cpp:320; touch cancel qwaylandinputdevice.cpp:1464. QNativeInterface::QWaylandWindow::surface() (src/gui/kernel/qplatformwindow_p.h:122) exposes wl_surface.

Related and boundary:
- QTBUG-153353 (In Progress) adds internal QEvent::TouchQuery so a window can say up front whether it wants a raw touch sequence. Different layer: a semantic navigation intent already recognised by the compositor, plus availability.
- QTBUG-113404: Wayland gestures go to the wrong top-level widget. QTBUG-143971 / 143558: Android back swipe.

Question: which layer is preferred: QWindow signal plus setNavigationAvailability(), QWindowSystemInterface event, or private QPA-only handling?

Written with an LLM coding agent, reviewed by the author.

## 非正文：查重 / 交叉引用核实记录（提交时不要粘贴）

### 形状依据（r143 lane B，2026-12-19 只读；`out/upstream-shape-20261219/`、`reports/upstream-shape-preferences-20261219.md`）

- Qt wiki《Reporting bugs》「Feature requests (named Suggestions in JIRA)」：要求描述具体 + **attach use cases**（具体场景）⇒ 正文首段就是 `Use case:`，并补 Android `OnBackInvokedCallback` 为对照、`QTBUG-148335`（Android 16 predictive back 致 QQuickWidget touch 失效，Closed/Fixed）为「返回手势抢触摸的代价」实证。
- 同一 wiki 的 Summary 规范：short but descriptive sentence；平台受限时可加 `平台:` 前缀（例：`Wayland: Gestures are not delivered to correct top level widget`）⇒ 本标题 `Wayland: ...` 前缀符合。
- 同一 wiki：组件/Platform 字段决定 triage ⇒ `Component/s` = QPA: Wayland + GUI: Basic Input System；`Platform/s` = Wayland（头部已记）。
- 同一 wiki「Attachment / Reproducer」：要求最小可编译复现（SSCE）；本 Suggestion 是新 API 提案、无复现可附，故正文不提附件、不附 patch。
- 同一 wiki 无 AI/LLM 明文规定（r142 已查 qtbase/qtwayland CONTRIBUTING、Commit Policy、QUIP 1–7 未见书面 AI 政策）⇒ 保留正文末行披露句，不加任何署名 trailer。
- 相似 QTBUG 样例形状（匿名 JQL，`out/wayland-outreach-20261219/jira-QTBUG-*.json`）：#153353（Task，7611 chars/53 lines，`Background`/`Proposal` 两段式）；#113404（Bug，963 chars/4 lines）；#143558（Task，735 chars/4 lines）；#143971（Bug，2288 chars/79 lines，含代码）⇒ 长度跨度大、无硬模板，共同点是短事实 + 明确提案 + 具体用例；我们的 ≤1600 chars 是自加更严约束。

### 四个 key 的现查读数（2026-12-19 匿名 JQL，`out/wayland-outreach-20261219/jira-QTBUG-*.json`）
| key | Jira id | 标题（现状） | 状态 | 类型 | 组件 | 创建 / 更新 |
|---|---|---|---|---|---|---|
| **QTBUG-153353** | 902045 | Add internal QEvent::TouchQuery to let windows decide up front whether they want a touch sequence | In Progress | Task | GUI: Basic Input System | 2026-12-11 / 2026-12-19 |
| **QTBUG-113404** | 715377 | Wayland: Gestures are not delivered to correct top level widget | Open | Bug | GUI: Basic Input System; QPA: Wayland | 2023-05-05 / 2026-04-09 |
| **QTBUG-143971** | 863144 | Back swipe gestures are not handled correctly | Reported | Bug | GUI: Basic Input System | 2026-02-08 / 2026-05-11 |
| **QTBUG-143558** | 858434 | Add support for the predictive back gesture | Closed (Done) | Task | GUI: Basic Input System; QPA; Quick: Mouse Touch and Tablet input | 2026-01-21 / 2026-05-19 |

- 说明：r134/r141 报告用的旧号（902045 / 715377 / 863144 / 858434）与现 Jira key 是同一 issue（JSON `self` id 相同），新 key 已 2026-12-19 匿名现查核实。
- **与 153353 的边界**（正文已写）：153353 = 内部 `QEvent::TouchQuery`，让窗口预先声明「要不要这段原始触摸序列」（平台插件据此告诉 OS 是否回退）；本 Suggestion = 合成器已识别出的**语义导航意图**（back/forward）+ 客户端→合成器的 availability，二者不同层、不抢题。

### 查重（2026-12-19 匿名 JQL，全状态；`out/wayland-outreach-20261219/jira-dedup-q*.json`）
- `q1` `text ~ "navigation intent" OR "navigation-intent"` → 20 条，逐条核标题：**无同题**（全为 Android back/导航/QLabel 等无关）
- `q2` `summary ~ "wayland" AND (summary ~ "gesture" OR summary ~ "back")` → 8 条：相邻 #113404、#151392（pointer gesture crash）、#92098（旧号，touchpad gesture client，Closed）；无同题
- `q3` `summary ~ "back gesture" OR "swipe back" OR "predictive back"` → 7 条：相邻 #143971、#143558、#103569（Android 13 predictive back）；无同题
- 另见 r141 既有 `out/wayland-toolkit-design-20261219/qtbug-search.json`、`qtbug-902045.json`
- 落点/通道依据：`reports/gtk-qt-outreach-targets-20261219.md` §2（GitHub mirror issues 关闭、PR 明确拒收；Gerrit 匿名不可枚举，需账号后查在飞 change）

### 证据指针（非正文）
- Qt 挂点行号来源：`reports/qt-nav-hook-surface-20261219.md`（本机 `~/src/qt/qtbase` 6.10 `509d587f`；`qwaylanddisplay.cpp:632/770-784`、`qwaylandwindow.cpp:220/320`、`qwaylandinputdevice.cpp:1464`、`qplatformwindow_p.h:122`）
- 协议侧：`patches/upstream/wayland-navigation-intent-20261129/xdg-nav-v2.xml`（scanner rc=0）；#343 讨论
- 相关 toy / 原型（本仓本地，不外链私有路径）：GTK toy + GDK 补丁、phoc v2 原型（r142 lane A `patches/phoc-nav-v2-20261219/`）、Qt toy（r142 lane D，如 BUILD 成功再补读数）

### 发送前待办
- [ ] 用户批准（C5）+ 给出认证方式（**不登录、不写凭据**）
- [ ] `upstream-gate prefs --repo qt/qtbase` / `dedup` / `check --kind issue`（Jira 通道按 upstream-gate 现有通道配置执行）出 receipt
- [ ] 登录后核 QTBUG-143558 / QTBUG-92098 的 closing resolution（匿名读不到评论，若 143558 是 Won't fix 会对我们不利）
- [ ] Gerrit 在飞 change 匿名不可查，登录后补查一次
