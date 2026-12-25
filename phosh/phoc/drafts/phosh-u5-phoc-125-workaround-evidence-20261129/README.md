# U5 — phoc `#125`：用户态 workaround 的端到端证据与「实现陷阱」（T29 U5）

> **来源**：`archive/20261219-reports-old/phosh-gestures-assessment-20261128.md` §6（U5）、§2.4；`archive/20261219-reports-old/d13-gesture-leniency-20261128.md`（上机实测）；
> `tools/uinput-back.c`（头注即约束说明）；`packaging/elden-userland/files/usr/local/bin/elden-swipe-back{,-left,-right}`。
> **状态**：**文案齐（READY），但建议 HOLD** —— 我们 **2026-11-28 已在 #125 发过一条**（note `2949030`），
> 维护者当场把讨论推向「协议/工具包层」（见 §6 门结论）⇒ **现在再发第二条会变成重复表态**。
> **形态**：`World/Phosh/phoc` **issue 评论**（#125），且只在「有新增量」时发（增量 = 实现陷阱清单，见 §3）。

## 1. 问题陈述

**phoc #125** `Have a back gesture to close dialogs`（opened，created **2020-04-09**，**13 notes**，
`updated_at 2026-11-28`，2026-11-29 本 lane API 现查）—— 6 年无 MR。

我们的**立场已表达两次**（`archive/20261219-reports-old/phosh-replies-20261128.md` §2.3）：
- #125 note `2949030`：认同「phoc 不是问题所在」，给出本机数据点「phoc 侧能做的只有 close，对自带 back 栈的客户端是错的」⇒ phoc 应最后做；
- `!829` note `2949029` + 转 Draft：采纳「协议/工具包先立」。

本件剩下的**唯一增量价值**不是「我们做到了」的功劳，而是一条**实现陷阱**：

> 用 uinput 发返回键时，**只能广告 `KEY_BACK`**（否则该虚拟设备会被 phoc 判成硬件键盘，
> 打上 `KEYBOARD` 能力 ⇒ `phosh-osk-stub` 把 OSK 压掉）。判据行 = phoc `src/input-device.c:304-341`
> `phoc_input_device_get_is_keyboard()`：`KEY_A` **且** `KEY_ENTER` **且** `KEY_SPACE` 三者齐全即判键盘
> （`:321-326`），或 udev 属性 `ID_INPUT_KEYBOARD`（`:328-331`）—— 本 lane 已逐行核对 0.46.0 源码。

谁在合成器里内建 back 手势都会碰到同族问题（「我要发的这个键会不会把客户端弄成键盘态」），
所以这条对未来实现有用；对**当前**讨论（协议层要什么）则无用。

## 2. 现状证据（本仓实测，全部可复现）

| 项 | 值 | 出处 |
|---|---|---|
| 端到端链路 | lisgd（读 evdev 判边缘滑动）→ `elden-swipe-back`（触觉 + 返回）→ `uinput-back`（发一次 `KEY_BACK`）→ phoc 既有 `wm.keybindings close` 含 `XF86Back` | `TASKS/dim/D13.md`、`archive/20261219-reports-old/phosh-gestures-assessment-20261128.md` §2.4 |
| 键绑定现值 | `org.gnome.desktop.wm.keybindings close` = **`['<Alt>F4', 'XF86Back']`** | 设备 `gsettings` 现查（同上 §1.3-D） |
| 角度死区修复（真机反馈驱动） | lisgd `-r 45`（默认 15°）+ 两侧多档绑定 ⇒ **20.8°（原死区）/ 44.7°（左弧）/ 315.1°（右弧）都触发并真关窗**；中部竖划（0°, edge=N）不误触；90° 水平无回归 | `archive/20261219-reports-old/d13-gesture-leniency-20261128.md` §0/§2（5 例判据 + foot 顶层计数 1→0） |
| 触觉 | `setsid ffrumble`，25 ms / `0x8000`，左右马达（event2/event3）分侧；`ELDEN_SWIPE_HAPTIC=0` 可关 | `packaging/phosh/…/elden-swipe-back` 头注（现件路径以 `find packaging -name elden-swipe-back` 现查） |
| **固有硬边界** | lisgd **只旁听 evdev**（`open()` 无 `EVIOCGRAB`）⇒ 同一次触摸**照常送应用** ⇒ Firefox 内偶发误滚动 | `archive/20261219-reports-old/d13-gesture-leniency-20261128.md` §3 |
| 部署门 | `scripts/deploy-desktop-shell.sh --check` §15「返回链」3/3 ok + 1 正例 4 反例自检 | `archive/20261219-reports-old/d13-gesture-leniency-20261128.md` §4 |

⇒ 我们能给上游的「用户态可行做法」证据是**扎实的**（含 5 个角度用例的真关窗读数），
但**它已被我们自己在 !829 里作为「合成器能做到什么」的对照说过了**。

## 3. 拟改文件与函数

**不改我们仓的代码**（评论件）。若上游日后要内建，落点供参考（**不属我们提交**）：
- 识别与吞序列：`src/cursor.c` 触摸路径 + `wlr_seat_touch_get_point()` / `send_touch_cancel()`
  （我们 `!829` 的 `PhocGestureEdgeSwipe` 已实现该形状，Draft 中）；
