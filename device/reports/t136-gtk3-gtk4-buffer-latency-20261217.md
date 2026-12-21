# T136 · phosh!1986 精读、GTK3 错尺寸 buffer 机制与上游 GTK4 现况（2026-12-17）

> 只读调研；未改设备、未改上游代码、未发任何消息。
> 数据来源：GitLab GNOME API（`World/Phosh/phosh`、`World/Phosh/phoc`、`GNOME/gtk`）实时读数 +
> 本地只读源码（phosh base `de233fe94b9`/main、wlroots 0.20.x、phoc clean main `51808950fc`、GTK3 `gtk-3-24`）。
> 事实（API/源码原文）与推断分开标注；未取得或未证实项集中在 §6。

## 一页结论（数字 / 结论先行）

1. **phosh!1986 = 已关闭未合入的 1 行试验，不是可复用的上游修复**。`state=closed`、`merged_at=null`、
   `closed_by=guidog`、`closed_at=2026-11-05T10:12:49.355Z`；唯一 diff 是在 `src/shell.c`
   `on_primary_monitor_configured()` 的 `phosh_layer_surface_set_size(..., -1, height);` 之后加
   `phosh_layer_surface_wl_surface_commit (PHOSH_LAYER_SURFACE (priv->top_panel));`。
2. **关闭原因（guidog 原文）**：立即 commit 可能提交**尺寸错误的 buffer**（GTK3 原本因此改用 `gtk_queue_draw()`）；
   作者按建议改 `gtk_widget_queue_draw (GTK_WIDGET (priv->top_panel))` 后**“没有改善”**；guidog 关闭时补一句
   **“since we don't want to crash the shell”**，并把这件事推到 GTK4 迁移（“With GTK4 we have more options”）。
3. **实测数字（仅来自 !1986 描述）**：Moto G10、Phosh 0.57.0、每个构建 12 次旋转——
   **中位数 1.510 s → 1.235 s**，方差变小、稳定在 ~1.2 s（原先会抖动并 spike 到 2 s）；
   但**黑屏等待仍约 1.2 s**。说明改 commit 时机只削掉 ~0.27 s，大头在 GTK3 的 configure→resize→draw→commit 往返，短期不可消除。
4. **上游 GTK4 迁移截至 2026-12-17 仍未落地**：phosh main 仍依赖 `gtk+-3.0 >= 3.22`（`meson.build:157`）；
   GTK4 移植只有 **Draft MR `phosh!1563`「Draft: Port to GTK 4」**（opened 2024-10-30，`updated_at=2026-05-09`，
   **`has_conflicts=true`**，仍是 draft）；跟踪 issue **`phosh#65`「Investigate GTK4 switch」** opened 2019-04-18，
   无 milestone/label，最近人类更新 2026-06-04 指向 **Draft `GNOME/gtk!10010`「Add GdkCustomSurface interface」**
   （guidog，2026-06-04 开，2026-11-03 rebase 到 !10387，API 设计仍在讨论、未合入）。
   上游仓库**没有 GTK4 分支**（分支列表仅 main/master 与历史 release 分支）；最新 release **phosh v0.59.0（2026-11-15）**。
5. **phosh main 目前没有 !1986 的替代修复**：直接读 main 的 `src/shell.c`，`on_primary_monitor_configured()`
   仍只有 `phosh_layer_surface_set_size(..., -1, height);`，无 commit/queue_draw；API `search?scope=blobs&search=gtk_queue_draw&ref=main` 返回 `[]`。
6. **对 phoc 动画的含义**：上游 0.59 phoc 在 MODE/SCALE/TRANSFORM 时先 **raise 无动画黑 shield**，等全局 layout transaction
   （超时 3000 ms）结束后用 **150 ms ease-out-quint** 降 shield（`src/output.c:134`）；shield 自身默认时长常量
   **250 ms**（`output-shield.c:21`，仅用于下限兜底）。GTK3 phosh 在旋转后给新 buffer 是 **~0.5 s（nested Intel）
   ~1.2 s（Moto G10 真机）量级**。若动画时长**叠加**在等待之后，会把这 ~1.2 s 再拉长约 **20%**，正是 Guido
   说的“look like a regression”的风险；**建议动画与盾牌淡出合并/重叠（不额外延长总时长），默认 250 ms 可配、可关闭/超时跳过**，并把本报告数字附进 #438 回复与后续 MR。

