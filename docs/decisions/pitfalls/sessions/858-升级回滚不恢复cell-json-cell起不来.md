# #858 升级回滚只恢复二进制、不恢复 `cell.json` ⇒ cell 起不来（`start-limit-hit`），整机没有 Android

- **日期**：2026-12-06（第三十四轮；`reports/droidloom-r34-61-first-run-20261206.md`）
- **现场**：61 首跑（v1 窗口）把 `cell.json` 合并到 53 条（61 recipe）后，因窗口收尾的安全断言回滚到 55。
  回滚把 runtime/宿主件/package.json 都换回 55，**`cell.json` 仍是 53 条** ⇒ 用户单元反复失败：

```
droidloomctl: stat Android file override /usr/lib/droidloom/current/bin/installd: No such file or directory (os error 2)
droidloom.service: Control process exited, code=exited, status=1/FAILURE
droidloom.service: Start request repeated too quickly.
droidloom.service: Failed with result 'start-limit-hit'.
```

`droidloomctl status` 仍报 "Android is ready"（陈旧态），`systemctl --failed` 也是 0 —— **两个读数都判不出「没有 Android」**。

## 结论

`droidloom-supervisor` 在 cell 启动、`pivot_root` 之前逐条校验 `android_file_overrides[].source` 必须是存在且可执行的普通文件
（`development.rs:188`；#852）。61 的两条覆盖项（`bin/installd`、`lib64/libgui.so`）在 55 的 runtime 里**不存在**
⇒ 校验失败 ⇒ cell 起不来。回滚语义必须包含「数据」而不只是「文件」。

## 修复（2026-12-06，`scripts/droidloom-61-upgrade.sh`）

- `backup_all()`：把 `/etc/droidloom/cell.json` 一起 `cp -a` 进 `$BACKUP/cell.json`；
- `rollback()`：在 `start_all` **之前** `cp -a "$BACKUP/cell.json" "$CELL_JSON"`，并打印恢复后的条目数；
  缺备份时 WARN（不静默）。
- 机器门：check-doctor §48 **A6** —— rollback 必须既有备份（`CELL_JSON -> BACKUP`）也有恢复（`BACKUP -> CELL_JSON`），
  并有反作弊（摘掉恢复行 ⇒ 判红）。
- 单测：`--selftest` 新增 `rollback_restores_celljson`（12/12 PASS）。

## 本轮实测（自证）

第二发窗口（`out/droidloom-r34-20261206/window2.sh`）：61 判据全绿后显式 `--rollback`：

```
[droidloom-61] 回滚：从 /root/droidloom-backup-61-20261206-150357 恢复
[droidloom-61] 回滚：cell.json 覆盖项已恢复到备份态（51 条）
... 之后：release=55 / cell.json 51 2fe597f2… / adb sys.boot_completed=1 / failed=0 / surfaceflinger=1
```

## 同族

- #852（覆盖项要合并进 cell.json）、#857（读数取得位置错 ⇒ 红绿都不可信：这次 `status`/`--failed` 双双看不出没有 Android）。
- 判据修正：从 61 回到 55 后核实「真的有 Android」必须读 **设备侧 `adb getprop sys.boot_completed`**，不是 status。
