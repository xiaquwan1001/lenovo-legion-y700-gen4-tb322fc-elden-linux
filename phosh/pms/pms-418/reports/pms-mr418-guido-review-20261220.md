# pms !418 — guidog 首轮评审分析与下一步规划（2026-12-20）

> 对象：`World/Phosh/phosh-mobile-settings!418`（`Draft: applications-panel: Add Applications panel`），
> head `67b43419`，pipeline `1168934` success，reviewer = `@guidog`。
> 评审读数来源：GitLab API `GET /projects/World%2FPhosh%2Fphosh-mobile-settings/merge_requests/418/notes`
> （2026-12-20 现查）：**8 条 inline DiffNote（全部 resolvable/未解决）+ 1 条总评 Note 2971930**，
> 全部落在 `2026-12-20T09:10:12Z`。本地源码树 `~/src/pms-133-adaptive`（`pms-26-mr` = `67b43419`）。

## 0 结论

- 总评：`shape mostly o.k.`，要求两件事：**简化样板代码（removing boilerplate）** + **改进导航（improve navigation）**；
  并明确夸奖已有测试（`Having tests already is great!`）。不是拒稿，是一轮重构意见。
- 8 条 inline 可按处置分三组：
  1. **导航/抽象重构（3 条，核心）**：adaptive 不该单独做 widget/模板（2971923）、用 `AdwSwitchRow`（2971922）、
     子页不要 `AdwDialog` 要 `ViewStackPage`（2971924）。
  2. **命名/文档（4 条）**：双空行（2971925）、函数名 `_strv`（2971926）、参数名 `strv`（2971927）、
     文档里「copy」啰嗦（2971928）。
  3. **测试注释（1 条）**：删无信息量注释块（2971929）。
- 下一步 = 本地一次性重构 + 重跑构建/单测/设备验收 → 更新 fork 分支与 Draft MR → 逐条回复并 resolve；
  改动前先做一次 `ViewStackPage` 落地形态验证（见 §2）。

## 1 逐条评价与落点

| # | note id | 落点（head 67b43419） | guido 原话 | 分析 | 计划改动 |
|---|---|---|---|---|---|
| 1 | 2971922 | `src/ui/ms-adaptive-section.ui:8` | `There's AdwSwitchRow` | 现用 `AdwActionRow` + 子 `GtkSwitch` 手写；项目要求 libadwaita ≥1.9（`meson.build:29`），`AdwSwitchRow` 原生带 title/subtitle/switch 与无障碍 | 换 `AdwSwitchRow id="adaptive_row"`；C 侧改 `adw_switch_row_get_active()/set_active()`（或绑定 `active`），删 `GtkSwitch` 模板子件与 `valign` |
| 2 | 2971923 | `src/ui/ms-adaptive-section.ui:4` | `Why do you need an extra widget here? Isn't this just 3 lines in the "application-dialog" ?` | 为只有一个开关的 adaptive 建了独立 GObject 子类 + `.ui`（`ms-adaptive-section.{c,h}` 167+18 行、`.ui` 24 行）属样板过度；但上一轮他要过「结构上可加 portal/notification」 | 删 `MsAdaptiveSection` 类与模板；把 section 机制收敛成**轻量表**（builder 函数数组，返回 `AdwPreferencesGroup*`）或直接内联建组：`AdwPreferencesGroup` + `AdwSwitchRow`；保留「加新设置 = 表里加一项」的扩展位，不再要求每种设置一个 GObject 子类 |
| 3 | 2971924 | `src/ms-application-dialog.c:21` | `I would prefer this to be a ViewStackPage rather than a dialog ... A dialog will become harder to navigate when we add more things like portal permissions.` | 核心架构意见：per-app 页目前是 `AdwDialog`（`ms-application-dialog.c/.ui`，188+19 行），与主窗口 `AdwNavigationSplitView` + `AdwViewStack` 流程割裂，加 portal/通知权限后会变成多层对话框 | 改成主窗口 `AdwViewStack` 的 `AdwViewStackPage`（隐藏页，不进侧栏），行激活时 `adw_view_stack_set_visible_child` 进入、页内 back 返回 Applications；同步处理窗口/侧栏对「非 MsPanel 页」的假设（见 §2） |
| 4 | 2971925 | `src/ms-util.c:166` | `Only one empty line between functions with docstring` | `ms-util.c:164` 后到 docstring 前是**两个**空行；同文件带 docstring 的函数前按单空行 | `:165-166` 合并成一个空行（同文件其余 docstring 前格式一并按审阅口径对齐） |
| 5 | 2971926 | `src/ms-util.c:168` | `Why _strv?` | 函数名带类型后缀 `_strv`，违反「名字说语义不说类型」 | 重命名为语义名（建议 `ms_force_adaptive_update` 或 `ms_force_adaptive_set_app`；含 `ms-util.h` 声明、所有调用点、`tests/test-force-adaptive.c`） |
| 6 | 2971927 | `src/ms-util.c:169` | `That is not a good name for a variable. We don't indicate the type in variable names but what it represents.` | 形参 `strv` 是类型名，不是含义 | 形参改 `force_adaptive`/`current`（连同 docstring `@strv` → 新名、调用处变量名保持语义命名） |
| 7 | 2971928 | `src/ms-util.c:175` | `Shorten such things. The fact that it's a copy is also indicated by the transfer annotation.` | docstring 中「Returns a copy of @strv ...」及重复解释偏长；`Returns: (transfer full)` 已表达拷贝 | 缩短 docstring：说明保序/去重/幂等与返回 `(transfer full)`，删「copy of @strv」句 |
| 8 | 2971929 | `tests/test-application-sections.c:17` | `This is not useful information, drop it` | 文件顶注释块「These tests run without a display …」无信息量 | 删 `:14-17` 注释块；若 §1#2 注册表机制变更，同步调整该测试（保留可机验的契约断言，符合他「有测试很好」的评价） |

