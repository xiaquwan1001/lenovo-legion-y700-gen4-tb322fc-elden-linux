# 机器人评审低风险清账（第二轮）—— v4 之后的 3 条 Low（2026-12-02）

> 输入 = 本轮现扫（`scripts/bot-review-check.py --series-dir patches/upstream --done-ledger versions/bot-review-handled.tsv`，
> 2026-12-02T08:31Z 起跑，rc=3）。前两轮结论见 `archive/20261219-reports-old/bot-review-backlog-triage-20261202.md`、
> `archive/20261219-reports-old/bot-review-backlog-fixes-20261202.md`、`archive/20261219-reports-old/nt36536-ts-v4-bot-review-20261202.md`（本轮不重做）。
> 本轮**不发信、不 commit、不碰设备、不改 `TASKS/`/`INDEX.md`/`scripts/`、不删既有 patch 目录**。
> 构建槽位 `take y700-elden:bot-lowrisk-fixes-b --jobs 8`（id `163550-3619036-y700-elden_bot-lowrisk-fixes-b`），收工 `drop`。

## 0. 三行

**① 现扫未处理 4 条 = 3 条 `[Low]` + 1 条 `key=None` 噪音**：两条是 **v4 刚发出的线程上新来的**（`nt36536-ts` 3/7、7/7，
`cleanup.h` 写法），一条是上一轮已出 drop-in 件的板件排序（`35fbbdce615295a4`），一条是 dwc3-v17 cover 回信
「found no issues」（非缺陷、无 key）。
**② 判定 = 3 条全部成立**（依据 = `include/linux/cleanup.h` 的明文建议 + 树内先例 + 板件 drop-in 件现查），0 误报、0 已过期。
**③ 动作 = 出 v5 一件**：`patches/upstream/nt36536-ts-20261201-v5-20261202/`（7 枚，只有 3/7 与 7/7 有 diff，
其余五枚 hunk 逐字未变）；板件那条不新出件（上一轮 `board-dts-pending-20261202/` 已就位，等下次实质改动带上），只登记台账。

## 1. 数字摘要

| 指标 | 值 |
|---|---|
| 扫描目标 / 未核（无 MID 判据） | 56 / 36 |
| 机器人结论总数 | 52 条（High 17 / Medium 20 / Low 14 + `[-]` 1） |
| 其中 `[Low]`+`[Medium]` | **34 条**（Low 14 + Medium 20），**31 条已在台账**（历史清账，本轮跳过） |
| 本轮判定 | **成立 3 / 误报 0 / 已过期 0**，另 1 条 `key=None` 非缺陷（误报类噪音，不占 key） |
| 出件 | **1 个新目录**、7 枚 patch（其中 2 枚有实质改动） |
| 台账追加 | 3 行（= 本节判定的 3 个 key） |

## 2. 现扫原始输出

### 2.1 命令与 rc

任务给的字面命令（不带台账）先跑了一遍，用来核对「不带台账时全表长什么样」：

```
$ timeout -k 10 900 scripts/bot-review-check.py --series-dir patches/upstream > /tmp/brc-1624.log 2>&1; echo rc=$?
rc=1
★ 扫描不完整：36 个目标未核（逐条见上，判据未成立 ≠ 没有机器人回复）
小结：56 个目标，未核 36，机器人结论 52 条（未处理 52：High 17 / Medium 20 / Low 14）
（末条题目：arm64: dts: qcom: sm8750: missing Fixes trailer for tn@109ab000 / 状态: **未处理**）
（数据来源：net=93）
```

「未处理 52」= 台账没参与，属预期（脚本的 `--done-ledger` 是可选参数，默认空集）。随后按台账口径重跑（**本报告的权威输入**）：

```
$ timeout -k 10 900 scripts/bot-review-check.py --series-dir patches/upstream \
        --done-ledger versions/bot-review-handled.tsv > /tmp/brc-ledger-1631.log 2>&1; echo rc=$?
rc=3
★ 扫描不完整：36 个目标未核（逐条见上，判据未成立 ≠ 没有机器人回复）
小结：56 个目标，未核 36，机器人结论 52 条（未处理 4：High 0 / Medium 0 / Low 3）
（数据来源：net=93；台账命中 48 条 = 48 个「已处理」）
```

