# `m8-mdss-v6` 两条 sashiko 处置 + 批量机检吞条目的工具缺陷（2026-12-03）

> 任务 = `TASKS/next/T96.md`。**v7 未发、未外发任何邮件**；`patches/upstream/**` **未改**
> （草案在 `out/mdss-v6-triage-20261203/`）；未上机、未 commit。
> 改动面 = `scripts/bot-review-check.py`（工具修）+ `versions/bot-review-handled.tsv`（登记 7 行）+ 本报告 + `out/` 草案。

## 0. 结论摘要

| # | 条目 | key（旧 → 新） | 结论 | 处置 |
|---|---|---|---|---|
| A1 | `[Medium] arm64: dts: qcom: sm8750: unattached INT2 domain reset on` | `3cae6bba549f6ab4` → `f92334475c4e5a62` | **事实成立**（逐条断言在 pristine 树全对）；性质 = **需澄清**（设计取向+未隔离实测） | **无代码改动**；3/3 commit message 补两句（草案 `out/mdss-v6-triage-20261203/0003-commit-message-sentence.txt`）。**不单独为此发版** |
| A2 | `[Low] dt-bindings: display: msm: misdescribed MDSS_CORE_INT2 reset in mdss-common` | `7b76ec88696c03ca` → `b2e93761d1d04e7a` | **成立**（我方 diff 里的 yaml 描述确实还写 `interrupt controller`，与 3/3 及 dispcc 事实矛盾；`README.md` 已把它列为「已知遗留」） | 一行 yaml 描述改 `MDSS core INT2 reset`（草案 `out/mdss-v6-triage-20261203/0001-mdss-common-resets-desc.diff`，已对 pristine yaml 实跑 apply + `dt-doc-validate` rc=0） |
| B | `--series-dir` 全扫吞掉该系列两条 | — | **根因 = `dedupe()` 按「措辞」去重且不看 handled**：字母序先跑 `m8-mdss-v5`，其**已登记**的同措辞实例当代表 ⇒ v6 的两条未处理实例被丢。单系列跑没有 v5 参与 ⇒ 出得来。**次要根因** = 台账 key 含抓取入口 mid，一条结论在多线程里生成 N 个 key（v6 = 4 个），去重后只报一个，登记一个也清不掉其余 | 已修：key 改用**机器人那封信自己的 Message-ID**；`dedupe()` 按 key 分组（组内任一份已登记即算已处理，跨组绝不合并）。旧口径 key 保留为兼容判据。`--self-test` **22/22 PASS** |
| C | 台账登记 | — | 7 行（2 条本轮判定 + 2 条同结论的旧口径 key + 3 条工具修后**新暴露**的重复项，逐行写理由） | 单系列复跑 `rc=0` |

**一个未修的相邻缺陷（不属于 T96，未动）**：`sashiko` 的「found no issues」回帖（无 `[High]/[Medium]/[Low]` 评级行）当前一律记成「未处理」，于是**全扫永远 `rc=3`**（本轮全扫唯一未处理项就是它）。见 §6。

---

## 1. 取证环境（pristine 上游树，`PITFALLS #813`）

```
$ git -C /tmp/patch-claim-check-pristine log --oneline -1
1a0388846138e Linux 7.3.6            # = ~/elden-cache/src/geekidos-linux tag v7.3.6（scripts/patch-claim-check.sh 的 DEFAULT_TREE）
```

树身份交叉核对（证明「patch 的 base」= 这棵 pristine，不是本地 payload）：

```
$ git -C ~/elden-cache/src/geekidos-linux rev-parse v7.3.6:Documentation/devicetree/bindings/display/msm/mdss-common.yaml
c6305a6e033467b9a089d16aad27128f49427e78
$ grep -n '^index' patches/upstream/m8-mdss-v6-20261202/0001-*.patch
index c6305a6e03346..51ef4cc74e818 100644      # ← blob 哈希与上面一致
```

## 2. 现跑一次原始输出（修前，T96 的复现命令）