---

## 1. phosh!1986 精读

### 1.1 元数据（GitLab API，2026-12-17 读取）

- 标题：`shell: Commit top-panel size changes immediately`
- 链接：https://gitlab.gnome.org/World/Phosh/phosh/-/merge_requests/1986
- 作者 `michaelmcallister`；`source_branch=fix-top-panel-size-commit`，`target_branch=main`
- `created_at=2026-10-27T21:43:46.092Z`；`closed_at=2026-11-05T10:12:49.355Z`；`closed_by=guidog`；
  `state=closed`，`merged_at=null`，`draft=false`，`changes_count=1`，`labels=[]`，`milestone=null`
- head SHA `9d3af71adb864066172f2735dea3b72d8717148a`；base/target SHA `de233fe94b9e3bf829d8f2d731722ee7d29d9419`
- `head_pipeline`: `status=manual`（`detailed_status.text=Blocked`，CI 仅 coverage 62%，未真正跑完）

### 1.2 描述原文（API `description`）

> I noticed that on my Moto G10 it would take about 1.5–2 seconds for the screen to rotate and it would turn black whilst doing so.
>
> This change commits the size request as soon as the primary monitor configuration changes, which in my testing (Phosh 0.57.0) dropped the median from 1.510s to 1.235s across twelve rotations per build.
>
> The variance is much less too. It’s consistently around 1.2 seconds, whereas before it would bounce around and spike to 2 seconds.

### 1.3 Diff（`/merge_requests/1986/changes`，唯一文件 `src/shell.c`）

```diff
@@ -378,6 +378,7 @@ on_primary_monitor_configured (PhoshShell *self, PhoshMonitor *monitor)
 
   phosh_shell_get_area (self, NULL, &height);
   phosh_layer_surface_set_size (PHOSH_LAYER_SURFACE (priv->top_panel), -1, height);
+  phosh_layer_surface_wl_surface_commit (PHOSH_LAYER_SURFACE (priv->top_panel));
 }
```

### 1.4 全部 notes（4 条：3 条人类 + 1 条系统）

| # | id | 作者 / 时间 | 原文（正文） | 判读 |
|---|---|---|---|---|
| 1 | 2914799 | `guidog` 2026-10-28T10:54:11.594Z | “With this we might commit an incorrectly sized buffer, that's why we switched to `gtk_queue_draw ()` (which does a commit at) for GTK3 (in GTK4 we can handle that better). Could you try if that here too and see if it's still worthwhile? Otherwise we need to postpone this 'til the GTK4 migration where we (hopefully) have better control (at least with the current APIs).” | 直接证据：拒绝理由 = 错尺寸 buffer；GTK3 用 queue_draw 规避；GTK4 才更好控制 |
| 2 | 2915426 | `michaelmcallister` 2026-10-28T20:20:32.015Z | “Unfortunately no that didn't make it any better :disappointed: I added: `gtk_widget_queue_draw (GTK_WIDGET (priv->top_panel));` Feel free to close the PR if this solution isn't suitable” | 直接证据：安全改法实测**无收益** |
| 3 | 2923343 | `guidog` 2026-11-05T10:12:46.878Z | “Thanks for poking at it, since we don't want to crash the shell I'm closing this. With GTK4 we have more options in that regard.” | 直接证据：关闭原因含**崩溃风险** + 等 GTK4 |
| 4 | 2968453 | system 2026-12-16T18:07:40.074Z | “mentioned in issue phoc#438” | 说明 Guido 2026-12-16 在 phoc#438 note 2968452 里引用本 MR |

> 注：note 1 原文括号里 “(which does a commit at)” 字样如此（API 原文，疑似少词），照录不补。

