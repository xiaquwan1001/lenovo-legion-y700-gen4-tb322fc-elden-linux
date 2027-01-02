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

**2027-01-02 补载后，本系列在档的 krzk 评论共 6 条，全部是流程或补丁组织口径，没有一条
直接评审 mux 绑定内容本身**（分散在 linux-usb 与 devicetree 两个 patchwork 项目）：

| 日期(UTC) | 版本/补丁 | 位置 | 原话要点 |
|---|---|---|---|
| 2026-10-14 11:13 | v1 2/3 | patch 14884781 / 14884728 评论 27282012 | 1/3 刚加的 `usb-psy-name` 在 2/3 被移动，diff 显示删除；`No, you just added it!`（系列内补丁顺序/搬家问题） |
| 2026-10-23 07:49 | RFC v3 1/2 | MID `<20261023-conscious-newt-of-experience-2dddf2@quoll>`，patch 14899879 评论 27304460 | RFC 与旧版/sashiko 线程混在一起，从 DT patchwork drop |
| 2026-11-02 08:07 | v5 重发 1/2 | patch 14931311 / 14931316 评论 27326484 | resend 说明不该进 git log；`misthreaded - missing rest of patchset`；要求读 submitting-patches、改用 b4 |
| 2026-11-02 08:13 | v4 1/3 | patch 14915401 评论 27326499 | `Unanswered Sashiko comments plus some confusion with duplicated posting of v5 without the rest, dropping.` |
| 2026-11-21 09:11 | v10 1/3 | patch 15007992 评论 27394282（devicetree 15007991 同文 27394284） | AI 披露不应进 commit msg、反复重投且挂旧线程、`Feedback was waiting for three days and then you send the same. That's just wasting our time.` |
| 2027-01-02 08:43 | v19 1/3 | linux-usb patch 15132013 评论 27513373；devicetree patch 15132018 状态 `changes-requested`（同封 linux-usb 状态仍 `new`） | `Same feedback as last time.` |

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

**边界（未证实）**：“last time”字面没有说明指哪一条；但可核事实是：他对本系列从未给过
绑定内容意见（上面 6 条全是流程/补丁组织），因此按他自己的话找，只能指向 v10 的流程
反馈（披露位置、新线程已改对，剩“不回应反馈”仍成立）；按当前 binding 的实质阻塞找，则是
Rob v18 + sashiko v19 1/3 的硬件身份/驱动 prose/端口约束。两种读法都落到同一处：投下一版
前必须把已公开的未回应意见处理掉，并给出能过 DT 评审的 binding 形状。见 §5–§7。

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

## 5. 历史语境补载：本系列 10-13 → 12-29

**该绑定议题已跨 19 次投递/重发、多代版本；人类评审只有 Rob（v8/v9/v18）、Thinh（v17）
与 krzk（v1/v3/v4/v5/v10/v19 共 6 条，均流程或补丁组织）。** 关键转折：