```
$ python3 scripts/bot-review-check.py --series patches/upstream/m8-mdss-v6-20261202 \
    --done-ledger versions/bot-review-handled.tsv --cache $(mktemp -d)
数据来源：net=4
小结：1 个目标，未核 0，机器人结论 2 条（未处理 2：High 0 / Medium 1 / Low 1）
[Medium] m8-mdss-v6-20261202
  来自 sashiko-bot@kernel.org
  mid=20261202090933.3989092-1-xiaqinghuan@mail.ustc.edu.cn key=3cae6bba549f6ab4
  arm64: dts: qcom: sm8750: unattached INT2 domain reset on
  状态: **未处理**
[Low] m8-mdss-v6-20261202
  来自 sashiko-bot@kernel.org
  mid=20261202090933.3989092-1-xiaqinghuan@mail.ustc.edu.cn key=7b76ec88696c03ca
  dt-bindings: display: msm: misdescribed MDSS_CORE_INT2 reset in
  状态: **未处理**
rc=3
```

两条机器人信的 Message-ID（下文用它们定位原文）：`sashiko-outbox-245259@kernel.org`（Medium，回 3/3）、
`sashiko-outbox-245292@kernel.org`（Low，回 1/3）。

---

## 3. A1 —— `[Medium] unattached INT2 domain reset on` ：**事实成立，性质 = 需澄清**

### 3.1 原文引用（逐字，含换行）

```
- [Medium] arm64: dts: qcom: sm8750: unattached INT2 domain reset on
  mdss
--

commit e0caa1c51535fff8fee3740ec6b317a62be81c40
Author: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>

arm64: dts: qcom: sm8750: describe the second MDSS block reset

This commit adds DISP_CC_MDSS_CORE_INT2_BCR as a second reset entry on the
SM8750 mdss node.

> diff --git a/arch/arm64/boot/dts/qcom/sm8750.dtsi …
> -			resets = <&dispcc DISP_CC_MDSS_CORE_BCR>;
> +			resets = <&dispcc DISP_CC_MDSS_CORE_BCR>,
> +				 <&dispcc DISP_CC_MDSS_CORE_INT2_BCR>;

[Severity: Medium]
Should the mdss node assert DISP_CC_MDSS_CORE_INT2_BCR when neither mdss
nor mdss_mdp attaches MDSS_INT2_GDSC or any of the secondary *1_clk
branches?

In drivers/clk/qcom/dispcc-sm8750.c, DISP_CC_MDSS_CORE_INT2_BCR at 0xa000
is the block reset for the secondary 0xa000..0xb000 MDSS_CORE_INT2 clock
and power domain (governed by MDSS_INT2_GDSC at 0xb000 and
disp_cc_mdss_mdp1_clk, disp_cc_mdss_mdp_lut1_clk, disp_cc_mdss_vsync1_clk,
and disp_cc_mdss_ahb1_clk), while mdss only attaches MDSS_GDSC and the
primary 0x8000..0x9000 clocks.  During mdss_probe() -> msm_mdss_init() ->
msm_mdss_reset(), this asserts and deasserts the reset of a separate,
unattached power and clock domain.

In addition, commit "dt-bindings: display: msm: mdss-common: describe
additional block resets" in this series documents the second reset entry in
Documentation/devicetree/bindings/display/msm/mdss-common.yaml as "MDSS
core INT2 interrupt controller reset", which contradicts the domain
description in this commit message.
```
（key `3cae6bba549f6ab4` / 新口径 `f92334475c4e5a62`；来源 `sashiko-outbox-245259@kernel.org`）

### 3.2 逐条断言核对（命令 + 输出，全部在 pristine 树上）

**(a) `mdss` 只挂 `MDSS_GDSC` 与主域时钟** — 成立

```
$ git -C /tmp/patch-claim-check-pristine grep -n -A 21 "mdss: display-subsystem@ae00000" -- arch/arm64/boot/dts/qcom/sm8750.dtsi | sed -n '1,21p'
3063:		mdss: display-subsystem@ae00000 {
3064-			compatible = "qcom,sm8750-mdss";
3070-			clocks = <&dispcc DISP_CC_MDSS_AHB_CLK>,
3071-				 <&gcc GCC_DISP_HF_AXI_CLK>,
3072-				 <&dispcc DISP_CC_MDSS_MDP_CLK>;
3074-			resets = <&dispcc DISP_CC_MDSS_CORE_BCR>;
3083-			power-domains = <&dispcc MDSS_GDSC>;
```