总评 note 2971930：`Not a concise review, just some initial feedback to get the overall shape right (which is mostly o.k. but we can simplify it code wise removing boilerplate and improve navigation). Having tests already is great!`

## 2 导航改造（#3）的落点与风险分析

主窗口现状（`src/ui/ms-window.ui`、`src/ms-window.c`、`src/ms-panel-switcher.c`）：
- content 是 `AdwNavigationPage` → `AdwToolbarView`（顶栏 `AdwHeaderBar` 绑定 `stack_child_to_title`）+ `AdwViewStack id="stack"`；
  每个 panel 是其中的 `AdwViewStackPage`（`ms-window.ui:99+`，含 `name/icon-name/title`，侧栏由 `MsPanelSwitcher` 从 stack pages 生成）。
- **若按 guido 字面做「动态 `AdwViewStackPage`」**：行激活时 `adw_view_stack_add_titled()` 加 per-app 页并
  `set_visible_child`；为不进侧栏需 `page.visible=false`（侧栏 item 绑定 `visible`，`ms-panel-switcher.c:69`）。
  需同步修的点（否则会炸/串状态）：
  1. `ms-panel-switcher.c:251` `panels_filter_func()` 对每个 page 的 child 直接 `MS_PANEL(stack_child)`；动态页不是 `MsPanel`
     ⇒ 先判 `MS_IS_PANEL(stack_child)`，非 panel 页直接返回 FALSE（且跳过 `ms_panel_get_enabled`）。
  2. `ms-window.c:show_content_cb()` 把 visible child name 写入 `last-panel`；动态页 name 会污染上次面板，需只持久化 `MsPanel` 页。
  3. 返回按钮：content 顶栏现在没有 back；需在动态页/顶栏加 back action（或 per-app 页内 `AdwHeaderBar` 带 back）返回 Applications。
  4. 标题：`stack_child_to_title()` 只取 `title`，没有 subtitle；要保留当前「应用名 + comment」需扩成 `AdwWindowTitle` 绑定或标题拼 comment。
- **备选（若主栈改造副作用过大）**：Applications 面板内部嵌 `AdwNavigationView`（主列表页 → push per-app `AdwNavigationPage`），
  自动 back、标题/副标题原生；与 guido 字面 `ViewStackPage` 不同，需在回复里说明取舍。**默认优先按字面做 ViewStackPage**，
  先用最小原型核对上面 4 点，若判定不可接受再回退备选并在 reply 中讲清。

## 3 重构后文件面（预估）

