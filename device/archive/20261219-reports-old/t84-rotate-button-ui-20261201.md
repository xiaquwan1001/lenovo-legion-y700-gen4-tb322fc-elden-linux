# T84 第二步：旋转建议按钮 UI（layer-shell 小圆钮）+ 位置几何机判

> 日期：2026-12-01 ｜ 落地轮。唯一写入 = `wt/t84-rotation-suggest/**` + `scripts/rotate-suggest-test.sh`（改）+ 本文件。
> 前置 = `archive/20261219-reports-old/t84-rotation-suggest-mvp-20261201.md`（第一步：`suggested-transform` 属性 + 纯三态机）。
> 设计口径 = `archive/20261219-reports-old/phosh-touch-ux-gap-vs-ios-android-harmony-20261201.md` §2.5（独立 layer-shell 小圆钮、TOP 层、当前 transform 下的手势底角）。
> 约束遵守：**未 commit**；未碰设备；未动 `build/phosh-src-0.58.0`（`git status` 干净）；未动 `TASKS/`、`INDEX.md`、`scripts/check-doctor.sh`；无二级代理。

## 0. 一页结论

1. **`PhoshRotateButton` 已落地**（`src/rotate-button.c/.h`）：final 型、直接继承 phosh 现成的 **`PhoshLayerSurface`**（未新造机制；没走 `PhoshSystemModal`——那会把层强制成 OVERLAY + 独占全屏 + 抢键盘，不适合角落小钮）。`constructed` 里照抄 `system-modal.c:122-140` 的接线（`phosh_wayland_get_zwlr_layer_shell_v1` + `phosh_monitor_get_wl_output`），但用 `LAYER_TOP`、`kbd-interactivity FALSE`、`exclusive-zone 0`（不占 exclusive 空间 ⇒ 不推挤 home bar/OSK）。
2. **监听**：`notify::suggested-transform`（第一步已加的只读属性；本轮补了缺的 getter `phosh_rotation_manager_get_suggested_transform()`）。非 NORMAL ⇒ 摆位 + 显示；NORMAL（无建议哨兵）⇒ 隐藏。**UI 无任何计时器**（超时全归 manager 状态机；脚本静态断言 `rotate-button.c` 不含 `g_timeout`）。点击（`GtkGestureClick` released）⇒ `phosh_trigger_feedback("button-pressed")` + `phosh_rotation_manager_set_transform()`，然后按钮自隐藏；同值建议不重复弹（一次建议一次确认）。
3. **几何抽成纯函数**：`src/rotate-button-geometry.c/.h` 的 `phosh_rotate_button_anchor_for(transform, screen_w, screen_h, button_size)` → `{corner, x, y}`（native 面板坐标左上角 + 所贴角）。推导见头文件注释与 §2。0 GTK/Wayland 依赖，独立二进制单测。
4. **机判全绿**：`scripts/rotate-suggest-test.sh` 扩到 23 条几何 check（≥8 用例）+ 2 个负向注入（角写反 ⇒ rot90 红；无视 transform ⇒ rot90+rot270 红）+ 原 6 状态机用例 + 8 条静态接线断言（含「UI 不得有计时器」）。基线 + `--selftest` 全部 PASS（§4 实跑）。
5. **编译验证**：`rotate-button.c` / `rotation-manager.c` 过 `gcc -fsyntax-only`（复用第一步收集的 stub 环境 `/tmp/t84gen`，本轮 0 条我引入的告警；余 2 条为上游既有）。`meson setup` 仍卡本机缺 `libecal-2.0` 等 dev 包（非本改动问题，同第一步 §3.2）。

## 1. 改动清单（`wt/t84-rotation-suggest/phosh-0.58.0/` 拷贝内 + 仓根脚本）

