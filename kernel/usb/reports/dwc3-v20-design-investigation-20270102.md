# dwc3 v19/v20 专项调查：反馈闭图、下一版 binding 形状与可执行路线（2027-01-02）

> **只读调查与设计决策报告**：本轮未修改已发 v19 或本地 S1 补丁、未发送邮件、未操作真机、未构建或部署内核、未提交上游、未改动其他 lane 脏文件。文内所有构建/上机读数均引自既有落盘证据；未实测项均以「未解 / 未证实 / 未上机 / 未部署」标注。

## 0. 核心结论（数字先行）

1. **本地 v20 草稿数 = 0**。仓内与 `/tmp/` 均无任何 `dwc3-v20*` 目录、补丁或草稿（仅两篇报告正文提及“不推 v20”或“下一版 v20”）；当前实际存件只有已发并已请求暂缓合入的 [v19 四件](../../dwc3/usb/drafts/dwc3-v19-20261229/) 和未外发的 [本地 S1 四枚增量](../../dwc3/usb/drafts/dwc3-v19-sashiko-20261229/)（实测检索命令见 §4.1）。
2. **v19 1/3 相关反馈与历史记录共 15 项**（Rob v18 5 项 + 回复承诺 `mux-states` 漂移 1 项 + Sashiko v19 1/3 3 项 + Krzysztof 历史 6 项）：
   - devicetree patchwork [15132018](https://patchwork.kernel.org/project/devicetree/patch/20261229032908.1239380-2-xiaqinghuan@mail.ustc.edu.cn/) 状态为 `changes-requested`（linux-usb [15132013](https://patchwork.kernel.org/project/linux-usb/patch/20261229032908.1239380-2-xiaqinghuan@mail.ustc.edu.cn/) 仍 `new`）；Krzysztof 6 条历史评论全部为流程/补丁组织口径，0 条直接评审 mux 绑定语义，但他的“未回应/未闭合反馈就重投”与 DT 实质阻塞（Rob v18 #1 + Sashiko v19 1/3 三条）指向同一堵点。
   - 本地 S1 `0001` 仅彻底闭合 **1 项**（Sashiko L1 端口集合与 `reg` 约束），部分处理 **2 项**（删顶层 `description` 驱动 prose、注明供电归 provider）；**仍遗留 4 项未闭合 + 1 项新发现回归**：① 泛用 `compatible = "usb-hs-mux"` 未论证为什么走通用消费端模型（且 v18 回信误写“node binds the driver”）；② `usb-drd.yaml` 的 `usb-role-switch` 仍缺 `type: boolean` 且 `usb-hs-mux.yaml` 对该属性的说明仍含查找 prose；③ 12-29 回信承诺 `mux-states` 而 v19 实用 `mux-controls` + port `reg` 的漂移未向 Rob 说明；④ Sashiko 1/3 三条在邮件列表 0 回复；⑤ **新回归**：S1 `0001`–`0004` 四枚补丁将 `"AI assistance: ..."` 写进 commit message 正文，直接触犯 krzk v10 规则。
3. **v20 binding 形状推荐**：**主推路线 C（遵循上游 6 个通用 `mux-controls` 消费端先例：`video-mux` / `i2c-mux` / `spi-mux` / `mdio-mux-multiplexer` / `io-channel-mux` / `gpio-line-mux`）+ 1 行前置修补 `usb-drd.yaml` 补 `type: boolean` + 预设路线 A（`gpio-sbu-mux` 具体器件型号）切换门**。
   - **否决路线 B**：B1（退回 `snps,dwc3`）已被 Thinh v17 明确拒绝；B2（`mux-states` 挂 `usb-c-connector`）同时违背 Rob v18 “HC 与 connector 形状不变、在中间插入 mux”与 Thinh v17 “独立节点+独立驱动”。
   - **暂不直接走路线 A**：`gpio-sbu-mux.yaml` 要求真实器件 `<vendor>,<part>` 与 `select-gpios`/`vcc-supply`，但本板（Y700 Gen4 / SM8750）尚无原理图/BOM/拆机丝印证实具体开关 IC 型号与可控供电（`HW-06` 未证实），禁止编造兼容串或供电属性；若后续拆机/资料证实 IC 型号，或 DT 维护者明确拒绝 USB 采用 `video-mux` 式通用节点，再切换路线 A。
4. **v20 与 S1/H2 必须拆层推进，且当前不可发 v20**：
   - **Tier 1（可独立合入的 v20 范围）**：`usb-drd.yaml` 1 行 `type: boolean` + `usb-hs-mux.yaml`（路线 C）+ `drivers/usb/roles/class.c` 端口查找与组注册（S1 0002/0003 整理）+ `drivers/usb/roles/usb-hs-mux.c` 单活口互斥驱动（S1 0004 压平，重叠请求 `-EBUSY`，不自动交接）。**不以 H2-C1/UFS/在线自动交接为前置**，但受 **4 道 Tier-1 门**阻挡（绑定改写、S1 压平去回归、v20 候选真机双口双角色+`-EBUSY` 实测、列表纪律），且须诚实声明快速连续换口仍受 DWC3 异步 `NONE` 拆除限制。
   - **Tier 2（独立后继系列：H2 控制器同步静默与双口在线交接）**：`prepare → held → commit/abort` 与硬件隔离均**未解 / 未证实**；H2-C1 fenced 回生产（`t-20261229-02f2ae`）**未解**，A4.C UFS2 健康配对 **0 对**（C0 合格 1/4，C1 0），A4.F 与 `timeout1` **未上机**，QRTR 实验补丁**未上游化/未部署**，devfreq/QoS 锁序**未解**。

---

## 1. v19 1/3 未闭合反馈完整闭图

### 1.1 逐条闭图总表（15 项）

| # | 来源与编号 | 精确锚点（UTC / MID / patchwork / 文件:行号） | 原话要点 | v19 1/3 现状 | 本地 S1 覆盖度 | 剩余缺口与 v20 闭合动作 |
|---|---|---|---|---|---|---|
| 1 | **Rob v18 #1** 硬件身份与供电 | 2026-12-28 16:09:00Z；MID `<20261228160900.GA437253-robh@kernel.org>`；DT patch `15128001` cmt `27505974`；usb patch `15127998` cmt `27505978`；[robh.eml:62-63](../../dwc3/usb/drafts/dwc3-v18-review-robh-20261228/robh.eml#L62-L63) | `What h/w is there that's a mux and not part of some other device or doesn't have power supplies? Please point to specific h/w.` | **未闭合**：保留单一 `compatible: const: usb-hs-mux`，无供电说明；且我方回复 [reply.txt:12-13](../../dwc3/usb/drafts/dwc3-v18-review-robh-20261228/reply.txt#L12-L13) 误写 `(node binds the mux + connector role-switch driver, no supply control)`，直踩 `writing-bindings.rst:28-30` 红线 | **仅部分文案**：[S1 0001:30-32](../../dwc3/usb/drafts/dwc3-v19-sashiko-20261229/0001-dt-bindings-usb-constrain-USB-HS-mux-port-numbers-an.patch#L30-L32) 改写顶层描述为“板级连线、硬件与供电归 mux controller”，仍保留裸 `usb-hs-mux`，未给出先例论证 | v20 按路线 C 明确对标 `video-mux`/`i2c-mux`/`spi-mux` 通用 `mux-controls` 消费端模型与 `gpio-mux` 的 `mux-supply`，彻底删除“为绑定驱动建节点”措辞；或先拆机证实 IC 型号后改路线 A |
| 2 | **Rob v18 #2** `usb-controller` → graph port | 同上；[robh.eml:117-119](../../dwc3/usb/drafts/dwc3-v18-review-robh-20261228/robh.eml#L117-L119) | `This should be a port instead. If there's no mux, you would have a graph connection from the HC to the connector... you insert a mux in the middle.` | **结构闭合**：[v19-0001:63-80,115-120](../../dwc3/usb/drafts/dwc3-v19-20261229/v19-0001-dt-bindings-usb-add-USB-HS-connector-mux.patch#L63-L80) 删 `usb-controller`，以 `port@2` 接控制器 HS endpoint | **进一步收紧**：[S1 0001:70-76](../../dwc3/usb/drafts/dwc3-v19-sashiko-20261229/0001-dt-bindings-usb-constrain-USB-HS-mux-port-numbers-an.patch#L70-L76) 明确 `port@2` 与 `reg: const: 2` | 保持；v20 延续 `port@0/1/2` 图中间节点形态 |
| 3 | **Rob v18 #3** 禁造 `mux-state`、endpoint 只留链接 | 同上；[robh.eml:144-146](../../dwc3/usb/drafts/dwc3-v18-review-robh-20261228/robh.eml#L144-L146) | `Don't define a new property similar to existing one (mux-states). And it is strongly preferred to not put properties in endpoint nodes (other than properties of the link).` | **形式闭合**：删 endpoint `mux-state` 与 `usb-role-switch`，endpoint 仅保留 `remote-endpoint`；port `reg` 兼作 mux state（见 #6 漂移项） | **进一步收紧**：[S1 0001:50-76](../../dwc3/usb/drafts/dwc3-v19-sashiko-20261229/0001-dt-bindings-usb-constrain-USB-HS-mux-port-numbers-an.patch#L50-L76) 锁定各 port `reg` 常量 | 保持 endpoint 仅留链接；并结合 #6 说明为何用 `mux-controls` + port `reg` 而非 `mux-states` |
| 4 | **Rob v18 #4** `usb-role-switch` 已有类型 | 同上；[robh.eml:154](../../dwc3/usb/drafts/dwc3-v18-review-robh-20261228/robh.eml#L154) | `Already has a type.`（针对 v18 局部 `$ref: .../flag`） | **已删局部 flag 定义**：[v19-0001:56-61](../../dwc3/usb/drafts/dwc3-v19-20261229/v19-0001-dt-bindings-usb-add-USB-HS-connector-mux.patch#L56-L61) 移至 mux 节点并引用 `usb-drd.yaml#/properties/usb-role-switch`，但引出 Sashiko L2（见 #8）且保留查找 prose | **未改动**：S1 0001 未碰该属性 | 见 #8：前置 1 行修补 `usb-drd.yaml` 加 `type: boolean`，本文件继续引用不重复定义类型，并重写属性 `description` 去驱动/查找语境 |
| 5 | **Rob v18 #5** `port@0`/`port@1` schema 重复 | 同上；[robh.eml:178](../../dwc3/usb/drafts/dwc3-v18-review-robh-20261228/robh.eml#L178) | `You've duplicated everything from 'port@0'.` | **过度泛化**：[v19-0001:70-74](../../dwc3/usb/drafts/dwc3-v19-20261229/v19-0001-dt-bindings-usb-add-USB-HS-connector-mux.patch#L70-L74) 改成 `patternProperties: '^port@[0-9a-f]+$'`，导致放行 `port@3`（引出 Sashiko L1） | **已闭合**：[S1 0001:44-76](../../dwc3/usb/drafts/dwc3-v19-sashiko-20261229/0001-dt-bindings-usb-constrain-USB-HS-mux-port-numbers-an.patch#L44-L76) 用精简显式 `port@0/1/2`（各仅 `$ref` + 1 行描述 + `reg: const` + `required: [endpoint]`）取代 v18 的大段重复，符合 `usb-connector.yaml` / `snps,dwc3-common.yaml` 惯例 | 保持精简显式 `port@0/1/2` + `ports.additionalProperties: false`（必要原因见 §2.4） |
| 6 | **回复承诺 vs v19 实用漂移** | 回复 2026-12-29 00:14:34Z；MID `<179850327448.277783.9274545052695610851@mail.ustc.edu.cn>`；DT `15128001` cmt `27506615`；usb `15127998` cmt `27506614`；[reply.txt:27-28](../../dwc3/usb/drafts/dwc3-v18-review-robh-20261228/reply.txt#L27-L28) vs [v19-0000:32-34](../../dwc3/usb/drafts/dwc3-v19-20261229/v19-0000-cover-letter.patch#L32-L34)、[SCHEMA-CONTRACT.md:30-36](../../dwc3/usb/drafts/dwc3-v19-20261229/SCHEMA-CONTRACT.md#L30-L36) | 回信承诺：`mux-state is dropped in favour of the existing mux-states from mux/mux-consumer.yaml`；约 3 小时后 v19 实发未用 `mux-states`，改用 `mux-controls` + port `reg`（仅在 cover changelog 提及 `video-mux`） | **事实漂移未回线程说明**：虽然按 `mux-consumer.yaml:35-38` 多态切换本就该用 `mux-controls` 而非单态 `mux-states`，但 3 小时后不待 Rob 回信即换方案，且未在原线程更正 | **未处理** | 在 v20 cover changelog 简短显式说明：依 `mux-consumer.yaml`（多态选择用 `mux-controls`，固定单态才用 `mux-states`）与 `video-mux.yaml` 先例，以 `mux-controls` + port `reg` 编码状态，更正 v18 回信口误 |
| 7 | **Sashiko v19 1/3 L1**（报告 L2）无界 port 正则 | 2026-12-29 03:42:03Z；MID `<sashiko-outbox-291131@kernel.org>`；DT patch `15132018` cmt `27506833`；usb patch `15132013` cmt `27506830`；[schema-v19.txt](artifacts/dwc3-v19-sashiko-20261229/schema-v19.txt) | `'^port@[0-9a-f]+$'` 放行 `port@3` 及错误 `reg`（实测 `extra port` / `wrong reg` 均 0 诊断通过） | **未闭合**：v19 未更新，且列表 0 回复 | **已闭合（仅本地）**：[S1 0001:44-76](../../dwc3/usb/drafts/dwc3-v19-sashiko-20261229/0001-dt-bindings-usb-constrain-USB-HS-mux-port-numbers-an.patch#L44-L76) 闭合，[schema-s1.txt](artifacts/dwc3-v19-sashiko-20261229/schema-s1.txt) 8/8 通过；但未外发 | 并入 v20 0001，保留负例校验 |
| 8 | **Sashiko v19 1/3 L2**（报告 L3）`usb-role-switch` 未定型 | 同上（cmt `27506833` / `27506830`）；核查上游 `usb-drd.yaml:51-55` 与 `processed-schema.json` | 指出 `usb-drd.yaml#/properties/usb-role-switch` 只有 `description` 缺 `type: boolean`；建议在 `usb-drd.yaml` 或本地补 `type: boolean` | **未回复**：实测在全量 `dt-schema 2026.9` 下，`processed-schema.json` 的 `generated-types` 从 `mediatek,musb.yaml` 等提取出 `flag`，因此 `<42>`/`"arg"` 确实报错；但 `usb-drd.yaml:51-55` **确实漏了 `type: boolean`**（同文件 L38/43/49 均有） | **未改动**：S1 仅在报告记录实测差异，未改 `usb-drd.yaml`，也未回列表 | v20 前置 1 行补丁给 `Documentation/devicetree/bindings/usb/usb-drd.yaml` 加 `type: boolean`（同时满足 Rob #4 不在 `usb-hs-mux.yaml` 重复定型 + Sashiko L2 独立校验严谨） |
| 9 | **Sashiko v19 1/3 L3**（报告 L4）泛用 `usb-hs-mux` 硬件身份、供电与驱动 prose | 同上（cmt `27506833` / `27506830`），明引 Rob v18 `[1]`、`gpio-sbu-mux.yaml` 与 `writing-bindings.rst` | ① 泛用 `usb-hs-mux` 缺具体 IC compatible、供电属性或供电归属说明；② `description` 含 Linux 驱动行为（`"The driver exposes..."`） | **未闭合**：v19 两处问题都在，列表 0 回复 | **仅闭合一半**：S1 0001 删了顶层 `"The driver exposes..."` 并加供电归 provider 说明；**但未解决泛用 compatible 论证，且漏删 `usb-role-switch` 描述中的 `"A connector finds its own role switch..."`**（[v19-0001:58-61](../../dwc3/usb/drafts/dwc3-v19-20261229/v19-0001-dt-bindings-usb-add-USB-HS-connector-mux.patch#L58-L61)） | v20 清零全部 OS/驱动/查找 prose，并在 schema + cover 给出路线 C（或切路线 A）的完整硬件与供电归属论证 |
| 10 | **krzk v1 2/3** 系列内补丁顺序 | 2026-10-14 11:13:12Z；MID `<20261014-mutant-bustard-of-dew-637afe@quoll>`；DT patch `14884781` cmt `27282012` | `No, you just added it!`（1/3 新加 `usb-psy-name` 却在 2/3 搬动显示删除） | 历史问题，v19 不涉 | 无关 | 保持系列内无自相矛盾搬家 |
| 11 | **krzk RFC v3 1/2** 线程混杂 drop | 2026-10-23 07:49:43Z；MID `<20261023-conscious-newt-of-experience-2dddf2@quoll>`；usb patch `14899879` cmt `27304460` | RFC 挂在 v2 Sashiko 线程下，从 DT patchwork drop | v19 已用新线程 | — | v20 继续使用独立新线程 + `Link:` 指向前版 |
| 12 | **krzk v5 重发 1/2** 组织/工具 | 2026-11-02 08:07:28Z；MID `<20261102-armored-arcane-serval-43faf4@quoll>`；DT patch `14931316` cmt `27326484` | 重发说明不进 git log、`misthreaded - missing rest of patchset`、要求读 submitting-patches 并用 b4 | v19 已用 `git format-patch` 完整成套投递 | — | v20 保持完整成套、无 resend/过程噪声进 commit msg |
| 13 | **krzk v4 1/3** 未答 Sashiko drop | 2026-11-02 08:13:26Z；MID `<20261102-screeching-utopian-avocet-492500@quoll>`；usb patch `14915401` cmt `27326499` | `Unanswered Sashiko comments plus some confusion with duplicated posting of v5 without the rest, dropping.` | **同类复发**：v19 1/3 的 Sashiko 3 Low 自 12-29 起未回复、未修订 | S1 仅停在本地 | v20 cover 逐条给出 Sashiko 1/3/2/3/3/3 的闭环结果，不再留未答机器人评论 |
| 14 | **krzk v10 1/3** AI 披露位置、高频重投、不回应反馈 | 2026-11-21 09:11:00Z；MID `<20261121-icy-bright-partridge-afe8de@quoll>`；usb `15007992` cmt `27394282`；DT `15007991` cmt `27394284` | `This does not go to commit msg, but changelog.` + 挂旧线程 + `Feedback was waiting for three days and then you send the same. That's just wasting our time.` | 披露移至 `---` 下与新线程已改对；**但 v19 在答 Rob 仅 ~3h15m 后即发且未闭环 Rob #1 / Sashiko 1/3** | **⚠ 发现 S1 新回归**：[S1 0001:12](../../dwc3/usb/drafts/dwc3-v19-sashiko-20261229/0001-dt-bindings-usb-constrain-USB-HS-mux-port-numbers-an.patch#L12)、[0002:12](../../dwc3/usb/drafts/dwc3-v19-sashiko-20261229/0002-usb-roles-preserve-graph-order-when-looking-up-port-.patch#L12)、[0003:13](../../dwc3/usb/drafts/dwc3-v19-sashiko-20261229/0003-usb-roles-defer-lookup-of-a-group-until-registration.patch#L13)、[0004:20](../../dwc3/usb/drafts/dwc3-v19-sashiko-20261229/0004-usb-roles-separate-HS-mux-ownership-from-the-selecte.patch#L20) 四枚均把 `"AI assistance: ..."` 放进了 commit message 正文！ | 压平生成 v20 时**必须**把 AI 披露移回各补丁 `---` 下方与 cover tearline 下；遵守 ≥1 天频率窗口且所有未答反馈清零后再投 |
| 15 | **krzk v19 1/3** 最新回信 | 2027-01-02 08:43:35Z；MID `<20270102-striped-denim-beetle-f3bbe9@quoll>`；usb patch `15132013` cmt `27513373`；DT patch `15132018` 状态 `changes-requested` | 仅引 commit msg 前三行 + `Same feedback as last time.` | 触发 DT patchwork 标 `changes-requested`；同期（8 分钟后）他对本仓另一 `mdss-common v9 1/3` 正常给 `Reviewed-by`，说明并非全局拒审 | S1 未外发、未回信 | **现在不发空承诺回信**（见 [krzysztof-kozlowski.md](../../upstream/maintainer-style/krzysztof-kozlowski.md) §4）；等 v20 实改并实测完毕后随新线程短事实闭环 |

### 1.2 S1 0001 闭图小结

- **彻底闭合**：仅 1 项（#7 Sashiko L1 端口数量与 `reg` 约束，已过 [schema-s1.txt](artifacts/dwc3-v19-sashiko-20261229/schema-s1.txt) 8/8）。
- **部分缓解、核心未解**：#1（Rob v18 #1）与 #9（Sashiko L3）——去掉了顶层 `description` 的 `"The driver exposes..."`，但 `compatible = "usb-hs-mux"` 未完成模型论证，且漏删 `usb-role-switch` 下的查找 prose。
- **完全未触及**：#6（`mux-states` vs port `reg` 漂移说明）、#8（`usb-drd.yaml` 漏 `type: boolean`）、#13/#15（列表侧未闭合反馈）。
- **新增回归（必须先修）**：#14——S1 四枚补丁把 `"AI assistance: ..."` 放进了 commit message 正文，若直接压入 v20 会再次踩中 krzk v10 红线。

---

## 2. 下一版（v20）binding 形状决策

### 2.1 本板硬件事实与诚实边界（不可越线）

| 维度 | 已证实事实（带出处） | 未证实 / 严禁虚构的边界 |
|---|---|---|
| **控制线与映射** | Y700 Gen4（TB322FC / SM8750）：TLMM GPIO 29（`<&tlmm 29 GPIO_ACTIVE_HIGH>`；原厂 DT [stock-elden.dts:3040-3046](../../dts/reference/stock-elden.dts#L3040-L3046) `&ucsi { gpios = <&tlmm>, <0x1d 0x00>; }`）切换共享 HS D+/D−：`0`（low）= 长边 `connector@0`（`port0`），`1`（high）= 短边 `connector@1`（`port1`）。已于 [v19 窗口](dwc3-v19-hwtest-result-20261229.md) 在 device 与 host 两角色实测翻转 | **开关 IC 具体型号未证实**（无原理图、BOM 或主板丝印照片；不能猜测并写入 `onnn,fsusb42` / `ti,ts3usb221` / `pericom,pi3usb102` 等兼容串） |
| **物理拓扑位置** | 两口均为双角色 `usb-c-connector`（归 `&pmic_glink` UCSI）；共享同一 DWC3 控制器（`&usb` / `a600000.usb`）的 M31 eUSB2 PHY + I2C5 上的 NXP eUSB2 repeater `@4f`（原厂 DT [stock-elden.dts:3024-3036](../../dts/reference/stock-elden.dts#L3024-L3036) 含 `qcom,param-override-seq-c1/c2`）；长边另有独立 SS 路径（`&usb_dp_qmpphy`）；两口 SBU 各接 FSA4480（`@43`/`@42`） | **2:1 开关位于 eUSB2 段还是 USB2 D+/D− 段未证实**；**长边未被选通时其独立 SS 路径是否硬件隔离未证实** |
| **供电与隔离特性** | 原厂 DT 与参考板 DTS（[upstream-pengyuluo/sm8750-lenovo-elden.dts:980-1060](../../dts/reference/upstream-pengyuluo/sm8750-lenovo-elden.dts#L980-L1060)、[board-dts-v19-snippet.dts](../../dwc3/usb/drafts/dwc3-v19-20261229/dts-work/board-dts-v19-snippet.dts)）均无针对该 2:1 开关的独立 regulator 或 enable GPIO | **是否存在独立可控供电轨、OE（输出使能）/高阻断开态、BBM（先断后通）时序、掉电漏电与双路 VBUS 防反灌均未证实**（`HW-06` `t-20261230-432193`） |

### 2.2 上游两类既有先例对照（取自 `/tmp/dwc3-v19-base/` 主线树）

1. **家族 1：通用 `mux-controls` 总线/图多路复用器消费端（6 个主线绑定）**
   - `Documentation/devicetree/bindings/media/video-mux.yaml`：`compatible: const: video-mux`，`mux-controls`（`maxItems: 1`），OF graph `ports`（`port@0..N-1` 的 `reg` 即 mux state，最后一口为共用侧），**不含 `vcc-supply`**（供电在 `mux-controller` 侧，如 `mux/gpio-mux.yaml:26-28` 的 `mux-supply`）。
   - 同族还有：`i2c/i2c-mux-gpmux.yaml`（`const: i2c-mux`）、`spi/spi-mux.yaml`（`const: spi-mux`）、`net/mdio-mux-multiplexer.yaml`（`const: mdio-mux-multiplexer`）、`iio/multiplexer/io-channel-mux.yaml`（`const: io-channel-mux`）、`gpio/gpio-line-mux.yaml`（`const: gpio-line-mux`）。
   - `Documentation/devicetree/bindings/mux/mux-consumer.yaml:33-38` 明文规定：需要切换**多个状态**的消费端用 `mux-controls`，只固定置**单一状态**的消费端才用 `mux-states`。
2. **家族 2：具体器件直控 GPIO/I2C 的 USB 开关（`gpio-sbu-mux.yaml` 模型）**
   - `Documentation/devicetree/bindings/usb/gpio-sbu-mux.yaml`：`compatible` 要求具体芯片 `<vendor>,<part>` + 回退 `gpio-sbu-mux`（如 `pericom,pi3usb102`, `onnn,fsusb42`），节点自身直接持有 `select-gpios`、可选 `enable-gpios`、可选 `vcc-supply`，不再另挂 `gpio-mux` 节点。
3. **关键教训（`Documentation/devicetree/bindings/writing-bindings.rst:21-66`）**
   - L21–22：`DON'T refer to Linux or "device driver" in bindings.`
   - L28–30：`DON'T create nodes just for the sake of instantiating drivers.` —— **我们 v18 回信 [reply.txt:12-13](../../dwc3/usb/drafts/dwc3-v18-review-robh-20261228/reply.txt#L12-L13) 写下 `(node binds the mux + connector role-switch driver, no supply control)` 正是踩了这条硬线**，把原本属于家族 1（`video-mux` 式总线拓扑节点）的节点表述成了“为了实例化 Linux 驱动而造的壳”。

### 2.3 三条候选路线对比

| 维度 | 路线 A：独立硬件开关 IC 节点（`gpio-sbu-mux.yaml` 单节点模型） | 路线 B：去独立中间节点（B1 回 `snps,dwc3` / B2 挂 `usb-c-connector`） | 路线 C（主推）：通用 OF-graph `mux-controls` 消费端（`video-mux.yaml` 模型）+ 路线 A 切换门 |
|---|---|---|---|
| **DT 节点形态** | 单个开关节点插在 OF graph 中间（`port@0/1/2`），直接带 `select-gpios`、可选 `enable-gpios`、`vcc-supply`、`usb-role-switch`，**取消**单独 `gpio-mux` 节点 | B1：`snps,dwc3` 加 `mux-controls` 与双 endpoint（即 v9–v17）；B2：`usb-c-connector` 挂 `mux-states`，两口直连控制器 | 两节点分工：`mux-controller`（如 `gpio-mux` / `reg-mux`，持有 `mux-gpios` 与可选 `mux-supply`）+ `usb-hs-mux` 图节点（持有 `mux-controls`、`usb-role-switch`、`ports` `port@0/1/2`） |
| **`compatible`** | `items: [enum: [<vendor>,<part>], const: gpio-usb-hs-mux]` | 无新 compatible | `const: usb-hs-mux`（与 `video-mux` / `i2c-mux` / `spi-mux` / `gpio-line-mux` 同构） |
| **契合 Thinh v17** | ✅ 独立节点 + 独立驱动，dwc3 零改动 | ❌ **B1 已被 Thinh v17 硬 NACK**（`<ayHJ_BFwMt5vPJWV@vbox>` #1/#2）；❌ **B2** 迫使控制器或 typec/roles 核心在无设备节点下仲裁两口，违背独立驱动要求 | ✅ 独立节点 + 独立驱动，dwc3 零改动 |
| **契合 Rob v18** | ✅ 最直接回应“具体什么硬件、供电在哪”，与 `gpio-sbu-mux` 一致 | ❌ **B2 违背 Rob v18 #2**（“HC 与 connector 不应改变，在中间插 mux”）；且需改 `usb-connector.yaml`（Rob 维护） | ⚠ #2–#5 全契合（图中间节点、endpoint 仅链接、`mux-controls`+port `reg`、无重复）；#1 需以 `video-mux` + `gpio-mux`/`mux-supply` 正面论证，仍有被 Rob/krzk 要求换路线 A 的评审风险 |
| **本板硬件诚实度** | ❌ **当前卡死**：无 Y700 Gen4 开关 IC 型号证据，不能凭空填 `<vendor>,<part>`；若仅用其他假想芯片写 example，则本板无合法消费者（踩 krzk “Where is any user of that?”） | ✅ 不虚构 IC，但方案本身已死 | ✅ **完全诚实**：不虚构 IC 型号、不虚构 `vcc-supply` 或 `enable-gpios`，如实反映已证实的 GPIO29 + `gpio-mux` 控制面 |
| **通用性 / 生态** | 仅限 GPIO 直控开关；不支持 MMIO `reg-mux` / I2C `adi,adg792a` 等 mux provider | — | ✅ 复用整个 `drivers/mux/`（GPIO/MMIO/I2C），与 v19/S1 驱动改动最小 |
| **结论** | **条件备选 / 切换门**：仅当拆机/BOM 证实具体 IC 型号，或 DT 维护者明确拒绝路线 C 时切换 | **否决（死路）** | **推荐作为 v20 主线方案**（前提：重写 schema 与 cover 彻底去驱动 prose，并附 `usb-drd.yaml` 1 行前置修补） |

### 2.4 推荐 Schema 要点（路线 C：1 行前置 + 修订版 `usb-hs-mux.yaml`）

1. **前置补丁（1 行，`Documentation/devicetree/bindings/usb/usb-drd.yaml`）**：
   - 在 `usb-drd.yaml:51-55` 的 `usb-role-switch:` 下补 `type: boolean`（与同文件 L38/L43/L49 的 `hnp-disable`/`srp-disable`/`adp-disable` 及 `usb-switch.yaml` 保持一致）。
   - 效果：同时闭环 Rob v18 #4（`usb-hs-mux.yaml` 不重新声明 `$ref: .../flag`）与 Sashiko v19 L2（即使裁剪 schema 单独校验 `usb-drd.yaml` + `usb-hs-mux.yaml` 也能强制拦截整数/字符串）。
2. **`usb-hs-mux.yaml` 核心约束清单**：
   - `compatible`：`const: usb-hs-mux`。
   - 顶层 `description`：纯硬件拓扑语言，零 Linux/driver 词。明确说明：① 位于 USB 控制器与两个 USB 连接器的 OF graph 链路中间，复用一对 High-Speed D+/D− 差分线；② 控制脚位、总线接口及任何可控供电由 `mux-controls` 指向的 mux controller（如 `gpio-mux` 及其可选 `mux-supply`）描述，遵循 `video-mux` / `i2c-mux` / `spi-mux` 的分工。
   - `mux-controls`：`$ref: /schemas/mux/mux-consumer.yaml#/properties/mux-controls`，`maxItems: 1`；说明 mux state `N`（0 或 1）将 `port@2`（控制器）接通到 `port@N`（连接器）。
   - `usb-role-switch`：`$ref: /schemas/usb/usb-drd.yaml#/properties/usb-role-switch`；删除 v19 中 `"A connector finds its own role switch through the graph link..."` 这类软件查找句，改为硬件语义（如 `"Indicates that the multiplexer participates in USB data-role assignment for the connected ports."`，或直接复用 `usb-drd.yaml` 默认描述）。
   - `ports`：
     - `$ref: /schemas/graph.yaml#/properties/ports`
     - **必须写 `additionalProperties: false` 并显式放行 `'#address-cells': true` 与 `'#size-cells': true`**（**不能**误改 `unevaluatedProperties: false`：因 `dtschema/schemas/graph.yaml:110` 含 `patternProperties: '^port@[0-9a-f]+$'`，若仅用 `unevaluatedProperties: false`，`port@3` 仍会被 `graph.yaml` 匹配并放行）。
     - 显式声明 `port@0`、`port@1`、`port@2`，各含简短硬件 `description`、`properties: { reg: { const: 0|1|2 } }`、`required: [endpoint]`，且 `ports.required: [port@0, port@1, port@2]`；可选进一步对每 port 限制单 `endpoint`（拒绝 `endpoint@1`）。
   - **供电与名称边界**：不在 `usb-hs-mux.yaml` 凭空加 `vcc-supply`/`enable-gpios`；example 中的节点名保持类属 `usb-hs-mux` / `mux-controller`，不声称具体 IC 型号。

```yaml
# 路线 C 目标骨架（仅设计草案，未写入内核树，未跑 dt_binding_check）
description:
  A High-Speed (D+/D-) data-line multiplexer routing one USB controller to one
  of two USB connectors.  It sits in the middle of the OF graph link between
  the controller and the connectors so both keep their normal graph shape.
  The switch control interface and any controllable power supply belong to the
  referenced mux controller (for example, gpio-mux and its optional mux-supply).

properties:
  compatible:
    const: usb-hs-mux

  mux-controls:
    $ref: /schemas/mux/mux-consumer.yaml#/properties/mux-controls
    maxItems: 1
    description:
      Phandle to the multiplexer controller.  Mux state N (0 or 1) connects
      port@2 to the connector wired to port@N.

  usb-role-switch:
    $ref: /schemas/usb/usb-drd.yaml#/properties/usb-role-switch

  ports:
    $ref: /schemas/graph.yaml#/properties/ports
    additionalProperties: false

    properties:
      '#address-cells': true
      '#size-cells': true

      port@0:
        $ref: /schemas/graph.yaml#/properties/port
        description: High-Speed D+/D- lines to the connector selected by mux state 0.
        properties:
          reg:
            const: 0
        required:
          - endpoint

      port@1:
        $ref: /schemas/graph.yaml#/properties/port
        description: High-Speed D+/D- lines to the connector selected by mux state 1.
        properties:
          reg:
            const: 1
        required:
          - endpoint

      port@2:
        $ref: /schemas/graph.yaml#/properties/port
        description: Shared High-Speed D+/D- lines to the USB controller.
        properties:
          reg:
            const: 2
        required:
          - endpoint

    required:
      - port@0
      - port@1
      - port@2
```

### 2.5 未来随 v20 向 Rob / krzk 附带的简短事实（仅草拟要点，**当前不发送**）

> 按 [krzysztof-kozlowski.md](../../upstream/maintainer-style/krzysztof-kozlowski.md) 约束：≤10 行、纯事实锚点、无本地 commit sha/日志、AI 披露仅放 cover/patch `---` 之下，且仅在 v20 实改并实测完成后随新线程附入 cover changelog。

- **Hardware**：Lenovo Legion Y700 Gen 4 (SM8750) shares one DWC3 HS D+/D− pair across two Type-C connectors via a board-level 2:1 analog switch controlled by TLMM GPIO 29; no schematic/IC part number is available and the stock DT exposes no switch regulator or OE pin (long edge also has an independent SS path).
- **Binding model**：Modeled after existing generic `mux-controls` consumers (`media/video-mux.yaml`, `i2c/i2c-mux-gpmux.yaml`, `spi/spi-mux.yaml`): `gpio-mux` describes the control pin and any `mux-supply`, while `usb-hs-mux` sits in the OF graph between controller (`port@2`) and connectors (`port@0`/`port@1`).
- **Closed items**：(1) Explain why `mux-controls` + port `reg` (per `mux-consumer.yaml` for multi-state selection) replaces the v18 reply's mention of `mux-states`; (2) Explicit `port@0..2` + `reg` const (Sashiko L1); (3) Add `type: boolean` in `usb-drd.yaml` without redefining type in `usb-hs-mux.yaml` (Rob + Sashiko L2); (4) Remove all driver/lookup prose (Sashiko L3).
- **Pivot readiness**（1 句）：If USB bindings require a part-specific compatible (as in `gpio-sbu-mux.yaml`) rather than a `video-mux`-style generic consumer, we will hold the binding until the switch IC part number can be identified from hardware.

---

## 3. v20 与 S1 / H2 的边界拆分与可执行路径

### 3.1 当前四条线的真实状态（只读核对）

| 线 | 路径 / 任务板卡号 | 现状（按仓库状态词） | 对 v20 的真实影响 |
|---|---|---|---|
| **已发 v19** | [dwc3-v19-20261229/](../../dwc3/usb/drafts/dwc3-v19-20261229/) | 4/4 已发；2027-01-01 已在 cover 请求暂缓合入（MID `<179879612125.2089501.12681367444182852555@mail.ustc.edu.cn>`）；1/3 在 DT patchwork 15132018 为 `changes-requested` | 冻结不改；作为历史基线 |
| **本地 S1** | [dwc3-v19-sashiko-20261229/](../../dwc3/usb/drafts/dwc3-v19-sashiko-20261229/) · [报告](dwc3-v19-sashiko-20261229.md) | **未发、未部署**；源码桩 55/55+10/10、DT 8/8、W=1、QEMU 4/4、1 次长边单口 RAM boot；短边/host/同角色换口/双伙伴 `-EBUSY`/故障注入均**未上机**；且 4 枚 commit msg 含 AI 披露回归 | 可作为 v20 Tier-1 起点，但必须修补 0001 + 清 commit msg 披露 + 压平 + 补齐真机实测 |
| **H2 控制器静默** | [H2 调研](dwc3-v19-h2-handover-research-20261229.md) · [DD 模型(12-30)](../../reliability-next/usb-recovery/reports/dwc3-v19-h2-dd-model-20261230.md) · [USB 恢复索引](../../reliability-next/usb-recovery/README.md) | **未解 / 未证实**：离线 `prepare→held→commit` 原型与 DD 模型 58/58 仅宿主验证；实机 H2-C1 fenced 回生产（HW-03 `t-20261229-02f2ae`）**未解**；A4.C UFS2 健康配对（`t-20270101-393d8e`）**0 对**（C0 全项 1/4，C1 0）；B18 实读生产根仅 EUI/NAA 0 停 B17（`t-20270101-906553`）；A4.F（`t-20261231-11a02e` / 人工门 `t-20270101-ad4e83`）、`timeout1`（HW-04 `t-20261230-0d708a`）、HW-01（`t-20261230-3c2850`）、HW-02（`t-20261230-835364`）、HW-05（`t-20261230-c65589`）、HW-06（`t-20261230-432193`）、HW-07（`t-20261230-25616d`）、K.HW（`t-20270102-5e941e`）均**未上机 / 未证实** | **不该绑死 v20 的 DT 绑定与单活口驱动**；但决定 v20 绝不能承诺双口在线自动交接 |
| **C1 实验前置（无关锁告警）** | [lockdep 复核](dwc3-v19-h2-c1-lockdep-followup-20270101.md) | QRTR `0004-qrtr-irqsave-prereq.patch` 仅过 checkpatch 与编译，**未上游化 / 未部署 / 未上机**；devfreq/QoS lockdep 锁序为上游长期问题，**未解** | 仅影响 H2-C1 专用 lockdep 实验，不阻塞 v20 Tier-1 |

### 3.2 拆分判定：v20 要不要等 H2？

**结论：把“可独立合入的 DT/查找/单活口互斥驱动（Tier 1）”与“双口在线交接与控制器同步静默（Tier 2）”彻底拆开；v20 属于 Tier 1，不需要等 H2-C1/UFS/held 全线闭环，但不能跳过“单活口 + 重叠拒收”的完整真机验证，也必须诚实面对快速连续拔插的异步残留风险。**

- **为什么 DT 绑定不能脱离驱动单独先投**：krzk 对本仓有明确判例（`Where is any user of that?` / `I still see no users of this binding`，见 [krzysztof-kozlowski.md §1](../../upstream/maintainer-style/krzysztof-kozlowski.md)），无消费者/驱动的孤立 binding 会直接被打回。因此 v20 至少应成套包含：`usb-drd.yaml`（前置 1 行）+ `usb-hs-mux.yaml` + `drivers/usb/roles/class.c` + `drivers/usb/roles/usb-hs-mux.c`。
- **为什么 Tier 1 驱动（S1 0004 压平版）有两条必须诚实写明的取舍分支**：
  - 既有 [H2 调研 §1–§2](dwc3-v19-h2-handover-research-20261229.md) 已证明：即使 S1 用 `-EBUSY` 拒绝了**重叠**双伙伴请求，若旧口 A 先拔出（`A:NONE`）并在 DWC3 `drd_work` 完成前（旧窗口实测 xHCI 移除最长 `317.657 ms`）新口 B 立刻插入（`B:data`），S1 在 `A:NONE` 瞬间已清空 `owner`，新请求仍可能与旧 worker 合并或抢跑。
  - 因此 v20 发车前须在以下两档间明选一档（**推荐先做 WP1–WP3 离线+真机单活口验证，再按选项 1 评估投递，同步推动 WP4 硬件 IC 辨识**）：
    1. **v20-Option 1（增量单活口 v20，推荐主线）**：以 S1 的 `-EBUSY` 互斥策略发 v20，在 commit message 与驱动注释中**显式写明**：仅支持单活口、不支持双口在线自动交接、快速背靠背切换仍依赖底层 `usb_role_switch` 异步拆除语义（同步 quiesce 留作独立后继系列）。前提是真机完成双口 × 双角色 + 正常拔插换口 + 重叠 `-EBUSY` 实测。
    2. **v20-Option 2（保守等齐再投）**：若不愿承担“快速连续换口异步竞态”或“路线 C 泛用 compatible 被 DT 拒绝”两项上游打回风险，则先维持 v19 hold 静默，等待：① 硬件资料/拆机确认开关 IC 型号（解锁无争议的路线 A），和/或 ② 明确上游对 `usb_role_switch` 同步静默接口的接受意愿后再合流投 v20。

### 3.3 建议的下一步工作包（按先后依赖排序，本轮未实施）

| 顺序 | 工作包 | 负责面 / 前置 | 具体内容与 S1→v20 修订清单 | 放行判据（不满足不进下一包） |
|---|---|---|---|---|
| **WP1** | **硬件身份最小核查（并行、非阻塞但高价值）** | 资料/硬件核查（关联 `HW-06` `t-20261230-432193`） | 检索/核对是否存在可证的 Y700 Gen4 主板拆机图、BOM 或原理图能确认 GPIO29 控制的 2:1 HS 开关 IC 型号及供电/OE。**无证即停，不猜测** | 若证实 IC 型号 → 直接切路线 A（`gpio-sbu-mux` 范式，彻底消除 Rob #1 争议）；若确认无资料 → 锁定路线 C 进入 WP2 |
| **WP2** | **构建干净 v20 补丁栈（不改已发 v19 与现存 S1 原目录）** | 离线内核/DT 树（基于最新 `gregkh/usb` `usb-testing`） | 在新目录 `kernel/dwc3/usb/drafts/dwc3-v20-<YYYYMMDD>/` 生成 4 枚压平补丁：<br>① `dt-bindings: usb: usb-drd: add boolean type to usb-role-switch`（1 行）；<br>② `dt-bindings: usb: add USB HS connector mux`（按 §2.4 路线 C 重写，去全部驱动/查找 prose、显式 `port@0..2` + `reg` const）；<br>③ `usb: roles: look up role switches attached to a graph port`（压平 v19 0002 + S1 0002 + S1 0003；另审视 `usb_role_switch_register_group()` 导出策略是否应改通用 `EXPORT_SYMBOL_GPL` 或私有合并，减少 Heikki 评审摩擦）；<br>④ `usb: roles: add USB High Speed connector multiplexer driver`（压平 v19 0003 + S1 0004；诚实注明 `-EBUSY` 互斥与异步 `NONE` 边界）。<br>**强制清理**：清除 S1 commit msg 中的 `"AI assistance: ..."`，统一移至 `---` 下；按 `krzysztof-kozlowski.md` 压短 cover 至 ≤12 行有效正文 + 逐条 changelog（引 Rob v18、Sashiko v19 1/3/2/3/3/3、krzk） | `dt_binding_check` 0 诊断 + 负例脚本 8/8（含 `usb-drd.yaml` 独立校验）+ 源码桩 55/55+10/10 + `W=1` 0 警告 + `checkpatch --strict` 0E/0W/0C + `msg-style-check` GREEN + QEMU 全链 4/4 |
| **WP3** | **v20 候选 Tier-1 真机实测（须新建/复用真机待测卡）** | 物理窗口（须用户配合插拔 + 过槽闸 RAM boot，前置 WP2） | 对 **v20 实际候选镜像**（不可复用旧 v19 读数）实测：① 长边/短边 × device/host 四格单口枚举；② 双向先拔后插（确认拔出后等待稳定再插另一口，记录 GPIO29、UDC、xHCI、kprobe）；③ 双伙伴重叠接入触发 `-EBUSY` 且不破坏已占口活动会话；④ 正常 reboot 回生产槽、pstore=0。*注意：实测前不发邮件、不提前宣称结果* | 四格单口 + 双向顺次换口 + 重叠 `-EBUSY` 均有脱敏日志归档，无 panic/Oops/BUG，生产槽完好恢复 |
| **WP4** | **用户核对与 v20 投递（人工门）** | 用户二次核对 + `send-gate.sh`（前置 WP2 + WP3） | 过 `send-gate.sh check`（含频率门与 `cpg`）→ 用户本人核对定稿与署名（DCO）→ 新线程发送（To Thinh，Cc Greg/Rob/krzk+dt/Conor/Balbi/Heikki/linux-usb/devicetree/linux-arm-msm/lkml）。**在此之前对 krzk 保持静默，不发空承诺回信** | `send-gate.sh send --yes` 成功且 lore 四列表原文回读一致 |
| **WP5** | **H2 在线交接独立长线（与 v20 脱钩）** | 保护与恢复线（现有任务板卡：`t-20261229-02f2ae`、`t-20270101-393d8e`、`t-20261230-{3c2850,835364,0d708a,c65589,432193,25616d}`） | 独立推进 H2-C1 复位取证与恢复、HW-06 电气隔离/SS 互斥核查、D→D `prepare→held→commit` 原型实机验证；任一物理前提反证即停在线交接路线 | 按 [H2 调研 §6](dwc3-v19-h2-handover-research-20261229.md) 分阶段门禁执行，不得反推放行 v20 |

---

## 4. 可复现只读检索证据与未证实边界

### 4.1 无本地 v20 草稿的检索命令与实测结果（2027-01-02）

```sh
# 1) 草稿目录无 v20
ls -d kernel/dwc3/usb/drafts/*v20*
# -> ls: cannot access 'kernel/dwc3/usb/drafts/*v20*': No such file or directory

# 2) /tmp 无 dwc3 v20（仅无关项 /tmp/a2-v208、/tmp/v209-verify-spec.md）
ls -d /tmp/*v20*

# 3) Git 纳管文件无 *v20*
git ls-files '*v20*' '*V20*'
# -> （空输出）

# 4) 定向文本检索（排除 kernel/cache 与 device/out）
git grep -n -i 'v20' -- kernel/usb/ kernel/dwc3/ kernel/reliability-next/usb-recovery/
# -> 仅命中两篇报告中的设计讨论句（dwc3-v19-h2-handover-research-20261229.md:5、
#    dwc3-v19-krzk-reply-20270102.md:66,75,121,143,150）及 base64 邮件头/RTMV20 误匹配，
#    0 份补丁/草稿/目录。
```

### 4.2 关键只读核验命令（补全 patchwork 与上游先例）

```sh
# Patchwork 状态与评论 ID（只读 API）
curl -s https://patchwork.kernel.org/api/1.2/patches/15132018/ | jq '{id,state,msgid}'
curl -s https://patchwork.kernel.org/api/1.2/patches/15132018/comments/ | jq '.[]|{id,date,msgid,sub:.submitter.email}'
curl -s https://patchwork.kernel.org/api/1.2/patches/15132013/comments/ | jq '.[]|{id,date,msgid,sub:.submitter.email}'
curl -s https://patchwork.kernel.org/api/1.2/patches/15128001/comments/ | jq '.[]|{id,date,msgid,sub:.submitter.email}'

# 上游先例与规则核对（基于本地基线树 /tmp/dwc3-v19-base）
sed -n '50,58p' /tmp/dwc3-v19-base/Documentation/devicetree/bindings/usb/usb-drd.yaml
sed -n '20,66p' /tmp/dwc3-v19-base/Documentation/devicetree/bindings/writing-bindings.rst
sed -n '30,45p' /tmp/dwc3-v19-base/Documentation/devicetree/bindings/mux/mux-consumer.yaml
sed -n '1,65p'  /tmp/dwc3-v19-base/Documentation/devicetree/bindings/media/video-mux.yaml
sed -n '1,65p'  /tmp/dwc3-v19-base/Documentation/devicetree/bindings/usb/gpio-sbu-mux.yaml
sed -n '1,55p'  /tmp/dwc3-v19-base/Documentation/devicetree/bindings/mux/gpio-mux.yaml

# 任务板相关卡只读核对
taskboard list --all | grep -iE 'dwc3|usb|h2|mux|a4\.|02f2ae|3c2850|835364|0d708a|c65589|432193|25616d'
```

### 4.3 未证实边界汇总

1. **krzk “Same feedback as last time.” 的确切所指未证实**：字面未点明条目；但无论指向他本人 v10 流程意见还是 DT 侧 Rob v18 + Sashiko 1/3 实质阻塞，前置动作完全一致。
2. **DT 维护者是否接受 USB 走路线 C（`video-mux` 通用消费端）未证实**：上游在 media/i2c/spi/net/iio/gpio 六个子系统均有同类通用绑定，但 USB 子系统已有 `gpio-sbu-mux.yaml` 具体器件先例；若 Rob/krzk 在 v20 仍坚持具体器件 compatible，需触发路线 A 切换门。
3. **本板开关 IC 硬件边界未证实**：IC 型号、所在信号段（eUSB2 vs USB2）、可控供电轨、OE/高阻态、BBM 时序、掉电漏电、双路 VBUS 防反灌与长边非选中时 SS 路径隔离全部**未证实**（`t-20261230-432193`）。
4. **S1 / 未来 v20 的真机覆盖未证实**：S1 仅做过 1 次长边单口 RAM boot；短边、host、双向拔插、双伙伴 `-EBUSY` 与故障注入均**未上机**；本报告中的路线 C schema 草案亦**未写入树或运行 `dt_binding_check`**。
5. **快速连续换口与在线交接未解**：即使采纳 S1 的 `-EBUSY` 重叠拒收，旧口 `NONE` 后极短时间内新口插入仍存在 DWC3 `drd_work` 异步竞态；完整控制器静默（`prepare→held→commit`）、H2-C1 复位根因与回生产（`t-20261229-02f2ae`）、A4.C UFS2 健康配对（0 对）、A4.F/`timeout1`、QRTR 上游化与 devfreq/QoS 锁序均**未解 / 未上机 / 未部署**。
