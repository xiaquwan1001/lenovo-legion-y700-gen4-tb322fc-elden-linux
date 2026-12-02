# M8 mdss **v6**（2026-12-02，**未投递**）

> 触发 = sashiko 对 v5 **1/3、2/3** 的三条 `[Low]`（key `2c078b078e1c3d8c`、`f050f178b116c3ab`、
> `16bf9092bd479170`，后两条是同一结论在重投线程里重复出现）：
> 两枚的 commit message 仍把 0xa000 的 BCR 说成「MDSS core INT2 **interrupt controller**」的复位，
> 与 3/3 已用的说法（dispcc 的第二个 MDSS core 域 = `mdss_int2_gdsc` + `disp_cc_mdss_*1_clk`）矛盾。
> 上一代 = `../m8-mdss-v5-20261114/`（已投）。

## 本版范围（只有两枚，**diff 零变化**）

| 文件 | 相对 v5 的改动 |
|---|---|
| `0001-dt-bindings-display-msm-mdss-common-describe-additio.patch` | 只改 commit message 第一段：去掉「interrupt controller」，改成 SM8750 dispcc 暴露的 `DISP_CC_MDSS_CORE_INT2_BCR`，属 dispcc 用自己的 GDSC（`mdss_int2_gdsc`）与时钟族（`disp_cc_mdss_mdp1_clk`、`disp_cc_mdss_ahb1_clk`…）描述的第二个 MDSS core 域 |
| `0002-drm-msm-mdss-reset-all-block-resets-described-in-DT.patch` | 同上，把「a reset for the MDSS core INT2 interrupt controller」换成同一说法 |

3/3 **未重出**：它已是这套术语（`mdss_int2_gdsc` + `disp_cc_mdss_*1_clk`），diff 与 v5 逐字相同，
且带 Abel Vesa / Dmitry Baryshkov / Konrad Dybcio 三个 `Reviewed-by`（v5 已投，重发只是噪音）。

## 版本号（现查为准）

v5 的 **3/3 Subject 不带版本 token**（`[PATCH 3/3]`，只有 cover 是 `[PATCH v5 0/3]`）。
按「与 3/3 现值对齐」，本目录两枚的 Subject 同样是 `[PATCH 1/3]`、`[PATCH 2/3]`，无 `v6`。
若发送时要显式 v6，只需在每枚 Subject 里插一处 `v6 `（不改 diff）。

## 门禁（本轮实跑）

| 门 | 结果 |
|---|---|
| 树身份 | v5 三枚 / 本目录两枚 + v5 3/3 分别 `git am` 到 v7.3-rc7 `24a19b953e2a3`，**tree 相同** `4881b33b64444e6fd58ebc97b49f5efff29a33ea` |
| 逐枚落树 | 1/3、2/3、3/3 各自 `git apply` 后 `git diff --full-index` 的 sha256 **与 v5 对应枚相同**（e74a6f61…/8e410d40…/a0d48daf…） |
| checkpatch | `--strict --no-tree --no-signoff` 两枚 **0E/0W/0C**（`logs/checkpatch.log`） |
| msg-style | **GREEN**（`logs/msg-style.log`） |

## 已知遗留（**本版按口径未改**）

1/3 的 **diff** 里 binding 那一行的描述仍是 `MDSS core INT2 interrupt controller reset`
（`mdss-common.yaml` 的 items 第 2 条）。本轮口径 = 「diff 零变化」，所以没动；
若要消这条措辞，需另出一枚纯 binding 文字补丁（改 yaml description，`dt_binding_check` 复跑即可）。
