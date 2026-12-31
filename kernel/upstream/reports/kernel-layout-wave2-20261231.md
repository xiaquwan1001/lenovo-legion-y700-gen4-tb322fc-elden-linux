# kernel 布局迁移第二批与消费者离线对照（2026-12-31 UTC）

**第二批迁 8 篇报告、触及 9 篇文档的 82 个链接（46 行），移除 4 个叶占位；9 个目标叶已有原件，17 个仍空。** 同批保留仍被任务板引用的 Held-B 原位，并加入 4 组离线夹具。发现并修复 `SERIES_ROOTS` 单个根缺换行导致空集的问题；默认发现规则未切换，未动补丁、构建、发信、设备或冻结证据。

基线与第一批审查提交 `6f67b7f6a431f36cc5e42fa339c10f9b1a8ca701`；本报告不含上轮 M1 盘点报告的改写，那份固定基线的历史快照仍保留旧路径。批次图见[第一批盘点](kernel-layout-migration-deps-20261231.md)。

## 1. 已迁报告（8 篇）

| 批次提交 | 目的地 | 迁入报告 | 链接 |
|---|---|---|---|
| `44c72caa63` | `daily-next/audio-haptics`、`daily-next/suspend` | 日安静音判据、挂起失败取证（2 篇） | 0 |
| `83079ded8f` | `reliability-next/board-power` | WL2868C 输入轨取证（1 篇） | 0 |
| `b683c4e803` | `mainline-next/usb`、`reliability-next/usb-recovery` | DD 接口夹具、12-29 模型归主线；12-30 模型、普通断开、Held-A 归恢复（5 篇） | 移动件 80 + 原位 Held-B 入链 2 |

USB 5 篇互相引用，必须在同一提交迁移；`dwc3-v19-h2-held-b-20261229.md` 只更新指向普通断开对照的入链，仍在原位。全部只改 Markdown 相对目标，保留片段和正文；附件、脚本与补丁原位。迁入主题各去一个 `.gitkeep`，并新增 [USB 恢复索引](../../reliability-next/usb-recovery/README.md) 作为任务板旧文件名的对应表。

## 2. 保留与冻结边界

- Held-B 仍被未完成 HW-02/05 任务与 `kernel/usb/scripts/hs-mux-h2-lab.sh` 的附件路径依赖；它和旧 usb/reports 下 1,553 件附件不搬。
- 任务板运行记录不改：`t-20261230-3c2850` 仍写旧目录名，`t-20261230-835364`、`t-20261230-c65589` 仍按旧 basename 找 Held-B；报告索引给出新件对应关系，任务验收内容与未解状态不变。
- 9 篇改动文档的本地 Markdown 目标均存在；第一批 M1 报告、`links.tsv`、`paths.tsv`、`batches.tsv` 及历史 RUN 中的旧路径是冻结快照，不随本轮改写。
- 首批已填的 flash、pstore、platform、usb-recovery、backports 未回到本轮范围；剩余 72 篇一级报告暂留原位（71 篇 c24 基线报告 + 基线后新增的 vk218 报告），按专题复核，不整目录照搬。
- 本批未上机、未构建、未部署、未外发，也不改变任何硬件问题的已证实/未证实结论。

## 3. 消费者离线对照

[test-kernel-layout.py](../scripts/tests/test-kernel-layout.py) 用临时目录驱动当前真实脚本，不写仓、不联网，4/4 通过：

| 夹具 | 正例 | 负例/当前盲区 |
|---|---|---|
| 草稿发现 | 旧根的深度 1、2 及 `drafts/upstream/<系列>` 命中；`SERIES_ROOTS` 可替换根 | 空壳、深度 3、`kernel/<topic>/<subtopic>/drafts`、`kernel/*-next/**/drafts` 均不可见 |
| init 挂钩 | device 同名件和 `kernel/*/scripts/` 一级件命中 | 迁入 `kernel/daily-next/.../scripts/` 或 `reliability-next/.../scripts/` 会报缺件 |
| 发信日志 | 旧 drafts/archive/mail 模式去重，多枚补丁一份事件，无日期头回退文件名；非 250 跳过；只读回填不写账 | `-next` 叶和 `kernel/dwc3/usb/drafts/` 深层目录不可见；新增 21 条只读回填结果不得写回 |

实测当前默认集合保持 96 个系列（路径逐行 LF 的 SHA-256 `ad8d18e664938dd485ee65d5d29e3b3d7f9297278b9b138b35bea8e05fa65511`）；深层为 20 个根、77 个系列，不在默认内。发信日志发现 33 份、可解析事件 29 个、账面 99 行。脚本修复只针对显式 `SERIES_ROOTS`：原实现输出无末尾换行，单个根在 `while read` 中会变成空集；改为 `printf '%s\n'` 后夹具正例命中，默认分支未改。切换扫描集合仍须另案评审。

## 4. 离线复核

```sh
python3 -B kernel/upstream/scripts/tests/test-kernel-layout.py
bash -n kernel/upstream/scripts/upstream-blob-drift.sh
git diff --check 6f67b7f6a4 HEAD
git diff --find-renames=20% --stat 6f67b7f6a4 HEAD
```

测试应 4/4 OK；`git diff --check` 无输出。历史快照中的旧路径命中应只在 `kernel-layout-migration-deps-20261231*` 和留档证据中。回滚按批次整提交反向撤销，先撤 USB 簇，再撤单篇主题迁移。

## 5. 下一阶段组织

1. **消费者迁移另案**：先把 `-next` 与深层草稿/日志的期望集合写成脱敏基线，再分别评审 `upstream-blob-drift.sh`、`send/rate.py` 与 `check-init.sh`。不得在切换前向占位叶写发信或运行输入。
2. **报告继续按簇迁移**：优先没有外部任务和脚本依赖的专题报告；遇到任务板、脚本或独立哈希依赖，先保留原位并登记对应关系。
3. **有依赖的批次先拆外链**：任何新毛刺先补夹具，再改发现规则；默认集合或路径语义变化必须同时给正反例和回滚验证。
