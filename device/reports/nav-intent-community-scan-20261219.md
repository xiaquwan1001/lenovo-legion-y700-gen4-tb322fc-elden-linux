# 导航意图（navigation intent）/返回手势 社区动向扫描（2026-12-19，第 143 轮 lane C）

- **性质**：只读调研 + 只写本地。**零外发**（本轮未评论、未发信、未开 issue/MR/QTBUG、未 push、未 fork、未碰设备）；
  外发面只做**只读 HTTP GET**（fd.o / GNOME GitLab API、KDE invent API、Qt Jira 匿名 JQL、GitHub search API、Discourse JSON、wayland.app）。
  凭据只从既有 `~/.config/pi-auto/tokens.env` 读取用于 **GET**，未写入任何文件（见 §4 自检）。
- **时间窗**：重点 2026-07-01 → 2026-12-19（现查时刻 ~2026-12-19 晚 CST）；带 2025 及更早背景。
- **证据目录**：`out/nav-intent-community-scan-20261219/**`（原始 JSON/HTML/摘录；文件名 ↔ 条目见 §4）。
- **必读承接**：`reports/wayland-toolkit-design-20261219.md`（§1 在轨 vs 想法）、`reports/wayland-343-reconcile-toolkit-plan-20261219.md`、
  `reports/gtk-nav-hook-surface-20261219.md`、`reports/qt-nav-hook-surface-20261219.md`、`reports/gtk-qt-outreach-targets-20261219.md`、
  `reports/wayland-outreach-drafts-20261219.md`。本报告**不重复**它们的结论，只补「社区面」的新读数。
- 标签：**【直接证据】** = 本轮 API/页面现查带 URL+日期；**【解读】** = 我基于证据的判断；**【未证实】** = 拿不到（匿名不可读/无结果）。

---

## §0 一页结论表

| 社区 / 项目 | 本议题活跃度（2026 H2 现查） | 最新动作（日期） | 对本议题的含义 |
|---|---|---|---|
| **wayland-protocols** | 中（#343 在轨，末条 2026-12-18） | #343 opened/updated **12-18**（Quackdoc：手机+TV 两套生态都要 universal back）；!229 updated 12-03；!526 updated 09-11；!552 updated 12-16；!28 停 02-17 | 【直接证据】没有第二个「navigation/back」提案；**没有撞车**；但 #343 之外无实现方 |
| **wlroots / sway** | **零**（gesture/navigation 主题 2026-07 后 0 条） | wlroots 最后 touch 相关 MR 12-15（修 bug，非手势）；sway 只有 touchpad/工作区手势（#7766 11-18，PR #8457 07-03） | 【解读】**wlroots 侧没有在跟**；服务端实现（phoc）与协议仍是孤例 |
| **phoc / phosh（移动）** | 中（本仓是唯一推动方） | phoc !829 Draft「edge swipe back」updated **12-15**；phoc #437 opened **12-15**；phoc #125 updated 11-28；**phosh.mobi 11 月开发新闻**列了该 MR | 【直接证据】Phosh 官方月报已公开列名，**可见度高**；维护者 guidog 口径 = 「不是 phoc 代码问题，是 toolkit/协议集成」 |
| **KDE / KWin / Plasma Mobile** | **最热** | kwin !10590「Draft: screenedge: Add Back and Forward touchscreen actions」12-07→**12-10**；kwin !9062（手势自定义）**12-19**；!8085 closed **12-08**；kwin issue #333 opened **11-18** | 【直接证据】KDE 正在做**同类功能的私有实现**（back/forward touchscreen action），且作者 FredFunk 已在 #343 留话愿做 kwin 示例实现 ⇒ **机会（第 2 个 server）**，也有**分叉风险**（他们自己先落地） |
| **GTK / libadwaita / GNOME** | 中高（全是**客户端侧痛点**，无协议层提案） | mutter **#5261** opened **12-06**（合成器手势吞序列后客户端收不到 `wl_touch.cancel`）；libadwaita #1060 updated 12-05 + !1855（12-08）+ gtk **#8608**（12-08）；gtk!10010 仍 Draft（12-18）；AI 政策现查仍有（libadwaita 禁 LLM、gtk 要披露、禁 trailer） | 【直接证据】**mutter#5261 与我们 !829 的「认领后发干净 cancel」完全同题**（GNOME 侧的真 bug）；【解读】这是 GTK/协议准入最有力的新论据；libadwaita 落点仍被 LLM 禁令封死 |
| **Qt / QtWayland / QtQuick** | 中（Android 返回键/预测返回热，Wayland 侧冷） | QTBUG-153353 TouchQuery **In Progress**（12-11→12-19）；QTBUG-148335 Android 16 预测返回导致 QQuickWidget touch 失效 **Closed/Fixed**（11-10）；QTBUG-143558 预测返回 Closed/Done（05-19）；QTBUG-113404 手势路由错误 Open（04-09） | 【直接证据】Qt 的 `TouchQuery`（预先声明要不要这段触摸）= 与 `set_availability` 同族但**不同层**；【解读】Wayland 导航意图仍是空白 ⇒ 无撞车，可切 |
| **postmarketOS（gitlab.nura.eco） / Ubuntu Touch（Lomiri）** | 低 | pmaports gesture 类 issue 3 条、最新只到 2025-12；Lomiri 「gesture」全库 1 条 | 【直接证据】移动发行版层无讨论；【解读】没有下游在等这个协议（也没有下游阻力） |
| **River / COSMIC / Hyprland（相邻合成器）** | 低—中，全是**合成器内部手势** | River 有私有协议 `river-touch-gestures-v1`（含 **100ms arbitration timeout + edge trigger area**）；cosmic-comp PR #2838（12-17）、#3054（11-30）；Hyprland PR #16151（12-07） | 【解读】「合成器先裁决触摸序列、再决定路由」已是同类实现事实（river 最像），但**都没做「意图 + availability」**，是旁证/对照，不撞车 |
| **Android（参考面）** | 高（文档 12-04/12-09 更新） | developer.android.com predictive back（Last updated **2026-12-04**）；NavigationEvent progress/swipeEdge（11-13，12-09 更新） | 【解读】Android 的「先把 back 拦截与否告诉系统（OnBackInvokedCallback）」= 我们 `set_availability` 的现实先例 |

