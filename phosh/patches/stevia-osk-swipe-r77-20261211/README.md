# stevia 本地补丁：下滑收起键盘不再只看速度（T125/r78，2026-12-11）

> 基线 = `~/elden-cache/wt/stevia-rebase-20261202`（`v0.59.0` + rebase 补丁 + T116/T117；
> 设备在役件 `phosh-osk-stevia` = 该树 12-11 13:5x 编出的 `dd0e9ac3…`，2 278 216 B）。
> 定因与读数 = `reports/ux-osk-swipe-r77-20261211.md`。

## 1 上一枚补丁为什么不够

`patches-userland/stevia-pointer-swipe-20261211/0001`（已上机 = `dd0e9ac3…`）只把
`GtkGestureSwipe` 的 `"touch-only", TRUE → FALSE` 放开，即只拆掉了**设备类别门**。
`swipe` 收发的另一端还有两道门没动：

| # | 门 | file:line（基线树行号） |
|---|---|---|
| G1 | `velocity_y > MIN_Y_VELOCITY`（1000，**逻辑** px/s，根窗口 Scale 3 ⇒ 1 逻辑 px ≈ 0.117 mm ⇒ ≈ 117 mm/s） | `src/pos-input-surface.c:48`（定义）、`:378`（判定） |
| G2 | `velocity_y > 2.0 * ABS (velocity_x)`（必须接近竖直） | 同上 `:378` |

手指「快拨」能过 G1；鼠标拖拽是**持续位移**，GTK 的 `GtkGestureSwipe` 只保留最后 150 ms 的采样点
（`gtkgestureswipe.c`：`CAPTURE_THRESHOLD_MS 150`、`_gtk_gesture_swipe_calculate_velocity()`），
所以实际判的是「松手前 150 ms 的平均竖直速度」。鼠标拖拽通常显著慢于手指快拨，
于是落到 `:382` 的 `else`（`g_debug("Swipe not downwards")`）——**手势触发了但不收键盘**。
（本轮**未核**的只剩「鼠标拖拽到底有没有发出 `swipe` 信号」：那需要 `G_MESSAGES_DEBUG` 重启 OSK 服务，
属设备写操作，本轮不做。本补丁让这条分支不再依赖速度，因此两种可能都被覆盖。）

## 2 改动（一处逻辑 + 两个回调，无新 setting）

1. `on_swipe_begin()`：记下按下点；
2. `on_swipe_update()`：累计**向下最大位移**（`swipe_dy`）与对应水平偏移（`swipe_dx`）
   —— 慢速拖拽可能在中途到达最低点后再微抬，只看松手点会漏判；
3. `on_swipe()`：判据改成
   `向下（ swipe_dy > 2*|swipe_dx| ） && ( velocity_y > MIN_Y_VELOCITY || swipe_dy >= max(40, 0.12*surface_h) )`。

阈值取 `0.12 ×` 表面高度（下限 40 逻辑 px ≈ 4.7 mm），即「在键盘上向下拖过一成高度」；
OSK 上的竖直拖拽没有别的语义（deck/keypad 都不竖直滚动），所以不会抢走任何操作。
`touch-only` 仍是 `FALSE`（保留上一枚补丁的效果）。

## 3 门（本轮实跑）

| 门 | 命令 | 读数 |
|---|---|---|
| G1 可打 | `git -C ~/elden-cache/wt/stevia-rebase-20261202 apply --check -v <本补丁>` | rc=0（`正在检查补丁 src/pos-input-surface.c...`） |
| G2 编译 | `out/osk-swipe-r77/syntax-check.sh <build> pos-input-surface.c <改后源码>`（取该树 `compile_commands.json` 的同一套旗标做 `-fsyntax-only`，不落盘） | rc=0，0 warning；同法对**改前**源码 rc=0/0 warning，对**故意注入语法错**的拷贝 rc=1（阴性对照有效） |
| G3 未上机 | — | 本轮**未编、未部署**（写权只到 `patches-userland/`、`reports/`、`out/`） |

## 4 上机判据（下一轮做）

见 `reports/ux-osk-swipe-r77-20261211.md` §4 四组合表；核心一条：
**鼠标在 OSK 上按住向下拖过约一成高度后松手 ⇒ `busctl --user get-property sm.puri.OSK0 /sm/puri/OSK0 sm.puri.OSK0 Visible` 读 `b false`，
且屏上键盘真的消失**；同时**手指全路径零回归**（快拨仍收、横向划切换布局不受影响、单键点击不受影响）。