| 时点(UTC) | 版本/事件 | 形状与后果 |
|---|---|---|
| 2026-10-13/14 | v1 | 在 `snps,dwc3-common.yaml` 里塞 `port-select-gpios` + endpoint `mux-state`/`usb-role-switch`，另拆出一枚 `usb-psy-name` 补丁。sashiko 2 Medium（endpoint 放功能属性；绕过 mux 子系统）；krzk 对系列内 1/3/2/3 搬家回 `No, you just added it!` |
| 2026-10-17 → 11-06 | v2–v8 | 反复改 endpoint/port 形状；RFC v3 被 krzk 从 DT patchwork drop（夹 v2 sashiko 线程）；v4/v5 同日重复投导致 `Unanswered Sashiko comments ... dropping`；Rob **11-10** 明确：`Use the gpio mux binding.`，且 `ports are for separate data streams. Endpoints are for mux'ed data streams ... port@0 should have 2 endpoints and port@2 dropped.` → v9 起换 `mux-controls` + port@0 两 endpoint |
| 2026-11-17 → 11-30 | v9–v17 | 绑定仍改 `snps,dwc3-common.yaml`；v10 krzk 指出披露进 commit msg/高频重投/不回应反馈；v11 仍把披露留在 commit msg 被 sashiko 抓（devicetree patch 15008630）；v12 才移到 `---` 下；v16 sashiko no issues；v17 交 Thinh |
| 2026-12-15/18 | Thinh 回 v17 | 四条：① dwc3 不处理 receptacle mux，另写独立 driver 管 mux + 两 connector；② mux 独立节点；③ 同 role 换口别重初始化 controller；④ 两口切换必须实测、`post v18 to the list`、`review your replies yourself` |
| 2026-12-27 | v18 | 新增独立 `usb-hs-mux.yaml` + `drivers/usb/roles/usb-hs-mux.c`；用 `usb-controller` phandle，endpoint 带 `mux-state`，两个 port 复制 schema。sashiko 5+8 条；Rob 12-28 五条（具体硬件/无供电？→ 应走 graph port；不要新造类似 `mux-states` 的属性；endpoint 只留链接；`usb-role-switch` 已有类型；port schema 重复） |
| 2026-12-29 00:14 | 我方答 Rob | 给硬件事实（Y700 Gen4/SM8750、GPIO29 板级 2:1 开关、无供电控制）；承诺 `mux-state` 改用既有 `mux-states`、单一 port schema、`usb-role-switch` 移出 endpoint |
| 2026-12-29 03:29 | v19 | 新线程（约 3 小时后）发 4 件：保留泛用 `compatible = "usb-hs-mux"` 与 driver prose；`usb-controller` 改 `port@2`；**实际用 port `reg` 当 mux state，未用回应里承诺的 `mux-states`**（cover 写明照 video-mux 先例）；1/3 仍被 sashiko 提 3 Low（多余 port、`usb-role-switch` 未定型、泛用 compatible/硬件身份+driver prose，引 Rob v18） |
| 2026-12-29 12:26 起 | 本地 S1（未发） | 4 枚增量（`dwc3-v19-sashiko-20261229/`）处理 sashiko v19 十条；0001 收紧 port@0/1/2+reg、去掉 driver prose，但仍保留泛用 `usb-hs-mux`；H2（旧会话未断即切线）仍未解；无外发 |

**对照上游先例**：`gpio-sbu-mux.yaml`（`/tmp/dwc3-v18-base-20261227/.../usb/gpio-sbu-mux.yaml`）
允许的是**具体器件 compatible + 泛用 fallback**（`nxp,cbdtu02043`… + `gpio-sbu-mux`），并带
`vcc-supply`/`select-gpios`；`gpio-mux.yaml` 的 mux-controller 本身带 `mux-supply`。v19 1/3 只有
单一 `const: usb-hs-mux`，没有具体器件档位或 supply 归属——这正是 Rob/Sashiko 的问题，不是
krzk 的新意见。

## 6. 线程会话考查：谁在什么时候看到了什么

### 6.1 v18 线程（12-27 → 12-29，lore 全线程 5 封）

1. `12-27 02:00:47Z` v18 0/3+1..3/3 新线程（cover MID `20261227020050.679134-1`）。
2. `12-27 02:09:16Z` sashiko v18 1/3：5 条（含 `usb-controller` phandle 应改 OF graph port；缺
   required ports；mux-state 可重复；MAINTAINERS 顺序；subject 多 “binding”）。
3. `12-27 02:14:32Z` sashiko v18 3/3：8 条；02:14:33Z cover 汇总。
4. `12-28 16:09:00Z` **Rob**（v18 1/3）五条；含 “What h/w is there that's a mux and not part
   of some other device or doesn't have power supplies? Please point to specific h/w.”
5. `12-29 00:14:34Z` **我方答 Rob**（reply-all，Cc 含 krzk+dt）；同时纠正了 mux-states 与硬件
   事实。**krzk 在 v18 线程没有发声**（patchwork/邮件/lore 三处均无）。

### 6.2 v19 线程（12-29 → 01-02，lore 全线程 9 封）

