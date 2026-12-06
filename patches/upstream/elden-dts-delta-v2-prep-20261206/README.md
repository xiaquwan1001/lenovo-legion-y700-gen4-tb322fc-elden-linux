# elden DTS delta v2 — 备料（2026-12-06，**未发**）

> 状态：**备料，未发、未 commit 到任何作者分支**。触发条件见 §4；**同日不重投**（频率门），
> 且本项目口径 = **不回 sashiko 机器人线程**（回复只是把 AI 评审变成又来一轮 AI 评审）。

## 1. 为什么要 v2（来源 = sashiko 对 12-06 实发件的 3 条意见）

sashiko-bot 对 `[PATCH 1/1] … describe camera PMIC inputs`（MID `<20261206140441.3420706-2-…>`，
12-06T14:19:43Z）给 3 条：`[Medium]` 占位 regulator 写法、`[Low]` 缺 `Fixes:`、`[Low]` commit message 里残留系列内修订注。
本条 triage（登记在 `versions/bot-review-handled.tsv`，key `bc951d6bce648789` / `65adec3076781e38` / `4b7ea07c46f2f631`）：

| # | 意见 | 判读 | v2 处置 |
|---|---|---|---|
| Medium | 「fabricated always-on supply wiring」：4 个 `vin*-supply` 指向占位 regulator，且 commit message 声称它们都在「已知的 always-on rail」上 | **true-open（文档面真问题，设计面两难）**：同一补丁的 DTS 注释已承认实际输入布线**未文档化**，而 commit message 却断言在已知轨上 ⇒ **内部口径矛盾**。设计面：把 LDO 输入接到占位 regulator 会在 SPMI PMIC 描述后掩盖真实父子关系（后续必须改回），但**不接**则 LDO 使用者的 dummy-regulator 告警与供电路径更少信息 | commit message 与注释统一为「SPMI PMIC 未描述 ⇒ vin* 暂接同一占位 regulator，物理布线未文档化」；**不删** 4 个 `vin*`（删了等于否认 LDO 被使用，且与 v10 评审背景冲突） |
| Low | 缺 `Fixes:` | true-open（机械） | 加 `Fixes: ca0eb21c2777`（**裸 sha**，见 §3 的理由） |
| Low | commit message 残留 `Reported against v9 2/2: …` | true-open（机械） | 从 commit message 删除（这段只对系列内部有意义，不给 git log） |

## 2. 件

| 件 | 说明 |
|---|---|
| `0000-cover-letter.patch` | `[PATCH v2 0/1]`，含 v2 changelog（三段：intro+changes / base+tests+disclosure） |
| `0001-…-describe-camera-PM.patch` | 与已发件 **diff 段逐字节相同**（只改元数据：Subject 加 `v2`、commit message 措辞、`Fixes:`、删系列注） |

## 3. 门禁读数（2026-12-06 本章跑，全绿）

| 门 | 读数 |
|---|---|
| `scripts/msg-style-check.py <本目录>` | **VERDICT: GREEN**（cover 3 段 / 75 列内；patch 2 段 / 最长 75 列） |
| `checkpatch.pl --no-tree --strict`（stdin） | **0 errors**，2 warnings 均为 `Unknown commit id 'ca0eb21c2777'`（`--no-tree` 环境性） |
| `git apply --check`（对 `~/src/qcom-for-next` HEAD `1745cacf888d`） | **rc=0** |
| `dtbs_check` | 未重跑（diff 段与已发件逐字节相同 ⇒ 12-06 那轮 `NEW_DIAG=0`、DTB md5 `50f7cede…` 仍适用；**真发轮必须按纪律重跑**） |
| `dt_binding_check` | SKIP（0 binding 变更） |

**`Fixes:` 为什么写裸 sha 不写引号 subject**：完整 subject 那句 `Fixes: ca0eb21c2777 ("arm64: dts: qcom: sm8750-lenovo-elden: add Lenovo Legion Y700 Gen4")` = 90 列，
本仓 `scripts/msg-style-check.py` 的 75 列硬线判 RED；而**截断引号 subject** 等于写一句不存在的 subject（比不写更糟）⇒ 取裸 sha
（checkpatch 与 msg-style 双绿：0 errors / GREEN）。若维护者要求补全引号 subject，需同时放宽 msg-style 的 trailer 列宽（属工具 lane，不在本备料里改）。

## 4. 触发条件（不满足就不发）

1. 维护者（Bjorn/Konrad）对已发的 1/1 明确要求修订；**或**
2. 已发件被标 `changes-requested` / 被拒；**或**
3. 上游出现「占位 regulator 写法必须改」的通用口径（例如 wl2868c binding 明确要求）。

任一触发时：`cp ../elden-dts-v10-delta-20261205/SEND.sh .`（把 `SERIES` 改成新目录名）→ 重跑 §3 四门 →
`send-approval.sh --request` → 用户批准 → `send-preflight.sh`（`--tree ~/src/qcom-for-next --base for-next`）→ `SEND.sh --send`。
**发布时不得与其它内核投递同一 UTC 日**（键：`kernel.org`/`linux-arm-msm`/`linux-kernel`/`devicetree`/`family:elden-dts`）。

## 5. 未发声明

本目录 **零外发**：无 `SENT.md`、无 `logs/sent-*`、无 SEND.sh（防止误发）；`send-approvals.tsv` 里**没有**本目录的行。

## 6. 它是独立补丁，不是 v10 的回帖（2026-12-06 第三十八轮裁定，投 v2 时必须写进 cover）

实发线程 `20261206140441.3420706-1` 里没有任何 `In-Reply-To` 指向 v10 的 cover ⇒ patchwork 会按**新 `1/1` 系列**记
（系列 `1233413`），维护者在 patchwork 上看不到 v10 上下文。判决 = **接受这个事实**，不重开线程重投，改为在 v2 的 cover 里补一句：
「This is an incremental patch on top of the already-applied `ca0eb21c2777`; it is standalone, not a v10 follow-up.」
（一句话，不写沿革；符合风格门。）
