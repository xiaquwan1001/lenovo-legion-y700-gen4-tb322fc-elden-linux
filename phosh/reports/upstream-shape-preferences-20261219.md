# 上游三对象「贡献形状偏好」调研 + 本地草稿修订（第 143 轮 lane B）

- **角色 / 写面**：第 143 轮 lane B（researcher，只读调研 + 本地草稿修订）。只写本报告、`out/upstream-shape-20261219/**`、
  `patches-userland/upstream-outreach-20261219/**`、`patches/upstream/wayland-navigation-intent-20261129/draft-20261219/*.md`
  与本 lane 的 subagent 产物。未改其它、未 `git commit`、未外发、未登录、未写凭据、未碰设备。
- **零外发**：本轮只做只读 HTTP GET（GitLab API / fd.o GitLab API / wiki.qt.io 页面），无 POST/PUT/评论/发信/push。
  **三份外发文本仍全部是「未发送 / 待批准」**。
- **网络方式**：`env -u https_proxy -u http_proxy -u HTTPS_PROXY -u HTTP_PROXY -u all_proxy timeout -k 10 60 curl -sS --max-time 45 ...`。
  本轮全部取到（HTTP 200），未卡网络；两处匿名 401 已诚实记录（见 §3）。
- **承接（不重复其结论）**：`reports/wayland-outreach-drafts-20261219.md`（r142 lane C）、
  `reports/gtk-qt-outreach-targets-20261219.md`（落点/账号/政策）、`reports/nav-intent-community-scan-20261219.md`（r143 lane C 社区动向）。
  本轮新做的是「**形状**」：真实模板、真实样例的长度/结构/标题写法/关词/披露要求，据此改三份草稿。

---

## §0 三对象形状清单摘要（一页）

| 维度 | **GNOME/GTK**（GitLab issue） | **Qt**（Jira `QTBUG` Suggestion） | **wayland-protocols**（GitLab MR） |
|---|---|---|---|
| 落点/形式 | issue（feature 提案）+ 后续 `Draft:` MR；**issue 上禁附 patch/diff** | `QTBUG` 新单，issue type = Suggestion；后续 Gerrit change（`Task-number:` footer） | 先 issue（想法）→ 建 MR 加 `Draft:` 前缀（RFC）→ 2 周评审（无 NACK/WAIT 即合入 `experimental/`） |
| 标题格式 | **`Component: 陈述句`**（`Wayland:` / `GTK4:` / `GTK3:` / `X11:` / `GtkTextView:`）；中位 78.5 chars；100 条 opened 里仅 1 条带 `?` | Summary = **short but descriptive sentence**；平台受限可加 `平台:` 前缀（如 `Wayland: ...`）；样例 29–84 chars | **`Draft: <份量空间>: <动词短语>`**（`Draft: staging: add xdg-overlay-surface protocol` / `xx-zones: ...`）；样例 29–84 chars |
| 正文长度/分段 | 自由格式（仅 Bug/Crash 有模板，**无 feature 模板**）；100 条 opened 正文中位 2174 chars（p25 1225 / p75 4908）⇒ 长文常见，无字数上限 | 无硬模板；样例 735–7611 chars；`Background`/`Proposal`（#153353）或「用例 + 提案」短段（#113404/#143558 约 4 行） | 典型 400–3000 chars；常见片段：动机/需求 → 消息清单 → **`### Design decisions`**（#546）→ Demo/原型链接 → **`#### Requirements for merging`** 勾选表（Review / Implementations / ACKs from members） |
| 必说 | ① what you're trying to achieve ② **prior art, in other toolkits or applications** ③ design/theming changes；「行动性提案」；多应用实践加分 | 具体描述（不要「请加个 X」式空泛）+ **use cases（具体场景）**；组件/Platform/版本字段；复现给最小可编译 SSCE | 协议要「small and specific in scope」；含 RFC 2119 声明；valid XML 可被 wayland-scanner 消费；提案 MR 需说明 need/purpose；命名规范 `xx_`（experimental）/`wp_`/`ext`/`xdg` + `-v1` 后缀 |
| 不该说/不该做 | 不附 diff/patch（原文 `Important:` 段）；不在 issue 做 support question；不在 issue 做纯开放式讨论 | 不把多个不相关问题塞一单（原文「must always be self-contained and target a specific problem」）；不贴无关代码；不投 GitHub PR（不收） | 不空泛改名/扩范围；不在 MR 里堆无关改动；`ext/`、`wp/`、`xdg/` 有各自 ACK/实现数门槛 |
| 证据/复现要求 | Bug 类：版本/OS/显示/驱动/步骤/期望/实际/最小 C 例；feature 类：可行动提案 + prior art | 最小可编译 reproducer（SSCE，命名 `QTBUG-xxxxx.zip` 等）；有 crash 给 backtrace；有性能给 profile | 有效 XML + scanner 通过；实现链接（越多越好）；ACK 记录 |
| AI 披露 | `CONTRIBUTING.md`「AI Contribution Policy」：**必须披露**（issue/MR 正文）；**禁止 commit trailer**（原文点名两类）；**禁止把评审意见喂给 LLM**；维护者会**更严审**并拒 LLM 味评论；仓内有 **`LLM Assisted` label**（现查 15 条 issue） | **未找到书面 AI 政策**（r142 已查 CONTRIBUTING/Commit Policy/QUIP/contribute 站）⇒ 保守：正文一句披露、不加 trailer | **无书面 AI 政策**（README/GOVERNANCE/MEMBERS/MR 模板均无）；惯例：commit body + MR 描述各一句平文披露 |
| 附件/patch 渠道 | patch 只能走 MR；issue 附件仅限复现/截图/日志 | 附件 = reproducer（文本优先）；patch 走 Gerrit（`refs/for/dev`，CLA + `Task-number:`） | patch 就是 MR 本身；commit 末尾 `Signed-off-by`（DCO）；MR 描述里作者常贴 `Signed-off-by` 与实现链接 |
| 评审礼仪 | 提问走 Matrix `#gtk:gnome.org` 或 Discourse `gtk` tag；**不要单独 @ 维护者**；能自证改动 | 不做冷邮件（Maintainers wiki：「do not contact these developers directly」）；用 Jira 评论/Vote/Watch；评审用 Gerrit reviewer 字段 | 讨论「civil and technical at all times」；新协议 MR 会被打 `New Protocol`/`Needs acks`/`Needs implementations`/`Needs review` 标签；NACK 仅 member point-of-contact 可给 |
| 常见拒因（判读） | ① 附了 patch 到 issue ② feature 提案不 actionnable/无 prior art ③ 看起来是 LLM 输出（会被打 label/被拒）④ 落到被 LLM 禁令覆盖的 libadwaita ⑤ 从带本地改动的树起 MR | ① summary 太长/太泛 ② 无 use case、无具体场景 ③ 与既有件重复（须先搜/Vote/Watch） ④ 组件选错→triage 变慢 ⑤ 被当 patch 贴到 Jira | ① 无有效 XML/scanner 失败 ② 命名/命名空间不符（experimental 用 `xx`） ③ 无实现/无 ACK（`wp/` 需 3 ACKs + 3 实现，`ext/` 需 2 ACKs + 1C+1S） ④ NACK ⑤ 范围过大 |

