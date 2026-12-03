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
