# T92 P8（拖拽/折叠补偿复跑）· 2026-12-03 设备窗：**本周在役件上判不了**（判据面缺失）

> 父代理直接上机。结论先行：**P8 判据（`!828` 补偿无 16 px 跳变）在当前在役 phoc 件上无法取证**，
> 真因 = 判据依赖的 `pending_accept` 日志插桩**不在** T98/phoc-rebase 件里；我另编了一枚带插桩的 debug 件（`be0f58c7…`）装上，
> 但注入仍拿不到任何 `drag_*` 日志 ⇒ **未得结论**。设备已回滚到在役件，会话/单元状态正常。

## 1. 起点（本轮实测）

| 项 | 读数 |
|---|---|
| 在役 phoc | `82c0c595…`（T98 件，839 608 B）；`strings … \| grep -c pending_accept` = **0**（插桩缺失） |
| 判决依据 | `2026-11-30` 那次取证用的 0.59 IME 件 `7acff84d…` 里有插桩（`off %.2f … pending_accept`），它来自 `patches-userland/phoc-gesture-20261129/0001-layer-shell-effects-Log-drag-offsets-per-update.patch`，**rebase 到 0.59 的过程中没有带上** |
| 面板 | `wlr-randr` DSI-1 = 1904×3040 @165，**Transform: normal（竖屏）**，Scale 3 ⇒ 逻辑 634×1013 |
| OSK | `sm.puri.OSK0` 可 `SetVisible true`（`Visible` 读回 `b true`），`zenity --entry` 聚焦后键盘实际展开（截图存证） |

## 2. 做了什么（可复跑）

1. **临时打开调试域**：把 `/usr/local/sbin/elden-session-user` 加一行
   `export G_MESSAGES_DEBUG="${G_MESSAGES_DEBUG:+$G_MESSAGES_DEBUG,}phoc-layer-shell-effects,phoc-cursor"`（原件备份 `out/t92-p8/elden-session-user.orig`，测后已还原、sha `015fbb3b…`）。
2. **出一枚带插桩的 debug 件**：`~/elden-cache/wt/phoc-059-rebase-20261202`（T98 改动在位）上 `patch -p1` 打 0001（hunk 1 偏移 9 行、干净），
   `ELDEN_AARCH64_SYSROOT=out/sysroot-sid-arm64 ninja -j8`（build-slot `092826-…-t92-p8-phoc-dbg`，7/7 步、rc=0）
   ⇒ `out/t92-p8/phoc-dbg`，sha `be0f58c7cf18db5f82c5adfc3dd45b6e1e7349d4bb72549c7532a15552754e69`（839 632 B），
   `pending_accept` 字符串 = 1、`RUNPATH=$ORIGIN:/opt/elden-phoc-059`、`preinstall-soname-check.sh` 全绿。
3. **上机 + 三次注入尝试**（会话重启后 `G_MESSAGES_DEBUG` 实测在 `/proc/<phoc>/environ` 里、域含 `phoc-layer-shell-effects`）：
   | 尝试 | 注入（raw=视图 px，竖屏） | 结果 |
   |---|---|---|
   | A | 折叠态 `952,3000 → 952,2840`（底边带，160 px / 20 步） | 无任何 `drag_*` 日志 |
   | B | 展开态（键盘可见）`952,2100 → 952,2450`（表面顶下方） | 无日志 |
   | C | 展开态上方透明带 `952,1950 → 952,2300` | 无日志（此时实际落在 app grid 上，见下） |
   ⇒ **插桩件上也没有 `drag_start/update` 输出** ⇒ 本窗无论证，不能把「没日志」写成「补偿失效」。

## 3. 为什么没能拿到（诚实归因，未定论）

- 2026-11-30 的取证是**横屏（Transform 90，3040×1902 视图）**下做的；本窗面板是**竖屏 normal**（`Transform: normal`），
  `drag-handle` 的几何（折叠 15 逻辑 px / 展开 274 逻辑 px）与注入坐标映射都随之变化，`point_is_handle()` 未命中 ⇒ 静默 REJECT（该路径**按设计一条日志都不出**）。
- 尝试 C 之后截图显示设备回到了 app grid（提取手势打断了输入焦点），说明该次注入落在 phosh 手势层而非 OSK 把手 —— 与本条判据无关。
- 因此**下一步必须先有「OSK 把手命中」的阳性证据**（同 11-30 §4 的扫描法：先在横屏 + 折叠态用 24 设备 px 的扫描确认 `drag_start` 出现），
  再谈阈值/补偿；否则任何「没跳变」都会被误读成通过。

## 4. 设备已恢复（收尾核查）