**(b) `mdss_mdp` 也不挂 `mdss_int2_gdsc` / `*1_clk`** — 成立（它只有主域时钟 + `RPMHPD_MMCX`）

```
$ sed -n 3096,3121p arch/arm64/boot/dts/qcom/sm8750.dtsi   # (在 pristine 树里)
3096			mdss_mdp: display-controller@ae01000 {
3097				compatible = "qcom,sm8750-dpu";
3108				clocks = <&gcc GCC_DISP_HF_AXI_CLK>,
3109					 <&dispcc DISP_CC_MDSS_AHB_CLK>,
3110					 <&dispcc DISP_CC_MDSS_MDP_LUT_CLK>,
3111					 <&dispcc DISP_CC_MDSS_MDP_CLK>,
3112					 <&dispcc DISP_CC_MDSS_VSYNC_CLK>;
3120				power-domains = <&rpmhpd RPMHPD_MMCX>;
```

**(c) 0xa000 = INT2 域 BCR，0xb000 = `mdss_int2_gdsc`，`*1_clk` 族存在** — 成立

```
$ git -C /tmp/patch-claim-check-pristine grep -n "MDSS_CORE_INT2\|mdss_int2_gdsc\|MDSS_INT2_GDSC" -- drivers/clk/qcom/dispcc-sm8750.c
1765:static struct gdsc mdss_int2_gdsc = {
1771:		.name = "mdss_int2_gdsc",           # .gdscr = 0xb000（同上文件 1765-1775）
1870:	[DISP_CC_MDSS_CORE_INT2_BCR] = { 0xa000 },
1876:	[MDSS_INT2_GDSC] = &mdss_int2_gdsc,
$ grep -n "disp_cc_mdss_mdp1_clk\|disp_cc_mdss_ahb1_clk\|disp_cc_mdss_vsync1_clk\|disp_cc_mdss_mdp_lut1_clk" drivers/clk/qcom/dispcc-sm8750.c   # (pristine)
1555,1591,1699,961: 四个 *1_clk 分支定义在案
```

**(d) 「运行时真的会 assert/deassert 这个 reset」** — 成立，但**只在本系列整组生效时**
（`0002` 把 `reset_control_get_optional_exclusive(dev, NULL)` 换成 `devm_reset_control_array_get()`
⇒ 才把 DT 里描述的两枚一起 assert/deassert；只打 3/3 时 `resets` 的第 2 项是惰性的）：

```
$ sed -n 305,335p drivers/gpu/drm/msm/msm_mdss.c        # (pristine) reset_control_get_optional_exclusive(dev, NULL) → index 0
$ grep -n "^+++\|reset_control_array_get" patches/upstream/m8-mdss-v6-20261202/0002-*.patch
+	reset = devm_reset_control_array_get(dev,
```

**(e) 「mainline 里没有任何消费者」** — 成立，**且不止 SM8750：上游所有 qcom dtsi 都只挂一枚 reset**，
即使对应 dispcc 有 `mdss_int2_gdsc`（sm8450 / sm8550 / x1e80100 / eliza / kaanapali / milos）：

```
$ git -C /tmp/patch-claim-check-pristine grep -n "MDSS_CORE_INT2_BCR" -- arch/          ⇒ (none)
$ git -C /tmp/patch-claim-check-pristine grep -n "MDSS_INT2_GDSC" -- arch/             ⇒ (none)
$ git -C /tmp/patch-claim-check-pristine grep -n "DISP_CC_MDSS_MDP1_CLK" -- arch/      ⇒ (none)
$ git -C /tmp/patch-claim-check-pristine grep -n "DISP_CC_MDSS_AHB1_CLK" -- arch/      ⇒ (none)
$ git -C /tmp/patch-claim-check-pristine grep -n "mdss_int2\|MDSS_INT2" -- drivers/ include/ Documentation/
（只有 dispcc-* 的 gdsc/reset 表；无任何驱动取用）
$ git -C /tmp/patch-claim-check-pristine grep -n "resets = <&dispcc DISP_CC_MDSS_CORE_BCR>" -- arch/arm64/boot/dts/qcom/
agatti / eliza / glymur / hamoa / kaanapali / kodiak / milos / sar2130p …（逐板均为单枚，无第二枚）
$ grep -n "static struct gdsc" drivers/clk/qcom/dispcc-sm8550.c     # 有 mdss_int2_gdsc，但其 dtsi 仍只挂 CORE_BCR
1634:static struct gdsc mdss_int2_gdsc = {
```

