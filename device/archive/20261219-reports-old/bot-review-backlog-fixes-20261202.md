# 机器人历史评审清账 —— 4 件待办处置（2026-12-02）

> 输入 = `archive/20261219-reports-old/bot-review-backlog-triage-20261202.md` §2（6 个 key / 4 件事，全部 Low、全部文案或顺序级）。
> 本轮**不发信、不碰设备、不 commit、不改 `TASKS/`/`INDEX.md`/`scripts/`**。
> 构建槽位：`build-slot take y700-elden:bot-backlog-fixes --jobs 8`（id `104630-3174979-y700-elden_bot-backlog-fixes`），
> 收工 `drop`。所有 git/编译/校验命令均 `timeout -k` 包裹。

## 摘要

| # | 对象 | key | 结论 | 出件位置 |
|---|---|---|---|---|
| ① | `novatek-nt36536-panel-v2` 1/4 | `55207fc6705a74c6` | ✅ 已改（40Hz 前移到 30Hz 之前），升 **v3**，4 枚全过门禁 | `patches/upstream/novatek-nt36536-panel-v3-20261202/` |
| ② | `m8-mdss-v5` 1/3 + 2/3 | `2c078b078e1c3d8c`、`f050f178b116c3ab`、`16bf9092bd479170` | ✅ 只改两个 commit message，**diff 零变化**（树 hash 相同） | `patches/upstream/m8-mdss-v6-20261202/` |
| ③ | `board-dts-single` 2/2（现件 = v10 2/2） | `35fbbdce615295a4` | ✅ `&i2c10` 整块前移到 `&qupv3_2` 之前，**不单独发版**，只出 drop-in 件 | `patches/upstream/board-dts-pending-20261202/` |
| ④ | `novatek-nt36536-panel-v2` 4/4 | `d9cd1a1b3362d8cb` | ✅ 两份回信草稿（A 保留 / B 删掉），推荐 **A**，**未发送、未改码** | `out/mail-20261202/panel-4of4-reply-{A,B}.draft.txt` |

---

## ① novatek-nt36536 panel 1/4：40Hz 模式顺序 → v3

### 改了什么

`soc` 里 `csot_pp8807hb1_1_modes[]` 的 915552 KHz 族原序 = 120 / 60 / **30** / **40** / 24
（v2 把 40Hz、24Hz 追加在 30Hz 之后），现改为 120 / 60 / **40** / **30** / 24：
40Hz 块（VFP 6826）整体前移到 30Hz 块（VFP 10226）之前，24Hz 块（VFP 13626）留在 30Hz 之后；
数组里 `/* 1064606.4 KHz */` 起的更高 clock 条目（165/144Hz、90Hz）**未动**。
commit message 原文「keeping the mode ordering from highest to lowest refresh rate」因此变为成立，**未改 message**。

改后 diff 由 1 个 hunk 变 2 个 hunk（两个插入点被 30Hz 块隔开），插入行数仍 22、删 0。

### 版本与 cover

- 新目录 `patches/upstream/novatek-nt36536-panel-v3-20261202/`，5 枚：`v3-0000-cover-letter.patch` + `v3-0001..0004`；
  每枚 Subject 前缀 `[PATCH v3 n/4]`。
- cover 正文沿用 v2（描述段、逐枚概述段、`Changes in v2:` 四行、测试边界段、**`*** AI-assistance disclosure ***` 段照旧**），
  只在 `Changes in v2:` 之前插入：

```
Changes in v3:
 - patch 1: reordered the 40 Hz mode so that the list stays highest to
   lowest (120/60/40/30/24); patches 2-4 are unchanged since v2
```

### 门禁原始输出

`git apply --check` 逐枚 + `git am` 全系列（`/tmp/nvt-v3/apply` @ v7.4-rc5 `fe6ff8d5d675c`）：
```
v3-0001-…add-40Hz-and-24Hz-modes.patch: check rc=0
v3-0002-…finish-setup-before-att.patch: check rc=0
v3-0003-…power-off-on-any-prepar.patch: check rc=0
v3-0004-…reject-enable-when-prep.patch: check rc=0
应用：drm/panel: novatek-nt36536: add 40Hz and 24Hz modes for CSOT PP8807HB1-1
应用：drm/panel: novatek-nt36536: finish setup before attaching DSI devices
应用：drm/panel: novatek-nt36536: power off on any prepare failure
应用：drm/panel: novatek-nt36536: reject enable when prepare failed
 drivers/gpu/drm/panel/panel-novatek-nt36536.c | 74 +++++++++++++++++----
 1 file changed, 58 insertions(+), 16 deletions(-)
```

