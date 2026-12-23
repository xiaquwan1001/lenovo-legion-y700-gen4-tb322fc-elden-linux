# atl/ — Android Translation Layer（ATL 用户态）

- `patches/` `drafts/`：ATL / bionic / art 相关补丁与上游草稿。
- `scripts/`：ATL 构建、沙箱与探针脚本。
- `reports/`：ATL 能力面与实测报告；`archive/`：归档。

---

## 边界 / 上游 / 溯源（吸收自 armlinux-atl，2026-12-22）

通用 ARM Linux 上游跟进仓：**ATL（Android Translation Layer）**。
测试机可能是 Lenovo Y700（elden/TB322FC），但本仓代码/补丁**不带产品/机型特例**；设备 profile 与硬件证据留在 `xqh/y700-elden`。

## 边界
- `patches/atl-*`：ATL 上游补丁系列（WebView / Clipboard / OpenXR / OpenSLES / Compose stubs 等）；`drafts/atl-*`：上游草稿
- `scripts/atl-*`：功能探针/复现/构建脚本；`scripts/tools/`：仓内检查工具（红线 / 轨迹时效）
- `reports/atl-*`：相关历史报告（由 y700-elden 按路径前缀迁移；历史证据全量仍在 y700）；`archive/`：归档
- 不收：droidloom/Waydroid 运行时、设备镜像、含 `elden` 名的设备 profile（留 y700）
- `external/`（gitignore，仅本地）：ATL 大件工作区收归——`atl-arm64/`（arm64 交叉 rootfs/工具链，7.2G）、`atl-review-dialogs-20261221/`（对话框复核前缀/探针/证据，1.8G）、`projects/armlinux-atl/`（外部 clone + `out` 软链）；`~/atl-arm64`、`~/atl-review-dialogs-20261221`、`~/projects` 留同名软链指向此处（文档内绝对路径继续可用，2026-12-22 迁入）

## 上游
Android Translation Layer 上游 GitLab（MR/issue 台账见 `reports/atl-*`）。

## 迁移来源
迁移来源见 `git log -3 -- atl/MIGRATION.md`：来自 `xqh/y700-elden@05b145253f7a2d29ca3c67936ef5e9cd1417f770`，
**289 文件 / 47 commits**，`git filter-repo` 保留历史；源仓历史未改。远端：https://git.ustc.edu.cn/xqh/armlinux-atl（public，main 已首推）；发展轨迹概况用 `git log --oneline -- atl/TRAJECTORY.md` 复核。

## 红线
- 通用代码不写产品/机型特例（elden/TB322FC/Lenovo）。
- 检查入口：`python3 atl/scripts/tools/redline-check.py`（rc=0 为过，基线 `atl/scripts/tools/redline-allowlist.tsv`，只减不增）。
- 投递上游前按 y700 仓技能 `upstream-pr-etiquette` 自查；每条论断附可复现证据。

## 文档时效
- `python3 atl/scripts/tools/trajectory-check.py` 检查 `TRAJECTORY.md` 无时效字段且 kb 有有效 doc-ttl 条目；`--selftest` 用坏样本阴性自测（必红）。