### 1.5 引用的 phosh 源码（base `de233fe94b9`；main 对照）

- `src/shell.c`（base）`on_primary_monitor_configured()` 位于 L370–381：
  1. `phosh_shell_get_area (self, NULL, &height);`
  2. `phosh_layer_surface_set_size (PHOSH_LAYER_SURFACE (priv->top_panel), -1, height);`
  3. 无 commit；信号来自 `primary_monitor` 的 `configured`（L397–399 `g_signal_connect_object(... "configured" ...)`），
     且在 monitor 已 configure 时初始化调用一次（L402–403）。
- `src/layersurface.c`（base = main，30374 B 相同）：
  - `layer_surface_configure()`（L85–116）：收到 compositor 的 layer-shell configure 后
    `gtk_window_resize (GTK_WINDOW (self), width, height); zwlr_layer_surface_v1_ack_configure (surface, serial);`
    仅在 configured 尺寸变化时更新属性并发 `configured` 信号。
  - `phosh_layer_surface_set_size()`（L684–707）：写 `priv->width/height`；若已 mapped 只发
    `zwlr_layer_surface_v1_set_size (priv->layer_surface, priv->width, priv->height);`，**不 commit**。
  - `phosh_layer_surface_wl_surface_commit()`（L886–895）：若 `priv->wl_surface` 非空直接
    `wl_surface_commit (priv->wl_surface);`（该函数 2019-09-04 加入，commit `69635336`）。
- 对照 **main**：`src/shell.c` L383 仍是 `phosh_layer_surface_set_size (..., -1, height);`，下一行即 `}`；
  main 上**没有**这行 commit，也没有 `gtk_queue_draw` 替代修复。

---

## 2. 「GTK3 立即 commit 会错尺寸 buffer」机制（带源码/协议引用）

### 2.1 事实链（源码/文档原文）

1. **layer-shell 的 `set_size` 是双缓冲的**：协议 XML
   `protocols/wlr-layer-shell-unstable-v1.xml`（本地 `/tmp/phoc-upstream-clean-20261217/protocols/`）
   L122–134：`set_size` “Sets the size of the surface in surface-local coordinates… **Size is double-buffered, see wl_surface.commit.**”
   → `phosh_layer_surface_set_size()` 只把新的 desired size 放进 pending 状态，**必须等下一次 `wl_surface.commit` 才生效**。
2. **configure 的语义**：同 XML L327–339：`configure` “asks the client to resize its surface. Clients should arrange
   their surface for the new states, and then send an `ack_configure` request … at some point before committing the new surface.”
   L300–312：ack_configure 必须先于响应 configure 的 commit。
3. **compositor 侧（wlroots 0.20.x，`types/wlr_layer_shell_v1.c`）**：
   - `layer_surface_handle_set_size()` 只置 `surface->pending.committed |= ...DESIRED_SIZE`（L148）；
   - `layer_surface_role_client_commit()`：**仅**在「pending 有 buffer 且 surface 从未 configured」时
     `wlr_surface_reject_pending(..., ZWLR_LAYER_SHELL_V1_ERROR_ALREADY_CONSTRUCTED, "layer_surface has never been configured")`（L342–349）；
     已 configured 后再 commit 不同尺寸 buffer**不触发硬 protocol error**（该源码分支未见尺寸一致性检查）；
   - `layer_surface_role_commit()` 在 commit 后同步 state，有 buffer 则 map（L386–406）。
4. **phoc 侧（clean main `51808950fc`，`src/layer-surface.c`）**：
   - 收到 layer-surface commit 后若 `current.committed != 0` 就 `phoc_layer_shell_arrange (output)`（L234–242），
     按新 desired size 重排、必要时发新 `configure`（`wlr_layer_surface_v1_configure` L744），并记 `pending_serial`；
   - 注释 “Gets the serial of the last configure event sent to the client. If 0 then client has committed a buffer matching
     the current geometry.”（L756–760）；layout transaction 靠 ack/commit 推进。
