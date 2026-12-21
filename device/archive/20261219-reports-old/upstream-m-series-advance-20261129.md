# 上游 M 系列推进（lane B：只备料/现查/起草，**零投递**）—— 2026-11-29

> **性质**：主机侧只读现查 + 草稿。**未发任何邮件**（今天 08:39 CST 的两封 M2 ping 是**父代理此前发出**的，本 lane 只取回原文存档）、
> 未推 patchwork、未 `git commit`/`push`、未 `make`、**未改** `TASKS/UPSTREAM.md`（台账以 §8「逐行 diff 建议」给父代理合并）。
> **时间窗**：`2026-11-29T02:43Z`（起）→ `02:5xZ`（收口）；主机 `date -u` = `Sat Nov 29 02:49:04 UTC 2026`。
> **本 lane 写入文件（仅 6 个，全部新建）**：`archive/20261219-reports-old/upstream-m-series-advance-20261129.md`（本文件）+ `out/mail-20261129/` 下 5 个（`README.md`、`p3-gamma-v3-resend-draft.txt`、`a2-battmgr-v3-rebase-notes.md`、`sent-ping-m2-a2-20261129.txt`、`sent-ping-m2-p3-20261129.txt`）。**未改动任何既有文件**（`patches/`、`TASKS/` 全树零改动，`git status` 只多本报告这一个未跟踪文件）。
> **判据层级**沿用 `archive/20261219-reports-old/upstream-m-series-recon-20261129.md` §1：L1 `torvalds/master`、L2 维护者树、L3 `linux-next master`，逐层分开写。
> **纪律**：查不到写「无法核实 + 原因」；`patchwork state` 不作证据（`PITFALLS #724`）；外网命令一律 `timeout -k`。

---

## §0 结论（六项，一句话各一）

| # | 项 | 结论 |
|---|---|---|
| 1 | **M2-A2**（battmgr power_now） | **仍需**：M12 的 `be5e7367bceb` 与 A2 五个 hunk **零重叠**，三树 `QCOM_BATTMGR_SM8750` 全 0；**「补 ping」这一案已于今天 `2026-11-29T00:39:10Z` 执行完**（父代理，lore 200/133800 B）⇒ 剩余动作只有「等」或「rebase 重做」。重做投 mainline **5/5 hunk 可直接应用（rc=0）**，投 next 需改 **2 处上下文** |
| 2 | **M2-P3**（DPU gamma LUT） | **未进 mainline/next**：三树 `dpu_crtc.c` 逐字节相同（54528 B），`_dpu_crtc_get_gc_lut()`（行 818）在 `if (!lut) return;` 后**无任何长度校验**；**ping 已于今天 `00:39:11Z` 发出**（lore 200/5628 B）⇒ 不重复起草 ping，改为起草**下一步 v3 重发**（`out/mail-20261129/p3-gamma-v3-resend-draft.txt`） |
| 3 | **M3-DTS v11** | **不可发**（现在）：v10 才在飞 **2.9 天**、1/2 已带 Krzysztof `Acked-by`、无任何人类新意见；v11 唯一作用是答 sashiko 两条 `[Medium]`，而 11-26 已裁决「不主动回机器人」。备料**不只是「门禁重跑」**：目录里没有 patch，需从 v10 复制改名 + 插 scope 节 + 2/2 changelog 两行 + 改 `SEND.sh` 断言，然后复跑四道门（DTB md5 应仍 `50f7cede…`） |
| 4 | **M6 DSI-PHY** | `Cc: stable` **适用**（判定链见 §4.2）：Dmitry 2026-11-27T20:26:**47**Z 的回帖原文就是 `Cc: <stable@vger.kernel.org>` + `Reviewed-by`；缺陷在 **7.2.y / 7.3.y 仍在**（`pll_enable_cnt=1` 预置存在、`dsi_7nm_phy_enable()` 内 0 次 muxes 写），6.12.y **无该计数器** ⇒ 不适用（也不会误伤）。**建议暂不发 v4**，v4 清单与 trailer 顺序见 §4.4 |
| 5 | **M3-6 WCN7861** | 建议 **明确关闭**（B 案），不并进 M3-DTS：现查三面全空（binding `wcn7861`=0、pwrseq `wcn7861`=0、`sm8750.dtsi` 无 `bluetooth` 节点），且 elden v10 的 2/2 **不含任何 wlan/bt 节点** ⇒ 没有消费者；功能面（Q34 的 BT 不可用）**已由补固件解决**，不依赖 DT。重开条件见 §5.3 |
| 6 | **M4-c camss v2（series 1197609）** | **未合入**：L1/L3 `camss-csid.c` 均 **32305 B**、`disable_clocks:`=0、`put_parent:`=0；patchwork 系列名 `media: camss: CSID power-on unwind and VFE stream handling`、日期 `2026-10-31T04:11:54` ⇒ 在审 **28.9 天**、零人类回复记录 |

**基线与「进树」层级（本轮全部重核，勿复用旧数）**：

```
torvalds/linux.git/plain/Makefile          VERSION=7 PATCHLEVEL=4 SUBLEVEL=0 EXTRAVERSION=-rc4   (81790 B)
next/linux-next.git/plain/Makefile?h=master VERSION=7 PATCHLEVEL=4 SUBLEVEL=0 EXTRAVERSION=-rc4  (82436 B)
```

⇒ **mainline 与 linux-next 都还是 `7.4.0-rc4`**：凡「已进 `for-7.5`/`for-next`」的件在 torvalds 里**必然** 404（层级差异，不是退步）。
⚠ 本轮发现一个**子代理读数错误**已由我独立复跑纠正：子代理报「主线 = 7.0.0-rc4」，实为 `7.4.0-rc4`（`grep -E '^(VERSION|PATCHLEVEL|SUBLEVEL|EXTRAVERSION) ='` 输出见上）。

---

## §1 M2-A2：内容级现查 + 两案

### 1.1 现查（可复跑，数字为实测）