| UTC | 信 | 要点 |
|---|---|---|
| 12-29 03:29:05–08 | 我方 v19 4 件新线程 | cover `Link:` v18；“Changes in v19” 列 Rob 五项 + sashiko；1/3 yaml 141 行 |
| 12-29 03:41:32 | sashiko v19 2/3 | 1 Medium（两遍 endpoint 查找破坏确定性优先级） |
| 12-29 03:42:03 | sashiko v19 1/3 | 3 Low：port 正则无界；`usb-role-switch` 引用子 schema 无 type；泛用 `usb-hs-mux` 范围/硬件身份+driver prose（明引 Rob v18） |
| 12-29 03:46:06 | sashiko v19 3/3 | 6 条（含 H1/H2 两类 High：缓存 ctrl_role 丢更新；先切 mux 再 teardown controller） |
| 此后至 01-01 | 无邮件回复；本地 S1/四枚与 H2 实验 | 未对 1/3 三条做列表回复；无 v20；01-01 的 hold 只发在 cover 线程 |
| 01-01 09:35:21 | 我方暂缓合入（In-Reply-To cover） | 只更正 3/3 测试边界：旧会话未断即切线未证实；同 role 不通知 controller；明说没有后续补丁 |
| 01-02 08:43:35 | **krzk 回 v19 1/3** | 只摘 commit message 三行 + `Same feedback as last time.`；不回 cover、不回 2/3 或 3/3 |
| 01-02 08:51:32 | krzk 同时回我方另一系列 | 给 `display/msm mdss-common v9 1/3` 的 **Reviewed-by**（不是对所有我方件的全面拒绝，也不是 AI 披露触发） |

**会话判读**：
- krzk 只盯 1/3 的 binding；他看得到 v18 Rob 的五条与我方 12-29 00:14 的回复（Cc 含他），
  但 v19 里 port 正则/泛用 compatible/driver prose 仍在，1/3 的 sashiko 三条也一直无人回应。
  01-01 的 hold 是 cover/驱动风险，不是对 1/3 的答复；因此从 DT 侧看 v19 之后“没有任何
  针对他反馈的动作”。
- 该信不是“等下一版就好”的软信号：devicetree patchwork 对 v19 1/3 记的是
  **changes-requested**，而同日他对我们另一个 v9 binding 正常给 Reviewed-by，说明这是针对
  该 binding 的持续未闭合问题。
- 流程上 v19 是 12-29 03:29Z 发、距答 Rob 仅约 3 小时，且在 sashiko v19 评论到来前已完成
  发信；那之后只改了本地 S1，没有回 1/3 评论。历史模式（v4/v10 的“unanswered Sashiko /
  not responding to feedback”）在 v19 1/3 上并未真正解除。

## 7. 补载后的处置意见（相对 §4 的修正）

1. **把“先答/逐条收口”放在再投之前**：因为 krzk 没有给出具体条目，回信里不要把他的话展开
   成猜想；下一版 cover（或必要时极短回信）应直接引用并逐条闭合 Rob v18 + sashiko
   v19 1/3 三条（含 hardware identity / specific compatible / supply 归属 / driver prose /
   port@0..2 与 usb-role-switch 类型），再把 v20 发出。不要仅重复“Same feedback”或说已修复
   而未改文件。
2. **绑定形状先解决**：沿用 `gpio-sbu-mux` 先例（具体器件兼容+泛用回退+supply/gpios）或把
   板级 GPIO29 开关归到现有 `mux-controls`/`gpio-mux`；若坚持独立 `usb-hs-mux` 节点，至少
   不能只靠单一泛用 compatible 且 description 不能写 Linux driver 行为。S1 0001 的现有
   改动只解决 port 约束和 prose，**泛用 compatible/硬件身份仍空白**。
3. **v19 的 hold 不受影响**：H2 旧会话未断即切线仍未解，S1 未发；DT 反馈与 H2 两条线都
   未闭合前不投 v20、不请求合入。回复 krzk 若需要发，仍受项目上游发信规则（用户核对、
   send-gate、不引用本地 sha/日志、披露放文末一行）约束。
