# T82 拒信处置 + claim 证据来源审计（2026-12-03）

> 输入 = 两封 maintainer 拒信 + 一件重复投递（0004，父代理/另一 lane 复核后追加）。
> 唯一写入 = `out/mail-20261202/**`、`out/mail-20261203/**`、`TASKS/UPSTREAM.md` 一行、`PITFALLS/sessions/813,814-*.md` + `PITFALLS/README.md` 两行、本文件。未 commit、未派二级代理、未发新补丁、未碰 `patches/upstream/board-dts-conformance-20261201/`。

## 0. claim 审计表（0001/0002/0003 逐条；来源标签 = pristine / 本地 / 未证）

pristine 查询基准 = `git -C /tmp/upv`（detached worktree @ `v7.3.6` = `1a0388846138e`）。

### 0001 `qcom,pcie-sm8550 vdda-supply`（被 Konrad Dybcio 判 "slop"，认收关闭）

| # | 论断（commit message） | 证据来源 | 核查 |
|---|---|---|---|
| 1 | 驱动对每个平台请求 `"vdda"` regulator | **pristine ✓** | `drivers/pci/controller/dwc/pcie-qcom.c:618`（`devm_regulator_get(dev, "vdda")`；另 `:480-482` supplies 表）——**真** |
| 2 | 老 binding（apq8064/msm8996）已记 `vdda-supply` | **pristine ✓** | `Documentation/devicetree/bindings/pci/qcom,pcie-apq8064.yaml:64,76,157`、`qcom,pcie-msm8996.yaml:63,145`——**真** |
| 3 | SM8550 binding 没有 vdda-supply，接了会 dtbs_check 报错 | **pristine ✓** | `qcom,pcie-sm8550.yaml` 无 vdda（grep 0 命中）——**真** |
| 4 | 上游有板子接 vdda-supply 于该 binding 下 | **未证 → 实为无** | pristine `arch/arm64/boot/dts/qcom/` 的 sm8550/sm8650/sm8750* PCIe 节点 **无** `vdda-supply`——**无 in-tree 消费者** ⇒ Konrad 拒的做法判断成立 |

⇒ **四条论断没有把本地当上游，但「真」不等于「该补」**：判据缺了「上游是否有人用」这一问（PITFALLS #813 三问门）。

### 0002 `qcom,spmi-flash-led battery props`（被 Luca Weiss 拒，已 withdraw）⇒ 循环自证实锤

| # | 论断 | 证据来源 | 核查 |
|---|---|---|---|
| 1 | 驱动 `qcom_flash_get_battery()` 消费 `power-supplies` | **本地 ✗** | pristine `drivers/leds/flash/leds-qcom-flash.c` 对 `power-supplies|battery-current|battery-voltage` **零命中**；该函数只存在于本地 payload（`patches/replay-20261229/0001-elden-payload-v2-*.patch:11696-11712`）|
| 2 | 驱动在 `leds-qcom-flash.c:248` 读 `qcom,battery-current-limit-microamp` | **本地 ✗** | pristine 该文件无此属性、行号不存在；属性声明来自本地 payload binding（同 patch `:421`）|
| 3 | 驱动在 `:256` 读 `qcom,battery-voltage-min-microvolt` | **本地 ✗** | 同上（本地 payload `:426,440`）|
| 4 | 上游 binding 未声明这些属性 → dtbs_check 报错 | **半真（本地成因）** | pristine binding 确实没有（因为上游从未有过）；「有 DT 接了它」的是**我们自己的本地板 DT**（同 payload `:4203-4205`）|

⇒ **三条事实性论断全部把本地 payload 当成上游**（本地 binding + 本地驱动互相引用 = 循环自证），commit message 行号也是本地树的。Luca 判词逐字：*"All of these three claims are completely bogus. Either your LLM is very badly hallucinating or you run this on a completely different source tree."*（MID `<DN9ES9WQ5M0A.14IHQ8U8RREL9@fairphone.com>`）。

### 0003 `qcom,sm8250 widgets`（未回、claim 成立、不动）

| # | 论断 | 证据来源 | 核查 |
|---|---|---|---|
| 1 | `common.c:198` 读 `"widgets"` | **pristine ✓** | `sound/soc/qcom/common.c:198-199`（`of_property_present("widgets")` + `snd_soc_of_parse_audio_simple_widgets`）——**真** |
| 2 | apq8016-sbc-sndcard.yaml 已记同款 | **pristine ✓** | `qcom,apq8016-sbc-sndcard.yaml` 有 `widgets`——**真** |
| 3 | qcom,sm8250.yaml 无该属性 | **pristine ✓** | grep 0 命中——**真** |

