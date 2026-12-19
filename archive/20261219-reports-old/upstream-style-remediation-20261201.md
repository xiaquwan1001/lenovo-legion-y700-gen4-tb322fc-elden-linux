# 上游风格整改（实测驱动）：5 个未投系列 commit message / cover 全绿（2026-12-01）

> 输入 = `archive/20261219-reports-old/upstream-style-audit-20261201.md`（注：任务文本里写「文件名应为 20261201」，
> 现库内实况相反：**审计文件名是 20261201、无 20261201 版**，`ls reports/ | grep style` 复核；
> 本报告按任务文本的落名 `upstream-style-remediation-20261201.md` 落盘）。
> 机器门 = `scripts/msg-style-check.py <series-dir>`；diff 零变化验证法见 §3。

## 1. 选点表（≤6，硬规：只选未投备料 / 必出 vN+1）

| # | 系列 | 状态判据（README/台账现查） | 选中理由 |
|---|------|------------------------------|----------|
| 1 | `patches/upstream/nt36536-ts-20261201/` | README 首行「**未投递**（已备 6/7 枚）」 | 未投备料，等 linux-input 固件答信即投 |
| 2 | `patches/upstream/board-dts-conformance-20261201/` | README「**draft only — 不投递、不 commit**」 | 未投备料（T82 诊断安全子集），投前必过风格门 |
| 3 | `patches/upstream/aw88461-20261201-v3/` | README「dry-run 全绿，按『默认允许+发完报备』投递」 | 备好待发（v3 答 sashiko 第 6 条） |
| 4 | `patches/upstream/elden-dts-v12-20261201/` | README「**未投递**、未 commit」 | v12 备料，随板 DTS 系列走 |
| 5 | `patches/upstream/ath12k-bdf-20261201/` | 无 README/SENT.md（新建未投）；patch 自标 DRAFT | 未投备料；虽 self-declare「not for upstream as-is」，仍是唯一 BDF 线候选，先改绿备用 |

**未选（并说明）**：
- Top-10 里 `wl2868c-v5`、`m4-camss-*-v3`、`m6-b5-v2`、`m3-dwc3-v7`、`dwc3-v9..v15` 均为**已投历史代次**（后续 vN 已投或已 superseded），改了无处发 → 不动；
- `dsi-phy-muxes-v2`：M6 已裁决**不发 v4**（零代码改动、trailer 已在维护者手里，`TASKS/UPSTREAM.md` §7 M6 行）→ 不属「必出 vN+1」；
- `coresight-moduletable-20261127`、`sm8750-tnoc-periphid-20261127`：v1/v2 **均已投**（SENT.md 3×250，2026-11-27）→ 不动，仍记为「下次投递前红系列」（见 §5）；
- `charger-icl`、`kaanapali-tnoc`：已裁决作废/superseded，不投。

## 2. 逐系列 before/after

判定 = `python3 scripts/msg-style-check.py <dir>`（rc=0 绿 / rc=1 红）。

### 2.1 nt36536-ts-20261201（6 patch，未投）
- **before**: rc=1 —— 0003 最长 77 列（2 行超）、0005 最长 76 列（2 行超）、0006 最长 77 列（1 行超）。
- **after**: **rc=0 GREEN**。仅对 3 枚正文**重新断行**（7/5+2/1 行），事实、trailer 全保留。
- 行数/字数：0003 正文 8→10 行（≤20 达标）、0005 11 行不变、0006 3 行不变；全部 ≤75 列。

### 2.2 board-dts-conformance-20261201（5 patch，draft）
- **before**: rc=1 —— 0001（26 行/134 列/5 段）、0002（56 行/142 列/6 段）、0003（27 行/128 列/5 段）、0005（6 段）。根因：①正文冗长多段；②**这 4 枚原本缺 `---` 撕裂行**，导致 diff 段被当正文计入长度。
- **after**: **rc=0 GREEN**。0001/0002/0003：压缩合并段落（删复述、并段，证据与 `Found while auditing...` 事实保留）+ **补 `---` 分隔行**；0005：单行 subject（原两行折行被 checker 计为段落）+ 6 段并 3 段 + 补行。0002 的 diff 内 >75 列 yaml 行属 binding 文本本体，不算正文，不动 diff。
- 0001 26→10 行、0002 56→12 行、0003 27→9 行、0005 19→14 行，均 ≤3 段。

### 2.3 aw88461-20261201-v3（cover + 2 patch，未投）
- **before**: rc=1 —— cover 53 行（>30）/9 段（>3）；且缺 `---` 撕裂行（shortstat 被计入）。
- **after**: **rc=0 GREEN**。cover 重写为 3 段 30 行：①系列做什么（PID 0x2308 / ACF / 无 VCALB 备份 / reset GPIO 强制等事实全保留，**删掉「Lenovo TB322FC (SM8750) tablets」产品名叙事**）；②v3+v2 版本变更压缩为一段连续 prose（TXEN/volume 1023、park 不锁错、ACF/I2S 重放、fatal 故障集、Music profile、SYSST 校验、SND_SOC_ALL_CODECS 逐条保留）；③AI 披露块原文保留 + `Qianhui Xu (2):` 分工列表。补 `---`。

### 2.4 elden-dts-v12-20261201（1 patch，未投备料）
- **before**: rc=1 —— 22 行（>20）/6 段（>3）；两行 subject 折行被计段。
- **after**: **rc=0 GREEN**。单行 subject；6 段并 3 段（binding 事实、dtbs_check 诊断原文、dummy regulator 回落、vreg_l1f_0p88/vdda-phy-supply no-op 论证、draft status 与互斥关系全保留）。板名（sm8750-lenovo-elden）在 board DTS 里合法，保留。

