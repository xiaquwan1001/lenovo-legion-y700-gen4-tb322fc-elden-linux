# ime/ — 中文输入法与屏幕键盘

- `patches/` `drafts/`：fcitx5 / rime / 输入法栈补丁与备料。
- `scripts/`：输入法部署与探针脚本。
- `pitfalls/sessions/`：输入法踩坑；`reports/`：报告；`archive/`：归档。

---

## 边界 / 上游 / 溯源（吸收自 armlinux-ime，2026-12-22）

通用 ARM Linux 上游跟进仓：**中文输入法 / 虚拟键盘（zh-ime, fcitx5/Rime, OSK focusd）**。
测试机可能是 Lenovo Y700（elden/TB322FC），但本仓补丁/脚本不带产品/机型特例；设备服务配置与真机证据留 `xqh/y700-elden`。

## 边界
- `patches-userland/zh-ime*`：fcitx5/Rime/OSK 相关补丁系列
- `scripts/{ime-*,zh-ime*,osk*,deploy-zh-ime.sh,check-ime-candidates.sh}`、`tools/ime-*`、`probes/ime-*|kimpanel-probe.py`
- `reports/{zh-ime,ime-,osk}*` 及相关 artifacts
- 不含：`rootfs/debian/elden-ime-*` / fcitx5 服务文件（设备 profile，留 y700）、`build-phoc*`（归 phosh）
- stevia 补丁归属：`stevia` 源码补丁与上游 MR 台账归 `armlinux-phosh`，中文输入法栈语义、需求规格与验收判据归本仓；本仓仅在 `patches-userland/zh-ime-pipe-selection-20261220/` 保留 pipe 协议草稿（投递归 `armlinux-phosh`）。

## 上游
fcitx5 / Rime / squeekboard / stevia（OSK）及 `phosh` 的 input-method 协议面（具体落点见各补丁 README）。

## 迁移来源
迁移来源见 `git log -3 -- ime/MIGRATION.md`：来自 `xqh/y700-elden@05b145253f7a2d29ca3c67936ef5e9cd1417f770`，
**108 文件 / 82 commits**，`git filter-repo` 保留历史；源仓历史未改。远端：https://git.ustc.edu.cn/xqh/armlinux-ime（public，main 已首推）；发展轨迹概况用 `git log --oneline -- ime/TRAJECTORY.md` 复核。

## 红线
- 通用代码不写产品/机型特例（检查模式见 `tools/redline-check.py`）。
- 投递上游前按 `upstream-pr-etiquette` 自查。

## 文档时效
- `python3 tools/trajectory-check.py` 检查 `TRAJECTORY.md` 无时效字段且 kb 有有效 doc-ttl 条目；`--selftest` 用坏样本阴性自测（必红）。
