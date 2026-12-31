# Android/ — 原生 Android（ZUXOS / 设备 A/B 槽 / 双系统）主题

> **范围**：设备上的**原生** Android（原厂 ZUXOS、a/b 槽、ABL/GPT、super 动态分区、vbmeta/AVB/KSU、
> recovery、debug adb、EDL/fastboot 写盘）。**不含** Android 容器（`droidloom/`、`waydroid/`）
> 与 ATL（`atl/`）；UEFI 引导归顶层 `uefi/`（本目录只做 Android 侧摘要指针）。
> 主线是 Linux。保留双系统切换与启动诊断；[开机向导不列入验收](reports/zuxos-boot-scope-decision-20261231.md)，不为它重置设备。

## 子目录入口（按 AGENTS 主题分仓约定）

| 路径 | 内容 |
|---|---|
| `android-aslot-redeploy-20261225.md` | **最新主报告**：UEFI+原厂安卓双系统重部署两轮总结（a 槽恢复 ZUXOS、super LP extents 根因、factory reset、开发人员选项崩溃、遗留项） |
| `docs/` | Android 侧一页摘要：`android-device-layout.md`（LUN0/LUN4、18 项 GPT、a/b 槽与 LUN 绑定、super LP、备份路径）。SSOT 见 `docs/README.md` 表，权威源仍是 `device/docs/` |
| `reports/` | 现行证据链（12-15..12-20）与提炼件 `android-native-consolidated-20261225.md`；`reports/README.md` 按文件逐行索引（主题/日期/状态/源路径） |
| `archive/` | 11 月及更早的历史报告（原 `device/archive/20261219-reports-old/` 中 Android 相关件） |
| `pitfalls/` | 原生 Android 侧踩坑索引 `README.md` + 归类判据集 `android-native-pitfalls.md`（58 条；原 `device/pitfalls/sessions/` 仍为权威源） |
| `scripts/` | 从 `device/scripts/` 与 `device/reports/artifacts/` 逐字节复制的 53 个 Android/槽位/GPT/EDL 脚本 + `README.md` 用途/来源/风险索引；**原件仍是唯一改动源** |
| `reference/` | 跨主题边界、备份资产实查索引、工具链指针、`uefi-bslot/`（`uefi/` 的 Android 侧摘要指针，仅 README） |
| `patches/` | 暂无独立补丁件；debug/adb 相关改动目前以块级备份与报告记录（见 `patches/README.md`） |

## 先看这几条（违反即事故）

1. **设备现态判据 = `device/scripts/device-ctl who`**（Linux 侧只看 `ssh 192.168.7.1`）；`adb` 非空 ≠ 本机在 Android。
2. **写 super 内任意块前必须按 LP extents 算真实物理 LBA**（`android-lpdump.py` 同格式解析 geom/metadata）；写后用真实 extents 挂载验证，不能用连续 dm-linear 自证。
3. **能用 fastboot 完成的不进 EDL**；写分区/GPT/槽前先 dump 双表与被覆盖分区并记回滚路径，写后读回；`fastboot --set-active` 单发 + 读回 `current-slot`。
4. **归档 `.img` 禁跑 `fsck.f2fs -l` 等原地改写工具**；pending 镜像只读（先复制副本或 `debugfs -R`/`ro` 挂载）。
5. **debug adb 不要改 `ro.debuggable=1`**（会触发 Settings `logpersist` 控制器在 Enforcing 下崩开发人员选项）；只保留 vendor init 强制 adb 即可。
6. 当前 18 项 GPT 下清 `userdata`/`metadata` 不碰 `linux17`/`boot_b`；历史毁 Linux 根均因原厂 GPT/`patch0`/`fastboot -w` 把 userdata 扩到盘尾。
7. 历史根因/证据/流程复盘见 `reports/android-native-consolidated-20261225.md`；操作前扫 `pitfalls/README.md`。

## SSOT 与双份漂移说明

本目录的 `docs/`、`pitfalls/`、`scripts/` 均为**索引/摘要/副本**；权威源与唯一改动源仍是：

- 设备/分区/槽位/双系统布局：`device/docs/DEVICE/README.md`、`device/docs/RUNBOOK-BRINGUP/*`
- 踩坑原文与编号证据：`device/pitfalls/sessions/`（索引 `device/pitfalls/PITFALLS-INDEX.md`）
- 脚本原件：`device/scripts/`；报告原件：`device/reports/`、`device/archive/`
- UEFI/双系统菜单：顶层 `uefi/`（`reference/uefi-bslot/` 仅摘要指针）
- 现行硬断言：仓根 `AGENTS.md`（本目录不复制其口径，冲突以 `AGENTS.md` 为准）
