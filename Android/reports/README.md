# Android/ 报告索引（原生 Android / ZUXOS 线）

> 主题：**原生 Android（ZUXOS 原厂安卓、a/b 槽、ABL/GPT/super/EDL/AVB/KSU/recovery/debug adb）**。
> 本目录把 `device/` 下散落的该主题报告按「现行证据 / 历史归档」重新归位；**不是整场会话搬运**：
> 12-15..12-20 的现行证据链保留原文件名复制到 `Android/reports/`，11 月及更早、或已被后续取代的进 `Android/archive/`。
> 口径：状态词只用「未解 / 未证实 / 未上机」或「已证伪 / 历史归档 / 现行参考」；**无设备证据不写「已修复/已解决」**。
> 源路径均相对仓库根 `device/`（复制前的原址；原文件未删、未改）。

## 0. 启动范围与最近证据

| 文件 | 主题 | 日期 | 状态 | 位置 |
|---|---|---|---|---|
| `../android-aslot-redeploy-20261225.md` | UEFI+原厂安卓双系统重部署：a 槽恢复 ZUXOS 当日两轮总结（LP extents 根因、factory reset、开发人员选项崩溃） | 2026-12-25 | a 槽已进桌面（有设备实测：`sys.boot_completed=1`、slot `_a`）；UEFI/GRUB 菜单已真机 PASS（写盘形态未上机）；vendor_a 3 debug 块未回退 | `Android/android-aslot-redeploy-20261225.md` |
| `android-native-consolidated-20261225.md` | 历史主线浓缩（路线决策、根因链、GPT/槽位、super LP、EDL 教训、AVB/KSU、当前状态与未解项） | 2026-12-25 | 汇总件（只提炼，不新增设备裁决） | 本目录 |

## 1. `Android/reports/` — 现行证据链（2026-12-15 .. 12-20，复制保留原名）

