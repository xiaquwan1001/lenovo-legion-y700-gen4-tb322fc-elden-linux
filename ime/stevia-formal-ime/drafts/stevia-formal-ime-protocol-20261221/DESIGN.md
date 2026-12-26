# 正式中文输入法（IME）协议与设计草案 —— 替代 pipe completer 实验路线

> 状态：**未发出的设计草案**（2026-12-21）。不含源码补丁；不含外发物。
> 依据与只读来源见 `README.md`；协议正文见 `PROTOCOL.md`；最小 IDL 见 `mobi.phosh.osk.Completer1.xml`。
> 术语：**IM** = 输入法（input method）；**引擎** = 真正做拼音/选词/组词的外部进程；
> **completer** = stevia 里的一类可插拔补全后端（`PosCompleter` 接口）；**IMF** = `zwp_input_method_v2`。

## 1. 问题定义

### 1.1 为什么 `pipe` completer 不是协议

`pipe` 的契约只有一句话（`doc/phosh-osk-stevia.rst:177-185`、`data/mobi.phosh.osk.gschema.xml:122-131`）：
stdin 收一条 preedit，stdout 吐换行分隔候选；`examples/pipe-completer-demo.sh` 的示范是 `sed`/`tr`。
它是**单向、一次性、无会话状态、无错误通道、无请求类型**的 stdio 约定：

- 没有「键」的概念：`pos_completer_add_preedit()`（`src/pos-completer.c:453`）在 completer 看到键之前
  就把空格/标点当分隔符提交、把 `1`–`9` 追加进 preedit、把 `KEY_BACKSPACE` 退一个 UTF-8 字符
  （`src/pos-completer.c:460-483`）。引擎无法区分「空格=选首选」和「空格=字面空格」。
- 没有「选词」事件：点候选走 `on_completion_selected()`（`src/pos-input-surface.c:443-468`），
  默认拼成 `"%s "`（第 458 行）再 `commit_string`，CJK 候选必带尾空格；除非 completer 自己实现
  `PosCompleter::set_selected`（`src/pos-completer.h:61-70`）接管——而 pipe 没有这条通路。
- 没有「周围文本/输入上下文」：`PosCompleterInterface` 已有 `set_surrounding_text`、`set_language`、
  `learn_accepted`、`lookup_completion`、`set_selected`、`toggle_mode`、`get_base_layout`
  （`src/pos-completer.h:44-88`），`PosInputSurface` 也已经把 surrounding text / purpose / hint 送到
  completer（`src/pos-input-surface.c:1539-1560`、`1495`、`1521`），但 pipe 只实现了 4 个方法
  （`get_name/feed_symbol/get_preedit/set_preedit`，见 `src/completers/pos-completer-pipe.c:378-384`）。
- 没有版本、能力协商、超时/错误语义、并发/乱序语义；每键现 spawn 一次进程并「杀掉慢的」
  （`src/completers/pos-completer-pipe.c:350-372`），没有可供多轮组词驻留的状态。
- 定位是实验：`pipe` 在 stevia 文档里被称为「按需试各种补全模式、不必改 stevia」的试验口
  （`doc/phosh-osk-stevia.rst:177-196`），维护者口径一致：**「The pipe completer is for experimentation
  only. Is it not meant for actual use, everything else would need a more complete protocol, see e.g. #57」**
  （guidog 2026-12-20，stevia #131）。

因此 2026-12-20 的补丁（`\x1f` 控制行 + `selection` schema 开关，见 `reports/ime-pipe-selection-protocol-20261220.md`）
虽然自洽、离线可测、默认不改旧行为，但它是**给实验口加暗号**：U+001F 控制行、schema 布尔门控
都不是上游想要的形状，正确做法是像 #57 那样定义一条真正的 completer 契约。该补丁**不投、留档**。

### 1.2 为什么「实验件不可日用」

