# 外接键盘 ⇒ 输入法：语义层事实、上游现态、三条设计（r80 lane B，2026-12-11）

> 一句话：**不需要新语义**——`zphoc_device_state_v1` 的 `keyboard` 位（v2，2024-03 起）语义就是「接了物理键盘」，
> stevia 已在消费它，phosh 也已把它合进 `seat-capabilities`。缺的是三处收尾：stevia 一个策略档、
> phosh 一个枚举名 + 一处门、phoc 一个判据 bug（uinput 注入设备被算成物理键盘）。
> 本轮**只出上游件**：零设备写操作、零源码树改动、零外发。产物 `out/phosh-extkbd-r80/`。

## 0 数字先行

| 项 | 读数 |
|---|---|
| 事实条数（任务 1，file:line 逐条） | **34 条**（phoc 16 / stevia 11 / phosh 7） |
| 抓取的上游 issue+MR 总数 | **2 278** 条（phosh 1 360 issue + 267 MR；phoc 435 + 61；stevia 130 + 25），30 个 JSON 分页文件落 `out/phosh-extkbd-r80/api/` |
| 关键词命中 | 硬件/外接键盘 22 条（去重后**同问题 9 条**：phosh #358/#805/#1034/#657/#393、phoc #98/#91、stevia #37/#120）；`candidate`/候选栏 2 条（均无关）；`grab_keyboard` 1 条（= stevia #120，且**无任何 MR**） |
| 429 次数 | **0**（全程 `curl -6 --noproxy '*'`；notes 端点需认证，5 次 **401**，非 429） |
| 三方案一句话 | **A（IME 档位 + grab）** 是唯一能用现有协议闭环的落点；**C（phosh 显式状态）** 只对状态栏指示有意义、成本极低但替 IME 做不了决定；**B（协议 v3）** 现有位已够，**不做**，除非第二个 IME（squeekboard）也要用——它没有也不该引入 phoc 私有协议。 |

**时效性声明**：本机 `build/sync-*` 三棵树都早于上游 main 的 2026-12-04 stevia `1172fdce`
（"hw-tracker: Don't require phoc's device state protocol"）。凡与 main 有差异处，行号双列（sync / main）。

---

## 1 事实层：外接键盘 ⇒ 输入法 全链（file:line）

### 1.1 phoc（合成器）——检测与分发

| # | 事实 | 位置 | 当前行为 | 要支持用户场景还缺哪一环 |
|---|---|---|---|---|
| F1 | 协议定义 `keyboard` 能力位 = `4`，`since="2"`，接口版本 2 | `protocols/phoc-device-state-unstable-v1.xml:54`（`:28` 版本） | 语义写明「The device has a **hardware** keyboard attached」 | 无（语义已正确） |
| F2 | 该位来自 `phoc_seat_has_hw_keyboard()` | `src/device-state.c:419-420` | 每次 `seat_update_capabilities()` 重算 | 无 |
| F3 | 广播按 resource version 裁位 | `src/device-state.c:427-438`（`:432-436` 裁 `keyboard`） | v1 客户端收不到该位 | 无（版本兼容已有先例：新位就应这样加） |
| F4 | bind 时补发当前值 | `src/device-state.c:301-302` | 新客户端立刻拿到 | 无 |
| F5 | `phoc_seat_has_hw_keyboard()` 只看 `is_keyboard()` | `src/seat.c:1885-1898`（main `:1955-1968`） | 逐个数 `self->keyboards` | **缺**：不区分内核注入设备（见 F7） |
| F6 | `is_keyboard()` 先排除非 libinput | `src/input-device.c:315-319` | `zwp_virtual_keyboard_v1`（OSK 自身、wtype）→ FALSE | 无（这一关是 OSK 不自锁的原因） |
| F7 | 再判 `KEY_A`+`KEY_ENTER`+`KEY_SPACE` 或 udev `ID_INPUT_KEYBOARD` | `src/input-device.c:322-331`（函数体 `:304-345`） | **uinput 全键表设备两关都过** ⇒ 判成物理键盘 | **缺**：注入设备不是物理键盘（`ISSUE-phoc.md`） |
| F8 | `wl_seat` 能力面用另一套判据 | `src/seat.c:700-718`（非 libinput 直接 TRUE） | 虚拟键盘也算，seat 上有 KEYBOARD | 无（**刻意不动**：改它会把「无键盘 ⇒ 客户端 not active」类回归挖回来） |
| F9 | 热插拔两侧都收敛 | `src/seat.c:724-746`（`:742` 调 device-state）、`phoc_seat_add_device()` `:1063-1091`（`:1090`）、`on_keyboard_destroy()` `:792-800`（`:799`） | 插/拔各一次 `capabilities` 事件 | 无（时间线已在 r77 实测） |
| F10 | **IME grab 分发已实现** | `src/keyboard.c:367-387`（`phoc_keyboard_get_grab`）、`:436-446` | 有 grab ⇒ `wlr_input_method_keyboard_grab_v2_send_key()`；无 grab ⇒ `wlr_seat_keyboard_notify_key()`（`:447`） | **不缺 phoc 侧**：stevia 一 grab 就有键 |
| F11 | 修饰键同样走 grab | `src/keyboard.c:461-467` | 同上 | 无 |
| F12 | grab 建立/销毁回调 | `src/input-method-relay.c:157-169`（建立）、`:139-154`（销毁时回灌修饰键） | 转发给当前 active keyboard | 无 |
| F13 | grab 只在「非本源虚拟键盘」时跳过 | `src/keyboard.c:379-385` | 防止 IME 自己的虚拟键盘事件回灌 | 无 |
| F14 | **phoc 不在 text-input 失焦时限制/释放 grab** | `src/input-method-relay.c:342-349`（`:347` 只发 `wlr_input_method_v2_send_deactivate`） | grab 一旦建立就吃全部按键，直到 IME 自己释放 | **缺口（IME 侧责任）**：stevia 必须在 `deactivate` 时 release，否则无输入框时吞键（写进 `ISSUE-stevia.md`） |
| F15 | phoc 自己不对硬件键做 IMF 转发 | 同 F10/F12 | 只有 IME 主动 grab 才走 IMF | 无 |
| F16 | main 与 sync 在 F5/F7 上一致 | main `src/seat.c:1955-1968`、`src/input-device.c` 同判据 | uinput 仍算物理键盘 | 上游**至今未修** |

