# 2026-12-18-denial-restore —— Denial Mobile 能力补回（传感器/IME/Vulkan/droidloom/x86-Steam）

**最后核实**：2026-12-18 23:5x CST｜**状态**：done（2026-12-18 收尾）｜**门**：无 per-plan gate.sh（收尾判据落 `scripts/check-doctor.sh` + 本文件验收读数）

## 目标

Denial Mobile（Debian trixie + vk212，`root@192.168.7.1`）对比 Phosh 能力基线缺失项：传感器/自动旋转、中文输入法链路、Vulkan（尝试修）、droidloom 补装、x86/Steam 通道。

## 写面（`expected-paths`，文件互斥）

- `archive/20261219-denial-line/denial-sensors-20261218.md`（agent 已收尾/复核）
- `archive/20261219-denial-line/denial-ime-20261218.md`（fcitx5+Rime 打通，`scripts/denial-ime-harden.sh`）
- `archive/20261219-denial-line/denial-droidloom-20261218.md`（droidloom 67 补装，`scripts/denial-droidloom-*.sh`）
- `archive/20261219-denial-line/denial-vulkan-20261218.md`（前序取证）
- `archive/20261219-denial-line/denial-vulkan-fix-20261218.md`（Turnip lazy-memory 根治，补丁 `patches/userland/mesa-turnip-lazy-memory-report-20261218/`）
- `archive/20261219-denial-line/denial-x86-20261218.md`（box64 + Steam ARM64 到登录界面，`scripts/denial-x86-*.sh`）

## 硬约束（执行记录）

- 设备 = 单一串行资源：所有上机命令持 `scripts/device-lock.sh`，`timeout -k` 套壳。
- 外发（issue/PR/邮件）走 `upstream-gate check` 出 receipt（全局规则 42）。
- 物理动作（按键/插拔/断电）由用户做。

## 验收读数（2026-12-18 23:5x 实测）

| 项 | 读数 | 证据 |
|---|---|---|
| Vulkan 修复上机 | `greetd` active、`greetd NRestarts=0`、journal 含 `Using the Impeller rendering backend (Vulkan)`、`vulkan_frames=100 gles_frames=0`、`grim` 3,499,177 B | `archive/20261219-denial-line/denial-vulkan-fix-20261218.md`、`out/denial-vulkan-fix-20261218/` |
| `session.conf` | `DENIAL_NO_VULKAN` 已移除（含 `DENIAL_SHELL_PROFILE=mobile` 等） | 设备 `/etc/denial/session.conf` |
| 传感器 | `HasAccelerometer/HasAmbientLight/HasProximity` 全 `b true` | `ssh root@192.168.7.1` busctl、`out/denial-sensors-20261218/` |
| 中文输入法 | 用户 fcitx5 服务配置 active；profile `DefaultIM=rime`；`nihao`→`你好`（`e4 bd a0 e5 a5 bd 0a`） | `archive/20261219-denial-line/denial-ime-20261218.md`、`out/denial-ime-20261218/` |
| droidloom | `droidloomctl status` = `cell u1001 ... Android is ready`；`adb devices` → `10.177.0.2:5555 device`；`droidloomd` active | `archive/20261219-denial-line/denial-droidloom-20261218.md`、`out/denial-droidloom-20261218/` |
| x86/Steam | box64 `0.3.4+dfsg-1`；Steam 到 `SetLoginState: WaitingForCredentials - OK`（登录=人工门） | `archive/20261219-denial-line/denial-x86-20261218.md`、`out/denial-x86-20261218/` |
| 设备 failed units | `systemctl --failed` 空 | ssh 只读复核 |
| 固件台账 | 自定义 tplg `c6fffdbc…` / haptic `7f81d4b1…` / vpu `9f6352d5…` 已恢复到 Denial root；删去已不存在的重复 `updates/novatek…` 行 | `versions/firmware-manifest.tsv`、`scripts/firmware-audit.sh --check` |
| 主机门禁 | `scripts/check-doctor.sh` FAIL=0（收尾轮复跑） | 本轮实测 |

## 人工门（不自行重试）

- Steam 账号登录（username/password/Steam Guard）；x86 Windows 游戏还需 Proton/Wine。
- OSK 触摸逐键中文验收（当前实测为 uinput 真键盘；架构上 OSK 走 deniald fcitx 路径）。
- 自动旋转端到端（需关闭 `rotationLock` / 物理旋转确认；steinerd 未装）。
- 设备物理唤醒（`idleSuspendEnabled=true`，10 min 挂起后 SSH 掉线正常，短按电源唤醒）。

## 遗留/后续

- Vulkan 上游回帖（`denialwm/denial#392`）备料完成，发帖前须 `upstream-gate check` 出 receipt；Mesa `mesa-26.1` backport 先查是否已合入。
- Mesa 自定义 `.so` 目前直接覆盖 dpkg-owned 文件（apt-mark hold 6 包）；建议按 PITFALLS #654 改 `dpkg-divert` + `versions/local-bins.tsv` 登记。
- 设备固件恢复后需下次重启/重新绑定驱动验证（本轮只恢复文件与台账一致）。