| 缺口 | 用户可见后果 | 代码位置（只读现查，`main` `2160702a`） |
|---|---|---|
| 空格被 stevia 抢走 | CJK 选首选上屏带上尾空格；无法「选词即上屏」 | `src/pos-completer.c:453-486` |
| 数字 `1`–`9` 进 preedit | 无法数字选词 | 同上 |
| `KEY_BACKSPACE` 先退一个 UTF-8 字符 | 无法「退一个音节」 | `src/pos-completer.c:460-465` |
| 点候选固定 `"%s "` | 点选的 CJK 候选同样带空格 | `src/pos-input-surface.c:452-461` |
| 无 surrounding text / 语言 / 上下文 | 无法做基于上下文/词频/语言的候选与续词 | pipe 未实现这些 vtable 项 |
| 每次按键 spawn/force-exit | 首键延迟、无跨键状态（无长句组词、无用户词典学习） | `src/completers/pos-completer-pipe.c:350-372` |
| 无错误/超时/能力协商 | 引擎缺失或慢时只有 `g_warning`，无降级语义 | `src/completers/pos-completer-pipe.c:363-372` |
| gschema 是 `default='cat'` | 「真实用」的引擎必须被写成一条 executable 路径，无服务生命周期 | `data/mobi.phosh.osk.gschema.xml:122-131` |

> 附注：上游已有 in-tree 的 `uim` completer（`src/completers/pos-completer-uim.c`，README 写「experimental
> input of Chinese and Japanese using uim」），说明「亚洲语言」不是不能做，而是维护者希望走**正规 completer
> 契约**；#57 明确要求「generic completer……从 D-Bus 服务取补全，与 pipe 不同，可支持 surrounding text，
> 引擎可用任意语言实现」。本草案就是把 #57 展开成可讨论的协议。

## 2. 职责边界

| 层 | 组件 | 负责 | 不负责 |
|---|---|---|---|
| 应用/文本输入 | 任意应用 | text-input-v3 客户端语义；给 surrounding_text / content_type；渲染 preedit/commit | IME 逻辑、候选 |
| 合成器 | phoc | text-input-v3 ↔ input-method-v2 中继；焦点/激活；OSK 显隐；`grab_keyboard` | 候选、选词、语言策略 |
| 输入法宿主 | stevia（`PosInputSurface` + `PosInputMethod` + completer 框架） | 唯一的 IMF 客户端；把 preedit/commit/delete_surrounding 按 IMF 规则提交；完成条 UI；**键的分发裁决**（谁吃这个键）；上下文（language/purpose/hint/surrounding_text）采集；超时/降级/清理；隐私策略（是否把 surrounding text 交给引擎） | 拼音/词库/语言模型；不内置某语言引擎（继续用 completer 插拔） |
| 补全后端（本草案新增的一类） | 外部**引擎**（任意语言，独立进程，D-Bus 服务） | 组词状态、候选生成、选词与上屏文本裁决、退格退化、用户词典学习、引擎自身配置/启动 | 不直接碰 Wayland/IMF；不写应用；不决定 OSK 布局；不知道 UI 细节 |
| 可选 | phoc input-popup（#77） | 未来若引擎要自绘候选窗 | 本草案最小面不需要（复用完成条） |

一句话：**IMF 语义归 stevia/phoc，输入法语义归外部引擎，两者之间用一条有状态、可协商、可失败的协议连起来**；
不新增 Wayland 协议层概念（见 §4）。

## 3. 生命周期（状态机）

触发点按现有代码（`main` `2160702a`）列出，便于映射：

1. **会话/上下文建立**（`notify::active`、`notify::purpose`、`notify::hint`、`notify::language`；
   `pos-input-surface.c:1489-1534`、`1566-1584`、`981-1013`）
   - stevia → 引擎：`GetCapabilities()`（一次性/换引擎时）、`SetContext(lang, region, purpose, hints)`。
   - 只有 `purpose == normal` 且 `completion` 条件满足才有 completer 活跃（`pos-input-surface.c:2580`
     `pos_input_method_get_purpose(self->input_method) == POS_INPUT_METHOD_PURPOSE_NORMAL`）。
2. **周围文本**（`notify::surrounding-text`，`pos-input-surface.c:1539-1560`）
   - stevia → 引擎：`SetSurroundingText(text, cursor, anchor)`，字段语义与 `zwp_input_method_v2.surrounding_text`
     事件完全一致（`protocol/input-method-unstable-v2.xml:111-146`：字节偏移、preedit 用光标占位、≤4000 字节）。
   - 仅在引擎声明 `surrounding-text` 能力、且不在 sensitive-data hint 下发送（见 §6）。
