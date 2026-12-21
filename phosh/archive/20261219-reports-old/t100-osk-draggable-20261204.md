# T100 取证：`ns 'osk'` 在 draggable 表里恒 NULL —— 归属判定（主机侧源码取证）

- 轮次：`.pi/plans/2026-12-04-第七轮-派发/PLAN.md` lane E（只读源码 + 只写本报告；**未碰设备、未外发、未改代码**）。
- 输入：`TASKS/next/T100.md`、`archive/20261219-reports-old/t92-p8-fold-compensation-20261203.md` §6.3、`archive/20261219-reports-old/phoc-059-rebase-device-20261203.md`。
- 结论先行（三选一）：**① 注册缺失（缺在 stevia 侧，不在 phoc 侧），且这条缺失在代码层面是有意为之的**——
  即"查表恒 NULL"的**结构原因 = stevia 从未 opt-in**（该协议是客户端主动申请制，phoc 侧无任何按 namespace 自动注册的路径），
  而**不注册**又和 stevia 自己用 `bottom margin` 驱动键盘进/退场（`pos-input-surface.c:1087-1121`）直接冲突。
  因此"在哪一侧加一行"的答案是：**两侧都没有可以正确加的一行**；若确实要做，落点在 stevia（3 处、且需重做 margin 所有权），
  phoc 侧方案违反协议语义。详见 §5–§7。

## 0. 取证环境（每个数字都能指回命令）

| 项 | 读数 | 命令 |
|---|---|---|
| phoc 源（在役件的构建树） | `~/elden-cache/wt/phoc-059-rebase-20261202`，`git describe --tags` = **v0.59.0-7-g0edc953** | `git -C ~/elden-cache/wt/phoc-059-rebase-20261202 describe --tags` |
| phoc 工作树状态 | 有本地改动（T98 补丁 + 0002/0003 插桩），故下文的 phoc 行号一律取 **`git show HEAD:<path>`（干净上游侧）** | `git -C … status --porcelain` |
| stevia 源 | `~/elden-cache/wt/stevia-rebase-20261202`，HEAD = **810aba7 "Merge branch 'rel-0.59.0' into 'main'"** | `git -C …/stevia-rebase-20261202 log -1 --format='%h %s'` |
| stevia 行号口径 | 这份树有 T55/T127 等补丁（`git status` 有 M/A），下文标 **HEAD:行号**；`pos-app.c` 的工作树现值为 HEAD 行号 **+31**（例：`"osk"` HEAD:283 ⇒ 工作树 314） | `git -C …/stevia-rebase-20261202 show HEAD:src/pos-app.c \| grep -n '"osk"'` |
| phosh 源（对照，用来证明"注册长什么样"） | `/tmp/src/phosh-0.59.rc1/src`（0.58 树 `~/elden-cache/build/phosh-src-0.58.0/phosh-0.58.0` 作协议文件对照） | `ls /tmp/src/phosh-0.59.rc1/src \| wc -l` = 324 |

> 口径说明：`/tmp/src/phosh-0.59.rc1/protocol/` 在本机是空目录（解包不全），所以"phosh 打包了 phoc 协议 XML"这条证据用 0.58 树给（`ls ~/elden-cache/build/phosh-src-0.58.0/phosh-0.58.0/protocol` 里含 `phoc-layer-shell-effects-unstable-v1.xml`）；`drag-surface.c` 的代码证据取自 0.59.rc1 的 `src/`（存在、行号见 §4）。

## 1. namespace `"osk"` 的产生处（客户端侧，唯一来源）