**(f) 「1/3 的 yaml 描述与之矛盾」** — 成立（见 A2）。

### 3.3 结论

**事实层面 sashiko 全对，没有一条能反驳**：
- SM8750 mainline 里该域确实零消费者；
- 本系列整组生效时确实会 assert 一个「没有人用的电源/时钟域」的复位；
- 上游同族 8 个板子都没有这个先例。

**但这不是代码错误，而是「设计取向 + 实测未隔离」的问题**，而 3/3 的 commit message **已经**把它写成
可核查的局限（原文）：

> On this board, resetting only DISP_CC_MDSS_CORE_BCR leaves the display intermittently broken at cold boot
> (command DMA timeouts followed by a panel init failure, 5 of 9 cold PORs), while asserting the group gave
> 15 clean boots out of 15.  That measurement used the three-reset shape that also included RSCC; it has not
> been repeated for this two-reset shape, and the second reset has not been isolated as a single variable.

⇒ 判定写 **「成立 + 需澄清」**（不是误报，也不是「已被答复即可忽略」）：唯一缺口是 message 里**没有明说**
「该域在 mainline 没有消费者，所以这枚 reset 只用于清 bootloader 遗留状态」。
`msm_mdss_reset()` 是「按 DT 描述整组复位」的语义，把 0xa000 一起复位属于**该语义下的自然结果**，
也**不产生可观测副作用**（dispcc 的 BCR 寄存器在时钟控制器空间内，写它不需要 INT2 域上电；
断言后也不会有人去访问该域）。**风险**：这是推理，未在硬件上专测「只复位 CORE vs 两枚」的差异
（3/3 message 已自承）。

**处置建议（择一，都不必为它单独发版）**
1. **首选**：3/3 commit message 补两句（`out/mdss-v6-triage-20261203/0003-commit-message-sentence.txt`，
   `out/` 被 `.gitignore` 忽略，故正文也抄在这里；插入位置 = 现有「On this board, resetting only
   DISP_CC_MDSS_CORE_BCR leaves the display intermittently broken at cold boot …」那段之后、
   `Reviewed-by:` 之前）：

   > Nothing in the upstream SM8750 device tree attaches that second domain: no
   > consumer uses mdss_int2_gdsc or the disp_cc_mdss_*1_clk branches.  Asserting
   > its block reset therefore only clears state the bootloader may have left
   > behind, and it is kept because the two resets belong to one block that the
   > MDSS driver resets as a group.

   `diff` 零变化 ⇒ 三个 `Reviewed-by` 可原样保留，可搭下一版任何实质改动顺带。
2. 若审稿人坚持最小变更：退回只挂 `DISP_CC_MDSS_CORE_BCR`（= v5 之前的形态），代价是 message 里
   15/15 vs 5/9 的结论不再适用于发出的形态，必须先重做「只 CORE_BCR vs 两枚」的单变量实测。

---

## 4. A2 —— `[Low] misdescribed MDSS_CORE_INT2 reset in mdss-common` ：**成立**

### 4.1 原文引用（逐字）

```
- [Low] dt-bindings: display: msm: misdescribed MDSS_CORE_INT2 reset in
  mdss-common
--

commit c267506a213b04f1a6f8cf4d3153a4fc5c38aee1
Author: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>

dt-bindings: display: msm: mdss-common: describe additional block resets

This commit updates the MDSS common Device Tree binding to allow a second
reset entry for the MDSS_CORE_INT2 domain and adds the second reset to the
SM8750 MDSS example.

> diff --git a/Documentation/devicetree/bindings/display/msm/mdss-common.yaml …
>    resets:
> +    minItems: 1
>      items:
> -      - description: MDSS_CORE reset
> +      - description: MDSS core reset
> +      - description: MDSS core INT2 interrupt controller reset

[Severity: Low]
Should the second reset item be described as the second MDSS core domain
reset rather than an interrupt controller reset?

As noted in the commit message and defined in
drivers/clk/qcom/dispcc-sm8750.c, DISP_CC_MDSS_CORE_INT2_BCR resets the
second internal MDSS core domain (paired with mdss_int2_gdsc and the
disp_cc_mdss_mdp1_clk / disp_cc_mdss_ahb1_clk clock branches), not an
interrupt controller.
```
（key `7b76ec88696c03ca` / 新口径 `b2e93761d1d04e7a`；来源 `sashiko-outbox-245292@kernel.org`）

