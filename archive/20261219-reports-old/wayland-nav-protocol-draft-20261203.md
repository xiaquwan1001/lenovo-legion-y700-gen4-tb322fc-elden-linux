# `wp_navigation_intent_v1` 协议草案 + 评审说明（2026-12-03）

- 上游上下文：`wayland/wayland-protocols#343`（notes 至 3828435）；重述与二分法见 `archive/20261219-reports-old/wayland-343-redescription-20261203.md`，RAOF 质疑的技术判定见 `archive/20261219-reports-old/wayland-343-raof-challenge-20261203.md`。
- 本轮性质：**只写文件，零外发**（未评论、未发信、未建 MR、未 push），未碰设备。
- 产物：`patches-userland/wayland-protocols-nav-20261203/wp-navigation-intent-v1.xml`（草案 XML）+ 本文件 + `out/wayland-nav-20261203/`（scanner / meson / sha256 实测留档）。
- 上游参照系：本机 `/tmp/wp-src` = `wayland-protocols` main 快照（`1.49`，`ee78491`），下文的"惯例"均指这份树（`README.md` / `GOVERNANCE.md` / `meson.build` / `staging/*`）。

---

## 0. 结论（先结论，后方案）

1. **能力定位**：本草案只解决「导航意图的传递 + 可用性」两件事 —— `back`/`forward` 的**意图事件**（合成器→客户端）与**可用性上报**（客户端→合成器）。手势识别、阈值、进度、动画**明确不在范围内**（guidog 二分法第 2 类，归工具包）。这跟 #343 里已经收敛的 agx/我们的一致口径完全一致，不是新主张。
2. **四问的一句话结论**：
   - **① 消息**：**一请求 + 一事件**。请求 `set_availability(direction, availability)`（客户端→合成器），事件 `intent(direction)`（合成器→客户端）；**两层都不带 `serial`、不带 `time`、不带枚举 `phase`**，只有一个枚举 `direction {back, forward}`。
   - **② 谁发谁收**：客户端在自己建的 per-surface 对象上发请求；合成器把 `intent` 投到**收到该输入的那个 surface** 的对象上（不是"有焦点的客户端"）。
   - **③ 状态挂在哪**：**per-surface**（就挂在同一个 per-surface 对象上），不挂 toplevel、不依赖 xdg-shell。这是我们**主动退让**的一处（agx note 3819264 的怀疑 + orowith2os 的"别绑 xdg-shell" + 无 shell 依赖才说得清"哪个对象"）。代价 = 跨多 surface 的视图要逐个 surface 报同一份状态，已写进 XML。
   - **④ 版本与扩展**：`version="1"`、全部消息 `since` 缺省（=1）、无 `since=` 标注；协议**整体可选**（客户端不 bind 合法，合成器不提供也合法）；未上报时**默认 unavailable**（合成器可自行用掉这次输入）；合成器**可以**对不可用方向照样发 intent，客户端**必须忽略**。fallback（关窗/回 overview/切应用）明写为合成器策略，协议不规定动作。
3. **落点建议（本轮从 `GOVERNANCE.md` 读出来的硬事实，会改变投放计划）**：`wp_` 命名空间入 `staging/` 的门槛是 **≥3 个成员 ACK、任何成员 NACK 即死、且 ≥3 个开源实现（1 客户端+2 合成器 或 2 客户端+1 合成器）**，非成员还要**指定一个成员项目做 sponsor**；`ext_` 便宜一档（2 个成员 ACK + 1 客户端 1 合成器）；`experimental/`（`xx_` 前缀）只要"合法 XML + 一个提案 MR + 明确标注 experimental"，**两周评审**即可合入。⇒ **先按 `experimental/xx-navigation-intent` 提，命名空间等维护者表态后再定**，是成本最低且不丢面子的路径（详见 §6.4、§9）。
4. **scanner 实测（不是"应该能过"）**：本机 `wayland-scanner 1.24.0`，`--strict`（= DTD 校验）跑 `client-header` / `server-header` / `private-code` / `public-code` / `enum-header` **五种模式全 rc=0**，上游 `tests/scan.sh` 直接跑 **rc=0**；`gcc -std=c99 -Wall -Wextra -Werror -pedantic` 编译生成的 client+server header + code **rc=0**；把文件按 upstream 目录结构放进 `/tmp/wptest`（1.49 的拷贝）+ 一条 `meson.build` 条目 + 一个 `README`，`meson setup -Dtests=false && ninja` **能生成 header（rc=0）**。原始输出见 `out/wayland-nav-20261203/`。

