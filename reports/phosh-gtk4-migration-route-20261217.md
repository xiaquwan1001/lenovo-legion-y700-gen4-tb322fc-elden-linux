# phosh GTK3→GTK4 迁移：依赖路线、卡点与可贡献项评估（2026-12-17）

> 只读调研 + 主机侧最小 Wayland 协议探针；**未改设备、未改 T136 补丁/!838 分支、未向上游发任何消息或 push**。
> 数据来源：GitLab GNOME API 实时读数（2026-12-17 04:38–04:55 UTC，快照落盘 `out/phosh-gtk4-route-20261217/api/`）、
> 本地只读源码/头文件（`gtk10010__*`、`phosh1563__*` 等，见 §6）、本机 `sway 1.11` + `wayland 1.24` 最小探针（§5）。
> 事实（API/源码原文/实测输出）与推断分开标注；未证实/未做项集中在 §7。

## 一页结论（数字 / 结论先行）

1. **截至 2026-12-17，phosh 的 GTK4 迁移没有可合入路径，直接闸门仍是 GNOME/gtk 上游新 API**：
   - phosh main 仍依赖 `gtk+-3.0 >= 3.22`（`meson.build:157`），无 gtk4 分支，最新 release `v0.59.0`（2026-11-15），main 最后提交 2026-12-15。
   - `phosh!1563`「Draft: Port to GTK 4」：**opened + draft + `has_conflicts=true` + `detailed_merge_status=cannot_be_merged`**，246 文件改动，
     head `666e85bb3b19`，最后更新 **2026-05-09T09:18:56Z**，head pipeline `skipped`（2026-01-09）；作者 `arun-mani-j`，之后无新提交。
   - `GNOME/gtk!10010`「Draft: Add GdkCustomSurface interface」：**opened + draft**，head `ca543bbe9e38`，最后更新 **2026-11-05T21:21:33Z**
     （`must_not_merge` 类 `draft_status`，pipeline skipped）；依赖的 `!10387` 已于 2026-11-05 merge，`!9851`（Untangle GtkWindow/GtkRoot）仍是 draft（最后更新 2026-09-18）。
   - `phosh#65`（GTK4 跟踪 issue）open 6.7 年（2019-04-18 开），无 milestone；最后人类评论 **2026-06-04** 指向 `gtk!10010`。
   - 结论（判读）：**"等 GTK4" 是中期（以年计）目标，不是近期可依赖的排期**；与 2026-12-17 上一份报告结论一致，且新增证据表明 !10010 仍停在 API 设计争议点。
2. **`GNOME/gtk!10010` 的两个前置问题（width=0 / pre-configure commit）可在本地复现并定性**：
   - 源码链：`gdk_wayland_custom_surface_present()` 一进来就置 `impl->mapped = TRUE` 并 `gdk_surface_set_is_mapped(...)`（`gdk/wayland/gdkcustomsurface-wayland.c:130-146`），
     不等首次 configure；`gtk_plain_show()` → `gtk_plain_present()` → `gtk_plain_map()` 的绘制/提交链只靠 demo 在 `realize` 里塞一句
     **`gdk_display_sync(display)`**（`demos/custom-surface/custom-layer-surface.c:98`）挡住时序——作者自己 note 2825957 承认去掉 sync 就复现两个问题。
   - 本地实测（sway headless，wlroots 1.24 协议栈）：**首 configure 前 attach+commit buffer → 立刻 `zwlr_layer_surface_v1#7: error 2: layer_surface has never been configured`**；
     按协议正确顺序（空 commit → 等 configure → ack → 拿 buffer commit）**无协议错误**（`probes/wl-layer-order/`，§5）。
   - 结论（判读）：这是 **GDK 层状态机缺「等首次 configure」状态**，不是消费方能靠 `display_sync` 妥善解决的；otte 在 note 2827486 要求“render before configure must be impossible by design”完全成立。
3. **`gtk!10010` head 尚未按 otte 的 API 设计意见改，且有两个公开符号“只声明未实现”**（本轮新发现，可直接形成高价值评审证据）：
   - `GtkPlain` 仍是 `G_DECLARE_DERIVABLE_TYPE` + 公开 `compute_size` vfunc（`gtk/gtkplain.h:31`），demo `CustomLayerSurface` 继承它并覆写 `realize/unrealize/compute_size`；
     而 otte 2026-08-01 note 2824957 明确要求 `GtkPlain`/`GdkCustomSurface` **final、不可子类化**，改用 `GdkCustomSurfaceImplementationInterface` + `gtk_plain_set_implementation()`。
   - `gdk_custom_surface_update_size()`（`gdk/gdkcustomsurface.h:37`）与 `gtk_plain_new()`（`gtk/gtkplain.h:51`）**只在头文件声明，整个 MR 改动里没有实现**（脚本扫描 `changes` 仅命中头文件）。
   - 版本宏不一致：`GdkCustomSurface`/`GtkPlain` 用 `GDK_AVAILABLE_IN_ALL`，方法用 `GDK_AVAILABLE_IN_4_24`，`GdkCustomSurfaceSize` 用 `GDK_AVAILABLE_IN_4_22` 且注释写 `TODO 4_24 or later`。
4. **phosh!1563 的 layer-surface 路线依赖一个 4 文件 gtk4-layer-shell wrap 补丁，是当前最具体的可做贡献面**：
   - `subprojects/gtk4-layer-shell.wrap`：`url=github.com/wmww/gtk4-layer-shell`、`revision=main`、`depth=1`（**未钉版本**）+ 本地 `0001-tree-Add-configure-callback-and-remove-default-size.patch`。
   - 该补丁改公开函数签名 `gtk_layer_init_for_window(GtkWindow*, void (*configure)(...), void *data)`、把默认尺寸 200→0、在 configure 里回调且无 NULL 检查；
     它是为 phosh 的**额外协议角色**（`zphoc_alpha_layer_surface_v1` / `zphoc_stacked_layer_surface_v1` + 拖拽 margins 随 configure 更新）服务；`gtk4-layer-shell` 上游没有 configure 回调 API（v1.3.0/头文件现查无）。
   - 上游 `gtk4-layer-shell` 仍活跃：v1.3.0（2025-10-29）、最后 push 2026-11-29、open issue 5 个；维护者 wmww 明确表示会继续维护、不接受被 GTK 新 API 取代而被迫重写（note 2828384/2828500）。
5. **其他依赖多数在 !1563 分支里已机械解决，不再是主闸门**：gcr-3→gcr-4、gnome-desktop-3.0→gnome-desktop-4、libcall-ui v0.1.5→v0.2.1、libhandy→libadwaita；
   ticket-box 的 evince-3.0→papers-4.0 已改但 `phosh#1373` 2026-12-16 作为 #65 重复关闭；gmobile 完全不依赖 GTK；stevia（OSK）是独立项目仍 GTK3，不构成 phosh 编译闸门。
