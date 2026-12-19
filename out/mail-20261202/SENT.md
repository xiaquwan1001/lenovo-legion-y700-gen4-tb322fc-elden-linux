# SENT.md — T82 三枚 binding 补丁投递（2026-12-02）

> 对象 = `patches/upstream/board-dts-conformance-20261201/000{1,2,3}-*.patch`（安全子集：pcie vdda-supply / spmi-flash-led battery props / sm8250 widgets）。
> 授权 = 项目默认外发策略（2026-11-27 起）；AI 披露补行 = Supervisor 2026-12-02 裁决 **A 案**（只加 tearline+披露块，diff 本体不动；原件留 `orig/`）。

## 0. 关键事实

- **三枚按独立单件投递（无 cover letter）**：理由 = 三者分属 pci / leds / sound 三个不相交子系统（`get_maintainer.pl` 收件人集零重叠），合成一个跨子系统系列会制造合并顺序/维护者归属问题；上游惯例 = 无关的 binding 补漏各走各的子系统树。
- **Subject 保留 `[PATCH N/3]`**：草案文件名/commit 标题自带 1/3–3/3 编号；改标题 = 改 patch 内容，超出 A 案授权范围 ⇒ 原样投出（单件带 /3 编号略非常规，已在残留风险记录）。
- **原件没有 tearline `---`**（手工组包产物）：A 案落点 = 在 diff 本体前**补 tearline + 披露块**；披露措辞逐字复用 `aw88461-20261201-v3` 体例，唯「the gates quoted in the cover letter」→「the gates recorded in the send report」（本系列无 cover letter，原句会是不实陈述，最小改动并在此报备）。
- **改前/改后 sha256**（原件在 `orig/`，投出件在 `patches/`）：

| 件 | 改前（orig/） | 改后（patches/） |
|---|---|---|
| 0001 pcie vdda | d4977863658bb11b2f039df2a5ae39605c2c01dbe7552d54c8b139f2c46b2086 | 81821ee753ad42d80ae7858ddde7018170a8feed885a4ec874a7e65f7e406d18 |
| 0002 flash-led | 1195a3d00305b6e1e385fa09e43489dc9f0ba6e64d067ef839401feb6eac557c | b449f9750c2c9fbc2cdfe74f0b09123a50c55f8923aa4fb410d79efe2fa7dbb9 |
| 0003 sm8250 snd | 7344a43a87514fa9c20ff888d3c0cb061922d5646bd055f3f0cb8b40d713904f | 78b73c226d916401f478673ff82206dc6777dec963193234471f027b9b143a37 |

diff = 每枚仅一处：tearline 后新增 7 行（`---` + 披露 5 行 + 空行），`diff orig/*.patch patches/*.patch` 全量留档于本轮报告。

## 1. 门禁（改后件复跑，全部绿）

- `git apply --check`（干净 worktree `/tmp/t82send/wt` @ `41f5cbb1b` pristine linux-7.3.6）：**3/3 rc=0**
- `checkpatch.pl --no-tree --strict --no-signoff`（stdin 喂，PITFALLS #725）：**3/3 「no obvious style problems」**
- `make O=… dt_binding_check DT_SCHEMA_FILES=<各自 yaml>`：**3/3 rc=0**（example DTS 编译通过）
- （改前原件先跑过一遍同三门，同样全绿；改后复跑 = Supervisor A 案第 4 条）

## 2. 发送记录（USTC smtp，`git send-email`，keyring 预检 ✓，3/3 `Result: 250`）

| # | Subject | MID | To / Cc | Result |
|---|---|---|---|---|
| 1 | [PATCH 1/3] dt-bindings: pci: qcom,pcie-sm8550: document vdda-supply | `<20261201120357.2465896-1-xiaqinghuan@mail.ustc.edu.cn>` | To: mani, lpieralisi, kwilczynski；Cc: robh, bhelgaas, krzk+dt, conor+dt, andersson, linux-pci, linux-arm-msm, devicetree, lkml | **250**（logs/sent-0001-pcie.txt） |
| 2 | [PATCH 2/3] dt-bindings: leds: qcom,spmi-flash-led: document battery supply properties | `<20261201120403.2467722-1-xiaqinghuan@mail.ustc.edu.cn>` | To: lee, pavel；Cc: robh, krzk+dt, conor+dt, quic_fenglinw, linux-arm-msm, linux-leds, devicetree, lkml | **250**（logs/sent-0002-flash-led.txt） |
| 3 | [PATCH 3/3] dt-bindings: sound: qcom,sm8250: document widgets | `<20261201120404.2467804-1-xiaqinghuan@mail.ustc.edu.cn>` | To: srini, broonie, lgirdwood；Cc: robh, krzk+dt, conor+dt, linux-sound, linux-arm-msm, devicetree, lkml | **250**（logs/sent-0003-sm8250-snd.txt） |