### 1.2 stevia（IME）——消费与展示

| # | 事实 | 位置 | 当前行为 | 缺哪一环 |
|---|---|---|---|---|
| F17 | 绑定 device-state 并已在消费 | `src/pos-hw-tracker.c:45-63`（`:54` 取 `CAPABILITY_KEYBOARD`；`pos-wayland.c` 侧绑定） | `has_hw_kb` + `g_debug("Device state capabilities: 0x%x")`（`:50`） | 无（**这正是可复用的现成链路**） |
| F18 | `allow_active` 语义 = 有物理键盘就不展开 | `src/pos-hw-tracker.c:189-199`（main `:194-202`） | `ignore_hw_kb ? TRUE : !has_hw_kb` | **缺档位**：只有「全隐 / 全显」两态，没有「只留候选栏」 |
| F19 | 该语义的落点 = `active → surface-visible` 的 transform | `src/pos-app.c:173-199`（`:191` 读 `allow_active`）、绑定 `:301-307` | 有物理键盘 ⇒ 表面不可见 | 同上 |
| F20 | 热插拔重校验 | `src/pos-app.c:316-318`（`notify::allow-active` → `g_object_notify(im,"active")`） | 一帧内重算 | 无 |
| F21 | **没有 grab** | `grep -c grab_keyboard src/ = 0`（main 同）；listener 表 `src/pos-input-method.c:229` 只有 `.activate` 等 | 硬件键永远不进 IMF（= T118 4a） | **缺**：`zwp_input_method_v2.grab_keyboard` + 虚拟键盘转发（= 上游 #120） |
| F22 | `handle_activate` 只置状态 | `src/pos-input-method.c:89-110` | 不请求 grab | 同上 |
| F23 | 只绑 `zwp_input_method_manager_v2` v1 | `src/pos-wayland.c:71-73` | 协议可用 | 无 |
| F24 | 设置面只有 `ignore-hw-keyboards` | `data/mobi.phosh.osk.gschema.xml:31`（main；本机 sync 同键） | 布尔 | **缺**：`completion-bar` 档（`grep -c candidate` 上游 schema = **0**） |
| F25 | 候选栏与键盘是**兄弟**，可单独留 | `src/ui/input-surface.ui:17`（`PosCompletionBar`）、`:24`（`PosShortcutsBar`）、`:32`（`HdyDeck`） | 三者同在一个 vertical box | 无（结构允许「只留一栏」） |
| F26 | exclusive-zone 跟高度走，键盘有 min-height 地板 | `src/pos-input-surface.c:1941-1965`（地板 `:1952`、`set_size`/`set_exclusive_zone` `:1955-1958`） | 键盘高 = 地板高 | **缺**：候选栏档要摘掉地板（r72 已证明能画） |
| F27 | 候选栏内容的开关 | `src/pos-completion-bar.c:328`（`set_completions`） | 由 completer 喂 | 边角：completer 不活跃时表面会缩到近乎 0 高（`is_completer_active()` `src/pos-input-surface.c:2692-2712` 要求 IM active） |