`checkpatch --strict --no-tree --no-signoff`（`…/logs/checkpatch.log`）：
```
### v3-0000-cover-letter.patch        total: 0 errors, 0 warnings, 0 checks, 0 lines checked
### v3-0001-…add-40Hz-and-24Hz-modes  total: 0 errors, 0 warnings, 0 checks, 34 lines checked
### v3-0002-…finish-setup-before-att  total: 0 errors, 0 warnings, 0 checks, 44 lines checked
### v3-0003-…power-off-on-any-prepar  total: 0 errors, 0 warnings, 0 checks, 32 lines checked
### v3-0004-…reject-enable-when-prep  total: 0 errors, 0 warnings, 0 checks, 19 lines checked
```

`msg-style-check.py`（`…/logs/msg-style.log`）：
```
== v3-0001…  正文 4 行 / 2 段   OK
== v3-0002…  正文 7 行 / 2 段   OK
== v3-0003…  正文 8 行 / 2 段   OK
== v3-0004…  正文 11 行 / 3 段  OK
== v3-0000-cover-letter.patch
   RED: subject 83 > 75 字符
   RED: 正文非空行 41 > 30
   RED: 段落 9 > 3
   WARN: cover 提产品/平台名 'Lenovo' / 'Y700'
VERDICT: RED
```
**cover 的 RED 是继承来的、不是本轮引入**：v2 cover 同命令即 `RED: subject 83 > 75 / 正文 38 > 30 / 段落 8 > 3`
（`msg-style-check.py patches/upstream/novatek-nt36536-panel-v2-20261201/` 复跑同一输出），v3 只多了 changelog 三行。
4 枚 patch 全绿。要不要重写 cover（缩标题 + 合并 changelog）是文案决定，**本轮不动**，见「未做与原因」。

### sha256 对照（证明「只有 1/4 有 diff」）

| 枚 | v2 文件 sha256 | v3 文件 sha256 | diff 段 sha256（去 `index` 行） |
|---|---|---|---|
| 0/4 cover | `02191cda2a07143dc51a99f0dea53d1a8688d8a6a13c0ea1421db817675f9fc8` | `87918cdc6c0809f07f67fb087e0662b09ad2c294239da4a76be7c24349c7a525` | — |
| 1/4 | `c7892060b036219b3d6ae636cc701917c825619e8c8c0c9f9905752b29755910` | `faa12df99fba2308ecc54b2a5e232a306f8669989be483d719c2a6e80931ed37` | v2 `9bc35f8b…` / v3 `fd422bfb…` **变**（本版唯一实质改动） |
| 2/4 | `684eb91263d3c6276187f63a6dbe47f6be2877dcf5fcc0373a85bca25e0238db` | `af6d0c9840bd53f4e5ff986714c9a67367bcbcf3bdd307477f11ec3bfa6974d7` | `aacf285df18cd94e…` / `aacf285df18cd94e…` **相同** |
| 3/4 | `4d3704ae8c5de010d2cf21f9fc03f16ad28441a3aec63aac14a6bf6ce55a47e4` | `7b377eb62528f1d5a20ddc2dfe3745e3698d8d50be0f0922123ad2a0cf82a5af` | `de864ad917d66e2e…` / `de864ad917d66e2e…` **相同** |
| 4/4 | `c0b54a7813503be7cde6019958017a42e8fdadc0ad031f416ba29297587cd9c0` | `ba592e4eba2521ec4a509136ec7918f3082d0351c108e0a080b9bff377e0c5ac` | `9f234b522ba0a8a9…` / `9f234b522ba0a8a9…` **相同** |

「文件 sha256 三个全变」的**原因是可枚举的**：2/4–4/4 相对 v2 只有三处行不同（`diff` 原文）——
① 首行 `From <commit sha>`（重新 commit 必然变）；② `Subject: [PATCH v2 n/4]` → `[PATCH v3 n/4]`；
③ `index <blob>..<blob>`（前一枚改了文件内容，blob 自然变）。hunk 的 `@@`/`-`/`+`/上下文行**逐字相同**，
即「diff 段 sha256 相同」那一列。**没有任何一行驱动代码在 2/4–4/4 里被改动。**

---

## ② m8-mdss 1/3 + 2/3：术语改成 3/3 的说法（diff 零变化）

