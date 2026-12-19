# M8 mdss v8 sashiko-bot 评审 triage 与 v9 处置（2026-12-18，B31）

> 对象 = 2026-12-18 v8 实发后 sashiko-bot 的 3 封自动评审（4 findings：Low×3 / Medium×1）。
> 判据 = 实测/现树核对；**本轮零外发**（未回帖、未发 v9、未 request/approve/send）；未改已发 v8 冻结件/`SENT.md`。
> 产物 = `patches/upstream/m8-mdss-v9-20261218/`（4 枚，待发）+ 本报告 + `versions/bot-review-handled.tsv` 4 行。

## 0 结论（数字）

- 4 条 findings **全部成立**（其中 3/3 Medium 是 **已披露的已知限制**，非新代码缺陷）；v9 逐条处置：**2 门代码/绑定修**（1/3 两条 + 2/3 一条），**1 处文字依据补强**（3/3）。
- v9：33 files changed, **+100 −4**（基于 drm-msm-next `b1aa862`，含 sm7250 binding）；`PREFLIGHT_OK` receipt `reports/artifacts/send-preflight/m8-mdss-v9-20261218-20261218T055716Z.txt`；`dt-doc-validate` 31/31 rc=0；msg-style **GREEN**。
- 未实发：v8 2026-12-18T04:32:40Z 刚发，同族间隔 ≥2 天 ⇒ 最早 **2026-12-20T04:32Z**；12-20..23 已排他件，发信日重跑 `send-gate.sh check`。

## 1 信源（3 封）

| # | UID | 时间（UTC） | MID | 对象 | findings |
|---|---|---|---|---|---|
| 1 | 15242 | 2026-12-18T04:42:21Z | `<sashiko-outbox-276707@kernel.org>` | 2/3 drm/msm/mdss | 1× [Low] |
| 2 | 15243 | 2026-12-18T04:42:43Z | `<sashiko-outbox-276709@kernel.org>` | 3/3 sm8750.dtsi | 1× [Medium] |
| 3 | 15244 | 2026-12-18T04:46:43Z | `<sashiko-outbox-276733@kernel.org>` | 1/3 dt-bindings | 2× [Low] |

原始信 `scripts/mailctl.py show 15242/15243/15244`（BODY.PEEK 只读）；v8 实发记录 = `patches/upstream/m8-mdss-v8-20261213/SENT.md`。

## 2 逐条判读与处置

| # | key | 位置 | 机器人意见 | 核对证据 | 判词 | v9 处置 |
|---|---|---|---|---|---|---|
| 1 | `139c7d8be71da156` | 2/3 [Low] | `devm_reset_control_array_get()` 把 one-shot reset 持有到 unbind（含 exclusive ownership/controller refs） | `drivers/reset/core.c`: `reset_control_put()` 走 `reset_control_array_put()`（1326–1334 行）；`fwnode_reset_control_array_get()` 在 optional 且无 reset 时返回 NULL（1554–1560 行）；v8 用 devm 未 put | **成立** | 2/3 改 `fwnode_reset_control_array_get(dev_fwnode(dev), RESET_CONTROL_OPTIONAL_EXCLUSIVE)` + `reset_control_put(reset)`（恢复 probe 后立即释放）；补 `#include <linux/property.h>` |
| 2 | `4f90ba803e89e79b` | 3/3 [Medium] | 两枚 reset 方案（去掉 RSCC）未经实测；若 RSCC 才是治冷起的关键则 display 间歇坏；且 `qcom,sm8750-mdss` binding 锁 minItems: 2 绑定到未验证名单 | v8 **3/3 commit message 已明写**「That measurement used the three-reset shape that also included RSCC; it has not been repeated for this two-reset shape, and the second reset has not been isolated as a single variable」；3/3 已有 Abel/Dmitry/Konrad 三个 Reviewed-by；`m8-rsc-ownership-20261031.md`：RSCC 非 MDSS 可复位域（vendor DT `sde_cesta`，上游 mdss 无消费者），dispcc `disp_cc_sm8750_critical_cbcrs` 开机保持 RSCC AHB/VSYNC 时钟（`dispcc-sm8750.c:1887-1896`） | **成立（已披露的已知限制，非新缺陷）** | 3/3 diff 不变；commit message 补 RSCC 归属/时钟依据一段并保留「未实测、未单变量隔离」披露；保留三个 Reviewed-by。若维护者要求实测再做 cold POR A/B |
| 3 | `115953183dbce7e2` | 1/3 [Low] | 「Only SM8750 has this second reset」为假：另有 9 个平台 dispcc 暴露 `DISP_CC_MDSS_CORE_INT2_BCR` 与第二 core GDSC | 现树 `grep -rl MDSS_CORE_INT2_BCR drivers/clk/qcom` = 11 文件（eliza/glymur/kaanapali/milos/sm4450/sm8450/sm8550/sm8750/x1e80100 + dispcc0/1-nord）；sm8650/sar2130p 共用 `dispcc-sm8550.c` 的 compatible 分支且 sm8550 头文件已定义 INT2_BCR ⇒ 机器人列 9 个方向正确 | **成立（文案/hardware claim 范围错）** | 1/3 commit message 改写：本系列只转换 SM8750；其他 dispcc 也有第二个 core reset，但 DT 尚未描述、不在本系列；其余平台 schema 继续 `maxItems: 1` |
| 4 | `4c3c49e3b556e34e` | 1/3 [Low] | 漏了 `qcom,sm7250-mdss.yaml` 的 `resets` 限制；引用 mdss-common 的 schema 是 30 个不是 29，commit 里「28 other consumers」差一 | `b1aa862`（drm-msm-next）下 `qcom,sm7250-mdss.yaml` 在树（来自 drm-msm-next-2026-12-08 for v7.5 pull，2026-12-09T03:36Z lore），30 个平台 schema 中无 `resets` override ⇒ 继承共享 1..2；v7.4-base 无该文件（29 个消费者） | **成立（对 drm-msm-next 基线）** | v9 改基于 msm-next `b1aa862`；1/3 新增 `qcom,sm7250-mdss.yaml` `resets: maxItems: 1`；commit message 改为「other 29 consumers」；`dt-doc-validate` 31/31 rc=0 |

