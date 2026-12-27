# stevia !350 上机后两个未解项：可能形态探索（裁决前设计/代码分析）— 2026-12-27

- 性质：**host-only 设计探索报告**。只读分析 + 本地数学复算 + host-only GLib 小实验；**未改 DUT 代码、
  未改夹具、未上机、未 push 远端、未部署任何件**。
- worktree：`/home/xuqianhui/y700-elden-wt/stevia-adjudication-20261227`（分支 `stevia-adjudication-20261227`，
  基于 `integrated-20261227b` 头 `c65a8cc6ed`）；主工作区 `/home/xuqianhui/y700-elden` 未改。
- 代码基准：`/tmp/stevia-rework-2626` 分支 `mr350-rework` 头 `0079e03`（= 上游 !350 现 head `0079e037`）
  与设备实测件 `1e2295d`（sha256 `42acc13b…`）的 `src/pos-osk-widget.c`、`src/pos-osk-key.c`、`src/pos-enums.h`、
  `src/phosh-osk-enums.h`、`src/layouts/us-split.json` **blob 完全相同**（见 §1.1），下文的 `src/pos-osk-widget.c`
  行号对两者一致；`src/pos-char-popup.c` 与两个测试文件因 rebase 到含 char-popup slide-select 的 main 而不同。
- 状态词仅使用：**未解 / 未证实 / 未上机 / 未部署**。

## 0. 结论（数字先行）

| 项 | 状态 | 摘要 |
|---|---|---|
| A) T4 key-drag 契约不符 | **未解** | 现状 DUT 语义 = **逐键提交**（跨键边界时 `key_release_action(current)` 提交旧键 + `key_press_action(new)` 按新键，释放时提交落点键）；草案期望「释放键=落点键」是夹具草案假设，与 DUT 代码及上游 `PHOSH_OSK_FEATURE_KEY_DRAG` 文档都不一致。本文给出 3 类形态（A1 改 DUT 延迟提交 / A2 改契约与夹具 / A3 混合·可配置），**推荐 A2**（!350 范围内；A1 属全局行为变更，建议另开设计 issue/MR）。 |
| B) 长按 central spring 触发 5×`POS_IS_OSK_KEY` | **未解** | 路径 = `pos_osk_widget_locate_key()` 对 spacer 返回 NULL（`pos-osk-widget.c:981-983`）→ `on_long_pressed()`（1280-1307）对 NULL 连调 5 个 `pos_osk_key_get_*`，每个 `g_return_val_if_fail(POS_IS_OSK_KEY(self))` 打一条日志；5 × 4 朝向 = 20 条，与 `checks-T3.tsv:94` 的 `pos_osk_key=20` 吻合。这 5 条是 **`G_LOG_LEVEL_CRITICAL`**（host 复现），报告里的“非 critical”是夹具按字符串 `"critical"` 计数的盲区（设备 raw journal 行未落盘 ⇒ 具体 PRIORITY 字段**未证实**）。**推荐 B①**（`on_long_pressed()` 入口 `if (key == NULL) return;`，约 2 行）+ 必做回归单测（`g_test_init` 下 critical 即 fatal，测试会先红后绿）。 |

推荐不替用户裁决；明确推荐与待裁决点见 §4。

---

## 1. 证据基线与代码定位

### 1.1 代码基准一致性（blob hash，本地 git rev-parse）

| 文件 | `1e2295d`（上机件源） | `0079e03`（!350 现 head） | 一致 |
|---|---|---|---|
| `src/pos-osk-widget.c` | `f4dd8ad3…` | `f4dd8ad3…` | 是 |
| `src/pos-osk-key.c` | `90b262dc…` | `90b262dc…` | 是 |
| `src/pos-enums.h` | `eb2a9423…` | `eb2a9423…` | 是 |
| `src/phosh-osk-enums.h` | `d801a838…` | `d801a838…` | 是 |
| `src/layouts/us-split.json` | `9de03b71…` | `9de03b71…` | 是 |
| `src/pos-char-popup.c` | `7dd87f08…` | `c6a3a62a…` | 否（main 的 slide-select 改动） |
| `tests/test-osk-widget.c` | `f2b6690b…` | `a3b3a840…` | 否（同上，多了 2 个 slide 测试） |
| `tests/test-osk-split-layout.c` | `c28d3b39…` | `5348e71c…` | 否（同上） |

结论：报告 §1.5/§1.6 的读数可用 `0079e03` 的 `pos-osk-widget.c` 行号直接定位。

### 1.2 A 的实测输出可用代码 + 几何机械复算（本地）

用夹具落盘的 `keymaps/keymap-T270.json`（`logical_w=950.232`、`u=55.896`、`key_height=55.952`、
`off_y=358.212`）按 `pos_osk_widget_locate_key()`（`pos-osk-widget.c:955-986`）的连续网格模型复算 T4 脚本
（`stevia-fixture-device.py:${drag_lines}` 8 步、`down→8×move→sleep100→up`）：

- `q→w`（q 中心 0.5u → w 中心 1.5u）：第 4 步进入 `w` ⇒ 提交 `q` + 按 `w`；`up` 提交 `w` ⇒ **`qw`**。
- `h→j`：同理 **`hj`**。
- `y→edge-spacer`（y 中心 `(697.5,384.0)` → `(936.258,439.951)`，row1 右端 0.5u spacer）路径：
  `y(0) → u(1) → i(3) → k(5) → l(6) → NULL(8)` ⇒ 进入 u 提交 y、进入 i 提交 u、进入 k 提交 i、
  进入 l 提交 k、进入 spacer 时 `cancel_press(l)`（l 不提交）⇒ **`yuik`**。
  与 `logs/checks-T4.tsv` 四朝向实测 `'yuik'` 逐字一致。
- `t→spring`：t 中心 4.5u → spring 中心 8.5u，第 1 步即进 spring ⇒ `cancel_press(t)`，**`''`**（PASS 项）。

### 1.3 B 的 5 次断言路径（本地 host 复现 + 代码定位）

见 §3.0 逐步表。要点：`g_debug` 的参数**总是求值**（GLib 宏直接展开成 `g_log_structured_standard(... __VA_ARGS__)`，
`-DG_LOG_USE_STRUCTURED` 在 `meson.build:44`；host 复现 `g_debug` 实参计数=1），所以 1287 行一次 `g_debug` 里的
`POS_OSK_KEY_DBG`（`pos-osk-key.h:26`）就贡献 2 次断言。