收件人 = `get_maintainer.pl --no-git-fallback`（树根 `/tmp/t82send/wt`）输出的人工整理；dry-run RCPT 清单 = `logs/dry-run-*.txt`。

## 3. 归档复核（发送后 3–15 min）

- **0001：lore 已归档 ✓**。`lore.kernel.org/all/20261201120357.2465896-1-…/raw` 全文取回；`smtp.subspace.kernel.org` 认证链 **spf=pass / dkim=pass / dmarc=pass**，正文含披露块，diff 完整。
- **0002 / 0003：未复核 ✗（工具受限，非投递失败）**。lore 被 **Anubis** PoW 挡（headless Firefox 多次重试停在 "Calculating… Difficulty 4"）；curl 直连 403。patchwork API（linux-pci/linux-leds/linux-sound/linux-arm-msm 四项目窗 + q/since 查询）在发送后 15 min 内均未索引到（vger→patchwork 入库常态滞后）。
  ⇒ 两封 `Result: 250` 已被 SMTP 服务器接受、0001 同通道同模板已确认入 lore，风险很低；**后续补核**：直接开 `https://lore.kernel.org/all/20261201120403.2467722-1-xiaqinghuan@mail.ustc.edu.cn/` 与 `…/20261201120404.2467804-1-…/`（有头浏览器过 Anubis），以及 patchwork 三项目页。

## 4. 残留风险

1. `[PATCH N/3]` 单件编号非常规，reviewer 可能问「另外两枚呢」——已在本文 §0 记录口径，回信时照此说明。
2. 0002 `power-supplies` 写 `phandle` 型（驱动 `fwnode_find_reference` 取第 0 引用）；若 reviewer 要求 `phandle-array`，改一行 schema。
3. 若主线 v7.4-rc+ 已有人补同款，需让位撤回（发送时未核到最新 next）。
4. 0002/0003 的 lore/patchwork 归档未复核（见 §3），下一轮补核并把 MID 落进台账。

## 5. REJECT / 回复（2026-12-01 增）

- **0001 pcie vdda-supply：被 Konrad Dybcio 拒**（`<b03f2c03-821e-428c-9ea7-8556c62dc9e5@oss.qualcomm.com>`，2026-12-01）：
  > "Sorry, this is slop. If you want this to be ultra-correct, you can restrict the requested regulator lists per platform in the driver, but that brings no practical benefit"
  定性 = claim 本身为真（pristine `pcie-qcom.c:618` 读 `"vdda"`），拒的是做法（binding 补一条上游无 in-tree 消费者的属性）；**不要求重做**。
  **回信已发**（认收 + 不再推该补法 + dummy regulator/驱动侧按平台限制一句）：MID **`<20261201130829.3644770-1-xiaqinghuan@mail.ustc.edu.cn>`**，`Result: 250`（`logs/sent-reject-0001-ack.txt`），存档 `reply-0001-pcie-vdda-ack.txt`。