## 3 v9 备料与门

目录 `patches/upstream/m8-mdss-v9-20261218/`（4 枚；README/GATES/BASELINE/SEND.conf/SEND.sh 齐）：

- 基线 = drm-msm-next `b1aa862`（本地稀疏树 `~/elden-cache/src/msm-next-probe`，branch `v9`：`eb244a3` / `a015c95` / `a6f9afa`）。
- G1 累积 apply 3/3 ok；G2 claim 4/4 rc=0；G3 checkpatch 3/3 无 ERROR；G5 msg-style 4/4 GREEN；G6 订阅 ok；`dt-doc-validate` 31/31 rc=0（0 字节）；G9 仅既有 narr-WARN。
- 发前 `PREFLIGHT_OK` receipt：`reports/artifacts/send-preflight/m8-mdss-v9-20261218-20261218T055716Z.txt`。G8 频率今天按 `family:m8-mdss` 必红（v8 12-18T04:32Z 实发；同族间隔 ≥2 天），发信日再跑 `send-gate.sh check`。
- 边界：未改已发 `patches/upstream/m8-mdss-v8-20261213/`（含 SENT.md）；未回帖 sashiko；未上机。

## 4 台账

- `versions/bot-review-handled.tsv` 追加 4 行（keys 见 §2）。
- `.pi/pending/ledger.jsonl` `B31` → `state=done`。
- `TASKS/UPSTREAM.md` M8 行更新为 v9 备料待发（指向本报告）。

## 5 两枚 reset 单变量实测方案（未执行；设备被 peer 占用 + 需用户物理 POR）

**结论**：测试平板可以测；缺的是设备档期、用户在现场做真 POR、以及每臂 9–10 发样本（不是硬件不可能）。

A/B 臂（同一内核基线，仅 DT `resets` 不同；`fastboot boot` 零写盘）：

| 臂 | resets | 说明 |
|---|---|---|
| control | `DISP_CC_MDSS_CORE_BCR` | 上游旧单 reset 行为（历史 5/9 STORM） |
| v9 | `CORE_BCR + CORE_INT2_BCR` | 本次待发两枚形态（driver 用数组 API） |
| 可选参考 | `CORE_BCR + CORE_INT2_BCR + RSCC_BCR` | 复现历史三枚形态 |

判据/工具：每次真 POR 后用 `scripts/q28-devprobe.sh` 判三态（GOOD / STORM / NOCARD / NOROUTE）；
`storm_sig ≥1`（`command DMA timeout` / `bonded command DMA failed` / `Failed to initialize panel`）判 STORM；
采样走 `scripts/q28-disp-ab-sample.sh` 或 `scripts/trial.sh --reset por --deploy fastboot-boot --probe q28`。

样本量依据：历史 `only0154` 0/5 vs base 5/9 Fisher 双侧 p≈0.083 **未达显著**；exp 0/10 vs 5/9 p=0.011 才达显著
（`archive/20261219-reports-old/q28-disp-init-ab-20261022.md` §6b）⇒ 每臂至少 9–10 发，三臂共约 27 发真 POR（每发约 2 min，需有人在机旁）。

执行前提：① 设备从 peer 释放；② 用户在现场做断电 + 按键进 fastboot（全局规则 5 物理动作）；
③ 主机侧用当前可启动树叠加 v9 2/3+3/3 构镜像，`fastboot boot` 零写盘。

结果落点：若 v9 两枚臂 0/9–0/10 STORM，把 v9 3/3 commit message 的 “not been repeated for this two-reset shape” 换成实际数字；
若出现 STORM，则两枚形态假设不成立，需回退/重议 RSCC。