6. **推荐我们能做的 3+1 件事**（§4 详述）：
   - **P1（纯分析/评审，最高性价比）**：给 `GNOME/gtk!10010` 提交带行号+本地协议探针证据的评审意见（设计状态机要求 + 两个未实现符号 + 版本宏 + GtkPlain 可子类化与 otte 意见冲突）。
   - **P2（1–2 天，本地原型）**：在 y700-elden 主机/chroot 做“phosh layer-surface 最小需求探针”（anchored size=0 / configure 回调 / alpha+stacked 附加协议 / 拖拽 margin 更新），
     作为 !10010 的“多消费方原型”证据（otte note 2827493 要求）。
   - **P3（小上游 MR）**：向 `wmww/gtk4-layer-shell` 提议**向后兼容**的 configure 回调 API + 0 尺寸语义（新函数/信号，不破坏现有签名），替掉 phosh!1563 的 4 文件 wrap 补丁。
   - **P4（顺手，低风险）**：把 !1563 里可独立合入的 phosh GTK3 侧准备（`margin`→`margin-*`、`hexpand/vexpand`、deprecated UI props 检查扩展等 guidog notes 明确建议拆分项）拆成小 MR；先查 main 现状再动手。

---

## 1. 依赖路线图与卡点表（2026-12-17 实时读数）

### 1.1 一张图（文字版）

```
phosh GTK4 迁移
├─[直接闸门] GNOME/gtk!10010 (Draft: GdkCustomSurface + GtkPlain + Wayland custom surface)
│   ├─ 依赖 GNOME/gtk!10387 (gtkmain split)              ✅ 2026-11-05 merged
│   ├─ 依赖 GNOME/gtk!9851 (Untangle GtkWindow/GtkRoot)  ⏳ draft 2026-09-18
│   ├─ 跟踪 issue GNOME/gtk#2132 (GTK4 and Wayland shells, 2019 开) open
│   └─ 前身 GNOME/gtk!4335 closed 2023-01-07
├─[主实现载体] phosh!1563 (Draft: Port to GTK 4, 246 files)
│   ├─ gtk4-layer-shell wrap(rev=main)+4 文件 patch（configure 回调 / size=0）  ⚠️ 未钉版本、改公开签名
│   ├─ gcr-3 → gcr-4 ✅(分支已改)  ├─ gnome-desktop-3.0 → gnome-desktop-4 ✅
│   ├─ libcall-ui v0.1.5 → v0.2.1 ✅ ├─ libhandy-1 → libadwaita-1 ✅
│   └─ ticket-box: evince-3.0 → papers-4.0 ✅(分支已改；#1373 关闭)  ⚠️ 需 libpapers-dev
├─[额外协议角色] phoc-layer-shell-effects (alpha/stacking) + layer configure 拖拽 margins
│   └─ 目前靠 phosh!1563 的 gtk4-layer-shell patch + 裸 wl_surface/configure listener；GTK 原生 custom surface 尚无对应接口
├─[非闸门] gmobile（无 GTK）；stevia OSK（独立项目，仍 GTK3+libhandy-1）
└─[跟踪] phosh#65「Investigate GTK4 switch」（open 2019-04-18，无 milestone，最后人类评论 2026-06-04）
```

### 1.2 卡点/依赖表

| # | 项 | 状态 @2026-12-17 | 最近活动（UTC） | 关键读数/证据 | 是否阻塞 phosh GTK4 |
|---|---|---|---|---|---|
| 1 | `GNOME/gtk!10010` Add GdkCustomSurface interface | **Draft/opened** | updated 2026-11-05T21:21:33Z；最后人类 comment 2026-08-04（wmww）；2026-12-05 仅系统 mention（stevia!336） | head `ca543bbe9e38`，`draft=true`，`detailed_merge_status=draft_status`，pipeline skipped；12 commits；`Closes: #2132`；`out/.../api/gtk_mr10010.json` | **是（直接前置）** |
| 2 | `GNOME/gtk!10387` gtkmain: Split out init/event code | **merged** | merged 2026-11-05T20:44:36Z | `gtk_mr10387.json`；!10010 2026-11-03 rebase 到它 | 前置已解除 |
| 3 | `GNOME/gtk!9851` Untangle GtkWindow and GtkRoot | Draft/opened | updated 2026-09-18T12:33:38Z | author matthiasc；description “start at moving GtkRoot functionality out of gtkwindow.c. Far from complete”；`gtk_mr9851.json` | **是（!10010 依赖的设计重构）** |
| 4 | `GNOME/gtk#2132` GTK4 and Wayland shells | open | updated 2026-07-02T10:08:52Z | opened 2019-09-05；讨论 GdkWaylandShellSurface/自定义 surface；`gtk_issue2132.json` | 跟踪 issue |
| 5 | `GNOME/gtk!4335` GdkWaylandCustomSurface (原型) | **closed**（未合入） | closed 2023-01-07；updated 2023-04-28 | ids1024 原型；matthiasc：gdksurface-wayland 拆分后需大改；`gtk_mr4335.json` | 已被 !10010 取代 |
| 6 | `World/Phosh/phosh!1563` Draft: Port to GTK 4 | **opened + draft + cannot_be_merged** | updated 2026-05-09T09:18:56Z | head `666e85bb3b19`；`has_conflicts=true`；246 文件；pipeline skipped（2026-01-09）；`phosh_mr1563.json`/`changes.json` | **是（主移植载体）** |
| 7 | `World/Phosh/phosh#65` Investigate GTK4 switch | open | 最后人类 comment 2026-06-04（guidog 指向 !10010） | opened 2019-04-18；无 milestone/label；2026-12-16 仅 #1373 mention | 跟踪 issue |
| 8 | phosh main 的 GTK 依赖 | **仍 GTK3** | main 最后提交 2026-12-15；v0.59.0 2026-11-15 | `meson.build:157 dependency('gtk+-3.0', version: '>=3.22')`；`:158 gtk+-wayland-3.0`；15 个分支里无 gtk4 分支 | 现状=GTK3 |
| 9 | phosh!1563 的 gtk4-layer-shell wrap | Draft 内 | wrap `revision=main depth=1`；补丁日期 2025-05-09 | `phosh1563__subprojects__gtk4-layer-shell.wrap`；`.../0001-tree-Add-configure-callback-and-remove-default-size.patch`（4 文件 +12/-4） | **是（layer-surface 方案依赖）** |
| 10 | `wmww/gtk4-layer-shell` 上游 | 活跃维护 | v1.3.0 2025-10-29；最后 push 2026-11-29 | 354 stars，5 open issues；头文件无 configure 回调（仅有 `gtk_layer_init_for_window`/`gtk_layer_get_zwlr_layer_surface_v1`）；`gtk4ls_header.h`、`gtk4ls_layer-surface.c` | 方案替代/兼容来源 |
| 11 | ticket-box：evince GTK3 → papers GTK4 | 分支已改，main 仍 evince | #1373 opened/closed 2026-12-16；guidog note 2968347 确认 !1563 已切 papers | main `plugins/ticket-box/meson.build` 仍 `evince-document-3.0`/`evince-view-3.0`；!1563 改 `papers-document-4.0`/`papers-view-4.0` + `debian/control` libevince-dev→libpapers-dev | 风险项（非主闸门，分支已解） |
| 12 | gcr / gnome-desktop / libcall-ui / libhandy | 分支已改 | — | main: `gcr-3>=3.7.5`、`gnome-desktop-3.0>=3.26`、libcall-ui wrap `v0.1.5`、`libhandy-1`；!1563: `gcr-4>=4.3.0`、`gnome-desktop-4>=4.0`、libcall-ui wrap `v0.2.1`、`libadwaita-1`（删 libhandy） | 否（!1563 已解） |
| 13 | phoc 私有协议层（`phoc-layer-shell-effects` alpha/stacked + drag margins） | 需 configure 回调 + 裸 layer_surface 访问 | — | phosh!1563 `src/layersurface.c` 仍用 `zphoc_alpha_layer_surface_v1` / `zphoc_stacked_layer_surface_v1`、`wl_surface_commit`、`wl_display_roundtrip`（map 内）；guidog note 2402867 解释需 configure 调 margins | **是（方案缺口）** |
| 14 | gmobile | 无 GTK | 最新提交 2026-11-30（与本议题无关） | `gmobile_meson.build` 只有 glib/gio/json-glib（`gtk_doc` 仅选项名） | 否 |
| 15 | stevia (phosh-osk-stevia) | 独立项目仍 GTK3 | 0.59.0；stevia!349 近期活跃修 popover 重绘 | `stevia_main_meson.build:116 gtk+-3.0>=3.22`、`:126 libhandy-1`；guidog note 2957996：“rendering … superfluous with GTK4” | 非 phosh 编译闸门（OSK 为独立进程/项目） |