---

## 1. 一段话概述（评审用，口径同 #343 现描述，不复述 #343 已写过的三点）

> The compositor already has to interpret edge swipes, and core Wayland already lets it claim a touch stream (`wl_touch.cancel`). What is missing is the place to put the answer: a way to tell the client "go back" and a way for the client to say whether that would do anything. This draft specifies exactly those two messages and nothing else — a `back`/`forward` intent event delivered to the surface the input arrived on, and a per-surface availability the client keeps current. Recognition, thresholds, whether the gesture is claimed at all, and what happens when the client has nowhere to go stay compositor policy.

（#343 里已写过、本文件**刻意不重述**的三点：焦点≠手指下 surface、`!526` 的边界、per-surface vs per-toplevel 的旧争论 —— 后者在本稿里**已被设计消解**，见 §5。）

---

## 2. 问题（这个能力解决什么）

三条动机，每条都能落到"协议条文既有行为"上：

1. **合成器已经有认领触摸序列的手段，但没有投递出口。** 核心协议 `wl_touch.cancel`：`"Sent if the compositor decides the touch stream is a global gesture. No further events are sent to the clients from that particular gesture."`（`wayland.xml`，本机副本 L2820，描述 2822–2824）。合成器认领之后**唯一**能做的 shell 动作是关窗，这对自带历史栈的客户端（浏览器、阅读器、嵌套导航）是错的。
2. **"能不能退"只有客户端知道。** agx note 3818255 逐字：`"the compositor has no way of telling whether back is even a useful action at this point … add a way for clients to tell the compositor if that action is even useful at this point (think e.g. Android button navigation) so it could close the app when e.g. back is unavailable."` —— 这句同时给了**状态**的必要性和**fallback**的语义。
3. **触发源不止触摸。** 硬件返回键、鼠标 back 键、键盘快捷键、无障碍开关设备在任何协议里都没有"导航"语义（`wl_seat` 没有 back 键概念，键盘路由按焦点）。客户端在这些场景里连"事件"都拿不到，只能靠合成器。

反面（我们**认**的部分，写在 #343 回复里）：全屏贴边、自己处理边缘手势的客户端**不需要**本协议 —— 触摸落在自己 surface 上、坐标是 surface-local，它自己算得出边缘距离。本草案不主张那种场景需要协议。

---

## 3. 消息（长什么样）

### 3.1 对象与消息全表（这就是 XML 里有的全部内容）

| 对象 | 类型 | 名字 | 方向 | 签名 |
|---|---|---|---|---|
| `wp_navigation_intent_manager_v1`（global） | request | `destroy` | C→S | destructor |
| 同上 | enum `error` | `navigation_intent_exists = 0` | — | — |
| 同上 | request | `get_navigation_intent` | C→S | `new_id id (wp_navigation_intent_v1), object surface (wl_surface)` |
| `wp_navigation_intent_v1`（per-surface） | request | `destroy` | C→S | destructor |
| 同上 | enum `direction` | `back=0, forward=1` | — | — |
| 同上 | enum `availability` | `unavailable=0, available=1` | — | — |
| 同上 | **request** | **`set_availability`** | **C→S** | `uint direction (enum), uint availability (enum)` |
| 同上 | **event** | **`intent`** | **S→C** | `uint direction (enum)` |

### 3.2 取舍①：为什么"状态用请求、意图用事件"

