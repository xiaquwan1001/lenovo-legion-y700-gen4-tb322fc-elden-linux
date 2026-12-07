# r55 lane A — 回应 Konrad「LLM 啰嗦注释」批评 + 我方啰嗦面自查（2026-12-08）

> 派工单 = `.pi/plans/2026-12-08-第五十五轮/PLAN.md`（lane a / 判据 A）。
> 触发原文 = `out/gitlab-20261208-r53/mail-11073-konrad.eml`："Your LLM keeps generating overly chatty comments again and again. Please tune it."（lore 已归档，`elden-dts-v10-delta` +4618 B）。
> **零外发声明：本轮未发送任何邮件/评论/MR，回信稿仅为草稿，须经 `scripts/send-approval.sh --request` 放行后才可发。本轮不改任何补丁本体，以下全部是建议。**

## 1. 回信稿要点（全文 = `out/mail-20261208-r55/konrad-style-reply-draft.md`，**664 字符** ≤ 900）

结构：① 一句承认（"Fair point, no argument"），不辩解；② 具体改动声明——点名 elden delta 那条 6 行注释将压成一行 + 机械扫描其它在飞系列又命中 7 处，将在下次投递前同口径处理（**措辞用 "goes down … in the next posting"，不声称本轮已改**——判据 A 的「没真改就不说已改」）；③ 采纳他「学 LKML 近期风格」的建议一句；④ AI 披露沿用既有口径 "written by me and reviewed by my coding agent (pi)"，并承认把住 terse 关是我（作者）的责任。

## 2. 自查清单（机械扫描，按「再发一次就会被打回」优先级排序）

覆盖面：`elden-dts-delta-v2-prep-20261206`（最新 delta 版）、`wcn7861-bt-v5-prep-20261208`、`aw86927-v5-prep-20261207`、`m8-mdss-v6-20261202`（已发 12-02）、`qcom-camss-sm8750-v6-20260721`（**外部件**，作者 Hangxiang Ma，仅作模式参照）。共 **8 条**，其中 **6 条属于准备再发的系列**（P0–P3）。

| # | 位置 | 现行文本摘录 | 建议 | 为什么会被点名 |
|---|---|---|---|---|
| **1** | `patches/upstream/elden-dts-delta-v2-prep-20261206/0001-arm64-dts-qcom-sm8750-lenovo-elden-describe-camera-PM.patch:36-44`（diff 内注释块） | `/* Always-on input rail of the camera PMIC: VSYS (control logic and the four LDO inputs). … standing in for those rails; the board's actual input wiring is not documented in the sources this file derives from. */`（6 行） | **删成一句**：`/* Placeholder for the camera PMIC inputs not described upstream yet. */` 之类；「sources this file derives from」这种出处说明是写作过程元信息，不属于设备树 | **这就是 Konrad 点名的那枚补丁**；注释把 commit message 又写了一遍，还加了一句对读者毫无动作价值的溯源说明。v2 备料只改了 commit message、没动这段 —— **再发必然再被打** |
| **2** | 同上 `:8-17`（commit message 正文第 1 段，15 行） | `The binding keeps vin12/vin34/vin5/vin7-supply optional, but only because a board need not describe an input whose outputs it does not use; this board uses LDO1, LDO2, LDO3, LDO4, LDO5 and LDO7, so VIN12, VIN34, VIN5 and VIN7 are now declared. … the comment on that placeholder now says which pins it stands in for and which inputs it feeds. VIN6 is left out together with LDO6, …` | **压缩到 2–3 句**：保留「补了 4 路输入、接到既有 placeholder、VIN6/LDO6 未引出」三个事实；删掉对 binding 可选性语义的复述（binding 自己写了）和「the comment on that placeholder now says…」这种自我描述 diff 的句子 | 把 diff 逐行翻译成散文 + 解释 diff 解释自己的部分；典型 AI 排比 |
| **3** | `patches/upstream/wcn7861-bt-v5-prep-20261208/0001-dt-bindings-bluetooth-qcom-wcn7850-bt-add-WCN7861-fallback.patch:16`（commit 正文） | `dt_binding_check passes on qcom,wcn7850-bt.yaml with the pairing in the example.` | **整句删** | 「我跑过测试且通过」的叙述性句子：上游默认你跑过；跑挂了才需要说。占字符、零信息 |
| **4** | 同上 `:9-13` | `without it the driver would pick the WCN7850 default images hmtbtfw%02x.tlv and hmtnv%02x.bin, and btqca.c prepends the directory prefix itself, so the property holds bare file names` | **压成一句**：`firmware-name is required: without it the driver loads the WCN7850 defaults.`；btqca.c 前缀拼接机制是驱动内幕，binding 维护者不需要 | 解释另一文件（btqca.c）的实现细节 —— 与本 binding 改动只有间接关系，是「写给自己看的调研笔记」残留 |
| **5** | `patches/upstream/aw86927-v5-prep-20261207/v5-0005-Input-aw86927-handle-the-AW8693X-play-and-boost-regi.patch:39-44`（新增代码注释） | `/* On AW86937/AW86938, AUTO_BST remains at bit 4 of PLAYCFG3 while bit 2 is BRK_BST_MD. Playback is stopped by … unlike AW86927's explicit STOP bit. */`（4 行）+ commit 正文 `:8-21` 把同一套寄存器语义又写了一遍 | **二选一**：寄存器语义细节留在 commit message（为什么这么改），代码注释压成 `/* AW8693X: bit 2 is BRK_BST_MD, keep clear during RAM playback. */` 一行；或反之，不要两处全文重复 | commit message 与代码注释**逐句重复** —— Konrad 说的 "again and again" 的另一种形态：同一信息在一封邮件里出现两遍 |
| **6** | `patches/upstream/aw86927-v5-prep-20261207/v5-0006-Input-aw86927-stop-playback-over-suspend-close-and-s.patch:55-57`（play() 里新增注释） | `/* Ignore new effects while the chip is parked in standby (suspended) or while nobody has the device open: a queued effect would either fail or restart playback that close() already stopped. */` | **删或压成半行**：紧跟的 `if (READ_ONCE(suspended) || !READ_ONCE(enabled)) return 0;` 已把「何时忽略」说清；只有「为什么（restart after close）」值得留半句 | 行内注释复述紧接着的两行代码；同一补丁里另外 3 处块注释（close()/devres/INIT_WORK）信息密度合格，**不必动**，避免一刀切 |
| **7** | `patches/upstream/m8-mdss-v6-20261202/0002-drm-msm-mdss-reset-all-block-resets-described-in-DT.patch:5-16`（已发，供下版参考） | `…on SM8750 the second one, DISP_CC_MDSS_CORE_INT2_BCR, belongs to the second MDSS core domain that dispcc describes with its own GDSC (mdss_int2_gdsc) and its own clock family (disp_cc_mdss_mdp1_clk, disp_cc_mdss_ahb1_clk, ...)…` + `Devices without a reset in DT are unaffected, and for devices describing a single reset the assert/deassert sequence is unchanged.` | 前半段缩成一句（细节 1/3 的 binding patch 已写）；**删「Devices without a reset in DT are unaffected…」整句** | 枚举时钟名把 1/3 的内容复述一遍；「对其它平台无影响」的安抚句是 padding，Reviewer 自会看 diff |
| **8** | `patches/upstream/qcom-camss-sm8750-v6-20260721/v6-0005.diff:171-182 与 :191-202`（**外部件，不可改动**，仅记录模式） | `/* CSID Lites in v980 follow the legacy way of a combined RUP and AUP commands … */` 与 `/* CSID Fulls in v980 split AUP and RUP commands … */` 在两个宏定义处**逐字重复**两次 | 无（他人工件）；作为**反面模式样例**记入：同一注释块被复制粘贴到多处 ⇒ 机检可查「相同注释文本出现 ≥2 次」 | Qualcomm 自己也犯；若我方后续基于该树出件，别把这种重复带进来 |