---

## 2. 精读要点

### 2.1 `phosh!1563`（Draft: Port to GTK 4）

- 元数据：author `arun-mani-j`，opened 2024-10-30T09:09:33Z；`source_branch=gtk4`（fork project id 28485），target `main`；
  head `666e85bb3b19acf2b857f756dd68c614a84aea66`；`has_conflicts=true`，`detailed_merge_status=cannot_be_merged`；
  pipeline 975596 `skipped`（2026-01-09）；assignee `arun-mani-j`，无 reviewer/label/milestone。
- 改动面 246 文件（`changes.json`）：`src/` 全量、`plugins/` 12 个插件、`tests/` 30+、`tools/`、UI 文件、`meson.build`、`debian/control`；
  删 `src/gtk-list-models/*`（GTK4 已有 FilterListModel/SortListModel）。依赖替换见 §1.2 #11/#12。
- 关键阻塞（notes 原文/时间）：
  - 2025-03-19 arun：编译通过后运行 Phosh 大量 criticals，`Gdk-Message: Error 71 (Protocol error) dispatching to Wayland display`（guidog 让大家用 `WAYLAND_DEBUG=1`）。
  - 2025-05-27 arun（note 2453485）：“The major blocker is getting the layer-surfaces to work properly … home surface get the proper margin respecting height
    but immediately after it, XDG surface requests a new height that does not have margin”；解锁时崩溃，backtrace 在 Wayland 内部；GTK Layer Shell 改写了 GTK/Wayland 交互难定位。
  - 2025-07-03 arun（note 2488592）：“The biggest blocker in the porting work is the issues with layer surfaces crashing after stacking etc.
    We should look at possible ways to work with GTK team to get custom Wayland surface support in GTK 4.”
  - 2025-05-09 arun（note 2436144）：patch gtk4-layer-shell 后“Some progress”，fading-label 渐变 DEST_OUT 不生效、home exclusive zone 不生效。
  - 2026-05-05/08/09 guidog 仍逐条给 UI/build/suggestion 修复；2026-05-09 之后再无实质提交（2026-12-16 仅系统 mention 到 #1373）。
- layer-surface 实现（`phosh1563__src__layersurface.c`）：
  - `PhoshLayerSurface` 继承 `GTK_TYPE_WINDOW`，`map()` 中 `gtk_layer_get_zwlr_layer_surface_v1()` 拿裸指针 → 设置 layer/anchor/margin/kbd → `wl_surface_commit()` →
    **`wl_display_roundtrip()`**（注释：“Process all pending events, otherwise we end up sending ack configure to a not yet configured surface”）→ 再挂 `zphoc_layer_shell_effects_v1` 的 alpha/stacked 角色。
  - `configure` 走 gtk4-layer-shell 补丁新增的回调 `layer_surface_configure(w,h,data)`，只更新 configured_width/height；alpha/stack 设置时再 `wl_surface_commit()`。
  - 判读：这套“裸 Wayland + roundtrip + 直接 commit”与 GTK 内部状态/frame clock 交叠，正是 arun 所说崩溃/margin 竞态的温床；与 !10010 要解决的 GDK 内部 state machine 是同一问题。
- gtk4-layer-shell 补丁细节（`0001-tree-Add-configure-callback-and-remove-default-size.patch`）：
  - `gtk_layer_init_for_window(GtkWindow *window, void (*configure)(uint32_t w,uint32_t h,void *data), void *data)`——**改公开函数签名，破坏所有现有调用方**；
  - `layer-surface.c` 默认尺寸 200/200 → 0/0（允许 anchored 时 size=0 语意）；
  - `layer_surface_handle_configure()` 里直接 `self->configure(w, h, self->data);`（**无 NULL 检查**）；
  - 在 `layer_surface_configure_xdg_surface()` 锚定分支后又无条件 `size.width/height = self->last_layer_configured_size.*`（会覆盖前面按 anchored/preferred 计算的尺寸；对比 upstream main 已有 `get_preferred_size` 逻辑，补丁基于旧版本，rebase 需重写）；
  - wrap `revision=main` + `depth=1`，补丁打在移动目标上不可复现。

### 2.2 `GNOME/gtk!10010`（Draft: Add GdkCustomSurface interface）

- 元数据：author `guidog`，opened 2026-06-04T13:02:29Z，head `ca543bbe9e38705bed5f0444c8c10cac6b54eaa9`（source project 4196，branch `custom-surface`），
  draft=true，updated 2026-11-05T21:21:33Z（最后一次 rebase note 2921109 “Rebased on !10387”），pipeline skipped；`Closes: #2132`；
  12 commits，43 文件（新增 `gdk/gdkcustomsurface*`、`gdk/wayland/gdkcustomsurface-wayland.c`、`gtk/gtkplain.*`、`demos/custom-surface/*`、`tests/simple.c` 等）。
- 设计（head 源码实读）：
  - `GdkCustomSurface` 接口：public 仅 `gdk_custom_surface_present(surface, width, height)`（要求 width/height>0）与声明但**未实现**的 `gdk_custom_surface_update_size()`；
    `GdkCustomSurfaceInterface`（`.present`）私有；`GdkWaylandCustomSurface` 继承 `GdkWaylandSurface`，额外公开 `gdk_wayland_custom_surface_handle_configure(surface,w,h)` 给消费方手动回报 configure。
  - `GtkPlain`：`GTK_TYPE_WIDGET` 实现 `GtkRoot`+`GtkNative`，拥有一个 `GdkWaylandCustomSurface`、渲染器（`gsk_renderer_new_for_surface_full(surface, TRUE)`）、`child`；
    `gtk_plain_show()` → `realize` → `present` → `map`；`GtkPlainClass.compute_size` vfunc 让子类决定尺寸；`gdk_custom_surface_size_set_size` 由 `compute-size` signal 回填。
  - demo `CustomLayerSurface` 继承 `GtkPlain`（`G_DECLARE_DERIVABLE_TYPE`），在 `realize` 里 `gtk_native_get_surface()` 拿 wl_surface → 建 `zwlr_layer_surface_v1` → `wl_surface_commit()` →
    **`gdk_display_sync(display)`**（`custom-layer-surface.c:98`）→ 之后 `layer_surface_configure` 才 `ack_configure` + `gdk_wayland_custom_surface_handle_configure()`。