| 位置 | 内容 | 说明 |
|---|---|---|
| `stevia src/pos-app.c:283`（`git show HEAD`） | `"namespace", "osk",` | stevia 在 `g_object_new(POS_TYPE_INPUT_SURFACE, …)` 里给自己的键盘层表面定名 |
| 同处 `src/pos-app.c:277-282` | anchor = BOTTOM\|LEFT\|RIGHT、`layer = ZWLR_LAYER_SHELL_V1_LAYER_TOP`、`kbd-interactivity FALSE`、`exclusive-zone = POS_INPUT_SURFACE_DEFAULT_HEIGHT` | 与 T92 §6.3 日志 `ns 'osk' layer 2` 吻合（TOP = 2） |
| `stevia src/contrib/layersurface.c:307-311` | `priv->layer_surface = zwlr_layer_shell_v1_get_layer_surface (priv->layer_shell, priv->wl_surface, priv->wl_output, priv->layer, priv->namespace)` | namespace 字符串正是在这次请求里发给合成器 |
| `stevia src/contrib/layersurface.c:305` | `g_debug ("Mapped %p, namespace: %s", …)` | 客户端侧唯一会打印 ns 的地方 |

phoc 侧只是**接收**这个字符串：`wlr_layer_surface_v1.namespace`（wlroots 从 `zwlr_layer_shell_v1.get_layer_surface` 的 arg 里存下）；
phoc 建自己的 `PhocLayerSurface` 在 `src/layer-shell.c:419`（`phoc_layer_surface_new (wlr_layer_surface)`），并在 `src/layer-shell.c:433-435` 打印
`New layer surface %p: namespace %s …`（这就是会话日志里 ns 的来源）。

**phoc 唯一按 namespace 做的特殊处理**（这条很关键，见 §6）：
`src/layer-shell.c:244-254` `phoc_layer_shell_find_osk()` → `src/layer-shell.c:249`
`if (strcmp (layer_surface->layer_surface->namespace, "osk") == 0) return layer_surface;`
—— 只用于"把 OSK 抬到上层 / 焦点处理"（`src/layer-shell.c:446-460` 的 `phoc_layer_shell_update_osk`），**与拖拽无关**。

## 2. draggable 表：注册处（phoc 侧只有一个入口，且是客户端主动请求）

| 位置（`git show HEAD:` 行号） | 内容 |
|---|---|
| `phoc src/layer-shell-effects.c:131` | `GHashTable *drag_surfaces_by_layer_surface;` —— 就是 T92 日志里的 "table size" 本体 |
| `phoc src/layer-shell-effects.c:1005` | `self->drag_surfaces_by_layer_surface = g_hash_table_new (g_direct_hash, g_direct_equal);` —— key 是 `PhocLayerSurface*` 指针，**不是 namespace** |
| `phoc src/layer-shell-effects.c:750` | `handle_get_draggable_layer_surface()` —— 唯一的注册入口，由 `zphoc_layer_shell_effects_v1.get_draggable_layer_surface` 请求触发 |
| `phoc src/layer-shell-effects.c:944` | `.get_draggable_layer_surface = handle_get_draggable_layer_surface,` |
| `phoc src/layer-shell-effects.c:1007` | `wl_global_create (… &zphoc_layer_shell_effects_v1_interface, …)` —— global 无条件导出（stevia 想 bind 随时可以） |
| `phoc src/layer-shell-effects.c:803` | `g_hash_table_insert (self->drag_surfaces_by_layer_surface, drag_surface->layer_surface, drag_surface);` —— **全仓只有这 1 处 insert** |

命令核对（两条都是本次实跑）：
- `git -C ~/elden-cache/wt/phoc-059-rebase-20261202 show HEAD:src/layer-shell-effects.c | grep -c "g_hash_table_insert (self->drag_surfaces_by_layer_surface"` ⇒ **1**
- `git -C ~/elden-cache/wt/phoc-059-rebase-20261202 show HEAD:src/layer-shell-effects.c | grep -c namespace` ⇒ **0**（该文件里**没有任何** namespace 相关逻辑）