- 判据 = **事实归谁所有，方向就朝谁**。可用性只有客户端知道（agx note 3818255）⇒ 必须是 **request**；意图只有合成器知道（它才知道用户做了什么）⇒ 必须是 **event**。
- 这正是**新版历史草案的方向性错误**：`patches-userland/wayland-protocols-navigation-intent-20261201/…-v1.xml` 把它做成 `<event name="capabilities">`（合成器告诉客户端"这个 toplevel 能退"）—— 合成器没有这个信息，除非客户端先说过；做成事件等于让合成器猜客户端的历史栈。**本稿取旧草案的方向（request）、新草案的命名。**
- 反过来，`wp_fractional_scale_v1` 之所以是"事件"，是因为那里的状态（preferred scale）归合成器所有。"同 `wp_fractional_scale_v1` 形状"只在**对象形状**（per-surface 附加对象、global 建、`*_exists` 错误）上成立，不在消息方向上成立 —— 这一点之前的口头表述需要纠正。

### 3.3 取舍②：为什么没有 `serial`、没有 `time`

- **没有 `serial`**：一个 cycle 标识只有在"后面还有 update/end"时才有意义（`wp_pointer_gesture_swipe_v1.begin` 带 serial 正是为此）。本协议一次 intent 就结束；更关键的是，最常见的场景里合成器已经用 `wl_touch.cancel` 认领了序列，**客户端手里没有任何一个可与之比对的输入 serial**，带上它只会诱导客户端去关联，然后关联失败。
- **没有 `time`**：`wl_pointer.frame`/`wl_touch` 的时间戳属于输入时钟域，客户端只能通过那条输入事件去解释它；本协议没有配套输入事件，时间戳不可解释。客户端若要防抖，用自己的单调时钟即可。
- **这是与 `wp_pointer_gesture_swipe_v1` 的明确不同，理由已写**（该协议的 serial/fingerprint 服务于 phase 序列，phase 被 agx 明确否掉）。

### 3.4 取舍③：为什么删掉 `phase` 与 `progress`（两份旧草案的调和）

| 维度 | 旧 `xdg-nav-v1`（11-29） | 新 `wp-navigation-intent-v1`（12-01） | **本稿（12-03）** | 取谁 / 理由 |
|---|---|---|---|---|
| 命名空间与依赖 | `xdg_surface` / `xdg_navigation_v1`（绑 xdg-shell） | `wp_` + `wl_surface` | **`wp_` + `wl_surface`** | 取新。orowith2os note 3817974「不该绑 xdg-shell」+ 无 shell 依赖才能回答"哪个对象" |
| 阶段/进度 | `enum phase {begin,update,end,cancelled}` + `phase` 参数 | `begin`/`update(progress)`/`end(cancelled)` | **全删，单次 `intent`** | agx note 3818251「gesture 本身不该进协议」；RAOF 12-03 再顶一次。**两份旧草案都不满足收缩后的形状**（这正是 #343 重述报告 §1.3 记的自家不一致） |
| 可用性方向 | **request** `set_availability(kind, availability)` | **event** `capabilities(flags)`（方向反了） | **request** `set_availability(direction, availability)` | 取旧的方向；命名 `kind`→`direction`（"kind" 无信息量） |
| 事件签名 | `navigation_intent(kind, phase, serial)` | 三个事件 + `progress:fixed` + `cancelled:int` | `intent(direction)` | 取"无 phase 无 progress"；`int` 当布尔（`cancelled`）也不合上游口味（用 `enum availability` 的两值枚举更清楚） |
| 状态单位 | per-surface（描述里这么写） | per-toplevel 语义 + per-surface 投递（自相矛盾：没有 shell 依赖时"哪个 toplevel"不可知） | **纯 per-surface** | 见 §5 |

**一句话**：新草案的对象形状与命名（`wp_` + `wl_surface` + `*_exists`）留下，旧草案的消息方向（request 上报可用性）留下，两份草案的 phase/progress 一起删。

---

## 4. 谁发谁收