**一句话**：**没有撞车**——2026 H2 没有第二个 Wayland 层 navigation/back 协议提案；真正在动的是 **KWin 的 back/forward touchscreen action（!10590）**、**mutter 的「手势认领后客户端不被 cancel」（#5261）**、**Qt 的 TouchQuery（QTBUG-153353）** 与 **River 的仲裁式触摸手势**。它们共同说明缺口真实且「可用性/认领」是核心；对我们 = 机会（KDE 可做第 2 个 server；mutter#5261 可引为动机）+ 风险（KDE 先私有落地、GTK 侧 AI 政策与 LLM 禁令、Qt 组件边界）。

---

## §1 按社区 / 项目清单（带 URL + 日期 + 现态）

> 每条：**[日期]** 状态 · 一句话 · 为何相关 · 来源 URL。日期 = API 返回的 `created_at`/`updated_at` 或页面日期（现查 2026-12-19）。

### 1.1 wayland-protocols（协议层，fd.o GitLab）

| # | 日期 | 状态 | 内容与相关性 | URL |
|---|---|---|---|---|
| 1 | 2026-11-29 开，**12-18** 更（20 notes，末条 Quackdoc 12-18） | opened | **#343 本体**。末条：不应绑触摸/特定控制方式，他在做**手机式 app 生态与 TV 生态两套**，按钮/硬件都要发「universal back」，需要协议【直接证据】 | https://gitlab.freedesktop.org/wayland/wayland-protocols/-/issues/343 |
| 2 | 2023-07-05 开，**2026-12-03** 更（49 notes，作者 carlosg） | opened（非 draft） | **!229 `staging/wm-gestures`**：客户端先认装饰区（按钮）再发 action，单向 C→S、无 availability【直接证据】；本轮我们 12-03 在那留过 scope 问（note 见 `wp-mr229-notes.json` 首条） | https://gitlab.freedesktop.org/wayland/wayland-protocols/-/merge_requests/229 |
| 3 | 2026-07-29 开，**2026-09-11** 更（2 notes，作者 rancell） | opened | **!526 `ext_input_trigger_*`**：客户端订阅「全局输入触发器/动作」，与焦点窗口无关、装不下导航栈可用性【直接证据】；12-01 由 RAOF 在 #343 里被提到 | https://gitlab.freedesktop.org/wayland/wayland-protocols/-/merge_requests/526 |
| 4 | 2020-04-16 开，2026-02-17 更（230 notes，emersion） | Draft | **!28 `ext-layer-shell`**：长期 RFC（层 shell 标准化的战场）【直接证据】——与我们无直接冲突，但说明「新 surface/角色协议」的评审周期极长 | https://gitlab.freedesktop.org/wayland/wayland-protocols/-/merge_requests/28 |
| 5 | 2026-11-19 开，**2026-12-16** 更（33 notes，swick） | Draft | **!552 `xdg-overlay-surface`**：给别的 toplevel 加 overlay 的新 surface role，2026-12 最活跃的新协议之一【直接证据】——不相关但说明 12 月协议流量集中在「surface 角色」而非输入语义 | https://gitlab.freedesktop.org/wayland/wayland-protocols/-/merge_requests/552 |
| 6 | !517 10-25 / !521 10-30 / !540 10-01 更；!407 2025-08-04 合 | opened×3 / merged | input-method 实验系列（frozen、text-input-v3.2、popup 位置模式）仍在动【直接证据】；IME popup 缺的是 phoc 实现不是协议 | https://gitlab.freedesktop.org/wayland/wayland-protocols/-/merge_requests/517 |
| 7 | 现查 2026-12-19 | — | **负面读数**：wp `swipe` / `cancel` / `arbitrat` 的 issue 各 **0**；`haptic` 0 issue / 0 MR；`navigation` 4 issue 里 2026 只 #343；`gesture` 5 issue 里 2026 只 #343【直接证据】 | `out/nav-intent-community-scan-20261219/wp-issues-{swipe,cancel,arbitrat}-2.json`、`wp-issues-{gesture,navigation,haptic}.json` |