```sh
timeout -k 5 60 curl -sSL -o /tmp/T.c -w 'T http=%{http_code} %{size_download}\n' \
 'https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git/plain/drivers/power/supply/qcom_battmgr.c'          # 200 51204
timeout -k 5 60 curl -sSL -o /tmp/N.c -w 'N http=%{http_code} %{size_download}\n' \
 'https://git.kernel.org/pub/scm/linux/kernel/git/next/linux-next.git/plain/drivers/power/supply/qcom_battmgr.c?h=master' # 200 56351
timeout -k 5 60 curl -sSL -o /tmp/S.c -w 'S http=%{http_code} %{size_download}\n' \
 'https://git.kernel.org/pub/scm/linux/kernel/git/sre/linux-power-supply.git/plain/drivers/power/supply/qcom_battmgr.c?h=for-next' # 200 56367
grep -c 'QCOM_BATTMGR_SM8750\|qcom,sm8750-pmic-glink\|sm8750_bat_psy_desc' /tmp/T.c /tmp/N.c /tmp/S.c   # 0 0 0
```

| 树 | 字节 | `QCOM_BATTMGR_SM8750` | `qcom,sm8750-pmic-glink` | `sm8750_bat_psy_desc` | `POWER_SUPPLY_PROP_POWER_NOW` 行号 |
|---|---|---|---|---|---|
| L1 torvalds | 51204 | 0 | 0 | 0 | 450（映射）/565（getter）/803,837,888,920（属性表） |
| L3 next | 56351 | 0 | 0 | 0 | 462/648/886,920,971,1003 |
| L2 `sre for-next` | 56367 | 0 | 0 | 0 | 同 next（16 B 差未逐字符 diff，grep 层无差异） |

**DT 前提重核（A2 的立论基础，别省）**：
`sm8750-mtp.dts`（200 / 34155 B）行 203–206 与 `sm8750-qrd.dts`（200 / 28931 B）行 196–199 都是
`compatible = "qcom,sm8750-pmic-glink", "qcom,sm8550-pmic-glink", "qcom,pmic-glink";`
⇒ 驱动无 SM8750 条目时按第二项落到 **SM8550** 变体，其属性表含 `POWER_NOW`（next 行 1003）⇒ 现象未变。

### 1.2 M12 `be5e7367bceb` 是否让 A2 主体失效？—— **否，只是行号漂移**

`be5e7367bceb`（30 行）只动三处（next 行号）：`qcom_battmgr_usb_set_property()`/`_is_writeable()` **1156–1180**、
`sm8350_usb_psy_desc` 两个回调 **1200–1201**、`qcom_battmgr_sm8350_callback()` 的 `case BATTMGR_USB_PROPERTY_SET` **1714**。
`commit/?id=be5e7367bceb` 三树：torvalds **404**、next **200**、sre **200**（＝仍是「维护者树 + next，未进 mainline」）。

A2 五 hunk 落点：enum `~24`、`sm8550_bat_props` `~917`、新 `sm8750_bat_psy_desc` `~936`、`of_variants` `~1644`、psy_desc 选择 `~1717`
⇒ **与上三处零行重叠、无语义交叉**（USB psy vs battery psy）。
**残差 = A2 全部内容**（不是「只剩一点」）。真正的 rebase 障碍来自**别的**提交：next 新增 `QCOM_BATTMGR_TAOYAO` 变体与
`xiaomi,taoyao-pmic-glink` 表项（行 502/540/1531/1786），以及 `qcom,kaanapali-pmic-glink`（行 1781）。

### 1.3 两案：前置工作量 / 门禁 / 风险 / 建议

| | 案 A：补一次合并 ping | 案 B：rebase 重做（v3） |
|---|---|---|
| 现状 | **已执行**（2026-11-29T00:39:10Z，MID `<179591275081.1950356.3705166610865085128@…>`，lore `t.mbox.gz` **200 / 133800 B**；原文 = `out/mail-20261129/sent-ping-m2-a2-20261129.txt`） | 未执行（需触发条件） |
| 前置工作量 | 0（已发） | ① 建 `patches/upstream/m2-a2-v3-20261129/`（从 10-27 件复制，**不改**已发件）；② 投 mainline 时**零改动**（实测 rc=0），投 next 时改 **2 处上下文**（enum 加 `QCOM_BATTMGR_TAOYAO,`；`of_variants` 加 taoyao 表项）；③ 补两处措辞（§1.5） |
| 门禁清单 | 无需（纯文本） | `git apply --check` ×2 基线 → `checkpatch --strict -` 0E/0W/0C → `qcom_battmgr.o` 编译 → DT 前提 `grep sm8750-pmic-glink` 仍命中 → `git range-diff` v2↔v3 → 收件人 dry-run（六条完整清单 = `out/mail-20261129/a2-battmgr-v3-rebase-notes.md` §5） |
| 风险 | ① 同题二问：10-28 已问过「保守版 or 保留属性」，ping 又写「any pointer on the preferred shape」；② ping 说「a one-liner gating the property」，**实件 +27/−2**，措辞不准会被反问 | ① 10-27 件**漏 `[PATCH v2]` 前缀**，v3 若沿用同线程会被误读为第三次重发；② 基线选错会白做（投 linux-pm 用 mainline 基线即可）；③ `suspend-drain-rate.sh:85` 读 `power_now`，落地后要同步改（recon §6.1 S6） |
| 建议 | **当前就是这一案**：保持不动，观察 ≥10 天（至 `2026-12-09`） | **触发才做**：触发 = ① 至 12-09 仍零维护者发言；② 或 Konrad/Sebastian 回信定形状（保守版 / flag 版 / 只改 message）。**优先级：投 mainline 基线（rc=0），不要为了迁就 next 而先改上下文** |

### 1.4 ★时间线更正（对账报告与本 lane 的差异，父代理合并时用）

`archive/20261219-reports-old/upstream-m-series-recon-20261129.md` §2 与 `TASKS/UPSTREAM.md` M2 行都写「静默 ≈32.4 天」（从 10-27 重发算）。
lore 线程 `t.mbox.gz`（200 / 133800 B）实际有 **24 封**：Konrad Dybcio **9 封（10-15 → 10-23）**、Fenglin Wu 1 封、Taniya Das 1 封、我方 13 封（含 ping）。
**最后一次维护者发言 = `2026-10-23T13:57:29Z`（`<84483ae1-1fbb-4219-a829-5867feb8bb17@oss.qualcomm.com>`）⇒ 至今 36.5 天**。
⇒ 台账应写「维护者 36.5 天未发言」，不是「静默 32.4 天」（后者会掩盖：10-23 之后就一直没回）。