- **请求**：客户端在自己创建的 `wp_navigation_intent_v1` 上发（客户端发起到合成器）。不 bind 就是完全不参与，合法。
- **事件**：合成器投给**收到该输入的那个 `wl_surface`** 对应的对象。依据不是我们的偏好，而是 `wl_touch.down` 的签名本身就带 `surface` 参数（`summary="surface touched"`，坐标为 surface-local）—— 触摸在协议层从来是"投给某个 surface"，不是广播。
- **明确不采用"投给有焦点且订阅了的客户端"**（RAOF note 3821031 的提法），理由（已在 note 3821089 给过，此处不重复论证，只补一条与新设计相关的）：**可用性状态就挂在同一个对象上**，一旦改成按焦点投递，"这份状态属于谁"立刻不可判定 —— 状态与投递必须同一地址。
- **合成器侧没有"必须"**：它可以完全不给这个 global，也可以只对部分 surface 建对象；协议不承诺"任何触发都会变成 intent"。

---

## 5. 状态挂在哪

- **挂法**：per-surface，挂在同一个 `wp_navigation_intent_v1` 对象上（`set_availability(direction, availability)`）。默认值 `unavailable`（创建后未上报之前）。
- **为什么不挂 toplevel（主动退让）**：
  1. agx note 3819264 逐字：`"I'm not certain "back" is a per surface (not a per toplevel state) so I'd maybe wait for some more feedback here as this needs support from the toolkit maintainers."` —— 我们原来的"per-toplevel 状态 + per-surface 投递"是**在他明确保留意见的情况下**写进 XML 的；
  2. "per-toplevel"要么逼出 xdg-shell 依赖（与 orowith2os note 3817974 冲突），要么写成"合成器自己知道哪个 surface 属于哪个 toplevel"——后者在 XML 里是**不可验证的语义**，评审一定会问"那 popup/IME/sub-subsurface 的对象算谁的"；
  3. 纯 per-surface 之后，RAOF 的"为什么绑 toplevel"整问消失：**协议里根本没有 toplevel 这个词**。
- **代价（写进 XML，不藏）**：一个视图跨多个 surface 时客户端要在每个 surface 上报同一份状态；对象之间不一致时的合成器行为 **unspecified**（明写，不假装能规定）。
- **生命周期**：`wl_surface` 销毁 ⇒ 对象 inert（照抄 `staging/tearing-control/tearing-control-v1.xml` 的原话形状：`"If the associated wl_surface is destroyed, this object becomes inert and should be destroyed."`）；surface 重建 ⇒ 新对象、状态需重报（这就是 per-surface 的账）。
- **与 `xdg_toplevel.configure` 无关**：本协议不读任何 shell 状态，最大化/平铺/尺寸变化不改变 `back` 的语义。
- **备选（若维护者坚持 toplevel）**：把 `set_availability` 挪到 `xdg_toplevel`（`xdg-` 命名空间 + 依赖 `stable/xdg-shell/xdg-shell.xml`），`intent` 留在 surface 对象上。这条我们**接受**，但它是维护者的选择，不是我们能替他们定的 —— 见 §8 反对点 3。

---

## 6. 与上游惯例逐条对齐（含"不照惯例"的理由）