rc=3 = 只有 Medium/Low 未处理（脚本 `--help`：1=未处理 High、3=未处理 Medium/Low、2=扫描不完整、0=全绿）。

### 2.2 全部 `[Low]` / `[Medium]` 条目（34 条，逐条照抄）

「状态」列即日志原文；`**未处理**` 的 3 条是本轮判定对象（§3）。

| # | 级别 | 系列 | key | 结论首句（照抄，尾部截断处保留下划线前原文） | 日志状态 |
|---|---|---|---|---|---|
| 1 | Medium | aw88461-20261201-v3 | `24c60ae94d4a7bf9` | ASoC: aw88461: incomplete TXEN and volume reset in | 已处理 |
| 2 | Medium | board-dts-single-20261113-sent-20261117 | `9b9f8f3ac52e5a8f` | arm64: dts: qcom: undocumented lenovo,elden board compatible | 已处理 |
| 3 | Medium | board-dts-single-20261113-sent-20261117 | `c0e6b47065364263` | arm64: dts: qcom: undocumented willsemi,wl2868c compatible | 已处理 |
| 4 | Medium | board-dts-single-20261113-sent-20261117 | `d51f65210c17173f` | arm64: dts: qcom: sm8750-lenovo-elden.dts lacks core boot | 已处理 |
| 5 | **Low** | board-dts-single-20261113-sent-20261117 | `35fbbdce615295a4` | arm64: dts: qcom: non-alphabetical phandle node ordering in | **未处理** |
| 6 | Low | haptics-v3-20261118 | `fd1334a03c5adaf6` | Input: aw86927: commit message and comment mismatch on | 已处理 |
| 7 | Medium | m3-v4-20261026 | `618b4eb177db797c` | dt-bindings: usb: snps,dwc3: mux-state if-then blocks allow dupl= | 已处理 |
| 8 | Medium | m3-v4-20261026 | `49f61afdff7a7173` | dt-bindings: usb: snps,dwc3: missing endpoint validation in port= | 已处理 |
| 9 | Medium | m3-v4-20261026 | `7f5bbabb1a78172f` | dt-bindings: usb: snps,dwc3: custom mux properties and incomplet= | 已处理 |
| 10 | Medium | m3-v4-20261026 | `1ddd55ef5d91a179` | usb: dwc3: fwnode_handle leak on error path in dwc3_role_mux_ini= | 已处理 |
| 11 | Medium | m3-v4-20261026 | `57f624d447e33886` | usb: dwc3: broken and racy mux->error reporting in dwc3_mux_role= | 已处理 |
| 12 | Medium | m3-v4-20261026 | `c1dd84534223d868` | usb: dwc3: missing dwc3_pre_set_role() call in dwc3_mux_role_set= | 已处理 |
| 13 | Medium | m8-mdss-v5-20261114 | `5d5d4237c5dab221` | arm64: dts: qcom: sm8750: unattached INT2 domain reset on | 已处理 |
| 14 | Low | m8-mdss-v5-20261114 | `2c078b078e1c3d8c` | dt-bindings: display: msm: misdescribed MDSS_CORE_INT2 reset in | 已处理 |
| 15 | Low | m8-mdss-v5-20261114 | `f050f178b116c3ab` | drm/msm/mdss: inaccurate INT2 reset description in commit | 已处理 |
| 16 | Low | m8-mdss-v5-20261114 | `16bf9092bd479170` | drm/msm/mdss: inaccurate INT2 reset description in | 已处理 |
| 17 | Medium | m8-mdss-v5-20261114 | `d16afe24cd91c6ee` | arm64: dts: qcom: sm8750: unattached | 已处理 |
| 18 | Low | novatek-nt36536-panel-v2-20261201 | `55207fc6705a74c6` | drm/panel: novatek-nt36536: 40Hz mode placed after 30Hz mode | 已处理 |
| 19 | Low | novatek-nt36536-panel-v2-20261201 | `d9cd1a1b3362d8cb` | drm/panel: novatek_enable() reaches into drm_panel core | 已处理 |
| 20 | Medium | nt36536-ts-20261201 | `39330c908502ebef` | Input: novatek-nvt-ts: broken ID-table match data lookup in | 已处理 |
| 21 | Medium | nt36536-ts-20261201 | `eedb7529d7ce6975` | Input: novatek-nvt-ts - missing ABS_MT_TOUCH_MAJOR setup in | 已处理 |
| 22 | Medium | nt36536-ts-20261201 | `5b7101a1ea69767b` | Input: novatek-nvt-ts - unbalanced IRQ/regulators if | 已处理 |
| 23 | Medium | nt36536-ts-20261201 | `0ec9351ea2687338` | Input: novatek-nvt-ts: unregistered ABS_MT_TOUCH_MAJOR in | 已处理 |
| 24 | Medium | nt36536-ts-20261201 | `fcded88bcd0c48d1` | Input: novatek-nvt-ts - unbalanced disable in nvt_ts_stop() | 已处理 |
| 25 | Low | nt36536-ts-20261201 | `28f1a8344eabf871` | Input: novatek-nvt-ts - use __free() in firmware upload helpers | 已处理 |
| 26 | Medium | nt36536-ts-20261201 | `d123e9f4148a5c08` | Input: novatek-nvt-ts - unregistered ABS_MT_TOUCH_MAJOR axis | 已处理 |
| 27 | Medium | nt36536-ts-20261201 | `944fd2948713f6d6` | Input: novatek-nvt-ts - unconditional ABS_MT_TOUCH_MAJOR in | 已处理 |
| 28 | Medium | nt36536-ts-20261201 | `8dd4b7ec8824c304` | Input: novatek-nvt-ts - off-by-one checksum offset in | 已处理 |
| 29 | **Low** | nt36536-ts-20261201 | `3ee99b41a9b247dc` | Input: novatek-nvt-ts - define and init __free() xfer in | **未处理** |
| 30 | **Low** | nt36536-ts-20261201 | `e367d4df44d6505e` | Input: novatek-nvt-ts - open-coded kzalloc() and kfree() in | **未处理** |
| 31 | Low | sm8750-adsp-nonsecure-20261107 | `bf93203cdb91fce1` | arm64: dts: qcom: sm8750: missing Fixes trailer for commit | 已处理 |
| 32 | Low | sm8750-adsp-nonsecure-20261107 | `ba7d968c26c32350` | arm64: dts: qcom: sm8750: v2 revision note placed in commit | 已处理 |
| 33 | Low | sm8750-adsp-nonsecure-20261107 | `7dc828aeb0717177` | arm64: dts: qcom: sm8750: qcom,non-secure-domain placed before | 已处理 |
| 34 | Low | sm8750-tnoc-periphid-20261127 | `b02cef05bfe902f8` | arm64: dts: qcom: sm8750: missing Fixes trailer for tn@109ab000 | 已处理 |