### 1.5 v3 必须修的两处措辞（否则会被反问）

1. ping 里「**a one-liner** gating the property」≠ 实件 `+27 −2`。
2. 「preferred shape」这一问 10-28 已问过（原话「would you take the conservative version … or … keep the property and only fix the commit message」）
   ⇒ v3 应把它降级成一行附注，别再当选择题问第二次。

---

## §2 M2-P3（DPU gamma LUT）：未进树 + 下一步草稿

### 2.1 内容级现查

```sh
timeout -k 5 60 curl -sSL -o /tmp/Td.c -w 'http=%{http_code} %{size_download}\n' \
 'https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git/plain/drivers/gpu/drm/msm/disp/dpu1/dpu_crtc.c'   # 200 54528
timeout -k 5 60 curl -sSL -o /tmp/Nd.c -w 'http=%{http_code} %{size_download}\n' \
 'https://git.kernel.org/pub/scm/linux/kernel/git/next/linux-next.git/plain/drivers/gpu/drm/msm/disp/dpu1/dpu_crtc.c?h=master' # 200 54528
cmp /tmp/Td.c /tmp/Nd.c && echo IDENTICAL        # IDENTICAL（逐字节）
grep -n '_dpu_crtc_get_gc_lut' /tmp/Td.c         # 818（定义）、889（调用）
grep -c 'lut_size\|gamma_lut_size' /tmp/Td.c     # 0
```

**mainline 原文（行 818–833，逐字）**：

```c
static void _dpu_crtc_get_gc_lut(struct drm_crtc_state *state,
		struct dpu_hw_gc_lut *gc_lut)
{
	struct drm_color_lut *lut;
	int i;
	u32 val_even, val_odd;

	lut = (struct drm_color_lut *)state->gamma_lut->data;

	if (!lut)
		return;

	/* Pack 1024 10-bit entries in 512 32-bit registers */
	for (i = 0; i < PGC_TBL_LEN; i++) {
		val_even = drm_color_lut_extract(lut[i * 2].green, 10);
```

⇒ 只判空不判长度，`PGC_TBL_LEN*2` 项无条件读 ⇒ 短 blob 越界读**在 mainline 与 next 都仍存在**。
⇒ 任务里「若已进 mainline/next ⇒ 结论『上游已做』+提交号」的**前提不成立**：无提交号可给。

### 2.2 ping 已发（所以本 lane 不再起草 ping）

`2026-11-29T00:39:11Z`，MID `<179591275120.1950387.17579495841689048012@…>`，`In-Reply-To` = v2 原件
`<20261117052046.32092-1-…>`，lore `t.mbox.gz` **200 / 5628 B**，线程共 **2 封**（v2 + ping，**零人类回复**）。
原文存档 = `out/mail-20261129/sent-ping-m2-p3-20261129.txt`（从 lore 逐字取回）。

### 2.3 起草产物（只起草）

`out/mail-20261129/p3-gamma-v3-resend-draft.txt`：v3 **重发**用的 Subject/收件人/正文/changelog + 五条 lore 链接
（原缺陷报告、P1 撤稿、v1、v2、ping）+ AI 披露 + `§GATES` 与 `§OPEN`（`Fixes:` sha 与「atomic 上下文 kzalloc」未修项的写法留给投递前补齐）。
**触发**：ping 后 ≥10 天零回复（≈`2026-12-09` 之后）或维护者要求 rebase/改错误路径。
**实测可用性**：v2 件对 `7.4-rc4` 的 `dpu_crtc.c` `git apply --check` **rc=0**，对 next 也 **rc=0**（两树文件逐字节相同）。

---

## §3 M3-DTS v11：现查 + 可发性判定

### 3.1 合入面（L1/L2/L3 全 0 命中，与 recon 一致，本轮独立复跑）

```sh
for u in torvalds/linux.git/plain next/linux-next.git/plain; do
  timeout -k 5 60 curl -sSL -o /tmp/qy.yaml -w "$u http=%{http_code} %{size_download}\n" \
   "https://git.kernel.org/pub/scm/linux/kernel/git/$u/Documentation/devicetree/bindings/arm/qcom.yaml"
  grep -c elden /tmp/qy.yaml ; done
```

| 端点 | http | 字节 | `grep -c elden` |
|---|---|---|---|
| L1 `qcom.yaml` | 200 | 39790 | **0** |
| L3 `qcom.yaml`（`?h=master`） | 200 | 41024 | **0** |
| L2 `qcom for-next`（子代理报） | 200 | 41024 | **0** |
| L1/L3 `arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dts` | **404 / 404** | — | — |
| 对照 `sm8750-qrd.dts`（证明路径拼写对） | 200 | 28931 | — |

**v11 的「Waiting on bindings」前提仍成立**：`willsemi,wl2868c.yaml` → torvalds **404**、next **200**
（⇒ 仍在维护者树 + next，`7.5` 窗口未开，与 cover 里的承诺不自相矛盾）。

### 3.2 v11 备料账：不是「只缺门禁重跑」

| 项 | 现状 | 要做什么 |
|---|---|---|
| patch 文件 | **0 个**（目录只有 `README.md` + `cover-scope-section.txt`，2000 + 2724 B） | 从 `elden-dts-v10-20261126/` 复制 `v10-0000/0001/0002`、`GATES.md`、`SEND.sh` 并按代次改名 |
| cover | 缺 scope 节 | 把 `cover-scope-section.txt` 第一段插到 `Waiting on bindings` **之上**（Krzysztof 要求依赖陈述靠前） |
| 2/2 changelog | 缺两行 | 按 `cover-scope-section.txt` 的三行块加 |
| `SEND.sh` | 断言串仍是 v10 | 三段断言（v3 前缀式、cover 串、Tested/Acked 串）需按新文本改，改后跑 `--dry-run` |
| 门禁 | 未跑（v10 的账在 `GATES.md`；DTB `50f7cede1d01a45f9c1eb647b4577cc4` 出现 3 次） | 四道：`git apply --check` ×2、checkpatch（1/2、2/2）、`dtbs_check`（elden/mtp/qrd → elden 诊断 1/0，加 wl2868c binding 后 0）、编单 DTB md5 应**仍为** `50f7cede…`（内容未变）|