- 讨论要点（notes 原文）：
  - 2026-07-02 otte（2801474）：不要暴露私有 `GtkRootInterface`/`GtkNativeInterface`/`gtk_widget_render` 等，改为新增 toplevel 小部件 `GtkPlain`，GtkPlain 自己创建 `GdkCustomSurface`；
    与核心 GtkWindow 解耦；希望 UI 文件可用；demo 最好进 gtk-demo。
  - 2026-08-01 otte（2824957）：**不希望 `GtkPlain`/`GdkCustomSurface` 可子类化**（子类化会把 realize 等顺序假设固化），
    提议 final classes + `GdkCustomSurfaceImplementationInterface` + `gtk_plain_set_implementation()`（只能在 realize 前设置），并给出一段 API 草图。
  - 2026-08-02 guidog（2825957）：去掉多余 `gdk_display_sync` 后出现两个问题：
    ① 首次 measure 拿到 width=0（`Trying to measure CustomLayerSurface ... for width of 0, but it needs at least 122`）；
    ② 已经 commit buffer 但 surface 未 configure（`zwlr_layer_surface_v1#68: error 2: layer_surface has never been configured`），并贴出 WAYLAND_DEBUG 序列
    （attach/damage_buffer/commit 早于 configure）；“Both are avoided by calling sync here … moved that into realize”。
  - 2026-08-03 otte（2827486）：**“Having rendered a buffer before the surface is configured is something that must be impossible by design with our API.”**
    + 要求先有多消费方原型（2827493）。
  - 2026-08-04 wmww（2828384）：gtk4-layer-shell 已生产可用、维护负担低，**不打算重写**；2026-08-04 bugaevc 澄清期望别人在 GTK 新 API 上直接用而非移植 gtk4-layer-shell；wmww 2828500：会继续维护 gtk4-layer-shell。
  - 2026-11-03 guidog（2921109）：rebase 到 !10387；此后无人类评论。
- 本轮源码审计发现的**具体问题**（head `ca543bbe`，可复查命令见 §6）：
  1. **API 未按 otte 设计改**：`GtkPlain` 仍可子类化（`gtk/gtkplain.h:31` `G_DECLARE_DERIVABLE_TYPE`），`GtkPlainClass` 仍暴露 `compute_size` vfunc；demo 仍继承并覆写 `realize/unrealize`。
     otte 的核心反对意见（顺序假设固化）未落地。
  2. **两个公开符号缺实现**：`gtk_plain_new`（`gtk/gtkplain.h:51`）与 `gdk_custom_surface_update_size`（`gdk/gdkcustomsurface.h:37`）在全部 43 文件 diff 中只出现在头文件，
     无定义/无调用 → 任何使用者按公开头文件链接会 undefined reference。
  3. **时序状态机缺位**：`gdk_wayland_custom_surface_present()` 设 `impl->mapped=TRUE` 并 `gdk_surface_set_is_mapped()`（`gdkcustomsurface-wayland.c:130-146`），
     不区分“已提交初始请求/等首次 configure/已 configure”；`gdk_wayland_custom_surface_compute_size()` 直接拿 `next_layout.configured_width/height`（初始 0，`:67-92`）去发 signal 与 `gdk_wayland_surface_update_size`。
     唯一挡住早 commit/width=0 的是 demo 的 `gdk_display_sync`（阻塞 roundtrip）。
  4. **版本宏不一致**：`GdkCustomSurface`/`GtkPlain` 接口用 `GDK_AVAILABLE_IN_ALL`，方法用 `GDK_AVAILABLE_IN_4_24`；`GdkCustomSurfaceSize` 用 `GDK_AVAILABLE_IN_4_22` 且注释 `TODO 4_24 or later`。
  5. `gdk_wayland_custom_surface_handle_configure()` 只是更新 `configured_width/height` 并 `gdk_surface_request_layout`，没有 ack_configure；ack 由消费方（demo）自己在 listener 里调；
     **ack 属于协议语义，不该由 UI 层裸接 listener 记着做**——这恰好是 otte 说“configure handling needs to be done in the interface in cooperation with GdkCustomSurface”的落点。

### 2.3 `gtk!10387` / `#2132` / `!4335` / `!9851`

- `!10387`「gtkmain: Split out initialization and event code」：matthiasc/guidog 系列，2 commits（a7805aef/cd1ed7f6），**merged 2026-11-05T20:44:36Z**；
  为 `GtkRoot` 拆分铺路（!9851 → !10387 → !10010 链）。
- `#2132`「GTK4 and Wayland shells」：2019-09-05 guidog 开；历史讨论提出 `GdkWaylandShellSurface` 可被第三方实现、gtk4-layer-shell 出现；2026-07-02 后无新评论；!10010 正文 `Closes: #2132`。
- `!4335`：ids1024 2022-01-04 开、2023-01-07 closed（matthiasc：“gdksurface-wayland.c 已拆分，需大幅重做”）；!10010 自述因它停滞而作 RFC。
- `!9851`：matthiasc，draft 自 2026-09-18，“Far from complete”，是 !10010 上下文依赖之一；!10010 基于其拆分后的 GtkRoot 代码。**未合入 → !10010 即使设计通过也需等它**。

### 2.4 `gtk4-layer-shell` 上游与 phoc 私有协议兼容性（事实）

- 上游 `wmww/gtk4-layer-shell`：v1.3.0（2025-10-29）、v1.2.0（2025-08-12）；最后 commit 2026-11-29（merge #133）；open issues 5 个（均非本议题致命：
  session lock reuse、Sway tests、revealer reserve size、lock screen popups、zink focus）。
- 上游 `src/layer-surface.c` 已有明确的**首 configure 门控**：`layer_surface_configure_xdg_surface()` 开头
  `if (!self->has_initial_layer_shell_configure) return;`（注释：layer shell surface has not been configured yet and attaching a buffer to an unconfigured surface is a protocol error）；
  `layer_surface_handle_configure()` 置 `has_initial_layer_shell_configure = true`；`configure_acked` 才发 `zwlr_layer_surface_v1_ack_configure`。→ **协议 ordering 上游库自己已处理对**。
- 但 phosh 需要的能力超出 gtk4-layer-shell 当前公开 API：
  1. 听 **每次** layer-shell configure（拖拽 margins/尺寸需要；guidog note 2402867：不能只看 GTK map/realize，因为 configure 会多次发）；
  2. anchored 时传 `set_size(0, ...)` 让 compositor 决定宽/高（上游默认把 <=0 替换为 200，`layer-surface.c` 里原有 200 默认，phosh 补丁改成 0）；
  3. 拿到 `zwlr_layer_surface_v1*`（已有 `gtk_layer_get_zwlr_layer_surface_v1()`）后挂 `zphoc_alpha_layer_surface_v1`/`zphoc_stacked_layer_surface_v1`（phoc 私有协议），并在 configure 后更新拖拽 margins。
