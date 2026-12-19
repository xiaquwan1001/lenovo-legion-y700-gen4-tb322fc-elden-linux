# PLAN: lane-compat-scorecard — 2026-12-08

> 判类 = **B（工程面）**。来源 = `reports/paradigm-migration-inventory-20261208.md` §3 行 `C9`
> （报告注：与 `T57` 同源、合并一个 lane；本文件按报告点名的 `lane-compat-scorecard` 建档）。
> 本文件只登记该 B 项的剩余工程动作；本次迁移轮不动 `TASKS/` 下任何文件（指针行由 Lane E 统一处理）。

## 1. 现状一句话

首条真实商业反作弊样本已入表：Limbus Company 1.118.0（AppSealing 2.35.1.0）在 droidloom 现形态**启动 0.1–0.2 s 被 kill**
（`E AppSealing: Kill Process [20059]`，`SIGNALED status=14`）；**定因 = `Root_Detection=1` + `ErrCode 20059`**
（`Emulator_Detection` 42 次全空已证伪，以 `TASKS/next/T57.md` 为准）；**其余 5 维仍待出数**。

## 2. 开放项清单

- ① **5 维打分表出数**（本 lane 的唯一主项）：按 `README.md §5` 的 Q6 打分表逐维出数，不得只留 1 维样本。
  源：`TASKS/G2.md` C9 行（L18）验收列「5 维打分表出数」。
- ② 已出数维度的固化（不得重测、只引用）：
  - GMS 登录 = ✅（C2 行，人工验证 Google 登录成功 + GMS 服务可用）；
  - Play Integrity = `deviceRecognitionVerdict = []` ⇒ **BASIC / DEVICE / STRONG 三档全不满足**（C3 行，SPIC v1.4.0 一次回包）；
  - Widevine = 只有 ClearKey（比「L3」更低，C3 行书面三档）；
  - 反作弊 = 1 条实测样本（本行 ① 的样本面）。
  源：`TASKS/G2.md` C2/C3/C9 三行。
- ③ 输入面口径：反作弊维度的取证结论以 `TASKS/next/T57.md` 为准（该线 2026-12-07 已收口为「取证完成、无可行过法」）；
  本 lane **只做出数/记账，不重复开采集窗**。源：`TASKS/next/T57.md`「★2026-12-07 第四十轮 L0 处置」节。
- ④ 打分表的「社区先例 × 本机实测」对照列必须保留（PIF 伪装未做、不可承诺）。源：C3 行备注列。

## 3. 判据

- 出数判据（源：`TASKS/G2.md` C9 行验收列）：5 维打分表**每维都有本机实测值或明确「不可达」的书面判据**；缺一维即未完成。
- 判据来源硬约束：Play Integrity / Widevine 只认本机实测回包（`archive/20261219-reports-old/c3-spic-verdict-20261115.md`），不认社区传闻。
- 反作弊维度的判据 = `TASKS/next/T57.md` 原行判据：launch 后 0 条 `E AppSealing: Kill Process` ∧ 存活 >60 s ∧ `grim` 出游戏画面；
  阴性对照仍须被 kill。
- 表格落点：`README.md §5` Q6 打分表 + 回填 `TASKS/G2.md` §6 对应格（写作动作待 lane 执行，本轮不动）。

## 4. 指针

- 源：`TASKS/G2.md` C9 行（L18）+ C0/C2/C3 三行（已出数维度的出处）；同源 `TASKS/next/T57.md`（反作弊维度的取证正身）。
- 报告：`archive/20261219-reports-old/limbus-appsealing-20261129.md`、`archive/20261219-reports-old/c3-spic-verdict-20261115.md`、`archive/20261219-reports-old/c3-pi-tiers-closeout-20261110.md`、
  `archive/20261219-reports-old/c3-identity-drm-20261013.md`、`archive/20261219-reports-old/c0-android-baseline-20261011.md`；截图件 `reports/artifacts/c3-spic-20261115/`。
- 迁移盘点：`reports/paradigm-migration-inventory-20261208.md` §3（C9 行）、§2（T57 行，报告注「与 C9 合并」）。
- 未决（不由本文件裁定）：报告 §2 T57 行与本 §3 C9 行分别点名 `lane-limbus-appsealing` 与 `lane-compat-scorecard`，合并/并存待 L0 裁决。
