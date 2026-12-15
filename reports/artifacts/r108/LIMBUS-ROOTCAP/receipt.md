# r108 LIMBUS-ROOTCAP 回执（lane C · 2026-12-15）

## 1. 结论（PASS / FAIL / 未证实）

**PASS（主机侧方案设计 + 环境前置核查完成；未做任何设备动作）。** 本 lane 交付：① 可行「带 root 安卓环境」清点（**2026-12-15 用户 H56 裁定后已改写**：不存在单独 U1 物理机可接，设备等价不按 SN 区分；当前在役本机 = `HA2EXB0E`，Linux b 槽、a 槽 stock 259 未 root；带 root 安卓环境只能来自本机 a 槽 + `out/android-root-20261119/` KSU 套件，从未上机、切槽需 device-lock 与回滚；droidloom cell 无 su 不可用；vivo/P40 禁写）；② 7 种捕获方法对比（主力 = ftrace kprobe/uprobe + 非 ptrace 内存 dump + `.sealing_reports` 全枚举，hook/ptrace 自曝不作主手段）；③ 核心问题闭环方案（干净 stock 阴性对照 + 单变量注入 droidloom 痕迹；判定在 +47–132 ms 而命门在 +3.1–3.9 s 看门狗，窗口充足；修补三档中只有**环境修**在项目边界内，**镜像修**超 2026-11-28 裁决，**APK/载荷修**越界不做）；④ 实验矩阵 R0–R8（其中 R0 本轮已做，R1/R3/R4/R7 只读/零写优先）。**未证实**：本机 a 槽 root 目标上 limbus 是否可过（无记录，且外证一手 NeoZygisk #110 说同游戏 KernelSU 被检出）；2.35.1.0 是否有明文详细报告；eBPF/BTF 与 stock bionic 偏移未现查。
**未取证边界**：本轮**零设备动作**（未 ssh/adb/fastboot/qdl/launch/重启）；未改镜像/TASKS/versions/patches；未 git commit。

## 2. 产物路径

- 主报告：`reports/limbus-rootcap-plan-20261215.md`
- 台账/矩阵：`out/limbus-rootcap/{env-inventory.tsv, methods-matrix.tsv, experiment-matrix.tsv, external-evidence.md, README.md}`
- 主机只读日志：`reports/artifacts/limbus-rootcap/host-checks.log`
- 回执：`reports/artifacts/r108/LIMBUS-ROOTCAP/receipt.md`

## 3. 关键数字

- `out/android-root-20261119` 自建件 `sha256sum -c SHA256SUMS` = **8/8 OK**（`init_boot_ksu.img` 8 388 608 B `e30ce75d…`；`vbmeta_a_root.img` 65 536 B `5d93ba43…`；revert 3 件；从未上机）。
- 环境（已按 2026-12-15 用户 H56 裁定改写）：本机 = `HA2EXB0E`，当前在 Linux b 槽；a 槽 stock 259 **未 root**（root 套件在主机、从未上机）；不存在单独 U1 物理机可接；13:1x adb 只列 vivo `10AF5J0FHQ0039G` + P40 `MDX5T20730009849`，均禁写；droidloom cell 无 su（`compat/no-su → /system/xbin`）。
- 方法数 = **7**（M1 kprobe / M2 uprobe / M3 eBPF / M4 process_vm_readv·/proc/pid/mem / M5 LD_PRELOAD·Zygisk·Frida / M6 ptrace·seccomp / M7 /proc·.sealing_reports 全枚举）；实验项 = **R0–R8（9 条）**，R0 已做，R1/R3/R4/R7 只读/零写优先。
- 判定时间线：`hackingDetectedTimeFromLaunch` **47–132 ms**，SIGALRM 杀在 **~+3.13…3.9 s**，完整 `.hkr` 落盘延迟 ~60 s ⇒ 内存 dump 窗口 **+0.2…+2.8 s**（non-ptrace，不置 TracerPid）。
- 外证一手：`ARandomPerson7/Appsealing-Reversal` 1 份 README 全文（针对 2.32/2.33，我们 2.35.1.0 ⇒ 版本漂移，情报≠判据）；`NeoZygisk #110` 重抓（Magisk enforce denylist 可过 / KernelSU 被检出 / app_zygote 根因是报告者猜测）。
- 需人项（已改）= **无 USB 接线人项**（H56 作废）；本机 a 槽切槽/刷写物理动作（需父/用户批准）+ R6 动 droidloom 需父会话批准。

## 4. 复现命令

```bash
cd /home/xuqianhui/y700-elden
# R0 主机只读复核（已跑，读数在 reports/artifacts/limbus-rootcap/host-checks.log）
( cd out/android-root-20261119 && sha256sum -c SHA256SUMS )
cat out/limbus-rootcap/env-inventory.tsv out/limbus-rootcap/methods-matrix.tsv out/limbus-rootcap/experiment-matrix.tsv
ls -l reports/limbus-rootcap-plan-20261215.md out/limbus-rootcap reports/artifacts/limbus-rootcap
# 下一步（需父会话派发 + 本机 a 槽切槽/刷写 root 套件 + device-lock；无 USB 接线人项）：
#   ssh/ adb 只读：R1 -> R2（基线）-> R4（报告全枚举+内存 dump）-> R3（ftrace kprobe/uprobe）-> R5a-d
```
