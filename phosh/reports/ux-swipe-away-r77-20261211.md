# r77 / Bug A：概览里用鼠标上滑关闭卡片 ⇒ foot 卡在「半成品态」

- 现场帧：`out/ux-capture-r77/scene-A-20261211/01-scene.png`（sha256 `48e2ce8e…`，3040x1902，15:07）
- 源码：`out/phosh-t120-r73/src`（phosh `0.59.0-1+b1+elden7`）；phoc 源 `~/elden-cache/wt/phoc-pointer-drag-r77`（含 T125，`git status` = `M src/cursor.c`）
- 设备现态：phoc `acfd3d9e…` / stevia `dd0e9ac3…` / phosh `0.59.0-1+b1+elden7`（`dpkg -l` 读数见 §7）；libhandy `libhandy-1-0 1.8.3-6`
- 本轮**零外发、零设备写**：只做了 `journalctl`/`busctl --user list`/`grim -`（stdout）/`ps` 读；**没有**用 ydotool 或任何输入注入（另有 lane 在 15:42 起过 root `ydotoold`，与本报告无关，见 §8）

---

## 1. 「上滑关闭卡片」链路上谁判「完成」（file:line）

| # | 环节 | 位置 | 作用 |
|---|---|---|---|
| 1 | 指针拖动能不能进 tracker | `src/swipe-away-bin.c:414` `hdy_swipe_tracker_set_allow_mouse_drag (self->tracker, TRUE)` | 鼠标拖动被放行（不是 touch-only 把关） |
| 2 | 起手/更新/收手 | `src/swipe-away-bin.c:119-128`（begin）、`130-139`（update）、`141-151`（end） | 只是把 `progress` 存下来并起动画 |
| 3 | **谁判「完成」** | `src/swipe-away-bin.c:141-151` 收到的 `to` 直接来自 libhandy 的 `end-swipe`；`to` 由 HdySwipeTracker 用 **progress + 速度**算出的 snap point 决定 | 唯一的判定点在 libhandy 里，phosh 不做二次判断 |
| 4 | snap point 集合 | `src/swipe-away-bin.c:464-486`（`get_snap_points`）/`448-451`（`cancel_progress = 0`） | 只有 {0, 1} 两个点；`to ∈ {0,1}` |
| 5 | 「完成」的落地判据 | `src/swipe-away-bin.c:84-97` `animation_done_cb`：`if (ABS (self->progress) < 1) return;` 只有到 ±1 才发 `removed` | **to=0 ⇒ 静默放弃**（无日志、无提示） |
| 6 | 发 CLOSED | `src/activity.c:251-263` `removed_cb`：先发 `closed`，再挂 1 s 超时 → `src/activity.c:238-248` `on_remove_timeout` → `phosh_swipe_away_bin_undo()`（600 ms 弹回） | 窗口若 1 s 内没死，卡片自己弹回来 |
| 7 | 真的关窗口 | `src/overview.c:329-350` `on_activity_closed` → `phosh_toplevel_close()`；`toplevel` 为 NULL 时 `g_return_if_fail`（`overview.c:341-342`）**直接返回，什么都不做** | 无窗口的卡片永远关不掉 |
| 8 | 卡片销毁 | `src/overview.c:373-387` `on_toplevel_closed` → `gtk_widget_destroy()`；`find_activity_by_toplevel` 失败时同样只是 `g_return_if_fail` 返回 | 找不到就成僵尸卡 |
| 9 | 被谁禁用 | `src/ui/activity.ui:10` `enabled` 绑 `has-thumbnail` | **没有缩略图时整条滑动链被静默关掉**（`begin/update/end` 三个回调都 early-return） |

结论：判「完成」的是 **libhandy 的 snap point（progress+速度）**，phosh 侧只认 `|progress| >= 1`（第 5 条）。phosh 没有任何「拖得够远就算数」的兜底，也没有任何「停在中间」的复位。

---

## 2. 鼠标为什么卡住：实测否证 (a)(b)，锁定到 libhandy 的速度判据