3. **键入 / 组词中（preedit）**（`pos_input_surface_submit_symbol`，`pos-input-surface.c:591-637`，第 619 行调
   `feed_symbol`）
   - stevia → 引擎：`Process(serial, symbol, preedit)`；`symbol` 就是现有 `feed_symbol()` 看到的同一个字符串
     （可打印 UTF-8 文本，或 `KEY_BACKSPACE`/`KEY_ENTER` 之类）；`preedit` 是当前编辑串。
   - 引擎 → stevia：`handled`、可选 `preedit`、`candidates`、可选 `commit`。
   - `handled=true`：stevia 不再走默认路径（不拼空格、不追加数字、不退字符）；`handled=false`：
     按今日默认语义处理该键（不丢键）。
   - preedit 变化经 `pos_input_method_send_preedit()`（`pos-input-surface.c:481-495`）下发，候选进完成条
     （`pos-input-surface.c:498-506`）。
4. **候选列表**（每次 `Process` / `Select` 的应答；UI 层沿用 `pos_completion_bar_set_completions`）
5. **选词 / 上屏（selection & commit）**
   - 键选（空格/数字）：走 `Process` 由引擎自行裁决（不再由 stevia 猜）。
   - 点选：`on_completion_selected()`（`pos-input-surface.c:443-468`）→ 若 completer 实现 `set_selected`
     则不再走默认 `"%s "` → 本协议映射为 `Select(serial, index)`。
   - 上屏：结果里的 `commit` 经 `commit-string(before/after)` 信号（`pos-completer.c:150-165`）→
     `pos_input_method_send_string()`（`pos-input-method.c:521`）+ 可选 `delete_surrounding_text`
     （`pos-input-method.c:557`）；随后 preedit 置空。
6. **取消/放弃（cancel/reset）**
   - 失焦/IMF 去活（`on_im_active_changed`）、切布局（`select_layout_change_state`）、进光标模式/非键盘模式
     （`on_osk_mode_changed`、`pos_input_surface_submit_current_preedit`，`pos-input-surface.c:535-550`）、
     粘贴（`clipboard_paste_activated`）等既有「提交当前 preedit」点：
     **现有行为**是把 preedit 原样提交（不丢用户已敲的键）。
   - 本协议：stevia 先按现有行为处理（原样提交），再 `Reset()` 通知引擎清状态；`Reset()` 幂等。
7. **引擎不可用/超时/崩溃**
   - 超时、错误应答、服务名消失（`g_bus_watch_name`）：本次 `Process` 视同 `handled=false`，**键照常作为字面
     输入处理**，preedit 以用户实际敲的文本为准（无损）；引擎恢复后自动重新 `GetCapabilities`+`SetContext`。
8. **并发/乱序**
   - stevia 同一时刻只保留一个 in-flight 请求；新键到来先递增 `serial`，旧 serial 的应答丢弃
     （对应当前「杀掉慢 pipe」的语义，但不再杀进程）。

## 4. 与既有协议 / issue 的关系（不重复造轮子）

- **text-input-v3（应用 ↔ 合成器）**：定义 preedit_string / commit_string / delete_surrounding_text /
  surrounding_text / content_type / done。草案不改它，也不要求应用做任何事。
- **input-method-unstable-v2（合成器 ↔ IM，stevia 是唯一 IM 客户端）**：已是「应用侧完整语义」的
  Wayland 层协议（`protocol/input-method-unstable-v2.xml`）。本草案**逐字复用它已有概念**：
  `surrounding_text(text, cursor, anchor)`、`content_type(hint, purpose)`、preedit 的字节长度/4000 字节上限、
  `commit` 双缓冲语义（由 stevia 承担，对引擎不可见）。
- **结论：不需要新的 Wayland 协议**。completer ↔ 引擎的边界在 IM 客户端内部，属于进程间 API 而非
  Wayland 线协议；再立一个 Wayland 协议只会多一层 relay 而且没有消费者。
  仅当「引擎要变成独立 IM 客户端、不要 stevia 做宿主」时才需要协议层工作——那时现成的就是
  input-method-v2（配 phoc 的 relay、`#77` popup）而不是新协议。若维护者偏好 Wayland 层命名（`xx_`/`wp_`
  前缀在 wayland-protocols 里均需上游定），见 `PROTOCOL.md` §7 的备选说明。