**统计**：8 条中 P0=1（#1，Konrad 已点名的那枚）、准备再发系列命中 = **6 条**（#1–#6；#7 已发、#8 外部）。Top-3 必删 = #1（elden 6 行注释块）、#2（elden commit 15 行叙述段）、#3（wcn7861 测试叙述句）。

## 3. 可机检的模式建议（不改 `scripts/msg-style-check.py`，仅建议；现查其现状 = 只读 `---` 前的 commit message，75 列/段数/空话词，**不看 diff 内注释**）

| 建议规则 | 判据 | 命中上面哪条 |
|---|---|---|
| **R1 diff 注释长度门** | 对 `^\+` 行中新增的块注释（`/*`…`*/`），按文件聚合连续注释行数；`.dts/.dtsi` 里 ≥4 行、`.c` 里 ≥5 行判 warn（≥7 判 red），除非注释含数字寄存器/偏移引用 | #1、#5 |
| **R2 注释-commit 复述检测** | 提取 commit message 与新增注释的词袋（去 stopword），重叠率 > 0.6 判 warn | #5、#1↔#2 |
| **R3 测试叙述句** | commit 正文匹配 `(dt_binding_check\|checkpatch\|dtbs_check\|build(ing)? (the )?kernel) (passes\|passed\|passes with\|is clean)` 判 red（失败才值得写） | #3 |
| **R4 跨文件实现复述** | binding/DT commit 正文出现 `drivers/` 内符号名（如 `btqca.c`）判 warn | #4 |
| **R5 「无影响」安抚句** | 正文匹配 `unaffected\|no (functional )?change(s)? for\|unchanged for` 判 warn（聚合，不单条红） | #7 |
| **R6 重复注释块** | 同一补丁内归一化后的注释文本出现 ≥2 次判 warn | #8 |

R1/R3/R5 是纯正则、当轮可加；R2/R4/R6 需要小解析器，建议排到工具 lane。

## 4. 口径与纪律

- 披露口径：沿用已发的 "written by me, reviewed by my coding agent (pi)"，未造新口径。
- 本轮**未发送**任何东西；回信稿发出前需走 `.pi/AGENT-OPS.md` §7 的 `send-approval` 闸。
- 未改任何补丁本体、未改 `scripts/msg-style-check.py`、未碰 `TASKS/` 与 `versions/`。
