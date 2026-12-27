# stevia !350 相邻隐患：locate_key 越界与 button_release NULL（t-20261227-56c1d8）— 2026-12-27

- 性质：**host-only + 补丁备料**。未上机、未部署、未外发（无 push/评论/issue/MR 改动）。
- 基线：!350 现 head `0079e0375fa38e5cdf8f2ae330293088093a61d9`（`src/pos-osk-widget.c` 与上机件
  `1e2295d` blob 同 `f4dd8ad3…`）；源码工作树 `/tmp/stevia-followup-20261227`。
- 补丁/日志：`phosh/stevia/stevia-350/drafts/stevia-350-followup-20261227/`。
- 状态词仅用：**未解 / 未证实 / 未上机 / 未部署**。

## 0. 结论（数字先行）

| 项 | 结论 | 状态 |
|---|---|---|
| `locate_key()` `y<off_y` | 已补 `y < off_y` 与 `row_num >= layer->n_rows` 两处边界，返回 NULL；host 单测通过 | host 验证 PASS；设备 **未上机** |
| `locate_key()` 负 row_num 的旧判断 | **复核纠正**：`g_return_val_if_fail (row_num < self->layout.n_rows)` 中 `row_num` 为 int、`layout.n_rows` 为 guint，负值转成无符号大数，比较为假 ⇒ 走 critical 返回 NULL，**不会**进 `get_row()` 越界读。此前报告“负 row 越界读”不成立 | host 复现确认 |
| `y<off_y` 但仍在 1 个 key_height 内 | int 截断使 `(off_y-key_height, off_y)` 映射到 row 0（点键盘上方空白区会命中 row0 键）；host 实测 `off_y-1` 在修前返回 `q`，修后 NULL | host 复现（设备可达性依赖分配高度，**未上机**） |
| `y>height` | 旧 967 行 critical（修前 qemu 实测 `FATAL-CRITICAL: row_num < self->layout.n_rows failed`）；修后静默 NULL | host 验证 PASS |
| `button_release_event()` NULL | 旧 1142 行 `g_return_val_if_fail(key != NULL)` critical 且 `self->current` 残留；修后 `cancel_press()` 清态并返回 PROPAGATE | host 验证 PASS；设备 **未上机** |
| 是否并入 !350 | 本轮按独立 follow-up 补丁 `0003` 备料（不改 !350 已推 head、不改 `t-20261227-9896f4` 的 T4 裁决）；外发/并入需用户批准 | **未部署** |

## 1. 可达性与影响面（代码路径 + host 证据）

### 1.1 `locate_key()`（`src/pos-osk-widget.c:955-990`，基线行号）

- 调用点：`key_press()`（按压/触摸 begin）、`touch_event()` UPDATE（1204）、`motion_notify_event()`（1235，
  鼠标按住移动）、`button_release_event()`（1141）、`on_long_pressed()`（1283）。
- 坐标来源：GTK 隐式 grab / 指针 grab 下，按下后手指或指针移出 widget 边界仍会把 UPDATE/MOTION 投递给本 widget，
  `y` 可为负或大于 `height` ⇒ **出界坐标可达**（`touch_event`/`motion_notify_event` 在判断 `KEY_DRAG` 之前就调用
  `locate_key`，故 `KEY_DRAG` 关闭时同样可达）。设备侧的具体轨迹阈值（约需高出键盘 1 个 key_height）**未上机**。
- 修前行为（逐条）：
  1. `y < off_y` 且 `(y-off_y)/key_height <= -1`：`row_num` 为负；由于 int/guint 比较转换，967 行
     `g_return_val_if_fail` 失败 → `G_LOG_LEVEL_CRITICAL` + 返回 NULL（**无越界读**）。
  2. `off_y - key_height < y < off_y`：C 的 int 向零截断使 `row_num == 0`，返回 row 0 的键（点键盘上方空白带误命中）。
  3. `y > height`（或 `row_num >= n_rows`）：967 行 critical + NULL；`g_test`/`G_DEBUG=fatal-criticals` 下直接 abort。
  4. `layer->n_rows < self->layout.n_rows` 的层：旧检查用 `layout.n_rows` 上界过宽，可能落到空 row，
     之后再在 `key != NULL` 处 critical。新检查改用 `layer->n_rows`。
- 修后：`y < off_y` 先返回 NULL；`row_num >= (int) layer->n_rows` 返回 NULL；不再打 critical，也不误映射 row0。
- 影响面：所有布局/层通用；`off_y = height - n_rows*key_height`，真实设备 `key_height = min_height/n_rows` 时
  `off_y` 可能 0–3 px（remainder）；但设备端从原生 `on_long_pressed` / drag 出界路径仍可用负 `y` 触发旧 critical。
  fixture 的 us-split 分配（`key_height=48`、`height=272` ⇒ `off_y=80`）是可复现的宿主几何。

