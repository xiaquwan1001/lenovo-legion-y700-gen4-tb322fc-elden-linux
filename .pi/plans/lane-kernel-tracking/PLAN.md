# PLAN: lane-kernel-tracking — 2026-12-08

> 判类 = **B（工程面）**。来源 = `reports/paradigm-migration-inventory-20261208.md` §2 行 `T69`。
> 本文件只登记该 B 项的剩余工程动作；本次迁移轮不动 `TASKS/` 下任何文件（指针行由 Lane E 统一处理）。

## 1. 现状一句话

B1 已上机（GPU chip id 定案 `0x44050001`，DT + catalog 成对，`archive/20261219-reports-old/vk199-5001-persist-20261129.md`）；
B3 真值已取（fuse `0xe8` = 232 ⇒ **speedbin 档 2**，`supported_hw = BIT(2)`，`archive/20261219-reports-old/device-probe-20261201.md` §2.3）；
余 = **未来 7.4 进 stable 的 A/B 类删除** + `M3-DTS` v11 重放时的上机判定 + 4 枚件的 checkpatch 重出件。

## 2. 开放项清单

- ① 等 `7.4 进 stable`（现 mainline 7.4-rc5 / stable 7.3.6，2026-11-30 现查）：进入后执行 A 类 ~330 行删除
  （`a6xx_catalog.c` a830 五数组 + `adreno_is_a830` + gcc `.use_rpm`）与 B 类 8 处适配、文件结构搬 `a8xx_catalog.c`。
  源：`TASKS/next/T69.md` L5 +「★2026-12-03 交接偏差更正」段。
- ② `M3-DTS` v11+ 重放时的 A/B 类删除与上机判定（v11 cover 需引用 sm8750 GPU/CX pd 新事实）。源：同 L5 第⑥项 + 2026-12-03 段。
- ③ 4 枚 clk/GPU 件的 checkpatch E **全来自 patch 文件空上下文行尾空格**（源树 `git diff --check` 干净）
  ⇒ 转上游前用 `git format-patch` 重出件。源：2026-12-03 段 ②。
- ④ 日常内核升级的上机验证项清单（每轮内核换代必须过）：`ath12k` QMI target-memory 3 枚、`pmic_glink` 2 枚（suspend 期 battmgr/altmode）、
  `fsa4480` DP-only 常开。源：同 L5 第⑤项。
- ⑤ 取值纪律（防复发）：`gpu-speed-bin` 只读 `/sys/bus/nvmem/devices/qfprom0/cells/gpu-speed-bin@138,0`；
  **永不**读 `/sys/bus/nvmem/devices/qfprom0/nvmem`（`PITFALLS #778`，曾把设备打 hard reset）。源：「★2026-11-29 晚」段。
- 范围外（不在本 lane）：battmgr / iris / dwc3 / mesa 的上游化件已由 `UPSTREAM.md` §7 的 M 行承载（A 类），本 lane 不建 A 行。

## 3. 判据

- 「今天没有编译+上机欠账」的判据：`git -C build/replay-20261129/pristine-7.3.6 log -S HW_CTRL_SKIP_DIS` 命中 `3a3f694f2`
  ⇒ 3 枚 clk 件**已在日常树且已上机**；`git apply --check` 报「未应用」是树上同内容所致，不是上下文失配。
- ①③ ④ 的判据（源文件原话）：每条给出「改/删/等」的绝对值（改了哪些文件、删了多少行、门禁与上机结果）；
  且必须有 **rebase 后 apply/编译 rc=0** + 与上游 diff 证据 + checkpatch `--strict` 0E/0W/0C。
- 版本面判据：kernel.org `releases.json` 现查（mainline vs stable 两个值），不凭交接文字。
- 全账以 `archive/20261219-reports-old/t69-gpu-rc4-replay-20261203.md` 为准（其 §6「未编译」指补丁文件本身，不是这些代码没上机）。

## 4. 指针

- 源：`TASKS/next/T69.md`（L5 +「★2026-11-29 晚」/「★2026-11-30」/「★2026-12-01」/「★2026-12-03 交接偏差更正」各节 + §口径表）。
- 报告：`archive/20261219-reports-old/kernel-upstream-delta-20261129.md`、`archive/20261219-reports-old/a830-upstream-diff-20261129.md`、`archive/20261219-reports-old/gpu-truth-20261129.md`、
  `archive/20261219-reports-old/gpu-chipid-recheck-20261129.md`、`archive/20261219-reports-old/device-probe-20261201.md`、`archive/20261219-reports-old/t69-gpu-rc4-replay-20261203.md`。
- 件：`patches/replay-20261229/`、`patches-userland/gpu-rc4-20261203/`、`patches/current-tree`；`PITFALLS #778`、`#779`。
- 迁移盘点：`reports/paradigm-migration-inventory-20261208.md` §2（T69 行）。
