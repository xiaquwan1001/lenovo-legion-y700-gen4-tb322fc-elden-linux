# gaming/ — x86 模拟 / Steam / Limbus（按两条路线分小节）

> 2026-12-26 主题内细分：`limbus/`（Limbus 游戏存活 / AppSealing rootcap 捕获）与 `steam-x86/`（G3 Steam/Proton/x86）。
> 归档 `archive/`、主题根通用脚本 `scripts/` 留主题根。不新增顶层、不动上游形状。

## 目录

- `limbus/`：**Limbus 游戏存活（ARM Linux 上启动；AppSealing rootcap 捕获与本机 root 路径）**
  - `patches/limbus-rootcap-*/`：设备侧捕获套件（ftrace kprobe/uprobe + 内存 dump + `.sealing_reports` 只读）
  - `scripts/limbus-rootcap/`、`scripts/limbus-localversion-ab-arm.sh`：主机侧套件/selftest 夹具/身份 A/B 脚本
  - `reports/limbus-*`、`reports/route-plan-20261220-limbus-zuxos-prep.md`、`reports/artifacts/{limbus-*,r108,r109,r116,r121,r127,droidloom-deploy-20261126}/`
  - `docs/plans/lane-limbus-appsealing-PLAN.md`
- `steam-x86/`：**G3 原生 ARM64 Steam / Proton / x86 兼容层**
  - `scripts/steam/`（bootstrap/旧 weston 启动器 + `steam-xwayland-launch.sh` standalone Xwayland 启动器 + `osk-toggle.sh` OSK 开关）、`scripts/{win-x86-*,denial-x86-*,fetch-x86-assets.sh}`
  - `desktop/`、`assets/`、`docs/STEAM-PROTON.md`、`docs/plans/lane-g3-x86-PLAN.md`
  - `evidence/tablet-20261218/`、`reference/upstream-armadaos-freedom/`、`reports/artifacts/{g3-steam-20261028,m3v5-*,wl2868c-v4-20261031}/`
- `scripts/`（主题根通用件）：`build-ffrumble.sh` / `ffrumble.c`（触觉 EV_FF 客户端；被 `distro/packaging/elden-userland/`、`phosh/scripts/deploy-desktop-shell.sh` 引用）、`hk-save-decrypt.py`。
- `archive/`：历史归档（旧轮次/旧报告/旧计划），默认不检索。
- 已迁出：Limbus 风控/Play Integrity/AppSealing 身份面 → `integrity/`；误置的内核构建踩坑（#57/#911）→ `kernel/build/pitfalls/sessions/`。

---

## 边界 / 上游 / 溯源（吸收自 armlinux-gaming，2026-12-22）

通用 ARM Linux 游戏运行路线仓：**Limbus 游戏存活（在 ARM Linux 上启动，AppSealing 探测面取证）** + **Steam/Proton 与 x86 兼容层路线**。
测试机为 Y700 平板，但设备 profile、内核/显示链补丁与真机镜像证据留设备主仓（来源用 `git log -3 -- gaming/MIGRATION.md` 复核）。

## 边界

- **Limbus 游戏存活（ARM Linux 上启动 + AppSealing 探测面）**
  - `limbus/patches/limbus-rootcap-*`：设备侧捕获套件（ftrace kprobe/uprobe + 内存 dump + `.sealing_reports` 只读）
  - `limbus/scripts/limbus-rootcap/*`、`limbus/scripts/limbus-localversion-ab-arm.sh`：主机侧套件与 selftest fixtures
  - `limbus/reports/limbus-*`、`limbus/reports/artifacts/limbus-*`：报告与证据
  - AppSealing 身份/props 面实验已在 `integrity/`（`droidloom-appsealing-identity-*` 等）
- **Steam / Proton / x86（G3）**
  - `steam-x86/scripts/{win-x86*,fetch-x86-assets.sh,denial-x86*}`、`steam-x86/scripts/steam/`、`steam-x86/desktop/`、`steam-x86/assets/`、`steam-x86/docs/`、`steam-x86/evidence/tablet-20261218/`
  - `steam-x86/reference/upstream-armadaos-freedom/steam-bootstrap-BASE.env`（Steam bootstrap pin 参考）
  - `steam-x86/docs/plans/lane-g3-x86-PLAN.md`、`limbus/docs/plans/lane-limbus-appsealing-PLAN.md`
  - 历史归档仍在 `archive/`（如 `archive/topics/WIN-X86-*`）
- **不收**：内核/DT/显示链补丁（留设备主仓）、droidloom 运行时主体（`xqh/armlinux-droidloom`）、Waydroid 冷备（`xqh/armlinux-waydroid`）、设备镜像/APK/大体积下载件（tar.xz/Steam 树不入库）。

## 关联仓

- `xqh/limbus-auto`：Linux + GNOME Wayland 上 Steam/Proton Limbus 自动化（独立仓，不 vendor 进来）。
- `xqh/armlinux-droidloom`：Limbus 文件在迁移时曾按 path-glob 进该仓；**本仓为新家**，那边保留历史副本不重写历史。
- `xqh/armlinux-phosh`：phoc/phosh/stevia 显示栈与 OSK 修复面。

## 迁移来源

迁移来源见 `git log -3 -- gaming/MIGRATION.md`：主体来自设备主仓 @ `05b145253f7a2d29ca3c67936ef5e9cd1417f770`（192 文件 / 44 commits，`git filter-repo` 保留历史），另附 2026-12-18 平板侧 Steam/Proton 落地件。
远端：https://git.ustc.edu.cn/xqh/armlinux-gaming （public）；发展轨迹用 `git log --oneline -- gaming/TRAJECTORY.md` 复核。

## 红线

- 通用代码不写产品/机型特例（elden/TB322FC/Lenovo）。

## 收尾屏态终态口径（2026-12-27 增补）

- 根因：2026-12-26 夜夹具收尾后 Linux 显示器留在亮屏过夜 ⇒ 掉电 boot-loop。
- Steam/Win-x86 设备侧夹具：`steam-x86/scripts/denial-x86-steam.sh`（Steam 退出后）、
  `denial-x86-install.sh`（安装/引导后）调 `device/scripts/fixture-screen-teardown.sh --out <OUT>`
  熄屏并读回 `drm_dpms=Off`；设备侧 `win-x86-run.sh` 的 cleanup trap 内联 ScreenSaver.SetActive(true)
  + dpms/bl_power 读回（输出 `screen_teardown=PASS|FAIL`）。
- `limbus-rootcap/device-{ftrace-rootcap,mem-dump}.sh`：Android a 槽 rootcap 探针（无 Linux 面板、不 launch app）
  → 显式 `screen_teardown=N/A` + 原因；宿主 limbus 夹具统一收尾。
- `fetch-x86-assets.sh`（主机下载）、`win-x86-rootfs.sh`（主机 rootfs 构建/部署）→ host-only N/A + 原因。
- 状态：syntax/离线 selftest 绿（limbus 两份 20/20）；真机重跑**未上机**。