---

## §1 逐对象偏好 + 样例证据（URL / ID / 日期 / 状态）

> 全部为 2026-12-19 只读现查；原始响应落在 `out/upstream-shape-20261219/`（本轮）与 `out/nav-intent-community-scan-20261219/`、
> `out/wayland-outreach-20261219/`、`out/wayland-toolkit-design-20261219/`（前轮）。标注：**【直接证据】** = 本轮取到的原文/API 字段。

### 1.1 GNOME/GTK

1. **CONTRIBUTING 的 feature 提案三件套 + 禁附 patch + 提问去处**【直接证据】
   `gnome/gtk` `CONTRIBUTING.md`（main，本轮复核同 r143 lane C 副本 `out/nav-intent-community-scan-20261219/gtk-CONTRIBUTING.md`）：
   - 「### Features and enhancements … make sure to make an actionable proposal, and list: 0. what you're trying to achieve 0. **prior art, in other toolkits or applications** 0. design and theming changes」；
     「If you're proposing the integration of new features it helps to have multiple applications using shared or similar code」；「Each feature should also come fully documented, and with tests.」
   - 「**Important**: Do **not** attach a diff or a patch file to a GitLab issue. … always use a merge request.」
   - 「The issue tracker is meant to be used for actionable issues only.」；问话去处 = Matrix `#gtk:gnome.org` / GNOME Discourse `gtk` tag / Stack Overflow。
   URL：https://gitlab.gnome.org/GNOME/gtk/-/blob/main/CONTRIBUTING.md

2. **AI Contribution Policy 原文**【直接证据】同一文件 L269–316：
   「Always disclose the use of LLM/GenAI tools when creating an issue or a merge request. Do not include trailers like "Co-authored-by:" or "Assisted-by:" in commit messages, since they serve as free advertising for AI companies.」
   「Do **NOT** feed the review feedback to an LLM/GenAI tool.」「Reject changes that appear to be unverified LLM/GenAI output.」「Reject comments and feedback that appear to be LLM/GenAI output.」
   （本条查询/摘录属政策原文，非本轮新抓；本轮以 `grep` 复核本地副本存在。）