- 判读：**GTK 原生 custom surface 方案（!10010）必须把这些“多次 configure + 尺寸由 compositor 决定 + 附加角色”作为一类消费者需求纳入设计**，否则 phosh 即使迁到 GTK4 仍要靠 wrap 补丁。

---

## 3. 我们在 y700-elden 条件下能做什么 / 不能做什么

条件：主机 x86_64（GTK4 4.22.4、sway 1.11、wayland 1.24、wlroots 1.24 已装）、arm64 chroot（`/opt/elden/arm64-sid` 等）、本地有 phosh/phoc 树与构建脚本、
设备 TB322FC 当前跑 GTK3 phosh 栈（设备侧操作需用户设备窗）；已有 phosh!1563 与 !10010 的只读源码/API 快照（本报告 `out/`）。

| 事项 | 可行性 | 成本/风险 | 本轮状态 | 说明 |
|---|---|---|---|---|
| `gtk!10010` API/源码审计 + 评论 | ✅ 高 | 低（纯读/写草稿） | **已做**（§2.2 发现 5 点） | 不需编 GTK；用 API 快照+行号即可；外发需按 upstream-pr-etiquette 自检 |
| Wayland layer-shell 协议 ordering 最小复现 | ✅ 高 | 低（主机 sway headless） | **已做**（§5 探针，实测 error 2） | 直接印证 guidog note 2825957 中的报错与 otte 的设计要求 |
| 在主机/chroot 编 `gtk!10010` 跑 demo + counter 实验（去掉 sync 看 width=0/早 commit） | ⚠️ 中 | 中高：需完整构建 GTK 主树（数百文件/依赖），且分支基于 2026-11 的 GTK main（目标 4.24/4.25，主机是 4.22.4） | **未做** | 若上游要求“多个消费方原型”证据，值得排一个带槽位的构建 lane；先算 `slots brief` |
| 本地复现 `width=0`（GTK 内测量会） | ⚠️ 中 | 中 | **未做**（源码已定性） | 需先建出可运行的 `GtkPlain`；当前仅源码链+guidog 报错原文 |
| 重放/重建 `phosh!1563`（arm64 chroot） | ⚠️ 中 | 高：246 文件、与 main 冲突 7 个月、需 GTK4+libadwaita+papers+libcall-ui v0.2.1 等依赖、无 CI | **未做** | 不建议接手整支；可拆小件（P4） |
| 做 phosh layer-surface 最小需求原型（gtk4-layer-shell + phoc/sway + 私有协议） | ✅ 可行 | 中（1–2 天） | **未做** | 主机有 GTK4+sway，可先验证基本能力；phoc 私有协议需 phoc/stub 协议端 |
| 向 `gtk4-layer-shell` 提小 MR（configure 回调/0 尺寸，向后兼容） | ✅ 可行 | 中低（需写补丁+测） | **未做** | 可替代 phosh!1563 的破坏性 wrap patch；先在本地用 sway headless 跑其测试 |
| 设备 TB322FC 上 GTK4 phosh 探针 | ❌ 当前不做 | 高：需设备窗、装 GTK4 栈可能破坏在役 GTK3 phosh、回滚成本高 | **未做** | 属人工门；且上游 API 未落地，设备探针早于依赖成熟 |
| 接 phoc !838 / 旋转动画线 | ❌ 不在本任务 | — | 仅记录：!838 updated 2026-12-17T04:20:45Z，opened/draft/has_conflicts=false，API notes 现查 0 条 | 不碰现有 T136 分支 |
| 长期维护 GTK4 移植分支 | ❌ 不适合 | 极高（跨年 rebase 246 文件、需持续跟 GTK 上游 API 变化） | — | 适合 phosh 维护者/原作者，不适合我们作为主投入 |

---

## 4. 最值得做的上游贡献提案（按性价比排序）

### P1 — `GNOME/gtk!10010` 评审证据包（纯分析，低风险，本轮即可交付评论草稿）

- **问题**：!10010 head 未实现 otte 的 final-class/implementation-interface 设计，且存在两个只声明未实现的公开符号、版本宏不一致；
  ordering 只靠 demo 的 `gdk_display_sync` 掩盖（作者已承认）。
- **证据**：
  - `gtk/gtkplain.h:31` 仍是 `G_DECLARE_DERIVABLE_TYPE`，`gtk/gtkplain.c` / demo 继承覆写 `realize`；对照 otte note 2824957（final + `GdkCustomSurfaceImplementationInterface`）。
  - `gtk_plain_new` / `gdk_custom_surface_update_size` 缺实现（`changes.json` 全量 grep 仅命中头文件）。
  - 本地协议探针实证 error 2（§5）。
  - 建议 design：GdkCustomSurface 内部维护 `has_initial_configure`；`present()`/`compute-size`/render 在首 configure 前不置 mapped、不发尺寸/不提交 buffer；
    由 GDK 负责 `ack_configure`（消费方只收 `configured` 事件/信号，不裸接 listener）；`GtkPlain` 改 final + `GtkPlain::implementation`（按 otte 草图）。
  - 顺手提 `width=0` 语义：anchored 时请求宽/高为 0 是 layer-shell 合法语义，接口宜用“未设置”标记（-1 或 flag）与“configured 0”区分，不要用 0 兼作未 configure 哨兵；
    `compute_size` 在首 configure 前应返回请求值/推迟，不要调用 `gdk_wayland_surface_update_size(0, ...)`。
- **改动面/测试**：仅评论/评审建议（可附小段 diff 建议）；无需我们改代码。若上游接受，后续可提供“按修改后 API 的 phosh layer-surface 原型”作 multi-consumer 证据（P2）。
- **预期评审阻力**：低（全是 upstream 维护者自己已提的要求 + 可复现事实）；需避免显得指责作者，按 upstream-pr-etiquette 写人话、聚焦事实。
- **工作量**：评论草稿 1–2 小时；先发前自检（`upstream-pr-etiquette`、AI 辅助披露）。
- **先决条件**：按项目默认外发规则允许，但发前再确认 head 未变（`GTK!10010` updated_at 仍 2026-11-05）。

### P2 — phosh layer-surface 最小需求原型（本地，1–2 天；喂给 !10010 “多消费方”要求）

- **问题**：otte note 2827493 要求合并前先有多个消费方原型；目前唯一 demo 是 !10010 自带的 1100 行 `custom-layer-surface.c`，且只有它一个消费方。
- **做法**：在 `out/phosh-gtk4-route-20261217/probes/` 写一个 ~200 行 C 程序（host GTK4 + sway headless；或现有 `gtk4-layer-shell` wrap 本地源码）：
  1. 锚定 left+right/上表面的 `size=0` 场景 → 记录首次 configure 前 measure 是否 0、GTK 警告文本；
  2. 监听多次 configure 并更新 drag margin（模拟 phosh PhoshLayerSurface 需求）；
  3. 挂 phoc-layer-shell-effects alpha/stacked（可用本地协议 XML 在 phoc nested 下测，或先做 stub）；
  4. 对照“有/无 `gdk_display_sync`”两种时序，复现 width=0/早 commit 并附 WAYLAND_DEBUG 片段。