---

## 2. 裁决项 A：T4 key-drag 语义（跨键 drag 输出 `qw`/`hj`/`yuik`）

### 2.0 现状状态机（DUT = `0079e03`=`1e2295d`，逐行）

| 事件 | 代码 | 行为 |
|---|---|---|
| 按下（touch begin / button press） | `touch_event` 1177-1187 → `key_press` 1025-1042 → `key_press_action` 1013-1023 | `locate_key`；NULL（spacer）→ 直接 `PROPAGATE`，`current` 保持 NULL；否则 `current=key`、画按下、indicator、emit `key-down(symbol)` |
| 按住原地不动 | — | 仅长按手势（§3.2）；无 repeat（widget 的 `repeat_id` 只被取消、从不启动；backspace 重复在 `pos-input-surface.c:298-316` 由 `key-down` 启动） |
| 更新并跨到**另一可按键**（KEY_DRAG 开） | `touch_event` 1204-1214（touch）/ `motion_notify_event` 1235-1245（mouse） | `accept = KEY_DRAG && key != NULL` ⇒ `key_release_action(current)`（**提交旧键**：emit `key-symbol`+`key-up`，toggle 切层，menu 弹菜单；1090-1121）→ `key_press_action(key)`（按新键，emit `key-down`）|
| 更新并跨到 **spacer / NULL**（KEY_DRAG 开） | 同上 `accept=false` → `cancel_press`（1151-1165） | 取消 `current`（emit `key-cancelled`，不提交），`current=NULL`；此后 1201-1202 `if (!self->current) return PROPAGATE` ⇒ **本次手势余下部分不再取得任何键** |
| KEY_DRAG 关时跨任何边界 | 同上 `accept=false` | 取消（与既有横屏报告一致） |
| 抬起（TOUCH_END / TOUCH_CANCEL） | `touch_event` 1192-1198 | `if (current) release_action(current)` ⇒ 提交当前键。**注意 END 与 CANCEL 走同一路**，且不按抬起坐标重新 `locate_key` |
| 鼠标抬起 | `button_release_event` 1123-1149 | 按抬起坐标 `locate_key`；`g_return_val_if_fail(key != NULL)`（1142） |

上游对 `PHOSH_OSK_FEATURE_KEY_DRAG` 的文档（`src/phosh-osk-enums.h:31-37`）：

> When set crossing a key boundary by dragging the finger across the keyboard sends a `key-up` for the old key
> and a `key-down` for the newly touched key. Without this flags the key press is canceled.

⇒ **“逐键提交”是上游文档写明的契约**；草案 §7 T4 的「释放键=落点键」括号里写的 `accept = KEY_DRAG && key != NULL`
只说明「跨到 spacer 取消」，并不能推出「释放键=落点键」。这是本轮 12 FAIL 的直接来源。

### 2.1 行为边界表（事件 × 形态）

记号：A0 = 现状（逐键提交）；A1 = 改 DUT 延迟提交（释放键=落点键）；A3c = 逐键提交但 spacer/出界=“无键间隙”，
手势不终止、可重新取得键（见 §2.4）。

| # | 路径（KEY_DRAG 开） | A0 现状 | A1 延迟提交 | A3c gap 不终止 | 备注 |
|---|---|---|---|---|---|
| 1 | 同键 tap / 同键微动 | `q` | `q` | `q` | T4 PASS 项，各形态不变 |
| 2 | `q→w` 落 w | `qw` | `w` | `qw` | T4 FAIL 核心 |
| 3 | `q→w→e` 落 e | `qwe` | `e` | `qwe` | 逐键 vs 单次 |
| 4 | `q→w→e→w` 回退落 w | `qwe` | `w` | `qwe` | 回退不撤销已提交键 |
| 5 | `q→w` 拖回 q 落 q | `qwq` | `q` | `qwq` | |
| 6 | `t→spring` 落 spring | ``（取消 t） | ``（取消/无提交） | ``（松在间隙=取消） | T4 PASS 项 |
| 7 | `a→左 0.5u spacer`（邻接，无中间键） | `` | `` | `` | 干净的“进入 spacer 取消”判据 |
| 8 | `v→spring`（邻接） | `` | `` | `` | 同上 |
| 9 | `q→w→spring` 落 spring | `q`（w 被取消） | `` | `q` | 逐键提交下已提交的 q 不可撤回 |
| 10 | `y→edge spacer`（8 步斜线） | `yuik`（l 取消） | `` | `yuik` | 路径经过 u/i/k/l |
| 11 | `q` 按住拖过 spring 到 `y` 落 y | `q`（进 spring 即取消，之后不再取得键） | `y` | `qy` | A0 跨 spring 手势死亡；A1/A3c 可用 |
| 12 | KEY_DRAG 关：`q→w` | `` | `` | `` | 开关 gate 行为各形态不变 |
| 13 | `shift→a` 落 a | `a`（进 a 时先 release shift→切 CAPS，再按 a，落 a 提交 `a` 并切回）| `a`（途中不切层；a 本来小写）| `a` | 现状跨 toggle 会先切层再按新键（语义微妙，见 2.2 风险） |
| 14 | `shift→a→shift` 落 shift | `a` + 切到 CAPS | 无字符；切到 CAPS | `a`+切 CAPS | 落点键为 toggle |
| 15 | `q→backspace` 落 backspace | 进 backspace 时提交 `q`，key-down 启动 bs 重复计时；落 bs 提交一次删除 | 进 bs 不提交、不启动重复；落 bs 提交一次删除 | `q`+一次删除 | A1 需定义拖动中是否启动重复 |
| 16 | `q→backspace→w` 落 w | `q` + 一次删除（离开 bs 时提交）+ `w` | `w` | `q`+删除+`w` | A1 纯“只提交落点键”会丢删除 |
| 17 | 第二指按下（多指） | `TOUCH_BEGIN` 先 `release_action(current)` 提交第一指当前键 | 需决策：commit 或 cancel 第一指 pending | 同 A1 需决策 | 1177-1187 |
| 18 | 长按（char popup / 空格 cursor 模式 / caps-shift） | `on_long_pressed` 里 `cancel_press` 丢弃当前键（不提交），开 popup / 进 CURSOR 模式 | 同 A0（pending 被丢弃不提交） | 同 A0 | 1309 |
| 19 | `GDK_TOUCH_CANCEL` | 与 `TOUCH_END` 同路 ⇒ **会提交当前键** | 应只取消不提交 | 同 A1 | 1192-1197，潜在缺陷 |
| 20 | OSK 隐藏/焦点丢失导致 END 不到 | `current` 残留；下次 `TOUCH_BEGIN` 会 `release_action` 提交它（1178-1182） | 风险相同；pending 是“最后经过键”更易误提交 ⇒ 需 unmap/focus-out 取消 | 同 A1 | 需补 hook |
| 21 | 拖出键盘上方/下方（y 出界） | 上方：`row_num<0` 未检查下界 → `get_row` 越界读；下方：967 行 assertion（critical） | A1 需显式返回 NULL | 同 A1 | §3.3，未上机/未证实 |

