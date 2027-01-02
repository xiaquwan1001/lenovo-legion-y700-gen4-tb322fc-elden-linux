# dwc3 v18 — Thinh Nguyen 往来邮件与评审历史（只读调查，2026-12-16）

- **日期**：2026-12-16（UTC 04:0x–04:3x 现查）
- **lane**：L1 mail-io（`.pi/plans/dwc3-v18-20261216/PLAN.md`，只读调查）
- **边界**：只读 IMAP（`BODY.PEEK`，不置 \Seen）、只读 lore/patchwork；**未发信、未改仓库任何其它文件**。本文件是唯一写入。
- **调查对象**：Thinh Nguyen `<Thinh.Nguyen@synopsys.com>` × 本项目 dwc3 两连接器系列 v1–v17，重点 = 2026-12-15T23:36:44Z 的 v17 回复 MID `<ayHJ_BFwMt5vPJWV@vbox>`（邮箱序号 **14371**）。
- **结论一句话**：**Thinh 对本系列的第一条、也是唯一一条人类回复就是 12-15 那封**；v1–v16 期间他对本系列 **零评论**（三重取证：lore 全库、patchwork 17 枚 patch comments、IMAP 三箱）。他的要求可归纳为 5 条 + 1 条文风红线，其中 **1)/2) 否定 v17 的 binding 形状与 dwc3 落点**、**4) 与「别贴 LLM 长文」是态度性不满**；答复必须**短、只讲承诺与一个待确认点、不要辩解、不要贴门禁数字**。

---

## 0. 摘要（5 行）

| # | 事实 | 证据 |
|---|---|---|
| 1 | v17 回复 = 2026-12-15T23:36:44Z，MID `<ayHJ_BFwMt5vPJWV@vbox>`，In-Reply-To = v17 cover `<20261130012603.189458-1-xiaqinghuan@mail.ustc.edu.cn>`；**逐字在档**（linux-usb / linux-arm-msm / linux-devicetree 三归档 raw 均 200） | `mailctl.py show 14371`；`mailctl.py lore linux-usb ayHJ_BFwMt5vPJWV@vbox`；lore 三归档 raw 实测 |
| 2 | 该回复是 Thinh 在 v1–v17 上的**首条**回复：lore 全库 `s:connectors AND f:thinh.nguyen@synopsys.com` 全时段 **只 1 条**（即它）；patchwork 本系列 17 枚 patch 的 comments 里 Thinh = **0** | 见 §2.2 三条命令 |
| 3 | 他给了 **4 条 concern + 2 条要求**：① dwc3 不该管 receptacle mux，交独立 driver 管 mux 与两个 connector；② mux 要自己一个 node；③ 同 role 只换 port 为何要 reinit；④ 两口切换从未测，别投未测补丁；⑤ 别贴 LLM 长文；⑥ rebase 到 Greg 的 **usb-testing** | §1.2 原文引用 |
| 4 | 本系列其余人类回信只有 **Rob Herring**（v8 11-10、v9 11-18）与 **Krzysztof Kozlowski**（v1 10-14、RFC v3 10-23、v4/v5 11-02、v10 11-21）；他们的意见（gpio-mux binding、单 port 双 endpoint）v9 起已吸收，与 Thinh 的 ① ② 方向**一致不冲突** | §2.4 |
| 5 | 答复 A 方案最大的三个雷：**解释/辩解第 3 点**、**把设计反问回他**（"does that match the shape you have in mind?" / "Which behaviour do you expect?"）、**在回复里再次铺陈门禁/版本史**。另外：**ping-04（12-16）必须取消**，不得在维护者刚回信后发 ping | §3 |

---

## 1. v17 回复（2026-12-15T23:36Z）逐条要点与原文关键句

### 1.1 信封与归档核对

| 项 | 值 | 核对结果 |
|---|---|---|
| From / To / Cc | `Thinh Nguyen <Thinh.Nguyen@synopsys.com>` → `Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>`；Cc = Thinh, gregkh, linux-usb, robh, krzk+dt, conor+dt, devicetree, linux-arm-msm, linux-kernel | 公开线程（**不是私信**）⇒ 答复应 reply-all 留线程 |
| Date / MID | `Tue, 15 Dec 2026 23:36:44 +0000` / `<ayHJ_BFwMt5vPJWV@vbox>` | IMAP 序号 **14371**（INBOX） |
| In-Reply-To / References | `<20261130012603.189458-1-xiaqinghuan@mail.ustc.edu.cn>`（v17 cover） | 与 v17 cover 严格同线程 |
| lore 归档 | `https://lore.kernel.org/linux-usb/ayHJ_BFwMt5vPJWV@vbox/` | `mailctl.py lore linux-usb ayHJ_BFwMt5vPJWV@vbox` = 2 轮 Anubis 后取到 raw；另外两归档 `…/linux-arm-msm/<mid>/raw`（21716 B）、`…/linux-devicetree/<mid>/raw`（21695 B）均 200 |
| 线程规模 | v17 线程 = cover + 3 枚 patch + sashiko + Thinh = **6 封**（lore 线程页 "5 replies; 6+ messages"） | lore 线程页 / 关键词搜索列表一致 |
| 机器人意见 | sashiko（`<sashiko-outbox-240210@kernel.org>`，2026-11-30T01:35:30Z）**"found no issues"** | `mailctl.py show 10520` —— **唯一实质意见就是 Thinh 这封** |
| patchwork | v17 三枚 = 15035417（1/3）/ 15035418（2/3）/ 15035416（3/3），state=`new`、check=`pending`、**comments=0** | cover 上的回信 patchwork 不记（已确认三枚 comments 全 0） |
| 时距 | v17 投于 2026-11-30T01:26Z，回复 2026-12-15T23:36Z = **15.9 天后**；我方**从未 ping**（ping-04 原排 12-16，未发） | §2.5 + `out/mail-20261209/CALENDAR.tsv` |

