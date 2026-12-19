# PLAN: lane-device-daily — 2026-12-08

> 判类 = **B（工程面）**。来源 = `reports/paradigm-migration-inventory-20261208.md` §1 行 `D1`。
> 本文件只登记该 B 项的剩余工程动作；本次迁移轮不动 `TASKS/` 下任何文件（指针行由 Lane E 统一处理）。

## 1. 现状一句话

✅ 已日用：`vk189` 在机 · `/`=`sda17` 190 G · 桌面/音频/触觉/T9 采样器全 ok · `deploy-desktop-shell.sh --check` MISS=0 ·
相机基线复核通过（前 27.52 / 后 27.58 fps、distinct 892/681，`archive/20261219-reports-old/cam-vk189-baseline-20261124.md`）。

## 2. 开放项清单

- ① 关机末屏「一大串蓝色输出」已归因（`plymouthd --mode=reboot` 把 `/dev/kmsg` 环约 1100 行 cyan 属性重放到 tty0，
  噪声源 = `reboot.target.wants/plymouth-reboot.service`）；**修法未实施** = `systemctl mask plymouth-reboot plymouth-halt plymouth-poweroff`。
  源：`TASKS/dim/D1.md` L7 开放项①；全账 `archive/20261219-reports-old/shutdown-console-spam-20261125.md`。
- ② `hexagonrpcd` 保持 mask，直到串口/ramoops 取证通道建好（长期解 = 构建器不装）。源：同 L7 开放项②。
- ③ `sync; systemctl reboot bootloader` 可用（`PITFALLS #712`）；`reboot edl` 仍未实测。源：同 L7 开放项③。
- ④ 时间基线 RTC 断电归零（Q28 dossier T1）。源：同 L7 开放项④。
- ⑤ 重建根丢非包资产的老账仍在：`~/.local` 属主是 root（`PITFALLS #713` 连带项）、`v4l-utils` 一类工具已补但账未清。源：同 L7 开放项⑤。
- ⑥ 并入项（报告 §2 的 D 类行残余）：`T77` 两份重复 `.desktop`（源 `TASKS/next/T77.md` 标题行）；
  `T101` shutdown 与 droidloom 收尾互锁（源 `TASKS/next/T101.md` 标题行）。二者原文均指向本 lane。
- ⑧ plymouth mask 修法（归因已完成，2026-12-08 用户裁决归入本 lane 脚本执行；源指针 = `TASKS/dim/D1.md` 开放项①）。
- ⑦ 板子 `apt upgrade` 可行性裁决 = 可行·2 条件，三档方案 + 六类交叉风险见 `archive/20261219-reports-old/apt-upgrade-feasibility-20261129.md`（源 `TASKS/dim/D1.md`「追加指针」节）。

## 3. 判据

- 日常门：`bash scripts/deploy-desktop-shell.sh --check` → **MISS=0**（现态已 MISS=0，任何新增 MISS 即回归）。
- ① 的判据（源文件原文）：关机末屏不再出现无前缀 cyan 行且出现 plymouth 蓝色 logo。
- ⑥ 的判据：`T77` 侧为桌面菜单不再出现同名条目；`T101` 侧为 shutdown 与 droidloom 收尾不再互锁（源文件末节口径）。
- 相机基线复核口径：`archive/20261219-reports-old/cam-vk189-baseline-20261124.md`（fps / distinct 两组数）。

## 4. 指针

- 源：`TASKS/dim/D1.md`（L7 开放项①–⑤ + 追加指针节）；并入项 `TASKS/next/T77.md`、`TASKS/next/T101.md`。
- 报告：`archive/20261219-reports-old/daily-linux-deploy-20261122.md`、`archive/20261219-reports-old/cam-vk189-baseline-20261124.md`、`archive/20261219-reports-old/linux-to-fastboot-20261121.md`、
  `archive/20261219-reports-old/shutdown-console-spam-20261125.md`、`archive/20261219-reports-old/apt-upgrade-feasibility-20261129.md`；`DEVICE/README.md` §1.1/§1.6。
- 迁移盘点：`reports/paradigm-migration-inventory-20261208.md` §1（D1 行）、§5-A、§5-B4（plymouth mask 归 C 还是归本 lane：2026-12-08 已裁决归本 lane）。

需人片 → `TASKS/HUMAN.md`（待裁决组）：plymouth mask「未实施、需你拍板」（报告 §1 D1 行 ＋C 片 / §5-B4）。