用与 `swipe-away-bin.c` 同构的 HdySwipeable（vertical / `distance = 高度` / snap points {0,1} / `cancel_progress = 0` / `allow_mouse_drag TRUE`）在宿主 X11 上做**鼠标拖动实测**（harness 与日志：`out/phosh-swipe-away-r77/probe/`，`run-all.sh` 可一键复跑）：

| 拖动（distance = 1000 px） | 松手时 progress | `end-swipe` 的 `to` | phosh 结果 |
|---|---|---|---|
| 上 100 px，~100 px/s | 0.090 | **0** | 弹回（关不掉） |
| 上 250 px，~100 px/s | 0.240 | **0** | 弹回（拖了 1/4 仍关不掉） |
| 上 250 px，~830 px/s | 0.225 | **0** | 弹回（拖快也不行） |
| 上 100 px，~500 px/s | 0.090 | **0** | 弹回 |
| 上 600 px，~750 px/s | 0.585 | 1 | 关闭 |

⇒ **(a) 否证**：`to` 不是中途值，实测只出 0/1（snap points 只有两个，见 §1 第 4 条）。
⇒ **(b) 坐实**：`to=0/1` 由 libhandy 的「progress + 速度投影」决定，**指针拖动几乎攒不出速度**，所以要到 `progress ≈ 0.5` 才闭合；6 次里有 5 次 `to=0` —— 与用户「鼠标 7/8 卡住、手指成功率高」吻合。手指一次 flick 的速度把投影直接推过 1，所以同样位移手指能关。
⇒ **(c) 排除**：`allow_mouse_drag TRUE`（`swipe-away-bin.c:414`），实测鼠标拖动**能**产生 begin/update/end；`enabled` 把关是 `has-thumbnail` 而非输入类型（`src/ui/activity.ui:10`）。
⇒ **(d) 基本排除（T125 非元凶）**：phoc 的 fold 拖动只允许从 handle 带（app-grid 顶部）起手（`src/home.c:170-192` `drag_mode = HANDLE`、`phosh_drag_surface_set_drag_handle`）；按在**卡片**上时 `point_is_handle()` 为假 ⇒ `phoc_draggable_layer_surface_drag_start()` 返回 `REJECTED`（`../phoc/src/layer-shell-effects.c:1427-1430`）⇒ `start_pending_drag()` 静默返回、不消费指针（`../phoc/src/cursor.c:1116-1122`）；相对运动喂手势那一行（`../phoc/src/cursor.c:1572-1580`）只影响「能不能起手势」，不改变卡片这条链。
⇒ **(e) 仍未证但机制存在**：`begin_swipe_cb` 只 `phosh_animation_stop()` 不复位 progress（`src/swipe-away-bin.c:119-128`），而 `animation_done_cb` 又只在 `|progress| ≥ 1` 时发 `removed`（`84-97`）——**若某次 end-swipe 没到（手势序列被取消/丢失），卡片就永久停在当时的 progress**（位移 + 透明度都变）。这是 phosh 侧唯一能产生「停在半成品」的路径，需要 §6 的真机判据来确认。

现场帧的另一半证据（读帧，不改现场）：卡片**画不出内容**（`src/activity.c:319-320`：`if (!priv->surface) return FALSE;` 只画背景），且**没有 spinner**（`src/ui/activity.ui:120-125` 的 spinner 绑 `invert(has-thumbnail)`）⇒ `has-thumbnail` 为真但 screencopy 拿到的是空帧/空 surface。这条与「窗口已关、activity 没销毁」并列，构成「半成品」的第二种读法，需 §6 判据二选一。

---

## 3. 手指 vs 鼠标 差异表

| 维度 | 手指 | 鼠标 | 证据 |
|---|---|---|---|
| 进 phoc 手势栈 | 一直（touch 路径） | **T125 才**（相对运动） | `../phoc/src/cursor.c:1572-1580`（本轮新增 hunk） |
| 进 phosh 的 tracker | 能 | 能（实测 begin/update/end 都有） | `swipe-away-bin.c:414` + `probe-run.log` |
| 松手判据 | progress + 大速度 ⇒ 小位移也 `to=1` | progress + 小速度 ⇒ 要拖到 ≈50% 才 `to=1` | §2 表 |
| 判据归属 | libhandy（phosh 无法覆盖） | 同 | `swipe-away-bin.c:141-151` |
| 失败表现 | 偶尔弹回 | **6/7 弹回** ⇒ 用户看到的「关不掉」 | §2 表 |
| 失败残留 | — | 若 end-swipe 丢失 ⇒ 停在中间（机制见 (e)） | `swipe-away-bin.c:119-128` / `84-97` |