### 1.3 phosh（桌面）——状态与指示

| # | 事实 | 位置 | 当前行为 | 缺哪一环 |
|---|---|---|---|---|
| F28 | phosh 已接收并合并该位 | `src/phosh-wayland.c:234-249`（`DEVICE_STATE_SHIFT 8`，`:36-38`） | 写进 `seat-capabilities` 并发 notify | 无（数据已经在进程里） |
| F29 | **但没有枚举名** | `src/phosh-wayland.h:45-51` | 只有 POINTER(1<<0)/KEYBOARD(1<<1)/TOUCH(1<<2)/TABLET(1<<8)/LID(1<<9)；device-state keyboard 落在 `1<<10`，**无名字** | **缺**：一个枚举位（3 行） |
| F30 | `HW_KEYBOARD` 只来自 **静态 chassis** | `src/mode-manager.c:123-140` | `laptop`/`desktop` 才有；handset 永远没有 | **缺**：热插拔不更新 |
| F31 | 代码里写着这个 TODO | `src/mode-manager.h:54`：`/* TODO: Use phoc-device-state for keyboard detection */` | —（上游 main 同） | **这正是本轮 C 方案要销的账** |
| F32 | `docked` 掩码**不含**键盘 | `src/mode-manager.h:55-57` | 手机 docked = 外显 + 指针 | 争议点（phosh #657 长期 open） |
| F33 | 语言指示器的门太窄 | `src/top-panel.c:399-421`：要 `phosh_shell_get_docked()` + sources≥2 + GDK KEYBOARD slave；文本只从 `type=="xkb"` 取（`:463-475`，非 xkb `goto out`） | 手机 + 外接键盘 ⇒ 永不显示 | **缺**：门换成「有物理键盘」（T118 4c） |
| F34 | phosh 的 OSK 控制面完全不看键盘 | `src/osk-manager.c:100-110`（`SetVisible`）、`:146-153`（availability）、`:171-181`（锁屏） | 只有这三处驱动 | 若走 C 的 D-Bus 面，这是落点；但**替 IME 决定形态**不合适（见 §3） |

---

## 2 上游现态（三问）

**抓取法**：`curl -6 --noproxy '*'`，`timeout -k 5 30`；三仓 issue+MR 全量分页（30 文件 / 2 278 条）落
`out/phosh-extkbd-r80/api/`，本地 grep 判定。**429 = 0**；`…/issues/<iid>/notes` 需认证（5 次 401），
故「关闭理由」一律按 commit 归属推断并标注。

### Q1 上游是否已有「外接键盘时只留候选栏 / 硬件键走 IME」的 issue/MR？

**「只留候选栏」这一形态：没有。** 「有外接键盘就别弹 OSK」这一诉求：**有五条，且其中两条已由上游实现**。

| 条目 | 状态 | 与本题关系 |
|---|---|---|
| phosh #358（2020-09，closed） | 最早报告，「外接键盘仍弹 OSK」 | 同问题，docked 场景 |
| phosh #805（2022-07，closed） | 「非 docked 时也别自动弹，但要保留手动开关」 | 同问题，**已含「不要全隐」的意思**，但没提候选栏 |
| phosh #1034（2024-02，closed 2024-03） | 「蓝牙键盘时自动关 OSK」 | 同问题；关闭时点 ≈ stevia `a3f37cf7`/`5deda2a9`（2024-03-14） |
| phosh #657（2021-11，**open**） | 「docked 判定要算物理键盘」 | 同问题，对应 `mode-manager.h:54` TODO |
| phosh #393（2020-10，**open**） | 「平板上检测物理键盘」 | 同问题（检测面） |
| phoc #98（2019-11，closed **2024-03-13**） | 「检测物理键盘」 | **同问题同修法已完成**：commit `889d0812`「protocols/device-state: Add keyboard capability」，`Part-of: !542` |
| phoc #91（2019-10，open） | 「考虑用 IMF 输入文本」 | 硬件键进 IMF 的合成器侧意愿条目 |
| stevia #37（2024-03，closed） | 「有全布局硬件键盘时别显示 OSK」 | **同问题同修法已完成**：`a3f37cf7`（跟踪 + `allow_active`）+ `5deda2a9`（`ignore-hw-keyboards`） |
| **stevia #120**（2026-10-26，**open**） | 「Handle `zwp_input_method_keyboard_grab_v2`」原文仅一句：「Could be useful for mixed OSK / hardware keyboard szenario」 | **同问题不同修法**：这是「硬件键进 IMF」的唯一上游入口，**没有任何 MR 在实现**（11 个 open MR 全列过） |