- 删：`src/ms-adaptive-section.{c,h}`、`src/ui/ms-adaptive-section.ui`；`ms-application-dialog.*` 改为 per-app **page**（文件名可改 `ms-application-page.*`，或保留原文件名仅换基类为页面控件）。
- 改：`src/ms-applications-panel.c`（行激活进入 page、back 返回）、`src/ms-window.{c,ui}`/`src/ms-panel-switcher.c`（动态页/侧栏/filter 兜底）、
  `src/ms-util.{c,h}`（重命名 + 文档/空行）、`tests/test-application-sections.c`（去注释/按新结构改）、`tests/test-force-adaptive.c`（改名）、
  `src/meson.build`、`src/mobile-settings.gresource.xml`、`po/POTFILES.in`。
- `src/ms-application-settings-section.{c,h}`：若保留扩展位则压到最小 builder 表（无 GObject 子类要求）；否则并入 per-app page 的一个静态表。

## 4 下一步（顺序固定）

1. **本地重构**：按 §1/§2 改源码；不先动 MR 远端。
2. **构建与单测**（chroot 配方不变）：
   `sudo -n /usr/local/sbin/elden-chroot-build /home/xuqianhui/src/pms-133-adaptive --name pms-133 --test force-adaptive --test application-sections -- --native-file /build-pms-133/src/_buildenv/native-pms.ini -Dintrospection=false -Dman=false`
   判据：ninja rc=0；`force-adaptive` + `application-sections` **2/2 OK**（条数按改后实数记录）；`.gitlab-ci/g-style.py` rc=0。
3. **设备验收（必须，因为导航形态变了）**：divert/hold 部署自编件，复验：
   ① Applications 面板列出应用；② 行激活进入 per-app **页面**（非弹窗/非 dialog），标题仍为应用名+comment（不含 desktop id）；③ `AdwSwitchRow` 开关写入/撤回 `force-adaptive` 且幂等；④ back 返回 Applications；⑤ Reset 行整表回默认；⑥ `dpkg -V phosh phoc phosh-osk-stevia` 无输出。
4. **更新 fork 分支** `applications-panel-26`（amend/推 `pms-26-mr`，保持 Draft），等新 pipeline 绿。
5. **回复前过门**：按全局规则 42 跑 `upstream-gate check`（gitlab/mr/回帖，receipt rc=0）；逐条 inline 回复 8 条并 resolve，另发一条简短总评回复；经 `upstream-pr-etiquette` 口径自查（不套话、逐条对应、给读数/CI）。
6. **留档**：把新 head/pipeline/receipt/回帖 note id 与设备读数回填 `reports/pms-26-mr-20261220.md` 与 `TASKS/next/T133.md`；保持 MR 为 Draft 等 guido 复核。

## 4.1 收尾附带：pms #26 链接评论（用户 mailbox 放行）

- 用户放行在收尾 `!418` 时**顺手**在 `pms#26` 留一句指向 Draft `!418` 的链接评论（不单独发）。
- 草稿：`/home/xuqianhui/projects/armlinux-phosh/patches-userland/external-drafts-20261220/pms-26-link-comment-draft.md`（14 行 / 622 字符，含 `Assisted-by` 披露行）。
- 第 3 段外发审核+投递时执行：照常走 `upstream-gate` 当天 receipt，投到 `World/Phosh/phosh-mobile-settings#26`，在收尾报告记录 URL/时间。

## 4.2 进度快照（2026-12-20 收尾，模型额度耗尽中止）

**状态：本地重构已完成并通过大部分验收，剩 2 个缺陷待修；未推送、未回复 GitLab、未外发。**

| 段 | 内容 | 状态 | 证据 |
|---|---|---|---|
| 1 | 重构修复（删 `MsAdaptiveSection`/dialog，改动态 `AdwViewStackPage` + `AdwSwitchRow`，util 改名/文档，测试重写） | ✅ 完成 | `~/src/pms-133-adaptive` 分支 `pms-26-mr`，HEAD **`a5d2545`**（相对 main `86aabfc` 20 files / +1055 −10）；子代理出件 `.pi/sessions/subagent-artifacts/1f262108-…_worker_output.md` |
| 2 | 测试验收（静态门 + 构建/单测 + 上机 ①–⑧） | ⚠️ 部分 PASS，发现 2 缺陷 | `out/pms-26/mr418/READINGS.md`、截图 `shot-01..15*.png`、日志、`pms-mr418-gdb.log`；子代理出件 `.pi/sessions/subagent-artifacts/52aae9d6-…_worker_output.md` |
| 2b | 缺陷收尾修复（blocker + 视觉） | ❌ 未做（2 次派单均因上游网关 502 空转，源码树未变） | 无 |
| 3 | 外发审核 + 推送 + 逐条回复 + `pms#26` 链接评论 | ❌ 未做 | — |