### 1.2 `button_release_event()`（基线 1123-1149）

- 只在鼠标路径（touch END 不调用 `locate_key`）。旧逻辑：`self->current != NULL` 时按抬起坐标 `locate_key`；
  返回 NULL（落点在 spacer 或出界）→ `g_return_val_if_fail(key != NULL, PROPAGATE)`：打 critical 且直接返回，
  **不清理 `self->current`**（键保持按下态，下一次 press 会命中 `key_press` 的 “while another key is pressed” warning）。
- 可达条件：按下键后抬起落在 spacer/键盘外，且中间没有 crossing 的 motion 事件（有 motion 时
  `motion_notify_event` 已按 `accept=false` 调 `cancel_press()` 清掉 `current`）。真实指针一般有 motion；
  无 motion 的直落场景较少 ⇒ 设备可达性 **未证实/未上机**，但注入/设备事件可构造。
- 修后：`key == NULL` → `pos_osk_widget_cancel_press(self)` 并返回 `GDK_EVENT_PROPAGATE`（与跨入 spacer 时取消语义一致）。

## 2. 补丁与 host 单测

- 补丁：`phosh/stevia/stevia-350/drafts/stevia-350-followup-20261227/0003-osk-widget-Ignore-key-lookups-outside-the-keyboard.patch`
  - `src/pos-osk-widget.c`：`locate_key` 垂直边界（`y < off_y` + `row_num >= layer->n_rows`）；
    `button_release_event` NULL 分支 `cancel_press`（前向声明 `pos_osk_widget_cancel_press`）。
  - `tests/test-osk-split-layout.c`：新增 `/pos/osk-split-layout/locate-key-out-of-bounds`、
    `/pos/osk-split-layout/button-release-on-spacer`；既有 `spacer-not-pressable` 增
    `pos_osk_widget_set_key_height (widget, SURFACE_HEIGHT / 4)`，让测试假设的 `key_height=60`/`off_y=0` 成立
    （否则新 `y < off_y` 边界会正确拒绝原测试里 `y=30<off_y=40` 的坐标）。
- 复现/验证命令（aarch64 交叉 + qemu-aarch64 + Xvfb；既存 stevia 测试方式）：

  ```sh
  meson setup /tmp/svbuild/_f2 --cross-file=/tmp/svbuild/cross-aarch64-test.ini \
    -Dtests=true -Dgtk_doc=false -Dman=false -Dbuildtype=debugoptimized
  ninja -C /tmp/svbuild/_f2
  cd /tmp/svbuild/_f2 && xvfb-run -a meson test --print-errorlogs
  ```

  - 修前（只加测试）：`logs/red-test-osk-split-layout.log` rc=134；
    `not ok /pos/osk-split-layout/locate-key-out-of-bounds … '… off_y - 1' should be NULL`（此前只测负 row 时
    为 `FATAL-CRITICAL: pos_osk_widget_locate_key: assertion 'row_num < self->layout.n_rows' failed`）。
  - 修后：`logs/green-test-osk-split-layout.log` 6/6 OK，rc=0；全量 `logs/meson-test-f2b.log` **14/14 OK**（rc=0）。
- 补丁应用检查：在 `0079e03` 干净树 `git apply --check` 0003 通过；与 0004 顺序/联合应用通过。

## 3. 未解 / 未证实 / 未上机

- **未上机**：没有设备窗口证据；不声称“设备已修复”。设备上需在下一窗口验证从键上拖出键盘上方/下沿的日志
  `critical` 归零（夹具 `journal_counts()` 目前按文本 `"critical"` 计数，须改按 journal `PRIORITY`，**未证实**）。
- **未证实**：设备场景下 `button_release_event` NULL 路径的实际触发频率（可能需要无 motion 的注入或特定指针行为）。
- **未解**：`button_release_event` 落在相邻不同键但无 motion 时仍用落点键 `release_action`（而非 `current`），
  属于既有行为，本轮不改（避免扩大行为变更）。
- **未解**：`y` 在 `off_y-key_height..off_y` 的误映射已修；但 x 方向出界仍按既有逻辑落到行首/行尾键，
  本轮不改（不在本任务范围，未证实是否有需求）。
- 与 `t-20261227-9896f4`：**未改**其结论/草案/夹具 T4；`0003` 不改 `KEY_DRAG` 语义，若用户将来选 A1 可直接复用
  `locate_key` 出界返回 NULL。