注册是**每个客户端自己的**：`handle_get_draggable_layer_surface` 的第二个参数是 `wl_resource *layer_surface_resource`，
来自请求方自己的对象表 ⇒ 只有"拥有该 layer surface 的 wl_client"才能为它注册（跨客户端拿不到 resource）。
实际注册方只有 phosh：`phosh src/drag-surface.c:233`
`priv->drag_surface = zphoc_layer_shell_effects_v1_get_draggable_layer_surface (priv->layer_shell_effects, wl_layer_surface);`
（懒注册：在 `phosh_drag_surface_configured` 里、`if (priv->drag_surface) return;` 之后，`src/drag-surface.c:218-236`）。
phosh 的两个面因此进表：`home.c:895 "namespace", "phosh home"` + `home.c:884-901` 传 `layer-shell-effects`；`top-panel.c:1119-1135` 同款。
⇒ 与 T92 日志 `table size 2` + 两条 `ns 'phosh home' / ns 'phosh top-panel'` 完全一致。

## 3. draggable 表：查表处（三处，全部按 layer_surface 指针）

| 位置 | 内容 |
|---|---|
| `phoc src/desktop.c:1228` / `:1236` | `phoc_desktop_get_draggable_layer_surface()` → `phoc_layer_shell_effects_get_draggable_layer_surface_from_layer_surface (priv->layer_shell_effects, layer_surface)` |
| `phoc src/layer-shell-effects.c:1721` / `:1728` | 该函数的实体：`return g_hash_table_lookup (self->drag_surfaces_by_layer_surface, layer_surface);` |
| `phoc src/cursor.c:1049` → `:1053-1055` | 触摸拖起手：`layer_surface = phoc_desktop_layer_surface_at (desktop, lx, ly, …)`；`drag_surface = phoc_desktop_get_draggable_layer_surface (…)`；`if (!drag_surface) return;` ← **T92 里"静默结束"的那一行** |
| `phoc src/cursor.c:1153-1159` | fling/甩动同款：`phoc_desktop_layer_surface_at` → `get_draggable_layer_surface` → `if (!drag_surface) return;` |

`phoc_desktop_layer_surface_at()` 返回**触点处最上层**的 layer surface（T92 日志：同一坐标解锁后是 `ns 'osk'` layer 2）⇒
在键盘区起手必然先命中 `osk`，而不是它下面的 `phosh home`。这就是"直接拖键盘区一律静默结束"的完整机制：
**命中 osk → 查表 → NULL → return**，一行日志都不出（`cursor.c:1054` 无 g_debug）。

## 4. 为什么表里恒无 `osk`：三步定位（direct evidence）

1. **phoc 不按 ns 自动注册**：`layer-shell-effects.c` 全文 `namespace` 出现 **0** 次（§2 命令）；唯一 insert 在 `:803`，只在客户端请求时执行。
2. **stevia 从不请求**：stevia HEAD 里 `zphoc_layer_shell_effects_v1` 出现 **0** 次
   （`git -C ~/elden-cache/wt/stevia-rebase-20261202 grep -c "zphoc_layer_shell_effects_v1" HEAD -- src/` ⇒ 无输出、**rc=1**）；
   它只绑了 `zphoc_device_state_v1`（`stevia src/pos-wayland.c:86-89`），图层用 `zwlr_layer_shell_v1`（`src/pos-wayland.c:76-77`）。
3. **连协议都编不出来**：stevia `protocol/` 目录只有 6 个 xml，**没有** `phoc-layer-shell-effects-unstable-v1.xml`
   （`git -C …/stevia-rebase-20261202 ls-tree --name-only HEAD protocol/` ⇒ input-method / phoc-device-state / virtual-keyboard / wlr-foreign-toplevel / wlr-layer-shell / meson.build）。
   对照：phosh 0.58 树里有这份 xml（§0）。

⇒ **不存在"注册路径被条件门挡住"的情形**（②不成立）：phoc 侧的 global 无条件导出、handler 无版本/属性门、无 namespace 过滤；
stevia 侧根本没有这条代码路径，也就没有"门"。

## 5. 结论：① 注册缺失，但缺失是"有意的不 opt-in"

