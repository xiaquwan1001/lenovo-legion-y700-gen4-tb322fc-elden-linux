---
status: active
verified_at: 2026-12-22
review_after: 2027-03-22
source_commit: 98882608bc3da77ad19458273680a2c0f744b46a
---
# armlinux-gaming — TRAJECTORY（方向 / 判据 / 未决）

> 本文只保留方向决策、判据与未决；提交/文件/报告计数与阶段流水不入本文，统一用 `git log` / `git ls-files` 现场生成。
> 旧版流水可从 git 历史复核：`git log -p -- TRAJECTORY.md`。

## 1. 方向与边界

- 两条 ARM Linux 游戏路线：Limbus/AppSealing 反作弊研究（rootcap 取证与路线裁决）与 Steam/Proton/x86 兼容层路线。
- 不收内核/DT/显示链补丁（留设备主仓）、droidloom 运行时主体、Waydroid 冷备、设备镜像/APK/大体积下载件。
- 设备 profile 与真机镜像证据留源仓（见 `MIGRATION.md` 与 `README.md` 边界节）。

## 2. 关键决策与路线

1. **Limbus 安卓路线由“过检测”转为“放弃 droidloom 过关”**：免重编路线 = 0；推荐走 Steam/Proton 版或原厂 Android。
2. **AppSealing 判因修正**：从「模拟器检测」→「`Root_Detection=1` / ErrCode 20059」；属性、mounts、SELinux、syscall、maps 等可读面逐条阴性。
3. **G3 拆分 G3-A / G3-B**：原生 ARM64 Steam 与 x86 兼容层（box64 主线，FEX 仅对照）不再绑定。
4. **Steam 运行从 nested weston 转向 standalone Xwayland**：旧的 nested weston 启动器降为历史参考（OSK 隔离与旋转崩溃限制留档）。
5. **取证优先于“曾到过”口径**：截图判据未闭环就写未闭环；静态命中 ≠ 判据。
6. **redline 治理**：通用代码不写产品/机型特例；历史 `reports/`、`evidence/` 与设备侧安装名/夹具走 allowlist，ratchet 只减不增。

## 3. 判据与红线

- 路线结论以可复现证据落盘（`reports/`、`evidence/`、`scripts/`），每次判词注明证据来源与未闭环项。
- 红线检查：`python3 tools/redline-check.py` 必须 rc=0（基线见 `tools/redline-allowlist.tsv`，只减不增）。
- 轨迹时效：`python3 tools/trajectory-check.py`（front-matter 必填/active 过期），`--selftest` 阴性样本必红。

## 4. 未决与后续

- **Limbus/AppSealing**：droidloom cell 上仍会被杀（结构性门槛）；主机侧 rootcap 套件自检全绿、待 a 槽 root 安卓目标上线后执行 R1–R4 与 U3/U4/U5 采样（需 device-lock 与回滚）。
- **Steam/Proton**：平板侧原生 ARM64 Steam 起到登录界面（日志级）；Proton-CachyOS 已下载并注册为兼容工具；standalone Xwayland 绕行已验证存活；**真登录/2FA、下载游戏、Proton 启动游戏均未做**。
- **x86 层（box64/wine/FEX）**：历史 PoC 环境已不存在；r91 选型已出，未重建。
- 短期把启动器改为 standalone Xwayland + OSK 弹出入口；正式修复 = 在补齐 xcb 依赖的构建环境用 `-Dxwayland=enabled` 重建 phoc（显示链在设备主仓 / `armlinux-phosh` 处理）。
- 红线 ratchet：继续清理非白名单命中，逐步收紧 `tools/redline-allowlist.tsv`。

## 5. 时间线入口与证据指针

- `git log --reverse --date=short --pretty='%h %ad %s'`；`git log --reverse --stat`。
- **Limbus 报告**：`reports/limbus-*`、`reports/limbus-rootcap-*`、`reports/limbus-intel-r96-*.md`、`reports/artifacts/limbus-*`。
- **Limbus 件**：`patches-userland/limbus-rootcap-*`、`patches-userland/droidloom-*`、`scripts/limbus-rootcap/`、`scripts/limbus-*`。
- **Steam/G3 报告与件**：`reports/g3-*`、`archive/topics/WIN-X86-*.md`、`docs/STEAM-PROTON.md`、`scripts/steam/`、`desktop/`、`assets/`、`evidence/tablet-20261218/`、`scripts/win-x86-*.sh`、`env-pass/scripts/gaming-mode.sh`。
- **治理**：`README.md`、`MIGRATION.md`、`docs/plans/`、`tools/redline-check.py`、`tools/redline-allowlist.tsv`；检查入口 `python3 tools/redline-check.py`、`python3 tools/trajectory-check.py`（`--selftest`）。