5. **GTK3 的正常 commit 路径（GNOME/gtk `gtk-3-24`，`gdk/wayland/gdkwindow-wayland.c`）**：
   - `on_frame_clock_after_paint()`（L715–770）是普通帧提交点：只在 `impl->pending_commit` 为真、且
     frame clock after-paint 阶段执行；先 `read_back_cairo_surface()` 回填未绘区，再 `wl_surface_commit (impl->display_server.wl_surface);`（L763）；
   - 新 buffer 在 `gdk_wayland_window_attach_image()` 里 `wl_surface_attach(...)`，并按 compositor 能力
     `wl_surface_set_buffer_scale (..., impl->scale)`（L928–941）；
   - `gtk_widget_queue_draw()` 触发控件区域失效（见 GTK3 文档：等价于对整块 widget 调
     `gtk_widget_queue_draw_area()`；`queue_draw_area()` → `gtk_widget_queue_draw_region()`），
     经 GTK 主循环 → frame clock → `before-paint/after-paint` → 绘制 staging buffer → **才 commit**。
6. **`gtk_window_resize()`（由 `layer_surface_configure()` 调用）** 是 window 大小变更请求，受 size request/几何约束，
   实际 allocate/draw 发生在后续主循环/frame clock 周期（docs.gtk.org/gtk3/method.Window.resize.html）。

### 2.2 机制解释（判读，基于上述事实）

- **默认路径（安全）**：monitor `configured` → phosh `set_size()` 只改请求值（pending）→ 下一次 GTK3 frame clock
  paint 时 attach 与当前 allocation 匹配的 buffer + 携带 pending 的 `set_size` 一起 `wl_surface_commit()` →
  phoc arrange/发 configure → phosh 收 configure 后 `gtk_window_resize()+ack` → GTK3 重新 allocate/draw 新尺寸 →
  再 commit 新 buffer。**请求尺寸与匹配 buffer 在同一个提交里**，代价是至少两轮往返 + GTK 布局/绘制时间
  （这解释了 !1986 中即使立刻 commit 也还剩 ~1.2 s 黑屏）。
- **!1986 路径（立即 `wl_surface_commit`）**：在 `on_primary_monitor_configured()`（GTK 信号回调内）立刻 commit。
  此时 GTK3 **尚未**跑 configure→`gtk_window_resize`→allocate→draw 周期，刚改的 `set_size` 只改变 layer-shell 的
  pending state；这一笔 commit 携带的仍是**旧尺寸/旧布局的 buffer**（或根本无新 buffer，只是把 desired size 提前告知
  phoc）。phoc 随即按新尺寸 arrange、发 configure，可能先把旧尺寸内容按新 geometry 显示/裁切，并让 transaction 的
  ack/commit 进度与 GTK 真正重绘脱节 → **“might commit an incorrectly sized buffer”**（guidog note 2914799）。
- **`gtk_queue_draw` 为何更安全但没更快**：它把提交权交回 GTK3 自身 frame clock 管线（`on_frame_clock_after_paint`），
  保证 attach buffer（含 `wl_surface_set_buffer_scale`）与 commit 在同一帧、尺寸与当前 allocation 对应；但
  “request configure→commit→configure→resize/draw→commit” 的往返数没减少，且多一次无效化重绘，所以作者实测
  “didn't make it any better”（note 2915426）。
- **“crash the shell” 的精确路径未证实**：guidog 关闭语提到 crash，但 MR/notes 未给 backtrace；本地读到的
  wlroots 0.20.x 只在「首次 configure 前带 buffer commit」硬报错，对已 configured 后错尺寸 buffer 无硬 error。
  因此「错尺寸 buffer 导致 GTK/phosh 崩溃」是**维护者陈述 + 未定位的推断**，本报告不把它写成已证实的确定性机制（见 §6）。

---

## 3. 上游 GTK4 迁移现况（截至 2026-12-17）

### 3.1 phosh 仓