**协议语义（上游一手依据）**：`phoc protocols/phoc-layer-shell-effects-unstable-v1.xml:57-87`
`get_draggable_layer_surface` 的描述是"**This marks a layer surface as draggable**…"，arg 是 `layer_surface` 对象；
`zphoc_draggable_layer_surface_v1` 的接口描述（同文件 `:114-118`）是
"An interface that **may be implemented by** a layer_surface, for surfaces that are **designed to become draggable when anchored at three edges**"。
⇒ 能力是**客户端 opt-in 的 markup**，合成器不猜意图。引入该协议的提交（本树 `git log -S handle_get_draggable_layer_surface` ⇒ `0820da0 Add layer-shell-effects protocol`）正文也只写
"This allows to give additional properties to layer surfaces to e.g. make them dragable."（**未提 OSK**）。

**为什么 stevia 不 opt-in 是合理的（三条代码证据，均属 interpretation，非上游表态）**：
- stevia **自己**用 bottom margin + exclusive-zone 做键盘进/退场动画：`stevia src/pos-input-surface.c:1087-1121`
  `pos_input_surface_move()`：`margin = -height * progress; phosh_layer_surface_set_margins (…, 0, 0, margin, 0);`（`:1097-1099`），
  并在动画端点改 `exclusive_zone`（`:1101-1107`）。而 phoc 的拖拽**同一个旋钮**：`layer-shell-effects.c:1285 accept_drag()`
  直接写 `current.margin.*` 和 `current.exclusive_zone = -margin + exclusive`（`:1319-1335`），并回发 `dragged`。
  ⇒ 两者是**同一状态的唯一所有者之争**：真注册上去，拖拽帧与 stevia 的动画会互相覆盖。
- stevia 键盘区的触摸拖拽**已被占用**为"移动光标/选区"：`stevia src/pos-osk-widget.c:253 on_drag_begin` / `:281 on_drag_update` /
  `:1867` 建 `GTK_TYPE_GESTURE_DRAG`（另见 manpage 的 `osk-features key-drag`）。真让整面可拖会撞手势。
  （协议有解：`set_drag_handle` 可把可拖区限成一条带，xml `:187-193`"A special value of 0 indicates that the whole surface should be draggable" ⇒ 默认 0 才是整面。）
- phosh 把"OSK 开合"放在 home bar 上：`phosh src/home.c:872-873` 绑 `osk-unfold-delay` 到 `osk_toggle_long_press`；`home.c:379-401` 由 `phosh_osk_manager_set_visible()` 控制。
  phosh 的拖拽面代码里**没有**任何 osk 联动（`grep -rn osk /tmp/src/phosh-0.59.rc1/src/drag-surface.c` ⇒ 无输出）。