⇒ 结论：**「全部隐藏」的半边上游已做完（2024-03）；「只留候选栏」这半边既无 issue 也无 MR；「硬件键进 IMF」有 issue（#120）无 MR。**

### Q2 硬件键进 IMF 的正解是不是 IME 主动 grab？phoc 是否已实现、stevia 为何不 grab？

**是，正解就是 `zwp_input_method_keyboard_grab_v2`，且 phoc 侧已经完整实现。**

- phoc 已有 grab 分发（F10/F11/F12/F13：`src/keyboard.c:367-387,436-446,461-467`、
  `src/input-method-relay.c:139-169`），拿到 grab 后硬件键与修饰键全部改投 IME，
  IME 再用 `zwp_virtual_keyboard_v1` 把非修饰键转发给客户端——这是 wlroots/GNOME 的通行做法。
- **stevia 不 grab 的原因是「没实现」，不是「被 phoc 挡住」**：`grep -c grab_keyboard src/ = 0`（本机 sync 与 main 皆然），
  listener 表无该事件（`src/pos-input-method.c:229`）。对应上游 #120 仍 open。
- **一个必须写进设计的前提**（F14）：phoc 在 text-input `deactivate` 时**不释放也不限制** grab
  （`src/input-method-relay.c:342-349` 只发 `deactivate`），所以 grab 的生命周期必须由 IME 自己管：
  `deactivate` / 失焦即 release，否则「没有输入框时全键盘被吞」。这是 A 方案最容易出错的面。

### Q3 是否需要新语义？

**核心场景不需要。** 逐条看现有 `zphoc_device_state_v1` KEYBOARD 位覆盖到什么程度、不足在哪：

| 可能的「不足」 | 是否真不足 | 判据 |
|---|---|---|
| 物理 vs 虚拟 | **够**（但要修 bug） | 非 libinput 的虚拟键盘已被 `input-device.c:315-319` 排除；**uinput 注入设备漏了**（F7）——这是判据 bug，不是语义缺位 |
| 热插拔 | **够** | 插/拔各一次 `capabilities` 事件（F9），stevia 侧 `notify::allow-active` 已重算（F20） |
| 桌面级策略 / 状态栏跨进程 | **语义够、消费侧缺** | phosh 已把位合进 `seat-capabilities`（F28），只差枚举名（F29）与门（F33）；跨进程面（D-Bus 给别的 IME）才需要新接口 |
| `wl_seat` 太粗 | **是，但已被本协议绕过** | `seat.c:700-718` 对非 libinput 直接 TRUE（F8）；device-state 位就是为绕开它而加的（phoc #98 原文即「we likely need some protocol to announce 'full physical keyboard availability'」） |
| 一个位表达不了「外接 vs 内置」 | 真实但**不是本需求的阻塞** | 上游 `ignore-hw-keyboards`（`5deda2a9`）自己也把所有物理键盘当一类；分设备类属于新需求，等出现第二个消费方再谈 |
| 只有 phoc 客户端能用 | 真实 | squeekboard 仓库 342 个路径只有 IM-v2 / text-input-v3 / virtual-keyboard-v1 / layer-shell（无 device-state）⇒ 换 IME 就得走 phosh 的状态面 |

**落点判断**：
- 若目标是「本机/本 IME 的候选栏形态」⇒ **stevia**（A），零协议改动。
- 若目标是「任意 IME + 状态栏」⇒ **phosh**（C）出一份显式状态；**这是唯一需要评审新接口的地方**（`phosh_private` 或 D-Bus），
  但**不必碰 phoc 协议**——phosh 已经有那位数据。
- **协议（B）不必动**；真要动（per-device、设备类）应走 `zphoc_device_state_v1` v3 + 按 version 裁位（`device-state.c:432-436` 已有范式）。

**版本与兼容怎么走**：新位/新事件只能「加」不能改；接口名带 `unstable-v1` 的就在同接口内 bump `version`，
老客户端按 `wl_resource_get_version()` 裁（F3 是现成范例）；**不要**改 `wl_seat` 能力面语义。

---

## 3 三条设计（详细补丁计划见 `out/phosh-extkbd-r80/MR-PLAN.md`）