### 2.2 形态 A1：改 DUT 为“延迟提交”（释放键 = 落点键，iOS/Android 触屏键盘惯例）

**语义契约（建议文字）**：`KEY_DRAG` 开启时，按住并拖过多个键只更新按下高亮与 indicator 弹窗；**不提交**中间键；
抬起时按抬起位置（落点键）提交一次（`key-symbol` + `key-up` + 切层/menu/delete 等 release 动作）；
落在 spacer / 键盘外 ⇒ 取消（``）；`key-down` 只在最初按下时发一次（或按子变体），`key-up`/`key-cancelled` 与之配对。

主流对照（常识层面，**未查证远端文档**）：iOS 键盘 / Android Gboard 的“按住滑到错键再抬手”是落点单次输入，
即 A1 语义；上游 stevia 现有 `KEY_DRAG` 是“跨边界即 key-up 旧键 + key-down 新键”（`phosh-osk-enums.h`），
更接近逐键打字。两者都是自洽的产品语义，只是目标不同。

**需处理的边界与实现落点**（对应 §2.1）：

| 边界 | 必须定义的规则 | 代码落点 |
|---|---|---|
| 跨多键/回退 | 中间键只换高亮，不提交；落点键提交一次 | `touch_event` 1204-1218、`motion_notify_event` 1235-1249 换新 helper |
| 入/出键盘、spacer/spring | 进入“无键区”只熄灭高亮、保留手势；回到键上重新高亮；结束在无键区 ⇒ 取消 | 需把「手势活跃」与 `self->current` 解耦（现 1201 `if (!self->current) return` 会永久终止手势）；新增 `gboolean drag_active`（或 `PosOskKey *hover`） |
| 释放定位 | `TOUCH_END` 与 `button_release_event` 都用抬起坐标 `locate_key`（对齐两路） | 1192-1198 vs 1123-1149 |
| `TOUCH_CANCEL` | 只取消、不提交（现与 END 同路是缺陷） | 1192-1197 |
| 关闭开关 | `KEY_DRAG` 关：跨边界仍 `cancel_press`（现状保持） | 1206/1237 |
| 弹窗/长按 | 长按触发时 `cancel_press` 丢弃 pending（不提交）；popup 自己的手势接管 | `on_long_pressed` 1309 |
| repeat / backspace | 建议：拖动途中不发射 `key-down`（不启动 bs 重复）；落点=backspace 时 release 阶段由 `key-symbol` 触发一次删除（`submit_symbol` 自身会 `set_backspace_pressed`，见 `pos-input-surface.c:584-604`）。原“按住 backspace 重复”仍由按住同键时的 `key-down` 路径保留 | `key_press_action` 1013-1023 / `release_action` 1090-1121 / `pos-input-surface.c:554-562,298-316` |
| 切层 toggle | 作为落点键在 release 才 `switch_layer`；途中经过 shift/123 不切层（顺带修掉 A0 第 13 行的微妙行为） | `release_action` 1090-1119、`switch_layer` 904-938 |
| 输入上下文/完成引擎 | 只有落点键的 `key-symbol` 进 IM/completer（`pos-input-surface.c:584-630`）；无中间字符 ⇒ 不需要“回滚”，也不污染 completion/preedit | — |
| 多指 | 第二指 `TOUCH_BEGIN` 时对第一指 pending 必须二选一（建议 commit，避免丢用户已按的键；或 cancel 更保守）——待裁决子项 | 1177-1187 |
| 隐藏/焦点丢失 | unmap / focus-out / layer 切换时 `cancel_press`，避免 stale current 被下一次 BEGIN 提交 | 需新增取消点；`pos_osk_widget_set_mode` 2102-2130 |
| indicator 弹窗 | `show_indicator_popup` 跟随当前 hover 键（1013-1023 中调用） | — |

**关键伪代码（示意，不改 DUT）**

```c
/* 新增：只更新视觉/indicator，不提交 */
static void
pos_osk_widget_key_enter (PosOskWidget *self, PosOskKey *key)
{
  if (self->current)
    pos_osk_widget_set_key_pressed (self, self->current, FALSE);
  self->current = key;
  pos_osk_widget_set_key_pressed (self, key, TRUE);
  pos_osk_widget_show_indicator_popup (self, key);
}

/* touch_event GDK_TOUCH_UPDATE 的 accept 分支（原 1211-1213） */
if (accept) {
  pos_osk_widget_key_enter (self, key);   /* 不再 release_action(current) */
  return GDK_EVENT_STOP;
} else if (key == NULL) {                 /* 进入 spacer/出界：手势保留，仅取消高亮 */
  if (self->current) {
    pos_osk_widget_set_key_pressed (self, self->current, FALSE);
    pos_indicator_popup_hide (self->indicator_popup, FALSE);
    g_signal_emit (self, signals[OSK_KEY_CANCELLED], 0, pos_osk_key_get_symbol (self->current));
    self->current = NULL;
  }
  return GDK_EVENT_STOP;                  /* 需 self->drag_active 才能继续，见上表 */
}

/* TOUCH_END（原 1192-1197；CANCEL 拆开） */
if (event->type == GDK_TOUCH_END) {
  PosOskKey *key = pos_osk_widget_locate_key (self, event->x, event->y);
  if (key && key == self->current)
    pos_osk_widget_key_release_action (self, key);   /* 提交落点键 */
  else
    pos_osk_widget_cancel_press (self);
} else { /* GDK_TOUCH_CANCEL */
  pos_osk_widget_cancel_press (self);
}
```