- **stevia #57「Add a 'DBus' completer」**（guidog，2025-05-02，open，`helpwanted`）：本草案即 #57 的展开——
  一个 `PosCompleter` 的 D-Bus 实现 + 一条可讨论的接口；#57 只写了方向（generic、D-Bus、可带 surrounding
  text、任意语言），没写形状。本草案的所有命名/字段都标注为**待上游定**。
- **stevia 既有 completer 框架**：新增的是「一种 completer 实现」，实现既有 `PosCompleter` vtable
  （`src/pos-completer.h:44-88`），沿用 `src/pos-completer-manager.c`、`PosCompleterBase`
  （`src/pos-completer-base.h`）与现有 gsettings 结构（`mobi.phosh.osk.Completers` /
  `mobi.phosh.osk.Completers.<X>`），不改 pipe/fzf/hunspell/presage/varnam/uim。
- **相关但有别的问题（不并入最小面）**：`#109`（中文候选列表要能展开/翻页）、`#20`（一屏放不下更多词）、
  `#23`（学词入库）、`#29`（查询可用 completer）、`#28`（completer 做成可加载模块）、`#32`（completer 串联）、
  `#38`/`#30`（自动空格/标点）、`#48`（按需候选键）、`#119`（外部客户端无法让 stevia 提交 preedit，
  需要 `sm.puri.OSK0.CommitPreedit()` 或等价物——与本协议不同层，但同一生命周期表里可以一起看）、
  `#108`/`#113`（中文/日文质量与 uim 体验）。本草案的应答里给候选留了 `label/comment` 字段，
  是为这些 issue 留口，但**最小可用面只要求 `text`**。

## 5. 可用性（用户体验目标与约束）

- **不丢键**：任何引擎故障、超时、畸形应答，都退化为「字面输入」，不吞字、不重复上屏。
- **首键不卡**：单请求/单应答、异步 GDBus 调用；不做同步阻塞；超时界待实测后与维护者定（见 §8）。
- **可预期**：空格/数字/退格/点选的行为由引擎显式声明（`handled` + 结果字段），不用暗号字符。
- **可插拔**：引擎任何语言、任何框架、独立生命周期；stevia 启动时若服务不在，不报错、只降级并继续 watch。
- **默认不变**：不配置新 completer 时，现有选择逻辑（`Completers default` 空值由 OSK 自选）与 `cat` 行为不变。
- **可选能力**：`GetCapabilities` 声明是否支持 surrounding text、是否自组词（`composes`，替代此前
  `composes_by_itself` 的思路，但仍需 stevia 侧「保持活跃」判定，见 §8/Q5）。
- **延迟/吞吐**：每键一次 D-Bus 往返；本地会话总线量级为亚毫秒到毫秒，但是否满足 CJK 快速连打**未实测**
  （本轮零设备、未运行 stevia）——标为未证项。

## 6. 安全与隐私

- **同用户信任边界**：session bus 上的服务与 `Completers.Pipe command` 同级（用户自己配置的可执行/服务）；
  stevia 不做沙箱，但**只投递**到用户显式配置的 bus name，且只发用户已键入内容 + 上下文。
- **输入卫生**：引擎应答中的 `commit`/`preedit`/候选文本按 IMF 限额截断（4000 字节）并拒绝含控制字符
  （U+0000–U+001F、U+007F）的串；畸形字典项忽略而非崩溃；引擎给出的文本不具备任何特权（与虚拟键盘同级）。
- **隐私（最小披露）**：
  - surrounding text 是敏感数据；**仅当引擎在 `GetCapabilities` 声明 `surrounding-text` 且输入上下文不带
    `SENSITIVE_DATA` hint 时发送**（stevia 已有该 hint 处理：`pos-input-surface.c:1514-1528`）。
  - `purpose != normal`（密码/终端等）时 completer 本来就不活跃（`pos-input-surface.c:2580`），保持一致。
  - 不记录 preedit/surrounding text 到日志（默认 `g_debug` 也不打正文，只打长度/计数）。
  - 不联网；引擎本身是否联网不在 stevia 控制范围（引擎自担，文档写清）。
- **未做（明确不在最小面）**：flatpak/portal 沙箱代理、签名/鉴权、引擎身份校验（如何确认 bus name 所有者
  是预期服务：由配置与用户自行保证，文档注明风险）。