| | A（IME 层） | B（协议/合成器） | C（桌面层） |
|---|---|---|---|
| 改谁 | stevia | phoc + 全部消费方 | phosh |
| 改多少 | 档位 ≈120 行；grab 300–500 行 | 协议 v3 + phoc ≈150 行 + 两处适配 | ≈40 行（走 D-Bus 再加 ~80） |
| 兼容性 | 新键默认 = 现行为；旧键留 alias；不改协议 | 必须 bump 版本；老客户端不受影响但新语义只对 phoc 客户端有效 | 纯加枚举位；`docked` 是否扩义要问维护者 |
| 热插拔 | 已通（F9→F17→F20） | 同一事件链，无额外收益 | 已通（F28/F30 的监听 `mode-manager.c:316-318`） |
| 误判面 | ydotool uinput（必然踩）、wtype/自身虚拟键盘（已排除）、**grab 吞键**（F14） | 把 sysfs 判据搬进协议，收口更难 | 同 A 的来源；phosh 只能做指示，不能替 IME 决定画什么 |
| 落地顺序 | 档位 → grab(#120) | 仅推翻条件 3 成立时 | 并行 |

**推荐 = A 为主 + C 并行做指示器 + phoc 只修判据 bug，B 不做。**
**推翻条件**：① 上游反对 IME 侧「只留候选栏」形态 ⇒ 退 C 并先解跨进程协商；② grab 无法安全释放 ⇒ 硬件键永不进 IMF，
A 的第一档退化为英文词补全小特性；③ 第二个 IME（squeekboard）也要同一能力 ⇒ B/C 的 D-Bus 面变成必需，A 要重做成消费 C 的状态；
④ phoc 判据 bug 不被接受 ⇒ 任何自动策略都不可靠，只能退回手动开关（今天的样子）。

---

## 4 未做与原因

1. **上游 issue/MR 的评论内容（关闭理由）没读到**：`GET /issues/<iid>/notes` 需认证（5 次 401），
   GitLab `work_items` 页是前端渲染（`web_fetch`/`curl` 都只拿到描述）。关闭理由改由 commit 归属证据支撑
   （`889d0812` 日期 = phoc #98 最后更新日；stevia `a3f37cf7` 的 `Closes:` 直指 #37），**标注为推断**。
2. **`ignore-hw-keyboards` 是否在本机生效没实测**（设备不可用）；r77 已有只读读数列出相反结论
   （本机因 ydotool 恒真），本轮不重做。
3. **蓝牙键盘 syspath 前缀未真机验证**（沿用 r77 R2 的残余风险）。
4. **没提交流程细节**（fork / 分支名 / DCO）：与 r80 其它 lane 的上游投递口径一致，落地时按 `.pi/AGENT-OPS.md §7` 走。
5. **三条草案都没编译**：`ISSUE-*.md`/`MR-PLAN.md` 是文字件，不含可 apply 的 patch；按裁决不新增下游补丁。

## 5 残余风险

- R1：`grab` 方案的核心风险（吞键）**只在设计层论证**，没有上游实现可对照；一旦 #120 的实现方式与维护者预期不同（例如
  要求 wlroots 侧支持「按焦点自动释放」），A 的第二阶段要重估。
- R2：`completion-bar` 档在没有 grab 时**可能几乎无内容**（F27），若先合第一档，用户可能感知为「键盘没了、候选也没有」；
  建议第一档的 schema 默认值保持 `ignore`，且 issue 里显式写明该限制（`ISSUE-stevia.md` 已写）。
- R3：phosh 的 `docked` 语义若被本 MR 顺手改掉，会与 phosh #657 的既有讨论冲突 ⇒ `MR-PLAN` 里刻意只加枚举位、不动 `docked`。

## 6 下一步

1. 把 `out/phosh-extkbd-r80/ISSUE-phoc.md` 当**先问后提**的 bug 报告：它决定 A/C 的可靠性，且改动面最小、最无争议。
2. `ISSUE-stevia.md` 先只发「问卷式」提案（档位命名 + 是否接受 `completion-bar` 形态），拿到 Guido 表态再写 MR。
3. `ISSUE-phosh.md` 与 phosh #657 挂钩（在 #657 里先问「`docked` 是否纳入键盘」，再决定是改 `docked` 还是新加标志）。
4. 若维护者要求「先有用例」：phoc 那枚 bugfix 可以配一条 `meson test`（伪造 uinput syspath 的单测），stevia 档位可配
   `installed-tests` 的 gsettings 默认值断言。