| 文件 | 改动 |
|---|---|
| `src/rotate-button-geometry.h/.c`（新） | 纯几何：`PhoshRotateButtonCorner{TL,TR,BL,BR}`、`PhoshRotateButtonAnchor{corner,x,y}`、`anchor_for()`；推导注释在头文件；带两个 `PHOSH_MUTATION_*` 注入编译开关（仅 selftest 用） |
| `src/rotate-button.h/.c`（新） | `PhoshRotateButton`（final, 继承 `PhoshLayerSurface`）：监听 manager 建议属性显隐、按几何摆位（锚角 + margins + `set_size(48,48)`）、点击 → feedback + `set_transform` + 自隐藏；无计时器 |
| `src/rotation-manager.h/.c` | 只加一个 getter `phosh_rotation_manager_get_suggested_transform()`（属性第一步已有，UI 需要 C 访问器）；其余一字未动 |
| `src/meson.build` | `rotate-button-geometry.c/.h` + `rotate-button.c/.h` 加入源码/头列表 |
| `tests/rotate-button-geometry-selftest.c`（新） | 独立 main：11 用例 23 check（不进 phosh build，由脚本编译） |
| `scripts/rotate-suggest-test.sh`（改，仓根） | 增编 3 个几何变体（clean / `SWAPPED_CORNER` / `IGNORE_TRANSFORM`）、几何基线跑、按钮接线 5 条新静态断言、`--selftest` 几何注入判红 |

## 2. 几何推导（写清口径）

**目标**：按钮永远出现在**用户可见屏幕**的底左角（AOSP rotate-suggestion 同位；单手右手握持时拇指最容易到）。layer-shell 的 anchor/margin 是在**输出 native（面板）坐标系**里解释的，所以可见底角要经当前 transform 映射回 native 角 —— 这就是「transform 决定角」的来源。

映射（y 向下；T = 显示时对帧buffer 施加的旋转；W/H = 面板宽高；90/270 时可见宽高互换）：

```
T         visible(x_v,y_v) -> native(x_p,y_p)
NORMAL    x_p = x_v,        y_p = y_v
90 (CW)   x_p = y_v,        y_p = H - x_v
180       x_p = W - x_v,    y_p = H - y_v
270 (CCW) x_p = W - y_v,    y_p = x_v
```

按钮 = `button_size × button_size` 方块，可见空间里距两条可见边各 `inset = button_size`（间隙=钮径，天然避开 15 px home bar，且远离底部居中的 OSK）。矩形四角过映射后取 native 外接矩形 ⇒ native 左上角与所贴角：

| transform | native 角 | 1904×3040、size=48 实测 (x, y) |
|---|---|---|
| NORMAL | BOTTOM_LEFT | (48, 2944) |
| 90 | BOTTOM_RIGHT | (1808, 2944) |
| 180 | TOP_RIGHT | (1808, 48) |
| 270 | TOP_LEFT | (48, 48) |

超小屏/超大钮 ⇒ clamp 进屏幕（用例 9/10）。**未证、需上机**：phoc 对 layer surface 是否真在 native 帧定位（若 phoc 在 post-transform 空间定位 layer surface，则 NORMAL 映射恒成立、其余三个 transform 的换角属多余但无害——四步验收第 1 步同时判这一点）。

## 3. 验证（实跑）

### 3.1 机判脚本（基线 + 注入）

```
sh scripts/rotate-suggest-test.sh            # ALL GREEN, EXIT=0
sh scripts/rotate-suggest-test.sh --selftest # ALL GREEN
```

- 几何基线 **23 checks, 0 failures**（11 用例：4 transform × 1904×3040 实尺寸、四角互异、横屏 3040×1904 NORMAL/90、贴边 inset 恒等、小屏 clamp、退化 clamp、确定性）。
- `--selftest` 注入：`SWAPPED_CORNER` ⇒ `rot90-portrait x` 红；`IGNORE_TRANSFORM` ⇒ `rot90`+`rot270` corner 红（负向二）；clean 对照仍绿。
- 静态断言新增 5 条：点击接 `phosh_rotation_manager_set_transform`、监听 `notify::suggested-transform`、TOP 层、**UI 无 `g_timeout`**、meson 已收录。
- 状态机 6 用例 + 3 条注入 + 接线断言与第一步相同，全 PASS。

### 3.2 语法级编译