- **0002 spmi-flash-led：被 Luca Weiss 拒**（`<DN9ES9WQ5M0A.14IHQ8U8RREL9@fairphone.com>`，2026-12-01，In-Reply-To 我方 0002）：
  > "All of these three claims are completely bogus. Either your LLM is very badly hallucinating or you run this on a completely different source tree."
  现查 pristine `v7.3.6`（worktree `/tmp/upv`）：`drivers/leds/flash/leds-qcom-flash.c` 对 `power-supplies|battery-current|battery-voltage` **零命中**；binding 同。三条属性全部来自本地 payload（`patches/replay-20261229/0001-elden-payload-v2-*.patch` binding 行 421/436/440 + 驱动 `qcom_flash_get_battery()`），commit message 行号 248/256 也是本地树 ⇒ **Luca 完全正确，我方证据链循环自证**。
  **回信已发（明确 withdraw，承认从本地树取证、错因一句、今后只对 pristine 上游取证）**：MID **`<20261201130828.3644649-1-xiaqinghuan@mail.ustc.edu.cn>`**，`Result: 250`（`logs/sent-reject-0002-withdraw.txt`），存档 `reply-0002-flash-led-withdraw.txt`。
- **0003 sm8250 widgets：未回、未撤**。lore 线程现查 1 封（仅我方原 patch，`t.mbox.gz`）；claim 本身成立（pristine `sound/soc/qcom/common.c:198` 读 `"widgets"`，qcom,sm8250.yaml 无该属性）⇒ 留在评审静默期，不发任何东西。
- **处置结论**：0001 = 关闭（不改不重投，该缺口按 §7「能力缺口默认上游化」仅当出现 in-tree 消费者时重议）；0002 = 已 withdraw + 台账/PITFALLS #813 落判据；教训条目 = `PITFALLS/sessions/813-*.md`（binding/驱动 claim 只许对 pristine 上游树取证）；全账 = `archive/20261219-reports-old/reject-handling-20261201.md`。
- 两封回信均带 AI 披露（照既有体例）；线程头 `In-Reply-To`/`References` 指向各自拒信 MID。

## 6. 2026-12-02T00:31Z 批次（用户会话内批准「允许投递」）：8 封补丁 + 1 封回信

批准链：`send-approval --request` → APPROVAL-REQUEST 呈用户 → 用户回「1.允许投递」→ `--approve --by xuqianhui`
（指纹 `e0d401df…`（nt36536-ts）/ `cb1a824d…`（sm8250-widgets））→ SEND.sh 门 0/门 1 双绿 → 实发。