### 3.3 可发结论：**现在不可发**

判据（三条，任一不满足即不发）：
1. **无新内容**：v11 的 DTS 与 v10 **逐字节相同**（11-26 裁决 (A)：不为答机器人改 DTS）；
2. **无人类要求**：v10 线程（`20261126052057.1544590-1`）至今仅 sashiko 两条 `[Medium]`（binding 缺失 / 缺 core boot 节点），
   两条都已在 v10 cover 声明为「范围外/已知依赖」；Krzysztof 对新内容的唯一人类意见是 **1/2 的 `Acked-by`（11-25T12:04:02Z，v10 已带上）**；
3. **在飞时间不足**：v10 才 **2.9 天**；同批「等回信」件里 M6 也是 11-26 发出，说明该批次尚未进入维护者阅读期。

⇒ **动作 = 不发**；等两类触发之一：① Krzysztof/Bjorn/Conor 对 v10 **正文**提意见（尤其「等 binding」措辞或拆片顺序）；
② v10 静默到 `2026-12-10`（14 天）且 1/2 仍未进 `qcom for-next` ⇒ 那时发**一封 ping**（不是 v11）。

---

## §4 M6 DSI-PHY：`Cc: stable` 核定 + v4 清单

### 4.1 现查（含维护者回帖原文）

```sh
timeout -k 5 60 curl -sSL -o /tmp/m6.gz -w 'http=%{http_code} %{size_download}\n' \
 'https://lore.kernel.org/all/20261126052049.1544229-1-xiaqinghuan@mail.ustc.edu.cn/t.mbox.gz'   # 200 9360
```

线程 **2 封**：我方 v3（`2026-11-26T05:20:49Z`）+ Dmitry（`Fri, 27 Nov 2026 22:26:47 +0200` = **`20:26:47Z`**，
MID `<oj34ljpmxdycfa6igp7bw7ruk6fuukyxmpnneir66eagrm7itl@czqpnm3r66d4>`），去掉引用后**逐字全文**：

```
Cc: <stable@vger.kernel.org>

Reviewed-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
```

⚠ **台账/对账报告写的 R-b 时间是 `20:26:52Z`，实测头部是 `+0200 22:26:47` ⇒ `20:26:47Z`**（差 5 s，应是归档渲染差；以头部为准）。

合入面（未取件）：

| 树 | 字节 | `PLL_SYSTEM_MUXES` | 行号 |
|---|---|---|---|
| L1 torvalds | 47664 | **2** | 417（`writel(0,…)`）/ 439（bias helper 内 `writel(0xc0,…)`） |
| L3 next | 47664 | 2 | 同上 |
| L2 `msm-next`（freedesktop raw） | 47680 | 2 | 同上 |

`dsi_7nm_phy_enable()` 起始行 **960**（三树一致），**函数体内该寄存器出现 0 次** ⇒ v3 的写仍未进任何树。

### 4.2 `Cc: stable` 是否适用 —— **适用**（判定链四步，每步可查）

1. **维护者明确要求**：Dmitry 的回帖正文第一行就是 `Cc: <stable@vger.kernel.org>`（不是泛指，是给我们抄的 trailer）。
2. **规则面**：`Documentation/process/stable-kernel-rules.rst`（torvalds 200 / 9052 B）Option 1 = 「在 sign-off 区加 `Cc: stable@vger.kernel.org`」，
   且 `submitting-patches.rst`（200 / 41791 B）行 614–616 明写「**`Fixes:` 标签不替代 `Cc: stable` 的要求**」⇒ 本件已有 `Fixes: cb55f39bf7b1`（commit 页 200，标题逐字
   `drm/msm/dsi/phy: Fix reading zero as PLL rates when unprepared`），仍需显式 Cc。
3. **「真 bug、有人被咬」**：面板只亮背光不出图（本机 + 小米 Pad 5 Pro 的 `Tested-by: Jianfeng Liu`），不是理论竞态；1 行改动 < 100 行门槛。
4. **stable 树里 bug 是否存在**（决定会不会成噪音）：

```sh
for b in linux-6.12.y linux-7.2.y linux-7.3.y; do
  timeout -k 5 60 curl -sSL -o /tmp/dp_$b.c "…/stable/linux.git/plain/drivers/gpu/drm/msm/dsi/phy/dsi_phy_7nm.c?h=$b"; done
grep -n 'pll_enable_cnt = 1\|PLL_SYSTEM_MUXES' /tmp/dp_linux-7.3.y.c
```

| stable 分支 | 文件 | `pll_enable_cnt` | 预置 `pll_enable_cnt = 1` | `PLL_SYSTEM_MUXES` 计数 | 判 |
|---|---|---|---|---|---|
| `linux-6.12.y` | 40509 B | **0 次**（无该计数器） | — | 2（364/374） | **bug 不存在** ⇒ 不需要 |
| `linux-7.2.y` | 47680 B | 有 | **行 1094** | 2 | **bug 存在** ⇒ 需要 |
| `linux-7.3.y` | 47680 B | 有 | **行 1094** | 2 | **bug 存在** ⇒ 需要 |

⇒ 结论：**`Cc: <stable@vger.kernel.org>` 适用，可加 `# 7.2+` 之类的版本注释（可选）**；因为 v3 的 hunk 上下文（`REG_DSI_7nm_PHY_CMN_CTRL_0` 写入后一行）
在 7.2.y/7.3.y 逐字一致（实测 `git apply --check`：对 L1 rc=0、对 `msm-next` rc=0），backport 无需改写。
🚩 反例口径：**不要**按 Bryan 对 iris 1/3 的口径硬套——Bryan 之所以要 stable，是因为那条是主线已存在的 ABI 字符串 bug；
本件之所以要 stable，是因为**缺陷在 7.2+/7.3+ 仍在且维护者自己提了 `Cc: stable`**，两者依据不同，别在文书里混引。

### 4.3 建议：**暂不发 v4**

