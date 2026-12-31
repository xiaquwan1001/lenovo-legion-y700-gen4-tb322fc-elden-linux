# M8 mdss v8（4 枚 = cover + 1/3..3/3）—— 状态：**备料，未外发，待发/待批（最早 2026-12-18 UTC）**

> 沿革：v8 首版（2026-12-13 16:2x）= 平台侧 `minItems/maxItems: 2`（dt-schema meta 红，作废）；
> r93 L1b = 回 v7 形态（共享 schema 放宽、不加 per-variant 限制；**与 Krzysztof 2026-12-15
> 来信冲突**，作废）；**2026-12-15 r108 lane E** = 处理 Krzysztof 对 v7 1/3 的疑问
> （"Only some? But you change it for everyone. You need to restrict such properties per
> each variants."，USTC 14045/14046，Message-ID `<20261215-married-asp-of-artistry-bc5aed@quoll>`），
> 就地更新本目录（目录未被实发；r93 已用同一先例；改名会让 SEND.conf/SERIES_NAME 与既有引用脱节）。
> 权威口径：`kernel/mainline-next/display-input/reports/m8-krzysztof-r108-20261215.md`、`reports/artifacts/mdss-krzysztof/gates.txt`。
> **零外发 v8、零 git commit（仓库内）、未碰设备、未改 TASKS/INDEX/versions/v7 冻结目录。**

## 1 1/3 的 r108 形态（回答 Krzysztof：per-variant 限制）

设计（schema 实证见 `reports/artifacts/mdss-krzysztof/`）：
`$ref` 在 dt-schema 里是 AND 语义 ⇒ 子 schema 不能把父的 `items` 列表放宽；
共享 schema 必须允许 1..2 枚，然后**每个平台 schema 各自钉住自己的上限/下界**：

- `mdss-common.yaml`：`resets` = `minItems: 1` + 两条通用 description（第二条不写宏名）——
  1 枚或 2 枚合法，2 枚是硬上限（3 枚必拒）。
- 其余 **28** 个 `qcom,*-mdss.yaml` 消费者：在 `properties:` 里各加 `resets: maxItems: 1`
  （每个平台只允许 1 枚，2 枚会被**该平台自己的 schema** 拒掉）。
- `qcom,sm8750-mdss.yaml`：`resets: minItems: 2`（联同父上限 = 恰好 2 枚），example 改两枚 reset。
- 净改动（1/3）：**30 文件，+92 −2**（`git apply --numstat`）。

## 2 四枚件与指纹（2026-12-15 13:5x 现算，`sha256sum`）

| 件 | 字节 | sha256 | 相对 r93 版 |
|---|---|---|---|
| `v8-0000-cover-letter.patch` | 3723 | `796513929104b8226351589944abbd82129e5c293a7f627f87e624ff22890a37` | 重写（说明 per-variant 形态） |
| `v8-0001-dt-bindings-display-msm-mdss-common-describe-additio.patch` | 19118 | `66672fc7d9b76c7e4166719fc20c176a30fdc4feb8161c3a19d11029124b2e81` | **重出**（30 文件） |
| `v8-0002-drm-msm-mdss-reset-all-block-resets-described-in-.patch` | 1644 | `b18c4de8ae7a293bea6120242b6414d88b5aaaf1a6d9509e3c9a9a8700f4803f` | 字节不变 |
| `v8-0003-arm64-dts-qcom-sm8750-describe-the-second-MDSS-bl.patch` | 2324 | `8fd218682d5d349981adb807f9f9a94a833fbdbe820482e544382e46130e2bee` | 字节不变 |

作废件（历史 sha，已不在目录里）：
- v8 首版平台侧 1/3：`88633e5b5e6623ffe805b92420a9b3cc4c58df3fbae692bd7bebc5a4853c94c7`（meta 两处 error）
- r93 v8b 1/3（共享放宽、无 per-variant）：`d788416bc97a4d74fbdca912417866ff9b53f72e8e809e02d4aec1ca30f88f5b`

## 3 门禁读数（2026-12-15 现跑；红就写红）

| 门 | 命令/入口 | 读数 | 判 |
|---|---|---|---|
| G1 apply | `git -C ~/elden-cache/wt/lts-74 apply --check <枚>`（HEAD `06781135f`，v7.4-base 祖先；只读） | 1/3 **0** / 2/3 **0** / 3/3 **0** | ✅ |
| G2 claim | `scripts/patch-claim-check.sh --patch <枚> --tree …/lts-74` | cover/0001/0002/0003 全 `RESULT: PASS (rc 0)` | ✅ |
| G3 checkpatch `--strict --no-tree` | lts-74 树内 checkpatch.pl（stdin） | 1/3 **0E/0W/0C**（281 行）、2/3 **0E/0W/0C**（16 行）、3/3 **0E/0W/0C**（9 行） | ✅ |
| G5 msg-style | `scripts/msg-style-check.py patches/upstream/m8-mdss-v8-20261213/` | cover/0001/0002/0003 全 **OK → VERDICT: GREEN** | ✅ |
| dt meta | `dt-doc-validate -u …/bindings <mdss-common + 29 平台>` | 30/30 **rc=0，0 字节** | ✅ |
| dt 全套 | `make O=/tmp/r108-mdss-out dt_binding_check`（完整 schema 集，5420 example） | 改 example 前：0 条 meta error + `sm8750 resets is too short`（负控）；改后：0 条 meta error，唯一诊断 = `display/imx/fsl,imx-lcdc` 既有噪声 | ✅ |
| dt 数据层正例 | `dt-validate -s processed-schema.json` × 29 个 mdss example dtb | 29/29 **rc=0，0 字节** | ✅ |
| dt 负控① | `sm8650-two-resets.dtb` | `resets ... is too long`，`from … qcom,sm8650-mdss.yaml` | ✅ |
| dt 负控② | `sm8750-three-resets.dtb` | `is too long`（父 2 枚上限） | ✅ |
| dt 负控③ | `sm8750-one-reset.dtb` | `is too short`（子 `minItems: 2`） | ✅ |
| dt 判别点归因 | 父 schema 还原 v7.4-base 单枚上限后跑 sm8750 example | 两枚 `is too long` ⇒ 共享必须放宽 + 各平台必须各自限制 | ✅ |
| 发前门（SEND） | 本轮**未跑**（不发 v8；`send-gate.sh check` 留到发信日） | — | ⏳ |

## 4 发送口径

- **状态：未外发，待发/待批**。最早可行日 = **2026-12-18（UTC）**（r93 §4.2；12-19/12-20/12-21 被别件占键）。
- 发信日入口（不联网、不发信）：
  `bash scripts/send-gate.sh check --series patches/upstream/m8-mdss-v8-20261213 --tree ~/elden-cache/wt/lts-74 --base v7.4-base`
  → 须 `VERDICT: OK` → `send-approval.sh --request` → 用户 `--approve` → `send`（§7 闸）。
- 收件面与 v7 逐字相同（`SEND.conf`，未改）。
- 已就 Krzysztof 来信回信（见 `out/mail-r108-mdss/SENT.md`）；回信**未**发送 v8 补丁。

## 5 未做 / 边界

- 未 `request/approve/send`；未发 v8 任何一枚；未改 `TASKS/**`、`versions/**`、`INDEX.md`、
  `patches/upstream/m8-mdss-v6-20261220/`。
- `BASELINE.tsv` 已按 30 文件（1/3）更新；`SEND.conf` 未改（族名/版本/收件面不变）。