### 1.2 wlroots / sway（wlroots 生态）

| # | 日期 | 状态 | 内容与相关性 | URL |
|---|---|---|---|---|
| 8 | 2026-12-19 | — | **wlroots gesture 类 issue 24 条、MR 12 条，`updated_at ≥ 2026-07` 的 = 0**；navigation 5 条全是旧无关【直接证据】。最后 touch 相关：!5552 merged 12-15（drag NULL 修复）、!5399 closed 09-05（多输出 touch） | https://gitlab.freedesktop.org/wlroots/wlroots/-/issues?search=gesture&state=all |
| 9 | #7766 更 **2026-11-18**；PR #8457 **07-03**；PR #9528 **12-16** | open×2 / open | sway：「More advanced touchpad gestures」「workspace/focus navigation 的手势示例」，全是 **touchpad/工作区**，无触屏 back 意图【直接证据】 | https://github.com/swaywm/sway/issues/7766 |
| 10 | 2026-12-17 / 11-30 | open | cosmic-comp PR #2838「configurable touchpad gestures」、#3054；Hyprland PR #16151（12-07）——同属**合成器内部手势**，不涉协议【直接证据】 | https://github.com/pop-os/cosmic-comp/pull/2838 |

### 1.3 Phosh / phoc（移动 Linux 桌面）

| # | 日期 | 状态 | 内容与相关性 | URL |
|---|---|---|---|---|
| 11 | 2026-11-28 开，**12-15** 更（10 notes） | **Draft** | **phoc !829「cursor: Add an edge swipe back gesture」**（本仓）。12-15 转 Draft，等协议/toolkit 层收口【直接证据】 | https://gitlab.gnome.org/World/Phosh/phoc/-/merge_requests/829 |
| 12 | **2026-12-15** 开 | opened | **phoc #437**「Touchscreen back/forward navigation intent: protocol and toolkit layer first?」（本仓，指向 #343，问 phoc 侧是否值得跟踪）【直接证据】 | https://gitlab.gnome.org/World/Phosh/phoc/-/issues/437 |
| 13 | 2020-04-09 开，**2026-11-28** 更（21 notes） | opened | **phoc #125**「Have a back gesture to close dialogs」。guidog（11-28）：「问题不在 phoc 代码，在 **toolkit / protocol integration**」；本仓 11-28 回：已把 !829 转 Draft、先去协议/toolkit 层【直接证据】 | https://gitlab.gnome.org/World/Phosh/phoc/-/issues/125 |
| 14 | **2026-11 月**（现查页面 200） | 已发布 | **Phosh 官方月报「Development News November 2026」**明确列出 `cursor: Add an edge swipe back gesture (MR) (xuqianhui1001)`【直接证据】⇒ 这件事在移动 Linux 社区**已公开可见** | https://phosh.mobi/posts/development-news-2026-11/ |

### 1.4 KDE / KWin / Plasma Mobile