```
gcc -fsyntax-only -I src -I src/dbus -I /tmp/t84gen -I /tmp/t84gen/dbus -I /tmp/t84gen/libgnome-desktop \
    $(pkg-config --cflags gtk4 glib-2.0 gio-unix-2.0) -Wall -Wextra src/rotate-button.c
⇒ 0 输出（rotation-manager.c 亦过；余 2 条告警均为上游 is_phone/on_accelerometer_released 既有）
```

### 3.3 工作区

`git status --porcelain` = 本轮文件（`scripts/rotate-suggest-test.sh` M、`wt/` 未跟踪）+ 一条**非本轮**的 `.pi/plans/2026-12-01-查漏补缺派发.md`（父会话既有）；`build/phosh-src-0.58.0` 干净。

### 3.4 构建槽位

`build-slot take y700-elden:T84-ui --jobs 6` 两次尝试均**预算满**（lobcorp -j18、T82-b2 -j8、drvq -j6 在占）→ 按槽位工具自身口径只做单线程活（单文件 gcc、shell 脚本），未占槽。**无 drop 需要执行**（没 take 到）。全量 meson+ninja 验证待 dev 包与槽位。

## 4. 上机验收四步（真机需看）

1. **出现位置对**：锁旋转锁后把设备横握（|pitch|≥40° 持 300 ms）⇒ 按钮出现在**当前可见画面**的底左角附近（间隙≈一个钮径）；转成四个朝向各看一次，角应随 transform 换（90↔BR、180↔TR、270↔TL；见 §2 表）。若四朝向钮都钉在同一物理角，说明 phoc 在 post-transform 空间定位 layer surface —— 把 `anchor_for` 退化为恒 NORMAL 即可，一行改动。
2. **点击真的转**：点按钮 ⇒ 屏幕应旋到建议朝向 + 一次 `button-pressed` 震动；再点无反应（同值建议不重复弹）。
3. **超时消失**：弹钮后不动它 ⇒ ~5 s 内自行消失（manager 超时，UI 无计时器）；倾斜回自然/平放也消失。
4. **不遮挡**：呼出 OSK 打字、上下滑 home bar ⇒ 两者不被按钮推挤（exclusive-zone 0）、按钮不压在 OSK 中央区；锁屏/熄屏时按钮不出现（manager 在 unlock/blank 已停轮询复位）。

## 5. 与上游 phosh 的待查项

1. **`PhoshOsdWindow` 复用面**：OSD 是 OVERLAY 层 + 独占全屏 + `kbd-interactivity TRUE`，语义不合（会盖死交互）——本轮判为不可复用，但未实机验证 `PhoshSystemModal` 的 modal 状态副作用（`PHOSH_STATE_MODAL_SYSTEM_PROMPT` 会压 app 交互），上游化时要在 MR 描述里写明为何不用它。
2. **phoc layer surface 定位坐标系**（§2 末）：查 phoc `layer_surface` arrange 代码确认 anchor/margin 是 native 还是 post-transform 空间；决定 `anchor_for` 是否要简化。
3. **上游 #1165**（rotate button 需求，open）跟进时：按钮视觉是否走 phosh 现成 CSS（`phosh-osd-window` 圆角样式）还是新 css name `phosh-rotate-button`（本轮已挂该 class，样式表未加——真机默认无圆角样式，属预期）。
4. **`object-rotate-right-symbolic` 图标**在 phosh 图标主题内是否存在（本机未验；缺了换 `emblem-synchronizing-symbolic` 或自绘）。
5. `rotation_suggestions_enabled` 仍是编译期常量（第一步遗留）：上游化前需补 gsettings 键（建议与按钮一起进同一个 MR 系列）。

## 6. 残余风险

1. phoc 坐标系未证（§4 步骤 1 兼作判据）；判错也只是角不换，不挡功能。
2. 同值建议消费后 manager 若仍报同值，按钮保持隐藏直到属性变化——语义「一次建议一次确认」，与 AOSP 一致，但 UI 不重试。
3. CSS 样式未做（无 .css 改动），真机初见是方钮默认主题样式。
4. 全量 meson 构建仍卡环境缺 dev 包（非本改动引入）。
