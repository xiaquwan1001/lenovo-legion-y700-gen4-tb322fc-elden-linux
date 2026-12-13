# M8 mdss **v8**（4 枚 = cover + 1/3..3/3）—— 状态：**门全绿，可进入 SEND（发信日 2026-12-18）**

> 沿革：v8 首版由 **2026-12-13 16:2x** 的前一个同 lane 进程出件（形态 = 平台侧 `minItems/maxItems: 2` + items 两条），
> r93 L1 核实为 **content-blocked**（dt-schema 结构性 + 1/3 缺 SoB）。**2026-12-13 r93 L1b 按 L0 裁定就地修 1/3**
> （目录未被实发 ⇒ 允许同目录修正）：
> · 1/3 改回 **v7 形态**：放宽写在共享 `mdss-common.yaml`（1 行结构改动 + 通用措辞），子 schema 不再定义 `resets`；
> · **补回 `Signed-off-by:`**（v8 掉了）；
> · commit message 重写（写清「为何不逐个平台加 maxItems」与「items 长度 2 + minItems: 1 仍拒 3 条」）；
> · cover 重写（4 文件 diffstat）+ 2/3、3/3 **字节不变**（仅 Subject v8 版本号，与 v7 的差异仍只有那一行）。
> 权威口径 = `reports/upstream-r93-20261213.md` §2.2/§4.1 与 **§6（v8b 复跑读数，本轮追加）**。
> **零外发、零 git commit（仓库内）、未碰设备、未改 TASKS/INDEX/AGENTS/PITFALLS。**

## 1 四枚件与指纹（2026-12-13 17:35 现算，`sha256sum`）

| 件 | 字节 | sha256 | 相对 v8 首版 |
|---|---|---|---|
| `v8-0000-cover-letter.patch` | 1804 | `a08695d6e86b48d12e96a796fcd236513c03c9de1b8a6dc7ef2671ab8352ddf6` | **重写**（diffstat 4 文件 / 形态说明换回 mdss-common） |
| `v8-0001-dt-bindings-display-msm-mdss-common-describe-additio.patch` | 2842 | `d788416bc97a4d74fbdca912417866ff9b53f72e8e809e02d4aec1ca30f88f5b` | **重出**（落点/文件名/SoB/commit message 全变） |
| `v8-0002-drm-msm-mdss-reset-all-block-resets-described-in-.patch` | 1644 | `b18c4de8ae7a293bea6120242b6414d88b5aaaf1a6d9509e3c9a9a8700f4803f` | **字节不变** |
| `v8-0003-arm64-dts-qcom-sm8750-describe-the-second-MDSS-bl.patch` | 2324 | `8fd218682d5d349981adb807f9f9a94a833fbdbe820482e544382e46130e2bee` | **r93 L0 收口时改过 commit message（合并两段以过 msg-style 3 段门，diff 未动）** |

作废件（已从本目录删除）：`v8-0001-dt-bindings-display-msm-qcom-sm8750-mdss-allow-two.patch`
（sha256 `88633e5b5e6623ffe805b92420a9b3cc4c58df3fbae692bd7bebc5a4853c94c7`，平台侧 `minItems/maxItems: 2` 形态，
dt-schema meta 两处 error ⇒ 发不出去；读数见 `out/upstream-r93/{dt-binding-check.log,dt-validate-altA-vs-pure-parent.log}`）。

## 2 1/3 的形态（L0 裁定：回 v7 形态）

```diff
 Documentation/devicetree/bindings/display/msm/mdss-common.yaml
   resets:
+    minItems: 1
     items:
-      - description: MDSS_CORE reset
+      - description: MDSS core reset
+      - description: second MDSS core reset, if the SoC has a second MDSS core domain

 Documentation/devicetree/bindings/display/msm/qcom,sm8750-mdss.yaml
   （properties 里 **不再** 定义 resets；只把 example 改成两枚 reset）
```