| # | 日期 | 状态 | 内容与相关性 | URL |
|---|---|---|---|---|
| 15 | 2026-12-07 开，**12-10** 更，作者 **fredfunk** | **Draft** | **kwin !10590「Draft: screenedge: Add Back and Forward touchscreen actions」**：触摸屏边缘滑动 → 对**焦点应用**发 Back/Forward；描述称在 Pixel 3a / Plasma Mobile on Nura 实测过；同时把 Screen Edges 设置改成按 action ID【直接证据】 | https://invent.kde.org/plasma/kwin/-/merge_requests/10590 |
| 16 | **2026-12-19** 开 | opened | **kwin !9062「Customize gestures with a little help from KGlobalAccelD」**——KDE 正在做**手势→动作自定义**基建【直接证据】 | https://invent.kde.org/plasma/kwin/-/merge_requests/9062 |
| 17 | 2026-12-08 关闭 | closed | **kwin !8085「draft: add an API for configurable touchscreen/touchpad gestures」**（被 !9062 一类接续）【直接证据】 | https://invent.kde.org/plasma/kwin/-/merge_requests/8085 |
| 18 | 2026-11-18 开 / 11-09 关 | opened / closed | **kwin issue #333「Gesture customization」**、#298「Config file format for gestures / triggers+actions」【直接证据】⇒ KDE 正在把「手势」产品化 | https://invent.kde.org/plasma/kwin/-/issues/333 |
| 19 | 12-17 / 11-21 | Draft opened / opened | kwin !10463「Draft: plugins: add NotificationSwipe mechanism」、!10438（鼠标模拟屏幕边缘手势）【直接证据】 | https://invent.kde.org/plasma/kwin/-/merge_requests/10463 |
| 20 | 2026-11 月 | — | KDE bugzilla：kwin「back gesture」只 1 条且无关（#529224）；plasmashell gesture 12 条（最新 2025-10）【直接证据】⇒ 痛点主要不在 bugzilla | `out/nav-intent-community-scan-20261219/kde-bugs-*.json` |

### 1.5 GTK / libadwaita / GNOME

| # | 日期 | 状态 | 内容与相关性 | URL |
|---|---|---|---|---|
| 21 | **2026-12-06** 开 | opened | **mutter #5261「wayland/touch: The client keeps its touch sequence when a compositor gesture claims it」**：`ClutterGesture`（如 Shell 上下边缘拖拽）认领后，**客户端从 down 到 up 仍收到触摸、从不收 `wl_touch.cancel`**【直接证据】⇒ 与 phoc !829「认领 → 发干净 cancel」正对，是 GNOME 侧的真 bug，也是「协议要补去哪 + 合成器要先收尾」的最好论据 | https://gitlab.gnome.org/GNOME/mutter/-/issues/5261 |
| 22 | **2026-12-15** 开 | opened | **mutter !5374「Allow actor controllers to consume scroll before client delivery」**：直接把「合成器先消费、再决定是否给客户端」的排序问题摆上台面【直接证据】 | https://gitlab.gnome.org/GNOME/mutter/-/merge_requests/5374 |
| 23 | 2025-07-09 开，**2026-12-05** 更（15 notes；label `5. Swipes`） | opened | **libadwaita #1060「Back gesture fails in nested navigation views」**：最常见客户端抱怨（GNOME Settings 嵌套视图 back 手势失效）【直接证据】 | https://gitlab.gnome.org/GNOME/libadwaita/-/issues/1060 |
| 24 | **2026-12-08** 开 | opened | **gtk #8608「Resetting a GtkGesture in ::begin always consumes the GDK_TOUCH_BEGIN event」**（grorp，直指 #1060；同作者 **libadwaita !1855** 12-08 用分离控制器绕过）【直接证据】⇒ GTK 手势栈对「触摸归属/消费」本身脆弱 | https://gitlab.gnome.org/GNOME/gtk/-/issues/8608 |
| 25 | 2026-06-04 开，**2026-12-18** 更（22 notes，guidog） | **Draft** | **gtk!10010「Draft: Add GdkCustomSurface interface」**仍 Draft、head pipeline 之前 failed；与导航意图正交【直接证据】 | https://gitlab.gnome.org/GNOME/gtk/-/merge_requests/10010 |
| 26 | 2026-03-13 / **11-24** / 12-18 | 讨论帖 | GNOME Discourse：**「Does GNOME has an official stance on LLM usage?」**（答：**没有项目级政策，只有各子项目自定**）；**「Zelda Ahmed: LLMs Are A Threat To Our Communities」**（11-24）；GNOME weekly **#278**（12-18，其中还有 React-native-GTK 应用自述「大部分代码用 AI 写」）【直接证据】 | https://discourse.gnome.org/t/does-gnome-has-an-official-stance-on-llm-usage/34364 ； https://discourse.gnome.org/t/zelda-ahmed-llms-are-a-threat-to-our-communities/40313 |
| 27 | 现查 2026-12-19 | — | **政策原文复核仍在**：`GNOME/libadwaita CONTRIBUTING.md` L8–9「does not allow contributions generated by large languages models (LLMs)…」；`GNOME/gtk CONTRIBUTING.md` L277–313：LLM/GenAI 规则 = 必须披露、**不要**加 `Assisted-by:`/`Co-authored-by:` trailer、**不要把评审意见喂回 LLM**、评审方还会「reject comments that appear LLM output」【直接证据】 | 原始文本 `out/nav-intent-community-scan-20261219/{gtk,libadwaita}-CONTRIBUTING.md` |
| 28 | 2026-07→12 | — | GTK 侧 **无** 任何「合成器导航意图」同题 issue/MR（title 级查重：prompt 12-19 复核，gtk issues/MRs 的 `navigation intent`/`edge swipe` = 0）【直接证据】 | `out/wayland-outreach-20261219/gtk-*.json`（前轮）+ 本报告 §4 |