### 改了什么（只有 commit message）

1/3 第一段：

```diff
-Some platforms provide more than one reset for the MDSS hardware block:
-beside the MDSS core reset, the SM8750 display clock controller also
-exposes a block reset for the MDSS core INT2 interrupt controller.
+Some platforms provide more than one reset for the MDSS hardware block.
+On SM8750 the display clock controller exposes a second one,
+DISP_CC_MDSS_CORE_INT2_BCR, which belongs to the second MDSS core domain
+that dispcc describes with its own GDSC (mdss_int2_gdsc) and its own
+clock family (disp_cc_mdss_mdp1_clk, disp_cc_mdss_ahb1_clk, ...).
```

2/3 第一段：

```diff
-msm_mdss_reset() acquires only the first reset listed in the MDSS
-device node.  Platforms can describe more than one MDSS block reset: the
-SM8750 display clock controller also provides a reset for the MDSS core
-INT2 interrupt controller, which is left out of reset when the
-bootloader hands over with the display block still running.
+msm_mdss_reset() acquires only the first reset listed in the MDSS
+device node.  Platforms can describe more than one MDSS block reset: on
+SM8750 the second one, DISP_CC_MDSS_CORE_INT2_BCR, belongs to the second
+MDSS core domain that dispcc describes with its own GDSC
+(mdss_int2_gdsc) and its own clock family (disp_cc_mdss_mdp1_clk,
+disp_cc_mdss_ahb1_clk, ...), and it is left out of reset when the
+bootloader hands over with the display block still running.
```

「interrupt controller」在两枚 message 里**零命中**；说法与 3/3 逐词一致（`mdss_int2_gdsc`、`disp_cc_mdss_*1_clk`）。

### 版本号（现查为准）

v5 **3/3 的 Subject 不带版本 token**：`Subject: [PATCH 3/3] arm64: dts: qcom: sm8750: describe the second MDSS block reset`
（只有 cover 是 `[PATCH v5 0/3] drm/msm/mdss: reset all block resets described in DT`）。
按「与 3/3 现值对齐」，新件两枚用 `[PATCH 1/3]` / `[PATCH 2/3]`，**不带 `v6`**；发送面要显式 v6 时只需在
每枚 Subject 插一处 `v6 `（不改 diff）。目录名仍按代次记 `m8-mdss-v6-20261202`。

### 出件范围

只出**两枚**（`0001-…mdss-common-describe-additio.patch`、`0002-…reset-all-block-resets-described-in-DT.patch`）。
3/3 **不重出**：它是这套术语的既有版本、diff 与 v5 逐字相同、且带三个 `Reviewed-by`
（`grep` 实测：`Reviewed-by: Abel Vesa` / `Dmitry Baryshkov` / `Konrad Dybcio` 全在 `/tmp/mdss-v6/out/0003-…patch:28-30`）。
**本轮没有碰过 3/3，所以三个 R-b 无丢失风险**（对应任务里「不要弄丢已有三个 Reviewed-by」——它们在 3/3，不在被改的两枚里）。

### 门禁原始输出（证明「sha 变了但 diff 段逐字相同」）

1）逐枚落树后 `git diff --full-index` 的 sha256（同一基线 v7.3-rc7 `24a19b953e2a3`）：

```
patch 1: v5-result=e74a6f6102e11116 v6-result=e74a6f6102e11116 same=YES
patch 2: v5-result=8e410d403bc76ff1 v6-result=8e410d403bc76ff1 same=YES
patch 3: v5-result=a0d48daf07a78b6e v6-result=a0d48daf07a78b6e same=YES
```

2）整个系列 `git am` 后的 tree hash：

```
v5 series tree       = 4881b33b64444e6fd58ebc97b49f5efff29a33ea
v6(after reword) tree = 4881b33b64444e6fd58ebc97b49f5efff29a33ea
TREES IDENTICAL
```

3）文件级 sha256（变的是 commit 身份，不是内容）：

| 枚 | v5 | v6 |
|---|---|---|
| 1/3 | `cd754db25773ebb1177f3c260ac52fcc9280946829da76ff4182310445b526d8` | `2cef2a3c39abea256809105596ad160871fac84fc7b61971a17d359f5736db17` |
| 2/3 | `12aed5c7e4d4d35250b4316019f32a303be3becb314d6288158cac0be9e2a6ef` | `639f6710445e82cc3a84eeecbf49f5a8c2d8101bbcca15fa91fd5e6761408312` |