| 文件 | 主题 | 日期 | 状态 | 源路径 |
|---|---|---|---|---|
| `android-a-slot-r110-20261215.md` | r110 a 槽两发（E1 零新变量 / E3 `console=ttyGS0`）；复核排除 H3/H4/H5/H6a，H6b 存活；证明 ABL 确实尝试 a 槽且 a 尝试期 USB 零枚举 | 12-15 | 历史实验（根因 12-18 已钉死）；取证通道教训仍现行 | `reports/android-a-slot-r110-20261215.md` |
| `android-gpt-audit-r111-20261215.md` | GPT 时间线 + LUN0/LUN4 分区 label/大小对账；**LUN4 type GUID 摆位 a 非法 / b 合法**；`userdata` 缩小时点晚于首次失败 | 12-15 | 现行参考（GPT/槽位判据主依据） | `reports/android-gpt-audit-r111-20261215.md` |
| `review-r111-android-20261215.md` | 对 r111 的独立复核（5/5 gate PASS，独立 parser 复算；3 处 P2 文字订正） | 12-15 | 现行参考（复核件） | `reports/review-r111-android-20261215.md` |
| `android-aslot-root-r121-20261217.md` | a 槽 N1：`--set-active=a` 修回 a 侧 GUID 合法 + 刷 KSU `vbmeta_a`/`init_boot_a` → **+35 s 落 recovery**；recovery adbd 无法 spawn shell | 12-17 | 到 recovery 属实；root / Android userspace 目标**未解**（FAIL） | `reports/android-aslot-root-r121-20261217.md` |
| `android-boot-recovery-r127-20261217.md` | recovery 静态取证：a 槽跑的是原厂 `recovery.img` ramdisk；user build recovery adbd `shell_service.cpp:380` 结构性死路（缺 `adbd self:process setcurrent`）；retry 未被消费 | 12-17 | 现行参考（机制定因） | `reports/android-boot-recovery-r127-20261217.md` |
| `android-aslot-ea-r128-20261217.md` | E-A：EDL 只读 8 MiB logfs，**9 次 `Booting from slot (_a)`**；否证 G1/G3（不是 ABL 直走 recovery）、立 G2（ABL 反复 normal boot a 槽→失败→标 unbootable 回落 `_b`）；`--set-active` 不写 misc BCB | 12-17 | 现行参考（机制判据） | `reports/android-aslot-ea-r128-20261217.md` |
| `android-aslot-rawdump-rootcause-20261218.md` | **rawdump 破黑盒**：内含 Android GKI 6.6.118 panic（metadata 根 inode 损坏 + 原厂 `vbmeta_system_a` hashtree 按 11.25 GiB vs slim `system_a` 5296 MiB `-E2BIG`）；E-F 写回后 +42 s 落 recovery | 12-18 | 现行参考（根因链主证据） | `reports/android-aslot-rawdump-rootcause-20261218.md` |
| `android-aslot-process-regression-20261218.md` | 12-18 三会话流程退化复盘：EDL 替代 fastboot、`fastboot getvar all \| head` 截断、**`fsck.f2fs -l` 原地改写归档件**、门禁全 0 | 12-18 | 现行参考（流程/坑） | `reports/android-aslot-process-regression-20261218.md` |
| `android-linux-destroyed-20261218.md` | 12-18 `t2-stock-lun45.sh` 原厂线刷 + `fastboot -w` 吞并 `linux17` 的证据汇总（E 执行门事故样本） | 12-18 | 事故取证（Linux 数据不可恢复；E 门样本） | `reports/android-linux-destroyed-20261218.md` |
| `android-clean-boot-route-20261219.md` | 12-19 只读规划：路线 A（Linux 内 droidloom cell）首选 / 路线 B（原生 a 槽单发）备选；实测 super 上 debug adb 5/5 块仍在、capex 现盘 = `e-i/rb` | 12-19 | 规划（路线 A 部分被后续 droidloom 线更新；路线 B 由 12-25 接续） | `reports/android-clean-boot-route-20261219.md` |
| `android-line-history-retrospective-20261219.md` | 安卓线 24 事件时间线 + 8 类反复模式 + 最硬根因（破坏性写无机械判据 / rc 被吞 / 收尾不查） | 12-19 | 历史复盘（只读） | `reports/android-line-history-retrospective-20261219.md` |
| `android-line-evidence-audit-20261219.md` | 对 L3 的对抗式复核：24 事件 19 证实 / 5 需纠正；8 模式 6 证实 / 2 需纠正；含 canonical/GPT 现状更正 | 12-19 | 复核（只读） | `reports/android-line-evidence-audit-20261219.md` |
| `android-line-history-followup-20261220.md` | 续篇：12-19 事故复现 L3 模式（P5+R9+R10+E-POST-STATE）；五条 E 门 selftest 5/5 rc=0 但**生产接线 = 0（plan-only）** | 12-20 | 门禁接线**未做**（plan-only） | `reports/android-line-history-followup-20261220.md` |
| `route-plan-20261220-zuxos.md` | 路线 6：ZUXOS 部署 6 候选 C0–C5（推荐 C0→C1→C2；C4 判禁止）、门序 G0–G7、Limbus root 接口；首要阻塞 = 现盘 LUN0 18 项 vs canonical Denial 16 项漂移 | 12-20 | 方案（其中「禁 `--set-active`」的切槽方式被 12-25 实测修正，见浓缩报告 §3） | `reports/route-plan-20261220-zuxos.md` |

### 1.1 `Android/reports/artifacts/`（只复制 README/SHA256SUMS/脚本/小文本；大二进制与日志留原址）

| 目录 | 内容 | 源路径 |
|---|---|---|
| `artifacts/review-r111-android-20261215/` | `receipt.md` + 复核脚本（`check1_lun4_guids.sh`、`check2_lun0_geom.sh`、`review_gpt.py`）+ 复核读数 txt | `device/reports/artifacts/review-r111-android-20261215/` |
| `artifacts/android-gpt-audit-r111-20261215/` | `tables.md`（LUN4 78 行对照表）、`gpt-dump-sha256.txt`、`qbootctl-uptime-bootid.txt`、`vendor_boot_a-first-stage-fstab.qcom` | `device/reports/artifacts/android-gpt-audit-r111-20261215/` |
| `artifacts/android-aslot-invest-20261218/scripts/` | 12-18 专线 8 个一次性脚本（`01-fix-attempt.sh` … `07b-reset-gpt.sh`、`03-patch-debug-images.py`）+ `SHA256SUMS.txt`（含 E-I 误写脚本，仅作取证） | `device/reports/artifacts/android-aslot-invest-20261218/scripts/` |
| `artifacts/android-restore-20261218/scripts/` | 12-18 事故会话 4 个写盘/观测脚本（含被 `t2-stock-lun45.sh` 触发的恢复链，仅作事故取证） | `device/reports/artifacts/android-restore-20261218/` |

