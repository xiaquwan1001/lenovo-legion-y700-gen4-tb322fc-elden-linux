# armlinux-gaming — TRAJECTORY（方向 / 判据 / 未决）

> 本文只保留方向决策、判据与未决；提交/文件/报告计数与阶段流水不入本文，统一用 `git log` / `git ls-files` 现场生成。
> 旧版流水可从 git 历史复核：`git log -p -- TRAJECTORY.md`。

## 1. 方向与边界

- 两条 ARM Linux 游戏路线：Limbus 游戏存活（在 ARM Linux 上启动；AppSealing rootcap 取证与路线裁决）与 Steam/Proton/x86 兼容层路线。
- 不收内核/DT/显示链补丁（留设备主仓）、droidloom 运行时主体、Waydroid 冷备、设备镜像/APK/大体积下载件。
- 设备 profile 与真机镜像证据留源仓（溯源与边界用 `git log -3 -- gaming/MIGRATION.md gaming/README.md` 复核）。

## 2. 关键决策与路线

1. **Limbus 安卓路线由“过检测”转为“放弃 droidloom 过关”**：免重编路线 = 0；推荐走 Steam/Proton 版或原厂 Android。
2. **AppSealing 判因修正**：从「模拟器检测」→「`Root_Detection=1` / ErrCode 20059」；属性、mounts、SELinux、syscall、maps 等可读面逐条阴性。
3. **G3 拆分 G3-A / G3-B**：原生 ARM64 Steam 与 x86 兼容层（box64 主线，FEX 仅对照）不再绑定。
4. **Steam 运行从 nested weston 转向 standalone Xwayland**：旧的 nested weston 启动器降为历史参考（OSK 隔离与旋转崩溃限制留档）。
5. **取证优先于“曾到过”口径**：截图判据未闭环就写未闭环；静态命中 ≠ 判据。
6. **redline 治理**：通用代码不写产品/机型特例；历史 `reports/`、`evidence/` 与设备侧安装名/夹具保持原样。

## 3. 判据与红线

- 路线结论以可复现证据落盘（`reports/`、`evidence/`、`scripts/`），每次判词注明证据来源与未闭环项。
- 通用代码/文档不写产品/机型特例。

## 4. 未决与后续

- **Limbus 游戏存活 / AppSealing**：droidloom cell 上仍会被杀（结构性门槛）；a 槽原厂 ZUXOS + KernelSU 已于 2026-12-25 上机（两轮：1.118.0 无资源未登录、1.122.0+完整数据已登录），R0–R2 通过、R3 部分通过（需手工 enable 事件）、R4 快照通过但全量 dump 超 256 MiB cap 改定向 dump；ftrace 已抓到 root 扫描两轮（+5.5 s / +10.4 s，magisk/su 路径 `faccess`）。**未解**：`.sealing_reports` ErrCode 70036 在 1.122 轮消失且无 `.hkr`；R5a–R5f 单变量注入与 R6 droidloom 环境修逐项待人工裁决；GPT canonical 口径待裁。证据：`limbus/reports/limbus-rootcap-{run,complete}-20261225.md`、`limbus/reports/limbus-rootcap-route-20261225.md` §10。
- **Steam/Proton**：平板侧原生 ARM64 Steam 起到登录界面（日志级）；Proton-CachyOS 已下载并注册为兼容工具；standalone Xwayland 绕行已验证存活；**真登录/2FA、下载游戏、Proton 启动游戏均未做**。
- **x86 层（box64/wine/FEX）**：host 侧已重建并过探针/退出码/Dynarec 判据（`gaming/steam-x86/reports/x86-host-rebuild-20261228.md`；真机 chroot 上机、动态 ELF/PE、Wine/Hangover 与 FEX 均未部署/未证实）。
- **路线报告（2026-12-20 门序 G0–G10）**：G1–G7 已由 12-25 两轮上机覆盖（原厂 capex 坏件已按真实 LP extents 写回、`sys.boot_completed=1` 已取得、KSU root uid=0）；门序文档本身保留为历史口径，非现行执行单。现行执行单 = `limbus/reports/limbus-rootcap-route-20261225.md`。
- 短期把启动器改为 standalone Xwayland + OSK 弹出入口；正式修复 = 在补齐 xcb 依赖的构建环境用 `-Dxwayland=enabled` 重建 phoc（显示链在设备主仓 / `armlinux-phosh` 处理）。

## 5. 时间线入口与证据指针

- `git log --reverse --date=short --pretty='%h %ad %s'`；`git log --reverse --stat`。
- **Limbus 报告**：`limbus/reports/limbus-*`、`limbus/reports/limbus-rootcap-*`、`limbus/reports/artifacts/limbus-*`。
- **Limbus 件**：`limbus/patches/limbus-rootcap-*`、`limbus/scripts/limbus-rootcap/`、`limbus/scripts/limbus-localversion-ab-arm.sh`（身份/AppSealing 实验已迁 `integrity/`）。
- **Steam/G3 报告与件**：`steam-x86/reports/artifacts/g3-*`、`archive/topics/WIN-X86-*`、`steam-x86/docs/`、`steam-x86/scripts/steam/`、`steam-x86/desktop/`、`steam-x86/assets/`、`steam-x86/evidence/tablet-20261218/`、`steam-x86/scripts/win-x86-*.sh`。
- **治理**：`README`、`MIGRATION`；计划快照 `limbus/docs/plans/` `steam-x86/docs/plans/`。