理由：① R-b + `Cc: stable` 都已在维护者回帖里，`msm` 维护者取件时按惯例会把它们带进提交；
② v4 零代码改动，只多两行 trailer ⇒ 属「无新内容的重复投递」，与 v2→v3 那次（有 Tested-by + 线程修复）不同；
③ 台账口径已是「不道谢、不重投」。

### 4.4 v4 重发清单（**只在被要求时**执行，含 trailer 顺序）

1. 件：复制 `patches/upstream/m6-dsi-phy-v3-20261126/` → `…/m6-dsi-phy-v4-202612xx/`（**不改 v3 sent 件**）。
2. commit message：`diff --git` 段与 v3 **逐字节相同**（`cmp` 验证）；`Subject` 改 `[PATCH v4]`。
3. **trailer 顺序**（自 `Fixes:` 起，`Signed-off-by` 必须最后；`Cc: stable` 属 sign-off 区，不是邮件头）：

```
Fixes: cb55f39bf7b1 ("drm/msm/dsi/phy: Fix reading zero as PLL rates when unprepared")
Cc: <stable@vger.kernel.org>	# 7.2+   ← 可省注释，但别写成邮件收件人
Tested-by: Jianfeng Liu <liujianfeng1994@gmail.com>          ← 收到时间 2026-11-26T03:23Z（先）
Reviewed-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>  ← 2026-11-27T20:26:47Z（后）
Signed-off-by: Xu Qianhui <xiaqinghuan@mail.ustc.edu.cn>
```

（顺序依据：`Fixes:` 属「来源定位」放段首、`Cc: stable` 紧随（stable-rules Option 1「sign-off area」）、
其余 trailer 按**收到时间**追加（`b4 am -t` 的默认行为），`Signed-off-by` 恒为最后一枚。）
4. `---` 线下：`Changes in v4: no code change; added Cc: stable as requested by Dmitry; Reviewed-by carried over.`
5. 门禁：`git apply --check`（L1 + msm-next，均 rc=0）→ `checkpatch --strict -`（历史 0E/0W/0C）→ `SEND.sh --dry-run`
   （断言需加：`^Cc: <stable@vger.kernel.org>` 恰 1 行、`Reviewed-by` 在 `Signed-off-by` 之前）。
6. 收件人：沿用 v3 的 11 个（含 `liujianfeng1994@gmail.com`）；**不要**把 `stable@vger.kernel.org` 放收件人。

---

## §5 M3-6 WCN7861：并进 M3-DTS vs 明确关闭

### 5.1 现查（三面全空，且 binding 路径已迁）

```sh
# binding 实际路径 = Documentation/devicetree/bindings/regulator/qcom,qca6390-pmu.yaml（power/sequencing/ 下不再有）
timeout -k 5 60 curl -sSL -o /tmp/qca.yaml -w 'http=%{http_code} %{size_download}\n' \
 'https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git/plain/Documentation/devicetree/bindings/regulator/qcom,qca6390-pmu.yaml'  # 200 6124
grep -c wcn7861 /tmp/qca.yaml                          # 0   （有 wcn6750/6755/6855/7850；行 22/27-29/145/159/176）
timeout -k 5 60 curl -sSL -o /tmp/pw.c -w 'http=%{http_code} %{size_download}\n' \
 '…/torvalds/…/drivers/power/sequencing/pwrseq-qcom-wcn.c'   # 200 16375（613 行）
grep -ci wcn7861 /tmp/pw.c                             # 0
timeout -k 5 60 curl -sSL -o /tmp/sm.dtsi '…/sm8750.dtsi'   # 200 173261
grep -c 'bluetooth' /tmp/sm.dtsi                       # 0
```

| 面 | 现查 | 判 |
|---|---|---|
| binding `qcom,qca6390-pmu.yaml` | 6124 B，`wcn7861` **0** | 未合入 |
| `pwrseq-qcom-wcn.c` | 16375 B（613 行），`wcn7861` **0** | 未合入 |
| `sm8750.dtsi` | 无 `bluetooth` 节点（0） | 上游连 BT 节点都没有 |
| elden v10 2/2 | **无任何 wlan/bt/pwrseq 节点**（`grep -n 'bluetooth\|wcn\|pwrseq' = 0`） | 我方板 DTS 也没有消费者 |
| 我方备料 | `patches/upstream/m3-6-2026-10-13/` 两枚（binding enum + pwrseq 复用 wcn7850 轨道/BT 时序），**无 SENT.md** | 从未投 |
| 备料可用性 | 两枚对 `7.4-rc4` 的对应文件 `git apply --check` **rc=0 / rc=0**（binding 路径已是 `regulator/`，与上游一致） | rebase 成本 ≈0 |

### 5.2 两案材料

| | 案 A：并进 M3-DTS（无线片） | 案 B：明确关闭 |
|---|---|---|
| 机制可行性 | **部分不可行**：`pwrseq-qcom-wcn.c` 是**驱动**改动，不能塞进 `arm64: dts: qcom:` 系列（不同子系统/维护者）；能并进去的只有 DT 节点，而节点又依赖驱动先有 `wcn7861` 支持 ⇒ 至少两串：①`power: sequencing`/`regulator` 串（2 枚现成件）②elden DTS 无线串（新节点 + 上游 review） | 无需动作，只改台账 |
| 前置工作量 | ① 两枚件重跑门禁（apply ×2 rc=0 已测、checkpatch 0E/0W/0C 历史值需复跑、`dt-doc-validate`、`drivers/power/sequencing/` 编译）；② DTS 侧要新增 `vs-wcn7861` regulator + `bluetooth` 节点 + pwrseq 引用（≈40–60 行，且**上游 sm8750.dtsi 连 bluetooth 节点都没有** ⇒ 很可能被要求先加 SoC 级节点）；③ 串间依赖必须分轮投（binding 先进 next 才能过 `dtbs_check`） | 0 |
| 判据 | ① 两枚件过门禁并被取；② elden DTS 的 `dtbs_check` 新增诊断 0；③ **功能判据**：BT/WiFi 电源由 OS 控制（现无此需求，见下） | ① 台账写「关闭 + 重开条件」；② 台账不再出现「备料」幻觉 |
| 风险 | ① **无消费者**：v10 2/2 明确只做「板骨架 + 相机 PMIC」，Wi-Fi/BT 属「later, each with its own bindings」；② 上游 SoC dtsi 无 bluetooth 节点 ⇒ 板级节点无处可挂；③ 与 `archive/20261219-reports-old/upstream-policy-20261013.md` 的「Q3 违例」边界紧邻（vendor `vreg_cfgs`/AOSS PDC 已剔除，剩下的是纯 enum + 轨道复用，风险可控但无收益） | 若将来 S3/rfkill 需要 OS 侧断电，需重开（见 5.3） |
| 功能面 | **不需要**：`TASKS/GAPS.md` Q34 已定案——BT 不可用的真因是**外设固件缺 `qca/tmel_peach_20.elf`**（补文件即 `hci0 UP RUNNING`），属发行版打包，与 DT/pwrseq 无关 | — |