未复制（留原址，指引）：`device/reports/artifacts/android-{r110,r121,ea-r128}-*/` 的 `.log` 证据与 `android-a-slot-forensics-20261121` 的小 `.bin`（`super-head512k.bin`、`gpt0-primary-lba0-33.bin`、`userdata-head4k.bin`、`misc-full-1M.bin.zst`）。

## 2. `Android/archive/` — 历史 / 已被后续取代

[派单漂移反例](../archive/reports/zuxos-boot-scope-decision-20261231.md)（2027-01-01 归档）：[首轮记录](../archive/reports/android-zuxos-firstboot-fixture-device-20261231-blocked.md) · [第二轮记录](../archive/reports/android-zuxos-firstboot-fixture-device-20261231-a2-blocked.md)。仅供复盘，不生成任务。

全部源路径前缀 = `device/archive/20261219-reports-old/`（除注明者）。

| 文件 | 主题 | 日期 | 状态 | 源路径 |
|---|---|---|---|---|
| `android-required-resources-audit-20261011.md` | 安卓必须提取资源审计（设备独有分区不在云包） | 10-11 | 历史归档 | `android-required-resources-audit-20261011.md` |
| `c0-android-baseline-20261011.md` | C0 真 Android 对照基线取证（a 槽 stock `ZUXOS_1.5.10.259`） | 10-11 | 历史归档（兼容层标准答案） | `c0-android-baseline-20261011.md` |
| `android-compat-20261026.md` | G2 安卓兼容调查（lane F，Waydroid/内核契约） | 10-26 | 历史归档（应用兼容路线，非原生 ZUXOS 启动） | `android-compat-20261026.md` |
| `android-min-avb-facts-20261118.md` | 精简包 AVB / 虚拟 A-B / 去预装事实与风险 | 11-18 | 历史归档（AVB 参考） | `android-min-avb-facts-20261118.md` |
| `android-super-format-20261118.md` | super 封装格式、工具链（lpmake/lpunpack）与精简额度 | 11-18 | 历史归档（LP 格式参考） | `android-super-format-20261118.md` |
| `android-assets-20261119.md` | 原厂资产 → Linux 可用包（178 文件） | 11-19 | 历史归档 | `android-assets-20261119.md` |
| `android-ksu-avb-20261119.md` | KSU(init_boot) + AVB 自洽造件与对账（KSU 套件来源） | 11-19 | 历史归档（主机造件；当时未上机） | `android-ksu-avb-20261119.md` |
| `android-slim-v2-20261119.md` | 瘦身 v2 + 卡 ZUXOS 动画静态定因 | 11-19 | 历史归档（**不出件的中间方案**，被 v3 取代） | `android-slim-v2-20261119.md` |
| `android-slim-v3-20261119.md` | 彻底精简 v3 + 安卓/Linux 双轨共存契约 | 11-19 | 历史归档（3 发未进桌面，2 发 BCB 无效样本） | `android-slim-v3-20261119.md` |
| `hide-android-partitions-20261119.md` | 文件管理器侧栏隐藏 Android/持久化分区机制与脚本 | 11-19 | 历史归档 | `hide-android-partitions-20261119.md` |
| `android-a-slot-attempt-20261120.md` | 11-20 S1 a 槽首启实测；发现 `boot_a` 属性 `unbootable/retry` 前置坑 | 11-20 | 历史归档 | `android-a-slot-attempt-20261120.md` |
| `android-v3-bringup-packet-20261120.md` | v3 首启验证 S1–S5 上机执行包 | 11-20 | 历史归档 | `android-v3-bringup-packet-20261120.md` |
| `a-slot-h5-three-way-20261121.md` | H5 三发对照（排除 `vbmeta_a` 自签与 `/data` fs 类型） | 11-21 | 历史归档（已证伪 H5/H6a） | `a-slot-h5-three-way-20261121.md` |
| `android-a-slot-laneC-20261121.md` | lane C 机制重判 + 材料核实 + 一页执行单 | 11-21 | 历史归档 | `android-a-slot-laneC-20261121.md` |
| `android-a-slot-mech-rejudge-20261121.md` | 「为什么 ABL 落 recovery」机制重判 | 11-21 | 历史归档（#702 结论已由 #703 更正：seg1+ 是出厂遗留） | `android-a-slot-mech-rejudge-20261121.md` |
| `android-a-slot-s2s3-execplan-20261121.md` | a 槽 S2/S3 一页执行单（含人项） | 11-21 | 历史归档 | `android-a-slot-s2s3-execplan-20261121.md` |
| `bootloader-slotguid-brick-20261121.md` | `fastboot --set-active` 搬 type GUID 致 `ValidateSlotGuids` 砖 | 11-21 | 历史归档（教训仍现行：禁连续/中断调用） | `bootloader-slotguid-brick-20261121.md` |
| `android-boot-audit-20261122.md` | 「系统起不来」证据链审计与时间线 | 11-22 | 历史归档 | `android-boot-audit-20261122.md` |
| `android-compat-route-decision-20261128.md` | droidloom vs Waydroid 路线裁决材料（用户裁定 Waydroid 降冷备） | 11-28 | 历史归档（应用兼容路线） | `android-compat-route-decision-20261128.md` |
| `android-without-aosp-20261202.md` | 不编译 AOSP 的六路线 a/b/c 打标 | 12-02 | 历史归档（应用兼容路线） | `android-without-aosp-20261202.md` |
| `android-compat-no-aosp-research-20261202.md` | 不编译 AOSP 的内核契约调研 | 12-02 | 历史归档（应用兼容路线） | `android-compat-no-aosp-research-20261202.md` |
| `android-no-aosp-executable-route-20261203.md` | 不编译 AOSP / 不用 AOSP 镜像的可执行路线 | 12-03 | 历史归档（应用兼容路线；含 cell 出网判据纠错） | `android-no-aosp-executable-route-20261203.md` |
| `android-native-runtime-selection-20261204.md` | 不依赖 AOSP 镜像的 APK 原生进程运行选型 | 12-04 | 历史归档（应用兼容路线） | `android-native-runtime-selection-20261204.md` |

