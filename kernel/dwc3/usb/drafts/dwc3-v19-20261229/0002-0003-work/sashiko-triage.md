# v19 0002/0003 sashiko 3/3 逐条处置

来源：`python3 kernel/upstream/scripts/mailctl.py show 17249`（sashiko 3/3，8 条）。
落点文件：`v19-0003-usb-roles-add-USB-High-Speed-connector-multiplex.patch`（下称 0003）与
`v19-0002-usb-roles-look-up-role-switches-attached-to-a-gr.patch`（下称 0002）。

## Medium 4

1. **usb_hs_mux_set_role() ignores mux and controller errors** → 已修，0003 `drivers/usb/roles/usb-hs-mux.c`：
   `usb_hs_mux_set_role()` 在 `mux_control_select()` 失败时不再继续，而是回滚 port/desired/active 状态并返回
   `ret`；`usb_role_switch_set_role(mux->ctrl_sw, selected_role)` 失败同样回滚并返回 `ret`。
   新增 `usb_hs_mux_rollback()` 恢复 `port->role/seq`、`mux->desired_port` 与 mux 原 active port；
   并记录 `mux->ctrl_role`，`selected_role == ctrl_role` 时不再重复调用控制器 role switch（inactive port
   更新不再触发多余回调/KOBJ_CHANGE）。
2. **usb_hs_mux_cleanup() leaves controller in active USB role** → 已修，0003 `usb_hs_mux_cleanup()`：
   先置 `ready=false` 并注销两个 connector role switch（`usb_role_switch_unregister()` 等待在途回调），
   再在 `mux->lock` 下若 `ctrl_role != USB_ROLE_NONE` 则 `usb_role_switch_set_role(mux->ctrl_sw,
   USB_ROLE_NONE)`，随后才 `usb_role_switch_put()`；不引入与 set_role 的锁序死锁（unregister 在锁外）。
3. **premature fwnode_handle_put() on usb_hs_mux_probe() error** → 已修，0003 `usb_hs_mux_probe()`：
   删除原 `err:` 里的 fwnode 释放循环；port fwnode 引用统一由 devm 注册的 `usb_hs_mux_cleanup()`
   先 `usb_role_switch_unregister()` 后 `fwnode_handle_put()` 释放，避免 0002 失败时先放 fwnode 再注销 switch。
4. **leak endpoint fwnode reference on error in usb_hs_mux_probe()** → 已修，0003 `usb_hs_mux_probe()`：
   遍历端点时任何 `break` 错误路径都在 `if (ret)` 分支 `fwnode_handle_put(ep)`；成功迭代由
   `fwnode_graph_for_each_endpoint()` 的下一次 `next_endpoint()` 释放；port fwnode 转移到 `ports[state].fwnode`
   后由 cleanup 释放；局部 `ctrl` 在 `err:` 统一 `fwnode_handle_put(ctrl)`（已转交 `ctrl_sw` 后置 NULL）。

## Low 4

5. **USB_HS_MUX depends on hidden MULTIPLEXER instead of selecting it** → 已修，0003 `drivers/usb/roles/Kconfig`：
   块内改为 `select MULTIPLEXER`，删除冗余的 `depends on USB_ROLE_SWITCH && MULTIPLEXER`
   （`config USB_HS_MUX` 位于 `if USB_ROLE_SWITCH` 块内）。
6. **usb_hs_mux_probe() defers forever on disabled controller** → 已修，0003 `usb_hs_mux_probe()`：
   控制器改由 `port@2` endpoint 的 `fwnode_graph_get_remote_port_parent()` 取得，先
   `fwnode_device_is_available(ctrl)`，disabled 返回 `dev_err_probe(dev, -ENODEV, ...)`；
   查不到 role switch 用 `dev_err_probe(dev, -EPROBE_DEFER, ...)` 记录 defer 原因。
7. **wrong %d format for unsigned int in usb_hs_mux_probe()** → 已修，0003 `usb_hs_mux_probe()`：
   `mux_control_states()` 用 `%u`（`"mux controller has %u states, need %d\n"`）；
   port 下标 `i` 为 int，设备名用 `%d`。
8. **dead code in usb-hs-mux driver** → 已修，0003 `drivers/usb/roles/usb-hs-mux.c`：
   删除空 `usb_hs_mux_remove()`（platform_driver.remove 可省）、未读的 `platform_set_drvdata()` 与
   `struct usb_hs_mux_port.errors` 计数器。

## v19 SCHEMA-CONTRACT 落点与实现备注

- 0003 按契约 (c)(d)(e)(f)(g) 重写：不再读 endpoint 的 `mux-state`/`usb-role-switch`，不再用
  `fwnode_find_reference(dev, "usb-controller", 0)`；遍历 mux 端点，port reg 0/1 为 connector 端口
  （state=reg，`desc.fwnode` 注册在该 **port 节点**），reg 2 为上游 port@2，经其 endpoint 的
  remote port parent 找到控制器节点再 `usb_role_switch_find_by_fwnode()`。