3. **issue 模板只有 Bug/Crash，无 feature 模板**【直接证据】
   `GET /api/v4/projects/GNOME%2Fgtk/repository/tree?path=.gitlab` → 200，仅 `issue_templates` 目录；
   `.../tree?path=.gitlab/issue_templates` → 200，仅 `Bug.md`、`Crash.md`（已落 `out/upstream-shape-20261219/gtk-issue-template-Bug.md`、`-Crash.md`）。
   Bug.md 结构 = `## Steps to reproduce` / `## Current behavior` / `## Expected outcome` / `## Version information` / `## Additional information`（全部 HTML 注释提示）。
   ⇒ feature 提案没有强制模板；采用干净短段 + 编号问题合规。

4. **2 个 MR 模板不存在**：`.gitlab` 树只有 `issue_templates`（上条）⇒ 无 MR 模板；MR 标题习惯见下条。

5. **100 条 opened issue 的量化形状**【直接证据】`GET /api/v4/projects/GNOME%2Fgtk/issues?state=opened&per_page=100` → 200（`gtk-issues-open-100.json`）：
   - 标题长度：median **78.5**，min 24，max 166；含 `?` 的仅 **1** 条（`GTK4: Accessible name is sometimes missing (from items scrolled offscreen?)`）。
   - 前缀分布：`(无前缀) 34`、`Wayland 7`、`GTK4 6`、`GTK3 5`、`X11 5`、`GTK 3 4`、`GtkTextView 4`、`macos 3`、`macOS 3`、`wayland 2`、`Gtk3 1`、`GtkTreeView 1`。
   - 正文长度：median **2174.5** chars，p25 1225，p75 4908，max 24929。

6. **样例 A：#8599（`LLM Assisted` label 现例）**【直接证据】`opened`，created 2026-12-05，标题
   `X11: GTK ignores requests for a selection it owns after a same-millisecond ownership change`（91 chars），labels `['LLM Assisted','X11']`，
   正文 2421 chars / 48 lines，结构直接对齐 Bug.md：`## Steps to reproduce` / `## Current behavior` / `## Expected outcome` / `## Version information` / `## Additional information`。
   URL：https://gitlab.gnome.org/GNOME/gtk/-/issues/8599

7. **样例 B：#8608（最相邻的手势题）**【直接证据】`opened`，created 2026-12-08，标题
   `Resetting a GtkGesture in ::begin always consumes the GDK_TOUCH_BEGIN event`（75 chars），labels `[]`，正文 4908 chars / 121 lines，
   结构 = 引用 Bug.md 头部注释 + `## Steps to reproduce` + 代码块/`<details>` 复现例 + 指向 `GNOME/libadwaita#1060`。
   URL：https://gitlab.gnome.org/GNOME/gtk/-/issues/8608

8. **样例 C：#8611（Wayland 外设）**【直接证据】`opened`，created 2026-12-10，标题 `Wayland: unplugging a tablet while the pen hovers crashes`（57 chars），
   正文 1517 chars / 40 lines，含 segfault 栈与 `WAYLAND_DEBUG=client` 摘录。URL：https://gitlab.gnome.org/GNOME/gtk/-/issues/8611

9. **样例 D：#8637（GTK3 a11y）**【直接证据】`opened`，created 2026-12-19，标题
   `GTK3: model button checkboxes lose their accessible "checked" state upon AT-SPI cache clear`（91 chars），正文 2421 chars / 48 lines。

10. **`LLM Assisted` label 全量读数**【直接证据】`GET /api/v4/projects/GNOME%2Fgtk/issues?labels=LLM%20Assisted&per_page=20&state=all` → 200，**15 条**
    （最早 #8384 2026-08-30 closed、最新 #8599 2026-12-05 opened；含 #8573 `Wayland: clipboard, drag, and primary selection send handlers omit O_NONBLOCK`、#8556 `wayland: use-after-free …`）
    ⇒ 该仓确实会给 LLM 协助的 issue 打标签，属正常流程。

11. **MR 标题习惯与长度**【直接证据】`GET /api/v4/projects/GNOME%2Fgtk/merge_requests?state=opened&per_page=25&order_by=created_at` → 200（`gtk-mrs-recent-open.json`）：
    标题 23–83 chars，主流写法 `<模块/路径>: <祈使句>`：`gdk/wayland: Take margins into account when storing them`（!10865，apol，2026-12-17，正文 126 chars/3 lines）、
    `a11y: Implement AT-SPI ScrollTo`（!10874，MateDominguez，2026-12-18，2026 chars/25 lines）、`cssimageurl: Fix a leak`（!10871，正文 0 行）、
    `imcontextwayland: Fix style hints attribution when partitioning segments`（!10864，carlosg，2026-12-17）。Draft 前缀仍有（`!10830/!10809/!10799`，r142 读数）。