第 35 条不是 Low/Medium，但同样「未处理」，抄在这里以免漏账：

```
[-] dwc3-v17-20261130
  来自 sashiko-bot@kernel.org
  mid=20261130012603.189458-1-xiaqinghuan@mail.ustc.edu.cn key=None
  Re: [PATCH v17 0/3] usb: dwc3: support two connectors sharing one
  状态: **未处理**
```

## 3. 三条 `[Low]` 的三态判定

### 3.1 `e367d4df44d6505e` — 3/7 `nvt_ts_spi_read()` 手写 `kmalloc/memset/kfree` + `out:` 标签 → **成立**

bot 原文（`<sashiko-outbox-244955@kernel.org>`，`2026-12-02T06:21:33Z`，`Re: [PATCH v4 3/7]`）：

> This isn't a bug, but could tx and rx use __free(kfree), with tx allocated via kzalloc() instead of
> kmalloc() followed by memset()? That would drop the manual memset() and the out label.

被指代码：`patches/upstream/nt36536-ts-20261201/0003-…patch` 的 `+` 段（落树后
`drivers/input/touchscreen/novatek-nvt-ts-spi.c:26-31`）：

```c
	u8 *tx, *rx;
	int error;
	...
	tx = kmalloc(count + 2, GFP_KERNEL);
	rx = kmalloc(count + 2, GFP_KERNEL);
	if (!tx || !rx) {
		error = -ENOMEM;
		goto out;
	}

	memset(tx, 0, count + 2);
	...
out:
	kfree(rx);
	kfree(tx);
```

