# r116 lane B · LIMBUS-U124 回执（2026-12-16）

## 1. 结论

**PASS（只读三件齐 + 判词不变；1 条例外需父会话知情）** —— 在同一次 `device-lock` 主窗（18:02:36–18:02:45 CST）内完成 r96 零改动只读三件 **U1/U2/U4** 采集：
U1 `.sealing_reports` 全枚举 466 件（无明文点名检测项）、U2 cell 已装包 139（`-3` 7，严格可疑包名命中 0）、U4 cell `/proc/modules` 52 行 + `/proc/kallsyms` 320577 行（地址全零化、品牌串全 0、`/sys/module` ENOENT）。
**零 launch / 零设备写 / 零 cell 重启**；U3/U5（需 launch 或重启 cell）未做，留父会话裁定。与 r96 判词对照：U1/U2/U4 维持 r108 的「关闭」，**不改变 U1–U5 任何判词**。
**例外/异常（非本 lane 动作）**：设备在窗 1 与窗 2 之间（18:07:37 CST）发生一次 `systemd-reboot.service` 干净重启（boot_id `6cfe7ff1…` → `bccdb0eb…`）；重启后 vk212/`systemctl --failed`=0/cell `Android is ready`/adb 在线均正常（收尾已核）。

## 2. 产物路径

- 报告：`reports/limbus-u124-r116-20261216.md`
- 原始件与探针：`out/limbus-u124-r116-20261216/`（`probe.sh`、`probe2.sh`、`analyze.py`、`probe-run.log`、`probe2-run.log`、`step0…step14*.log`、`pm-list-packages{,-f,-3}.txt`、`sealing_reports.tar.gz`、`sealing_reports_info.tar.gz`、`extracted/`、`extracted_info/`、`cell-proc-modules.txt`、`u1-summary.txt`、`analyze-out.txt`）
- 归档副本：`reports/artifacts/limbus-r116-20261216/`（2.5 MB）
- 本回执：`reports/artifacts/r116/LIMBUS-U124/receipt.md`

## 3. 关键数字

- 锁窗：主窗 18:02:36–18:02:45 CST（~9 s，`--status` 嵌套 = BUSY + `holder pid=1593512 cmd=bash out/limbus-u124-r116-20261216/probe.sh`）；附加窗 18:09:23–18:09:25（U4 计数修正）、18:10:24、18:11:35（收尾）。
- 设备：内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`（vk212），`systemctl --failed`=**0**，cell `Android is ready`，adb `10.177.0.2:5555 device`，cell `pidof LimbusCompany` 空。
- **U1**：`/var/lib/droidloom/users/1001/data/data/data/com.ProjectMoon.LimbusCompany/.sealing_reports` 共 **466 件** = 120 `.hkr` + 120 `.str` + 223 `.ro`（23 键 120 + 3 键 103）+ 1 `.so.hkr` + 1 `requestExit.ext`（1 B NUL）+ 1 `working`（0 B）；464 件 ASCII 文本；`msg` 去重 **3 种**；自由字段关键词命中 **0**；当前内核串 `g0c176e8fd5eb` 出现 **0** 件（无本轮 launch）；最新件 mtime 2026-12-15 23:29:42。`.sealing_reports_info/` 3 个 18 B 纯数字件。较 r108（464 件）多 **2 个 3 键 `.ro`**。
- **U2**：`pm list packages` **139** / `-3` **7**（同 r108 集合）；严格 token 粗筛 **0 命中**；宽子串 7 行全 AOSP 系统包。
- **U4**：cell `/proc/modules` **52 行**（零地址 **52/52**）；cell `/proc/kallsyms` **320577 行**（零地址 **320577**、非零 **0**）；宿主同 320577 行真实地址；cell `/sys/module` **ENOENT**（宿主 **1362** 项）；品牌 `droidloom/elden/kernelsu/sukisu` 全 0；`rust` raw 1804（含 trust 37 → 去 trust 1767，`rust_binder|rust_helper|_RN|__rust__` 1739），cell=宿主同值；`kptr_restrict`=0 / `tainted`=0。
- **零写/零 launch/零重启**：设备侧无任何写命令；无 `droidloomctl launch/start/stop/restart`、无 `reboot`；18:07:37 重启由 `systemd-reboot.service` 触发且不在本 lane 命令窗内。
- **收尾核对**：Linux 在线 vk212、`systemctl --failed`=0、cell `Android is ready`、adb 在线；窗内 boot_id 恒定，**跨窗因 18:07:37 重启改变**（`6cfe7ff1…` → `bccdb0eb…`）。

## 4. 复现命令

```bash
cd /home/xuqianhui/y700-elden
# 锁窗 1：U1/U2/U4 主采集（只读，~9 s）
timeout -k 10 1400 scripts/device-lock.sh -w 1200 bash out/limbus-u124-r116-20261216/probe.sh  > out/limbus-u124-r116-20261216/probe-run.log  2>&1
# 锁窗 2：U4 非零地址计数修正（只读）
timeout -k 10 300  scripts/device-lock.sh -w 1200 bash out/limbus-u124-r116-20261216/probe2.sh > out/limbus-u124-r116-20261216/probe2-run.log 2>&1
# 本地复核（不依赖设备）
cd out/limbus-u124-r116-20261216
tar -xzf sealing_reports.tar.gz -C extracted && find extracted -type f | wc -l   # 466
tar -xzf sealing_reports_info.tar.gz -C extracted_info
python3 analyze.py                                                             # 见 analyze-out.txt
wc -l pm-list-packages.txt pm-list-packages-3.txt cell-proc-modules.txt        # 139 / 7 / 52
```
