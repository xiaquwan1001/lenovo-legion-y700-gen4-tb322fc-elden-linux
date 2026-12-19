# PLAN: lane-power-thermal — 2026-12-08

> 判类 = **B（工程面）**。来源 = `reports/paradigm-migration-inventory-20261208.md` §1 行 `D11`。
> 本文件只登记该 B 项的剩余工程动作；本次迁移轮不动 `TASKS/` 下任何文件（指针行由 Lane E 统一处理）。

## 1. 现状一句话

热/功耗受控基线已采（空载 cpuss 39.9–40.3 °C / 重度交互窗 54–59 °C、无限流、无失控进程）；
`s2idle` 首闭环通过（`suspend_stats success=4/fail=0`，驻留 ≈8 min，唤醒源 `pmic_pwrkey`）；
GPU `min_freq` 525→160 MHz 的 A/B **无收益**（+288.0 vs +289.3 mA，差 0.45% 在噪声内）⇒ 抓手 = **灭屏/面板断电** + s2idle 日常化。

## 2. 开放项清单

- ① s2idle 5 min 驻留验收（日常化「电源键短按 = 挂起」）。源：`TASKS/dim/D11.md` L7「先做 3 条零内核风险项①」。
- ② GPU `min_freq` 525→160：**已判无收益 ⇒ 不动日常 tuner**，只留档（不要重复试）。源：同 L7「★2026-11-25 21:05 上机 A/B」。
- ③ 屏灭态 + `cam-mode.sh off` 日常 + `wifi-scan-refresh` 150→170 s + Waydroid 不用即停。源：同 L7「先做 3 条…③」。
- ④ 结构性缺口（2026-12-02 新）：容器内 Android 报
  `Could not find android.hardware.thermal.IThermal/default in the VINTF manifest` ⇒ **Android 侧不知道板温、不会自我降载**
  （候选立项，与 Waydroid/droidloom 线交叉；源：`TASKS/dim/D11.md`「★2026-12-02 发热复查」节）。
- ⑤ EAS：`sm8750.dtsi` 无 `capacity-dmips-mhz` ⇒ `sched_energy_aware` 不可用；上机 A/B 已证**属性确实能打开 EAS**（八核 884/1024），
  **性能/功耗收益未测**（下一步 = 同一对镜像跑性能与空载电流/温度 A/B，背光与充电状态固定）。源：同文件「★2026-12-02 EAS 上机 A/B 结论」节。
  该件上游化（`patches/upstream/sm8750-eas-capacity-20261202/` 未投）属 A 面，不在本 lane（报告未列，留原位）。

## 3. 判据

- 上机窗顺序（源：`archive/20261219-reports-old/power-on-demand-20261125.md`）：先跑其 §1.0 只读普查（`/tmp/pm-census.txt`）与阶段 1.0/1.1，
  再用 `.pi/plans/2026-11-25-device-power-management.md` §3 序列。
- 驻留时长只认 dmesg `PM: suspend entry/exit` 单调时钟差；`suspend_stats/*_hw_sleep` 恒 0（x86 PMC 专用）**不可当驻留时长**。
- 功耗差分口径：屏亮 199.5 ± 24.7 mA ↔ 屏灭 1050.5 ± 19.1 mA（4.41/4.44 V）⇒ Δ ≈ 851 mA ≈ 3.76 W；插线时只得差分，绝对值需拔线（需批准）。
- 测温口径：55 zone 全 `step_wise`，4 个 cooling_device `cur_state` 全 0、`scaling_max_freq` 未降、dmesg 命中 0 ⇒ 「无限流」判据；
  `CONFIG_THERMAL_STATISTICS=n` ⇒ `cooling_device*/stats` 不可用（替代判据见 `archive/20261219-reports-old/power-thermal-audit-20261202.md`）。
- 空载频率判据：`time_in_state` 60 s 差分（瞬时 `scaling_cur_freq` 恒显 2227200 是采样自扰，不得用来判空载）。

## 4. 指针

- 源：`TASKS/dim/D11.md`（L7 + ★2026-12-02 发热复查 / 电源体检 / EAS A/B 三节）。
- 报告：`archive/20261219-reports-old/thermal-baseline-20261125.md`、`archive/20261219-reports-old/suspend-s2idle-20261125.md`、`archive/20261219-reports-old/gpu-minfreq-ab-20261125.md`、
  `archive/20261219-reports-old/power-on-demand-20261125.md`、`archive/20261219-reports-old/device-thermal-check-20261202.md`、`archive/20261219-reports-old/power-thermal-audit-20261202.md`、
  `archive/20261219-reports-old/eas-capacity-ab-20261202.md`；计划件 `.pi/plans/2026-11-25-device-power-management.md`。
- 迁移盘点：`reports/paradigm-migration-inventory-20261208.md` §1（D11 行）。
- 明确不做（源文件口径）：`deep` 睡眠、强制 OSI、`powersave`、USB autosuspend、UFS/interconnect 手调、本轮去 `clk_ignore_unused`。