**改动面**：`src/pos-osk-widget.c`（`touch_event` 1167-1223、`motion_notify_event` 1227-1252、`key_release_action`
1090-1121 需与“仅视觉取消”分离、`key_press_action` 1013-1023、`on_long_pressed` 1309、`set_mode`/取消点、
新字段 `drag_active`/`hover`；约 60–100 行）、`src/phosh-osk-enums.h` 31-37 文档、`tests/test-osk-widget.c`
新增 KEY_DRAG 测试组、夹具 T4 期望全部改。

**风险/回归点**：
- 全局行为变更：影响所有布局与所有已启用 `key-drag` 的用户；不新增 GSettings 开关则无兼容回退。
- 信号契约变化：`key-down`/`key-up` 配对、haptic 反馈（`on_osk_key_down` → `trigger_feedback`，`pos-input-surface.c:554-562`）
  的触发次数（每键一次 vs 一次）；backspace 重复启动时机；completion 输入流。
- 246 行/多指/隐藏/取消路径都要补规则（表 2.1 第 17、19、20 行），任一漏掉会出现“幽灵提交”或“丢键”。
- 与 !350 主题（spacer 键 + 宽布局）不同层：reviewer 很可能要求拆成独立 MR/issue（需上游设计讨论；
  当前 `outbound-20261227.md` 显示 !350 无新评审回复，维护者未对这语义表态 ⇒ **未证实**上游是否接受）。
- 夹具 T4 的 12 FAIL 全部会转 PASS（q→w→`w`、h→j→`j`、y→edge→``），但需重上机复测（**未上机**）。

**测试改动**：`tests/test-osk-widget.c` 新增 `KEY_DRAG` fixture（`PhoshOskFeatures` = `PHOSH_OSK_FEATURE_KEY_DRAG`），
用现有 `slide_send()`（`test-osk-widget.c:166-183`）发 `TOUCH_BEGIN/UPDATE/END`，断言 `key-symbol` 序列：
`q→w`=`"w"`、`q→w→e→w`=`"w"`、`q→w→e`=`"e"`、`t→spring`=`""`、`a→左spacer`=`""`、`q→w→spring`=`""`、
`q→spring→y`=`"y"`、`TOUCH_CANCEL`=`""`、`shift→a`=`"a"`、第二指按下行为按裁决固定。

### 2.3 形态 A2：改契约/夹具（语义 = 逐键提交；含 spacer 取消边界）

**语义契约（建议文字，可写进草案 §7 T4 与测试注释）**：
- `KEY_DRAG` 开：手指每跨过一个可按键边界，提交刚离开的键（`key-symbol`+`key-up`），按下新进入的键（`key-down`）；
  释放时提交手指所在键。
- 进入非按键区（spacer / 键盘外）或 `KEY_DRAG` 关：取消当前键（`key-cancelled`，不提交），**并结束本次手势**
  （本次触摸内不再取得新键，直到下一次按下）。已提交的中间键不撤回（“spacer 取消”只取消落在其上的那个键）。

**行为边界**：同 §2.1 的 A0 列（全部为 DUT 现状；`q→w`=`qw`、`h→j`=`hj`、`y→edge`=`yuik`（路径派生）、
`t→spring`=``、`a→左spacer`=``、`v→spring`=``、`q→w→e`=`qwe`、`q→spring`=`qwer`、KEY_DRAG 关=`''`）。

**改动面（不改 DUT 代码）**：
1. `phosh/stevia/stevia-350/drafts/fixture-draft-20261226.md` §7 T4：改期望文字（`q→w` 期望 `qw`、`h→j` 期望 `hj`）、
   替换/拆分 `y→edge-spacer` 用例（见下）、补“跨 spacer 只取消落点键、已提交中间键保留”的口径。
2. `phosh/stevia/stevia-350/scripts/stevia-fixture-device.py` 的 `phase_t4()`（约 940-1046 行）：
   - 把 `drag-y-to-edge-spacer`（期望 `''`）改成**邻接键→spacer 硬判**：`drag-a-to-left-spacer`
     （`a` 中心 1.0u → row1 左 0.5u spacer 中心 0.25u，8 步，不经其他键）期望 `''`；或 `drag-v-to-spring`
     （row2 `v` 中心 5.0u → spring 中心，邻接）期望 `''`。这两个用例在任何语义变体下都稳定。
   - 若仍想保留“长路径跨多键 + spacer”，改用**参考模型算期望**（夹具有 `keymap.json` 与 path 生成函数，
     按 `locate_key` 连续网格 + 逐键提交规则预测键序，断言 actual == predicted），不写死 `yuik`。
   - 新增硬判：`drag-q-to-w-to-e`→`qwe`（逐键提交直判）、`drag-q-to-spring`→`qwer`（多键后进入 spacer）、
     `drag-t-to-spring`（现存用例，`''`）、以及“进入 spacer 后不再取得键”：`t→spring→y` 落 y ⇒ `''`（现 1201 的早退保证）。
3. `phosh/stevia/stevia-350/drafts/README.md` 1.1 节与 `phosh/stevia/reports/stevia-350-fixture-device-20261227.md`
   §1.6/§4：FAIL 归因改为“草案期望与 DUT/上游文档语义不一致”，不再记为 DUT 缺陷（并记裁决来源）。
4. （可选加固，DUT 侧只加测试与文档、不改行为）：`tests/test-osk-widget.c` 新增 `KEY_DRAG` 测试组把上述契约钉死
   （现状即绿，防回归；同时把 !350 引入的 `&& key != NULL` guard 纳入测试）；`src/phosh-osk-enums.h` 31-37
   `PHOSH_OSK_FEATURE_KEY_DRAG` 文档补一句“crossing into a non-pressable area (e.g. a spacer) cancels the key press.”

**风险**：
- 用户观感：如果产品上期望 iOS 式“滑到目标键只出目标键”，A2 会保留 `qw` 的“多打一个字母”行为；
  该期望目前只在夹具草案里出现，没有上游/用户书面需求支撑（**未证实**为真实需求）。
- 测试可重复性：长路径期望依赖步数/取整（本机复算表明 8 步下 `yuik` 确定），必须用邻接用例或参考模型，
  否则换步数/换几何即误红。
- 需要在报告/草案里显式记录裁决，避免下轮再被同一问题卡住。

**测试改动**：见上（夹具脚本 + 草案 + 报告；可选 DUT 单测/文档）。**未上机**：改完后需一个设备窗口重跑 T4 四朝向。

### 2.4 形态 A3：混合 / 可配置 / 其他形态