| 项 | 读数（API 2026-12-17） |
|---|---|
| 当前 GTK 依赖 | main `meson.build:157`：`dependency('gtk+-3.0', version: '>=3.22')`、`:158 gtk+-wayland-3.0` → **仍 GTK3** |
| GTK4 跟踪 issue | `World/Phosh/phosh#65`「Investigate GTK4 switch」：opened **2019-04-18T10:40:35Z**（作者 root），`state=opened`，`updated_at=2026-06-04T13:06:05Z`，`labels=[]`，`milestone=null`；描述首条 blocker：**“Currently blocked by not being able to use custom surfaces in GTK.”**；gtk3 依赖清单 gcr ✅ / libgnome-desktop ✅ / libcall-ui ✅ / libevince-dev 未勾（注明非 blocker，属插件） |
| #65 最新人类 note | guidog **2026-06-04T13:06:05Z**（note 2780073）：“Here's a very early draft for the needed GTK4 bits: https://gitlab.gnome.org/GNOME/gtk/-/merge_requests/10010 . This is sufficient to run the needed layer surfaces as demoed recently but needs a lot more work on the GTK side.” |
| GTK4 移植 MR | `phosh!1563`「Draft: Port to GTK 4」：作者 `arun-mani-j`，opened **2024-10-30T09:09:33Z**，`state=opened`，`updated_at=2026-05-09T09:18:56Z`，head `666e85bb3b19…`，`has_conflicts=true`，`detailed_merge_status=draft_status`，`labels=[]`，`milestone=null`，`source_project_id=28485`（fork 源，非 `World/Phosh/phosh` 分支），pipeline `skipped` |
| !1563 关键内容（notes） | 2025-03-18/19：`layersurface: Port to gtk4-layer-shell`（guidog 要求改名以明示额外依赖）；2025-03-14 列出最后四个（home/lockscreen/top-panel/layer-surface）；2025-07-02/03：evince 49 将转 GTK4，ticket-box 依赖是风险；2025-07-03 arun：“biggest blocker… layer surfaces crashing after stacking etc.”；2026-05-05/08/09 guidog 仍逐条给 UI/build 修复 suggestion，2026-05-09 后无新提交 |
| ticket-box GTK3 依赖 | `phosh#1373`「ticket-box: Port away from evince+gtk3」opened 2026-12-16T15:36Z、closed 2026-12-16T15:40Z（duplicate of #65）；guidog note 2968347（2026-12-16T15:39:53Z）：“we track this as part of the general GTK4 switch #65 The !1563 branch uses `dependency('papers-document-4.0')`, `dependency('papers-view-4.0')` already.” |
| 上游分支 | `repository/branches` 共 15 个：`main`（2026-12-15）、`master`（2021-08）与 `phosh-0.25.x`…`phosh-0.53.x` 发布分支；**无 gtk4 分支** |
| 最新 release | tag `v0.59.0`（commit date 2026-11-15；NEWS 0.59.0 “Released November 2026”，无 GTK4 迁移条目）；上一版 v0.58.0（2026-10-04） |
| main 是否已有修复 | `src/shell.c` main 当前 `on_primary_monitor_configured()` 仍无 commit/queue_draw（§1.5）；`search?scope=blobs&search=gtk_queue_draw&ref=main` 返回 `[]` |

### 3.2 GNOME/gtk 侧（phosh GTK4 的直接前置依赖）