| 项 | 读数 |
|---|---|
| `/usr/bin/phoc` | `82c0c5953d964cdc5adf54fb96531c658f22289860e4d42bfcce11c1fdab321d`（在役 T98 件） |
| `/usr/local/sbin/elden-session-user` | `015fbb3ba59619bbc40968464c380f2a27119a878b589045038c36331d98abf9`（原件，调试 export 已撤） |
| 会话 | phoc=1 phosh=1 phosh-osk-stevi=1；`systemctl --failed` = **0** |
| 备份件 | `out/t92-p8/{elden-session-user.orig,elden-session-user.debug,phoc-dbg}`（仓内，可复跑） |

## 5. 下一窗最小动作（P8 要重开）

1. 把 0001 插桩**并入 `patches-userland/phoc-t98-20261203/`**（或单列 `phoc-drag-debug` 目录），避免下次换件又丢判据面；
2. 面板切回横屏（`wlr-randr --output DSI-1 --transform 90`）后，先按 11-30 §4 做「把手命中扫描」，`drag_start … margin: -587` 出现才开始压档位；
3. 档位表照 11-30 §5 复跑（40/80/160 三档即可），判据 = `off − accept_off` 与 `Geometry changed` 逐条对齐、无 16 逻辑 px 跳变；
4. 记账用 `scripts/trial.sh record --label t92-p8 --reset warm ...`。

## 6. 2026-12-03 11:2x–11:5x CST 复跑（父代理上机）：**判据已取得，PASS**

> 结论先行：T92 P8 的判据面**可以复现**了。40 设备 px 档是阴性对照（不跨阈值），80/160 档在接受点之后
> `Geometry changed` 的 y 与 `619 + (off − accept_off)` **逐条 ±1 逻辑 px 对齐，无 16 逻辑 px 跳变** ⇒ `!828` 补偿在在役 0.59 件上成立。
>
> 但必须先记一条口径更正：**能被拖动的是协议里注册为 draggable 的 `phosh home` layer surface（anchor 14 = BOTTOM、
> handle 274、geo 0,619 1013x602、margin −587），不是 stevia 自己的 `osk` surface**。见 §6.3。

### 6.1 上一窗为什么「判不了」（根因已定，不是插桩缺失）

上一窗的归因「缺 pending_accept 插桩」只是表层。真正的拦路者是两层：

1. **`G_MESSAGES_DEBUG` 环境变量在 0.59 上无效**（`phoc_server_init` 按**空格**切、且被 `log-domains` 属性覆盖）⇒
   正解是运行时 `DebugControl.LogDomains` D-Bus 属性（2026-11-30 报告 §2 已写，本窗照做，一次成功）。
2. **会话处于锁屏层之上**：`phoc_desktop_layer_surface_at()` 在触点处返回 `ns 'phosh lockscreen' layer 3 kbd 1` ⇒
   所有注入都被锁屏吞掉（无 `drag_start`、也无客户区事件）。解锁（`ydotool key 57` 一次 Space；`device-ctl unlock`
   因 `LockedHint` 在看门狗会话里恒 no 而误报 already unlocked）后才拿到拖拽路径。
   **判据**：同一坐标在解锁前后 `layer_surface` 从 `0xaaaad7922130 ns 'phosh lockscreen'` 变成 `(nil)`/`ns 'osk'`。

### 6.2 插桩件与产物

| 件 | 做法 | sha256 |
|---|---|---|
| `out/t92-p8/phoc-dbg` | 上一窗的 0002 插桩件（T98 树 + `pending_accept` 日志） | `be0f58c7…` |
| `out/t92-p8/phoc-dbg2` | 本窗在其上再叠 `0003-DEBUG-ONLY-drag-decision-diagnostics.patch`（`t92dbg`：命中哪个 layer surface / 是否在 draggable 表 / drag_start 的 mode·anchor·geo·handle 判定） | 最终 `4cfe4fe0…`（839 632 B） |
| `patches-userland/phoc-t98-20261203/0002-…Log-drag-offsets-per-update.patch` | 把上一窗的插桩**并入 T98 目录**（下次换件不再丢判据面） | —— |
| `…/0003-DEBUG-ONLY-drag-decision-diagnostics.patch` | 调试专用，明确标注不投递/不进在役件 | —— |
| `out/t92-p8/t92dbg-full.diff` | 工作树全量 diff（含 T98+0002+0003），供复建 | —— |

装/卸一律走 `scp`+`phoc-059-rebase-install.sh`（同一 `elden-phoc-059-override` divert）；回滚件
`/root/phoc-backup-20261203/phoc.t98` = `82c0c595…`（本窗收尾已装回并复验）。

### 6.3 真实拖拽面 = `phosh home`（stevia `osk` 面不在 draggable 表）

`t92dbg` 在 160 档打印（逐字）：