- **改动面/测试**：`probes/` 目录 + README + 运行脚本；判据 = 可重复输出上述告警/协议错误与修复后通过。
- **预期评审阻力**：低（作为证据提交到 !10010/#65）；注意只交事实，不承诺 phosh 全量移植。
- **工作量**：1–2 天（先查主机 GTK4 4.22 与 !1563 目标 GTK4≥4.15 的 API 差异；若需要 !10010 API 本身，得先建 GTK 分支——见 §3 未做项）。
- **先决条件**：确认外发前完成；无需设备。

### P3 — `gtk4-layer-shell` 向后兼容 configure 回调 API（小上游 MR，中低风险）

- **问题**：phosh!1563 为拿 configure 事件不得不 patch `gtk_layer_init_for_window()` 签名（**破坏公开 API**）、改默认尺寸 200→0、无 NULL 检查，并把打到 `revision=main` 的补丁塞进 wrap；上游 gtk4-layer-shell 无此 API。
- **改动面/测试**：新增（不改旧签名）例如 `void gtk_layer_set_configure_callback(GtkWindow*, GtkLayerShellConfigureFunc cb, gpointer data)` 或 `GtkLayerShell::configure` 信号，
  在 `layer_surface_handle_configure()` 里发出；另加可选 `gtk_layer_set_default_size()`/允许 0 尺寸的显式开关（保持旧默认 200 兼容）。
  测试：在现有 test suite 加一项 + 本机 sway headless 运行（我们已有 `probes/wl-layer-order` 的 sway headless 启动脚本可复用）。
- **预期评审阻力**：低–中：wmww note 2828384/2828500 表示会继续维护、可按需支持其他 proto；需先读其 CONTRIBUTING/测试方式并保持 API 风格一致。注意 !10010 的长期方向可能让此库退休，但 phosh 近期仍需要。
- **工作量**：半天–1 天；可直接作为 phosh!1563 wrap 补丁的替代上游件。
- **先决条件**：本地 clone gtk4-layer-shell（网络/代理）+ GTK4 dev 已具备。

### P4 — phosh GTK3 侧可拆分的 GTK4 准备（顺手低风险小 MR）

- **问题**：guidog 在 !1563 notes 中多次建议拆分低噪声改动（2025-04-24 note 2421092：`margin`→`margin-{top,bottom,start-end}` 先转发 + 扩展 `tools/check-deprecated-ui-props`；
  2025-05-06 note 2431894：`hexpand`/`vexpand` switch 单独 MR）。main 目前仍有 20+ 处 `hexpand`（`search?scope=blobs&search=hexpand&ref=main`，2026-12-17），
  且 `tools/check-deprecated-ui-props` 存在（main `tools/` 列表确认；内容本轮未取到）。
- **做法**：先核实 main 现状与检查脚本覆盖，再拆 1 个最小 prep MR（例如扩展检查器拦截 `margin` 旧属性，或先做 `margin-*` 值迁移），不触碰 GTK4 依赖。
- **预期评审阻力**：低（维护者已点名要拆）；但价值低于 P1–P3，且需在 main 上跑 phosh 测试/维护分支。可选，时间不够可只做 P1。

---

## 5. `width=0` / pre-configure commit 问题的分析结论（已证实/未证实/需要什么）

### 5.1 已证实（直接证据 + 本地实测）

1. **协议层**：`wlr-layer-shell-unstable-v1` 规定 `set_size` 双缓冲、首 configure 前不能 attach 新 buffer；
   wlroots 的报错为 `zwlr_layer_surface_v1: error 2: layer_surface has never been configured`（guidog note 2825957 的 WAYLAND_DEBUG 行与本地实测一致）。
2. **本地实测**（主机 `sway 1.11` headless + `probe`，源码/命令/输出见 `out/phosh-gtk4-route-20261217/probes/wl-layer-order/`）：
   - `early` 模式（空 commit 后、首 configure 前 attach+commit 64×64 buffer）→ `zwlr_layer_surface_v1#7: error 2: layer_surface has never been configured`，`wl_display_dispatch` 返回 Protocol error；
   - `proper` 模式（空 commit → dispatch 收到 `configure serial=3 800x200` → ack → 再 attach+commit buffer）→ 无协议错误（后续收到第二个 configure）。
3. **gtk!10010 head 的时序缺口（源码级）**：
   - `gdk_wayland_custom_surface_present()` 无条件置 `impl->mapped=TRUE` + `gdk_surface_set_is_mapped(TRUE)`，不等 configure；
   - `GtkPlain::show` → `realize`（建 surface+renderer）→ `present` → `map` 的链条在无 `display_sync` 时可在首 configure 前触发 layout/render/commit；
   - 首次 `compute_size` 用 `next_layout.configured_width/height`（初值 0），而 `GdkCustomSurfaceSize`/`compute_size` 接口没有“尚未 configure”的显式状态，
     于是 `CustomLayerSurface::compute_size` 回退到请求值（anchored 时正是 0）→ 首次测量 width=0；`gdk_custom_surface_present()` 又要求 width/height>0；
   - 唯一屏障是 demo 的 `gdk_display_sync()`（阻塞等待 configure），与 guidog note 2825957 自述完全一致。
4. **上游 gtk4-layer-shell 的对照实现**：它有 `has_initial_layer_shell_configure` 门控（`src/layer-surface.c:58-61`），证明“在库内部处理首 configure 前不提交”是可实现的设计。

### 5.2 未证实 / 需实验

1. **未在本地编译 GTK !10010 实跑 `custom-surface` demo**：因此“去掉 `gdk_display_sync` 后首次测量 width=0”的具体 GTK 日志与 `gtk_plain_present` 的精确分支（`_gtk_widget_get_alloc_needed` 走 `ensure_allocate` 跳过 `move_resize`）目前是**源码推断 + 作者 note 引文**，未本地重放；
   需要的实验 = 构建 GTK !10010 分支，demos 加 `--no-sync` 开关，`WAYLAND_DEBUG=1` 记录；成本见 §3 未做项。
2. **phosh!1563 层 surface 崩溃的具体 backtrace/组件归属未证实**：arun notes 只给“Wayland internal functions / after stacking crashes”，无完整栈；
   与 `gdk_display_sync`/GTK 内部状态/gtk4-layer-shell 补丁哪一处耦合未定；需要 phosh!1563 可运行栈 + WAYLAND_DEBUG/coredump 复现。
3. **phoc-layer-shell-effects 在 GTK4 下最干净接入方式未定**：是扩展 `gtk4-layer-shell` 回调接口，还是等 GTK 原生 custom surface 后内置；属设计讨论（P2/P3 可提供原型证据）。
4. **`gdk_custom_surface_update_size()`/`gtk_plain_new()` 是否作者下一个版本已本地补上**：当前 head（2026-11-05）确实无实现；若作者后续更新可能变化，评论前需重查 head。

