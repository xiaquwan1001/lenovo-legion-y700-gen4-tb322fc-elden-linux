# LANE-f — T120 抽屉拖拽最小修（r73，2026-12-10）

## 状态：完成（未部署）
- 修：phosh `src/home.c` `update_drag_handle()` 删除展开态无运行活动 ⇒ `DRAG_MODE_NONE` 降级，
  全程保持 HANDLE。候选「折叠把手带放宽」几何上无效（屏外带），放弃，取舍见报告 §1。
- 件：`patches-userland/phosh-T120-drag-r73/0001-home-keep-overview-draggable-for-pointer-users.patch`
  （+5/−7 含头）+ `README.md`；判据 `scripts/t120-drag-probe.sh`（--check/--selftest/--help，三态 rc）。
- 编译：chroot phosh-t120，私有源树 `out/phosh-t120-r73/src/`（共享 sync 树被并发 lane 两次还原，
  改私有副本；`git apply` 在仓内会静默跳过，用 `patch -p1`），718/718 `RESULT: PASS`；
  build-slot take/drop 已清。**本轮未部署、未写设备。**
- 报告：`reports/phosh-t120-drag-r73-20261210.md`；门禁 `gate.sh --lane f` FAIL=0。
- 上机验收两动作：① 展开态鼠标拖 home bar 可收起抽屉（修前无响应）；② 折叠态上拖展开无回归。
