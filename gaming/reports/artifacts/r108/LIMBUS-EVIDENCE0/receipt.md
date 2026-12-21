# r108 lane D · LIMBUS-EVIDENCE0 回执（2026-12-15）

## 1. 结论

**PASS** —— r96 未测的三条零改动只读面（U1/U2/U4）本轮全部取到直接读数并关闭（三面均阴性：无明文点名检测项、无明牌可疑包、无内核品牌串）；U6 `TracerPid` 基线取到（全 0）；主机静态「可观测点位候选表」已出件（20 行）。全程只读、未 launch limbus、未重启 cell、未写设备盘（4 个 `device-lock` 窗合计 ≈3 min）。

## 2. 产物路径

- 报告：`reports/limbus-evidence-r108-20261215.md`
- 原始件与探针：`out/limbus-r108/`（`probe*.sh`、`probe*-run.log`、`step*.log`、`pm-list-packages*.txt`、`sealing_reports.tar.gz`、`sealing_reports_info.tar.gz`、`app_payload_lib.tar.gz`、`observable-candidates.tsv`、`extracted/`、`extracted_info/`、`extracted_payload/`）
- 归档副本：`reports/artifacts/limbus-r108/`（2.0 MB）
- 本回执：`reports/artifacts/r108/LIMBUS-EVIDENCE0/receipt.md`

## 3. 关键数字

- 设备锁窗：13:27:49–13:28:00、13:28:57–13:28:59、13:29:46–13:29:48、13:30:57 CST（≈3 min）；cell `Android is ready`，内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-gecf6cff7cb06`。
- **U1**（`.sealing_reports` 全枚举）：**464 件** = 120 `.hkr`（23 键，`Root_Detection=1`/`ErrCode=20059` 120/120）+ 120 `.str`（21 键，`ErrCode=-1`/msg `/#@!/LAUNCH`）+ 221 `.ro`（`ErrCode=20061`：120 份 23 键 + 101 份 3 键）+ 1 `.so.hkr`（164 B，20059）+ 1 `requestExit.ext`（1 B `0x00`）+ 1 `working`（0 B）；全部 ASCII 文本；**msg 去重仅 3 种，无任何点名检测项/无 mount·device·suspicious 字段**。附带首查 `.sealing_reports_info/`：3 个 18 位纯数字文件（18 B），无内容语义。`app_payload_lib/` 见 app 自身 dex（strings 无检测项名；`sealeh.bdc` 8 B）。
- **U2**：`pm list packages` **139** / `-3` **7**（limbus、trime、fossify keyboard、com.elden.roundtrip、com.android.droidloom.home/ime、com.xingin.xhs）；严格 token 可疑名 **命中 0**；宽子串 12 全为 AOSP 系统包。
- **U4**：cell `/proc/modules` **52 行**（与宿主同名同序，地址列全 `0x0`；宿主为真实地址）；cell `/proc/kallsyms` **320578 行**（符号名可见、地址全 0；宿主真实地址）；cell `/sys/module` **ENOENT**（宿主 1362 项）；品牌 token `droidloom/elden/kernelsu/sukisu` 在 modules/kallsyms/sys.module **全 0**；kallsyms `rust` raw **1804** 全为内核自带（去 trust 1767，其中 rust_binder/rust_helper/_R* 1715）。
- **U6**：cell 全量 90 个 `/proc/*/status`，`nonzero TracerPid = 0`；adb shell/init/system_server/adbd/zygote64 均 0；宿主 systemd 0。
- **主机静态**：`observable-candidates.tsv` **20 行**（P01–P20），输入 = `out/limbus-howto-20261205/base.apk` + `out/limbus-static-r49-20261208/`，复用 T57/r24/r26/r49 判词不重推。

## 4. 复现命令

```bash
cd /home/xuqianhui/y700-elden
timeout -k 10 900 scripts/device-lock.sh -w 600 bash out/limbus-r108/probe.sh  > out/limbus-r108/probe-run.log  2>&1
timeout -k 10 300 scripts/device-lock.sh -w 300 bash out/limbus-r108/probe2.sh > out/limbus-r108/probe2-run.log 2>&1
timeout -k 10 300 scripts/device-lock.sh -w 300 bash out/limbus-r108/probe3.sh > out/limbus-r108/probe3-run.log 2>&1
timeout -k 10 300 scripts/device-lock.sh -w 300 bash out/limbus-r108/probe4.sh > out/limbus-r108/probe4-run.log 2>&1
# 本地复核（不依赖设备）：见 reports/limbus-evidence-r108-20261215.md §8
tar -xzf out/limbus-r108/sealing_reports.tar.gz -C out/limbus-r108/extracted
find out/limbus-r108/extracted -type f | wc -l   # 464
```
