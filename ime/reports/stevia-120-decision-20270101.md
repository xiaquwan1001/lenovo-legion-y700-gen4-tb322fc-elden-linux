# Stevia #120｜外接键盘与屏幕键盘共存（N5，2027-01-01）

**Stevia src/ 抓键请求 0 命中，5 组验收未上机；建议暂不投 MR。** 本地 Stevia（S）`cd4d168b`、Phoc（P）`01b6fde7` 的 `meson.build:4` 均为 0.59.0，不代表发行包或实时上游。与 [路线 §N5:165–170](route-plan-20261220-ime-osk.md) 和 [r80 F10–F27](../../phosh/archive/2026-12-21-decisions/phosh-extkbd-semantics-r80-20261211.md) 一致：P 能分发，S 没请求；但不能据此推断「一抓就能安全共存」。

## 快照复核与设计边界（C 文件相对各树 src/）

- **请求方是同一 seat 的 Stevia，不是 Phoc、应用或补全引擎。** S `protocol/input-method-unstable-v2.xml:60–108,321–361,395–461`：每 seat 至多一个 IM；`zwp_input_method_v2.grab_keyboard` 是请求，不是 IM listener 事件。返回独占的 `zwp_input_method_keyboard_grab_v2`，另接 keymap/key/modifiers/repeat_info，销毁用 release。S `pos-input-method.c:89–121,184–236` 只在 done 应用状态，unavailable 仅告警；相对 [#57 草案](../stevia-formal-ime/drafts/stevia-formal-ime-protocol-20261221/DESIGN.md) 基线 `2160702a`，下列 5 文件无差异。
- **不保证收到全部键，也没有“未处理即退回”。** P `keyboard.c:260–282,369–472`：未禁止快捷键时先判绑定、Super、订阅；剩余事件才二选一送 grab 或 seat，修饰状态另送。只排除与 grab **同一 Wayland 客户端**的虚拟键盘（纠正 F13），非按设备过滤。设计上，普通组词键与 OSK 共用一份预编辑和候选，消费后只走 IM；未消费键、应用快捷键与导航拟经同连接虚拟键盘等价转发，不能改发文本。S `protocol/virtual-keyboard-unstable-v1.xml:54–84` 要先设 keymap；`pos-virtual-keyboard.c:164–173` 将 latched/locked 反序传入、group 固定 0，现调用两项均空（`pos-vk-driver.c:562–584,630–641`），不能直接当无损转发器。
- **激活、焦点、显隐分开。** P `input-method-relay.c:115–145,230–284,308–377,547–570`：text-input-v3 绑定 v1 时 enable 可激活，v2 要 show_input_panel，hide 触发去活；切换 surface 时先向旧框提交非空预编辑，再去活、leave，不自动释放 grab。建议默认关闭；只有明确启用且有硬键盘、确认普通非敏感上下文并可回送时才在 activate + done 后申请。去活、失焦、转敏感、全隐、拔出或引擎失效即 release；unavailable 销毁失效 IM。停重复、清候选、按焦点代次丢旧回复，不再补交；同焦点按序处理，不能只留最后一键。不能只看 active 通知或 completer：S `pos-input-surface.c:2553–2580` 隐式布局可先于 normal 检查返回真。
- **有硬键盘不等于应抓键。** S `pos-hw-tracker.c:54,76,194–202`、`pos-app.c:173–200,226–230,292–319`：硬件位只门控自动展开，ignore 放宽此门；手动显隐不授予 grab。P `input-device.c:315–331` 的 libinput 判据仍可能计入 uinput。候选条与键盘同面（S `ui/input-surface.ui:17–32`），只留条需另调最小高度和占位（`pos-input-surface.c:1811–1817`），全隐时退出硬键组词，不盲选。沿用选词与 feed 入口（同文件 444–467、593–634），不把 [#57 Process/Select](../stevia-formal-ime/drafts/stevia-formal-ime-protocol-20261221/PROTOCOL.md) 草案当现成功能。

## 最小验收设计（只用合成用例和计数，不采集输入）

| 对照 | 必须观察到的结果 |
|---|---|
| 关闭功能／无文本焦点／v2 仅 enable／密码、PIN、敏感提示 | 0 grab、0 硬键投递至引擎；原应用路径不变。v1 enable、v2 show 在合格上下文各建 1 个 grab，重复 done 不再建 |
| 硬键与 OSK 交替组词，退格、空格或数字选词、点选 | 共用 1 组候选，每次确认恰好上屏 1 次，无尾空格、原键或虚拟键回环；无候选时空格和数字照常 |
| 全局绑定与抑制对照、Ctrl+C、方向长按、切布局 | 与无 grab 基线同效；动作不重复，按放配对，修饰、锁定、组别与重复不漂移 |
| 按住键切 A→B／无焦点、hide、引擎超时或 IM 退出 | 切面时 A 非空预编辑只提交一次，B 无旧字；同焦点未消费键只回送一次，旧回复不重放；无残留 grab、粘键或崩溃 |
| 插拔、ignore 两值、手动开关、候选条模式 | 默认显隐不变，手动可展开；仅条时占位等于条高，全隐为 0；拔出恢复触屏路径 |

P !419／!820（`fae0ad6`／`1ef2711`）分别引入分发、修正销毁处理；`tests/test-input-method-relay.c:11–34` 只验 grab/release 往返。**投稿前**先由用户／父会话决定是否立项；另获授权后复查 #120 并与维护者对齐回送、释放竞态和候选形态，再补上述回归。若不能证明无丢键、无跨焦点回送，保持关闭。本次仅离线读文本，未构建、未外发。

仓根 Bash 复核（S/P 可指向含对应对象的本地克隆；首查版本正则括号转义有误，改查固定串；grep=1 为零命中，diff=0 为相同）：

```bash
export GIT_NO_LAZY_FETCH=1 GIT_OPTIONAL_LOCKS=0
: "${S:?设置 Stevia 源码路径}" "${P:?设置 Phoc 源码路径}"
s=cd4d168b; p=01b6fde7
git -C "$S" grep -nF '  version:' "$s" -- meson.build | head -1
git -C "$P" grep -nF '  version:' "$p" -- meson.build | head -1
git -C "$S" grep -nE 'grab_keyboard|keyboard_grab_v2' "$s" -- src; echo "grep=$?"
git -C "$S" diff --exit-code 2160702a "$s" -- src/pos-{input-method,input-surface,virtual-keyboard}.c protocol/{input-method-unstable-v2,virtual-keyboard-unstable-v1}.xml; echo "diff=$?"
git -C "$P" grep -nE 'phoc_keyboard_get_grab|send_deactivate|submit_preedit|grab_keyboard|SHOW_INPUT_PANEL' "$p" -- src/{keyboard,input-method-relay}.c tests/test-input-method-relay.c
```