```
t92dbg on_drag_begin: lx,ly 506.86,627.66 layer_surface 0xaaaad8e508c0 ns 'phosh home' layer 0 kbd 0
t92dbg lookup: layer_surface 0xaaaad8e508c0 -> 0xaaaad8e9d020 (table size 2)
t92dbg   drag_surface 0xaaaad8e9d020 bound layer_surface 0xaaaad8e508c0 ns 'phosh home' geo 0,619 1013x602 h 274 mode 1 state 0
t92dbg   drag_surface 0xaaaad8afaba0 bound layer_surface 0xaaaad8e564f0 ns 'phosh top-panel' geo 0,-602 1013x634 h 344 mode 1 state 0
t92dbg drag_start: lx,ly 506.86,627.66 mode 1 anchor 14 geo 0,619 1013x602 start_margin -587 drh 274 is_handle 1 state 0
```

- 表里只有两项：`phosh home` 与 `phosh top-panel`。**`ns 'osk'`（layer 2）的 stevia 键盘面查表恒 `(nil)`**
  ⇒ 直接拖键盘区（ly≥333）一律在 `phoc_desktop_get_draggable_layer_surface()` 返回 NULL，静默结束。
- 这与 2026-11-30 的读数**同源**：那次记的 `Geometry changed 0,32 1013x602` / `margin -587` / `drag-handle 274`
  就是 `phosh home` 的展开/折叠几何，不是 stevia 的键盘面（当时把它记作「OSK 层表面」是标签错误，数值本身有效）。
- **未取证的半边**：键盘是否作为 `stacked_layer_surface` 挂在 `phosh home` 下随其移动。会话日志里
  `stacked_layer_surface` 的创建/销毁存在，但打印不含 namespace，本轮没做归属取证 ⇒
  「用户拖把手时移动的是键盘还是 app grid」**本窗不下结论**，单列 **T100**。

### 6.4 三档实测（transform 90，折叠态底边带起手 raw(1885,1520)）

| 档（设备 px） | 步长 | 关键 `drag_update`（逻辑 px） | 状态 | `Geometry changed` y |
|---|---|---|---|---|
| 40 | 5 | −4.33 … −13.32（`pending_accept −13`） | 全程 **1** | 无（未跨阈值，阴性对照） |
| 80 | 10 | −17.66（1）→ **−19.99（2）** → −26.64 | 1→2 | 619→610→614→616→618→619（回弹） |
| 160 | 20 | −17.66（1）→ **−21.98（2）** → −26.64 … −53.28 | 1→2 | 见下表 |

160 档接受点 `accept_off = −21.98` 之后逐条对齐（基准 619）：

| off | 619+(off−accept_off) | 实测 y | Δ |
|---|---|---|---|
| −30.97 | 609.99 | **610** | +0.01 |
| −35.30 | 605.68 | **605** | −0.68 |
| −39.96 | 601.02 | **601** | −0.02 |
| −44.29 | 596.69 | **596** | −0.69 |
| −48.62 | 592.36 | **592** | −0.36 |
| −53.28 | 587.70 | **588** | +0.30 |

⇒ 接受后位移从**接受点**起算，**没有**旧行为那种首帧 619→600 的 19 逻辑 px 跳变（阈值 16 逻辑 px）。**P8 判 PASS**。

档位较粗的原因：`hold-swipe`（新 uinput 设备要先等 daemon attach，普通 `swipe` 在锁屏刚解锁的窗口里会被吞）
的实际离散步长 ≈4.3 逻辑 px，故接受点落在 (17.66, 21.98] 区间；精确拐点仍以 11-30 的 1 px/步读数（16.0 逻辑 px）为准，
本窗不重做拐点标定。

### 6.5 收尾读数

| 项 | 值 |
|---|---|
| `/usr/bin/phoc` | `82c0c595…`（在役 T98 件，已从 `/root/phoc-backup-20261203/phoc.t98` 装回并 sha 复核） |
| 会话 | phoc=1 phosh=1 phosh-osk-stevi=1；`systemctl --failed` = **0**；`foot` = 0 |
| 面板 | `Transform: normal`（测后已从 90 转回，恢复用户原状）；Scale 3 |
| dconf | `idle-delay` = **300**（本窗没改成 0：`gsettings` 需 `HOME=/home/xuqianhui1001`，我第一轮漏了 HOME 报「连接被拒绝」，之后改用 `ydotool key 57` 解锁） |
| LogDomains | 会话重启后自然回默认（未留下持久改动） |
| trial | `reports/trials/20261203T034804Z-t92-p8.json` = VERDICT **PASS**、reset warm |

原始日志：`out/t92-p8/logs/tiers-phoc.log`（1162 行，含 t92dbg/drag_*/Geometry）、截图 `out/t92-p8/screens/*.png`。
