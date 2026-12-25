# phosh-T120-drag-r73 — 外接鼠标拖不动顶栏/底栏抽屉（T120 最小修）

## 改什么
`0001-home-keep-overview-draggable-for-pointer-users.patch`：phosh `src/home.c`
`update_drag_handle()` 删除「已展开 + 无运行活动 ⇒ `PHOSH_DRAG_SURFACE_DRAG_MODE_NONE`」
的降级分支，drag surface 全程保持 `DRAG_MODE_HANDLE`。+5/−7（含 diff 头），单文件单处。

## 为何最小
- 定因（r72 已核，行号复核于 2026-12-10）：phoc 确实把 pointer button/motion 喂进手势
  （`phoc:src/cursor.c:1471,1486-1493`），不是 touch-only 过滤；真约束是
  ① 展开态无运行活动时 `drag_mode=NONE`（`phosh:src/home.c:170-175`）⇒ 抽屉完全不可拖，
  指针用户唯一的收起手段被关死；② 折叠态把手带 = 15 逻辑 px。
- 候选一（折叠态把手带对 pointer 放宽）**几何上不可行**：home surface 折叠时是整屏高的
  bottom-anchored surface 下坠、仅顶部 15 px 在屏内，`point_is_handle`（bottom：`sy < drag_handle`）
  放宽只会扩大**屏外**区域，指针达不到——故本轮不做，只做候选二。
- 不新增 gschema key；不动 phoc；Esc/Alt+F4 属 phoc 上游缺能力，本轮不做（见 `TASKS/next/T120.md`）。

## 基线
补丁基于 `<build-cache>/build/sync-phosh-20261129`（phosh 0.59.0 + 本仓 T115 等未提交工作树改动，
即 r73 设备构建源）。因该共享树在并发 lane 下被反复还原，编译/判据改用私有副本
`out/phosh-t120-r73/src/`（同一基线 rsync + 本补丁）。

## 如何回滚
```sh
# 源树回滚（在应用了补丁的树里任选其一）
patch -p1 -R -d <phosh源树> < patches-userland/phosh-T120-drag-r73/0001-*.patch
git apply -R patches-userland/phosh-T120-drag-r73/0001-*.patch   # 在 phosh git 树内
# 设备回滚 = 换回未打补丁的 phosh 包（本轮未部署，无设备侧动作）
```

## 验证
- `git apply --check` / `patch -p1 --dry-run` 对基线通过（本目录补丁，干净基线副本实测）。
- 编译：`sudo -n /usr/local/sbin/<chroot-build-wrapper> out/phosh-t120-r73/src --name phosh-t120
  -- -Dtests=false -Dintrospection=false -Dman=false -Dgtk_doc=false -Dvapi=false
  -Dbindings-lib=false -Dphoc_tests=disabled` ⇒ 718/718，`RESULT: PASS`。
- 判据：`scripts/t120-drag-probe.sh --check` / `--selftest`（三态退出码）。