4）checkpatch（`logs/checkpatch.log`）：两枚均 `total: 0 errors, 0 warnings, 0 checks`；
msg-style（`logs/msg-style.log`）：`VERDICT: GREEN`。

### 未做与原因

1/3 的 **diff** 里 binding 描述行仍是 `- description: MDSS core INT2 interrupt controller reset`
（`mdss-common.yaml` items 第 2 条）。本轮口径 = 「diff 零变化」，动它就是改 diff ⇒ **未改**；
要消这条措辞需另出一枚纯 binding 文字补丁（改 yaml description + 复跑 `dt_binding_check`）。

---

## ③ 板件 2/2：`&i2c10` 前移到 `&qupv3_2` 之前

### 改了什么

现役件 = `archive/topics/patches-upstream/elden-dts-v10-20261126/v10-0002-…`（v10 已投）。
新增节点块原序 `&gpi_dma2`(128) → `&qupv3_2`(132) → `&i2c10`(136) → `&tlmm`(193)；
改成 `&gpi_dma2`(128) → `&i2c10`(132) → `&qupv3_2`(189) → `&tlmm`(193)，即**全字母序**。
纯移动：`diff` 只有「删 132–135（`&qupv3_2` 四行）／在 190 之后加同四行」，`@@ -0,0 +1,136 @@` 行数不变。

### 出件位置与「为什么不是原位改」

- 新目录 `patches/upstream/board-dts-pending-20261202/`，文件名沿用 `v10-0002-…`（一眼看出是 v10 2/2 的 drop-in）。
- **不升版本、不单独发版**：目录 README 与本节都写明「等下次因实质改动重发时带上」。
- **没有原地改 v10 原件**：`archive/topics/patches-upstream/elden-dts-v10-20261126/` 带 `SHA256SUMS` + `SENT.md`，
  是已投审计件；改它会与 lore 归档和投递指纹脱节。
- 也没有写进任务里点名的 `patches/upstream/board-dts-single-20261113-sent-20261117/`：那个目录是**更早的 v7 已投件**
  （`Subject: [PATCH v7]`，不是同一代），把 v10 2/2 塞进去会混淆代次。这一处按「同代审计件不动」处理，
  若编排者要求放别处，一个 `mv` 即可。

### 门禁原始输出

```
old: apply --check rc=0
new: apply --check rc=0        # v7.4-rc3 aebb72744764（= v10 基线）
  DTC     arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dtb   # old / new 都编译成功
--- decompiled dts diff (stdout only): rc=0 lines=0
--- dtb sha:
      2 499fd5914d291c0ba2b698504683a0d4d64ffe005150d486dbf913ae6e5c68a0
```

即：两版 **dtb 二进制逐字节相同**（两处 `&`-引用落到的节点本来就存在于 `sm8750.dtsi`，DTS 里引用块的先后
不改变输出树）⇒ 这次重排是**纯排版，零行为变化**。
checkpatch `--strict --no-signoff`：`total: 0 errors, 1 warnings, 0 checks, 143 lines checked`
（唯一 W = `added, moved or deleted file(s), does MAINTAINERS need updating?`，与 v10 原文同位同因；`logs/checkpatch.log`）。

### 下一步

v10 之后第一次**因实质改动**重发时（板文件扩到 pcie/console 那一代，或 `elden-dts-v12` 折叠进板系列时），
用本文件替换该代 2/2，并在 `Changes in vN` 加一句「moved the i2c10 node before qupv3_2 for alphabetical ordering」。

---

## ④ novatek 4/4：回信草稿 A / B（**未发送、未改码**）

### 机器人意见核查（成立）

`drm_panel_prepare()`（v7.4-rc5 `drivers/gpu/drm/drm_panel.c`）：

```c
	if (panel->funcs && panel->funcs->prepare) {
		ret = panel->funcs->prepare(panel);
		if (ret < 0)
			goto exit;
	}
	panel->prepared = true;
```

即 `funcs->prepare == NULL` 时也照置 `prepared = true` ⇒ v2 4/4 邮件里「panels that never implement prepare() …
would then be skipped as well」这句**不成立**（bot 说得对）。**但**「bridge ops 跳过 `drm_panel_prepare()`」
这一半仍成立；且驱动侧 `panel->prepared ? 0 : -EIO` 的命中条件仍是「本驱动 prepare() 失败」——
这半句论证仍然有效。两份草稿都**先认错再讲保留/删除的理由**。