| # | 上游惯例（出处） | 本稿 | 结论 |
|---|---|---|---|
| 1 | **新协议绝不进 `unstable/`**：README 逐字 `"Unstable protocols (see [Legacy protocol phases]) can be found in the unstable/ directory, but new ones should never be placed here."` | 目录落 `staging/`（或 `experimental/`） | **照办**。任务书里"`unstable/` 目录组织"这个前提**已过时**（`unstable/` 是 legacy 阶段，最后一批件早已冻结） |
| 2 | 文件/目录名 = 协议短名 + `-vN`，**不带命名空间前缀**：README 例子 `foo-bar/foo-bar-v1.xml` ↔ 接口 `wp_foo_bar_v1`；实例 `staging/fractional-scale/fractional-scale-v1.xml`、`staging/pointer-warp/pointer-warp-v1.xml` | 仓内文件名沿用任务书要求的 `wp-navigation-intent-v1.xml`；**提 MR 时改名** `staging/navigation-intent/navigation-intent-v1.xml` | **照办（1 行 rename）**。`wp-xxx-v1.xml` 这种带前缀的文件名在上游树里 **0 例**（`find . -name 'wp-*.xml'` = 空） |
| 3 | 每个协议目录**必须有 `README`**（`meson.build:164`，实测缺了直接 `ERROR: Missing README in …`）；格式 = 协议名 + `Maintainers:` 列表（`staging/pointer-warp/README`） | MR 里必须带；本轮按硬边界**只建 XML**，README 内容在 §9 给模板 | **照办（待补）** |
| 4 | `meson.build` 注册 = `staging_protocols` 字典一行 `'<name>': {'v1': []}`；只有引用**别的 wayland-protocols 文件**才写 deps（如 `'xdg-toplevel-tag': {'v1': ['stable/xdg-shell/xdg-shell.xml']}`） | `'navigation-intent': {'v1': []}`（只引用核心 `wl_surface`，无 deps） | **照办；已实测能 build**（§0.4） |
| 5 | **新协议 description 必须含 RFC 2119 声明段**（README「Use of RFC 2119 keywords」，给了逐字文本） | XML 顶层 description 已含该段 | **照办** |
| 6 | `staging/` 件必须带 staging 免责声明段（README 给的逐字文本） | 已含 | **照办**（若改走 `experimental/`，换成 experimental 版声明 + `xx_` 前缀） |
| 7 | 接口命名：通用管道类 `wp_`，窗口管理类 `xdg_`，兜底 `ext_`，实验期 `xx_`（GOVERNANCE §2.1）；major 版本后缀 `_v1` | `wp_navigation_intent_manager_v1` / `wp_navigation_intent_v1` | **照办但存疑**：这是"窗口管理语义还是管道语义"的判断题，见 §6.4 |
| 8 | 对象形状参系：`wp_tearing_control_v1`（global 建 per-surface 附加对象、`<name>_exists` 错误、surface 销毁即 inert） | 完全照这个形状 | **照办**（比 `wp_fractional_scale_v1` 更贴近：它的状态就是"客户端/合成器各自本地的状态"） |
| 9 | 每个 `<description summary>` 都要有；`<entry>` 也要 `summary`（`--strict` DTD 检查项之一） | 全部具备 | **照办（scanner 实测通过）** |
| 10 | 事件带 `serial` 是**有 cycle 语义时**的惯例（`wp_pointer_gesture_swipe_v1`） | 不带 serial | **不照惯例**，理由 §3.3 |
| 11 | `since` 只在 v2+ 加新消息时出现（`staging/color-management` 是范例） | 全文件无 `since` | **照办**（v1 不需要） |
| 12 | 布尔语义用两值枚举，不用 `int` flag | `enum availability {unavailable, available}` | **照办**（旧草案的 `cancelled:int` 属反例） |

### 6.4 命名空间与入池路径（本轮新增的硬事实，影响"何时发"）

`GOVERNANCE.md` 逐条：

- §2.2.2/2.2.3/2.2.4：`xdg` 与 `wp` 命名空间 —— **≥3 个成员 ACK**、**任何成员 NACK 即不合格**、**≥3 个开源实现**（1C+2S 或 2C+1S）。
- §2.2.5/2.2.6：`ext` —— ≥2 个成员项目 ACK、≥1 客户端 + ≥1 合成器实现。
- §2.2.8：任何协议都要**至少一个成员项目的正式深入评审**（作者自己的评审不算）。
- §2.5.1/2.5.2：非成员提案"inherently begins at a responsibility deficit"，进 `staging/`/`stable/` **需要成员项目 sponsor**（"member projects shall provide a sponsor … upon request"）。
- §2.3.3 + README「The staging phase」：**可以不经过 experimental 直接进 staging**，但同样要满足 §2.3 的 30 天讨论期与 §2.2 的实现/ACK 门槛。
- §2.3.1/§2.3.3（experimental）：两周评审即可合入（除非 NACK/WAIT）；合入后**3 个月无活动会被移除**。