### 4.2 核对

我方 v6 的 `0001` **commit message** 那一轮已经把「interrupt controller」去掉了，但 **diff 里 yaml 的描述行没动**
（`patches/upstream/m8-mdss-v6-20261202/README.md` §已知遗留 第 1 条自述：「本轮口径 = diff 零变化，所以没动」）：

```
$ grep -n "description:" patches/upstream/m8-mdss-v6-20261202/0001-*.patch
+      - description: MDSS core reset
+      - description: MDSS core INT2 interrupt controller reset      # ← 就是这条
```

「MDSS 的中断控制器」在 mainline 里也不是这个域：mdss 自己的 `interrupt-controller` 在 `0xae00000`
（`sm8750.dtsi:3063/3087`），而 0xa000 是 dispcc 的块复位寄存器。⇒ **成立**。

### 4.3 建议文字 + 草案 diff（已实跑验证，未应用到 patch 目录）

样式取**同文件上游既有写法**「`MDSS_CORE reset`」⇒ 第二条改成 `MDSS core INT2 reset`
（与 patch 已把第一条改成 `MDSS core reset` 保持一致；sashiko 建议的 `…domain reset` 也可，但多一个词、
且该文件其它条目都不用 "domain"）。

```
$ cat out/mdss-v6-triage-20261203/0001-mdss-common-resets-desc.diff
```
```diff
--- a/Documentation/devicetree/bindings/display/msm/mdss-common.yaml
+++ b/Documentation/devicetree/bindings/display/msm/mdss-common.yaml
@@ -84,8 +84,10 @@
           - const: cpu-cfg
 
   resets:
+    minItems: 1
     items:
-      - description: MDSS_CORE reset
+      - description: MDSS core reset
+      - description: MDSS core INT2 reset

   memory-region:
     maxItems: 1
```

验证（pristine yaml 上实跑 apply + schema 校验；改前/改后都 rc=0）：

```
$ cp <pristine v7.3.6 的 mdss-common.yaml> /tmp/applytest/Documentation/devicetree/bindings/display/msm/
$ cd /tmp/applytest && patch -p1 --dry-run < out/mdss-v6-triage-20261203/0001-mdss-common-resets-desc.diff
checking file Documentation/devicetree/bindings/display/msm/mdss-common.yaml
$ patch -p1 < …/0001-mdss-common-resets-desc.diff && dt-doc-validate Documentation/…/mdss-common.yaml
rc=0
$ sed -n 85,91p Documentation/…/mdss-common.yaml
  resets:
    minItems: 1
    items:
      - description: MDSS core reset
      - description: MDSS core INT2 reset
```
（`dt-doc-validate` = dtschema 2026.9；`make dt_binding_check`/`dtbs_check` **未跑**：需要整套内核树+dtc，
本机没为这枚改动建树，属上游 CI 面。）

**注意**：这条一旦照改，`0001` 的 **diff** 就有变化 ⇒ 「diff 零变化、Reviewed-by 原样保留」的前提不再成立，
与其他实质改动一起重出时要在 cover 里写一句 changelog。本轮**不应用**（v7 不发）。

---

## 5. B —— 为什么 `--series-dir` 全扫吞掉这 2 条（定因 + 修法 + 自检）

### 5.1 现象复现

```
$ python3 scripts/bot-review-check.py --series-dir patches/upstream \
    --done-ledger versions/bot-review-handled.tsv --cache $(mktemp -d)   # 修前
小结：57 个目标，未核 34，机器人结论 52 条（未处理 1：High 0 / Medium 0 / Low 0）
rc=3        # 那 1 条是 dwc3-v17 的 sashiko「found no issues」回帖（level "-"），不是评级条目
```

修前用同一份缓存把两个系列拼起来跑，**能看出结果依赖顺序**（v5 在前 ⇒ 吞；v6 在前 ⇒ 出）：