### 2.5 ath12k-bdf-20261201（1 patch，未投 DRAFT）
- **before**: rc=1 —— 30 行（>20）/6 段（>3）。
- **after**: **rc=0 GREEN**。压成 3 段 20 行：API2 精确名/fallback 名链、strlen+memcmp 匹配与 ath12k-bdencoder 改名证据、WCN7850/X1E80100 lore 引用（`0c08df2f-…@oss.qualcomm.com`）全保留；DRAFT 声明并入末段；`Signed-off-by: draft only, not signed for submission` 原样保留（trailer 位）。产品名命中：PEACH 是 ath12k board ID（hw 档案标识，非营销名，不在 PRODUCT_NAMES），subject 必须保留。

## 3. diff 零变化验证

- **抽样全量证明（nt36536 系列）**：源 commit 全在 `wt/nt36536-20261201`（7.4-rc5 @ `fe6ff8d5d675c`）。对 6/6 枚用 `git format-patch -1 --stdout <commit>` 重生成原件，提取 `diff --git` 起的 diff 段与现文件逐一比较：**6/6 MATCH（逐字节相同）**。
- `git diff --no-index --stat`（原件 vs 现件，0003）：`1 file changed, 7 insertions(+), 5 deletions(-)` —— 抽查 delta 全部落头文本（subject 折行 + 正文断行），diff 段 0 变化。
- 其余系列的改法同类：只动 message / cover 文本 + 插 `---` 撕裂行（撕裂行在 diff 之前，`git apply` 把它当 message 边界，不影响补丁本体）。
- 每枚 `git apply --check` 见 §4。

## 4. 验证记录（Verify ①–⑤）

① **git apply --check 全干净**：
- nt36536 6/6：`/tmp/nvt-style`（fe6ff8d5d675c 干净 worktree）顺序 check+apply 全 OK（系列有依赖须顺序）；
- board-dts 0001–0004：`/tmp/t82-stylecheck`（pristine v7.3.6-base `41f5cbb1b`）4/4 OK；0005（elden DTS）：`/tmp/bdfk-check`（含 sm8750-lenovo-elden.dts 的 7.3.6 树）OK；
- aw88461 0001/0002：`/tmp/nvt-style` OK（cover 无 diff，`git apply` 对其报「无合法补丁」属预期）；
- elden-dts-v12：`/tmp/bdfk-check` OK；ath12k-bdf：`/tmp/bdfk-check` OK（gate 树同 `archive/20261219-reports-old/t83-bdf-kernel-prereq-20261201.md` §70）。

② **msg-style-check 前后**：见 §2，5/5 rc=1 → rc=0。

③ diff 零变化：见 §3。

④ `bash scripts/check-doctor.sh --fast` → **FAIL=0 WARN=0**（exit 0）。

⑤ `git status --porcelain`：本轮只有 2 个 `M`（ath12k-bdf、elden-dts-v12 patch）+ 8 个**既有** `?? reports/artifacts/send-preflight/*`（非本轮产物）。⚠️ **nt36536 / board-dts / aw88461 三系列的修改未显 `M`**：仓库存在**并发会话在 21:54–22:00 连续 commit**（reflog：「上游风格专项 + 发信前人工核对闸」`018710013` 等），本轮对这三个系列的编辑被那次 commit 扫入（已核对 `git show HEAD:<patch>` 与盘上内容一致 = 我的整改文本）。本轮自身**未执行任何 commit**。

## 5. 不能改的与「下次投递前还剩的红系列」

- **不能改（已投在飞/历史代次）**：`coresight-moduletable-20261127`（v2 已投，cover 27 行/89 列/8 段仍红）、`sm8750-tnoc-periphid-20261127`（v1 已投，cover 9 段仍红）、`dwc3-v17`（已投，cover 97 行/14 段最重）、`battmgr-sdp-20261129-v17`（已投，仅 `Tested on Lenovo Legion Y700 Gen4 (TB322FC)` 实测行 warn）、`m2-2026-10-13`、`q28-dispcc-2026-10-22`、`m3-dwc3-v7`、`wl2868c-v2..v6`、`dsi-phy-muxes-v2`、`m4-camss-*-v3`、`m6-b5-v2`、`m6-dsi-pll-v2-sent`、`novatek-nt36536-panel-v1/-v2`、`m6-dsi-phy-v3` 等已投件。
- **下次投递前红系列（按会在飞计）**：若上述已投系列任何一个出 vN+1（最可能：dwc3 若再 rebase、battmgr 若答审、coresight 若被要求 v3），**重投前必须按本报告同法重写 cover/commit msg**——尤其 `dwc3-v17` 型 97 行 cover（Konrad 判据直接命中）与 wl2868c/m2 型驱动 prose 产品名。备料侧本轮已清零：**5/5 未投系列全绿**。

## 6. 残留风险

1. 并发 commit 会话把本轮部分文件改动带入其 commit，台账归属需父代理裁决（§4⑤）。
2. board-dts 系列的 `---` 撕裂行为后补（原文件缺失）；`git am`/`git apply` 均验证通过，但若该系列后续用 `b4`/patatt 管线，建议投前再跑一次 `b4 am --check`。
3. aw88461 cover 的 v2 变更由 bullet 压成连续 prose，信息逐条保留但可读性略降；若 reviewer 追问可指回 v2 邮件原文。
4. ath12k-bdf 自标 NOT-for-upstream：绿门只保证「若投」的文本质量，不改变其 BSP 定位与固件侧前置。