### 1.2 逐条要点 + 原话（正文逐字，仅 Thinh 的文字）

**前言（文风红线，独立一句，不是 numbered point）**
> "Please don't post an LLM wall of text. Much of this can be trimmed to make it easier to read."

**1) receptacle mux 不该由 dwc3 管**
> "1) dwc3 should not handle the receptacle mux. This should be done by a separate driver for the mux and the 2 connectors."

对照 v17 现状：`patches/upstream/dwc3-v17-20261130/v17-0003-…patch` 在 `drivers/usb/dwc3/core.c` `__dwc3_set_mode()` 里 `mux_control_select()/mux_control_deselect()`、在 `drd.c` 里 +319 行注册两个 role-switch。**= 直接否掉 3/3 的落点**。

**2) mux 要有自己的 node**
> "2) The mux should be in its own node, not part of dwc3."

对照 v17 现状：`v17-0001-…patch` 把 `mux-controls` 加在 **dwc3 节点** 的 `if: required: [mux-controls]` 分支上，两个 connector 写成 dwc3 `ports/port@0/endpoint@0`、`endpoint@1`（各带 `usb-role-switch` + `mux-state`）。**= 直接否掉 1/3 的形状**。
旁证：这与 Rob Herring v8 的 "Use the gpio mux binding."（`<20261110163640.GA85824-robh@kernel.org>`）方向**同侧**——「gpio-mux 控制器本身就是一个独立 node，被 `mux-controls` 引用」，见 §2.4。

**3) 同 role 只换 port 时为什么 reinit 控制器**（疑问句，不是结论）
> "3) Why reinitialize the controller when only the port changes and the role stays the same?"

对照 v17 现状（他质疑的就是这里）：
- `v17-0003` 的 hunk 注释原文：「*Moving the shared data path to the other connector is a mode switch even when the role does not change: the running host or gadget instance has to be torn down while its own data lines are still selected.*」，实现上 `port_switch = mux && mux_port != active_port;` 后走整条 mode-switch 路径（`dwc3_set_prtcap()` 重新初始化）；同 role 时还额外 `dwc3_enable_susphy(dwc, false)`。
- 所以这题**我们有事实答案**（旧 host/gadget 实例绑在旧口 data lines 上，要先停再切 mux），但他显然倾向「不该 reinit」。**注意**：他问的是 why，不是 "don't do it" —— 答复里给一句事实原因 + 一句「会按你的意思改 / 会先实测再定」即可，**不要长篇论证**。

**4) 两口切换从未测 ⇒ 别投未测补丁**
> "4) Switching between the 2 ports was never tested. Please don't submit untested patches, especially ones this involved."

对照 v17 cover 自陈（`v17-0000-cover-letter.patch` "Not tested" 段）："*The two receptacles were never swapped by hand, so there is no sample of the mux state following the plugged receptacle… A flip of that line under cable movement is still unobserved.*"（GPIO29 观测到 "out low" 只证明 current 状态，不证明随插拔翻转）。**事实成立，无可辩**。
加重情节：v17 是 **rebase-only 投递**且 cover 开头第一段就写 "A rebase-only posting… Nothing in the series changed" —— 在他的阅读里这等于「明知没测还再投一次第 17 版」。

**5) 基座：rebase 到 Greg 的 usb-testing**
> "Also, please rebase on Greg's usb-testing."

对照 v17 现状：基座 = torvalds **v7.4-rc5**（`fe6ff8d5d675`），见 `patches/upstream/dwc3-v17-20261130/README.md` 与 `archive/20261219-reports-old/dwc3-v17-rebase-20261130.md §1`。注意分支名是 **`usb-testing`**（gregkh/usb），不是 `usb-next`；既有报告 `archive/20261219-reports-old/upstream-ready-check-20261203.md §R9` 提示 `usb-next` 上 `drivers/usb/roles/class.c` 已漂（`8ea703e63ffb…`），v18 重切时按 usb-testing 现取。

**全文（逐字，供答复起草时对照，勿再引用进回信）**