判据（不是风格偏好，是 `Documentation` 级明文）：`include/linux/cleanup.h:143-150`
（torvalds `fe6ff8d5d675c`）——「the recommendation is to always define and assign variables in one statement
and not group variable definitions at the top of the function when `__free()` is used」，同文件
`:148-153` 又说「the expectation is that usage of `goto` and cleanup helpers is never mixed in the same function」。
本处正是「`goto out` 只为了 `kfree`」的形状 ⇒ **成立**，照改。

### 3.2 `3ee99b41a9b247dc` — 7/7 `nvt_ts_fw_upload()` 的 `__free()` 变量先 `= NULL` 后赋值 → **成立**

bot 原文（`<sashiko-outbox-244954@kernel.org>`，`2026-12-02T06:21:11Z`，`Re: [PATCH v4 7/7]`）：

> cleanup.h conventions prefer defining and initializing __free() variables in a single statement at the
> allocation site rather than declaring xfer = NULL at the top … and assigning it later

被指代码（v4 7/7 `+` 段，落树后 `novatek-nvt-ts-core.c:582` 与 `:594-596`）：

```c
	u8 *xfer __free(kfree) = NULL;
	...
	xfer = kmalloc(NVT_TS_FW_XFER_LEN + 1, GFP_KERNEL);
	if (!xfer)
		return -ENOMEM;
```

判据同上 `include/linux/cleanup.h:140-150`：该文件直接把 `struct object *obj __free(remove_free) = NULL;`
+ 之后赋值列为**反面示例**（`cleanup.h:119` 是那个反例，`:140` 是修法）。⇒ **成立**，照改。
（这条与台账里已登记的 `28f1a8344eabf871`（v1 时代「可用 `__free()`」）是同一族的延续，不是重复上报：
28f1 已被 v3 0007 采纳，本轮只补齐「一条语句定义+初始化」这半步。）

### 3.3 `35fbbdce615295a4` — 板件 2/2 的 phandle 节点非字母序 → **成立，但件已出、本轮不新出**

bot 原文（board DTS v7 线程，2026-11-17）：新增 phandle 节点块不是字母序（`&i2c10` 排在 `&qupv3_2` 之后）。
上一轮已按「纯排版」处置并出 drop-in 件，本轮现查复核：

```
$ grep -n '&qupv3_2 {\|&i2c10 {' patches/upstream/board-dts-pending-20261202/v10-0002-*.patch
132:+&i2c10 {
189:+&qupv3_2 {
```

即 `&gpi_dma2` → `&i2c10` → `&qupv3_2` → `&tlmm` 已全字母序，且上一轮已验证两版 **dtb 逐字节相同**
（`archive/20261219-reports-old/bot-review-backlog-fixes-20261202.md` §③）。本条的现役板件目录是 `archive/…/elden-dts-v10-20261126`
（已投审计件，带 `SHA256SUMS`+`SENT.md`），`patches/upstream/` 下的 `elden-dts-v12-20261201` 是**未投递**的另一代
⇒ 按上一轮已定口径「不为这条单独发版，等下次因实质改动重发时带上」，**本轮不新出件**，只登记台账（消掉重复上报）。

### 3.4 `key=None`（dwc3-v17 cover 回信）→ **误报（非缺陷，工具归类噪音）**