⇒ 现实排序：**experimental（两周、无实现门槛） < ext（2 ACK + 1C1S） < xdg/wp（3 ACK + 3 实现 + 无 NACK）**。
本稿 XML 用 `wp_` 是**目标命名**；`xx_` 版本的差异只有前缀与声明段（机械替换），已在此写明以免被读成"我们以为马上能进 staging"。
→ 2026-12-03 复核补记：`!229` 关系已判为「同层不同轴」，且 experimental 的 `xx_` 前缀/目录/声明段三处硬约束已有原文读数，见 `archive/20261219-reports-old/wayland-229-wm-gestures-20261203.md` §6。

---

## 7. 与 `!526` 的关系（身份先核实，不用猜）

**`!526` 的真实身份**（fdo API 实测，2026-12-03）：`Add extensions that let a client react to global input triggers.`，作者 `rancell`，`state=opened`，创建 `2026-07-29T03:58:08Z`，最后更新 `2026-09-11T02:37:56Z`，共 4 个文件：

- `staging/ext-input-trigger-registration/ext-input-trigger-registration-v1.xml`（+ README）
- `staging/ext-input-trigger-action/ext-input-trigger-action-v1.xml`（+ README）

其描述逐字：`"An action is a named activity a client performs … a trigger is the input that fires it … ext_input_trigger_registration_v1 is used by a privileged client to register actions and bind them to triggers … ext_input_trigger_action_v1 is used by any client to subscribe to a registered action … Each notification carries an xdg_activation_v1 token, so a client can grab focus when it needs to."`

| 维度 | `!526`（action↔trigger 注册/订阅） | 本草案 |
|---|---|---|
| 谁决定动作含义 | 订阅方自己挑 action 名 | 协议固定两个方向 `back`/`forward` |
| 事件投给谁 | 订阅方，**与手指下 surface 无关**（自带 activation token 让它自己抢焦点） | **收到输入的那个 surface** 的对象 |
| 有没有"现在有没有用"的状态 | 无（fire-and-forget） | 有（`set_availability`） |
| 合成器能不能据状态决定"这次手势归谁" | 不能 | 能 |

**关系判定**：**互补，不重复**（我方 note 3821089 已述，此处不重复论证）。若 `!526` 将来加"手势 trigger 且锚定到 surface + 带可用性"，本议题就该降级成它的一个 action 名 —— 这条判据保持不变，且**仍是缺证**（维护者未表态）。本稿**没有**引用 `!526`，MR 文本里要不要提它，见 §9。

---

## 8. 可能被反对的点（≥3）+ 我们的反驳或让步

**反对 1（RAOF 12-03 原话）：「触摸与 surface 同坐标系，客户端自己能解释，为什么要把合成器扯进来？」**
- **让步（已写进 #343 回复与 §2）**：全屏贴边、自己处理手势的客户端，我们**不主张**需要协议，本草案不覆盖那种场景。
- **反驳（两条，都不依赖"手势"）**：(a) 触发源不止触摸 —— 硬件返回键、鼠标 back 键在任何协议里都没有导航语义（§2.3）；(b) 窗口化/有 shell 保留边时，手指从边缘起手落在**别的 surface** 上，那条触摸根本不会投给这个客户端，而 Wayland **不告诉客户端自己在输出上的位置**（`xdg_toplevel` 无位置查询，`wl_surface` 无位置）⇒ 它连"距屏幕边缘多远"都算不出。
- **置信度**：高（机制侧有协议条文；(a)(b) 是不同情形，不与 RAOF 的主张冲突）。

