# phosh/ — Phosh / Phoc / Stevia 桌面栈

## 目录（按上游组件分子目录，2026-12-25 拆分）

- `shell/`：**phosh shell 本体**（含 gmobile / alpine 发行版补丁、greetd/会话备料、GTK4 移植）。
- `phoc/`：**phoc 合成器**（旋转过渡 / 手势 / output-power / syncobj 等）。
- `stevia/`：**stevia OSK**（分栏键盘、候选条、退格/滑动手势）。
- `pms/`：**phosh-mobile-settings**（applications 面板、gcc-panels）。
- `gtk/`：**GTK 工具包面**（GTK4 迁移 !10010、gdk nav 补丁、GTK/Qt 玩具客户端与 outreach）。
- `ux/`：**跨组件交互与验证**（app-grid 抖动、a11y/atspi 探针、gesture/OSK 流程探针、
  `wayland-protocols` navigation-intent 跨组件协议与上机验证）。

每个组件内沿用 `patches/` `drafts/` `reports/` `scripts/`（按实际有内容建）。

主题级共享件（不分组件）：

- `scripts/`：构建/安装/部署/会话脚本（`build-phoc-*.sh`、`build-phosh-*.sh`、`phoc-install.sh`、
  `phosh-install.sh`、`deploy-*.sh`、`start-desktop.sh`、`setup-session-greetd.sh`）与 `tools/`（红线/轨迹门、uinput 系工具件）。
- `reports/artifacts/`：证据目录（跨组件共用、历史报告只读引用）；`reports/trials/` `reports/d-reboot-*/`：设备回归留档。
- `drafts/external-drafts-20261220/`：跨组件外发批次（SENT + 各组件 receipt，拆开即断链）。
- `reports/iio-*.md` `libssc-*.md` 与 `drafts/{iio-sensor-proxy,libssc}-upstream-20261224/`：传感器线上游件（不属桌面栈组件）。
- `pitfalls/sessions/`：桌面栈踩坑条目（编号在主题级全局引用，不按组件拆）；`archive/`：归档；`versions/`：版本台账。

---

## 边界 / 上游 / 溯源（吸收自 armlinux-phosh，2026-12-22）

通用 ARM Linux 上游跟进仓：**Phosh / Phoc / Stevia / Gmobile / Phosh Mobile Settings / Wayland protocols** + 桌面会话辅助脚本。
测试机可能是 Lenovo Y700（elden/TB322FC），但本仓补丁/脚本不带产品/机型特例；设备 profile 留 `xqh/y700-elden`。

## 边界
- 补丁/草稿按组件落位：`phosh/<组>/patches/`、`phosh/<组>/drafts/`
- 脚本：`phosh/scripts/`（构建/部署/会话/工具）+ `phosh/<组>/scripts/`（组件探针与自检）
- 报告：`phosh/<组>/reports/`；证据留 `phosh/reports/artifacts/`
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
- `python3 phosh/scripts/tools/trajectory-check.py` 检查 `TRAJECTORY.md` 无时效字段且 kb 有有效 doc-ttl 条目；`--selftest` 用坏样本阴性自测（必红）。