### 5.3 建议：**B 案（明确关闭）**，并把重开条件写死

重开条件（任一）：
1. `sm8750.dtsi` 上游出现 `bluetooth`/`wifi` 节点（届时板级节点才有挂点）；
2. 出现「OS 必须控制 WCN7861 供电」的实测需求（例如 s2idle/S3 下 WCN 不掉电导致耗电，或 `rfkill block` 必须真断电）；
3. 上游有人先提 `qcom,wcn7861-pmu`（届时我方两枚件按 5.1 的 rc=0 直接 rebase 复用）。

台账写法见 §8-M3-6。

---

## §6 M4-c camss（series 1197609 v2）：未合入

```sh
timeout -k 5 60 curl -sSL -o /tmp/cs.c -w 'http=%{http_code} %{size_download}\n' \
 '…/torvalds/…/drivers/media/platform/qcom/camss/camss-csid.c'   # 200 32305
grep -c 'disable_clocks:' /tmp/cs.c      # 0
grep -c 'put_parent:' /tmp/cs.c          # 0
```

| 树 | 字节 | `disable_clocks:` | `put_parent:` |
|---|---|---|---|
| L1 torvalds | **32305** | 0 | 0 |
| L3 next | **32305**（与 L1 同尺寸） | 0 | 0 |

我方 v2 件（`patches/upstream/m4-camss-v2-20261031/`：`v2-0001-…csid-unwind…`、`v2-0002-…video-stream…`）的 unwind 标签名就是
`disable_clocks:`/`put_parent:` ⇒ **两枚均未合入**，与「在审」一致。
Patchwork（`patchwork.kernel.org/api/1.2/series/1197609/`，200）：`name` = `media: camss: CSID power-on unwind and VFE stream handling`、
`date` = `2026-10-31T04:11:54`、`patches[].state` 两项均为 **null**（`state` 不作证据，`PITFALLS #724`）⇒ 判据仍以树内 grep 为准。
**在审 28.9 天、零人类回帖记录**（`archive/20261219-reports-old/comms-track-20261129.md` 无 camss 条目）⇒ 建议：与本轮 M2 同批口径处理——
**到 `2026-12-09` 仍静默则发一封 ping（挂 v2 cover）**，不重投 v3。

---

## §7 与对账报告的差异汇总（父代理合并时优先用本表）

| # | 对账报告（`upstream-m-series-recon-20261129.md`） | 本 lane 实测 | 处理建议 |
|---|---|---|---|
| C1 | A2「静默 ≈32.4 天」（从 10-27 重发算） | 维护者最后发言 **10-23T13:57:29Z ⇒ 36.5 天**；线程共 24 封（$&） | 台账写「维护者 36.5 天未发言」，并注明「A2 有 12 封人工评审史」 |
| C2 | P3「不在在飞清单 ⇒ 建议并入 M2 统一处置」 | **两件 ping 已于 11-29T00:39Z 发出**（lore 200/133800 与 200/5628） | M2 行改成「ping 已发（11-29），等回信至 12-09；之后 rebase 重做」 |
| C3 | M6 R-b 时间 `20:26:52Z` | 头部 `Fri, 27 Nov 2026 22:26:47 +0200` = **20:26:47Z** | 台账用 20:26:47Z |
| C4 | M6「连带待办 = 按 Bryan/sashiko 口径补 `Cc: stable`（若适用）」 | **适用且已有判定链**（维护者原文 + 7.2.y/7.3.y 存在、6.12.y 不存在） | 台账写成结论，不留「若适用」 |
| C5 | M3-6「待裁：并入或关闭」 | 两案材料齐（§5）；建议 **B 关闭**，重开条件三条 | 台账落 B 案 + 重开条件 |
| C6 | M4-c「在审」无时间 | 系列日期 `2026-10-31T04:11:54` ⇒ **28.9 天** | 台账补天数与 12-09 时点判据 |
| C7 | （未记）子代理把主线版本读成 `7.0.0-rc4` | 实测 `7.4.0-rc4`（T/N Makefile 双树同） | 本节留档：**版本号必须 `grep -E '^(VERSION|PATCHLEVEL|SUBLEVEL|EXTRAVERSION) ='` 打印四行，别用拼接** |

---

## §8 台账建议 diff（`TASKS/UPSTREAM.md` §7；**只给建议，未改文件**）

> 形态：每行为「锚点（该行现有尾部原文）→ 追加内容」。均为**行尾追加**，不重写既有文字；父代理逐条 `edit` 即可。
> 行号 = 2026-11-29 10:4x CST 的 `TASKS/UPSTREAM.md`（`M2` = 26、`M3-DTS` = 28、`M3-6` = 29、`M4` = 30、`M6` = 33）。

**D1 — M2 行（第 26 行）**