### 1.6 Qt / QtWayland / QtQuick（Qt Jira 匿名 JQL）

| # | 日期 | 状态 | 内容与相关性 | URL |
|---|---|---|---|---|
| 29 | 2026-12-11 开，**2026-12-19** 更 | **In Progress** | **QTBUG-153353「Add internal QEvent::TouchQuery to let windows decide up front whether they want a touch sequence」**（组件 GUI: Basic Input System）【直接证据】⇒ 与 `set_availability` 同族（**客户端预先表态**），但层是「原始触摸序列」不是「语义导航意图」；文件里作为不抢题的邻近件 | https://qt-project.atlassian.net/browse/QTBUG-153353 |
| 30 | 2026-07-15 开，**2026-11-10** 更 | **Closed / Fixed** | **QTBUG-148335「QQuickWidget MouseArea permanently stops responding to touch input after Android 16 predictive back」**【直接证据】⇒ 预测返回与触摸序列/手势认领打架的**真实事故**（Android 16） | https://qt-project.atlassian.net/browse/QTBUG-148335 |
| 31 | 2026-01-21 开，2026-05-19 更 | Closed / **Done** | **QTBUG-143558「Add support for the predictive back gesture」**（GUI Basic Input + QPA + Quick 输入）【直接证据】⇒ Qt 已把「预测返回」当功能做过 | https://qt-project.atlassian.net/browse/QTBUG-143558 |
| 32 | 2026-02-08 开，2026-05-11 更 | Reported | **QTBUG-143971「Back swipe gestures are not handled correctly」**（Android 三星 swipe-back 焦点）【直接证据】 | https://qt-project.atlassian.net/browse/QTBUG-143971 |
| 33 | 2023-05-05 开，2026-04-09 更 | Open | **QTBUG-113404「Wayland: Gestures are not delivered to correct top level widget」**【直接证据】⇒ 我们的 per-surface 口径正撞这种路由痛点（是我们对齐的动机，不是撞车） | https://qt-project.atlassian.net/browse/QTBUG-113404 |
| 34 | 2026-11-03 开 / 2026-12-15 更 / 2026-03-24 更 | Reported / Reported / Open | **QTBUG-151981**（Wayland touch session 中 `QCursor::pos()` 过期）、**QTBUG-153339**（Wayland 渲染循环，12-15）、**QTBUG-103569**（Android 13 预测返回，仍 Open）【直接证据】 | https://qt-project.atlassian.net/browse/QTBUG-151981 |
| 35 | 2026-02-17 更 | Closed / Fixed | **QTBUG-141505「AOSP-based Android back gesture causes touch loss in Qt for WebAssembly apps」**【直接证据】⇒ 「返回手势 → 触摸丢失」是跨平台共性问题 | https://qt-project.atlassian.net/browse/QTBUG-141505 |

### 1.7 其他（移动发行版 / 相邻合成器 / Android / 参考面）

| # | 日期 | 状态 | 内容与相关性 | URL |
|---|---|---|---|---|
| 36 | 现查 2026-12-19 | — | **postmarketOS forge 现为 `gitlab.nura.eco`（`gitlab.postmarketos.org` 301→nura.eco）**；`nura/pmaports` 的 gesture 类 issue 3 条，最新只到 **2025-12-09**（#3832）、navigation 0 条【直接证据】⇒ 发行版层无讨论 | https://gitlab.nura.eco/nura/pmaports/-/work_items/3832 |
| 37 | 现查 2026-12-19 | — | **Ubuntu Touch / Lomiri**（gitlab.com/ubports）：`gesture` 1 条（无关）、`back` 7 条（无 2026 相关）【直接证据】；**Sxmo**：`git.sr.ht` 返回 420，未取到（【未证实】，见 §4 边界） | https://gitlab.com/ubports/development/core/lomiri |
| 38 | 页面发布 2026-11-05（Wayland Explorer 现查） | 已上线 | **River 的 `river-touch-gestures-v1`**（river 私有协议）：合成器 `set_arbitration_timeout`（默认 **100 ms**）先裁决「这是不是手势」，不是手势才把触摸按 `wl_touch` 路由给客户端；支持 `set_edge` **边缘触发区**；窗口管理器（river WM）订阅手势并 enable/disable【直接证据】⇒ **最接近的现有工程实践**（仲裁 + 边缘），但**没有「意图 + availability」**，是 compositor↔WM 内部协议，不是上游 `wp_` | https://wayland.app/protocols/river-touch-gestures-v1 |
| 39 | **2026-12-04** / 11-13 / 12-09 更新 | 官方文档 | **Android predictive back**：文档明确「系统要**提前**知道 app 是否拦截 back」（`enableOnBackInvokedCallback`）；Compose/Views 提供 **progress + swipeEdge**；Android 15 起移除开发者开关（说明已默认）【直接证据】 | https://developer.android.com/guide/navigation/custom-back/predictive-back-gesture |
| 40 | 现查 2026-12-19 | — | **Wayland Explorer 协议清单里没有任何 navigation/intent/back 协议**（只有 `pointer-gestures`、`river-touch-gestures`、`weston-touch-calibration` 等）【直接证据】⇒ 生态确实没有现成协议可挂 | https://wayland.app/protocols/ |