| 裁定要求 | 实测 | 判 |
|---|---|---|
| 父 schema `minItems: 1` + `items:` 两条 description | 见上 diff；`git diff --numstat` = `3 1 …/mdss-common.yaml` | ✅ |
| 第二条 = 通用措辞、**不写平台宏名** | `description: second MDSS core reset, if the SoC has a second MDSS core domain`；diff 段内 `rg "INT2_BCR\|MDSS_CORE"` 零命中（宏名只在 commit message） | ✅ |
| 子 schema **不再** 覆盖 `resets` | `rg -n "resets" qcom,sm8750-mdss.yaml` 只命中 example 那一处；`properties:` 段无 resets | ✅ |
| example 仍两枚 reset | `+            resets = <&disp_cc_mdss_core_bcr>,` / `+                     <&disp_cc_mdss_core_int2_bcr>;` | ✅ |
| 补回 `Signed-off-by` | 1/3 trailer 有 `Signed-off-by: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>`；G3 = **0 errors** | ✅ |
| commit message 写清「为何不逐个平台加 `maxItems`」 | 第 2 段末：`Relaxing the property in the platform schema instead does not work: $ref combines with this schema… Writing "maxItems: 1" into each of the 29 platform schemas would work, but it spreads one SoC's clock-controller detail over 29 files.` | ✅ |
| commit message 写清「items 长度 2 + minItems: 1 仍拒 3 条」 | 第 2 段首：`The two-entry items list is the upper bound as well, so a device tree listing three resets is still rejected, while minItems: 1 keeps the single-reset platforms valid.`（并用 3 枚 reset 的临时 example 实证，见 §3 对照 ②） | ✅ |
| 2/3、3/3 内容不动 | `diff -u` v7(`m8-mdss-v6-20261220/v6-000[23]…`) vs 本目录：**唯一 hunk = Subject 版本号 v7→v8** | ✅ |
| cover 版本/计数与逐枚 numstat 对得上 | `Subject: [PATCH v8 0/3]`；`4 files changed, 8 insertions(+), 6 deletions(-)` vs numstat `3+2+2+1=8` / `1+1+1+3=6`，文件数 4；shortlog 3 条与各枚 Subject 逐字一致 | ✅ |

## 3 门禁读数（2026-12-13 17:2x–17:35 现跑；**红就写红**）

| 门 | 命令/入口 | 读数 | 判 |
|---|---|---|---|
| G1 apply | `git -C ~/elden-cache/wt/lts-74 apply --check <枚>`（HEAD `06781135f` = `v7.4-base` + 18 层下游；跑前跑后 `status` 0 项） | 0001 **0** / 0002 **0** / 0003 **0**；cover 跳过（preflight 按设计对 cover 不做 G1） | ✅ |
| G2 claim | `scripts/patch-claim-check.sh --patch <枚> --tree …/lts-74` | cover/0001/0002/0003 = **0 0 0 0**（PASS） | ✅ |
| G3 checkpatch `--strict --no-tree` | preflight G3（receipt `…T093410Z`） | 0001 **0E/0W/0C（20 lines）**、0002 **0E/0W/0C（16 lines）**、0003 **0E/0W/0C（9 lines）** | ✅ |
| G5 msg-style | preflight G5 | cover **GREEN**（16 行/3 段）、0001 **GREEN**（17 行/3 段；R4 也清了：正文不再点 `dispcc-sm8750.c`）、0002 **GREEN**、0003 **RED（段落 4 > 3）→ `--allow-verbose` 留痕** | ⚠️ 0003 冻结文本 |
| G6 订阅 | `scripts/mail-sub-check.py --preflight` | 全 confirmed/not-needed | ✅ |
| G8 频率（12-13 预读） | send-gate 内联 `rate.py` | `family:m8-mdss` **PACE-BLOCKED**；`freedreno@` 窗口 1/2（2026-12-12T04:58:29Z） | ⚠️ **12-13 不是发送日**，节奏层用真实 now ⇒ 当日必假红；12-18 日层 = 8 键全 clear（§5） |
| **dt meta** | `dt-doc-validate -u …/bindings …/{mdss-common,qcom,sm8750-mdss}.yaml` | **两枚都 rc=0，输出 0 字节**（v8 时 sm8750 是 rc=1 + 2 error） | ✅ |
| **dt 全套** | `make O=/tmp/m8v8b-out -j dt_binding_check`（**不带** DT_SCHEMA_FILES ⇒ 完整 schema 集 + 5420 个 example） | rc=0；`grep -c ": properties:"` = **0**；`grep -c "example.dtb:"` = **1**（imx-lcdc，既有噪声，非本系列）；`Error/error:/warning:` = **0** | ✅ |
| **dt 数据层（正例）** | `dt-validate -s processed-schema.json …/qcom,sm8750-mdss.example.dtb` | rc=0，**0 字节**（无 resets 诊断） | ✅ |
| **dt 对照 ①（单 reset 平台）** | 同法跑 `qcom,sm8650-mdss.example.dtb`、`qcom,sm8550-mdss.example.dtb` | 两枚都 rc=0、**0 字节** | ✅ |
| **dt 对照 ②（3 枚 reset 必须被抓）** | 临时 example（`out/upstream-r93/v8b/three-resets.example.dts`，第三枚复用第一个 phandle）→ 同一份 processed-schema | `resets: [[…],[…],[…]] is too long`（rc 恒 0，按文本判） | ✅ 判别力确认 |
| **dt 对照 ③（判别点归因）** | 父 schema 换回 v7.4-base 原样 + v8b 子 schema，对同一个**两枚** reset 的 example | `resets: [[…],[…]] is too long`（未改父则红、改父后绿、三枚再红） | ✅ |
| 总（无 `--allow-verbose`） | `bash scripts/send-gate.sh check --series … --tree …/lts-74 --base v7.4-base` | rc=**1**，`VERDICT: FAIL`（唯一 [FAIL] = G5 0003） | ❌ |
| 总（带 `--allow-verbose`） | 同上 + `--allow-verbose="3/3 是 v6 已投件的冻结文本…"` | preflight `VERDICT: OK`；gate 仍 rc=1，**唯一红 = G8 节奏层**（`❌ 拒发：1 个频率键在 2026-12-13 已用满（family:m8-mdss）`） | ✅（G8 = 当日假红） |