---

## 6. 可回查路径与读数

### 6.1 本轮本地产出

- 报告：`reports/phosh-gtk4-migration-route-20261217.md`（本文件）
- API 快照（全部为 2026-12-17 04:38–04:55 UTC 实时拉取，未打印 token）：
  `out/phosh-gtk4-route-20261217/api/`
  - phosh：`phosh_project.json`、`phosh_mr1563.json`/`_notes.json`/`_notes_p2.json`/`_changes.json`/`_commits.json`、`phosh_issue65.json`/`_notes.json`、`phosh_issue1373.json`、`phosh_releases.json`、`phosh_branches.json`、`phosh_mr1563` 各关键文件原文 `phosh1563__*`
  - gtk：`gtk_mr10010.json`/`_notes.json`/`_changes.json`/`_commits.json`、`gtk_mr10387.json`/`_notes.json`、`gtk_mr9851.json`/`_notes.json`、`gtk_mr10314.json`、`gtk_issue2132.json`/`_notes.json`、`gtk_mr4335.json`/`_notes.json`、!10010 head 原文 `gtk10010__*`
  - 其他：`stevia_mr336.json`/`_notes.json`、`gmobile_meson.build`、`stevia_main_meson.build`、`phosh_main_libcall-ui.wrap`、`phosh_main_ticketbox_meson.build`、`gtk4ls_header.h`、`gtk4ls_layer-surface.c`、`phoc_mr838.json`
- 最小协议探针（可重跑）：
  `out/phosh-gtk4-route-20261217/probes/wl-layer-order/`
  - `probe.c`（~110 行，两种模式 early/proper）、`wlr-layer-shell-unstable-v1.xml`（取自本地 phoc clean main 协议目录）、
    生成/编译：`wayland-scanner client-header ...; wayland-scanner private-code ...; wayland-scanner private-code /usr/share/wayland-protocols/stable/xdg-shell/xdg-shell.xml xdg-shell-protocol.c; cc -o probe probe.c wlr-layer-shell-protocol.c xdg-shell-protocol.c $(pkg-config --cflags --libs wayland-client) -I.`
  - 运行方式（headless sway）：`XDG_RUNTIME_DIR=$(mktemp -d) WLR_BACKENDS=headless WLR_RENDERER=pixman WLR_LIBINPUT_NO_DEVICES=1 sway -c sway.conf &` → `WAYLAND_DISPLAY=wayland-1 ./probe early|proper`
  - 实测输出（2026-12-17，主机 sway 1.11 / wayland 1.24）：
    ```
    == early
    [probe] mode=early: initial no-buffer commit sent
    [probe] attached+committed buffer before configure
    zwlr_layer_surface_v1#7: error 2: layer_surface has never been configured
    [probe] dispatch failed (protocol error path expected): Protocol error
    exit=10
    == proper
    [probe] mode=proper: initial no-buffer commit sent
    [probe] configure serial=3 800x200
    [probe] ack'd configure then committed buffer
    [probe] OK: no protocol error (configured=1)
    exit=0
    ```
- 源码审计可复跑命令（示例）：
  - 符号缺实现：`python3 -c "import json;ch=json.load(open('out/.../api/gtk_mr10010_changes.json'));print([[c['new_path'] for c in ch['changes'] if s in (c['diff'] or '')] for s in ['gtk_plain_new','gdk_custom_surface_update_size']])"`
    → 只命中 `gtk/gtkplain.h` 与 `gdk/gdkcustomsurface.h`
  - `gdk_display_sync` 依赖：`grep -n gdk_display_sync out/.../api/gtk10010__demos__custom-surface__custom-layer-surface.c` → L98
  - 可子类化：`grep -n G_DECLARE_DERIVABLE_TYPE out/.../api/gtk10010__gtk__gtkplain.h` → L31
  - 缺首 configure 门控：`grep -n "mapped = TRUE\|maybe_notify_mapped" out/.../api/gtk10010__gdk__wayland__gdkcustomsurface-wayland.c` → L137/144

### 6.2 主要上游链接

- phosh!1563：https://gitlab.gnome.org/World/Phosh/phosh/-/merge_requests/1563
- phosh#65：https://gitlab.gnome.org/World/Phosh/phosh/-/work_items/65
- phosh#1373：https://gitlab.gnome.org/World/Phosh/phosh/-/work_items/1373
- GNOME/gtk!10010：https://gitlab.gnome.org/GNOME/gtk/-/merge_requests/10010
- GNOME/gtk!10387：https://gitlab.gnome.org/GNOME/gtk/-/merge_requests/10387（merged 2026-11-05）
- GNOME/gtk!9851：https://gitlab.gnome.org/GNOME/gtk/-/merge_requests/9851
- GNOME/gtk#2132：https://gitlab.gnome.org/GNOME/gtk/-/work_items/2132
- GNOME/gtk!4335：https://gitlab.gnome.org/GNOME/gtk/-/merge_requests/4335
- gtk4-layer-shell：https://github.com/wmww/gtk4-layer-shell（v1.3.0 2025-10-29；最后 push 2026-11-29）
- phoc!838（仅记录）：https://gitlab.gnome.org/World/Phosh/phoc/-/merge_requests/838（2026-12-17T04:20:45Z updated，opened/draft，API notes 本轮查到 0 条）
- 本地只读参考：`/tmp/phoc-upstream-clean-20261217/protocols/`（wlr-layer-shell / phoc-layer-shell-effects XML）
- 上一份调研：`reports/t136-gtk3-gtk4-buffer-latency-20261217.md`

---

## 7. 未证实 / 查询失败 / 缺失项（诚实记录）

1. **未编译 GTK !10010**：`width=0` 首次测量与 pre-configure commit 的本地 GTK 实跑未做（仅源码＋作者 note＋协议层实测）；目标分支基于 GTK main（4.24/4.25 开发期），主机只有 GTK 4.22.4。需实验 = 建分支并在 sway/phoc 跑 demo（带/不带 `gdk_display_sync`）。
2. **未运行 phosh!1563**：`has_conflicts=true` 且分支停在 2026-05-09；本轮未尝试 rebase/编译（依赖多、成本高）；其 layer-surface 崩溃无完整 backtrace，原因（GTK 内部/GDK/gtk4-layer-shell 补丁）**未定位**。
3. **`gtk!10010` 的 `update_size`/`gtk_plain_new` 缺失**依据的是 GitLab `changes` 全量 diff（43 文件）；若作者把定义放在某个未被 changes 接口返回的路径（不可能，因为接口是分页全量？）或后续更新，需以最新 head 复核。
4. **`tools/check-deprecated-ui-props` 当前内容未取到**（本轮 raw 拉取重试失败/未落盘），P4 的现状核实需重查；main 的 `hexpand` 搜索结果 20 条只作存在性证据。
5. **phoc!838 本轮 API notes 为 0 条**（只记录，不作主任务）；未检查其 pipeline 详情。
6. **`gtk4-layer-shell` 对 `phoc-layer-shell-effects` 支持现状**：上游 issue/README 未见直接讨论；判断基于源码与 wmww notes（未逐一枚举 5 个 open issue 的全部评论）。
7. **GMOME GitLab API 查询**：本轮全部目标请求成功（35+ 项），无失败；网络代理 `127.0.0.1:7890` 稳定，均在 `timeout -k 5` 内完成。
8. **设备态/真机**：未触碰设备；无 TB322FC GTK4 迁移时延/崩溃数据（本轮不涉及设备）。
   > 注：第 8 条已被 §8 的后续轮（GTK !10010 重基+编译+真机上机实测）取代；§7 保留为首次调研时的历史记录。

