# phosh/ — Phosh / Phoc / Stevia 桌面栈

- `patches/` `drafts/`：已上机验证的补丁与上游草稿。
- `scripts/`：构建/安装脚本（`phoc-install.sh`、`build-phosh-fork-tests.sh`、`build-phosh-*.sh`…）。
- `pitfalls/sessions/`：桌面栈踩坑条目；`reports/`：报告；`archive/`：归档；`versions/`：版本台账。

---

## 边界 / 上游 / 溯源（吸收自 armlinux-phosh，2026-12-22）

通用 ARM Linux 上游跟进仓：**Phosh / Phoc / Stevia / Gmobile / Phosh Mobile Settings / Wayland protocols** + 桌面会话辅助脚本。
测试机可能是 Lenovo Y700（elden/TB322FC），但本仓补丁/脚本不带产品/机型特例；设备 profile 留 `xqh/y700-elden`。

## 边界
- `patches-userland/{phoc,phosh,stevia,gmobile,pms,wayland-protocols}-*`、`patches/phoc-*`、`patches-userland/upstream|withdrawn`
- `scripts/`：phoc/phosh/stevia 构建与部署、gesture/lisgd、deskstack、greetd 会话、glycin shim、atspi/a11y、ux 探针
- `reports/{phoc,phosh,stevia,gmobile,pms,wayland-protocols,gesture,deskstack,greetd,glycin,atspi,a11y,ux}-*`
- 不含：中文输入法栈（已独立到 `armlinux-ime`）、设备 gsettings/dconf/服务清单、`gmobile-elden-*.json`（留 y700）

## 上游
`gitlab.gnome.org/World/Phosh/{phoc,phosh,stevia,gmobile}`、`guidog/phosh-mobile-settings`、`wayland-protocols`。
跨 freedesktop / GTK 上游跟踪索引：`device/drafts/freedesktop-upstream-20261221/`（不另拆 wlroots/gtk 子仓；GTK 备料用 `git ls-files 'device/drafts/freedesktop-upstream-20261221/gtk/*'` 现查）。

## 迁移来源
迁移来源见 `git log -3 -- phosh/MIGRATION.md`：来自 `xqh/y700-elden@05b145253f7a2d29ca3c67936ef5e9cd1417f770`，
**414 文件 / 189 commits**，`git filter-repo` 保留历史；源仓历史未改。远端：https://git.ustc.edu.cn/xqh/armlinux-phosh（public，main 已首推）；发展轨迹概况用 `git log --oneline -- phosh/TRAJECTORY.md` 复核。

## 红线
- 通用代码不写产品/机型特例（elden/TB322FC/Lenovo）。
- 投递上游前按 `upstream-pr-etiquette` 自查。

## 文档时效
- `python3 tools/trajectory-check.py` 检查 `TRAJECTORY.md` 无时效字段且 kb 有有效 doc-ttl 条目；`--selftest` 用坏样本阴性自测（必红）。