| 子形态 | 内容 | 收益 | 代价 / 风险 |
|---|---|---|---|
| A3a 可配置 feature | 新增 `PhoshOskFeatures` 成员（如 `key-drag-commit-on-release`，nick 进 GSettings schema），默认保持现状 | 两种语义共存、可 A/B | 需改 `phosh-osk-enums.h`、schema、pms 设置 UI 与文档、两套测试；上游接受度低（**未证实**）；明显超出 !350 范围 |
| A3b 按 key use 分流 | 字符键（`USE_KEY`/`USE_DELETE`）延迟到 release，`USE_TOGGLE`/`USE_MENU` 按下/跨界即生效 | 保留功能键即时反馈 | 语义不一致、实现状态更多（两套提交时机）；收益小 |
| A3c spacer 透明间隙 | 保留逐键提交；但进入 spacer/出界只熄灭高亮+`key-cancelled`，**手势不终止**（可离 gap 后重新取得键）；松在 gap 才取消 | 修掉“跨 spring 手势死亡”（表 2.1 第 11 行：`q→spring→y` 从 `q` 变 `qy`）；对现有 T4 输出**无变化**（`t→spring`=`''`、`y→edge`=`yuik` 不变）| 仍需改 DUT（新增 `drag_active`/hover，约 30 行）；不满足“释放键=落点键”；需定义 gap 内 indicator 隐藏与 `key-cancelled` 时机 |
| A3d 按布局配置 | layout JSON 增加键语义字段 | 分布局实验 | 违背“布局只描述几何/键”的数据边界；无先例；不推荐 |

### 2.5 A 对比表与推荐

| 形态 | 行为（q→w / y→edge / t→spring） | 改动面 | 风险 | 测试改动 | 推荐 |
|---|---|---|---|---|---|
| **A1** 改 DUT 延迟提交 | `w` / `` / `` | 大：`pos-osk-widget.c` 60-100 行 + 枚举文档 + 单测；全局行为变更 | 高：信号/反馈/bs-repeat/多指/CANCEL/隐藏都要补规则；跨 toggle、backspace 语义变化；上游需重新设计讨论；与 !350 主题不符 | 新 KEY_DRAG 单测组；T4 期望全改（结果 12 FAIL→PASS） | 另开 issue/MR 讨论；不并入 !350 |
| **A2** 改契约/夹具（逐键提交） | `qw` / `yuik`（或改用邻接用例判 ``）/ `` | 小：草案 §7 T4 + 夹具 `phase_t4()` + 报告；可选 DUT 仅加测试/文档 | 低：与上游文档一致；需接受“多打一字母”的产品语义；测试需改邻接用例/参考模型以免路径脆性 | 夹具用例替换+新增；可选 `test-osk-widget.c` KEY_DRAG 测试 | **推荐（!350 范围内）** |
| **A3a** 新 feature flag | 可配 | 很大：enum+schema+pms UI | 中高：上游流程与维护成本 | 双套测试 | 不推荐 |
| **A3b** 按 key use 分流 | `w`(字符键) 但功能键即时 | 中 | 中：不一致语义 | 中 | 不推荐 |
| **A3c** spacer 透明间隙 | `qw` / `yuik` / ``（跨 spring 续拖可用） | 中：30 行 + 状态字段 | 低中：需定义 gap 语义；不解决主争议 | 中 | 可作为 A2 的后续增强项（另议） |
| **A3d** 按布局配置 | 可配 | 中 | 高：数据边界 | 中 | 不推荐 |

**推荐（待用户裁决）**：本轮 !350 采 **A2**；把「key-drag 释放键语义是否改为落点键」写成独立设计 issue/后续 MR（A1 方案与
待决策点见 §2.2、§4.3）。若用户产品口径明确要 iOS 式落点单次，则按 A1 立项，且需要新设备窗口重跑 T4 全部用例（**未上机**）。

---

## 3. 裁决项 B：长按 central spring 触发 5×`POS_IS_OSK_KEY` assertion

### 3.0 断言路径逐步分解（DUT `pos-osk-widget.c` = `0079e03`/`1e2295d`）

长按 spring 的中心 `(lw/2, row0.cy)=(8.5u,384.0)` → `on_long_pressed(self, x, y)`（1280）→
`key = pos_osk_widget_locate_key(self, x, y)` 返回 **NULL**（955-986，spacer 分支 981-983）：

| # | 行 | 语句 | getter（`pos-osk-key.c`） | NULL 时返回值 + 日志 | 后续 |
|---|---|---|---|---|---|
| 1 | 1287 | `pos_osk_key_get_label (key)`（`POS_OSK_KEY_DBG`，`pos-osk-key.h:26`） | `pos_osk_key_get_label` 380 | `NULL` + `g_return_val_if_fail (POS_IS_OSK_KEY (self), NULL)` | `?:` 取第二项 |
| 2 | 1287 | `pos_osk_key_get_symbol (key)` | `pos_osk_key_get_symbol` 413 | `NULL` + 断言 | `g_debug` 打印（参数必求值） |
| 3 | 1289 | `g_strcmp0 (pos_osk_key_get_symbol (key), " ")` | 同上 413 | `NULL` + 断言 | `!= 0`，不进空格分支 |
| 4 | 1297 | `pos_osk_key_get_use (key) == POS_OSK_KEY_USE_TOGGLE` | `pos_osk_key_get_use` 328 | **`1.0`（= `POS_OSK_KEY_USE_DELETE`）** + 断言 | `!= TOGGLE` ⇒ `&&` 短路，**不**调 `get_layer`（故 5 次而非 6 次） |
| 5 | 1305 | `symbols = pos_osk_key_get_symbols (key)` | `pos_osk_key_get_symbols` 446 | `NULL` + 断言 | 1306 `if (symbols == NULL …) return;` ⇒ 不开 popup、不发信号、不 `cancel_press` |

计数核对：每次长按 5 条；T3 每朝向阴性 2 长按 spring 一次（`stevia-fixture-device.py:857-866`，`long-press … 900`）
× 4 朝向 = **20**，与 `logs/checks-T3.tsv:94` `pos_osk_key=20 other=20 a11y_probe=1228` 吻合
（`other=20` 是同一批 20 行被 `assertion` 通用计数命中，`journal_counts()` `stevia-fixture-device.py:553-565`）。

### 3.1 “非 critical” 口径纠正（host 复现；设备 PRIORITY 字段未证实）