- 动作：**不要**直接 `phoc_view_close()`（对自带 back 栈的客户端是错的，这是 #125 的核心反对意见）——
  要么发合成按键（`XF86Back`，需处理 §1 的键盘判据），要么等协议层定；
- 陷阱：`src/input-device.c:304-341` 的键盘判定 ⇒ 任何「合成按键」路线都要保证不广告 `KEY_A/ENTER/SPACE`。

## 4. 风险与兼容性

- **纯评论**，无代码风险。**唯一风险是社交噪音**（在 6 年 open 的 issue 下重复表态）。
- 若日后我们真的把这套 workaround 打包成下游件（现在只在 `packaging/elden-userland/`），
  要注意 `uinput-back` 依赖 root（`/dev/uinput` 权限）—— lisgd 以 root 跑所以可行，普通用户跑会**静默不关窗**
  （`archive/20261219-reports-old/d13-gesture-leniency-20261128.md` §2 注）。
- 键绑定 `close` 含 `XF86Back` 是**全局副作用**：物理键盘的 back 键也会关窗（本机无此键，故无感）。

## 5. 验收判据（可复核命令）

```sh
# 链在（只读）
ssh elden 'systemctl is-active lisgd-edge-swipe; ls -l /usr/local/bin/{lisgd-edge-swipe,uinput-back,elden-swipe-back}'
ssh elden 'gsettings get org.gnome.desktop.wm.keybindings close'
ssh elden '/usr/local/bin/uinput-back --list'     # 打印将广告的能力：只有 KEY_BACK
ssh elden 'bash scripts/deploy-desktop-shell.sh --check 2>/dev/null | grep -A3 "返回"'   # §15：3/3 ok
# 键盘判据（源码级）
grep -n "phoc_input_device_get_is_keyboard" -A35 /tmp/ph046/phoc-0.46.0/src/input-device.c | sed -n '1,38p'
# 端到端（5 例，需设备窗 + 注入；方法见 archive/20261219-reports-old/d13-gesture-leniency-20261128.md §4）
```

## 6. 上游化三问门

### Q1 — 是否重复（同一件事已有 issue/MR？）

**就是那件 issue 本身**（#125）。**且我们已发过一条 note（`2949030`，2026-11-28）** ⇒
「重复」的判据不是 issue 重复，而是**我们自己的表态重复**。除非有新事实，否则不再发第二条。

### Q2 — 是否上游已在做（in-flight）

**维护者明确说顺序相反**：Guido（2026-11-28）——「there is no concept of "back" in Linux. You need to establish that
on a Wayland protocol level/toolkits first… the code is then quick to add」；`#125` 里同一句：
「The issue here is not the phoc code but the toolkit / protocol integration」。
⇒ in-flight 的是**协议层讨论**（我方 2026-11-28 已向 `wayland-devel` 投过一封，MID
`<179585895673.2877352.14872169215361909869@mail.ustc.edu.cn>`，归档待核，见 `archive/20261219-reports-old/phosh-replies-20261128.md` §2.4/§3）。
`!829` 已按此转 **Draft**。

### Q3 — 归属层（phosh / phoc / wlroots / 协议）

**协议/工具包层先行，phoc 最后**（维护者口径，我们同意）。细分：
- 「导航意图」载体 → **协议**（`xdg_toplevel` 事件 / 约定 keysym / 工具包自理，三选一，待 wayland-devel 结论）；
- 「吞触摸序列」→ **只有 phoc 能做**（这是用户态 workaround 的不可弥补处，也是 `!829` 保留价值）；
- 「动作该不该由合成器决定」→ 待协议定；若定「合成器只发意图」，`!829` 的 `phoc_view_close()` 要改成发键/发事件；
- **wlroots 无关**（不持语义）。

### 门结论（三问合成 ⇒ 该不该投、按什么顺序）

**HOLD（不发第二帖），但把内容改投到真正缺它的地方**：
1. 本件 `mr-draft.md` 的**实现陷阱段**（`KEY_A/ENTER/SPACE` 判据）→ 归入**将来 `!829` un-draft / 协议有结论后的回复**，
   而不是现在往 #125 里塞；
2. 「用户态 workaround 可行」的完整证据链留档在 `archive/20261219-reports-old/d13-gesture-leniency-20261128.md`（本仓），
   **只在被问到**时贴；
3. 顺序：**协议层结论 → 再回 #125/!829**（= T37 既有路径），本件不改变该顺序。

## 7. 残留 / 未证实

| # | 项 | 状态 |
|---|---|---|
| R1 | wayland-devel 那封信是否归档（非订阅者进审核队列） | **未证实**（`archive/20261219-reports-old/phosh-replies-20261128.md` §3 待核；本 lane 未复查 lore） |
| R2 | `elden-swipe-back` 两处已知缺陷（F1 `ffrumble` 前台 sleep、F2 `ELDEN_BACK_CMD` 自 exec）是否已修 | 沿用报告 §2.4 的「未核设备侧现值」标注；代码现读 = F1 **已用 `setsid … &` 规避**、F2 **仍存在**（`BACK=${ELDEN_BACK_CMD:-…}` 后 `exec "$BACK"`）⇒ 本 lane 只核了仓内副本 |
| R3 | OSK 弹出时左缘滑动 / 全屏视频内滑动 / 真人左右手 | **未做**（需人手，`TASKS/NEXT.md` **T36**） |
| R4 | 「物理键盘 back 键会关窗」的实际行为 | 未证实（本机无此键） |