现取该封原文：`Re: [PATCH v17 0/3]`（`<sashiko-outbox-240210@kernel.org>`，`20261130012603.189458-1-…` 线程）
正文逐字 = 「Sashiko has reviewed this 3-patch series and **found no issues**.」⇒ 无评级、无缺陷。
脚本因「该封没有 patch 的 MID，抽不到 key」而记成 `key=None` 未处理（`scripts/bot-review-check.py:130-166` 的
MID 判据所致），属工具侧归类噪音，**不改工具**（`scripts/` 本轮禁改）。台账里不占 key，故不加行。

## 4. 出件：`patches/upstream/nt36536-ts-20261201-v5-20261202/`

| 枚 | 是否变 | 变在哪 |
|---|---|---|
| `0001` transport ops | 否 | 只有 `From`/`Subject` 版本段/`index` 行变 |
| `0002` 拆 core | 否 | 同上 |
| **`0003`** SPI bus support | **是** | `nvt_ts_spi_read()` 用 `__free(kfree)` + `kzalloc()`，删 `memset()` 与 `out:` |
| `0004` binding(SPI) | 否 | 同 0001 |
| `0005` NT36536 解码 | 否 | 同 0001 |
| `0006` binding(compatible) | 否 | 同 0001 |
| **`0007`** no-flash 固件下载 | **是** | `xfer` 在分配点一条语句定义+初始化（解析失败路径不再分配） |

代码差全量 = `patches/upstream/nt36536-ts-20261201-v5-20261202/logs/v4-vs-v5.diff`
（`diff -r /tmp/v4tree /tmp/v5tree`，两个目录分别由 v4 原件、v5 新件在 `fe6ff8d5d675c` 上累积 `git apply` 得到）。

生成方式：`git worktree add --detach /tmp/nvt-v5 fe6ff8d5d675c` → `git am --3way` v4 七枚 → 改 3/7、7/7 两处
并逐枚 `commit --amend` → `git format-patch -7 --no-signature --subject-prefix="PATCH v5"` →
把 v4 原件 `---` 之后的历史 changelog + AI 披露块按原样移植回新件（脚本化；3/7、7/7 各加一段 `Changes in v5:`）。
worktree 用后删除（`git worktree remove --force /tmp/nvt-v5 /tmp/nvt-v5-check`）。

`Changes in v5:`（只写在动过的两枚里）：

```
3/7: - allocate tx and rx with __free(kfree) and tx with kzalloc(), which drops
       the manual memset() and the out label.

7/7: - define and initialise the upload buffer with __free(kfree) at the
       allocation site.
```

一处**刻意与 bot 建议顺序一致但值得记下**：`__free()` 声明放在函数体其它声明**之前**。
原因 = `checkpatch.pl` 的声明判据（`scripts/checkpatch.pl:4203-4217`）不认识 `__free()` 属性，把它当语句，
若排在普通声明之后就会多报一条 `WARNING: Missing a blank line after declarations`（实测：把两行挪到
`struct spi_device`/`struct spi_transfer` 之后即复现 1 W；放前面则 0 W）。树内先例同款：
`drivers/accel/ethosu/ethosu_gem.c:390` 把 `__free(kfree)` 声明放在函数体第一条。

## 5. 门禁原始输出

### 5.1 apply —— `git apply --check` 逐枚（累积，前序先落树）

```
# apply 门：git apply --check 逐枚（前序先落树，累积），基底 = torvalds 7.4-rc5 fe6ff8d5d675c，worktree /tmp/nvt-v5-check
0001-Input-novatek-nvt-ts-add-transport-ops-abstraction.patch: apply --check rc=0
0002-Input-novatek-nvt-ts-split-bus-independent-core-out.patch: apply --check rc=0
0003-Input-novatek-nvt-ts-add-SPI-bus-support.patch: apply --check rc=0
0004-dt-bindings-input-novatek-nvt-ts-allow-SPI-wiring.patch: apply --check rc=0
0005-Input-novatek-nvt-ts-add-NT36536-packet-decoding.patch: apply --check rc=0
0006-dt-bindings-input-novatek-nvt-ts-add-the-NT36536-com.patch: apply --check rc=0
0007-Input-novatek-nvt-ts-add-no-flash-firmware-download.patch: apply --check rc=0
--- 全系列落树后 git status --short:
 M Documentation/devicetree/bindings/input/touchscreen/novatek,nvt-ts.yaml
 M MAINTAINERS
 M drivers/input/touchscreen/Kconfig
 M drivers/input/touchscreen/Makefile
 D drivers/input/touchscreen/novatek-nvt-ts.c
?? drivers/input/touchscreen/novatek-nvt-ts-core.c
?? drivers/input/touchscreen/novatek-nvt-ts-i2c.c
?? drivers/input/touchscreen/novatek-nvt-ts-spi.c
?? drivers/input/touchscreen/novatek-nvt-ts.h
--- 落树 tree hash: 1696d0a946f6b9b8af1557f69cf0cbec07b48ed3
```