```
v5 raw=19 dedupe=5 ; v6 raw=8 dedupe=2
合并去重后条数 = 5 ；未处理 = 0
v6 的两条是否还在： [('Medium', True), ('Low', True), ('Low', True), ('Low', True)]
反序去重后未处理 = 2 ⇒ 结果随顺序变（说明旧去重按措辞吞实例）
```

`--cache` 不是成因（`--cache-ttl` 默认 0 = 每次重取；修前修后 `数据来源：net=…` 都等于目标数）。

### 5.2 根因（两处，都在 `dedupe()` / key 口径）

1. **主因 = 去重按「措辞」且保留首个实例、不看 handled。** 旧 `dedupe()` 的身份是
   `(评级, 正文, 发件人)`。v5 与 v6 的这两条**措辞逐字相同**（同一模板），而 `--series-dir` 按目录名字母序
   跑，`m8-mdss-v5-20261114` < `m8-mdss-v6-20261202` ⇒ v5 的两条（台账里已登记为「已过期」）
   先占住去重键，v6 的两条未处理实例被**直接丢弃**。单系列跑没有 v5 参与 ⇒ 出得来。
   这正是「批量扫漏条目」的直接成因。
2. **次因 = 台账 key 含「抓取入口 mid」。** 一个系列的每个 patch 线程 `t.mbox.gz` 都含**同一封**机器人回帖
   （v6 = 4 枚 patch ⇒ 同一条结论算出 4 个 key：`3cae6bba…`/`19ec0099…`/`9cadf922…`/`16046381…`）。
   旧去重只报其中一个，登记一个 key 也清不掉其余 —— 顺带解释了 T96 里那两个 key 为什么只是 4 个里的一对。

### 5.3 修法（`scripts/bot-review-check.py`，最小改动）

| 位置 | 改动 |
|---|---|
| 新增 `finding_key(msgid, level, text)` | 台账 key 的单一口径 = `sha256(Message-ID + 评级 + 正文)[:16]` |
| `analyse()` | 取机器人**自己那封信**的 `Message-ID` 作 `bot_mid`（没有则退回入口 mid），`key` 由 `bot_mid` 算；同时保留旧口径 `mid_key`（含入口 mid）**作为兼容判据**（台账里 2026-12-02 及更早的行都是旧口径）；`handled = key in done or mid_key in done` |
| `dedupe()` | 身份 = `key`（不同机器人信 ≠ 同一件事）；同一 key 下的多份实例 = 同一封信被多线程抓到，**组内任一份已登记即算已处理**（否则旧口径台账只能匹配当时那个线程，已处置的系列会被重新报成未处理）；**跨 key 绝不合并** |
| 打印 | 多打 `bot-mid=`，便于人眼回查 lore 线程 |
| CLI | `--self-test` 与 `--selftest` 等价（其余 `scripts/` 用前者，T96 也这么写） |

### 5.4 正反例自检（新增 `变异测试 4 / 5`，各含正反两面）

* **变异 4（同一封信多线程）**：3 个 patch 线程都含同一封回帖 ⇒ 只给 1 个 key；登记这 1 个 key ⇒ 三个线程全算已处理；
  另有单线程系列验证「旧口径 key（含入口 mid）仍被认作已处理」且「新旧 key 不同」。
* **变异 5（跨版本同措辞）**：v5/v6 措辞逐字相同、机器人信不同 ⇒ 两个 key；合扫时**旧系列在前也不吞新版未处理条目**，
  `rc_for()==3`（不能洗成绿灯）。

证明它们是真回归测试（把代码临时改回旧口径，两个用例都红）：

```
$ # ① 回退 dedupe() 为旧的按措辞去重
[selftest] FAIL 变异5 旧系列在前也不吞新版未处理条目 [('aaa-mdss-v5', True)]
[selftest] FAIL 变异5 新版未处理 ⇒ 退出码 3（不能被洗成绿灯） 0
[selftest] 20/22 PASS        rc=1

$ # ② 回退 key 口径为「含入口 mid」
[selftest] FAIL 变异4 同一封回帖在 3 个线程里只给 1 个 key [('a01e232f…','t1@…'), ('de46f46a…','t2@…'), ('a3376879…','t3@…')]
[selftest] FAIL 变异4 登记那一个 key ⇒ 三个线程全部算已处理 [(True,…), (False,…), (False,…)]
[selftest] FAIL 变异4 旧口径 key 与新口径不同（否则就不是兼容，而是没改）
[selftest] 19/22 PASS        rc=1
```

