# gaming/ — x86 模拟 / Steam / 游戏相关

- `patches/` `drafts/`：limbus / box64 / Steam 与 rootcap 相关补丁与备料。
- `scripts/`：构建/运行/探针脚本。
- `reference/`：参考件；`pitfalls/sessions/`：踩坑；`reports/`：报告；`archive/`：归档。

---

## 边界 / 上游 / 溯源（吸收自 armlinux-gaming，2026-12-22）

通用 ARM Linux 游戏运行路线仓：**Limbus/AppSealing 反作弊研究** + **Steam/Proton 与 x86 兼容层路线**。
测试机为 Y700 平板，但设备 profile、内核/显示链补丁与真机镜像证据留设备主仓（来源用 `git log -3 -- gaming/MIGRATION.md` 复核）。

## 边界

- **Limbus 反作弊（AppSealing）**
  - `patches-userland/limbus-rootcap-*`：设备侧捕获套件（ftrace kprobe/uprobe + 内存 dump + .sealing_reports 只读）
  - `patches-userland/droidloom-appsealing-*`、`patches-userland/droidloom-single-key-*`：身份/props 面实验（含 RETIRED）
  - `scripts/limbus*`、`scripts/limbus-rootcap/*`：主机侧套件与 selftest fixtures
  - `reports/limbus-*`、`reports/artifacts/limbus-*`：历史报告与证据（按路径前缀自设备主仓迁移）
- **Steam / Proton / x86（G3）**
  - `reports/g3-*`、`reports/artifacts/g3-*`、`scripts/win-x86*`、`scripts/fetch-x86-assets.sh`、`env-pass/scripts/gaming-mode.sh`、`archive/topics/WIN-X86-*`
  - `scripts/steam/`（bootstrap/旧 weston 启动器 + `steam-xwayland-launch.sh` standalone Xwayland 启动器 + `osk-toggle.sh` OSK 开关）、`desktop/`、`assets/`、`docs/`、`evidence/tablet-20261218/`（2026-12-17/18 平板侧实测落地件与日志）
  - `reference/upstream-armadaos-freedom/steam-bootstrap-BASE.env`（Steam bootstrap pin 参考）
  - `docs/plans/`：lane-g3-x86、lane-limbus-appsealing 计划快照
- **不收**：内核/DT/显示链补丁（留设备主仓）、droidloom 运行时主体（`xqh/armlinux-droidloom`）、Waydroid 冷备（`xqh/armlinux-waydroid`）、设备镜像/APK/大体积下载件（tar.xz/Steam 树不入库）。

## 关联仓

- `xqh/limbus-auto`：Linux + GNOME Wayland 上 Steam/Proton Limbus 自动化（独立仓，不 vendor 进来）。
- `xqh/armlinux-droidloom`：Limbus 文件在迁移时曾按 path-glob 进该仓；**本仓为新家**，那边保留历史副本不重写历史。
- `xqh/armlinux-phosh`：phoc/phosh/stevia 显示栈与 OSK 修复面。

## 迁移来源

迁移来源见 `git log -3 -- gaming/MIGRATION.md`：主体来自设备主仓 @ `05b145253f7a2d29ca3c67936ef5e9cd1417f770`（192 文件 / 44 commits，`git filter-repo` 保留历史），另附 2026-12-18 平板侧 Steam/Proton 落地件。
远端：https://git.ustc.edu.cn/xqh/armlinux-gaming （public）；发展轨迹用 `git log --oneline -- gaming/TRAJECTORY.md` 复核。

## 红线

- 通用代码不写产品/机型特例（产品/机型标识，模式见 `tools/redline-check.py`）；历史 evidence、设备侧安装名/夹具走 `tools/redline-allowlist.tsv` ratchet，只减不增：`python3 tools/redline-check.py`。

## 文档时效

- `python3 tools/trajectory-check.py` 检查 `TRAJECTORY.md` 无时效字段且 kb 有有效 doc-ttl 条目；`--selftest` 用坏样本阴性自测（必红）。