`git rev-parse HEAD^{tree}`（v5 提交树）= `1696d0a946f6b9b8af1557f69cf0cbec07b48ed3` ⇒ **七枚 patch 逐字再现 v5 提交**。
（单枚孤立 `--check` 在依赖系列上必然失败，所以按「前序先落树」跑；这与上一轮 panel 系列各枚互不重叠的情形不同。）

### 5.2 checkpatch —— `--strict --no-tree --no-signoff`（逐枚）

```
# checkpatch.pl --strict --no-tree --no-signoff（逐枚）；树 = /tmp/nvt-v5 @ torvalds 7.4-rc5 fe6ff8d5d675c；跑于 2026-12-02T08:40:23Z
===== 0001-Input-novatek-nvt-ts-add-transport-ops-abstraction.patch
total: 0 errors, 0 warnings, 0 checks, 137 lines checked
===== 0002-Input-novatek-nvt-ts-split-bus-independent-core-out.patch
total: 0 errors, 0 warnings, 0 checks, 397 lines checked
===== 0003-Input-novatek-nvt-ts-add-SPI-bus-support.patch
WARNING: added, moved or deleted file(s), does MAINTAINERS need updating?
total: 0 errors, 1 warnings, 0 checks, 170 lines checked
===== 0004-dt-bindings-input-novatek-nvt-ts-allow-SPI-wiring.patch
total: 0 errors, 0 warnings, 0 checks, 31 lines checked
===== 0005-Input-novatek-nvt-ts-add-NT36536-packet-decoding.patch
total: 0 errors, 0 warnings, 0 checks, 363 lines checked
===== 0006-dt-bindings-input-novatek-nvt-ts-add-the-NT36536-com.patch
total: 0 errors, 0 warnings, 0 checks, 7 lines checked
===== 0007-Input-novatek-nvt-ts-add-no-flash-firmware-download.patch
WARNING: DT binding docs and includes should be a separate patch. See: Documentation/devicetree/bindings/submitting-patches.rst
total: 0 errors, 1 warnings, 0 checks, 675 lines checked
```

2 个 W **都是继承自 v4**，不是本轮引入——对 v4 原件跑同一条命令的对照输出：

```
===== v4 0003-Input-novatek-nvt-ts-add-SPI-bus-support.patch
WARNING: added, moved or deleted file(s), does MAINTAINERS need updating?
total: 0 errors, 1 warnings, 0 checks, 177 lines checked
===== v4 0007-Input-novatek-nvt-ts-add-no-flash-firmware-download.patch
WARNING: DT binding docs and includes should be a separate patch. See: Documentation/devicetree/bindings/submitting-patches.rst
total: 0 errors, 1 warnings, 0 checks, 676 lines checked
```

### 5.3 编译 —— arm64 `W=1`，三个模块对象

```
make -j8 O=/tmp/v5gate ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- W=1 M=drivers/input/touchscreen \
        novatek-nvt-ts-core.o novatek-nvt-ts-i2c.o novatek-nvt-ts-spi.o
make[1]: 进入目录“/tmp/nvt-v5/drivers/input/touchscreen”
  CC [M]  novatek-nvt-ts-core.o
  CC [M]  novatek-nvt-ts-i2c.o
  CC [M]  novatek-nvt-ts-spi.o
make[1]: 离开目录“/tmp/nvt-v5/drivers/input/touchscreen”
rc=0
```