### 5.5 `--self-test` 全绿（贴输出）

```
$ python3 scripts/bot-review-check.py --self-test
[selftest] 22/22 PASS
$ echo $?
0
```

（`--selftest` 同：`[selftest] 22/22 PASS`。）

### 5.6 修后行为（同一批目标）

```
$ # 单系列（登记前，能正常报出两条未处理）
[Medium] m8-mdss-v6-20261202 … bot-mid=sashiko-outbox-245259@kernel.org key=f92334475c4e5a62  未处理
[Low]    m8-mdss-v6-20261202 … bot-mid=sashiko-outbox-245292@kernel.org key=b2e93761d1d04e7a  未处理
rc=3

$ # 全扫（修后 + 登记后）
小结：57 个目标，未核 34，机器人结论 57 条（未处理 1：High 0 / Medium 0 / Low 0）
rc=3     # 唯一未处理 = §6 那条「found no issues」假红，与本次改动无关（修前也是它）
```

**修后新暴露的条目（修前被旧去重吞掉，本轮一并判定并登记）**

| key（新口径） | 系列 | 条目 | 为何可登记 |
|---|---|---|---|
| `05d39eb9071d59bb` | `m8-mdss-v5` | `[Low] misdescribed MDSS_CORE_INT2 reset in` | v5 里同一措辞的**第二封**回帖（与 A2 同措辞）；v5 已被 v6 取代 |
| `bf2a128c0b050eba` | `nt36536-ts` | `[High] DMA from stack in nvt_ts_spi_write()` | v2 线程重复上报（v1 同措辞已登记 `d0e66e9f9b10293a`）；v3 `0007` 起 `kmalloc+memcpy` 后再 `spi_write`，v3/v4 机器人回帖**未再提** |
| `21aa562412a83de4` | `nt36536-ts` | `[High] broken X/Y axis setup in nvt_ts_probe()` | 同上（v1 已登记 `5ac1100dd938a066`）；v3 `0005` 起先 `input_set_capability` 再 `touchscreen_parse_properties`，v3/v4 回帖未再提 |

证据（这两条 High 确实已修，不是新问题）：

```
$ grep -n "input_set_capability\|ABS_MT_POSITION" patches/upstream/nt36536-ts-20261201/0005-*.patch | head
275:+		input_set_capability(input, EV_ABS, ABS_MT_POSITION_X);
279:+		input_set_capability(input, EV_ABS, ABS_MT_POSITION_Y);
$ grep -n "kmalloc\|memcpy\|spi_write" patches/upstream/nt36536-ts-20261201/0007-*.patch | head
716:+	xfer = kmalloc(count, GFP_KERNEL);
720:+	memcpy(xfer, buf, count);
721:+	error = spi_write(spi, xfer, count);
$ # 各批次机器人回帖里，这两条的措辞只出现在 v1/v2 线程（v3=034023、v4=061414 线程 0 次）
v1(003159) bot letters=4 ; v2(010542) bot letters=3 ; v3(034023) bot letters=1 ; v4(061414) bot letters=2
```

## 6. 未修的相邻缺陷（不属 T96，需另立卡）

`sashiko` 的**「found no issues」**回帖（正文没有 `[High]/[Medium]/[Low]` 行）当前在 `analyse()` 里
被记成 `level="-"`、`handled=False` ⇒ **永远算「未处理」**，于是**全扫永不 rc=0**（本轮全扫唯一未处理项）：

```
$ python3 - <<'EOF'  # 取 dwc3-v17-20261130 的那封机器人信
… mbox_bytes/fetch …
== bot mail sashiko-outbox-240210@kernel.org
Sashiko has reviewed this 3-patch series and found no issues.
```

修法建议（需先裁口径，故本轮不动）：「无评级行」分两类 ——
`sashiko` 明说 “found no issues” ⇒ 信息性、不计未处理；其它机器人（kbuild/lkp/CI）无评级行 ⇒ 仍必须计未处理
（那是「有告警但没评级」，不能静默）。同时在小结里把 `level "-"` 单独计数（现在会打印
`未处理 1：High 0 / Medium 0 / Low 0`，读起来像 bug）。