**上游侧对照（本次只读检索，GitLab API GET）**：
- phoc 项目（`World/Phosh/phoc`，project id 16763）issue 搜 `draggable` ⇒ 5 条（306/294/292/289/281），**无一条谈 OSK 可拖**；
  issue 搜 `osk` ⇒ 13 条，无"让键盘可拖"；MR 搜 `draggable layer surface` ⇒ 3 条（385/367/**344 "Gestures and dragable layer surfaces"** = 引入者），无 OSK 拖动。
- stevia 项目（`World/Phosh/stevia`，id **19269**）issue 搜 `drag` / `draggable` ⇒ **0 条**。
⇒ 没有"上游计划做"的迹象，也没有"用户要求"的迹象（这也解释了为什么 0.59 里它就是没有）。

## 6. 如果坚持要补：该在哪一侧、加在哪一行（草案位置，仅定位，不改代码）

- **首选（协议正解）= stevia 侧，但不是一行**，最少三处，且必须先解决 margin 所有权：
  1. `stevia src/pos-wayland.c:86` 那一串 `else if` 里加一条 `zphoc_layer_shell_effects_v1` 的 bind（照抄 `phosh src/phosh-wayland.c:86-90` 的写法），
     并在 `pos-wayland.h/.c` 加 getter；同时把 `protocol/phoc-layer-shell-effects-unstable-v1.xml` 加进 `stevia protocol/`（现在没有，§4）。
  2. `stevia src/pos-app.c:283` 附近把 `"layer-shell-effects"` 传给 input surface（对应 phosh 侧 `home.c:884-901` 的构造参数）。
  3. `stevia src/contrib/layersurface.c:307` 之后（configured 回调，对应 `phosh src/drag-surface.c:218-236`）调
     `zphoc_layer_shell_effects_v1_get_draggable_layer_surface()`，再 `set_margins/set_threshold/set_drag_handle`；
     **并把 `pos_input_surface_move()`（`pos-input-surface.c:1099`）的 margin 写入权让给 phoc**（否则两边打架，§5）。
- **不推荐 = phoc 侧"加一行自动注册"**：技术上可在 `layer-shell-effects.c:1005` 初始化处或 `layer-shell.c:419` 新表面对 `namespace == "osk"` 直接造 `PhocDraggableLayerSurface`，
  但 folded/unfolded margin/threshold 全是**客户端才知道的语义**（协议设计如此，§5），phoc 无法自证；且 phoc 现全文 `namespace` 出现 0 次，加这类产品特例也违反本仓上游风格硬线（通用代码不得出现产品/平台特例）。

## 7. 判不了的那半边（如实列，不推断）

1. **"用户拖 home 把手时，键盘到底动没动"仍未取证**（T100 原文的未取证项，本 lane 禁设备，无法补）。
   代码层面只能给**待验证的猜想（inference，非证据）**：`accept_drag()` 每帧改 `exclusive_zone` 后调 `phoc_layer_shell_arrange (output)`（`layer-shell-effects.c:1338`），
   编排入口 `phoc src/layer-shell.c:274` → `arrange_layer (…, usable_area, …)`（`:124`）会按 exclusive zone 重算 usable area，
   `osk`（anchor BOTTOM，同层 TOP）的位置理论上会被重排。**这条没有日志证据，不得当结论用。**
2. **上游是否有意让 OSK 不可拖**：没有找到维护者明示（无 issue/MR/commit 正文），本节只到"代码与协议语义自洽 + 无需求记录"。
3. **验证方法（下一窗，需设备）**：给 `stacked_layer_surface` 创建点与 `phoc_layer_shell_find_osk()`（`layer-shell.c:249`）加 ns 打印
   （同一 debug 件即可，`patches-userland/phoc-t98-20261203/0003-*`），横屏折叠态拖 home 把手，逐帧记录 `osk` 的 `Geometry`；
   判据 = `osk` 的 y 是否随 `phosh home` 的 y 同步变化（T100 下一步的原文判据）。

## 8. 与 T92 §6.3 的口径对齐

- T92 §6.3 的"表里只有 `phosh home` / `phosh top-panel`" = 本报告 §2 的结构必然结果（唯一注册方 = phosh，stevia 不 opt-in）。
- T92 里"折叠补偿读数（`Geometry 0,32 1013x602` / `margin −587` / `handle 274`）属于 `phosh home`"这条自我更正，与代码一致：
  `270`/`-587` 这类量只可能来自 phosh 的 `PHOSH_HOME_BAR_HEIGHT` + `phosh_drag_surface_set_margin()`（`phosh src/drag-surface.c:400-429`）。
- 因此 **P8 的判据对象本来就该是 `phosh home`**；`osk` 面查表恒 NULL **不影响 P8 结论的有效性**，只是 T100 记的"另一方面未取证"。

## 9. 下一步（最小、可判）

1. 本报告 §7.3 的插桩验证（需设备窗）——只在"要不要让键盘跟随折叠"成为真需求时做。
2. 若要推进产品面：按 §6.1-3 在 stevia 侧备料（**先**在 stevia 上游开 issue 问落点，按 `upstream-pr-etiquette` / `TASKS/README.md` §7 口径，不擅自投递）。
3. T100 台账行可据此收窄为："结构性结论已定（stevia 不 opt-in，非 phoc 缺陷），剩'键盘是否随 home 重排'一条待上机"。