12. **相邻 external 先例（可作 prior art）**：`GNOME/mutter#5261`（opened 2026-12-06）与 `kwin!10590`（Draft，2026-12-07→12-10）——见 r143 lane C 报告 §1.4/§1.5 与
    `out/nav-intent-community-scan-20261219/kwin-mr10590.json`、`mutter-5261.json`；本轮已把它们写进草稿的 `Prior art:` 段。

### 1.2 wayland-protocols

13. **README 的流程与 MR 形状**【直接证据】`GET .../wayland%2Fwayland-protocols/repository/files/README.md/raw?ref=main` → 200（`out/upstream-shape-20261219/wp-README.md`）：
    - 「If the new protocol is just an idea, open an issue on the GitLab issue tracker. If the protocol isn't ready for complete review yet and is an RFC, **create a merge request and add the "Draft:" prefix in the title**.」
    - 「Please include a `Signed-off-by` line at the end of the commit…」
    - 「It is recommended that protocols be small and specific in scope…」；「Development discussions must remain civil and technical in nature at all times.」
    - 命名：通用 `wp_`、客户端配置窗口 `xdg_`、OS 专属 `wp_linux_`；每个非实验协议 XML 需 `-v1` 后缀；协议描述需含 RFC 2119 声明。
    - 标签约定：`~"New Protocol"` / `~"Needs acks"` / `~"Needs implementations"` / `~"Needs review"` / `~"In 30 day discussion period"`。
    URL：https://gitlab.freedesktop.org/wayland/wayland-protocols

14. **GOVERNANCE（本地副本，217 行）**【直接证据】`out/wayland-discussion-20261203/GOVERNANCE.md`：
    - §2.1.1.1 「Experimental protocols begin with the "xx" namespace…」；§2.1.1.2 命名空间由晋升时定。
    - §2.2.2/3/4：「`xdg`/`wp` … ACKed by at least 3 members」「ineligible … if NACKed by any member」「must have at least 3 open-source implementations (either 1 client + 2 servers, or 2 clients + 1 server)」。
    - §2.2.5/6 `ext`：≥2 ACKs；≥1 client & 1 server 实现。
    - §2.2.1（experimental）：valid XML 可被 wayland-scanner 消费；须带 proposal MR 说明 need/purpose；须明确 tagged experimental。
    - §2.3.1：experimental 在作者请求下经**两周评审**合入（无 NACK / 无 WAIT）。
    URL：https://gitlab.freedesktop.org/wayland/wayland-protocols/-/blob/main/GOVERNANCE.md

15. **MR 模板原文**【直接证据】`GET .../repository/files/.gitlab%2Fmerge_request_templates%2FNew%20protocol.md/raw?ref=main` → 200（`wp-mr-template-New-protocol.md`）：
    ```
    #### Requirements for merging
    - [ ] Review
    - [ ] Implementations
    - [ ] ACKs from members
    /label ~"New Protocol" ~"In 30 day discussion period" ~"Needs acks" ~"Needs implementations" ~"Needs review"
    ```
    ⇒ 模板本身只给 checklist + labels，正文由作者自由写。

16. **近期 MR 样例（≥6 个，本轮新查 25 条 opened）**【直接证据】`GET /merge_requests?state=opened&per_page=25&order_by=updated_at` → 200（`wp-mrs-recent-open.json`）：
    - **!552** `Draft: staging: add xdg-overlay-surface protocol`（swick，opened 2026-11-19，updated 2026-12-16；Draft=true；正文 2955 chars/28 lines；含 `### Sync` 设计段 + `### Demo` 及 mutter 原型链接）URL：https://gitlab.freedesktop.org/wayland/wayland-protocols/-/merge_requests/552
    - **!546** `ext-transient-output: new protocol`（2026-12-13；正文 1336/36；labels `Needs acks, Needs implementations, Needs review, New Protocol`；正文含 `### Design decisions` 小节 + `#### Requirements for merging` 勾选表并贴 wlroots 实现链接）URL：https://gitlab.freedesktop.org/wayland/wayland-protocols/-/merge_requests/546
    - **!493** `dbus_annotation: New protocol`（2026-12-08；正文 834/23；贴 `Signed-off-by:` 与 **3 ACK（KDE/COSMIC/GNOME）+ 3 实现（KWin/Qt/GTK）**链接）URL：https://gitlab.freedesktop.org/wayland/wayland-protocols/-/merge_requests/493
    - **!518** `Draft: Add a new content-frame-rate protocol`（2026-12-12；正文 450/12；`## Requirements for merging` 列 3 实现 mpv/kwin/mutter 链接 + 3 ACKs + review）URL：https://gitlab.freedesktop.org/wayland/wayland-protocols/-/merge_requests/518
    - **!229** `staging/wm-gestures: Add WM "gestures" protocol`（carlosg，opened 2023-07-05，updated 2026-12-03；正文 412 chars/12 lines；含 `#### Requirements for merging` 勾选表 + mutter 实现链接）URL：https://gitlab.freedesktop.org/wayland/wayland-protocols/-/merge_requests/229
    - **!526** `Add extensions that let a client react to global input triggers.`（rancell，2026-07-29→2026-09-11；正文 2131/40）URL：https://gitlab.freedesktop.org/wayland/wayland-protocols/-/merge_requests/526
    - **!28** `Draft: ext-layer-shell: new protocol`（emersion，2020-04-16→2026-02-17；正文 982/18；230 notes 的长 RFC 战场）URL：https://gitlab.freedesktop.org/wayland/wayland-protocols/-/merge_requests/28
    - 其他：!544 `staging: introduce ext-resize-hint-v1`（2026-11-09，1879/23）、!355 `ext-tray-v1: Add new protocol`（2026-11-06，1602/39）、!478 `Draft: Add triggerable desktop actions`（2026-11-19，1506/25）。
    - 标题长度 25 条内 29–84 chars；`Draft:` 前缀与 `<namespace>/<proto>: <动词短语>` 是两种主流写法（`xx-zones: ...` 亦见）。