## 7. C —— 台账登记（`versions/bot-review-handled.tsv`，7 行，`--record` 写入）

```
$ python3 scripts/bot-review-check.py --done-ledger versions/bot-review-handled.tsv --record <key> --note "<一句处置>"
（同一路径写 7 次；写入前已备份 /tmp/ledger-backup-1796249537.tsv）
$ tail -7 versions/bot-review-handled.tsv
f92334475c4e5a62	-	-	[Medium] 「unattached INT2 domain reset」：事实成立（pristine 树里 MDSS_INT2_GDSC / DISP_CC_MDSS_CORE_INT2_BCR / *1_clk 零消费者）；判「成立+需澄清」…	2026-12-03
b2e93761d1d04e7a	-	-	[Low] binding 描述措辞：成立，应改「MDSS core INT2 reset」…	2026-12-03
3cae6bba549f6ab4	-	-	同一 [Medium] 的旧口径 key（含入口 mid，v6 cover 线程）⇒ 已被 f92334475c4e5a62 取代…	2026-12-03
7b76ec88696c03ca	-	-	同一 [Low] 的旧口径 key（含入口 mid，v6 cover 线程）⇒ 已被 b2e93761d1d04e7a 取代…	2026-12-03
05d39eb9071d59bb	-	-	m8-mdss-v5 里同一 [Low] 措辞的第二封回帖（旧去重只暴露一封）；v5 已被 v6 取代…	2026-12-03
bf2a128c0b050eba	-	-	nt36536-ts [High] DMA from stack in nvt_ts_spi_write()：v2 线程重复上报… ⇒ 已修	2026-12-03
21aa562412a83de4	-	-	nt36536-ts [High] broken X/Y axis setup in nvt_ts_probe()：v2 线程重复上报… ⇒ 已修	2026-12-03
```

（第 2/3 列为 `-`：`--record` 只写 `key/-/-/note/日期` 五列，与台账末尾既有 `--record` 行同形；
系列与结论都写在 note 里。）

**复跑确认**：

```
$ python3 scripts/bot-review-check.py --series patches/upstream/m8-mdss-v6-20261202 \
    --done-ledger versions/bot-review-handled.tsv --cache /tmp/t96cache2
小结：1 个目标，未核 0，机器人结论 2 条（未处理 0：High 0 / Medium 0 / Low 0）
[Medium] … key=f92334475c4e5a62   状态: 已处理
[Low]    … key=b2e93761d1d04e7a   状态: 已处理
rc=0
```

`m8-mdss-v5` 与 `nt36536-ts-20261201` 单系列复跑同样全「已处理」（`m8-mdss-v5`：6 条 6 已处理；
`nt36536-ts`：23 条 23 已处理）。

## 8. 本轮没做的事 / 边界

- **没有**发 v7、没有回任何邮件/issue（T96 口径）。
- **没有**改 `patches/upstream/**`（两份草案只在 `out/mdss-v6-triage-20261203/`）。
- **没有** git commit / push；没有碰设备。
- 本报告**没**加进 `reports/README.md` 索引（硬线只许改脚本/报告/台账；索引与 SSOT 由父代理合并时补）。
- §3.2 的「复位未使用域无副作用」是**代码/寄存器布局层面的推理**，未上机专测；如要写进上游回信，
  必须标成推理或先做单变量实测（`PITFALLS #813` 同理）。

## 9. 复现速查

```bash
# A. 两条处置（修后 + 登记后应 rc=0）
python3 scripts/bot-review-check.py --series patches/upstream/m8-mdss-v6-20261202 \
  --done-ledger versions/bot-review-handled.tsv --cache $(mktemp -d)

# B. 工具自检（含本轮新增 变异4/变异5 正反例）
python3 scripts/bot-review-check.py --self-test

# 取证（pristine 树）
git -C /tmp/patch-claim-check-pristine grep -n "MDSS_CORE_INT2_BCR" -- arch/      # none
# binding 草案验证
cd /tmp && cp <pristine mdss-common.yaml> . && patch -p1 < out/mdss-v6-triage-20261203/0001-mdss-common-resets-desc.diff \
  && dt-doc-validate Documentation/devicetree/bindings/display/msm/mdss-common.yaml
```