### 两份草稿（各 ≤12 行正文，人话，只写直接相关）

| 文件 | 立场 | 正文行数 |
|---|---|---|
| `out/mail-20261202/panel-4of4-reply-A.draft.txt` | 保留 `novatek_enable()`，删掉 message 里那句错误论断 | 11 |
| `out/mail-20261202/panel-4of4-reply-B.draft.txt` | 删掉 `novatek_enable()`，不在本系列改 core | 12 |

两份都是 `Subject: Re: [PATCH v2 4/4] …`、`In-Reply-To:` 指向 v2 4/4 的 MID
`<20261201103915.3503057-5-xiaqinghuan@mail.ustc.edu.cn>`，文末按既有体例带
`How this text was produced:` 的 AI 辅助披露行（与 `sm8750-tnoc-periphid-20261127/DRAFT-superseded-reply.txt` 同格式）。

### 推荐 = **A（保留）**，理由

1. **失败态是真的**：`novatek_prepare()` 失败后 `prepared` 仍为 false，而 bridge enable 链继续跑，
   `drm_panel_enable()` 里 `backlight_enable()` 会把背光点亮在没上电的面板上——这正是 sashiko v1 那条
   `[Medium]`（「enable 链在 prepare 失败后仍把面板标成 enabled」）指的现象。B 把它还原回去。
2. **B 的代价藏在别处**：B 说「和本系列之前一样」——但本系列之所以存在，就是为了修这一类生命周期 bug；
   删掉等于**承认不改**，还要在 cover 里解释为什么回到原状。
3. **A 的代码面最小**：两行 + 一个注释，只影响这一个面板；把它推进 `drm_panel_enable()`
   会改**所有**面板的 enable 路径（`drm_panel_enable()` 是 void，只能选择跳过，无法报错），是跨子系统改动，
   不该塞进 panel 驱动系列——草稿 A 已把这条写成「若维护者要，另发一枚」。
4. **A 唯一的成本**：v3 4/4 的 commit message 第二段要改一句（删掉 `funcs->prepare==NULL` 反例那句）。
   **本轮按口径没有动**（任务 ① 只授权 1/4 的 diff + v3 代次），需另起一轮或在下一次重建 v3 时带上。

### 未做与原因

- **不发信**（本轮口径）。两份草稿都带 `[DRAFT … not sent, awaiting approval]` 标记，发前按
  `scripts/send-approval.sh --request` 走二次核对。
- **不改码**（任务明确「只写回复草稿」）：v3 4/4 的代码与 message 保持 v2 原样。

---

## 未做清单（本轮全部）

| 项 | 原因 | 谁去做 / 何时 |
|---|---|---|
| ① cover 的 msg-style RED | 三条红均是**继承自已投 v2** 的结构性项（系列标题 83 字、含两段 changelog 的 41 行、9 段）；改就得重写 cover 文案，非本任务授权的改动 | 编排者/作者定：接受现状 或 允许重写 cover（缩标题 + 把 v2/v3 changelog 合段） |
| ② 1/3 diff 里 binding description 仍是「interrupt controller reset」 | 「diff 零变化」是本轮硬口径 | 下一轮可另出纯 binding 文字补丁（含 `dt_binding_check`） |
| ③ 不升版本、不进 v10 原件 | 板件当前「不可发」（v11 无 diff，等 binding 到位）；改已投审计件会破 `SHA256SUMS`/lore 对应 | 下次板件因实质改动重发时由该轮 worker 带上 |
| ④ 发信 / 改码 | 任务明确「只写回复草稿，不改码」；发信需放行 | 作者选定 A/B → 走 `send-approval.sh`；选 A 则同时改 4/4 message |
| 全件 | 不 commit、不改 `TASKS/`/`INDEX.md`/`scripts/`、不碰设备 | — |

## 落盘清单

- `patches/upstream/novatek-nt36536-panel-v3-20261202/`（5 枚 patch + `README.md` + `logs/{checkpatch,msg-style}.log`）
- `patches/upstream/m8-mdss-v6-20261202/`（2 枚 patch + `README.md` + `logs/{checkpatch,msg-style}.log`）
- `patches/upstream/board-dts-pending-20261202/`（1 枚 drop-in patch + `README.md` + `logs/checkpatch.log`）
- `out/mail-20261202/panel-4of4-reply-{A,B}.draft.txt`（2 份，未发送）
- 本报告