### 1.3 Qt（QTBUG / Jira）

17. **《Reporting bugs》wiki：Summary / Feature request / 附件规则原文**【直接证据】`https://wiki.qt.io/Reporting_Bugs`（200，落 `out/upstream-shape-20261219/qt-reporting-bugs.html`）：
    - 「**Feature requests (named Suggestions in JIRA)**: Feature requests are a bit different from bugs. … The important thing to remember when submitting feature requests … is to **be specific in the description** … Another very important piece of information in feature requests is to **attach use cases**. Use cases are concrete examples on situations where the feature will be used.」
    - Summary：「Enter a **short but descriptive** text explaining the bug in a sentence. … think about what other people might search for.」；「If you are sure the bug affects only selected platforms … prefix it by the platform and a colon: "Windows: QLineEdit crashes…"」。
    - 字段：Components / Platform/s / Affects versions / Environment；「Created bug reports should always be **self-contained and target a specific problem**」。
    - 附件：「Attach a **minimal compilable reproducer**」（SSCE；zip 名同单号）；「For stack-traces …, program output and source code, always prefer a text attachment」。
    - 该页**没有** AI/LLM 条款（页面全文检索 `AI`/`LLM`/`genAI` 无命中 ⇒ 与 r142「未找到书面 AI 政策」一致）。

18. **相似 QTBUG 样例（≥4 个，带正文形状）**【直接证据】`out/wayland-outreach-20261219/jira-QTBUG-*.json`（匿名 JQL，2026-12-19）：
    - **QTBUG-153353**（id 902045）`Add internal QEvent::TouchQuery to let windows decide up front whether they want a touch sequence`，type **Task**，In Progress，GUI: Basic Input System，2026-12-11→2026-12-19；正文 **7611 chars / 53 lines**，结构 `Background` / `Proposal`（+ 收/拒事件语义）。URL：https://qt-project.atlassian.net/browse/QTBUG-153353
    - **QTBUG-113404**（id 715377）`Wayland: Gestures are not delivered to correct top level widget`，**Bug**，Open，2023-05-05→2026-04-09；正文 **963 chars / 4 lines**，含「请跑附件示例」与定位线索。URL：https://qt-project.atlassian.net/browse/QTBUG-113404
    - **QTBUG-143558**（id 858434）`Add support for the predictive back gesture`，**Task**，Closed (Done)，2026-01-21→2026-05-19；正文 **735 chars / 4 lines**（Android 15 预测返回 API 说明）。URL：https://qt-project.atlassian.net/browse/QTBUG-143558
    - **QTBUG-143971**（id 863144）`Back swipe gestures are not handled correctly`，**Bug**，Reported，2026-02-08→2026-05-11；正文 **2288 chars / 79 lines**（含 QML 代码）。URL：https://qt-project.atlassian.net/browse/QTBUG-143971
    - **QTBUG-148335**（`QQuickWidget MouseArea permanently stops responding to touch input after Android 16 predictive back`，**Bug**，Closed/Fixed，2026-07-15→2026-11-10，见 `jira-dedup-q3.json`）——「返回手势抢触摸」的真实事故，本轮写进 Draft 正文用例段。URL：https://qt-project.atlassian.net/browse/QTBUG-148335
    - **QTBUG-92098**（`support touchpad gestures on Wayland (client)`，Task，`jira-dedup-q2.json`）——Wayland 手势 feature request 的既有写法（`Wayland` 前缀 + 简短）。
    - Summary 常见写法：`Wayland: …` / `[REG 6.10.3 -> 6.11.1] Android …` / `QQuickWidget …`（见 `jira-dedup-q1..q3.json` 的 35 条 summary）。