⇒ 0003 三条全真，**未收到任何回复**（lore 线程现查 1 封，仅我方原 patch）⇒ **不撤、不回、留观**。

### 0004 `snps,dwc3 usb-psy-name`（父代理追加：重复投递，已 withdraw）

| # | 论断 | 证据来源 | 核查 |
|---|---|---|---|
| 1 | 驱动读 `usb-psy-name` | **pristine ✓** | `drivers/usb/dwc3/core.c:2237`——claim 成立 |
| 2 | 上游无人投同款 | **未证 → 实为有** | Venkat Yadlapati 2026-11-22T19:20Z `[PATCH v2]`（MID `<20261123-vantage-dwc3-v2-1-2e741a834411@yahoo.com>`，早我方 9 天，同文件同属性；patchwork devicetree 15010746 needs-ack / linux-usb 15010736 new）⇒ **投前没查在飞同型件（#724 口径），撞车** |

## 1. 三封回信（全部已发，USTC smtp，均带 AI 披露）

| 件 | 性质 | Subject | In-Reply-To | 我方 MID | Result | 存档（字符数） |
|---|---|---|---|---|---|---|
| 0002 | **withdraw**（认错 + 错因一句 + 改 pristine 取证） | Re: [PATCH 2/3] …battery supply properties | `<DN9ES9WQ5M0A.14IHQ8U8RREL9@fairphone.com>`（References 含我方 0002 MID） | `<20261201130828.3644649-1-xiaqinghuan@mail.ustc.edu.cn>` | **250**（logs/sent-reject-0002-withdraw.txt） | `out/mail-20261202/reply-0002-flash-led-withdraw.txt`（1503 字符） |
| 0001 | **认收**（≤6 行正文，不再推该补法 + dummy regulator/驱动侧按平台限制一句） | Re: [PATCH 1/3] …document vdda-supply | `<b03f2c03-821e-428c-9ea7-8556c62dc9e5@oss.qualcomm.com>` | `<20261201130829.3644770-1-xiaqinghuan@mail.ustc.edu.cn>` | **250**（logs/sent-reject-0001-ack.txt） | `out/mail-20261202/reply-0001-pcie-vdda-ack.txt`（1127 字符） |
| 0004 | **withdraw**（承认未查到 Venkat v2、请以其 v2 为准、不再提 v3） | Re: [PATCH] …document usb-psy-name | `<20261201123018.2965784-1-xiaqinghuan@mail.ustc.edu.cn>`（我方 0004） | `<20261201131249.3954490-1-xiaqinghuan@mail.ustc.edu.cn>` | **250**（out/mail-20261203/logs/sent-reject-0004-withdraw.txt） | `out/mail-20261203/reply-0004-dwc3-usb-psy-name-withdraw.txt`（1009 字符） |

发送方式 = `git send-email --suppress-cc=all`（头部随文件，`Result: 250` 逐封在 log）；0003 **未发任何东西**（lore 现查无回复，claim 成立）。

## 2. lore 归档复核

- 三封回信的 `/raw`：curl 直连 **403**，headless Firefox 过 Anubis 停在 "Calculating… Difficulty 4" ⇒ **未复核（被 Anubis 挡，工具受限，非投递失败）**。三封 `Result: 250` + 同通道同模板此前多次确认入 lore，风险低；**后续补核**：有头浏览器开三个 MID URL。
- 对照成功案例：0003 原线程 `t.mbox.gz` 本轮 curl 命中（1 封）——lore 间歇性放行，回信三封未赶上窗口。

## 3. 台账落点

- `out/mail-20261202/SENT.md` §5（REJECT/回复节，0001/0002/0003 + 两封 MID）。
- `out/mail-20261203/SENT.md` §4（0004 重复投递撤回 + MID）。
- `TASKS/UPSTREAM.md` 通信跟踪块一行（三件处置；非 M 系列故不动 M 行）。
- `PITFALLS #813`（binding/驱动 claim 只许对 pristine 上游树取证，代价 = 0002 拒信 + 0001 拒信）、`PITFALLS #814`（判有人回必须抓 lore `t.mbox.gz`，patchwork comments=0 会漏 Konrad 拒信）。

## 4. 残留风险

1. 三封回信 lore 归档未复核（Anubis），下一轮补核。
2. 0001/0002/0004 均为「认收/撤回」性质，预计无后续线程；若 Konrad/Luca 追问再逐条回。
3. 0003 仍在静默期（投出 2026-12-01），按 M 系列口径到 2026-12-15 左右再评估 ping。
4. `versions/dt-conformance-ledger.tsv` 对应 4 行（D34/D35/D38/D40 类）的修法状态未回写——属 T82 台账 lane 的写入面，本轮未授权，待父代理处置。