**已完成读数（第 2 段，可指回）**
- 构建/单测：chroot ninja `[383/383]`；`force-adaptive`(8) + `application-sections`(4) **2/2 OK**，`RESULT: PASS` rc=0；`.gitlab-ci/g-style.py --sha HEAD^` rc=0。
- 产物 sha256 `495e82822e8ad7fc1dd1daf1725d75e0f28340c76e01ce20aaeaf474229c31d3`（2 215 664 B，`out/pms-26/mr418/phosh-mobile-settings`）。
- 上机 PASS：①面板列表、②进 per-app **页面**（非 dialog，标题=应用名+comment 无 desktop id）、③`AdwSwitchRow` 写/撤幂等（`@as []`↔`['elden-screencast.desktop']`，保序）、④back 功能、⑤Reset 整表 `@as []`+行消失、⑥`dpkg -V` 无输出、⑦侧栏切走/切回不崩、`last-panel` 不污染。
- 设备已恢复（原件 `765a0acf…` 归位、无 divert/hold、`device-lock --status`=free）。

**待修 2 缺陷（下一步第 1 件）**
1. **blocker（判据⑧ FAIL）**：每次 back 触发 `Gtk-CRITICAL **: gtk_widget_set_child_visible: assertion 'GTK_IS_WIDGET (widget)' failed`；根因 = `src/ms-window.c:on_back_activated()` 在 `adw_view_stack_set_visible_child_name("applications")` 后立即 `clear_application_page()`（`adw_view_stack_remove`）与 libadwaita `adw_animation_skip()` 交错。修法方向：动画结束后再移除（可取消 timer / 等 `notify::visible-child` / 复用隐藏页），并保持动态页不进侧栏、`last-panel` 不污染。
2. **视觉**：per-app 页顶栏两行标题（应用名+comment）在 CJK 下顶部被裁（`shot-02-apppage-topbar-crop.png`）。修到完整可见、不含 desktop id，不回退 dialog。

**远端状态（§4.2 快照，2026-12-20；已被 2026-12-23 回填取代）**：`!418` 仍为 Draft，head 仍是旧 `67b43419`，pipeline `1168934` success；fork 分支 `applications-panel-26` 未推新提交；`pms#26` 链接评论未发（草稿见 §4.1）。

> 2026-12-23 现查：head 已推 `5915b106`、pipeline `1170296` success、note `2973784` 已发、9/9 resolvable threads 已 resolved；详见 `phosh/pms/pms-26/reports/pms-26-mr-20261220.md`「上游状态回填（2026-12-23）」。`pms#26` 链接评论已发 note `2974774`（2026-12-23，记录见 `phosh/pms/pms-26/reports/pms-26-link-comment-20261223.md`）。

**恢复工作的最小步骤**
1. 修上述 2 缺陷 → chroot 构建/单测（§4 命令）→ 上机复验 ②④⑧（脚本在 `out/pms-26/mr418/`）→ `git -C ~/src/pms-133-adaptive commit --amend`。
2. 推 fork `applications-panel-26`（保持 Draft），等新 pipeline 绿。
3. `upstream-gate check` 出当天 receipt → 逐条 inline 回复 guido 8 条并 resolve + 一条简短总评回复 → 顺带发 `pms#26` 链接评论（§4.1）。
4. 回填 `reports/pms-26-mr-20261220.md`、`TASKS/next/T133.md`（新 head/pipeline/receipt/note id/URL 时间）。

## 5 风险与边界

- `ViewStackPage` 改造会触碰主窗口/侧栏公共代码（非新面板私有）：必须用「主页非 panel child」与「切面板再回来」做回归，不能只看 per-app 页。
- 删 `MsAdaptiveSection` 子类后需重新确认 `po/POTFILES.in`、`gresource`、`meson.build` 无悬空条目，且 `meson test` 仍能覆盖自适应纯函数（`force-adaptive` 8 条保持）。
- 未投递任何修改/回复：本轮仅分析并落本报告。