19. **Qt 流程（r142 读数，本轮未重抓，沿用）**：Qt 账号一个通 Jira/Gerrit/Wiki；Gerrit push `refs/for/dev` 需 CLA、commit footer `Task-number:`/`Fixes:`；
    GitHub 镜像 PR 不收（`qt/qtwayland` `CONTRIBUTING.md`）；`Maintainers` wiki 明说「Please do not contact these developers directly unless you want to discuss your contributions.」 ⇒ 用 Jira 评论/Vote/Watch。
    证据：`reports/gtk-qt-outreach-targets-20261219.md` §2（含 URL）。

---

## §2 本地三份文本差距与已改点（新旧字数）

> 量法：`gtk-issue.md` / `qtbug-suggestion.md` 只计 `## Issue 正文…` 与 `## 非正文` 之间的段落（python `len` / `splitlines`）；
> `mr-description.md` 计全文件。原读数与量法见 `reports/wayland-outreach-drafts-20261219.md` §7。

| 文件 | 旧（chars / lines） | 新（chars / lines） | 硬线 | 改什么、为什么 |
|---|---|---|---|---|
| `patches-userland/upstream-outreach-20261219/gtk-issue.md` 正文 | 1582 / 14 | **1592 / 16** | ≤1600 / ≤40 | 见下 1–5 |
| `patches-userland/upstream-outreach-20261219/qtbug-suggestion.md` 正文 | 1595 / 16 | **1591 / 15** | ≤1600 / ≤40 | 见下 6–9 |
| `patches/upstream/wayland-navigation-intent-20261129/draft-20261219/mr-description.md` 全文件 | 1199 / 22 | **1200 / 22** | ≤1200 / ≤30 | 见下 10–13 |
| `draft-20261219/README.md`（顺手修陈旧注记） | 写「1165 chars / 24 lines」 | 写「1200 chars / 22 lines（r143 lane B revised from 1199/22）」 | — | 该行与事实不符，属允许写面 `draft-20261219/*.md` |

### GTK 草稿已改点

1. **标题改陈述式**（原：`Wayland: compositor navigation intent (back/forward) — which layer should own it?`）→ 新：`Wayland: compositor navigation intent (back/forward) is not exposed in GDK`；
   原疑问式留作「备选」写在头部。依据：100 条 opened issue 仅 1 条标题带 `?`（§1 第 5 条），`Wayland:` 前缀是主流。
2. **首段改 `Goal:` 陈述**，直接对齐 CONTRIBUTING 的「what you're trying to achieve」（§1 第 1 条）。
3. **`Prior art:` 段补两条跨项目先例**：KWin `!10590`（私有 back/forward 触摸屏 action，无客户端 availability）与 mutter `#5261`（合成器认领手势后客户端收不到 `wl_touch.cancel`）。
   依据：CONTRIBUTING 明文要「prior art, **in other toolkits or applications**」；这两个是 2026-12 的当季先例（来源 r143 lane C §1.4/§1.5）。
4. **结构重排为 4 短段 + 1 编号问题组**（Goal / Protocol / Prior art / GDK hooks / Questions / 补丁句 / 披露句），保留全部 `file:line` 锚点与「未附补丁，per CONTRIBUTING」的声明；
   把「Checked issues and MRs … no duplicate」并入 Questions 行首，省字又保持查重声明。
5. **非正文新增「形状依据」小节**（模板/长度/前缀/`LLM Assisted` label/无 trailer 约束），并在头部记「1592 / 16（r143 前 1582 / 14）」。
   全文 `Assisted-by` 字面量 = **0**；「未发送 / 待批准」保留在标题行与状态行。

### Qt 草稿已改点

6. **正文首段由 `Suggestion: …` + 用例两段并成「Suggestion 一句 + `Use case:` 段」**，并新增两条实证：Android `OnBackInvokedCallback`（系统提前问 app 的对照）与 `QTBUG-148335`（Android 16 predictive back 抢触摸的 Closed/Fixed 事故）。
   依据：wiki「be specific … **attach use cases**」（§1 第 17 条）。
7. **压缩 hook points 与 related 两段措辞**（同义改写，保留全部行号与 4 个 key：153353 / 113404 / 143971 / 143558），正文从 16 行降到 15 行（1595 → 1591 chars）。
8. **明确 QTBUG-153353 边界**（保留并精简为一句该 key 的现状 + 「Different layer: a semantic navigation intent already recognised by the compositor, plus availability」）。
9. **非正文新增「形状依据」小节**（Summary 规范 / 组件字段 / SSCE / 无 AI 政策 / 4 个样例的长度与结构），头部记「1591 / 15（r143 前 1595 / 16）」。
   「未发送 / 待批准」保留；正文无机型/私路径/commit 字面量。