## 7. 兼容与分阶段落地

| 阶段 | 内容 | 上游动作 | 判据（可离线） |
|---|---|---|---|
| **P0（本目录）** | 设计 + 协议 + 最小 XML | 只到 #57 里发设计草图问形状（**未发**，等用户裁决） | 文档自洽；不引用本机路径；查重跑过 |
| **P1（最小可用）** | stevia 新增 `PosCompleterDbus`（新 schema 键给 bus name，如 `mobi.phosh.osk.Completers.DBus bus-name`）；实现 `GetCapabilities/SetContext/SetSurroundingText/Process/Select/Reset`；`composes` 能力；超时/降级；`tests/` 里用 mock 服务做 GTest（对齐 `tests/test-completer*.c` 现有形态） | 先 issue 表态（#57）再 MR；代码归 `armlinux-phosh` 的 stevia 构建线 | 单测：mock 服务 3 类响应（正常/超时/畸形）+ 旧 completer 回归；`meson test` |
| **P2（体验补齐）** | 候选 `label/comment` 与完成条展示、翻页/展开（#109/#20）、学词（#23）、query 可用（#29）、串联（#32）、自动空格策略（#38/#30）、模式切换（#48） | 按维护者节奏逐步 | 各 issue 各自判据 |
| **P3（可选）** | 引擎自绘候选窗（phoc #77 popup）或独立 IM 客户端路线（现成 input-method-v2） | 先协议层概念 | — |

兼容性约束：
- 不改 `pipe`（含不投 2026-12-20 补丁）；不改 `Completers` 既有键默认值；不改 `PosCompleter` 既有方法语义；
  P1 允许给 `PosCompleter` 加**可选** vtable 项（能力/自组词/候选元数据），null 时行为同今日。
- 不碰 `PosInputSurface` 里 purpose/hint 门控、`completion-mode` 语义、`uim` 路径。

## 8. 明确未证 / 待维护者裁决

未证（本轮零设备、未运行 stevia、只读源码与 issue）：
- U1 每键一次 D-Bus 往返的实机延迟与连打手感（无测量）。
- U2 目标引擎（本地中文候选引擎）改成 D-Bus 服务后的驻留内存/启动顺序（未做）。
- U3 `PosInputSurface` 的既有提交点（切布局/光标模式/粘贴/隐藏）在「引擎接管 preedit」后是否都需要
  `Reset()`，只做了代码走读，未实测。
- U4 #131 里 guidog 所说「more complete protocol」的确切范围只在 #57 描述里有依据（#57 无评论；GitLab
  notes API 未认证读不到，页面抓取也无评论）。
- U5 stevia 的 `tests/` 里是否已有 GDBus mock 范式（`tests/test-completer*.c` 未逐一读）。

待维护者裁决（写成问题，不在草案里替上游决定）：
- Q1 落点：按 #57 做 D-Bus completer（本草案），还是入树引擎（`uim` 先例）/可加载模块（#28）？
- Q2 形状：请求/应答（`Process`）vs 事件流（信号 + 序列号）？是否接受 `a{sv}` 这类可扩展字典参数？
- Q3 命名：服务名、对象路径、接口名、错误名（`mobi.phosh.osk.Completer1.xml` 内全是占位）。
- Q4 选词通路：点选用 `Select(index)` 还是「合成一个 symbol 交给 `Process`」？
- Q5 「自组词保持活跃」（`composes`）是能力位还是由引擎第一次应答的 preedit 隐式推断？
- Q6 自动空格/标点的决定权归引擎还是 stevia 全局策略（#38/#30）？
- Q7 超时值与「超时即字面输入」是否可接受；是否需要取消（cancel）请求。
- Q8 是否需要 P1 就带 `Learn`（#23）与候选 `label/comment`（#109）。

## 9. 明确不做

- 不投 pipe 协议补丁（`patches-userland/zh-ime-pipe-selection-20261220/` 留档）。
- 不在本仓新增 stevia 源码补丁（源码/MR 台账归 `armlinux-phosh`）。
- 不新立 Wayland 协议（除非维护者明确要求，见 §4）。
- 不把某语言引擎/词库/设备配置写进协议或上游件。
- 不发送任何外发消息（issue 评论、MR、邮件）。