```
Hi,

On Mon, Nov 30, 2026, Qianhui Xu wrote:
> Two USB Type-C receptacles can share one High Speed D+/D- pair if a
> multiplexer selects which of them drives the controller.  This series
> describes that in the DWC3 binding, adds the endpoint-scoped role-switch
> lookup the connectors need, and drives the shared data path from the DWC3
> mode worker through the mux controller API.
>
> "Not tested" and "Known gaps" below are the v15/v16 text, unchanged; the
> hardware section now says explicitly that the recorded run predates this
> rebase.
>

Please don't post an LLM wall of text. Much of this can be trimmed to
make it easier to read.

There are several concerns here:

1) dwc3 should not handle the receptacle mux. This should be done by a
   separate driver for the mux and the 2 connectors.

2) The mux should be in its own node, not part of dwc3.

3) Why reinitialize the controller when only the port changes and the
   role stays the same?

4) Switching between the 2 ports was never tested. Please don't submit
   untested patches, especially ones this involved.

Also, please rebase on Greg's usb-testing.

Thanks,
Thinh
```

---

## 2. 历次 Thinh 回信时间线及编号（v1–v17）

### 2.1 结论

**2026-12-15T23:36Z 的 `<ayHJ_BFwMt5vPJWV@vbox>` 是 Thinh 对本系列（v1–v17，含 10-13 首发、RFC v3、v2–v16）的第一条也是唯一一条回复。此前他对本系列 0 评论、0 口头意见、0 Trailer。**

### 2.2 三重取证（互相独立，结论一致）

1. **lore 全归档、全时段按发件人 + 主题词**
   `s:connectors AND f:thinh.nguyen@synopsys.com`（`/all/`）→ **仅 1 条**：`ayHJ_BFwMt5vPJWV@vbox`（2026-12-15T23:37:12Z 归档）。
   同族搜索 `"two connectors sharing one HS"`（/linux-usb/）→ 该系列 v1…v17 全部 posting + sashiko 机器人 + **只有这一封人类回信**（Rob/Krzysztof 不在这个关键词集合内，见 §2.4）。
   `s:role-switch OR s:mux` + `f:thinh` → 与本系列无关（dwc2 / 2026-03 UCSI 语义讨论，见 §2.6）。
2. **patchwork**：本系列在 patchwork linux-usb 下 17 枚 patch（14884729 … 15035417/15035418/15035416），逐枚拉 `/comments/`：**Thinh 一条都没有**；comments 非空的只有 sashiko/kernel-test-robot（submitter=None）与 Krzysztof ×5（含 v1 10-14、v5 11-02；2027-01-02 勘误）、Rob ×1。
3. **IMAP 三箱**（INBOX + Junk E-mail + Sent Items，`--days 400`，15242 行）：`From` 含 Thinh 的**只有 6 行 = 4 个唯一 MID**（2 个 MID 重复投递），其中 **只有 14371 与本系列有关**；Sent Items 里我方对 Thinh 的回信 **0 封**（唯一的我方 "Re:" 是 11-24 `duplicate-notice-1@local` 自动重投通知）。

### 2.3 邮筒里 Thinh 的全部 4 个 MID（供交叉引用）

| 日期(UTC) | MID | 邮箱序号 | 主题 | 是否本系列 |
|---|---|---|---|---|
| 2026-10-22T23:44:25Z | `<atqdCfSLOD_g66i4@vbox>` | 3086（重投 3087） | Re: [PATCH] usb: dwc3: qcom: Check for L2 only when suspending a host with wakeup | 否（Fabricio Akio 的 qcom 补丁） |
| 2026-11-05T00:02:46Z | `<auu9hx_Xnjbi3WkB@vbox>` | 5533 | Re: [PATCH v2] usb: dwc3: qcom: Defer VBUS override update during system suspend | 否（Vladyslav 的 qcom 补丁） |
| 2026-11-11T03:00:55Z | `<avPYz8Bph8D7LGSX@vbox>` | 6782（重投 6783） | 同上线程 | 否 |
| **2026-12-15T23:36:44Z** | **`<ayHJ_BFwMt5vPJWV@vbox>`** | **14371** | **Re: [PATCH v17 0/3] usb: dwc3: support two connectors sharing one HS data bus** | **是（本系列唯一）** |

### 2.4 本系列此前的人类回信（不是 Thinh，但必须一起看：方向与他一致）