（`M=` 的 modpost 阶段在「没有 `vmlinux` 的模块单目录」里必然缺符号表，故只编译三件对象；v4 那轮同法。）

### 5.4 msg-style

`scripts/msg-style-check.py patches/upstream/nt36536-ts-20261201-v5-20261202/`（rc=0，原文照抄）：

```
== /home/xuqianhui/y700-elden/patches/upstream/nt36536-ts-20261201-v5-20261202/0001-Input-novatek-nvt-ts-add-transport-ops-abstraction.patch
   subject: Input: novatek-nvt-ts - add transport ops abstraction
   长度: 正文 8 行(不含 2 行 trailer) / 最长行 75 列 / 3 段
   OK
== /home/xuqianhui/y700-elden/patches/upstream/nt36536-ts-20261201-v5-20261202/0002-Input-novatek-nvt-ts-split-bus-independent-core-out.patch
   subject: Input: novatek-nvt-ts - split bus independent core out
   长度: 正文 10 行(不含 2 行 trailer) / 最长行 75 列 / 3 段
   OK
== /home/xuqianhui/y700-elden/patches/upstream/nt36536-ts-20261201-v5-20261202/0003-Input-novatek-nvt-ts-add-SPI-bus-support.patch
   subject: Input: novatek-nvt-ts - add SPI bus support
   长度: 正文 9 行(不含 2 行 trailer) / 最长行 75 列 / 3 段
   OK
== /home/xuqianhui/y700-elden/patches/upstream/nt36536-ts-20261201-v5-20261202/0004-dt-bindings-input-novatek-nvt-ts-allow-SPI-wiring.patch
   subject: dt-bindings: input: novatek,nvt-ts - allow SPI wiring
   长度: 正文 4 行(不含 2 行 trailer) / 最长行 75 列 / 2 段
   OK
== /home/xuqianhui/y700-elden/patches/upstream/nt36536-ts-20261201-v5-20261202/0005-Input-novatek-nvt-ts-add-NT36536-packet-decoding.patch
   subject: Input: novatek-nvt-ts - add NT36536 packet decoding
   长度: 正文 12 行(不含 2 行 trailer) / 最长行 75 列 / 3 段
   OK
== /home/xuqianhui/y700-elden/patches/upstream/nt36536-ts-20261201-v5-20261202/0006-dt-bindings-input-novatek-nvt-ts-add-the-NT36536-com.patch
   subject: dt-bindings: input: novatek,nvt-ts - add the NT36536
   长度: 正文 3 行(不含 2 行 trailer) / 最长行 72 列 / 2 段
   OK
== /home/xuqianhui/y700-elden/patches/upstream/nt36536-ts-20261201-v5-20261202/0007-Input-novatek-nvt-ts-add-no-flash-firmware-download.patch
   subject: Input: novatek-nvt-ts - add no-flash firmware download
   长度: 正文 12 行(不含 2 行 trailer) / 最长行 75 列 / 2 段
   OK
VERDICT: GREEN
```

对照：v4 目录（`patches/upstream/nt36536-ts-20261201/`）同命令同为 `VERDICT: GREEN` ⇒ 本轮没有为变绿改任何文案。
原始日志：`patches/upstream/nt36536-ts-20261201-v5-20261202/logs/{apply-check,checkpatch,checkpatch-v4-control,modules-arm64-w1,msg-style,msg-style-v4-control}.log`
+ `logs/v4-vs-v5.diff`。

## 6. 台账

`versions/bot-review-handled.tsv` **追加 3 行**（`>>`，未重写全表）：

| key | 系列 | 处置 |
|---|---|---|
| `e367d4df44d6505e` | `nt36536-ts-20261201` | v5 3/7 用 `__free(kfree)`+`kzalloc()`，删 `memset()`/`out:`；未发 |
| `3ee99b41a9b247dc` | `nt36536-ts-20261201` | v5 7/7 `xfer` 在分配点一条语句定义+初始化；未发 |
| `35fbbdce615295a4` | `board-dts-single-20261113-sent-20261117` | 上一轮已出 drop-in `board-dts-pending-20261202/`（dtb 逐字节相同），等下次实质改动带上 |

