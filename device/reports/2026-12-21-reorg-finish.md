# 2026-12-21 主题分仓收尾报告

**结论**：按主题分仓重整已完成并提交，旧跟踪文件零丢失、零目标碰撞；提交里只有重命名/路径调整与文档改写，无构建产物、无密钥、无 `.pi`/任务板/会话内容。

## 1. 盘点核对（只读）

- 旧树 HEAD（`436493c216`）跟踪文件：**12805**
- `/tmp/reorg_plan.py` 映射核对：
  - 映射到新路径且磁盘落点存在：**11631**（其中 11628 统计为重命名：11627 R100 + 1 R097；3 项根文件保留修改：README.md / AGENTS.md / .gitignore）
  - 运维/任务板/会话等元数据移出仓库（落 `~/backup/y700-meta-20261221`，只读备份）：**1168**
  - 根符号链退场（`PITFALLS`、`patches`、`probes`、`tools`）：**4**
  - 目标碰撞：**0**；旧跟踪文件无对应落点：**0**（4 个符号链按计划退场；另 2 条 `kernel/patches/*` 属改名，内容仍在：`kernel/patches/README.md`→`kernel/README.md`、`kernel/patches/out-of-tree-dm-default-key/tests/.gitkeep`→`kernel/build/patches/out-of-tree-dm-default-key/tests/.gitkeep`）
- 工作区未跟踪文件（`--untracked-files=all`）：整理前 **211746** 条（整理时点记录，不可复现；含 GB 级产物目录）→ 适配 `.gitignore` 后非忽略未跟踪 = **0**（除 1 个新增报告 `ime/reports/tablet-mobian-phosh-ime-20261221.md`，已随本次入库）。
- 新树跟踪文件：**11640**（12805 − 1174 删除（含 `.pi/taskboard-pointer.md` 仅 `git rm --cached`，磁盘不动）+ 9 新增/改写）。

## 2. `.gitignore` 调整（适配新布局）

- 上游源码软链：`/geekidos-linux` `/linux` `/Y700-elden-linux` → `/kernel/geekidos-linux` `/kernel/linux` `/kernel/Y700-elden-linux`。
- 大目录保持忽略并改路径：`/device/wt/`、`/device/external`、`/device/out/*`（保留 `manifest` 白名单）、`/device/logs/`、`/device/runs/`、`/device/backup/*`（保留 fw/HA2/elden-dump 白名单）、`/device/rootfs/{alpine,dl,debs}/`、`/device/env-pass/*`、`/device/bootslot-b/*`、`/device/restore-259/*`、`/device/assets/android-20261119/`、`/kernel/camera/dl-cam/*`、`/kernel/cache/`。
- 跨主题通配：`**/reports/artifacts/**`（含白名单）、`**/reports/trials/*` 大件、`**/reference/gunyah-refs/**`、`**/versions/*.lock`、`**/patches/*.bak`、`**/patches/*/.deploy.lock`、`**/scripts/tools/gunyah-modules/*`。
- 运行时/运维：新增 `/.pi/`（.pi 不进仓库）、`/out/`（根 out 仅剩 host-queue 运行时残留）；保留 `/build`（根构建工作区软链）。
- 注：`kernel/build/` 是分仓后的**内核主题内容目录**（256 个已跟踪文档/脚本），不是构建工作区，故不整目录忽略；构建产物仍由 `/build` 与 `/kernel/cache/` 挡。

## 3. 文档改动

- `README.md`：仓库地图改为主题分仓、链接改 `device/docs/{DEVICE,RESOURCES,RUNBOOK-BRINGUP}/README.md`、脚本路径改 `kernel/build/scripts/` 与 `device/scripts/`；删去已不存在的 `INDEX.md`/`TASKS/`/`PITFALLS/README.md` 指针。
- `AGENTS.md`：重写为项目领域文档（机型/目标/新布局/核心原则/硬断言/设备安全/上游化/外发审批），删去子代理、任务板、pi-auto、`.pi`、sessions、lane、doctor/close-txn、pending/host-queue 等运维说明；所有脚本/文档指针改新路径。
- 新增主题 README：`atl/README.md` `device/README.md` `droidloom/README.md` `gaming/README.md` `ime/README.md` `phosh/README.md` `waydroid/README.md`；`kernel/README.md` 更新分仓布局与关键指针（原 `patches/README.md`）；`device/patches/README.md` 更新补丁位置说明。

## 4. 提交与推送

- 主提交：`995ed7f3e81d454c9760303a5efeef7bd5b95cb5` — `refactor(reorg): 仓库按主题分仓整理`（12814 files changed；11628+ 重命名，1174 删除，3 修改，9 新增）。
- 报告提交：本文件所在提交（紧随主提交）。
- 推送：见回执。

## 5. 边界与未动项

- 未移动/删除/替换 `.pi` 目录与 `.pi/sessions` 软链；未碰 `~/.config/pi-hub`（"未碰"为整理时点记录，不可从仓库复现）；`~/backup/y700-meta-20261221` 与 `~/backup/y700-elden-pre-reorg-20261221.bundle` 未改动。
- 未改设备/内核代码内容；未动 `~/backup` 原件；未执行 `git push --force`。