| 日期(UTC) | 人 | MID / patchwork | 原话要点 |
|---|---|---|---|
| 2026-10-14T11:13Z | Krzysztof Kozlowski | patch 14884781 comment 27282012 | v1 2/3 把同系列 1/3 刚加的 `usb-psy-name` 搬家 → `No, you just added it!`（补丁组织，非 mux 内容） |
| 2026-10-23T07:49Z | Krzysztof Kozlowski | `<20261023-conscious-newt-of-experience-2dddf2@quoll>`（patch 14899879 comment 2738xxxx） | RFC v3 夹在 v2 sashiko 线程里 → "I assume RFC, so I drop this patch from DT patchwork."（流程口径） |
| 2026-11-02T08:07Z | Krzysztof Kozlowski | patch 14931316 comment 27326484 | v5 1/2 重发：resend 说明不进 git log、`misthreaded - missing rest of patchset`、要求读 submitting-patches 并用 b4 |
| 2026-11-02T08:13Z | Krzysztof Kozlowski | patch 14915401 comment 27326499 | `Unanswered Sashiko comments plus some confusion with duplicated posting of v5 without the rest, dropping.` |
| **2026-11-10T16:36:40Z** | **Rob Herring** | **`<20261110163640.GA85824-robh@kernel.org>`**（v8） | **"Use the gpio mux binding."** ＋「ports are for separate data streams. Endpoints are for mux'ed data streams… port@0 should have 2 endpoints and port@2 dropped.」→ **v9 起照办**；**与 Thinh 的 ① ② 同向** |
| 2026-11-18T15:34:57Z | Rob Herring | patch 14991603 comment 27385275（v9） | 追加意见（v10 吸收） |
| 2026-11-21T09:11:00Z | Krzysztof Kozlowski | patch 15007992 comment 27394282（v10 binding） | 流程：AI 披露不进 commit msg 要进 changelog、反复重投/挂旧线程、不回应反馈（非绑定内容；2027-01-02 勘误补正） |

⇒ **口径**：「此前无人回」不成立（Rob/Krzysztof 都回过）；「**此前的回应都是 DT 口径、Thinh 从未就本系列表态过**」成立。答复里**不要把 Rob 的话拿来当挡箭牌**（见 §3.3）。

### 2.5 我方 v1–v17 投递时间线（cover MID；全部实测于 IMAP 列表 + lore）

| 版本 | 投递时间 (+0800 / UTC) | cover MID | 人类回复 |
|---|---|---|---|
| v1（首发，无 v 标） | 10-13 18:29 / 10:29Z | `<20261013102927.1141696-1-xiaqinghuan@mail.ustc.edu.cn>` | 无（sashiko + kbuild-robot） |
| v2 | 10-17 16:13 / 08:13Z | `<20261017081320.220525-1-…>` | 无（sashiko） |
| RFC v3 | 10-19 21:18 / 13:18Z | `<20261019131848.344689-1-…>` | Krzysztof（10-23） |
| v4 | 10-26 20:32 / 12:32Z | `<20261026123211.243224-1-…>` | Krzysztof（11-02） |
| v5（fixups） | 10-31 23:01 / 15:01Z | `<20261031150154.1106455-1-…>` | 无（sashiko） |
| v5b | 11-02 13:41 / 05:41Z | `<179359806935.413510.7108025505776923330@mail.ustc.edu.cn>` | — |
| 11-04 投（无 v 标，"PATCH 0/3"） | 11-04 11:27 / 03:27Z | `<20261104032706.210042-1-…>` | 无（sashiko 2×High） |
| v7 | 11-06 19:28 / 11:28Z | `<20261106112811.963923-1-…>` | 无（v 标丢失，v8 重发说明） |
| v8 | 11-06 19:42 / 11:42Z | `<20261106114208.987284-1-…>` | **Rob Herring 11-10** |
| v9 | 11-17 13:21 / 05:21Z | `<20261117052137.32833-1-…>` | **Rob Herring 11-18** |
| v10 | 11-21 10:21 / 02:21Z | `<20261121022104.1507987-1-…>` | **Krzysztof 11-21** |
| v11 | 11-21 21:20 / 13:20Z | `<20261121132029.2379449-1-…>` | 无（sashiko） |
| v12 | 11-23 17:53 / 09:53Z | `<20261123095310.154352-1-…>` | 无 |
| v13 | 11-23 19:08 / 11:08Z | `<20261123110858.538884-1-…>` | 无 |
| v14 | 11-24 09:49 / 01:50Z；重发 12:52 / 04:52Z | `<20261124015002.1426767-1-…>` / `<20261124045220.595001-1-…>` | 无 |
| v15 | 11-25 16:12 / 08:12Z | `<20261125081219.3661014-1-…>` | 无（sashiko） |
| v16 | 11-25 22:23 / 14:23Z | `<20261125142309.3265777-1-…>` | 无（**sashiko "found no issues"**） |
| **v17** | **11-30 09:26 / 01:26Z** | **`<20261130012603.189458-1-…>`** | 无（sashiko no issues 01:35Z）→ **Thinh 12-15T23:36Z** |

（v1–v17 合计 19 次投递/重发，人类回信 8 条：Krzysztof ×5、Rob ×2、**Thinh ×1**。ping 发出数 = **0**。2027-01-02 勘误：原表漏列 v1 10-14 与 v5 11-02；v19 之后的 6 条 krzk 评论与 v18/v19 线程时间线见 [dwc3-v19-krzk-reply-20270102.md](dwc3-v19-krzk-reply-20270102.md)。）

### 2.6 Thinh 的在档设计表态（跨线程可引，都是他的原话）

