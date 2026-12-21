# T87-T4：OSK 可见区「拖动手柄」归属取证（PhoshHome vs Stevia）

> 2026-12-02T22:5x CST，父代理执行（只读：设备仅 `device-ctl ssh` 只读查询；源码读 `/tmp/src`）。
> 目的：结掉 `TASKS/next/T87.md` 的 T4，并纠正 `T29` §U3/U4 里「OSK 把手归属」的错误前提。

## 结论（一句话）

**两处不是一个东西**：底边那条可拖带（折叠/展开 home 的整体上下拖动）= **phosh 的 `PhoshHome`**（它本身是 `PhoshDragSurface`，
`src/home.c:63` `PhoshDragSurface parent`）；而**键盘可见区的下滑收起** = **stevia 自己的输入面手势**（phosh 侧**没有**任何
「下滑隐藏 OSK」的规则，`src/osk-manager.c:25-31` 明说它只用 DBus 表达偏好）。因此 T29 §U3/U4 里把「键盘上方透明带 → OSK 把手」
当作同一个 drag surface 的前提是错的：那条带属于 stevia 的 surface，phosh 的 drag 逻辑碰不到它。

## 证据

| # | 事实 | 证据（可复跑） |
|---|---|---|
| 1 | `PhoshHome` 继承 `PhoshDragSurface`，并自带 drag handle 计算 | `/tmp/src/phosh-0.59.rc1/src/home.c:63`（`PhoshDragSurface parent;`）、`home.c:154-190`（`update_drag_handle()`：`phosh_drag_surface_set_drag_mode(...HANDLE)` + `g_debug("Drag Handle: %d")` + `set_drag_handle()`） |
| 2 | home bar 中间的 pill 是 **powerbar**，按下由 **phosh 的 click gesture** 切换 OSK（不是拖动手柄） | `home.c:67-68`（`rev_powerbar`/`powerbar`）、`home.c:377-400`（`on_powerbar_pressed()` → `phosh_osk_manager_get_visible()` 取反 → `set_visible`）、`home.c:847-849`（模板绑定 `on_powerbar_pressed` 等三个回调） |
| 3 | phosh 没有「下滑/拖动隐藏 OSK」的规则；OSK 显隐**只是偏好** | `src/osk-manager.c:25-31` 注释原文：`there's no way to ensure keyboard state via this interface as it just uses DBus to express preference`；`osk-manager.c:314-321` `set_visible()` 只走 `set_visible_real()` → `phosh_dbus_osk0_call_set_visible` |
| 4 | 在机进程 = 上游组合，phoc 由 greetd/session 拉起（非独立 user unit） | 设备 `ps -eo pid,comm,args`：`1792 phoc /usr/bin/phoc -v -S -C /usr/share/phosh/phoc.ini -E gnome-session --session=phosh`、`2196 phosh /usr/libexec/phosh`；`systemctl --user list-units 'phoc*'` 空 |
| 5 | 键盘上的快速下滑**确实能收起**（用户 2026-12-02 真手指验收 PASS）⇒ 处理器只可能在 stevia 侧 | `TASKS/next/T87.md`「2026-12-02 上机验收」表（T3 PASS）；stevia 侧实现来源 = 上游 `stevia!125`（**本轮未复核 stevia 源码：本机无 stevia 树**） |

## 未取到的证据（诚实标注）

- phosh/phoc 的 `g_debug` 行（`Drag Handle: %d`、`OSK toggled with pressed signal`）在本 boot journal **0 条**（`journalctl --user -b | grep -icE "drag handle|OSK toggled"` = **0**）⇒ 运行时日志级证据需要带 `G_MESSAGES_DEBUG=all` 重启会话，本轮没做（会打断用户会话）。
- stevia 0.59 源码树不在本机 ⇒ 「下滑手势由 stevia 实现」目前只有**上游 MR 引用 + 行为排除法**（phosh 无该规则），不是源码直证。

## 对既有文档的纠正点

- `T29` §U3/U4：「展开态可拖区是可见键盘上方那条透明带」——该带的接收者是 **stevia 的输入面**，不是 `PhoshHome` 的 drag surface；
  只有**折叠态底边 45 设备 px** 才是 `PhoshHome` 的拖带。
- `T87` 的 T4 可以结项：drag-handle 归属已定（见结论），后续分析不必再把它当未决前提。