### wayland-protocols `mr-description.md` 已改点

10. **标题改上游近期写法**：原 `Title: Draft: experimental: add xx-navigation-intent-v1 protocol (alt: staging)` →
    新 `Title: Draft: xx-navigation-intent-v1: add navigation intent protocol (alt staging: navigation-intent-v1)`。
    依据：近期 MR 无「experimental:」这种前缀；见 `Draft: staging: add xdg-overlay-surface protocol`（!552）、`xx-zones: …`（!553）、`ext-transient-output: new protocol`（!546）等（§1 第 16 条）。
11. **Labels 行改为模板实际标签名**：`New Protocol; Needs review/impls/acks`（原 `New Protocol; 30d discussion; acks/impls/review` 为意译，非上游标签名；模板见 §1 第 15 条）。
12. **补一行合并条件** `Merge reqs: review TBD; 1 local impl; 0 ACKs.`（对齐模板 `#### Requirements for merging` 三勾选项，§1 第 15 条；诚实写 TBD/0，不吹已有实现数）。
13. **仍保留**：`!229` 与 `!526` 的 related-work 对比句、per-surface/默认 unavailable/两条消息语义、Out of scope 行、RFC 状态、LLM 披露句、`NOT SENT (local only)` 标记；
    全文 1200 chars / 22 lines（硬线 1200/30）。另：`draft-20261219/README.md` 的旧读数行已同步（见上表）。

---

## §3 仍存风险 / 诚实边界

1. **GNOME GitLab notes/labels 需认证**：`GET /projects/GNOME%2Fgtk/issues/8599/notes` → **401**（存 `out/upstream-shape-20261219/gtk-issue-8599-notes.json`，30 bytes）；
   `GET /projects/GNOME%2Fgtk/labels?search=LLM` → **401**（`gtk-project-labels.json`，30 bytes）。⇒ 无法读维护者就 `LLM Assisted` label 的原话，只能从 issue JSON 的 `labels` 字段
   证明该 label 存在与用量（15 条）；不推测维护者措辞。未登录绕道（本 lane 禁登录）。
2. **GTK 的 15 条 `LLM Assisted` 是否全部由维护者加、是否附带额外要求**：未证实（只有 label 存在这一事实）。
3. **Qt 无书面 AI 政策**是「检索面内未找到」（r142），不等于不存在；本轮 wiki 页亦无 AI 条款。若投递后被问，按正文披露句回答即可。
4. **wayland-protocols 的 MR 标题把 `experimental` 写进标题**：本仓 `README-protocol`/`README.md` 的路径 A 仍是 `experimental/xx_`，但近期 MR 标题不以 `experimental:` 起头
   （以 `xx-` 前缀或 `Draft: staging:` 表达）；已在标题里同时给出 staging 备选，最终由维护者定（命名空间是维护者选择，GOVERNANCE §2.1.1.2）。
5. **本地 ≤1600 / ≤1200 硬线是自加的更严约束**（GTK 正文中位 2174、Qt 样例 735–7611、wp MR 400–3000）。优点是便于审阅，代价是 GTK 侧「prior art/多应用」等
   CONTRIBUTING 建议要点只能压到 1 行；若用户愿意放宽到 GTK 典型长度（~2000 chars），可再补「多应用/多实现」证据（r143 lane C 已找到 KDe/kwin 与 mutter 线索）。
6. **`reports/nav-intent-community-scan-20261219.md` 的线索未全部写进正文**（River 仲裁超时、Android 16、postmarketOS 等）：正文有字数上限，只取最硬的 2 条（KWin、mutter）；其余留在非正文证据段/报告里。
7. **`commit-message.txt` 未改**（不在本 lane 写面白名单 `.txt`），其 AI 披露句/`Signed-off-by` 遵循 wayland-protocols README（commit 末尾 `Signed-off-by`），与 README 一致。
8. **旧 `draft-20261219/README.md` 中 `draft-20261219/` 目录里 `issue-343-description-amendment.md` 等未动**（不属本轮范围）。
9. **不保证上游必收**：形状对齐 ≠ 接受度；libadwaita 仍被 LLM 禁令封死（不能作为问答落点，正文第 3 问已注明原因）。
10. **本轮没有新抓 Qt Jira 样例描述**（沿用 2026-12-19 早先 `out/wayland-outreach-20261219/jira-QTBUG-*.json` 的 ADF 正文抽取）；`QTBUG-148335` 只在 `jira-dedup-q3.json` 有 summary/status 字段（无正文），正文只引用其 summary 事实。

---

## §4 复现命令

