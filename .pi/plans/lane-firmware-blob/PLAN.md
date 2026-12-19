# PLAN: lane-firmware-blob — 2026-12-08

> 判类 = **B（工程面）**。来源 = `reports/paradigm-migration-inventory-20261208.md` §2 行 `T83`。
> 本文件只登记该 B 项的剩余工程动作；本次迁移轮不动 `TASKS/` 下任何文件（指针行由 Lane E 统一处理）。

## 1. 现状一句话

台账 121 件（`upstream` 101 / `vendor-only` 18 / `unknown` 2）；20 件私有件分级 = **A 可完全脱离厂商 7 件（7.2–11.5 人日）** /
**G 容器可自造、内容仍需厂商标定 5 件（5–8 人日）** / **H 只能等上游 8 件（0 人日）**；
**零成本 3 件已备件、只 dry-run 过**：`skl_hda_dsp_generic-tplg.bin`（Debian `alsa-topology-conf` Intel 遗留件，可删）、
`vpu35_p4.mbn` / `gen80000_zap.mbn`（上游同名件已 200，可直接换、可分发）。

## 2. 开放项清单

- ① 零成本 3 件**落地**（当前只 dry-run）：替换/删除 + 回滚脚本。源：`TASKS/next/T83.md`「零成本项（先做）」表。
- ② `regdb.bin` 正解：不能简单删（`ath12k/qmi.c:4418-4421` 是致命 `return ret`）；正解 = 把 `board_api1_only` 改 false 从容器取 regdb，**要上机验证**。
  源：同表「不要做的事」行 + 报告 §2.5 更正。
- ③ 设备窗 + haptic / speaker ACF 自造（G 类件的本机自造路线；haptic 件已上机留备份 `/root/fw-backup-20261201/`）。
  源：同文件「关联报告指针」节 + `archive/20261219-reports-old/t83-haptic-device-window-20261201.md`。
- ④ BDF 件内核前置（让 7.3.6 读 `board-2.bin`）。源：`archive/20261219-reports-old/t83-bdf-kernel-prereq-20261201.md`。
- ⑤ 分发边界（硬约束）：A/G 类件**不得带入仓库**；G/H 13 件只留本机提取脚本。源：T83 表「判据」行。

## 3. 判据

- 每件替换后必须过「功能不回归」六面判据：**WiFi 关联 / BT 开 / 触屏多点 / haptic 波形 / 声卡 2 张**（源：T83 表「判据」行原文）。
- 台账一致性：`scripts/firmware-audit.sh` + `versions/firmware-manifest.tsv`（分级与信任链闸门见报告 §0/§1 总表，逐件带 file:line）。
- 回滚可执行：每件替换留回滚件（sha256 逐字节），脚本可重放（`archive/20261219-reports-old/t83-a-class-firmware-swap-20261201.md` 的可回滚脚本口径）。
- 零成本 ① 的判据：删除/替换后六面不回归 + `firmware-audit.sh` 仍 PASS（不新增 unknown）。

## 4. 指针

- 源：`TASKS/next/T83.md`（背景/零成本项/不要做的事/判据四表行 + 关联报告指针节）。
- 报告：`archive/20261219-reports-old/firmware-blob-reimplementation-feasibility-20261201.md` §0/§1/§2.5、`archive/20261219-reports-old/t83-a-class-firmware-swap-20261201.md`、
  `archive/20261219-reports-old/t83-bdf-kernel-prereq-20261201.md`、`archive/20261219-reports-old/t83-device-readonly-forensics-20261201.md`、
  `archive/20261219-reports-old/t83-device-window-plan-20261201.md`、`archive/20261219-reports-old/t83-fwgen-acf-20261201.md`、`archive/20261219-reports-old/t83-haptic-device-window-20261201.md`。
- 件：`versions/firmware-manifest.tsv`、`scripts/firmware-audit.sh`。
- 迁移盘点：`reports/paradigm-migration-inventory-20261208.md` §2（T83 行）。