---

## 4. 最小修法（补丁已落地，`git apply --check` rc=0）

`patches-userland/phosh-swipe-away-20261211/0001-swipe-away-bin-close-on-a-partial-swipe-away-as-well.patch`
（**不是**在 libhandy 里改速度模型，也不是动 phoc）：

- 只动 `end_swipe_cb`：**当 libhandy 给了 `to=0` 而卡片已被拖动 ≥ 1/4 距离（`SWIPE_AWAY_CLOSE_PROGRESS`）时，改判成关**。即把「判据」从「libhandy 的速度投影」换成「用户拖了多远」，不再依赖输入设备能攒多少速度。
- 影响面：只影响 activity 卡片的收手判定；`remove()/undo()/reveal()`、按钮关闭、`allow_negative` 语义都不动。对触屏同样生效（慢速手指拖 1/4 也会关），这是有意的：卡片关闭可撤销（重开 app 即可），比「拖了关不掉」划算。
- 待定值：`0.25` 是本轮实测数据（0.09/0.225/0.24 → 关不掉；0.585 → 能关）后的取中，上机后可按手感调；不建议低于 0.2（防误触）。

验证：
```
cd out/phosh-t120-r73/src
git apply --check ../../../patches-userland/phosh-swipe-away-20261211/0001-*.patch   # rc=0
gcc -fsyntax-only -std=gnu11 -I/opt/elden/arm64-sid/build-phosh-t120/build \
    -I/opt/elden/arm64-sid/build-phosh-t120/build/src -I out/phosh-t120-r73/src/src \
    $(pkg-config --cflags gtk+-3.0) -I~/elden-cache/sysroot/trixie/root/usr/include/libhandy-1 \
    <打完补丁的 swipe-away-bin.c>                                                    # rc=0
```
**未编译整件、未上机**（本轮零设备写）。

若 §6 判据证明现场其实是「(e) 停在中间」而不是「to=0 弹回」，补丁落点要改到 `begin_swipe_cb`（`swipe-away-bin.c:119-128`）加一次「非 snap point 就复位」的兜底；**不要**两处一起改，先分清是哪条。

---

## 5. 不该改的地方（避免走偏）

- **不要**在 phoc 上「修」这条：T125 的 handle 判定已经把卡片区排除在外（§2 (d)），动它只会把「指针能折叠概览」这个功能弄坏。
- **不要**在 libhandy 里改 snap point 模型（那是全 GNOME 共享件）；真要让上游治本，应向 libhandy 提「`end-swipe` 需要暴露输入类型/速度，或让 swipeable 自己决定 snap point」——那是 M 系列的事，不在本 Bug。

---

## 6. 真机判据（交用户，约 2 分钟，**只读**）

**判据 A（现在就能做，不改设备、不点卡片里的按钮）**——先分清「关不掉」还是「关掉了但残留」：

1. 概览页，按住 foot 卡片**向上拖约 1/4 屏**再松手 → 记 A1：卡片**弹回**还是**消失**？
2. 同一张卡，**慢慢**向上拖到接近屏幕顶再松手 → 记 A2。
3. 手指做一次快速上滑 → 记 A3（对照组）。
4. 用**滚轮**上滑 → 记 A4（区分「上滑」是不是滚轮）。

判读：
- A1/A2 弹回、A3 消失 ⇒ 就是 §2 的速度判据 ⇒ 本补丁正解。
- A1/A2 消失但卡片仍留在概览（空卡） ⇒ 是 §1 第 7/8 条 + 空 thumbnail ⇒ 补丁无效，落点改 `overview.c:329-350`/`373-387`。
- A4 也「没反应」而 A1 有反应 ⇒ 用户说的「上滑」有一部分是滚轮，需要在报告外立「滚轮上滑=关卡」的需求（另行裁决）。
- 出现「卡片停在半高/半透明不动」⇒ 坐实 (e) ⇒ 落点改 `swipe-away-bin.c:119-128`。