| 日期(UTC) | MID / 线程 | 原话 | 对我们的含义 |
|---|---|---|---|
| 2026-03-11T19:22Z | `<20260311192118.hpf6nujgikytngvl@synopsys.com>`（grumpy DWC3+UCSI, usb-role-switch semantics） | "That property description is misleading. **We enable this property if we want to use the usb role-switch framework.** This has nothing to do with the hardware capability." / "**The usb-role-switch cannot just be inferred from the dr_mode. The use of the usb role-switch framework needs to be specified by the user.**" | `usb-role-switch` 是**显式选择加入**的框架开关，不是能力描述；不要把 role-switch 的存在从别处「推」出来（我们 v17 的「endpoint 级 usb-role-switch 查找」正是这种推导，2/3 大概作废） |
| 2026-03-13T22:14Z | `<20260313221402.nk3e5od5qrertyli@synopsys.com>` | "The setting of dr_mode is independent of whether UCSI is at play. It's a **hardware capability property**" | dr_mode = 能力；role-switch 用法 = 用户指定 —— 两者分离 |
| 2026-11-05T00:02Z | `<auu9hx_Xnjbi3WkB@vbox>` | "Good catch. However, **this should be fixed in the dwc3 core.** … This is simpler and **applies to all glue drivers**." ＋直接给 diff，"Yes, the role needs to be cached." | 偏好：**能放 core 就别放 glue/局部**；会给具体代码；会问 "Could you test this change instead…" ⇒ 他也认同**先测再发** |
| 2026-11-12T00:22Z | `<avUBz_JfXLIqK5yj@vbox>`（dwc3: wait for USB2 PHY clock recovery during role switch） | "There will be **problems with fixing this with delays in the driver**. … A delay here only covers the SW initiated path. Other paths … would still be exposed."（并引控制器 990 µs 集成要求） | **不喜欢在 role-switch 路径上用 SUSPHY/延迟打补丁** ⇒ 别再在回复里主动提 v17 3/3 那句 `dwc3_enable_susphy(dwc,false)`；他若追问再答 |
| 2026-10-22T23:44Z | `<atqdCfSLOD_g66i4@vbox>` | "Remote wakeup isn't the limitation. … To support this, we'd need to implement device hibernation." / "Fabricio's patch is fine as is." | 直接、简短、以 HW 语义为判据；短句定论 |
| 2026-12-16T01:03Z | `<ayHiqiWa-ruEQOgZ@vbox>`（dwc2 role switch） | "No, but **please address Sashiko's review** (only skip for USB_DR_MODE_OTG), and **let's wait for Inochi's series to land first**." | 惯例：**机器人意见要逐条消化**；前置系列没进树前不叠补丁 |

---

## 3. 对「答复 A 方案」的风险提示

> A 方案原文 = 父会话 2026-12-16T03:42Z 给出的草稿（"全盘接受 + 给出我们的 driver 形状并问一句确认"），逐字见 `.pi/sessions/2026-12-16T03-30-06-377Z_7a844146-0307-41af-8720-503e6b3d735e.jsonl` 中 `ts=2026-12-16T03:42:07.660Z` 的 assistant text（同期落盘 `.pi/plans/dwc3-v18-20261216/PLAN.md`）。下面逐句审。

### 3.1 他的两条硬红线（先说不能碰的）

1. **LLM wall of text** —— 他是在**回信里第一次**用这句话；这句话针对的不只是 v17 cover，也是对我们「用 LLM 写长文」的贴标签。⇒
   - 答复正文目标 **≤ 12–15 行、无标题、无表格、无门禁数字、无 patch/diff**；
   - **不要**在回信里写 gate 表、checkpatch 结果、commit sha、`git patch-id`、lore 链接；
   - **不要**写 "Changes since v17 / Background / Summary" 这类结构化小标题；
   - 一句 AI 披露（项目硬约束三件之一）**压缩成一行**，且不要写成道歉/辩解（例：「*Note: I draft my mail with an LLM writing assistant; every line, measurement and design decision is mine.*」），放在开头一行即可，不要展开成段。
2. **untested patches** —— "Please don't submit untested patches, **especially ones this involved**"。⇒
   - 答复里**不能承诺"我会把 reinit 去掉"却不带测试**（那等于承诺一个未测的行为，正好撞第 4 条）；
   - 应改成：「**先**把两口双向切换、以及拆分后的新 driver 在硬件上跑通，再投 v18」；
   - 不要解释为什么没测（无硬件/时间/基座变了/cover 说了 —— 全别提，等于找借口）。

### 3.2 A 草稿逐句风险审读