> 注：`android-compat-*` / `android-without-aosp-*` / `android-no-aosp-*` / `android-native-runtime-selection-*` 属「安卓**应用兼容**路线（G2 droidloom / Waydroid）」调研，不是原生 ZUXOS 启动；因源文件名均为 `android-*` 一并归档在此，若后续拆主题可整体移到 `droidloom/` 或 `waydroid/`。

### 2.1 `Android/archive/` 其它

| 路径 | 内容 | 状态 | 源路径 |
|---|---|---|---|
| `android-root-wechat-20261221/RUNBOOK.md` | KSU root（KernelSU-Next LKM）用户自执行手册；红线 = 只写 LUN4 `vbmeta_a`+`init_boot_a`；已核**不含密钥** | 历史归档（其「a 槽从未实测 `boot_completed=1`」前提已被 12-25 推翻；流程/停手条件仍可参考） | `device/drafts/android-root-wechat-20261221/RUNBOOK.md` |
| `artifacts/android-a-slot-forensics-20261121/{README.md,SHA256SUMS.txt,misc-full-1M.bin.sha256}` | 11-21 a 槽取证件判据（sha 清单）；大 `.bin` 未复制 | 历史归档 | `device/reports/artifacts/android-a-slot-forensics-20261121/` |
| `artifacts/android-v3-bringup-20261120/*.txt` | v3 首启 bringup 的小文读数（BCB/qbootctl、GPT 几何、件清单、super drift） | 历史归档 | `device/reports/artifacts/android-v3-bringup-20261120/` |
| `manifests/`（77 个 `.txt`/`.tsv`，400 KB） | `device/backup/android-*` 下的清单（`SHA256SUMS.txt`、`sha256.txt`、`slot-attr*.txt`、`qbootctl.txt`、`state.txt`、`FILES.txt`、`gpt-summary.txt`、`lun0-lba.tsv`、`device-info.txt` 等），**不含大 `.img`/`.bin`** | 历史归档 | `device/backup/android-{a-slot-r110,aslot-ea-r128,aslot-invest,aslot-root-r121,restore,root-20261119,root-wechat-20261221}/` |

## 3. 留在原址（未复制）的大件与运行日志

- 设备备份镜像（GPT 双表、`metadata.img`、`boot_a/b`、`vbmeta*`、`recovery_a/b`、`vendor_boot_b` 等）：`device/backup/android-*/**`、`device/backup/HA2EXB0E-16+512/redeploy-20261224/**`。
- 12-25 运行日志/读数：`device/out/phase0-redeploy-20261224/`（`device/out/` 不入 git）。
- 各轮 `.log` 证据：`device/reports/artifacts/android-{a-slot-forensics,r110,r121,ea-r128,aslot-invest,restore,min-flash}*/`。