```
- 锚点：… A2 基线 `7.3-rc7` 而 mainline 已 `7.4-rc4` ⇒ 需二选一：补一次合并 ping，或判作废重做（重做须 rebase + 重跑门禁）。 |
+ 改为：… A2 基线 `7.3-rc7` 而 mainline 已 `7.4-rc4`。**★2026-11-29 两件 ping 均已实发**（`2026-11-29T00:39Z`：A2 `<179591275081.1950356.…@mail.ustc.edu.cn>`，lore `t.mbox.gz` 200/133800 B；P3 `<179591275120.1950387.…@…>`，200/5628 B；原文存档 `out/mail-20261129/sent-ping-m2-*.txt`）⇒ 现等回信至 **2026-12-09**；届时仍静默则 rebase 重做（重做账 = `out/mail-20261129/a2-battmgr-v3-rebase-notes.md`：**投 mainline `7.4-rc4` 五 hunk `git apply --check` rc=0；投 next 需改 2 处上下文**〔enum 加 `QCOM_BATTMGR_TAOYAO,`、`of_variants` 加 taoyao 表项〕；P3 同）。**时间线更正**：A2 不是「无人理」——lore 线程共 24 封（我方 13 / Konrad Dybcio 9 / Fenglin Wu 1 / Taniya Das 1），Konrad 的 9 封跨 10-15→10-23，**维护者最后发言 = `2026-10-23T13:57:29Z`（`<84483ae1-…>`）⇒ 36.5 天未发言**（旧记「静默 32.4 天」按 10-27 重发算，会掩盖这一点）。内容面：M12 的 `be5e7367bceb` 与 A2 五 hunk **零重叠**（三树 `QCOM_BATTMGR_SM8750`/`qcom,sm8750-pmic-glink`/`sm8750_bat_psy_desc` 全 0；T=51204 B / N=56351 B / S=56367 B）⇒ A2 主体**未被上游覆盖**。P3 三树 `dpu_crtc.c` 逐字节相同（54528 B），`_dpu_crtc_get_gc_lut()`（818）仍无长度校验 ⇒ 未合入。 |
```

**D2 — M3-DTS 行（第 28 行）**

```
- 锚点：… 合入状态不受影响（三处 `elden` 在 mainline/next 仍 0 命中）。 |
+ 改为：… 合入状态不受影响（三处 `elden` 在 mainline/next 仍 0 命中）。**★2026-11-29 可发性判定 = 现在不可发**：v11 **不含任何 DTS 改动**（与 v10 内容相同；11-26 裁决 (A)：不为答机器人改 DTS）、v10 才在飞 2.9 天、**唯一人类意见是 Krzysztof 对 1/2 的 `Acked-by`（`2026-11-25T12:04:02Z`，v10 已带）**；sashiko 两条 `[Medium]`（binding 缺失 / 缺 core boot 节点）都已在 v10 cover 声明为范围外或已知依赖。备料不「只缺门禁」：目录内 **0 个 patch**，需「复制 v10 三件改名 + 插 scope 节 + 2/2 changelog 两行 + 改 `SEND.sh` 三段断言」再复跑四道门（DTB md5 应仍 `50f7cede1d01a45f9c1eb647b4577cc4`）。观察判据：`qcom.yaml` `grep -c elden` 从 0 变 1 = 1/2 被取件；至 `2026-12-10`（14 天）仍静默且未取件 ⇒ 发**一封 ping**（不发 v11）。「Waiting on bindings」前提仍成立：`willsemi,wl2868c.yaml` torvalds **404** / next **200**。 |
```

**D3 — M6 行（第 33 行）**

```
- 锚点：… 现查 mainline `dsi_7nm_phy_enable()` 仍无该写 ⇒ 未合入。 |
+ 改为：… 现查 mainline `dsi_7nm_phy_enable()` 仍无该写 ⇒ 未合入。**★2026-11-29 定稿**：R-b 时间按回帖头部更正为 **`2026-11-27T20:26:47Z`**（`Fri, 27 Nov 2026 22:26:47 +0200`，MID `<oj34ljpmxdycfa6igp7bw7ruk6fuukyxmpnneir66eagrm7itl@czqpnm3r66d4>`；旧记 `20:26:52Z` 差 5 s）；**`Cc: stable` 判定 = 适用**（Dmitry 回帖正文第一行即 `Cc: <stable@vger.kernel.org>`；`stable-kernel-rules` Option 1 = 加在 sign-off 区；`submitting-patches` 行 614–616 明写 `Fixes:` 不替代 `Cc: stable`；**缺陷在 `linux-7.2.y`/`linux-7.3.y` 仍在**〔`pll_enable_cnt = 1` 预置行 1094、`dsi_7nm_phy_enable()` 内 muxes 写 0 次〕，`linux-6.12.y` 无该计数器 ⇒ 不适用的分支也不会误伤）⇒ **不发 v4**（零代码改动 + trailer 已在维护者手里），v4 清单与 trailer 顺序备在 `archive/20261219-reports-old/upstream-m-series-advance-20261129.md` §4.4。观察点：`msm-next` 的 `PLL_SYSTEM_MUXES` 计数从 2 变 3，或 `dsi_7nm_phy_enable()`（行 960）内出现该写 = 已被取件。 |
```

**D4 — M4 行（第 30 行，只动 camss 那条补记）**

```
- 锚点：… M4-a aw86927 v4 连 `dtor/input.git next` 也 0 命中（`grep -c AW86937` = 0）。 |
+ 改为：… M4-a aw86927 v4 连 `dtor/input.git next` 也 0 命中（`grep -c AW86937` = 0）。**★2026-11-29 补时间**：M4-c 系列 1197609（`media: camss: CSID power-on unwind and VFE stream handling`）patchwork `date = 2026-10-31T04:11:54` ⇒ **在审 28.9 天、零人类回帖**；`patches[].state` 两项均 `null`（不采信）。判据仍用内容级：L1/L3 `camss-csid.c` 均 32305 B、`disable_clocks:`=0、`put_parent:`=0。**处置口径与 M2 同批**：至 `2026-12-09` 仍静默 ⇒ 发一封 ping（挂 v2 cover），不重投 v3。 |
```

**D5 — M3-6 行（第 29 行）**