| A 草稿原句 | 风险 | 建议 |
|---|---|---|
| "Thanks for the review. **All four points are fair**; I will rework the series rather than respin v17." | "four points" 漏了他实际给了 **6 件事**（4 concern + LLM 长文 + rebase）；他会觉得没读完 | 改 "You are right on all of it. I'll rework the series rather than respin v17."（"all of it" 覆盖 6 件） |
| "…with the mux in its own node. My plan is a platform driver that binds that node, registers the two connector role switches, selects the mux, and forwards the resulting role to dwc3's existing role switch." | 方向正确、与他 ① ② 字面一致；**但只承诺了 mux node，没说"两个 connector 在 DT 里放哪"** —— v17 把 connector 写成 dwc3 `port@0` 的 endpoint，他若发现仍留在 dwc3 节点下，会再抓一次（他 ① 说的是 "a separate driver for the mux **and the 2 connectors**"） | 加半句明确 connector 节点也搬出 dwc3（落点写你自己的决定，别抛选项）；或把它作为**唯一待确认点**问清（见 3.3） |
| "**Does that match the shape you have in mind?**" | 把设计抛回给他；他 12-15 的语气是「你该想清楚」，且他答过设计问题也意味着他会花时间；两个问句叠在一起更糟 | 改成**陈述 + 一句极短的条件式**："I'll go with that unless you want the driver elsewhere."（只在必要时问） |
| "On the same-role port switch: **the reason** it went through the mode worker was to **tear down the running host/gadget instance** before moving the mux, since that instance was **bound to the old receptacle's data lines**." | 他问的是 why ⇒ 答事实是必要的；但整句读起来像**为 v17 辩护**；且暗示「所以 reinit 是对的」 | 压成一句事实、不加评价、不引用代码注释原句："It went through the mode worker because the running host/gadget instance still sat on the old connector's data lines." 然后**立刻转承诺**："I'll check on hardware whether the mux alone is enough and do whatever the measurement says."（**不承诺未测的行为**） |
| "If the controller should instead stay up and only the mux should switch, I will drop the reinitialisation. **Which behaviour do you expect?**" | ①把 kernel 行为决策外包给他（他会想：你不是该自己测吗）；② "I will drop the reinitialisation" = 承诺未测改动，撞第 4 条；③ 「expect」略显反客为主 | 删掉问句（至少在 A 里删）；改成「先测再定」的表述；如果他真的想要答案，可加半句："My impression is that the mux alone should be enough once it is outside dwc3; I'll confirm on hardware." |
| "The port swap was never tested; **the cover said so and posting it anyway was wrong**. I will exercise both receptacles in both directions and report the observations before resending." | 方向对（认错 + 承诺测）。「the cover said so」是多余的自我辩护式叙述；「report the observations before resending」可以，但别写成报告模板 | 改 "The port swap was never tested, and posting it anyway was wrong. I'll test both receptacles in both directions before sending v18." |
| "**v18 will be based on Greg's usb-testing.**" | 正确且必须答；注意分支名就是 `usb-testing`（不是 usb-next）；别在回信里加「基座 v7.4-rc5 → xxx」的版本学 | 保留原句，不加限定 |
| "**I will also keep the cover letter short.**" | 有点多余、且把注意力引回「LLM 长文」；但作为对他第 5 点的回应也不算错 | 可删（**直接做到**比承诺好）；若保留，用 "I'll keep it short." 并放进最后一句 |
| **缺失：AI 披露** | 项目 2026-10-31 用户授权要求回信**开头**如实披露 AI 辅助（三件必备之一） | **必须补一行**，但压到最短、放在称呼之后第一行，且不要展开成段（见 3.1） |

### 3.3 「哪些措辞可能触怒/应避免」清单

**绝对不要出现**
- "As you may know / As I mentioned / For the record right, v17 was a rebase-only posting with no code change…" —— 这正是他判定「LLM 长文」的那段信息。
- 任何形式的「我们当时的考虑是合理的 / we believe this approach is sound / was reasonable」。
- 拿别人的意见当挡箭牌：**"Rob suggested using the gpio mux binding"**、"Krzysztof already reviewed the binding" —— 他会读成推责。要提就说事实主语是自我："the mux node will be the existing gpio-mux controller referenced from the connector driver"。
- 版本学/门禁数字/repro 命令/链接/patch 片段（`checkpatch 0E/0W`、`git am rc=0`、`patch-id 60721b9fb7fb` 之类）。
- "Sorry for the noise / Sorry to bother you again" 这类过度道歉（他会觉得更占版面）；一次干净的自认错即可。
- 任何形式的反驳或修正他的判断（"actually it was documented as untested"、"the port switch does need a controller reset"）。
- 提 `SUSPHY` / `dwc3_enable_susphy` / PHY 时钟延迟（他对这类 driver 侧打补丁有明确负面表态，见 §2.6 2026-11-12）—— 除非他问。
- 多个问题连问（他现在最烦多段落 + 多问题）；**最多 1 个**问句，且必须是 yes/no 级别。
- "Would you prefer option A or B?"（抛选项 = 把设计责任推给他）。
- 承诺日期/时间表（"by next week"）—— 没测完就发新 patch 的时间承诺比不承诺更糟。

**应该出现**
- 认下全部六件事（一句话）。
- 明确「不重投 v17，重做」。
- 新结构一句话：mux + 2 connector 独立 driver、独立 node、dwc3 退回单 role-switch 路径；connector 节点落点（自家决定）一句。
- 第 3 点：**一句事实 + 一句「先测再定」**（不承诺未测行为）。
- 第 4 点：认下 + 「先测两台口双向再发 v18」。
- 第 5 点：`v18 based on Greg's usb-testing`。
- 结尾一行：以后文字精简（或直接不说、只用行动体现）。
- 开头一行 AI 披露（极短）。

### 3.4 需要在发信前先定死的三个口径（否则下一轮还会被抓）