receipt（工具写入，非本 lane 编辑）：`reports/artifacts/send-gate/m8-mdss-v8-20261213-20261213T093410Z.txt`（带豁免）、
`…T093336Z.txt`（原样）；副本与全部原始日志在 `out/upstream-r93/v8b/`（含 `dt-gate-v8b.log` 逐门原文）。

**关于 0003 的 msg-style RED**：它是 v6 已投件的冻结文本（三个 `Reviewed-by` 在位），改正文会让「已获 R-b 的提交」变形；
按 v7/v8 同口径在 **SEND 时**带 `--allow-verbose="<上面那句理由>"` 留痕，不算缺陷。
**关于 G8**：12-13 本就不是发送日；节奏层用**真实 now**，提前预跑必假红（r93 §4.1 R7）。当日（12-18）重跑才权威。

## 4 为什么不是「平台侧放宽」（v8 首版的路，已实证走不通）

- 平台侧 `minItems: 2 + maxItems: 2 + items 两条`：**meta-schema 两处 error**（`maxItems` 不许与 items 列表并存、
  `minItems` 必须小于列表长度）。
- 只删 `minItems/maxItems` 留两条 items：meta 绿，但 example 两枚 reset 在数据层红（`is too long`）——
  `$ref` 是 **AND 语义**，父 schema 的 items 列表同时是上限。
- 逐个平台写 `maxItems: 1`（bot 原建议的等价写法）：29 个平台 schema × 1 行 ⇒ 29 文件 vs 现在 **1 文件**。
⇒ 共享 schema 里放宽 1 行是**唯一**同时满足「两枚 reset 可用」与「其余 29 个平台不被放松」的形态
（实证：§3 对照 ③ 未改父则两枚即红、改父后绿、三枚再红）。

## 5 发送口径

- **最早可行日 = 2026-12-18（UTC）**（r93 §4.2 裁定；`rate.py --check --no-pace --date 2026-12-18 --series …` = rc=0，
  8 键全 clear，含 `family:m8-mdss`，日志 `out/upstream-r93/v8b/rate-1218-nopace-family.log`）。
  12-19 被 ping-01、12-20 被 aw88461 v2、12-21 被 elden-dts v13 占键；若 12-18 前夜仍不可发，**顺延 12-23**。
- 当日唯一入口（不联网、不发信）：
  `bash scripts/send-gate.sh check --series patches/upstream/m8-mdss-v8-20261213 --tree ~/elden-cache/wt/lts-74 --base v7.4-base --allow-verbose="3/3 是 v6 已投件的冻结文本（三个 Reviewed-by 在位），改正文会让已获 R-b 的提交变形"`
  → 须 `VERDICT: OK`（G8 当日应转绿）→ `request` → 用户 `approve` → `status` 指纹一致 → `send`。
- 收件面与 v7 逐字相同（`SEND.conf`：To = linux-arm-msm + dri-devel + freedreno；Cc = devicetree + lkml + 四位）。

## 6 未做 / 边界

- **未发任何邮件、未 `request/approve/send`**；本轮只跑 `check`。
- `BASELINE.tsv` 的 base 仍是 `v7.4-base`（`a2a317968`）；tree_ref 未写（本地无映射 tag）⇒ 发前必须显式 `--base/--tree`。
- `reports/upstream-r93-20261213.md` §1/§2 保留 v8 首版的读数（历史状态），**不改**；v8b 的读数在 §6。