---

## §2 对 #343 / GTK / Qt 的含义（撞车 / 机会 / 风险）

### 2.1 撞车：**未发现同题竞争**（高置信）

- 【直接证据】wayland-protocols 2026-07 之后「navigation/gesture/swipe/back/cancel」的新 issue 只有 **#343**；MR 只有 **!229 / !526 / !552**（后两与手势仅字面命中）。
- 【直接证据】GTK、Qt、wlroots、sway、postmarketOS/Nura、Lomiri 的论题级搜索均无「合成器导航意图」同题项。
- 【解读】唯一「方向性竞争」是 **KWin !10590**：它在做「screenedge → back/forward touchscreen action」，**私有实现、无共享语义**。若 KWin 先合而入且无协议，等于给上游一个「各家自己干」的既成事实——这是**撞车的弱形态**（同需求、不同层、不可移植）。

### 2.2 机会（按价值排序）

1. **KDE 可当第 2 个 server 实现（凑治理 3 实现）**：FredFunk 在 #343（12-08）明说愿在 kwin 做示例实现，且 !10590 已在手【直接证据】。我们只需把「availability + per-surface」的语义与他/评审对齐，不必自己写 kwin 实现。
2. **mutter #5261 是最强的新动机证据**：【直接证据】合成器认领手势后客户端**收不到 cancel**（GNOME 51 / mutter main 复现），与 phoc !829 的「认领后发干净 cancel」是同一问题的两端。它把 #343 的叙事从「理想需求」升级为「GNOME 自己也在修的真 bug」——**GTK issue / #343 描述都值得引一句**（作为动机，不占它们的题）。
3. **River 的仲裁超时是现成对照**：【直接证据】`arbitration_timeout=100ms` + `set_edge` 证明「合成器先认领、再路由」已是落地方案；我们只需说明 v1 不规定阈值/时序（合成器 policy），并指出「认领之后客户端拿什么」只有 `wl_touch.cancel` 这一空洞事实——正是 #343 的定位。
4. **Qt 的 `TouchQuery`（QTBUG-153353, In Progress）是同族但不同层**：【直接证据】可做交叉引用并明确边界（要原始触摸 → TouchQuery；要「已识别的语义导航意图 + 客户端→合成器可用性」→ #343）。这避免被当成重复提案。
5. **Android 16 预测返回事故（QTBUG-148335 Closed/Fixed）**：【直接证据】跨平台证据——返回手势与触摸认领冲突会造成真实回归；对 GTK/Qt 的 issue 都可用一句「Android 侧已有同类事故」。
6. **Phosh 官方月报已公开署名**（phosh.mobi 11 月）【直接证据】⇒ 移动 Linux 社区可见度已打开，后续 phoc 侧进展有公开跟踪面。

### 2.3 风险