| # | 系列 / 件 | 封数 | 收件 | MID（cover/首枚） | Result | 归档复核 |
|---|---|---|---|---|---|---|
| 1 | `sm8250-widgets-20261202`（独立 `[PATCH]`，Mark Brown 流程异议后的重投） | 1 | To 3（srini/broonie/lgirdwood）+ Cc 7 | `<20261202003154.1321334-1-xiaqinghuan@mail.ustc.edu.cn>` | 250 | lore `/all/<mid>/t.mbox.gz` **200**，1 封在档 |
| 2 | `nt36536-ts-20261201`（G-E3，7 枚：bus ops/core 拆/SPI/两 binding/NT36536 解码/**no-flash 固件下载**） | 7 | To 2（dmitry/hansg）+ Cc 9（三列表 + binding 三维护者 + Konrad + 两位先例作者） | `<20261202003159.1321846-1-…>` … `-7-…` | 250 ×7 | lore **200**，线程 7 封全部在档（逐封 Subject 已核） |
| 3 | 回信 Mark Brown（`re-widgets-mark-brown.txt`） | 1 | 同上 10 地址 | **实发 `<179617158100.1340974.3877267448879700615@mail.ustc.edu.cn>`**（原记 `<179617158015.…>` 是 dry-run 预发 MID，2026-12-02 D10 巡检按 `Sent Items` UID 1723786567 + lore 线程第 3 封 + patchwork comment 27425902 三处对齐后更正），`In-Reply-To: <a5939937…@sirena.org.uk>` | 发送 OK | lore 线程 `…/20261201120404.2467804-1-…/t.mbox.gz` 第 3 封在档 |

- 第 2 批的第 7 枚写法依据 = Konrad Dybcio `2026-12-01T13:31:43Z` 的裁决（方案 (b)：DT `firmware-name`、blob 由用户/分布式自备），
  `firmware-name` 为 optional、无内置 blob、无 linux-firmware 承诺（`archive/20261219-reports-old/nt36536-ts-patch7-20261202.md`）。
- 发送前父代理发现并修掉两处**会毁投递**的问题：
  ① `0001–0005` 的 commit message **缺 `Signed-off-by`**（checkpatch ERROR；6 枚里只有 0006/0007 有）⇒ 已补；
  ② `scripts/send-preflight.sh` **G1 逐枚对 pristine 查** ⇒ 依赖系列 4/7 假红（发的是累积序列）⇒ 改成**累积模式**
  （真应用前序后再查下一枚，末尾 reset+clean 回退），并把回退从「逆序 apply -R」换成 reset/clean（逆序在新的改名+新文件混合系列上会失配，实测留 9 项残留）。
- 台账：`versions/send-approvals.tsv` 两行 approved；holder = 父代理（本轮无人工在场，批准依据 = 用户同会话明文「允许投递」）。

## 7. 2026-12-02T01:05Z 批次：nt36536-ts **v2**（7 封，bot 两条结论的整改版）

批准链：`send-approval --request`（指纹 `002519c6b3934ad2618c8fdbf2f0b4ff23fccc9f59eb27437b7d575bdeb48a5e`）
→ 用户回「2.可以发」→ `--approve --by xuqianhui`（指纹一致）→ SEND.sh 门 0/1 双绿 → 实发。

| 项 | 值 |
|---|---|
| Subject | `[PATCH v2 N/7]`（N=1..7，逐封断言过） |
| MID | `<20261202010542.2508257-1-…>` … `-7-…` |
| Result | **250 × 7**（`logs/sent-20261202T010542Z.txt`） |
| lore 归档 | 7 封全部 **HTTP 200**（逐 MID 实查） |
| patchwork | **v2 已入档**：`15044339`–`15044345`（7/7，state=`new`，`01:05:36–01:05:42`）；v1 的 15044196–15044202 仍在（待其自动转 superseded，下轮复核） |
| To / Cc | dmitry.tokorkhov@ + hansg@ ；Cc = linux-input/devicetree/linux-kernel + robh/krzk+dt/conor+dt + konrad.dybcio + kholk11 + gchan9527 |

改了什么（相对 v1，只有 2 枚有代码变化）：
1. **0002**：补 `dev_set_drvdata(dev, data)`（v1 删了 `i2c_set_clientdata` 没补 ⇒ suspend/resume 空指针，sashiko `[High]`）；
   并把 per-controller 数据改成胶水层解析后传参（`i2c_get_match_data()`）。
2. **0003**：SPI 胶水用 `spi_get_device_match_data(spi)`（sashiko `[Medium]`：`device_get_match_data()` 对 `spi_device_id` 返回 NULL ⇒ probe -EINVAL）。
3. 0005 的类型改名 `nvt_ts_i2c_chip_data` → `nvt_ts_chip_data` 同步覆盖新参数的声明/原型。

复核：7.4-rc5 worktree 实编三模块 `W=1` **0 warning rc=0**；preflight 累积 7/7 全绿；bot 两条结论用
`scripts/bot-review-check.py --mark-done versions/bot-review-handled.tsv` 登记为已处理。

## 8. 2026-12-02T01:42Z coresight 订阅催批信（回信/催办类，不在 send-approval 闸内）

- 触发：用户在 Postorius 登录态实测列表页回显 **`You have a subscription request pending. If you don't hear back soon, please contact the list owners.`**
  ⇒ pending 在 moderator 队列（策略 = `confirm_then_moderate`；`archive/20261219-reports-old/coresight-subscription-state-20261202.md` §0 的「两种策略」二选一已定死）。
- 收件人：`coresight-owner@lists.linaro.org`；To-only（`--suppress-cc=all`，头部随文件）。
- 正文：`subscribe-request-coresight-owner.txt`；日志 `logs/sent-subscribe-coresight-owner.txt`。
- MID `<20261202014243.4150198-1-xiaqinghuan@mail.ustc.edu.cn>`，**Result: 250**（dry-run 先绿：`logs/` 同名 dry-run 未留档，RCPT 实测见发送前终端输出）。
- 一句话内容：批订阅 + 顺带放行同地址 6 封 held（v1 11-27T11:31Z / v2 13:30Z 的 CTCU+TPDA MODULE_DEVICE_TABLE 系列；已带 James Clark 的 Reviewed-by）。
- 台账：`versions/mail-subscriptions.tsv` coresight 行补「pending 实测 + 催批信 MID」，status 保持 `unknown`（判据硬线：Welcome 回执或本人归档命中才算 confirmed）。

## 9. 2026-12-02T03:40Z 批次：nt36536-ts **v3**（7 封，真机验证过的版本）

批准链：`send-approval.sh --request`（指纹 `af685366f77e872214f9f2a323d8e32aa134c3e2e8d3e1fe1bf82d414f293476`，收件人 To 2 / Cc 9）
→ 用户 2026-12-02 会话内「可以发v3」→ `--approve --by xuqianhui`（指纹一致）→ `SEND.sh` dry-run 绿 → `--yes`。

| 项 | 值 |
|---|---|
| Subject | `[PATCH v3 N/7]`（N=1..7） |
| MID | `<20261202034023.1744045-1-…>` … `-7-…` |
| Result | **7/7 `Result: 250`**（`patches/upstream/nt36536-ts-20261201/logs/sent-20261202T034023Z.txt`） |
| lore 归档 | `…/t.mbox.gz` **HTTP 200 / 27 808 B**，解压 **7 封**、`Subject: [PATCH v3` **7 条**（2026-12-02T03:41Z 查） |
| patchwork | **已摄取 5/7**：`15044717`(1/7)、`15044716`(2/7)、`15044718`(3/7)、`15044720`(5/7)、`15044722`(7/7)，state=`new`；**4/7、6/7（两枚 binding）尚未见索引**（2026-12-02T03:45Z 查；下一轮 D10 复核） |
| 上一版 | v2（`15044339–15044345`）仍 `new`；**v1 已转 `superseded`**（`15044196–15044202`，本轮现查） |

**v3 相对 v2 改了什么（三条真机暴露 + 机器人那批）**
1. 0003 SPI 读帧：`spi_write_then_read`（一个 message 两段 transfer）→ **单枚全双工 `spi_transfer`**（`len = count + 2`、`tx[0]=reg&0x7f`+dummy、载荷自 `rx+2`），tx/rx 走 `kmalloc`（DMA 目标不能是调用方缓冲/栈）。
2. 0002 `reset` GPIO：`devm_gpiod_get` → **`_optional`**（依据：binding `required:` 不含 `reset-gpios`；已知板无该线；vendor `nvt_36xxx.ko` 不驱动 GPIO、复位是带内 `0x7fff80←0x5a`）。
3. 0007：分区载荷长度按**格式语义** `size + 1`（长度字 = 最后一字节的文件偏移，对所有分区成立）；trim 不匹配改 **`dev_err`**（不再静默）。
4. 机器人那批 8 条真缺陷 + 1 条误报（`fw_parse` 描述符搜索，用真实 253952 B 镜像实测判负→只改注释）+ `__free()` 建议；另补 AI 披露行（v1/v2 从未带）。

**真机证据（发前）**：零重启热插拔（模块 vermagic = 在机内核）⇒ probe 成功 → `trim 15 0e 00 23 65 03` → `cascade strap 02` → **`firmware 1a.01 event protocol f1 PID 6097`**、无 `auto-copy timed out`；反面对照（挪走 blob）`-2` + `dev_err`×5、不致命；回滚后旧内建驱动与 input 节点复原。全账 = `archive/20261219-reports-old/nt36536-patch7-hotplug-20261202.md`、`archive/20261219-reports-old/nt36536-ts-v3c-partition-length-20261202.md`。

## 10. 2026-12-02T06:14Z 批次：nt36536-ts **v4**（7 封，v3 发出后 2 条 sashiko [Medium] 的处置版）

批准链：`send-approval.sh --request`（指纹 `eaa228313cdf11014e178bb1ba2044d085e66b5d68f2e7cf0d7d0370085bef43`，To 2 / Cc 9）
→ 用户 2026-12-02 会话内「可以发v4」→ `--approve --by xuqianhui`（指纹一致）→ `SEND.sh` dry-run 绿 → `--yes`。

| 项 | 值 |
|---|---|
| Subject | `[PATCH v4 N/7]`（N=1..7） |
| MID | `<20261202061414.548247-1-…>` … `-7-…` |
| Result | **7/7 `Result: 250`**（`patches/upstream/nt36536-ts-20261201/logs/sent-20261202T061414Z.txt`） |
| lore 归档 | `…/t.mbox.gz` **HTTP 200**，解压 **7 封**、`Subject: [PATCH v4` **7 条**（2026-12-02T06:16Z 查） |
| patchwork | **发送后 ~3 min 未摄取**（查询 `since=2026-12-02T06:00:00` 返回 0；入库常态滞后）⇒ 下一轮复核并补登本行 |
| 上一版 | v3（`15044716–15044722`）将转 superseded |

**v3 → v4 只改 0005**（其余 6 枚 diffs 逐字未变，仅 Subject 版本段与格式头 hash 变）：
1. `[Medium]` `ABS_MT_TOUCH_MAJOR` 无条件注册 —— **成立**：`nvt_ts_chip_data.reports_width` 新字段，只有 `nvt_nt36536_ts_data` 置 `true`，probe 里门控 `input_set_abs_params(ABS_MT_TOUCH_MAJOR, 0, 255, 0, 0)`（NT11205/NT36672A 不解码宽度，此前注册了却永远报 0）。
2. `[Medium]` 校验和偏移差一 —— **误报**：在跑的本地驱动 `build/daily/drivers/input/touchscreen/novatek-nvt36xxx-spi.c:640-644` 是 `sum(data[1..64])` 对 `data[65]`、记录自 `data[1]` 起 ⇒ 换成报告坐标就是 `sum(buf[0..63])` 对 `buf[64]`，与 v3 逐字节等价。唯一成立的部分：`NVT_TS_NT36XXX_PACKET_SIZE` 109 是本地缓冲长度（108 载荷 + 永不参与的空位），**改成 108**。

门禁（全部重跑）：preflight `VERDICT: OK`（G1 累积 7/7 on `v7.3.6-base`、G2 claim 7/7、G3 checkpatch **0 ERROR ×7**；2 个已知 W = 0003 MAINTAINERS、0007 binding 文档宜单独一枚）、arm64 `W=1` 三模块 **0 warning**、`dt_binding_check` rc=0、msg-style **GREEN**。
原始日志 = `patches/upstream/nt36536-ts-20261201/logs/v4-gates-20261202/`（含复跑 README）。

**真触点口径（不夸大）**：用户本轮实测「下滑始终正常」——那是在机**内建** `novatek-nvt36xxx-spi` 的表现；`/tmp/nvt-hot/`（v3 模块 + `user-touch.sh`）已被 /tmp 清理，**本系列模块的真触点仍未做过**（`archive/20261219-reports-old/nt36536-patch7-hotplug-20261202.md` §9 的门照旧）。
**证据耐久性教训**：该报告引用的 `/tmp/nvt-hotplug/*.log`、`/tmp/nvt-hot/*.log` 现已不存在；只有 `reports/artifacts/nt36536-v3c-20261202/` 里的镜像解析件留下。今后设备侧日志一律先落 `reports/artifacts/` 再写报告。

## 11. 2026-12-02T09:09–09:10Z 三系列同批：panel **v3** / mdss **v6** / nt36536-ts **v5**（16 封全 250）

批准链（三个系列各自一份申请单，用户 2026-12-02 会话内「都可以发送」）：
`send-approval.sh --request` → `--approve --by xuqianhui`（三份指纹均与申请时一致：panel `cedb1005…`、mdss `8464cd34…`、ts `bb21ac75…`）→ `SEND.sh --yes`。

| 系列 | 枚数 | Subject | MID 前缀 | Result | lore（`t.mbox.gz` 200） |
|---|---|---|---|---|---|
| `novatek-nt36536-panel-v3-20261202` | 5（cover+4） | `[PATCH v3 N/4]` | `<20261202090911.3987891-N>` | **5/5 `Result: 250`**（`logs/sent-20261202T090911Z.txt`） | 线程 5 封 ✓ |
| `m8-mdss-v6-20261202` | 4（cover+3） | `[PATCH v6 N/3]` | `<20261202090933.3989092-N>` | **4/4 `Result: 250`**（`logs/sent-20261202T090933Z.txt`） | 线程 4 封 ✓ |
| `nt36536-ts-20261201-v5-20261202` | 7 | `[PATCH v5 N/7]` | `<20261202091015.4003538-N>` | **7/7 `Result: 250`**（`logs/sent-20261202T091015Z.txt`） | **7/7 逐封 200**、线程 7 封 ✓ |

**发前被父代理修掉的三处会毁投递的缺陷（不在子代理报告里）**：
1. panel v3 的 cover：subject 83>75 字符、正文 41>30 行、9>3 段（继承 v2）⇒ 重写为 3 段 / 24 行 / 最长 74 列（`…add 40/24 Hz modes, fix lifecycle`）。
2. `scripts/send-preflight.sh` 把 cover 当可应用补丁跑 G1/G3 ⇒ 每个带 cover 的系列必假 FAIL（「输入中没有合法补丁」/「not a unified-diff patch」）⇒ 改为 cover 跳过 G1/G3、**G5 仍查 cover**。
3. `scripts/msg-style-check.py` 把 cover 里 git 自动生成的 shortlog + diffstat 当作者散文计数 ⇒ 每个 cover 假红 ⇒ 在 shortlog 头/`-- ` 处截断；selftest 增加一条**能判死变异**的用例（把修复回退跑 selftest ⇒ FAIL）。
4. mdss v6 原本只有 2 枚且 Subject **无版本号**（`[PATCH 1/3]`、`[PATCH 2/3]`）、无 cover ⇒ 补成完整 v6 全集（cover + 1/3~3/3 全标 `v6`），3/3 与 v5 **逐字节相同**（三个 `Reviewed-by` 原样保留）；3/3 的 message 长段落用 preflight `--allow-verbose` 带理由豁免（理由进 receipt）。

门禁：三系列 `PREFLIGHT_OK`（`T090214Z` / `T090521Z` / `T090525Z`）；父代理独立复跑 panel v3 `git am` 4/4、mdss v6 `git am` 3/3、ts v5 `git am` 7/7；checkpatch 0 ERROR；msg-style GREEN（mdss 3/3 为豁免项）。

patchwork 摄取：三系列发送后未复核（入库常态滞后数分钟到数小时），下一轮补登。

## 12. D 轮三封回信（2026-12-02T15:18Z，用户「可以发」后实发，3/3 `Result: 250`）

> 授权：用户 2026-12-02 23:1x「可以发，可以撤回」（破例：Linux 上游暂停发信政策下的**纯认收类**回信）。
> 通道 = `git send-email` + USTC smtp；keyring 可取；RCPT 预检 = OK 2 / UNKNOWN 6 / REJECTED 0（UNKNOWN 全是探测源被 spamhaus 挡，不是地址死活）。

| # | 对象 | Subject | Message-ID | RCPT | Result |
|---|---|---|---|---|---|
| 1 | Srinivas Kandagatla（Cc Mark Brown 等） | `Re: [PATCH] dt-bindings: sound: qcom,sm8250: document widgets` | `<20261202151839.699832-1-…>` | 1 | 250 |
| 2 | Krzysztof Kozlowski（nt36536 v5 线程） | `Re: [PATCH v5 1/7] Input: novatek-nvt-ts - add transport ops abstraction` | `<20261202151841.700519-1-…>` | 1 | 250 |
| 3 | Mathieu Poirier（coresight hold） | `Re: Pending subscription request + 6 held posts for xiaqinghuan@mail.ustc.edu.cn` | `<20261202151843.702142-1-…>` | 1 | 250 |

- 原文 = `out/mail-20261202/d-round/{1,3,4}-*.txt`；原始日志 = `out/mail-20261202/logs/sent-*.txt`（dry-run 同名 `dry-run-*.txt`）。
- **发前改掉一处会变成假陈述的句子**：草案原写「patchwork dt 侧 series 1229165 已 handled-elsewhere/superseded、无 new」——
  实测 `patches/15045554`、`15045556` 仍是 `state=new`（API 逐件查）⇒ 改为「仍为 new；若要显式状态标记请告知做法，我们照做」，并声明撤回不重投。
- 「撤回」的执行面受客观限制：patchwork 无提交方状态变更 API，4/7、6/7 的 state 只能由 DT 维护者改；我方动作 = 线程内声明撤回 + 不重投 + 请问首选标记方式（已在信里写明）。