- **API 勘误（对 SCHEMA-CONTRACT (c) 草图）**：实测本树 `fwnode_graph_get_port_parent(ep)` 返回的是
  endpoint 所属 **port 的父设备节点**（即 mux 节点，见 `drivers/base/property.c:1164` 与
  `of_fwnode_graph_get_port_parent()`），不是 port@N。故 0003 用 `fwnode_get_parent(ep)` 取 port@N 节点读 `reg`；
  契约意图（读 port reg）不变。
- 0002 `usb_role_switch_at_endpoint()` 按契约 (f)：对每个调用方 endpoint 取
  `fwnode_graph_get_remote_port(ep)` 与 `fwnode_graph_get_remote_port_parent(ep)`；仅当 parent
  `fwnode_device_is_available()` 且带 `usb-role-switch` 标记才继续，在 remote port fwnode 上以
  `id = NULL` 调 `usb_role_switch_match()`。
  **P1-1 修正（2026-12-29 审计后）**：只有在该 port 上**已注册**的 switch（`!IS_ERR_OR_NULL(sw)`）
  才被采用并返回；`usb_role_switch_match()` 返回 `ERR_PTR(-EPROBE_DEFER)` 时视为“该 port 尚无
  switch”，继续扫描/返回 NULL，交回既有 `device_connection_find_match()` /
  `fwnode_connection_find_match()` 裁决。上一版把 `ERR_PTR(-EPROBE_DEFER)` 当作真值直接返回，会把
  “connector endpoint 直连带 `usb-role-switch` 的 controller 节点”的既有平台（如
  `imx8mp-evk.dts` 的 `usb_con` + `&usb_dwc3_0`、`tegra234-p3740-0002+p3701-0008.dts` 的
  connector + `usb2-0`，switch 都注册在 controller 节点上）永久 defer。
  修正后两个形状的裁决：
  - mux 形状且端口 switch 未注册：helper 返回 NULL → 旧路径取 `remote_port_parent` = **mux 节点**
    （带 `usb-role-switch`）、该节点上没有 role switch 设备 → `usb_role_switch_match()` 返回
    `-EPROBE_DEFER` ⇒ **deferral 保持**（与 v18 语义一致）。
  - connector→controller 直连形状：旧路径取 `remote_port_parent` = controller 节点 → 命中
    controller 自己注册的 switch ⇒ 消除回归。
  已知限制（controller 侧 endpoint 看到 mux 带 flag、remote port=port@2 无 switch ⇒ helper 返回
  NULL 后旧路径兜到 mux 节点的 `-EPROBE_DEFER`）在 commit message 与 `class.c` 注释中写明；当前仅
  connector 侧调用查找。

## P2 处置（2026-12-29 审计，均已修）

- **P2-2（0003）**：`usb_hs_mux_set_role()` 在 `mux_control_deselect()` 之后先置
  `mux->active_port = -1` 再 `mux_control_select()`；失败时 `usb_hs_mux_rollback()` 看到
  `active_port != old_active` 会重新 select 旧口（旧版 active_port 留旧值 ⇒ 回滚跳步，
  非 `MUX_IDLE_AS_IS` 的 `idle-state` 下硬件在 idle 而驱动仍以为旧口有效）。
- **P2-3（0003）**：probe 找到 `ctrl_sw` 后用 `usb_role_switch_get_role(mux->ctrl_sw)` 同步
  `mux->ctrl_role`（本树 `drivers/usb/roles/class.c:102-129` 已导出该 API，dwc3 的
  `dwc3_usb_role_switch_get()` 会读回真实角色）；cleanup 仅在 probe 曾 `ready=true`（真的接管过）
  且 `ctrl_role != NONE` 时把控制器设回 NONE，避免 probe 失败路径反改控制器状态。
  set_role 处加注释说明锁序（`mux->lock` 把 mux 切换与控制器 role 变更配对；控制器回调只改
  dr_mode，不回连本驱动端口 switch；cleanup 的 `usb_role_switch_unregister()` 在锁外）。
- **P2-6（0003）**：`usb_hs_mux_pick()` 加注释说明仲裁策略：最早置非 NONE（最小 `seq`）的端口占线。
- **P2-7（0003）**：probe 初始 `mux_control_select(mux, 0)` 失败时解锁并返回
  `dev_err_probe(dev, ret, ...)`（不再 `ready=true` 返回 0）；devm cleanup 随后注销两个 switch
  并释放 fwnode。
- **P2-1（cover）**：cover 正文补一句“As in video-mux, port reg carries the mux state, so no
  mux-states property is added.”（与 Rob 回信承诺的 mux-states 差异如实落文）。
- **P2-4/P2-5**：已同步 `SCHEMA-CONTRACT.md`（required port@0/1/2 + 多余/重复由驱动 -EINVAL；
  `fwnode_get_parent(ep)` 草图与区别说明；port reg = state，无 mux-states）与 `PREP.md` 顶部
  状态（改为历史快照，指向 README）。
- **P2-8**：三枚 patch 在一棵以 190437dbf 为根的新 worktree（`/tmp/dwc3-v19-fix-patchgen`）上
  重打成连续 3 个 commit 后重新 `git format-patch -v 19` 生成，`From` sha 与 `base-commit`
  同链；同时修掉上一版 0001 缺 `-- \n2.53.0` 签名尾（`-- ` + 版本行）、以及同目录残留一枚旧 slug 的重复 0001。
