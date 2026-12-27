# limbus rootcap runblocks 路径漂移与硬编码家目录修复（2026-12-27，主机侧）

来源：`gaming/limbus/reports/limbus-rootcap-route-20261225.md §5`（6 处路径漂移 + `scripts/device-lock.sh` 注释旧路径）。
任务：`t-20261226-5ee41a`。本轮零设备命令。

## 改动

- `device/out/limbus-rootcap-r121-20261217/runblocks/`（git 忽略的工作产物，原地修复）：
  - `r0-deploy.sh`：`R109`/`R121` 默认路径 → `$ROOT/gaming/limbus/patches/…`
  - `r1.sh`：新增 `HOSTRC=${HOSTRC:-$ROOT/gaming/limbus/scripts/limbus-rootcap}`，调用 `$HOSTRC/host-r1-readonly.sh`
  - `r2.sh`：`APK_DIR` 默认 → `$ROOT/device/out/limbus-howto-20261205`
  - `r3.sh`：新增 `DIR`/`HOSTRC`；spec 默认 `$DIR/probes-stock-r121.spec`，parser 用 `$HOSTRC/host-parse-trace.py`
  - `r4.sh`：新增 `HOSTRC`，`$HOSTRC/host-scan-memory-strings.py`
  - 全部 5 件：`ROOT` 默认去硬编码家目录（`git rev-parse --show-toplevel || pwd`）；注释里的 `scripts/device-lock.sh`/`out/…` → `device/scripts/device-lock.sh`/`device/out/…`
- `device/out/limbus-rootcap-r127-20261217/u345-sample-blocks.sh`（工作产物）：`CLASSIFY` 默认 → `$ROOT/gaming/limbus/patches/limbus-rootcap-r127-20261217/host-u345-classify.py`，`ROOT` 去硬编码，注释路径同步。
- `gaming/limbus/reports/artifacts/r127/LIMBUS-ROOTCAP-BASELINE/u345-sample-blocks.sh`（仓内受控副本）：同上修复并随本轮提交。

## 自检读数

- 旧路径检索（目标 7 件）：`patches-userland` / `/home/xuqianhui` / `$ROOT/scripts/limbus-rootcap` / `$ROOT/out/` / `scripts/device-lock.sh` / `out/limbus-rootcap` / `out/limbus-howto` = **0 命中**。
- `bash -n device/out/limbus-rootcap-r121-20261217/runblocks/*.sh`：5/5 rc=0。
- `sh -n device/out/limbus-rootcap-r127-20261217/u345-sample-blocks.sh`、`sh -n gaming/limbus/reports/artifacts/r127/LIMBUS-ROOTCAP-BASELINE/u345-sample-blocks.sh`：rc=0。
- 未在仓根造 `scripts/` `patches-userland/` `out/` 软链。

## 边界

- `device/out/**` 按 `.gitignore` 不入库（工作产物原地修）；入库仅 `u345-sample-blocks.sh` 受控副本 + 本报告。
- 未上机、未跑任何 runblock（本轮只做主机侧路径/语法修复）。