```sh
cd /home/xuqianhui/y700-elden

# 0) 工作区自检（应为本仓根）
git rev-parse --show-toplevel

# 1) 字数/行数实测（正文在「## Issue 正文」与「## 非正文」之间）
python3 - <<'PY'
import re
for f in ['patches-userland/upstream-outreach-20261219/gtk-issue.md',
          'patches-userland/upstream-outreach-20261219/qtbug-suggestion.md']:
    s=open(f).read()
    m=re.search(r'## Issue 正文[^\n]*\n\n(.*?)\n\n## 非正文', s, re.S)
    b=m.group(1); print(f, len(b), len(b.splitlines()))
s=open('patches/upstream/wayland-navigation-intent-20261129/draft-20261219/mr-description.md').read()
print('mr-description.md', len(s), len(s.splitlines()))
PY

# 2) 关键硬线/字面量检查
grep -q '!229' patches/upstream/wayland-navigation-intent-20261129/draft-20261219/mr-description.md \
 && grep -q '!526' patches/upstream/wayland-navigation-intent-20261129/draft-20261219/mr-description.md && echo RELATED_OK
grep -c 'Assisted-by' patches-userland/upstream-outreach-20261219/gtk-issue.md patches-userland/upstream-outreach-20261219/qtbug-suggestion.md   # 期望各 0
grep -lE '未发送|待批准' patches-userland/upstream-outreach-20261219/gtk-issue.md patches-userland/upstream-outreach-20261219/qtbug-suggestion.md

# 3) 本轮只读取回的原始证据（需代理环境；下面的 env -u 是本仓/本机的直连写法）
env -u https_proxy -u http_proxy -u HTTPS_PROXY -u HTTP_PROXY -u all_proxy timeout -k 10 60 \
  curl -sS --max-time 45 "https://gitlab.gnome.org/api/v4/projects/GNOME%2Fgtk/repository/tree?path=.gitlab" \
  -o out/upstream-shape-20261219/gtk-gitlab-tree-issue_templates.json
env -u https_proxy -u http_proxy -u HTTPS_PROXY -u HTTP_PROXY -u all_proxy timeout -k 10 60 \
  curl -sS --max-time 45 "https://gitlab.gnome.org/api/v4/projects/GNOME%2Fgtk/issues?state=opened&per_page=100" \
  -o out/upstream-shape-20261219/gtk-issues-open-100.json
env -u https_proxy -u http_proxy -u HTTPS_PROXY -u HTTP_PROXY -u all_proxy timeout -k 10 60 \
  curl -sS --max-time 45 "https://gitlab.gnome.org/api/v4/projects/GNOME%2Fgtk/issues?labels=LLM%20Assisted&per_page=20&state=all" \
  -o out/upstream-shape-20261219/gtk-issues-label-llm-assisted.json
env -u https_proxy -u http_proxy -u HTTPS_PROXY -u HTTP_PROXY -u all_proxy timeout -k 10 60 \
  curl -sS --max-time 45 "https://gitlab.gnome.org/api/v4/projects/GNOME%2Fgtk/merge_requests?state=opened&per_page=25&order_by=created_at&sort=desc" \
  -o out/upstream-shape-20261219/gtk-mrs-recent-open.json
env -u https_proxy -u http_proxy -u HTTPS_PROXY -u HTTP_PROXY -u all_proxy timeout -k 10 60 \
  curl -sS --max-time 45 "https://gitlab.freedesktop.org/api/v4/projects/wayland%2Fwayland-protocols/repository/files/.gitlab%2Fmerge_request_templates%2FNew%20protocol.md/raw?ref=main" \
  -o out/upstream-shape-20261219/wp-mr-template-New-protocol.md
env -u https_proxy -u http_proxy -u HTTPS_PROXY -u HTTP_PROXY -u all_proxy timeout -k 10 60 \
  curl -sS --max-time 45 "https://gitlab.freedesktop.org/api/v4/projects/wayland%2Fwayland-protocols/merge_requests?state=opened&per_page=25&order_by=updated_at&sort=desc" \
  -o out/upstream-shape-20261219/wp-mrs-recent-open.json
env -u https_proxy -u http_proxy -u HTTPS_PROXY -u HTTP_PROXY -u all_proxy timeout -k 10 60 \
  curl -sSL --max-time 45 "https://wiki.qt.io/Reporting_Bugs" -o out/upstream-shape-20261219/qt-reporting-bugs.html
# Jira 匿名 JQL（沿用 r142 落盘，本轮仅解析其 ADF 正文）
python3 -c "import json;d=json.load(open('out/wayland-outreach-20261219/jira-QTBUG-153353.json'));print(d['key'], d['fields']['summary'])"

# 4) 本轮 gate
bash .pi/plans/2026-12-19-r143.gate.sh --lane B; echo "gate_rc=$?"
```

**零外发声明**：本轮未评论/未发 issue/MR/QTBUG、未发信、未 push、未 fork、未登录任何账号、未写凭据；仅只读 HTTP GET + 本地文本修订。
