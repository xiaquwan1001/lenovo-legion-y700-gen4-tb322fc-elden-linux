# 鼠标关窗 / OSK 收回后再弹：上游已有 vs 我们下游引入（r78，2026-12-11，**只分析不改**）

> 用户 2026-12-11 17:5x 实测结论（外接鼠标）：①「下滑收起键盘」已生效；②**下滑收起后再点同一个输入框、或只是触摸移动视图，键盘又弹回来**。
> 同时用户指出路线问题：**原版 phosh 已经为「鼠标上滑关进程体验差」做了补偿**（指针悬停时进程视图右上角出现 ❌，点它直接关）。
> **本轮裁决：不再做下游改动**，只整理与分析。本文件 = 该裁决的判据与证据（设备侧零写、仓库零补丁）。

## 0 结论

| # | 现象 | 定性 | 证据（file:line） |
|---|---|---|---|
| 1 | 外接鼠标点 ❌ 关进程 | **上游已有，且是官方口径**：指针 **hover** 到进程卡片上时，`revealer_close` 才显示 ❌ 按钮（`app-close-symbolic`）；触摸永远不触发（`enter-notify` 只来自指针） | `phosh-0.59.0 src/activity.c:507-527`（`set_hovering`）、`:531-538`（`enter_notify_event`，注释「enter-notify never happens on touch」）、`:840`（按钮贴缩略图边距）、`src/ui/activity.ui:97-105`（`btn_close` + `app-close-symbolic`） |
| 2 | 上滑关进程对鼠标不友好 | **上游不打算让鼠标做手势关窗**：它把「关」的能力放在 hover ❌ + 点击（`overview.c:313-325` 点卡片 = activate/raise，`activity.c:222` `closed_cb` → `phosh_toplevel_close`） | 同上 + `src/overview.c:341-348`（`on_activity_closed`） |
| 3 | 下滑收键盘后再点/摸视图又弹起 | **我们自己的下游补丁链**（两层叠加，非上游行为） | ① phoc `patches-userland/phoc-t98-20261203/0001-input-method-activate-on-press.patch`（`src/cursor.c` 每次指针 press / touch down 都发一次 `activate`）② stevia `patches-userland/stevia-059-rebase-20261202/13-ime-activate-on-press.patch`（`src/pos-app.c:214-238` `on_input_method_activate`，`handle_activate` 里 `pos-input-method.c:90-105` 对**每个** activate 都 emit，随后 `set_visible(TRUE)`） |

## 1 第 3 条的完整链路（决定性）

```
触摸/按键 down（在 focused client 的根 surface 上，任意位置）
  └─ phoc  src/cursor.c  phoc_cursor_press_button / phoc_cursor_handle_touch_down
       └─ phoc_input_method_relay_im_activate(surface)      ← 我们的 T98 补丁加的
            └─ zwp_input_method_v2 .activate
                 └─ stevia src/pos-input-method.c:90 handle_activate
                      └─ emit "activate"（注释明写：对每个 activate 都发）  ← 我们的补丁
                           └─ src/pos-app.c:214 on_input_method_activate
                                └─ pos_input_surface_set_visible(self, TRUE)
```

- 隐藏侧：`src/pos-input-surface.c:427`（`on_swipe` → `set_visible(FALSE)`）；`set_visible()` 在状态相同时早退（`:2711-2720`），所以**只有显式 TRUE 才能把它请回来** —— 即上链末端那一行是唯一来源。
- **为何「摸一下视图」也会弹**：T98 的守卫只看「被按的 surface 是 focused text-input 的根 surface 且 text input 为 enabled」（`phoc_input_method_relay_is_enabled()`），**不看落点是否在输入框上**。因此 focused 窗口里任何一次 press/touch-down 都会发 activate ⇒ 键盘回来。这与用户观察完全一致（不只是「点同一个输入框」，而是「触摸移动视图」也弹）。
- 与 docked / 外接键盘无关：这条链在 phosh 侧不经过 `PhoshOskManager`（`src/osk-manager.c:100-110` 的 `SetVisible` 只有 powerbar 开关、锁屏、availability 三处调用），`screen-keyboard-enabled` 只影响 stevia 的 `input_surface_can_show()`（`pos-app.c:169-186`）；所以「docked 开/关」的差异是**另一处**（elden8 的 `docked-manager` 门），不是本条的因。

## 2 由此产生的路线裁决（用户 2026-12-11 定，已写进台账）

1. **T126-A「让鼠标上滑稳定结束进程」= 作废**：上游用 hover ❌ 解决同一问题，更干净且无需我们维护补丁；`patches-userland/phosh-swipe-away-20261211/` 的补丁草案**不编、不部署、不投上游**（留档说明原因）。
2. **T126-B 的鼠标下滑收起 = 保留在役**（`55a7aba7…` 已实测生效），但**不再追改**。
3. **T126-C 外接键盘只留候选栏 = 不上机**（原 H42 取消；`out/phoc-pointer-drag-r77/phoc-extkbd-v2` 与 stevia 候选件留档不装）。
4. **第 3 条（收回后再弹）= 只登记不改**：新增台账 `T128`，判据与本文件 §1 链路；若将来要修，方向是「把 T98 的 `activate` 收紧到真正命中 text-input 的落点」或「去掉 stevia 的重复 activate 重显」，**两处都是我们的补丁，不涉上游**。
5. 在役件（phoc `acfd3d9e` / stevia `55a7aba7` / phosh elden8 `daba3194`）**保持不动**，不部署、不回滚 —— 本轮只整理。

## 3 本轮「整理」清单（只读核对）

| 项 | 现状 |
|---|---|
| 工作树与提交 | r78 已落 4 个提交（见 `TASKS/sessions/2026-12-11-第七十八轮.md`）；`scripts/ux-capture.sh` 等 r77 产物已入库 |
| 台账 | `.pi/pending/ledger.jsonl` 50+ 条 schema 全绿；T125 done、T126 改判、T127 部分完成、T128 新登记 |
| 报告 | `reports/round-77-summary-20261211.md`、`reports/t127-e5-calibration-r78-20261211.md`、`reports/aw88461-v2-0003-fix-r78-20261211.md`、`reports/camera-front-r78-20261211.md`、本文件 |
| 设备 | 零写入（本轮分析全在主机侧读源码）；在役三件 sha 未动（r78 gate 的全局段逐件核过） |
| 待人工 | H41（elden8 三分钟）仍待；H42 **取消**；H16 ping 日历、H39/B23 12-13、H29 pipewire issue |