| 项 | 读数 |
|---|---|
| `GNOME/gtk!10010`「Draft: Add GdkCustomSurface interface」 | 作者 `guidog`，opened **2026-06-04T13:02:29Z**，`state=opened`，`updated_at=2026-11-05T21:21:33Z`，`detailed_merge_status=draft_status`，`source_branch=custom-surface`，`target_branch=main`。描述：为 custom surfaces 加最小接口 + `GdkWaylandCustomSurface`（基于 `GdkDragSurface`），含 layer-shell demo；依赖 `!9851`；自称 RFC，因为 `!4335` 停滞 |
| !10010 讨论要点（notes） | 2026-07-02 `otte`（Matthias Clasen）：倾向不暴露私有 `GtkRootInterface`，改加新的 toplevel 小部件（工作名 `GtkPlain`）来创建 `GdkCustomSurface`，保持内部 API 私有；2026-08-01 继续 API 设计 review（不希望 `GtkPlain`/`GdkCustomSurface` 可子类化等）；2026-08-02 guidog 自报去掉 workaround 后出现两个问题（首次测量 width=0；未 configure 就 commit buffer → `zwlr_layer_surface_v1#68: error 2: layer_surface has never been configured`）；2026-08-03 otte：“Having rendered a buffer before the surface is configured is something that must be impossible by design with our API.” + 要求先有多个消费方原型；2026-11-03 guidog：“Rebased on !10387 (which is now on top of current main).” 此后无新 note |
| `GNOME/gtk#2132`「GTK4 and Wayland shells」 | guidog 开，**state=opened**，`updated_at=2026-07-02T10:08:52Z`；内容：GTK MR !713 移除 GTK3 的 `gdk_wayland_surface_set_use_custom_surface()`，导致基于 layer-shell 的 Wayland shell 在 GTK4 上基本不可行 |
| `GNOME/gtk!4335`「Draft: gdk/wayland/surface: Add GdkWaylandCustomSurface」 | ids1024 的原型；**closed** 2023-01-07（未合入）→ 被 !10010 描述称为 stalled |
| 结论（判读） | GTK4 路径依赖 **GTK 上游新 API（GdkCustomSurface/GtkPlain）先落地**，目前停在 API 设计/draft；phosh 侧 GTK4 MR 有冲突、2026-05-09 后无提交。**2026-12-17 时点没有近期可合入的 GTK4 方案**，Guido 所说“等 GTK4”仍是中期（以年计）目标，不应作为 phoc 动画方案的前提 |

### 3.3 gmobile / 其他依赖

- `World/Phosh/gmobile` main `meson.build` 只依赖 `glib-2.0>=2.78`、`gio-2.0>=2.78`、`json-glib`（+ 可选 `epoll-shim`），
  **不依赖 GTK**（`grep -i gtk` 仅命中 `gtk_doc` 选项名），不是 phosh GTK4 迁移的 blocker。其最新提交 2026-11-30
  为 Lenovo elden 面板数据（与本议题无关）。
- 影响 GTK4 迁移的已知依赖：ticket-box 的 evince GTK3 库（→ !1563 已切 `papers-document-4.0`/`papers-view-4.0`，
  guidog 2026-12-16 确认）；layer-surface 额外协议（`phoc-layer-shell-effects`、alpha/stacked）需 GTK 或
  gtk4-layer-shell 支持（guidog 2025-03-14 说 p-o-s 用 gtk4-layer-shell 可行，但 phosh 侧还有额外协议，
  !1563 目前用 gtk4-layer-shell，见 notes 2025-03-18/19）。

---

## 4. 旋转延迟数据汇总

| 数据 | 数值 | 来源 / 性质 |
|---|---|---|
| phosh!1986 Moto G10（Phosh 0.57.0）12 次旋转中位数 | **1.510 s → 1.235 s**（立即 commit 后；方差变小，稳定 ~1.2 s，原先可 spike 到 2 s） | MR description 原文（直接证据）；**仅此一份公开测量** |
| 同 MR 黑屏等待 | 仍约 **1.2 s**（“it would turn black whilst doing so”） | MR description（直接证据） |
| phoc!619（merged 2025-01-30）nested Intel 环境 | “takes **500ms** to get all the buffers for phosh in a nested setup on intel” | phoc!619 description（直接证据，nested/Intel 非真机） |
| phoc 布局事务超时 | `TIMEOUT_LAYER_MS 3000`（`src/layout-transaction.c:22`） | 源码（直接证据） |
| phoc 0.59 现有过渡 | 旋转/模式/scale 变化：先 raise **黑 shield（无动画）**；transaction active 变 false 后 `phoc_output_lower_shield(self, PHOC_EASING_EASE_OUT_QUINT, 150)`（150 ms） | `src/output.c:119-135, 705-733`（直接证据） |
| phoc shield 默认动画常量 | `PHOC_ANIM_DURATION_SHIELD_MS 250`（`src/output-shield.c:21`；`set_duration(0)` 时回落到 250） | 源码（直接证据） |
| phoc 现有 GSettings | `data/mobi.phosh.phoc.gschema.xml` 仅有 focus-frame / hide-cursor-timeout / auto-maximize / scale-to-fit，**没有** `output-transition-duration`（该 key 是本仓 draft 新增） | 源码（直接证据） |
| 本机 TB322FC | 未找到旋转总耗时分布（transform 发出 → 新 buffer/事务结束）的实测数据；现有 r116/r117/r119 报告只记录 `Timeout (3000ms)` 计数、grim 采样与 hangcheck，无延迟时间戳序列 | 本地报告检索（缺失项） |
| 其他上游独立测量 | 未找到 2025–2026 的独立旋转延迟 benchmark；phosh#770（2022「Resizing is slow when the screen changes shape」）与 #851（2022「Screen rotation glitches」）只有定性描述/视频，无数字 | issue 正文（直接证据，陈旧且无量化） |