```
- 锚点：… | `archive/20261219-reports-old/m3-series-plan-20261013.md`、`TASKS/GAPS.md` Q34 |
+ 改为：… | **★2026-11-29 决策材料齐（建议 B：明确关闭）**：现查三面全空 —— binding 已迁到 `Documentation/devicetree/bindings/regulator/qcom,qca6390-pmu.yaml`（6124 B，`wcn7861`=0；有 wcn6750/6755/6855/7850）、`pwrseq-qcom-wcn.c`（16375 B / 613 行，`wcn7861`=0）、`sm8750.dtsi` **无 `bluetooth` 节点**；且 elden v10 的 2/2 **不含任何 wlan/bt/pwrseq 节点** ⇒ **无消费者**。功能面不依赖 DT（`GAPS.md` Q34 已定因 = 外设固件缺 `qca/tmel_peach_20.elf`，补文件即好，属发行版打包）。A 案（并进 M3-DTS）机制上也不成立：`pwrseq-qcom-wcn.c` 是驱动改动，不能进 `arm64: dts: qcom:` 系列；两枚备料对 7.4-rc4 `git apply --check` **rc=0/rc=0**（rebase 成本 ≈0）⇒ 留作素材。**重开条件**（任一）：① 上游 `sm8750.dtsi` 出现 `bluetooth`/`wifi` 节点；② 出现「OS 必须控制 WCN7861 供电」的实测需求（S3/rfkill 真断电）；③ 上游有人先提 `qcom,wcn7861-pmu`。 | `archive/20261219-reports-old/m3-series-plan-20261013.md`、`TASKS/GAPS.md` Q34、`archive/20261219-reports-old/upstream-m-series-advance-20261129.md` §5 |
```

**D6 — `archive/20261219-reports-old/upstream-status-20261125.md` §0（次要，可选）**

```
- 锚点：「1 个系列已进树」
+ 改为：「1 个系列已进**维护者树 + linux-next**（未进 mainline，`7.4-rc4`）」
```

---

## §9 未闭环 / 诚实边界

1. **未发任何邮件**。本文两处「已发」都是**父代理今天 08:39 CST 发出**的件，我只从 lore 取回原文存档（`out/mail-20261129/sent-ping-*.txt`）。
2. **未 pitch/rebase 任何补丁**：`patches/` 全目录零改动；v3/v4 只到「清单 + 草稿」。
3. **未跑 build**：DTB md5 `50f7cede…` 引自 v10 `GATES.md`（3 处一致），本 lane **未复跑编译**；`build/elden-tree` 存在但未动。
4. **next 与 sre 两份 `qcom_battmgr.c` 差 16 B（56351 vs 56367）未逐字符 diff**，仅在 grep 层确认三处关键串为 0（差 16 B 可能是 `sre for-next` 多带回一行）。
5. **未核 patchwork `/comments`**，也未查 `arm-msm`/`dri-devel` 之外的镜像列表；`comms-track-20261129.md` 的窗口末 = `06:3x` CST，**其后新信不在覆盖内**。
6. **未验证 `b4 am -t` 是否会把维护者回帖里的 `Cc: stable` 自动带进提交**（这是「是否真需要 v4」的唯一不确定点；结论里按保守口径写「大概率由维护者带入」，未作断言）。
7. **`Cc: stable` 的 `# 7.2+` 版本注释**属可选，未验证 stable 团队对该注释的偏好（rules 只说「shell 风格注释传给 stable」）。
8. M3-6 的 A 案工作量估计（DTS ≈40–60 行）是**静态估计**，未建树试写。
9. `693`/`M3`/其余 M1/M5/M7/M9 行**未复核**（不在本 lane 范围）。

---

## §10 产物与一键复核

产物：

```
archive/20261219-reports-old/upstream-m-series-advance-20261129.md                    ← 本文件（含 §8 台账 diff 建议）
out/mail-20261129/README.md                                      ← 目录说明 + 触发条件（为什么没有新 ping 草稿）
out/mail-20261129/p3-gamma-v3-resend-draft.txt                    ← DRAFT：P3 的 v3 重发正文/收件人/门禁/未定项
out/mail-20261129/a2-battmgr-v3-rebase-notes.md                   ← DRAFT：A2 重做目录建议 + 5 hunk rebase 账 + 措辞风险
out/mail-20261129/sent-ping-m2-a2-20261129.txt                    ← 已发件原文存档（A2 ping，lore 200/133800 B）
out/mail-20261129/sent-ping-m2-p3-20261129.txt                    ← 已发件原文存档（P3 ping，lore 200/5628 B）
```

一键复核（全部约 40 s，逐条给数字）：

```sh
cd /home/xuqianhui/y700-elden
# 1) 版本层级
for r in torvalds/linux.git next/linux-next.git; do
  timeout -k 5 60 curl -sSL "https://git.kernel.org/pub/scm/linux/kernel/git/$r/plain/Makefile?h=master" 2>/dev/null \
  | grep -E '^(VERSION|PATCHLEVEL|SUBLEVEL|EXTRAVERSION) =' | tr '\n' ' '; echo " ← $r"; done   # 4 行 = 7.4.0-rc4
# 2) A2 三树 0 命中
for u in 'torvalds/linux.git/plain' 'next/linux-next.git/plain'; do
  timeout -k 5 60 curl -sSL -o /tmp/x.c -w "$u %{http_code} %{size_download} " \
   "https://git.kernel.org/pub/scm/linux/kernel/git/$u/drivers/power/supply/qcom_battmgr.c${u#torvalds*}";
done  # 期望 200 51204 / 200 56351，再 grep -c QCOM_BATTMGR_SM8750 → 0 / 0
# 3) P3 两树逐字节相同
timeout -k 5 60 curl -sSL -o /tmp/a.c '…/torvalds/…/dpu1/dpu_crtc.c'; timeout -k 5 60 curl -sSL -o /tmp/b.c '…/next/…/dpu1/dpu_crtc.c?h=master'
cmp /tmp/a.c /tmp/b.c && echo IDENTICAL   # 54528 B
# 4) M6 stable 面
timeout -k 5 60 curl -sSL '…/stable/linux.git/plain/drivers/gpu/drm/msm/dsi/phy/dsi_phy_7nm.c?h=linux-7.3.y' | grep -n 'pll_enable_cnt = 1'   # 1094
# 5) 两封 ping 的归档
timeout -k 5 90 curl -sSL -o /tmp/p.gz -w '%{http_code} %{size_download}\n' \
 'https://lore.kernel.org/all/179591275120.1950387.17579495841689048012@mail.ustc.edu.cn/t.mbox.gz'   # 200 5628
```