1. **KDE 私有落地先于协议**（中）【解读】：!10590 + !9062 + issue #333 显示 KDE 在把手势产品化；若 #343 迟迟没有 Draft MR/实现，KDE 可能以「屏幕边缘 action」形态定稿。
2. **GTK 落点仍被政策约束**（中）【直接证据】：libadwaita **禁止一切 LLM 贡献（含 issue）**；gtk 的 AI 政策要求**正文披露、禁 `Assisted-by:` trailer、且不得把评审反馈喂回 LLM**。GNOME 整体**没有统一政策**（Discourse 3 月口径），社区对 LLM 敌意仍高（11-24 帖）。⇒ 若维护者回复「应放 libadwaita」，合规路径基本被堵；若走 gtk，必须按 gtk 的规则人工回帖。
3. **GTK/Qt 客户端侧「触摸归属」自身有活跃 bug**（中）【直接证据】：gtk#8608 / libadwaita#1060 / mutter#5261 / QTBUG-113404 说明 toolkit 手势栈对「谁消费了触摸」很敏感。若我们只加 `intent` 而不提「合成器认领后的触摸收尾」，评审很可能反问「客户端触摸序列怎么办」（`mutter#5261` 正是此问）。
4. **无第二个服务端实现 + 无第二个客户端**（高，治理）【解读】：现状仍 1S（phoc 原型）+ GTK toy；Qt toy 未做。社区侧没有其他人会替我们补名额。
5. **信息边界**（低）【直接证据】：Qt Jira 匿名只能读 `summary/status/created/updated/components`（`/issue/<key>` 匿名 404），**评论与 resolution 文本读不到**（`Closed/Done` 的措辞未见原文）；Gerrit 匿名 403/404 不可枚举 ⇒ 「是否有在飞 change」仍【未证实】。

---

## §3 建议的备料动作（**全部不外发**，本轮不执行）

1. **把 mutter#5261 写进本地草稿的「动机」句**：改 `patches-userland/upstream-outreach-20261219/gtk-issue.md` 正文（非正文段放 URL）——「GNOME 侧已有 mutter#5261：合成器手势认领后客户端收不到 `wl_touch.cancel`」；说明本提案补的是「cancel 之后去哪 + 能不能退」。【只写不发，等用户批】
2. **在 #343 的描述修正文本里补 one-line related work**（下次外发时）：`!10590`（kwin 私有 back/forward 手势，无共享语义）+ `mutter#5261`（认领后不 cancel）+ `river-touch-gestures` 的 arbitration timeout 作为「阈值/时序 = 合成器 policy」的现成例证。**不改 XML**。
3. **把 KDE 列为第 2 server 候选的备料**：本地记一份「KWin 挂点线索」笔记（!10590 的改动面、fredfunk 在 #343 的 12-08 留言、!9062 KGlobalAccelD 手势基建），**等用户批**后再决定是否在 #343 或 !10590 里提一句协议对齐。
4. **Qt 侧 toy 的边界说明进草稿**：明确写「与 QTBUG-153353（TouchQuery）不同层、不抢题；与 QTBUG-113404（手势路由到错 toplevel）相关」，避免把「同为手势」误判重复。
5. **GTK 合规复核**：把「gtk 正文披露 / 禁 trailer / 不喂评审反馈」与「libadwaita 全面禁令」写成本轮后的**固定口径**（若用户不接受「不喂 LLM」约束，GTK 线只能停在本地实证）。
6. **下一轮只看两件**：kwin !10590 是否合入 / 有新 review；mutter#5261 是否被 mutter 侧修（若修了，是「合成器侧 policy 修补」，仍是我们的动机句素材）。

---

## §4 证据 / 复现命令 + 诚实边界

### 4.1 原始数据（`out/nav-intent-community-scan-20261219/`）

| 文件 | 内容 |
|---|---|
| `wp-issue343.json`、`wp-issue343-notes.json` | #343 本体 + 21 条 notes（最新 2026-12-18 Quackdoc） |
| `wp-mr{229,526,28,552,517,521,540,407}.json`、`wp-mr229-notes.json`、`wp-mr526-notes.json` | 相邻协议/IME MR 现态与最新 notes |
| `wp-issues-*.json`、`wp-mrs-*.json` | wayland-protocols 论题级搜索（navigation/gesture/back/swipe/cancel/arbitrat/touch/touchscreen/haptic） |
| `wlroots-issues-*.json`、`wlroots-mrs-*.json` | wlroots 论题级搜索（gesture/navigation/back/touch） |
| `gnome-WorldPhoshphoc-*.json`、`gnome-WorldPhoshphosh-*.json` | phoc/phosh issue 搜索（navigation/gesture/back/swipe） |
| `phoc-issue{437,125}.json`、`phoc-issue{437,125}-notes.json`、`phoc-mr829.json`、`phoc-mr829-notes.json` | phoc 现态与原文 |
| `kwin-mr10590.json`、`kwin-mrs-*.json`、`kwin-issues-*.json`、`kde-bugs-*.json` | KDE KWin / bugzilla 读数 |
| `gtk-mr10010.json`、`libadwaita-1060*.json`、`gtk-8608.json`、`libadwaita-mr1855.json`、`mutter-5261.json`、`mutter-mrs-gesture.json` | GTK/GNOME 读数 |
| `jira-*.json`（`jira-keyed.json`、`jira-q-*.json`） | Qt Jira 匿名 JQL 读数（含 keyed 12 条状态/解决） |
| `wayland-app-protocols.html`、`wayland-app-river.html`、`river-touch-gestures.txt` | Wayland Explorer 协议清单 + River 手势协议正文摘录 |
| `discourse-*.json`、`phosh-news-2026-1{0,1}.html`、`gtk-CONTRIBUTING.md`、`libadwaita-CONTRIBUTING.md` | Discourse / phosh.mobi / 政策原文 |
| `nura-pmaports-issues-*.json`、`lomiri-issues-*.json` | postmarketOS（nura.eco）/ Lomiri 搜索 |