- `g_return_val_if_fail` 的日志级别是 **`G_LOG_LEVEL_CRITICAL`**：
  - host 复现（`gcc` + GLib 2.88，`-DG_LOG_USE_STRUCTURED`）：自定义 writer 输出 `LEVEL=0x8`（= `G_LOG_LEVEL_CRITICAL`）、
    `MESSAGE=[main: assertion 'FALSE' failed]`；`G_DEBUG=fatal-criticals` 下进程 **SIGABRT**（rc=134）。
  - GLib 测试框架下同样 fatal：`g_test_init()` 后调 `g_return_if_fail(FALSE)` → 输出
    `not ok /x/crit - FATAL-CRITICAL: t1: assertion 'FALSE' failed` + `Bail out!`（rc=134）。
  - **消息文本本身不含 "critical" 字样**（结构化日志只在 PRIORITY 字段里）。stevia 的 journald 输出行因此形如
    `… g_return_val_if_fail: assertion 'POS_IS_OSK_KEY (self)' failed`；夹具 `journal_counts()` 用
    `sum(1 for l in lines if "critical" in l.lower())`（`stevia-fixture-device.py:559`）匹配不到 ⇒ `critical=0`。
- 结论：报告 §1.5 “非 critical” 是**夹具字符串计数的盲区**；这 20 条按 GLib 语义是 critical 级。
  **未证实**：设备 journal 的原始 `PRIORITY` 字段未落盘（artifacts 里只有聚合计数），下轮应存
  `journalctl --user -u mobi.phosh.OSK -o json` 或直接用 `journalctl -p crit`。
- 影响评估：`G_MESSAGES_DEBUG` 未开也会打（`g_debug` 参数求值）；不影响功能/输入/PID，但：`G_DEBUG=fatal-criticals`
  或 systemd `LogLevelMax`/崩溃收集策略下会放大；单元测试里是直接 **Bail out**；日志噪声与“critical 应为 0”的门禁口径冲突。
  因此“是否需要修”倾向**是**（不是纯装饰）。

### 3.2 为什么 spacer 没有 key 仍走 long-press

- 长按手势挂在 **widget** 上而不是键上：`pos_osk_widget_init` 1898-1903
  （`GTK_TYPE_GESTURE_LONG_PRESS`, `"widget", self`, `"propagation-phase", GTK_PHASE_CAPTURE`, `"delay-factor", 0.5`）。
  键不是 widget（同文件注释 `TODO: until keys are widgets`），无法按 key attach/disable。
- 按下路径对 spacer 有 guard：`touch_event` 1177-1186 → `key_press` 1025-1041 → `locate_key` 返回 NULL →
  1029-1030 `if (key == NULL) return GDK_EVENT_PROPAGATE;`，`current` 保持 NULL，无 `key-down`。
- 但手势照常识别：按下保持 0.5×`gtk-long-press-time`（默认 500ms ⇒ 约 250ms）后 `pressed` 信号 → `on_long_pressed`；
  此时才重新 `locate_key(x,y)`（1283）拿到 NULL，之后 5 个 getter 连续断言。
- 无输入/无弹窗/无崩溃的原因：1305-1307 `symbols == NULL` 提前 return；全程没 emit 信号、没 `cancel_press`
  （`current` 本来 NULL）、没改 mode、没建 popup。

### 3.3 同文件其他 NULL / 越界隐患（读代码发现；**未解**，非本轮裁决项）

| 位置 | 现象 | 评估 |
|---|---|---|
| `locate_key` 966-969 | `row_num = (int)((y - off_y) / key_height)`；无下界检查；`y < off_y` 时负值传入 `pos_osk_widget_get_row(self, guint row)`（368-373 无边界检查）⇒ 越界读 rows。`y` 超过键盘底部时 `row_num >= layout.n_rows` 触发 967 行 `g_return_val_if_fail`（此宏也是 critical + 返回 NULL）。正常 4 行布局 `off_y=0`，只在“拖/按到键盘外（y<0 或 y>height）”触发；T4 未测出界拖动（**未证实**设备上是否可达，GTK 触摸/指针 grab 可能继续投递界外坐标） | 建议单独修：`if (row_num < 0 || row_num >= self->layout.n_rows) return NULL;` 并明确出界语义（A1 的释放定位会扩大该调用面） |
| `button_release_event` 1141-1142 | `g_return_val_if_fail (key != NULL, …)`；按在键上、无 motion、直接松在 spacer 时 `current` 非空且 `key==NULL` ⇒ critical | 同类 NULL 断言；鼠标路径才有（touch END 不 locate） |
| `pos_osk_key_get_use` 328 返回 `1.0` | NULL 时默认值落到有效枚举 `POS_OSK_KEY_USE_DELETE`；若未来枚举顺序/分支调整（例如默认值语义等于 `TOGGLE`），会误进 `set_caps_lock` 等路径 | 说明“靠 getter 默认值兜底”不可靠，应在调用点 guard |
| `pos-indicator-popup.c:123` | `g_assert (POS_IS_OSK_KEY (key))` | 若 NULL 进 `key_press_action` 会 abort（当前 press 入口有 guard，暂无触发点） |

### 3.4 B 的修复形态

#### 形态 B①：`on_long_pressed` 入口对 NULL guard（最小，推荐）

```c
/* src/pos-osk-widget.c on_long_pressed (1280-1287) */
   PosOskKey *key = pos_osk_widget_locate_key (self, x, y);
   GStrv symbols = NULL;
   GdkRectangle rect = { 0 };

+  /* Spacers (and anything else that isn't a pressable key) can't be long pressed */
+  if (key == NULL)
+    return;
+
   g_debug ("Long press '%s'", pos_osk_key_get_label (key) ?: pos_osk_key_get_symbol (key));
```

- 语义：长按 spacer / 任何 `locate_key` 返回 NULL 的位置 = no-op（与按住 spacer 的按下路径一致：
  `key_press` 1029-1030 也是 `if (key == NULL) return`）；正常键（含 space 长按 cursor、caps-shift、带音标字符）
  路径完全不变。断言从 5 条/次 → 0。
- 改动面：`src/pos-osk-widget.c` 1 个函数 +2~3 行（可选把 `g_debug` 放 guard 之后，否则即使加了 guard 但调试行
  仍在前面还会断言——必须挪）；0 新 API、0 schema、0 行为变更。