1. **两个 connector 节点放哪**：他说 "a separate driver for the mux **and the 2 connectors**" + "mux in its own node"。若答复只承诺 mux 独立 node 而把两个 connector 留在 dwc3 `ports/endpoint@*` 下，等同只改了 ② 的一半。**建议在回信里写死自己的选择**（例如：connector 节点挂在 mux/connector driver 名下，用 `remote-endpoint` 指回 dwc3 的 HS port；或按 `usb-connector.yaml` 的 `usb-c-connector` 节点），**只留一处不确定**给他确认。这一条应由 upstream-m / 父会话定，不由回信现场发明。
2. **同 role 换 port 是否 reinit**：v17 3/3 的理由（旧实例在旧 data lines 上）是事实，但拆分后 mux 由独立 driver 管，controller 侧可能确实不需要 reinit。**答复只承诺"先测再说"**；要写「不 reinit」就必须先有硬件实测。
3. **`usb-role-switch` 的语义**：他 2026-03 明确「role-switch 框架用法是用户在 DT 里显式指定的，不能从 dr_mode 推」。我们 v17 2/3 的 endpoint 级 role-switch 查找是「推导式」的；v18 应回到 dwc3 节点级 `usb-role-switch` + 独立 connector driver 侧的 role-switch provider（consumer/provider 关系和主体要写清楚）。

### 3.5 流程项（不是措辞，但会决定观感）

- **ping-04 必须取消**：`out/mail-20261209/CALENDAR.tsv` 的 `out/mail-20261209/ping-04-dwc3-v17.txt`（原排 2026-12-16，To Thinh，Cc 8 个）—— 维护者刚回信，再发 ping = 严重减分。**本轮不要发任何信**（发信只由父会话在用户批后做）。
- 回信必须是 **reply-all 且带 In-Reply-To `<ayHJ_BFwMt5vPJWV@vbox>`**（线程不散；Cc 至少保留 gregkh / linux-usb / robh / krzk+dt / conor+dt / devicetree / linux-arm-msm / linux-kernel）。
- v18 下次投递补 **Felipe Balbi `<balbi@kernel.org>` 与 Heikki Krogerus `<heikki.krogerus@linux.intel.com>`**（`archive/20261219-reports-old/upstream-routing-audit-20261203.md §388`：yaml 的 get_maintainer 与 `roles/` 实际审阅人；v17 未 Cc）。
- 回信只答评审、不夹带 v18 计划细节/排期/门禁（等真发 v18 时在 cover 里说，且 cover 必须自己短）。

---

## 4. 可复现命令（本报告全部事实均下列命令实测）

```bash
cd /home/xuqianhui/y700-elden

# --- 1) 只读取回 v17 回复（邮箱序号 14371）并解 MIME（正文 base64）
timeout 180 python3 scripts/mailctl.py show 14371 | sed -n '1,60p'
timeout 180 python3 scripts/mailctl.py show 14371 | python3 -c "
import sys,email
m=email.message_from_bytes(sys.stdin.buffer.read())
print(m['From'], m['Date'], m['Message-ID'], m['In-Reply-To']); print(m['To']); print(m['CC'])
print('\n'+m.get_payload(decode=True).decode('utf-8','replace'))"

# --- 2) lore 归档三处核对（回复是否进 archive）
timeout 150 python3 scripts/mailctl.py lore linux-usb ayHJ_BFwMt5vPJWV@vbox | sed -n '1,20p'
timeout 150 python3 ~/.local/bin/lore-query.py \
  "https://lore.kernel.org/linux-arm-msm/ayHJ_BFwMt5vPJWV@vbox/raw"   | head -5
timeout 150 python3 ~/.local/bin/lore-query.py \
  "https://lore.kernel.org/linux-devicetree/ayHJ_BFwMt5vPJWV@vbox/raw" | head -5

# --- 3) 「Thinh 对本系列首条/唯一回复」的三重取证
timeout 150 python3 ~/.local/bin/lore-query.py \
  "https://lore.kernel.org/all/?q=s%3Aconnectors+AND+f%3Athinh.nguyen%40synopsys.com"      # ⇒ 只 1 条：ayHJ_BFwMt5vPJWV@vbox
timeout 150 python3 ~/.local/bin/lore-query.py \
  "https://lore.kernel.org/linux-usb/?q=%22two+connectors+sharing+one+HS%22"                # ⇒ 全系列 posting + 唯一人类回信
timeout 300 python3 scripts/mailctl.py --json inbox --days 400 --mailbox all > /tmp/dwc3_all.json
python3 - <<'EOF'
import json
rows=json.load(open('/tmp/dwc3_all.json'))
for r in rows:
    if 'Thinh' in r['frm']: print(r['mailbox'], r['id'], r['date'], r['message-id'], r['subject'][:70])
EOF
# patchwork：17 枚 patch 的 comments 逐枚计数（只需 curl，patchwork API 不挡）
timeout 60 curl -s "https://patchwork.kernel.org/api/1.2/patches/?project=linux-usb&q=two%20connectors&per_page=50" \
  | python3 -c "import json,sys; [print(p['id'],p['date'],p['state'],p['name'][:60]) for p in json.load(sys.stdin)]"
for id in 15035416 15035417 15035418; do
  echo -n "$id comments: "; timeout 60 curl -s "https://patchwork.kernel.org/api/1.2/patches/$id/comments/" \
    | python3 -c "import json,sys; print(len(json.load(sys.stdin)))"; done

# --- 4) 同系列其它人类回信 / Thinh 跨线程设计表态
timeout 120 python3 scripts/mailctl.py show 6711 | head -40        # Rob Herring v8
timeout 120 python3 scripts/mailctl.py show 3122 | head -30        # Krzysztof RFC v3
timeout 150 python3 ~/.local/bin/lore-query.py \
  "https://lore.kernel.org/all/?q=f%3Athinh.nguyen%40synopsys.com+AND+(s%3Arole-switch+OR+s%3Amux)"
for mid in 20260311192118.hpf6nujgikytngvl@synopsys.com 20260313221402.nk3e5od5qrertyli@synopsys.com \
           auu9hx_Xnjbi3WkB@vbox avUBz_JfXLIqK5yj@vbox ayHiqiWa-ruEQOgZ@vbox; do
  timeout 120 python3 ~/.local/bin/lore-query.py "https://lore.kernel.org/all/$mid/raw" > /tmp/$mid.txt; done

# --- 5) 只读旁证（v17 自陈未测 / 代码落点 / ping-04 / 门禁报告）
sed -n '36,100p' patches/upstream/dwc3-v17-20261130/v17-0000-cover-letter.patch
sed -n '95,200p' patches/upstream/dwc3-v17-20261130/v17-0003-*.patch
grep -n 'ping-04' out/mail-20261209/CALENDAR.tsv
sed -n '160,200p' archive/20261219-reports-old/upstream-ready-check-20261203.md
sed -n '60,75p' TASKS/UPSTREAM.md
```

