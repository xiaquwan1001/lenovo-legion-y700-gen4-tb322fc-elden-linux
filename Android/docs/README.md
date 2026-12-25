# Android 侧文档（摘要）

> **SSOT 声明（先读这段）**：`Android/docs/` 仅是 **Android 侧的摘要与索引**，**不是权威源**，避免与主文档双份漂移。
> 一切设备/分区/槽位/双系统布局的权威口径以下列文件为准，冲突时**以它们为准**：
>
> | 主题 | 权威源（SSOT） |
> |---|---|
> | 设备描述、设备状态、分区契约、GPT 参数、容量策略 | `device/docs/DEVICE/README.md`（§1 设备描述、§1.7 安卓/Linux 共存分区契约、§1.6 可用性与在线判据、§2.5 GPT 参数、§3.3 当前容量决定） |
> | Linux 侧 bringup / 重建 / 切槽与回 Android | `device/docs/RUNBOOK-BRINGUP/README.md` + `device/docs/RUNBOOK-BRINGUP/LINUX-STATE-REPRO.md` |
> | GPT 最小化设计（应用到单 `linux` 分区） | `device/docs/RUNBOOK-BRINGUP/GPT-MINIMAL-DESIGN.md` |
> | 踩坑历史档案（编号 `#NNN` 证据） | `device/pitfalls/sessions/<原文>.md`（索引 `device/pitfalls/PITFALLS-INDEX.md`） |
> | 资源/上游观察 | `device/docs/RESOURCES/README.md`、`device/docs/UPSTREAM-WATCH/README.md` |
> | 现行硬断言/禁止项 | 仓根 `AGENTS.md` |
>
> 本目录只做「Android 侧一页可读」的提炼，**不含新结论**；每条数字都附了上表的指针，需要动手前请回权威源现查/现 dump。

## 本目录文件

| 文件 | 内容 |
|---|---|
| `android-device-layout.md` | 设备/分区/槽位/双系统布局口径：LUN0/LUN4 分区、六个 UFS LUN、a/b 槽与 LUN 绑定、super LP extents、LUN0 18 项 GPT、`userdata`/`linux17` 边界、切槽正确姿势、关键备份路径 |

## Android 主题其它落点（本主题其它子目录）

| 路径 | 内容 |
|---|---|
| `../android-aslot-redeploy-20261225.md` | UEFI+原厂安卓双系统重部署当日两轮总结（a 槽恢复 ZUXOS、super LP extent 根因、debug adb、recovery 双清范围） |
| `../pitfalls/README.md` | 原生 Android 侧踩坑索引表（编号 \| 结论一句话 \| 原文件指针） |
| `../pitfalls/android-native-pitfalls.md` | 按主题归类的判据集（槽位/GPT/ABL、super LP、EDL/fastboot、AVB/debug/属性、取证与观测、关机/时序） |
| `../scripts/` | Android 侧脚本落点（`android-*.py/sh`、`*.sh`，原 `device/scripts/` 的 Android 专用件） |
| `../patches/` `../reports/` `../archive/` `../reference/` | 按 `AGENTS.md` 主题分仓约定（`patches/` 当前无独立补丁件，见其 README；其余见各自 README） |

## 口径提醒（读/写 Android 侧前）

1. **设备现态判据 = `device/scripts/device-ctl who`**（只看 `ssh 192.168.7.1`）；`adb devices` 非空 ≠ 本机在 Android（同总线他人手机不属本项目，**禁写**）。
2. **状态词只用「未解 / 未证实 / 未上机」**；无设备证据不写「已修复/已解决」，间歇性故障单次样本无效。
3. **写入口优先 fastboot**：能用 fastboot 完成的不进 EDL；写前先备份（本机 ABL **无 `fastboot fetch`**，备份走官方包解出 / 设备侧 `dd` / EDL 读回）+ GPT 双表 dump，写后读回校验。
4. **归档 `.img` 禁跑 `fsck.f2fs -l` 等原地改写工具**（会改写镜像）；pending 镜像只读（`debugfs -R` 或 `mount -o ro,loop`）。
5. **禁止在仓根对 `.` 跑 `grep -rn`/`find`**（会扫进 `kernel/cache/`、`device/out/` 巨型树）⇒ 只查定向路径或 `git grep … -- ':!kernel/cache' ':!device/out'`。