- 风险：极低。唯一要检查的是 `locate_key` 的其它 NULL 来源（§3.3）也一起被 no-op 吞掉——对长按而言合理。
- 测试：见 §3.6。
- 顺带：可把 `pos_osk_widget_cancel_press` 之类无需调用（spacer 本来无 `current`）；不改。

#### 形态 B②：长按路径显式“可长按性”判定 helper（更自文档化）

```c
static gboolean
pos_osk_widget_key_is_long_pressable (PosOskKey *key)
{
  if (key == NULL)
    return FALSE;
  if (pos_osk_key_get_use (key) == POS_OSK_KEY_USE_SPACER)
    return FALSE;
  /* 空格（cursor 模式）与 caps 层 shift（caps lock）有专门长按语义 */
  if (g_strcmp0 (pos_osk_key_get_symbol (key), POS_OSK_SYMBOL_SPACE) == 0)
    return TRUE;
  if (pos_osk_key_get_use (key) == POS_OSK_KEY_USE_TOGGLE &&
      pos_osk_key_get_layer (key) == POS_OSK_WIDGET_LAYER_CAPS)
    return TRUE;
  return pos_osk_key_get_symbols (key) != NULL;
}
/* on_long_pressed: if (!pos_osk_widget_key_is_long_pressable (key)) return; */
```

- 语义同 B①；把“哪些键能长按”写成可读谓词，未来新增 `PosOskKeyUse` 时显式决定。
- 注意顺序：不能简单按“非字符就跳过”，因为 space/caps-shift 的长按有既有功能（1289-1303）。
  该谓词内部仍要调 `pos_osk_key_get_*`，但在 `key == NULL` 时先返回，所以 NULL 断言同样归零。
- 改动面：~15 行 + 测试。风险：略高于 B①（多一层逻辑要维护）；对现有键行为等价。
- 适用：若上游 reviewer 偏好显式 API/谓词，或未来还有别的“不可按”key use。

#### 形态 B③：调整断言 / getter 契约（不推荐）

| 变体 | 做法 | 问题 |
|---|---|---|
| B③a getter NULL-tolerant | `pos_osk_key_get_*` 把 `g_return_val_if_fail (POS_IS_OSK_KEY (self), …)` 改成 `if (self == NULL) return …;` 或 `g_return_val_if_fail (self == NULL || POS_IS_OSK_KEY (self), …)` | 弱化整个 GObject 类型不变量，掩盖所有调用点的真 bug（含 §3.3 的 `button_release`）；`get_use` 的 1.0 兜底仍在；`pos-indicator-popup.c:123` 的 `g_assert` 也不一致；上游不会接受 |
| B③b `locate_key` 契约改为返回 spacer key | 让长按拿到 spacer 键再判断 `use` | 与同文件 `test_split_layout_spacer_not_pressable`（`tests/test-osk-split-layout.c:194-197` 断言 NULL）冲突；按下路径/释放路径都要 `use != SPACER` 判定，等于拆掉 `&& key != NULL` guard 的收益 |
| B③c 改 `POS_IS_OSK_KEY` 宏 | 让 NULL 视作合法 | 更糟：所有 GObject 类型检查失效；且宏由 `G_DECLARE_FINAL_TYPE` 生成 |

结论：B③ 不应采用；断言本身是对的，问题是 `on_long_pressed` 缺 NULL guard。

### 3.5 B 对比表

| 形态 | 长按 spacer 行为 | 改动面 | 风险 | 测试 | 推荐 |
|---|---|---|---|---|---|
| **B①** 入口 `if (key == NULL) return;` | no-op，0 断言 | `pos-osk-widget.c` +2~3 行 | 极低 | 新单测 us-split spring 长按；T3 观察项转 PASS | **推荐** |
| **B②** `key_is_long_pressable()` 谓词 | 同上 + 可读谓词 | ~15 行 | 低 | 同上 | 备选（若偏好显式） |
| **B③a** getter NULL-tolerant | no-op 但全局弱化 | `pos-osk-key.c` 多处 | 高（掩盖 bug、与 g_assert 不一致） | — | 不推荐 |
| **B③b** locate_key 返回 spacer | 需改契约 | 大 | 高（破坏既有测试/按下路径） | 需改既有单测 | 不推荐 |
| **B③c** 改宏 | — | 大 | 极高 | — | 不推荐 |

### 3.6 回归测试形式（B 题 ④，必做，与选哪个形态无关）

1. **DUT 单测（host，`meson test`）**：`tests/test-osk-widget.c` 新增
   `/pos/osk-widget/long_press_spacer`（或放进 `test-osk-split-layout.c` 的 widget 测试，但需要 Gtk 窗口与手势，
   放 `test-osk-widget.c` 的 SlideFixture 更顺）：
   - fixture 用 us-split 布局（`pos_osk_widget_set_layout(f->osk, "xkb:us-split", "us", "English (US) (Split)", "us-split", NULL, &err)`，
     同 `tests/test-osk-split-layout.c:31-43` 的 `create_widget_for_layout` 参数）；
   - 找到 row0 的可展开 spacer（`pos_osk_key_get_use == POS_OSK_KEY_USE_SPACER && pos_osk_key_get_expand`），
     算中心 `kx = layer->offset_x + box->x + box->width/2`、`ky = box->y + box->height/2`（`get_popup_pos` 同法 1058-1067）；
   - `slide_send (f, GDK_TOUCH_BEGIN, kx, ky); slide_wait (300); slide_send (f, GDK_TOUCH_END, kx, ky); slide_wait (20);`
   - 断言：`f->osk->char_popup == NULL`、`f->typed->str == ""`、`pos_osk_widget_get_mode(f->osk) == POS_OSK_WIDGET_MODE_KEYBOARD`。
   - **判别力**：`tests/meson.build:16-18` 设 `G_DEBUG=gc-friendly,fatal-warnings`，GLib 测试框架对 CRITICAL 本就
     fatal：修前该测试会以 `FATAL-CRITICAL … POS_IS_OSK_KEY` Bail out（host 复现该机制），修后转绿。
   - 同时加阳性对照：同一 us-split fixture 长按 `e`/`u` 仍开 popup（或用现有 us 布局的 2 个 slide 测试覆盖）。
