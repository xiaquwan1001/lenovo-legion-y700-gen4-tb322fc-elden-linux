# PLAN: lane-ime-desktop — 2026-12-08

> 判类 = **B（工程面）**。来源 = `reports/paradigm-migration-inventory-20261208.md` §1 行 `D3`。
> 本文件只登记该 B 项的剩余工程动作；本次迁移轮不动 `TASKS/` 下任何文件（指针行由 Lane E 统一处理）。

## 1. 现状一句话

✅ 拼音可用（pipe completer，CC-CEDICT 8 万词、热 20 ms）、phosh-osk-stub **单栈**；`scripts/ime-single-stack.sh --check` FAIL=0；
候选条已可翻页（`0006` 件 + `menu/page_size: 20`）；RIME 后端在机可用（真因 = `Completers.Rime user-data` 空串，`PITFALLS #713`）。

## 2. 开放项清单

- ①a librime 空值退化的**源码正解**（空值退化 XDG 默认 + gschema 描述改写，需重编 osk-stub 一轮）。源：`TASKS/dim/D3.md` L7 开放项①a。
- ①b 「屏上长句连续选词」= **需真人判读**（`/dev/uinput` 在位可注入，`PITFALLS #715` + `tools/uinput-touch.c`）。源：同 L7 开放项①b。
- ③ 中文候选窗（更难，可选）。源：同 L7 开放项③。
- ④ stock trixie 回退后非包资产回归（T20 电源键 / phoc syncobj / IPA helper）。源：同 L7 开放项④。
- ⑤ 单栈维护纪律：重跑 `daily-baseline.sh` 会重建 fcitx5 自启链接 ⇒ 必须 `IME_STACK=osk` 跑一遍并 `ime-single-stack.sh --check` 复核。源：同 L7 开放项②的「新增待办」段。
- 不在本 lane：D3「2026-11-29 增量：语音输入」的**上游面**（stevia 0.59 自带 vosk 语音键）= A 类候选，已由 `T58` 承载（源 `TASKS/dim/D3.md` 增量节）。本 lane 不重复承载。

## 3. 判据

- 单栈门：`bash scripts/ime-single-stack.sh --check` → FAIL=0（7 判据，C1–C9 为其内含项）。
- 候选条翻页判据 = `ime-single-stack.sh` 的 **C9**；每键震动 = **C8**（源文件 L7 原文）。
- 重编后回归：`bash scripts/daily-baseline.sh --check` → `MISS=0`（`IME_STACK=osk`）。
- ①a 判据：重编件在机后 `Completers.Rime user-data` 为空仍出候选、`~/.local/share/rime/build/` 仍生成（口径 = `archive/20261219-reports-old/d3-rime-ondevice-20261124.md`）。
- ①b 判据（源文件未给自动判据）：真人屏上长句连续选词，属人判。

## 4. 指针

- 源：`TASKS/dim/D3.md`（L7 开放项①a/①b/③/④ + 2026-11-29 增量节）。
- 报告：`archive/20261219-reports-old/d3-rime-ondevice-20261124.md`、`archive/20261219-reports-old/ime-osk-zh-matrix-20261122.md`、`archive/20261219-reports-old/ime-osk-zero-to-usable-20261121.md`、
  `archive/20261219-reports-old/voice-input-feasibility-20261129.md`；`PITFALLS #713/#715/#716`。
- 迁移盘点：`reports/paradigm-migration-inventory-20261208.md` §1（D3 行）。

需人片 → `TASKS/HUMAN.md`（待裁决组）：①b 屏上长句连续选词（真人判读，报告 §1 D3 行 ＋C 片）。
