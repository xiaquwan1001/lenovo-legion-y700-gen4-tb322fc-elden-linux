# stevia 本地补丁：下滑收起键盘不再限制 touch（T125，2026-12-11）

> 基线 = `~/elden-cache/wt/stevia-rebase-20261202`（`v0.59.0` + 10 枚 rebase 补丁 + T116/T117 未提交改动；
> 设备在役件 `phosh-osk-stevia` = 该树 12-10 09:31 编出的 `733828df…`）。
> 本补丁是**叠在 r72 状态之上**的单 hunk（行号按该状态，`src/pos-input-surface.c:2622`）。

## 问题

OSK 的「下滑收起」= `PosInputSurface` 的 `swipe_down`（`GtkGestureSwipe`，capture 相位），
`pos-input-surface.c:2628` 写了 `"touch-only", TRUE` ⇒ 鼠标/触摸板永远触发不到这个手势。
（`on_swipe()` :370 只在 `velocity_y > MIN_Y_VELOCITY` 且是下划时 `pos_input_surface_set_visible(FALSE)`，
所以放开 touch-only 只影响「按住并快划」这一种动作，单击键位不受影响。）

## 改动

一处：`"touch-only", TRUE` → `"touch-only", FALSE`（+2 行注释）。

## 门

| 门 | 读数 |
|---|---|
| 编译 | `ninja -C _b-059-rebase` rc=0（既有 `pos_input_surface_purpose_wants_keypad` 未用告警与本补丁无关） |
| 件 | `out/phoc-pointer-drag-r77/phosh-osk-stevia` = `dd0e9ac3…`，2 278 216 B |
| 上机 | 已装 `/usr/bin/phosh-osk-stevia`（divert `elden-stevia-059-override` + hold 未破），旧件备份 `/root/bak-ux-r77/phosh-osk-stevia-733828df` |
| 行为 | **待 H40 用户验收**（OSK 上按住鼠标向下划 ⇒ 收起） |