2. **设备夹具（需设备窗口，当前**未上机**）**：
   - `stevia-fixture-device.py` 的 `journal-pos-osk-key-assertion-observation`（921-926 行）从 `SKIP` 观察项
     升级为硬判：`pos_osk_key == 0` 且 `pos_osk_key_assertion` 不再出现；T3 阴性 `negative-longpress-spring`
     （857-866 行）继续硬判“无输入、无弹窗”。
   - `journal_counts()`（553-565 行）的 critical 计数改为按 journal priority 判
     （`journalctl -o json` 的 `PRIORITY <= 2`，或 `journalctl -p crit`），避免“消息文本无 critical 字样”的盲区；
     同时保留 raw journal 落盘。
3. **不新增设备动作的静态检查**（可选）：`grep -n "locate_key" src/pos-osk-widget.c` 核对所有调用点对 NULL 的处理
   （本次核对：1029/1141/1204/1235/1283 + 测试；只有 1283 无 guard 且无前置 NULL 检查，1141 由 1139 `if current==NULL`
   间接保护）。

### 3.7 B 推荐

**B①**（`on_long_pressed` 入口 `if (key == NULL) return;`，并把 `g_debug` 挪到 guard 之后），
外加 §3.6 的单测（必做）与夹具观测项升级（下一设备窗口）；顺带在报告/草案把“非 critical”措辞更正为
“G_LOG_LEVEL_CRITICAL（journal 文本不含 critical 字样，夹具字符串计数盲区）”。若同时做 A2，可把 B① 放进同一
follow-up 提交（!350 改了 `locate_key`/`key_press` 的 NULL 处理，长按入口漏了同一守卫，属同主题收尾）。

---

## 4. 推荐与下一步（不替用户裁决）

### 4.1 裁决项 A
- **建议**：!350 采 **A2**（把 T4 契约改成“逐键提交”，夹具用例改写：邻接键→spacer 硬判 `` + 参考模型算长路径期望；
  报告 §1.6 归因改为契约不一致而非 DUT 缺陷）。理由：DUT 行为与上游 `phosh-osk-enums.h` 文档一致；
  改 DUT（A1）是全局语义变更、跨出 !350 主题、需处理 10+ 边界并重跑全部 T4/T3/T2。
- **若用户产品口径要“释放键=落点键”**：按 A1 单独立项（issue/MR），用 §2.2 的边界表与伪代码实现，
  并在独立设备窗口重跑 T4 四朝向（**未上机**）。
- **待裁决**：① 采 A2 还是 A1？② 若 A1：spacer/出界是“取消”还是“可续拖间隙”（A3c）？backspace 过键是否启动重复？
  多指第二指按下时前一指 pending 是 commit 还是 cancel？是否新增 feature 名/GSettings 兼容开关？

### 4.2 裁决项 B
- **建议**：采 **B①**（2-3 行 guard + 单测），下一设备窗口把 T3 观察项升为硬判（`pos_osk_key==0`）并修夹具 critical 计数口径。
- **下一步**：B 的改动可立即做（不依赖 A 的裁决）；单测在 host `meson test` 可判，设备侧只差一次复测（**未上机**）。

### 4.3 下一步建议顺序
1. 用户在 A2 / A1 之间裁决；B 可先按 B① 落地。
2. 若 A2：改 `fixture-draft-20261226.md` §7 T4 + `stevia-fixture-device.py` `phase_t4()` + 报告 §1.6/§4；
   加 `test-osk-widget.c` KEY_DRAG 契约单测（可选）；B① 同批或单独提交。
3. 下一个设备窗口：重跑 T3（验 B① 后 `pos_osk_key=0`）+ T4（验新判据），并落盘 raw journal。
4. 不新增包/部署物；不 push；不评论 MR（除非用户另行放行）。

---

## 5. 关联件与证据（本仓/本 worktree）

| 件 | 路径 |
|---|---|
| 上机报告（前置） | `phosh/stevia/reports/stevia-350-fixture-device-20261227.md`（§1.5 观察项、§1.6 12 FAIL、§4 未解） |
| 夹具草案（前置） | `phosh/stevia/stevia-350/drafts/fixture-draft-20261226.md`（§4.1 单位网格、§7 T3/T4） |
| 整改备料/补丁 | `phosh/stevia/stevia-350/drafts/stevia-350-rework-20261226/{0001,0002,README,MR-DESCRIPTION,REPLY-design-20261226}.md|patch` |
| 设备证据 | `phosh/stevia/reports/artifacts/stevia-350-fixture-20261227T074240Z/`（`logs/checks-T{3,4}.tsv`、`logs/run-t3.out:96`、`keymaps/keymap-T{0,90,180,270}.json`、`summary.txt`） |
| 夹具脚本 | `phosh/stevia/stevia-350/scripts/stevia-fixture-device.py`（`journal_counts` 553-565、`phase_t3` 857-926、`phase_t4` 940-1046） |
| 上游状态回读 | `phosh/reports/outbound-20261227.md`（!350 `opened/draft=true/sha=0079e037`，无新评审/评论） |
| 源码树（临时，未改） | `/tmp/stevia-rework-2626`（`mr350-rework`=`0079e03`；`1e2295d` 也在对象库中，blob 同 §1.1） |

## 6. 本轮 host 只读验证（命令与结果摘要）

| 命令/操作 | 结果 |
|---|---|
| `git worktree add -b stevia-adjudication-20261227 … integrated-20261227b` | 成功（HEAD `c65a8cc6ed`） |
| `git rev-parse 1e2295d:<file>` vs `0079e03:<file>`（8 个文件） | `pos-osk-widget.c`/`pos-osk-key.c`/`pos-enums.h`/`phosh-osk-enums.h`/`us-split.json` 相同；char-popup 与 2 测试文件不同（rebase） |
| Python 复算（`keymap-T270.json` + 连续网格 locate + 逐键提交） | `y→edge` 路径 `y,u,i,k,l,None` ⇒ 输出 `yuik`；`q→w`⇒`qw`（与 `checks-T4.tsv` 逐字一致） |
| host GLib 小实验（`gcc`+glib 2.88，`-DG_LOG_USE_STRUCTURED`） | `g_debug` 实参必求值（计数=1）；`g_return_val_if_fail(FALSE,…)` ⇒ `LEVEL=0x8`（CRITICAL）、`MESSAGE` 无 "critical" 字样；`G_DEBUG=fatal-criticals` → SIGABRT(134) |
| host `g_test_init` 复现 | 触发 `g_return_if_fail` → `not ok … FATAL-CRITICAL … Bail out!` rc=134 |
| 设备/远端操作 | 无（未 ssh/adb/device-ctl、未 push、未评论） |