**反对 2（最可能来自 agx 或 toolkit 维护者）：「可用性是 per-toplevel，不是 per-surface。」**
- **让步**：我们已把状态改成 per-surface（§5），因为无 shell 依赖时"toplevel"不可表达；这是**照他的保留意见改的**，不是硬顶。
- **反驳（针对"必须 toplevel"）**：若状态挂 toplevel，对象就得从 `xdg_toplevel` 建，于是 (i) 协议绑死 xdg-shell（与 note 3817974 冲突），(ii) popup/IME/子 surface 拿不到对象，"事件先落在谁那儿"无从表达。
- **给的退路**：把 `set_availability` 挪到 `xdg_toplevel`、`intent` 留 surface —— 我们接受这条，但要他们说是他们要的（§5 末）。

**反对 3：「可用性是多余的：合成器一律发 intent，客户端自己决定要不要理。」**
- **部分让步**：合成器**可以**对 `unavailable` 照样发（XML 明写），客户端必须忽略。
- **反驳**：那样合成器就失去了"这次手势归谁"的判据，也就无法实现 agx 自己提的 `"close app on edge swipe when nav-back is no longer possible"`（note 3828435 逐字）—— 这条 fallback 恰恰**需要**在吞手势之前知道答案。
- **置信度**：高（agx 自己的话就是需求来源）。

**反对 4：「这不就是发一个 `XF86Back` 按键 / 就是 `!526` 的一个 action 名？」**
- **反驳**：keysym 路线把意图压平成按键，投递按**键盘焦点**而非"拥有该视图的 surface"，且把决定权推回客户端（#343 里已明写评估并否决）；`!526` 的模型没有目标、没有状态（§7）。
- **让步**：若 `!526` 长出锚定 + 状态，我们并入。

**反对 5（预期来自"精简"派）：「一个 request 两个参数 + 两个枚举，能不能更小？」**
- **让步提议**：可退到 `set_availability(direction)` + `set_unavailable(direction)` 两条请求，但这会在"上报初始状态"时产生两次往返且更容易漏报；两参数版本与 `wp_pointer_constraints.lock_pointer` 的多参数风格一致。**我们保留现形状，但这是可以谈的**。

**反对 6（我们自己的弱项，主动写出来）**：`intent` 没有 serial，客户端无法把这次 intent 与某条输入关联；若将来有人要"手势开始就预览、结束才提交"，本协议**答不了**（那是被移出范围的第 2 类）—— 我们不打算在本协议里加回来。

---

## 9. 交付物：XML、meson 条目、校验、下一步

### 9.1 文件

- 草案：`patches-userland/wayland-protocols-nav-20261203/wp-navigation-intent-v1.xml`（sha256 `90445c31…3edbdc2`，见 `out/wayland-nav-20261203/xml-sha256.txt`）
- 提 MR 时的路径（照上游惯例改名）：`staging/navigation-intent/navigation-intent-v1.xml` + `staging/navigation-intent/README`

`README` 模板（格式照 `staging/pointer-warp/README`）：

```
navigation-intent protocol

Maintainers:
<姓名> <邮箱> (@<gitlab handle>)
```

### 9.2 `meson.build` 条目（原文，插在 `staging_protocols` 字典里按字母序，`'linux-drm-syncobj'` 之后）

```meson
	'navigation-intent': {'v1': []},
```

- 因为只引用核心 `wl_surface`，**deps 留空**；若改成依赖 xdg-shell（§5 的备选），要写 `{'v1': ['stable/xdg-shell/xdg-shell.xml']}`。
- 实测：`meson setup -Dtests=false && ninja` 能生成 `include/wayland-protocols/navigation-intent-v1-enum.h`（rc=0）；缺 `README` 会 `meson.build:164: ERROR: Problem encountered: Missing README in …`（两条都在 `out/wayland-nav-20261203/meson-registration-test.txt`）。

### 9.3 校验（实跑结果，命令可复现）