---

## 8. 后续轮（2026-12-17 下午）：GTK !10010 重基 + 编译 + TB322FC 真机实测

> 用户在首份报告后追加授权：「可以继续往下探查。允许编译，上机则需要遵照设备锁。我们至少完成一轮重基+编译+上机实测才考虑外发」。
> 本轮完成：**GTK !10010 重基到当前 main → 主机 + aarch64 交叉编译 → 设备 TB322FC（device-lock 持有、仅写 /tmp）实测**。该轮结束时 push/外发均留待后续；按用户授权外发读数见 §8.4 第 3 条。

### 8.1 重基（结果：成功，1 个冲突）

- 源：`https://gitlab.gnome.org/GNOME/gtk.git`；scratch 树 `/home/xuqianhui/src/gtk10010`（fetch `main` + `refs/merge-requests/10010/head`）。
- MR head `ca543bbe9e38`（2026-11-05，12 commits）rebase 到当前 `main` `b1bd0fe6`（4.25.2，442 commits 之后）。
- 冲突只有最后 1 个 commit（`gtknative: Export gtk_widget_render`）的 `gtk/gtknative.c`：main 已把 `surface_render_cb` 正文更新（`g_clear_pointer`/profiler 结尾），
  按 main 新正文保留导出 `gtk_widget_render()` + 包装 `surface_render_cb()` 解冲突；rebase 后 head `856140ec`（含本地测试提交：demo 加 `CUSTOM_SURFACE_NO_SYNC` / `CUSTOM_SURFACE_WIDTH` 环境开关；非上游改动）。

### 8.2 编译（结果：x86_64 主机 + aarch64 交叉都 PASS）

- 主机 x86_64：`build-host` 3602 目标编译成功；缺 pango≥1.59 由 meson wrap 的 pango 1.59.1 + fontconfig 2.19 + glib subproject 解决
  （本地适配：`subprojects/fontconfig/meson.build` `meson_version` 1.11→1.10，因宿主 meson 1.10.1）。
- aarch64 交叉（sysroot `/opt/elden/arm64-sid`，与设备 Debian sid arm64 版本匹配）：先交叉构建 fontconfig 2.19.0 + pango 1.59.1 安装到 sysroot 内
  `/opt/elden/arm64-sid/tmp/gtk10010-prefix`（设备为 pango 1.58.2/fontconfig 2.17，故 pango 由我们的 bundle 提供），再交叉构建 GTK `build-arm64` 1752 目标全绿；
  `demos/custom-surface/gtk4-custom-surface`（sha256 `017aede1…`）、`libgtk-4.so.1.2502.0`（sha256 `23fb2b80…`）。
- 产物/配方：`out/phosh-gtk4-route-20261217/gtk10010-build/README.md`、`out/phosh-gtk4-route-20261217/device-test/bundle/`。

### 8.3 真机上机实测（TB322FC / 现役 phoc+phosh，device-lock 持有；只写 `/tmp/gtk10010-bundle*`，已清理）

设备状态：Linux 7.4.0-rc6-debug-vk189，session user uid 1001，`WAYLAND_DISPLAY=wayland-0`，`zwlr_layer_shell_v1` 全局存在；
运行方式 `setpriv --reuid=1001 ... LD_LIBRARY_PATH=bundle/lib GSK_RENDERER=cairo`，日志在 `out/phosh-gtk4-route-20261217/device-test/device-logs/`：

| case | 条件 | 实测结果（真机 phoc） | 日志 |
|---|---|---|---|
| case1 | 默认（含 `gdk_display_sync`） | **成功映射**：`configure(32, 634, 200)` → `ack_configure(32)` → attach+commit（无协议错误）；保持运行至 timeout（rc=124）。截图拍到锁屏（demo 在 TOP 层，被 overlay 锁屏遮住，符合层级） | `case1-wayland.log`（30 KB） |
| case2 | `NO_SYNC=1`，默认 width=0（anchored） | **复现 width=0**：`Gtk-WARNING: Trying to measure CustomLayerSurface ... for width of 0, but it needs at least 110`；`Gtk-CRITICAL: Allocation width too small. Tried to allocate 0x200`；随后 `Gdk-CRITICAL gdkshm.c:130 mmap... 无效的参数` → `Gdk-ERROR: Unable to create shared memory pool`（Aborted，rc=134） | `case2-nosync-w0.log` |
| case3 | `NO_SYNC=1`，`WIDTH=400` | **复现 pre-configure commit**：`set_size(400,200)` 后未等 configure 就 attach+damage+commit → phoc 回 `wl_display#1.error(zwlr_layer_surface_v1#52, 2, "layer_surface has never been configured")`；Gdk-DEBUG 同句 → `Gdk-Message: Error 71 (协议错误)`（rc=1） | `case3-wayland.log`（28 KB） |

- 设备安全态：测试后 `/tmp/gtk10010-bundle*` 已删；`phosh`/`phoc` 各 1 个进程仍在；`gtk4-custom-surface` 残留 0；device-lock 已释放；`device-ctl who` 在线 Linux。
- 附录：主机 sway headless 上同样复现 case2/case3（`out/phosh-gtk4-route-20261217/probes/wl-layer-order/`）；原生协议层探针 `early`→error 2 / `proper`→OK 早已实测。

### 8.4 本轮对上游结论的更新

1. §2.2 的 5 点源码发现（可子类化、`gtk_plain_new`/`gdk_custom_surface_update_size` 缺实现、版本宏、首 configure 门控缺失）在重基到 4.25.2 后**仍成立**（head `fe330a18`/`856140ec`）。
2. **width=0 与 pre-configure commit 两个问题已在真机 phoc 上复现并拿到原始协议 trace**；`gdk_display_sync()` 仍是唯一遮挡（去 sync 即触发）。这给了 P1 评论/设计讨论充分证据。
3. 评论草稿已按用户授权发送（**已发送、未 push 分支**）：`GNOME/gtk!10010` note **2968855**（2026-12-17T07:45:41Z，作者 xuqianhui1001，含 AI 辅助披露）；
   正文 = `out/phosh-gtk4-route-20261217/DRAFT-gtk10010-comment.md`，发送记录 = `out/phosh-gtk4-route-20261217/SENT.md`；
   链接 https://gitlab.gnome.org/GNOME/gtk/-/merge_requests/10010#note_2968855。
4. 仍未做/待办：phosh!1563 本身的重基编译与上机（依赖 gcr-4/gnome-desktop-4/papers/gtk4-layer-shell 等，本轮未动；若要继续可另开 lane）；GTK !10010 若上游要求多消费方原型，可用本轮设备实测 + P2 原型补齐。