**体感/回归风险评估（判读）**：
- 以真机量级 ~1.2 s 黑屏等待为基线，phoc 若在 transaction 结束后再做 250 ms 淡出（叠加于 150 ms shield 淡出之外），
  总旋转到完全清晰会多 ~20%（~1.2 s → ~1.45 s），属于用户可感知的“更慢”；
- 若动画在 transaction 结束/首帧新内容到达时开始、并**取代**原有 150 ms shield 降下（黑 shield 与旧帧快照交叉淡出合并），
  则总时长增加可控制在 ~0–100 ms 量级，回归风险显著更低；
- Guido 明确说“we shouldn't code an animation length”且“dragging this on longer than it already is will likely look like a regression”，
  因此方案应把时长做成配置（默认对齐既有 250 ms / 或 150 ms），并具备“事务超时/耗时过长则不额外延长”的兜底。

---

## 5. 对 phoc 动画参数 / 回帖口径的建议

1. **参数建议（可直接用于本地 draft 调整）**：
   - 时长：默认 **150–250 ms** 之间，优先对齐 phoc 已有 shield 淡出（`150 ms ease-out-quint`）或 shield 默认常量（250 ms）；
     不要硬编码为 350 ms；最好像 shield 一样走 `PhocTimedAnimation`/`phoc_output_shield_set_duration` 的时长来源，
     若维护者不接受新增 GSetting，可先复用/跟随 shield duration（`0` 表示用默认常量）。
   - 结构：动画从“新帧可用/事务结束”时刻开始，**与 shield lower 合并**，不得在已有 150 ms 之上再加整段 250 ms；
     若事务持续超过阈值（如 ≥1 s）或超时，自动缩短/跳过淡出，保证总时长**不超过**现网（freeze/黑盾 + 150 ms）。
   - 可关：保留关闭路径（GSetting `output-transition-duration=0` 或 env 仅调试用）；把 250 ms 默认值标注为
     “参考 shield 常量”，在 MR 描述里给出 A/B 总时长测量表（freeze-only vs 动画）。
2. **给 Guido / #438 的回复口径（建议要点，未发送）**：
   - 已读 phosh!1986 与其 3 条 human notes，理解 **GTK3 无法安全加速 top-panel 新 buffer**：立即 commit 可能发错尺寸 buffer、
     作者改 `gtk_widget_queue_draw()` 也无改善，MR 已关、等 GTK4；我们不会假定 phosh 侧会变快。
   - 我们的动画**不延长**总旋转时间：在 transaction 结束处与现有 shield 淡出重叠/取代，默认 150–250 ms、可配置、超时可跳过；
     会附本机 transform→事务结束→首帧清晰的时间线测量与 freeze-only A/B。
   - 提供上游 GTK4 现况读数（#65、!1563、GNOME/gtk!10010、#2132）说明 phoc 不应把动画建立在“GTK4 快来了”的假设上，
     但也不去解决 GTK3 buffer 延迟（属 phosh/GTK 层问题）。
   - 明确询问“不硬编码动画时长”的期望：复用 shield duration vs 新增 phoc GSetting（以及默认值）；mode/scale 变化是否共用同一时长。