（注意：`mailctl.py lore-search` 走的是 Atom 入口，本窗 4 轮 Anubis 后被拦（exit 3）；改用 `~/.local/bin/lore-query.py "<URL>"` 与 `mailctl.py lore <list> <mid>` 均通；`--json` 是**全局**参数，要写在子命令前。）

---

## 5. 残留风险与未核项

1. **lore `/all/` 的 Xapian 搜索可能漏收极旧/未索引页面**：本结论用 3 条独立路径互证（lore 主题词、patchwork comments、IMAP 三箱）+ 逐版本投递列表核对（v1–v17 全在），故「Thinh 此前 0 回复」可信度高；但 lore 有已知滞后（`TASKS/sessions/2026-12-01-§D10通信轮次下沉.md`：「lore `/all/` 索引滞后 ⇒ 查线程用列表级查询」）。
2. **`b:` 正文检索在该 Anubis 版 lore 上 404**（`f:… AND b:xiaqinghuan` 拿不到结果页），因此「他是否在别的线程提到过我们的名字」只能靠 `s:` 主题词覆盖，未用正文全文穷举。
3. **他的私人/公司邮箱可能另有通路**（Synopsys Outlook 侧不经由列表）—— 我们只能看到 IMAP 与 lore 两条通道；不过本系列所有投递 To=Thinh 且他 12-15 的回复 Cc 了全部列表，公开口径完整。
4. **A 方案的最终措辞未定**：本报告只做风险审读；§3.4 的三项设计口径（connector 节点落点 / 是否 reinit / role-switch 主体）需 upstream-m lane 的设计结论才能写死在回信里。
5. **未上机核**：本报告未接触设备；「两口双向切换测不测得出」由 physical-exec lane 的 `reports/dwc3-v18-hwtest-plan-20261216.md` 覆盖（本报告只在 §1.2 4) 引用 cover 自陈）。
6. **本报告未改任何其它文件、未发信、未动 CALENDAR**（ping-04 取消动作留给父会话）。

---

## 6. 2026-12-18 追加：Thinh 对我方 v18 本地回复的回信

- 原信：`out/mail-r-thinh-dwc3-v18-20261216/thinh-20261218.eml`，
  Date `Fri, 18 Dec 2026 00:22:31 +0000`，MID `<ayR69kwk7o5kTlHi@vbox>`，
  In-Reply-To `<179741651757.1960954.16349034616052317199@mail.ustc.edu.cn>`（我方 12-16 回信）。
- 要点：① “I can't review commits in your local tree. Post v18 to the list, Cc the appropriate
  maintainers for the new driver and binding, and make sure it's tested in both host and device
  roles.” ② “Also, please review your replies yourself. Responding to review with agent output
  wastes reviewers' time.”
- 我方处置：**未发单独回信**；正式 v18 备料落 `patches/upstream/dwc3-v18-20261216/`
  （短 cover + 3 枚 patch；host role 实测前 leave `@@HOST_ROLE_TEST@@` 占位）。
- 自检升级：`scripts/mail-style-audit.py` 新增 **M8**（本地 commit hash / 带时间戳的机器日志行
  → RED）；`upstream-kernel-style/SKILL.md` §8 加 M8 与回信落点硬线；
  `versions/style-calibration.tsv` 已登记本信。