### 4.2 复现（只读；`timeout -k` 直连，代理按环境默认）

```sh
cd /home/xuqianhui/y700-elden
# 1) wayland-protocols #343 + 相邻 MR
timeout -k 5 30 curl -sS "https://gitlab.freedesktop.org/api/v4/projects/wayland%2Fwayland-protocols/issues/343" | jq '{state,user_notes_count,updated_at}'
set -a; . ~/.config/pi-auto/tokens.env; set +a   # 仅 GET 用既有 PAT，不写入任何文件
timeout -k 5 30 curl -sS -H "PRIVATE-TOKEN: $GITLAB_TOKEN_FREEDESKTOP" \
  "https://gitlab.freedesktop.org/api/v4/projects/wayland%2Fwayland-protocols/issues/343/notes?per_page=100&sort=desc" | jq '.[0] | {created_at,author:.author.username,body}'
# 2) wlroots / phoc / mutter / gtk / kwin / Jira（示例）
timeout -k 5 30 curl -sS "https://gitlab.freedesktop.org/api/v4/projects/wlroots%2Fwlroots/issues?search=gesture&state=all&per_page=50&order_by=updated_at" | jq '[.[]|select(.updated_at>="2026-07-01")]|length'
timeout -k 5 30 curl -sS -H "PRIVATE-TOKEN: $GITLAB_TOKEN_GNOME" "https://gitlab.gnome.org/api/v4/projects/GNOME%2Fmutter/issues/5261" | jq '{state,created_at,title}'
timeout -k 5 30 curl -sS "https://invent.kde.org/api/v4/projects/plasma%2Fkwin/merge_requests/10590" | jq '{state,draft,created_at,updated_at,title}'
timeout -k 5 30 curl -sS "https://qt-project.atlassian.net/rest/api/3/search/jql?jql=key%20in%20(QTBUG-153353,QTBUG-148335,QTBUG-143558)" | jq '.issues[]|{key,.fields.status.name,.fields.updated}'
# 3) River 手势协议（wayland.app）
timeout -k 5 30 curl -sS "https://wayland.app/protocols/river-touch-gestures-v1" | grep -o 'arbitration timeout[^<]*' | head -3
```

### 4.3 自检（本轮）

```sh
cd /home/xuqianhui/y700-elden
grep -rInE 'glpat-|PRIVATE-TOKEN: [A-Za-z0-9]|token=' reports/nav-intent-community-scan-20261219.md out/nav-intent-community-scan-20261219/ || echo NO_LEAK
bash .pi/plans/2026-12-19-r143.gate.sh --lane C; echo "gate_rc=$?"
```

### 4.4 诚实边界 / 矛盾（不静默解决）

1. **Qt Jira 匿名只读得到字段**（`summary/status/created/updated/components/resolution`），**读不到评论与详细描述**；`Closed/Done`、`Closed/Fixed` 的具体理由未见原文【未证实】。
2. **Gerrit（codereview.qt-project.org）匿名 403/404** ⇒ 「qtbase/qtwayland 是否有在飞的相关 change」**未证实**。
3. **Sxmo（git.sr.ht）返回 420**，未取到；**Sailfish / GNOME Shell 的 docks/手势**未逐一扫（时间边界）。
4. **`gitlab.postmarketos.org` → `gitlab.nura.eco`**（301 重定向）：postmarketOS 现态 forge 是 nura.eco；「Nura」与 kwin !10590 描述里的「Plasma Mobile on Nura」同词【直接证据是重定向与项目描述，**二者同源为解读**】。
5. **River 私有协议的日期**：wayland.app 页面无法给到协议提交日（清单页标注站点更新 2026-11-05）⇒ 「2026 年内新增」【未证实】。
6. **#343 的 notes 内容仍是 12-18 读数**（与 `reports/wayland-toolkit-design-20261219.md` 一致，无新发言）；`wp-mr229-notes.json` 首条是本仓 12-03 的 note。
7. **本报告所有「活跃度/趋势」判断都是切片读数**（2026-12-19 晚 CST 一次现查），不是时间序列；数值（如 notes 数）引用 API 原值。
