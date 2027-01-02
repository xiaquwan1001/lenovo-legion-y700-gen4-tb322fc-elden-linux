# dwc3 v19 1/3：Krzysztof 2027-01-02 回信分析

**回信只有一句指向，没有新技术细节。** `Krzysztof Kozlowski <krzk@kernel.org>` 于
2027-01-02 09:43:35 +0100（北京时间 16:43）回复 v19 1/3，仅引用 commit message 的三行
描述，正文为 `Same feedback as last time.`。邮件在 USTC 收件箱（`ustc:inbox:1:1723420060`），
MID `<20270102-striped-denim-beetle-f3bbe9@quoll>`，In-Reply-To v19 1/3
`<20261229032908.1239380-2-xiaqinghuan@mail.ustc.edu.cn>`，patchwork 评论 27513373
（patch 15132013）。**本分析未回信、未改 v19/S1 补丁、未提交上游。**

## 1. 回信事实

- 收件人：Qianhui Xu；抄送与 v19 系列相同（Thinh、Greg、linux-usb、Rob、krzk+dt、Conor、
  devicetree、linux-arm-msm、lkml、balbi、heikki）。
- 引用内容 = v19 1/3 commit message 的前三行（mux 路由 D+/D-、port `reg` 即 mux state、
  controller 接 port@2），随后即 `Same feedback as last time.`，无逐条意见。
- 同一天他在其他线程也有回信，但本线程没有新增技术条目或 Ack；DT binding 认可未取得。

## 2. “last time”指什么：证据与边界

记录里 krzk 对本系列（同一把 binding 议题）的既有回信都在流程面：

| 日期(UTC) | 版本 | 位置 | 原话要点 |
|---|---|---|---|
| 2026-10-23 | RFC v3 | MID `<20261023-conscious-newt-of-experience-2dddf2@quoll>`，patch 14899879 评论 27304460 | RFC 与旧版/sashiko 线程混在一起，从 DT patchwork drop |
| 2026-11-02 | v4 1/3 | patch 14915401 评论 27326499 | `Unanswered Sashiko comments plus some confusion with duplicated posting of v5 without the rest, dropping.` |
| 2026-11-21 | v10 1/3 | patch 15007992 评论 27394282 | AI 披露不应进 commit msg、反复重投且挂旧线程、`Feedback was waiting for three days and then you send the same. That's just wasting our time.` |

其中披露位置与“新线程”在 v19 已改对；尚未闭合的是他反复强调的同一件事：**上一轮意见
尚未回应/处理完就继续投新版本**。在 v19 1/3 上具体对应：

1. sashiko 2026-12-29 的 3 条 Low 仍在（`sashiko-outbox-291131@kernel.org`）：ports 正则可
   放行多余 port、`usb-role-switch` 未定型、generic `usb-hs-mux` 范围/硬件身份不明且
   description 写了 Linux 驱动行为（引 Rob v18 的提问）；v19 未出修订，也没有回 1/3 线程。
2. Rob 在 v18 1/3 的提问（2026-12-28，MID `<20261228160900.GA437253-robh@kernel.org>`）：
   “具体是什么硬件，是独立 mux、不属其他设备且没有供电？” 我方 2026-12-29 回信给了 Y700
   Gen4/SM8750、TLMM GPIO29、板级 2:1 开关、无 Linux 侧供电控制；但 v19 binding 仍是通用
   `compatible = "usb-hs-mux"`，description 仍写驱动行为。本地 S1 的
   `0001-dt-bindings-usb-constrain-USB-HS-mux-port-numbers-an.patch` 只收紧了 port/reg、改了
   description，**仍保留泛用 compatible，未给器件身份或具体 compatible**，也未发到列表。

**边界（未证实）**：“last time”到底指 v10 的流程反馈，还是 Rob/Sashiko 这条硬件身份/绑定
内容反馈，邮件本身没有明说（他在 v18/v19 1/3 没有单独的技术评审）。两种读法都落到同一
处：投下一版前必须把已公开的未回应意见处理掉，并给出能过 DT 评审的 binding 形状。

## 3. 与当前状态的关系

- v19 已于 2027-01-01 在 cover 线程请求暂缓合入（H2：原测试未证明切线前旧会话已结束；
  3/3 `usb-hs-mux.c` 同角色切换跳过控制器通知）。即使 DT 侧放行，也不应恢复合入。
- 本地 S1 四枚（`kernel/dwc3/usb/drafts/dwc3-v19-sashiko-20261229/`）针对 sashiko 十条做了
  源码/绑定修订并过离线/QEMU，但未发；S1 只把两处 sashiko Low 与 description 收住，
  H2（旧会话未断即切线）仍未解，`usb-hs-mux` 泛用 compatible 的硬件身份问题也未解。
- 因此 krzk 这句不是“再等一等”的信号，也不是路由到 Greg/Thinh 即可合入；DT binding
  仍缺维护者接收。

## 4. 建议处置

1. **不立即回一封解释信。** 他会把这句看作流程/内容反馈；无新代码时只回“我会改”是空承诺。
   按 `kernel/upstream/maintainer-style/krzysztof-kozlowski.md`，默认静默或只在下一版用
   短事实答复；若必须回信，短、逐条给锚点、披露放文末一行，不放正文首行。
2. **下一版（v20/S2）前先决定 binding 形状**：
   - 回答 Rob 的硬件身份问题：若该开关无独立器件/无供电控制，需要论证为何独立
     `usb-hs-mux` 节点而不是把控制放回现有 `mux-controls`/`gpio-mux` 或具体器件兼容串；
     若走新节点，至少不能只靠无语义的泛用 `compatible = "usb-hs-mux"`，需具体器件
     compatible/供应商标识，并把供电归属写清（S1 的描述“电源归 provider”不能回答器件身份）。
   - 收口 sashiko 1/3 三条：`port@0/1/2` 及 `reg` 明确约束、`usb-role-switch` 类型、
     description 去掉 Linux 驱动行为。
   - 先解决 H2 的合入边界（或明确只提交绑定形态并说明数据路径支持未定），再投；不要
     在同一天重投或挂旧线程。
3. **记录**：v19 已发件不改；S1 保持未发。后续若发 v20，应在 cover 逐条引用 Rob v18、
   sashiko 20261229 与 krzk 本信，不用长文/门禁表堆砌；回信中不引用本地树 sha 或日志。