---

## 6. 未证实 / 查询失败 / 缺失项

1. **crash 机制未证实**：guidog note 2923343 说 “since we don't want to crash the shell”，但 MR 无 backtrace、无复现步骤；
   本地 wlroots 0.20.x `wlr_layer_shell_v1.c` 仅在「首 configure 前带 buffer commit」硬 protocol error，未见已 configured 后
   错尺寸 buffer 的硬错误检查。crash 可能来自 GTK3/GDK 内部状态或 phoc 侧几何/事务假设，但**未定位**，报告只当作维护者风险陈述。
2. **“we switched to gtk_queue_draw()” 的历史 commit 未定位**：`/search?scope=blobs&search=gtk_queue_draw&ref=main` 返回 `[]`（main 无该串）；
   尝试 full-history 克隆做 `-S` 因代理限时被父会话终止（按 steer 不再重试），故仅有 note 原文为据；不排除历史代码后来被移除/换实现。
3. **独立旋转延迟测量缺失**：除 !1986（单一设备 Moto G10、单作者 12 次/构建）与 phoc!619（nested Intel 500 ms）外，
   没找到维护者/社区的公开 benchmark；本机 TB322FC 也**没有** transform→布局事务结束的延迟实测数据（建议上机窗补测）。
4. **phosh!1986 测试条件**：作者自述 Phosh 0.57.0、Moto G10；CI pipeline `status=manual`/skipped，未提供 CI 验证；数值为人工计时（未见脚本/时间戳日志）。
5. **GTK4 时间表**：phosh#65 无 milestone、!1563 无目标日期、GNOME/gtk!10010 为 Draft 且 2026-11-03 后无新 note；**无公开路线图日期**，
   任何“何时上线”都为未知（本报告只陈述关态与最近活动时间）。
6. **未做的查询**：未枚举 phosh 全部历史 MR/issue 里所有“buffer/size commit”相关讨论（仅按关键词 rotation/top-panel/GTK4/queue_draw/latency/619 检索）；
   phosh main 提交列表 API 仅取 since 2026-09-01（100 条），但 main 文件级读数已确认 §1.5 结论。

---

## 附：主要可回查链接/读数

- phosh!1986：https://gitlab.gnome.org/World/Phosh/phosh/-/merge_requests/1986
  （API：`/api/v4/projects/World%2FPhosh%2Fphosh/merge_requests/1986`、`/changes`、`/notes`）
- phosh#65：https://gitlab.gnome.org/World/Phosh/phosh/-/work_items/65
- phosh!1563：https://gitlab.gnome.org/World/Phosh/phosh/-/merge_requests/1563
- phosh#1373：https://gitlab.gnome.org/World/Phosh/phosh/-/work_items/1373 （2026-12-16 closed as duplicate of #65）
- GNOME/gtk!10010：https://gitlab.gnome.org/GNOME/gtk/-/merge_requests/10010
- GNOME/gtk#2132：https://gitlab.gnome.org/GNOME/gtk/-/issues/2132
- GNOME/gtk!4335：https://gitlab.gnome.org/GNOME/gtk/-/merge_requests/4335 （closed 2023-01-07）
- phoc!619：https://gitlab.gnome.org/World/Phosh/phoc/-/merge_requests/619 （merged 2025-01-30）
- phoc#438：https://gitlab.gnome.org/World/Phosh/phoc/-/work_items/438
- 本地只读源码：phosh base `de233fe94b9` `src/shell.c`/`src/layersurface.c`；phoc clean main `51808950fc`
  （`/tmp/phoc-upstream-clean-20261217/`）；wlroots 0.20.x `types/wlr_layer_shell_v1.c`；GTK3 `gtk-3-24` `gdk/wayland/gdkwindow-wayland.c`
- 文档：https://docs.gtk.org/gtk3/method.Widget.queue_draw.html 、`/method.Widget.queue_draw_area.html`、`/method.Window.resize.html`