```bash
wayland-scanner --strict client-header  wp-navigation-intent-v1.xml out/…-client.h   # rc=0
wayland-scanner --strict server-header  wp-navigation-intent-v1.xml out/…-server.h   # rc=0
wayland-scanner --strict private-code   wp-navigation-intent-v1.xml out/…-code.c     # rc=0
wayland-scanner --strict public-code    wp-navigation-intent-v1.xml /dev/null        # rc=0
wayland-scanner --strict enum-header    wp-navigation-intent-v1.xml out/…-enum.h     # rc=0
SCANNER=$(command -v wayland-scanner) sh <wp-checkout>/tests/scan.sh $PWD/…xml       # rc=0（上游 CI 的同一脚本）
gcc -std=c99 -Wall -Wextra -Werror -pedantic -c t.c                                  # rc=0
```

- `--strict` 的含义（`wayland-scanner --help` 逐字）：`"exit immediately with an error if DTD verification fails."`
- **限制（必须说清）**：本机 scanner 是 **1.24.0**，而 wayland-protocols `1.49` 的 meson 在 `-Dtests=true`（默认）下要求 **`wayland-scanner >= 1.25.0`**；因此**上游完整测试门（含编译生成代码的 C/C++ 测试）本机跑不了** —— 这不是本文件的问题（同一次构建里失败的是 `color-management-v1` 与 `ext-image-capture-source-v1` 两个既有文件，我们的 target 成功）。要跑完整门：装 `wayland >= 1.25`（或 `pip`/发行版新包）后 `meson setup build && ninja test`。

### 9.4 下一步（何时发、发什么、等谁）

1. **先等一个答复，不发 XML**：向 agx 问**一个**决定 —— "可用性改成 per-surface（对象只谈 surface，不谈 toplevel）是否可接受；若你还是要 toplevel，我就把它挂 `xdg_toplevel`"。≤4 行、不夹带 XML。**外发前仍走 `scripts/send-approval.sh --request` 闸。**
2. **同时（不需批准，仓内）**：把 `patches/phoc-edge-swipe-*/` 的 draft（GNOME 侧 `phoc!829`）改成"发 intent + 读 availability"的最小实现，作为 XML 的 test vehicle；GTK/Qt 侧只问一句"你们会在哪一层挂"（#343 note 3821089 已承诺过，兑现即可）。
3. **投放形态（三选一，取决于 1 的答复）**：
   - 走 `experimental/xx-navigation-intent`（两周、无实现门槛）→ 最省事，XML 只改前缀与声明段；
   - 直接 `staging/` + `wp_`（要 3 个实现 + 3 个 ACK + sponsor）→ 只有当我们手上有 phoc + 一个工具包补丁时再走；
   - 若维护者要绑 shell → `xdg-` 命名空间 + `stable/xdg-shell/xdg-shell.xml` 依赖。
4. **MR 文本**：commit message 用 §1 那段（不复制 #343 的论证）；MR 描述 ≤1200 字符，只写"问题 / 两条消息 / 不在范围的是什么 / 实现状态"；`!526` **先不提**（一提就把合并讨论引到别人未定的 MR 上），除非被问到。
5. **等谁**：agx（命名空间与状态单位）、RAOF（是否接受"锚定 surface"作为分歧点）、工具包维护者（GTK/Qt 挂点）。

---

## 10. 缺证 / 未解决

1. **命名空间归属**（`wp_` 管道 vs `xdg_` 窗口管理 vs `ext_` 兜底）——上游未表态，我们按 `wp_` 写，属**待裁决**。
2. **状态单位最终裁决**（per-surface vs per-toplevel）——我们已退到 per-surface，但 agx 的"等工具包意见"仍未兑现。
3. **`!526` 是否同一条线** —— 仍缺证（§7）。
4. **上游完整测试门未跑**（本机 scanner 1.24.0 < 1.25.0），只跑通了五种 `--strict` 模式 + 上游 `tests/scan.sh` + `-Dtests=false` 的 meson 注册。
5. **`intent` 与输入序列不可关联**是设计取舍而非缺陷，但若评审要求"动画跟手"，本协议无法满足（已明写移出范围）。