**判据 B（取证命令，只读，不改设备）**：
```sh
scripts/device-lock.sh bash -c 'ssh -o BatchMode=yes root@192.168.7.1 "
  journalctl _UID=1001 --since \"-10min\" --no-pager | grep -E \"phosh\[|foot\" | tail -30
  setpriv --reuid=1001 --regid=1001 --init-groups env XDG_RUNTIME_DIR=/run/user/1001 \
    WAYLAND_DISPLAY=wayland-0 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus \
    busctl --user list | grep -E \"mobi.phosh\"
"'
```
看点：`overview.c:340` 的 `Will close <app> (<title>)` 有没有出现（出现=CLOSED 走到底了）；`overview.c:303` 的 `Will raise` 在点卡片时有没有出现（没有=activity 没有 toplevel）。这两条 g_debug 现在没开（phosh 默认不打印 debug 域），要拿到得下一轮用 `G_MESSAGES_DEBUG=phosh-overview` 起会话——属上机动作，需批准。

**判据 C（下一轮上机 + 回滚，本轮不做）**：
```sh
# 装：交叉构建后把新 phosh 二进制放进去（phosh 是 hold 包，udev/divert 规则见 PITFALLS #654）
cp /usr/libexec/phosh /usr/libexec/phosh.elden7-dist          # 备份
# …构建/拷贝新件到 /usr/libexec/phosh…
systemctl restart greetd                                       # 重起会话（会掉当前桌面）
# 回滚：
install -m755 /usr/libexec/phosh.elden7-dist /usr/libexec/phosh && systemctl restart greetd
```

---

## 7. 本轮读到的设备事实（只读）

- `dpkg -l`：`phosh 0.59.0-1+b1+elden7`（`hi`，hold）、`libhandy-1-0 1.8.3-6`、`phosh-osk-stevia 0.59.0-1`；内核 `7.4.0-rc6-debug-vk189-suspend-g06781135fc2d`。
- `ps`：`phoc 220392` / `phosh 220538` / `phosh-osk-stevi 221119` / `foot 221361`、`foot 228591`（14:44 那个与 14:49 那个都在；14:46–14:49 共起过 6 个 foot，其余 4 个进程已退）。
- `journalctl _UID=1001`（14:44–15:34）：phosh 无 `WARNING/CRITICAL`；`toplevel-thumbnail.c:57` 的 `Got … with no size!` **没有**出现过（⇒ 空帧不是 screencopy 报 0 尺寸那条路，是拿到了但内容为空）。
- 15:17 复核现场：用户已离开该状态（屏幕上已是 Yelp），两帧 1 s 间隔字节相同（无动画残留）。

---

## 8. 与本 Bug 无关但需留痕

`ydotoold` 的 uinput 设备（`/dev/input/event7/8`，name `ydotoold virtual device`）在 udev 里 `ID_INPUT_KEYBOARD=1`，使 `phoc_seat_has_hw_keyboard()` 恒真（PITFALLS #348），会影响「有硬件键盘就不展开 OSK」那条逻辑。**与 Bug A（卡片关闭）无因果关系**，本报告所有结论不依赖它；本轮也没有用它注入任何输入（宿主侧实验只用了私有 Xvfb + xdotool，不碰设备）。

---

## 9. 复现材料

| 文件 | 内容 |
|---|---|
| `out/phosh-swipe-away-r77/probe/hdy-swipe-probe.c` | 与 `swipe-away-bin.c` 同构的 HdySwipeable（GtkEventBox + GTK_ORIENTABLE + HDY_SWIPEABLE），打印 `begin/update/end-swipe` |
| `out/phosh-swipe-away-r77/probe/run-all.sh` | Xvfb + xdotool 造 5 种鼠标拖动并在日志里给出 `to` |
| `out/phosh-swipe-away-r77/probe/probe-run.log` | 本轮实测输出（§2 表的数据源） |