`key=None`（dwc3-v17 cover）不占 key，不登记（§3.4）。

**追加后的复核**（`--offline` 用本轮已有缓存，不重抓网络）：

```
$ scripts/bot-review-check.py --offline --series-dir patches/upstream \
        --done-ledger versions/bot-review-handled.tsv
小结：57 个目标，未核 37，机器人结论 52 条（未处理 1：High 0 / Medium 0 / Low 0）   rc=3
（唯一「未处理」= `[-] dwc3-v17-20261130 key=None`「found no issues」；目标数 57 而非 56 = 新增的 v5 目录）
```

即 3 条 `[Low]` 全部消账，剩下 1 条是工具侧的 `key=None` 归类噪音（§3.4）。

## 7. 未做 / 残留

| 项 | 原因 | 下一步 |
|---|---|---|
| **发 v5** | 本轮口径禁发信；且新目录没有 `SEND.sh`（旧目录那支的 `SERIES=` 绑旧名/旧批准指纹） | 发信轮：`scripts/send-preflight.sh --name nt36536-ts-20261201-v5-20261202 --series …` → `send-approval.sh --request` → 用户二次核对 → `--approve` |
| v5 只有两条 cleanup 值不值得单独发一版 | **技术判断留给编排者**：v4 已发出、两条 Low 都不是缺陷；下一条真缺陷出现时带上即可（与板件那条同口径） | 编排者定 |
| 3/7 `nvt_ts_spi_write()` 里同样的手写 `kmalloc/memcpy/kfree` | bot **没有**报这处；本轮只改被报的两处 | 若维护者也要，下一版顺手改 |
| `dt_binding_check` | 4/7、6/7 的 hunk 与 v4 逐字相同（`logs/v4-vs-v5.diff` 只有两个文件） | 无需重跑；v4 rc=0 记录见 `archive/20261219-reports-old/nt36536-ts-v4-bot-review-20261202.md` §4 |
| 未核 36 个目标 | 与前两轮同因（`--done-ledger` 之外还有 36 个系列无 MID 可判） | 上一轮 §3 已给「补 `logs/sent-*.txt`」的清单，不在本轮范围 |
| 全件 | 不 commit、不碰设备、不改 `TASKS/`/`INDEX.md`/`scripts/` | — |

## 8. 来源

**现扫**
- `/tmp/brc-1624.log`（字面命令、无台账，rc=1，`未处理 52`）
- `/tmp/brc-ledger-1631.log`（台账口径，rc=3，`未处理 4：High 0 / Medium 0 / Low 3`，`net=93`）— 本报告 §2 的逐字来源

**lore（`t.mbox.gz` 现取，`timeout -k 5 60`）**
- `lore.kernel.org/all/20261202061414.548247-1-xiaqinghuan@mail.ustc.edu.cn/t.mbox.gz`（v4 线程 9 封：
  7 枚 patch + 2 封 sashiko = `<sashiko-outbox-244954>`(7/7) / `<sashiko-outbox-244955>`(3/7)）

**本地（逐字可复核）**
- `patches/upstream/nt36536-ts-20261201/0003-…patch`、`0007-…patch` — 被指代码（v4 原件）
- `patches/upstream/nt36536-ts-20261201-v5-20261202/` — 本轮出件（7 枚 + `README.md` + `logs/`）
- `include/linux/cleanup.h:119-155`（torvalds `fe6ff8d5d675c`）— 两条 Low 的判据（明文建议 + 反例）
- `drivers/accel/ethosu/ethosu_gem.c:390` — `__free()` 声明置于函数体首条的树内先例
- `scripts/checkpatch.pl:4203-4217` — 声明判据不含 `__free()`（§4 那条 W 的成因）
- `patches/upstream/board-dts-pending-20261202/{README.md,v10-0002-*.patch:132,189}` — §3.3 的 drop-in 件现查
- `archive/topics/patches-upstream/elden-dts-v10-20261126/` — 板件已投审计件（不改它）
