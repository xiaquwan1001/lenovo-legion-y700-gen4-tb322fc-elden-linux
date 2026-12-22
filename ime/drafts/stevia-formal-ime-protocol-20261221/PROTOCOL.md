# PROTOCOL 草案 —— stevia ⇄ 外部 IME 引擎（D-Bus，名称待上游定）

> 状态：**未发出**；名称/字段全部为占位，**待上游维护者定**。
> 宿主：`phosh-osk-stevia`（`main` `2160702a`，2026-12-20）。依据与讨论见 `DESIGN.md`。
> 最小 IDL：`mobi.phosh.osk.Completer1.xml`（文件名/接口名/service 名均为占位）。
> 对应上游 issue：`World/Phosh/stevia#57`（Add a "DBus" completer，guidog，open，helpwanted）。

## 1. 定位与前提

- 这是 **IM 客户端（stevia）↔ 补全引擎** 的进程间契约，**不是** Wayland 协议：
  `text-input-v3`（应用↔合成器）与 `input-method-unstable-v2`（合成器↔stevia）已定义全部对外语义，
  stevia 负责把本契约的请求/应答翻译成 `set_preedit_string` / `commit_string` /
  `delete_surrounding_text` / `commit`。
- 引擎是**独立进程、任意语言**的 D-Bus 服务；stevia 侧新增一种 completer 实现（复用 `PosCompleter` 接口、
  `PosCompleterManager`、现有 gsettings 结构）。不碰 `pipe`/`fzf`/`hunspell`/`presage`/`varnam`/`uim`。
- 一条服务 = 一个 completer 实例；是否启用由 gsettings（如 `mobi.phosh.osk.Completers` 的 `default`，
  配合新键给 service 名）决定，默认值不变。

## 2. 接口（最小参数面）

服务名（占位）：`mobi.phosh.osk.Completer1`（任意服务可拥有；由配置指定）
对象路径（占位）：`/mobi/phosh/osk/completer1`
接口（占位）：`mobi.phosh.osk.Completer1`

### 2.1 stevia → 引擎（方法）

| 方法 | 入参 | 出参 | 语义 |
|---|---|---|---|
| `GetCapabilities` | — | `a{sv}` | 键：`version`(u，本草案 =1)、`composes`(b)、`surrounding-text`(b)、`annotations`(b)。引擎启动/重连后读一次 |
| `SetContext` | `lang`(s)、`region`(s)、`purpose`(u)、`hints`(u) | — | 对应 IMF `content_type`(hint,purpose) 与语言；变化时发送 |
| `SetSurroundingText` | `text`(s)、`cursor`(u)、`anchor`(u) | — | 与 `zwp_input_method_v2.surrounding_text` 同义：光标周围文本（不含 preedit）、字节偏移、≤4000 字节。仅当引擎声明 `surrounding-text` 且非 sensitive 时发送 |
| `Process` | `serial`(u)、`symbol`(s)、`preedit`(s) | `serial`(u)、`handled`(b)、`result`(a{sv}) | **唯一的热路径**：`symbol` 为 stevia 现有的键符号串（可打印 UTF-8 文本如 `"n"`/`" "`/`"1"`，或 `KEY_BACKSPACE`/`KEY_ENTER` 等）；`symbol` 为 `""` 表示「只刷新当前 preedit 的候选」。`preedit` 是 stevia 当前编辑串（真相源） |
| `Select` | `serial`(u)、`index`(u) | `serial`(u)、`handled`(b)、`result`(a{sv}) | 点了第 `index` 个候选（对应 `PosCompleter::set_selected`）；`index` 指向上一次返回的 `candidates` |
| `Reset` | — | — | 放弃组合（失焦/去活/切布局/进光标模式/换 completer）。幂等；无应答 |

`result`（`a{sv}`，全可选，缺省 = 不变）：

| 键 | 类型 | 含义 |
|---|---|---|
| `preedit` | s | 新 preedit（`""` = 清空）；缺省 = 保持 stevia 当前值 |
| `candidates` | aa{sv} | 有序候选；每项键：`text`(s，必填，上屏文本)、`label`(s，显示，缺省同 `text`)、`comment`(s，可选注音/提示)。**P1 最小面只要求 `text`** |
| `commit` | s | 提交该文本（语义同 `commit_string`）；提交后 preedit 清空 |
| `delete-before` | u | 提交前删光标前 N 字节（对应 `delete_surrounding_text` 的 before） |
| `delete-after` | u | 提交前删光标后 N 字节 |

`handled`：`true` = stevia **不再**自行处理该 `symbol`（不追加、不按分隔符自动加空格、不退字符、不字面插入）；
`false` = 走今日默认语义（键不丢）。`Process("" )`/`Select` 的 `handled` 恒为 `false`（无键可吃）。

### 2.2 引擎 → stevia

最小面**没有信号**：全部结果走方法应答（一次请求一次应答，带 `serial`）。推迟到 P2：`StateChanged` 之类的
服务端推送（例如词典异步加载完再刷新候选）——需要时再单独立项，避免先背上顺序语义。

### 2.3 命名与版本

- 服务名、对象路径、接口名、错误名均为**占位**（`mobi.phosh.osk.*` 只沿用仓内 gschema 命名习惯，
  不代表上游已同意）；`xx_`/`wp_` 一类 Wayland 前缀若真要用，同样待上游定（见 §7）。
- 版本通过 `GetCapabilities().version` 协商；未知 `result` 键必须忽略（向前兼容）；新增方法/新必需键
  需提升 `version`，旧 stevia 视为未知即忽略。

## 3. 状态机

```
                 SetContext/SetSurroundingText
   [S0 Inactive] ----------------------------> [S1 Focused idle]
   (IM 去活 / purpose!=normal /                preedit="", 无候选
    completion-mode off / 服务不在)              |  ^
        ^                                       |  | Reset()（失焦/切布局/光标模式/换 completer）
        |                                       v  |
        |   Reset() + 降级                    [S2 Composing]
        +--------------------------------------  preedit!=""，候选可见
                 服务崩溃/超时/错误               |  ^
                                                 |  | Process(letter|backspace|space|digit) / Select
                                                 v  |
                                              [S3 Commit]
                                       delete* → commit_string → preedit="" → commit
                                                 |
                                                 +--> [S1]
```

规则：
- S1 里所有键入都经 `Process`；引擎回 `handled=false` 且无 `commit` 时，stevia 按默认输入、preedit 为空。
- S2 里 preedit 的显示/取消都由 stevia 负责下发到 IMF；引擎只改 `result.preedit`。
- 同刻最多 1 个 in-flight 请求；新请求递增 `serial`，旧 `serial` 的应答丢弃（不排队、不重放）。
- 超时/错误/服务消失：本次请求等同 `handled=false`，并记录（限频）日志；引擎回来自动重新
  `GetCapabilities` + `SetContext` + `SetSurroundingText`。
- 任何 stevia 既有的「提交当前 preedit」点（切布局、进光标/emoji/terminal、粘贴、隐藏等）保持现行为
  （原样提交已敲内容），然后 `Reset()`。

## 4. 错误与失败语义

- 引擎可返回任意 D-Bus 错误（建议域 `mobi.phosh.osk.Completer1.Error.*`，占位）；stevia **对任何错误一视同仁**：
  按 `handled=false` 处理、不限频刷屏、不崩、不清空用户已敲文本。
- 超时：stevia 侧异步调用超时（**默认值待定**，见 §6-Q7）→ 同上降级。
- 畸形应答（类型不符、超长文本、控制字符、非 UTF-8）：逐项丢弃，不崩；`commit` 需通过卫生检查
  （去/拒控制字符、≤4000 字节）后才下发 IMF。
- 服务未启动 / 名字无主：stevia 不视为错误（`g_bus_watch_name` 持续观察），completer 表现为不可用，
  键入照常走字面/默认路径。
- `Reset()` 无应答，不得失败依赖。

## 5. Why this shape（简短理由）

1. **复用 IMF 词汇**：`surrounding_text(text,cursor,anchor)`、`content_type(hint,purpose)`、4000 字节限额
   都直接取 `input-method-unstable-v2` 的定义 → 不需要新概念，也不需要新 Wayland 协议（DESIGN §4）。
2. **请求/应答而不是事件流**：一条热路径 `Process(serial, symbol, preedit)` 正好对上 stevia 现有
   `PosCompleter::feed_symbol()`（返回 `gboolean handled`）+ `preedit` 属性 + `commit-string` 信号；
   `serial` 取代「杀掉慢 pipe」的 supersede 语义，不需要引擎侧乱序处理。
3. **`handled` 与现有 vtable 同义**：新 completer 是 `PosCompleter` 的一个实现，不引入第二套分发逻辑。
4. **选词走 `Select` 而不是再造空格/数字暗号**：`PosCompleter::set_selected` 已经存在（`uim` 就在用，
   `pos-input-surface.c:460`），点选时默认的 `"%s "`（第 458 行）自然被绕过；键选由引擎在 `Process` 里裁决。
5. **`a{sv}` 结果字典**：加字段不破旧宿主；候选用 `aa{sv}` 给 `label/comment` 留口（#109/#20 后续），
   但 P1 只要求 `text`，所以最小实现很小。
6. **不做自动空格/标点策略**：由引擎在 `commit`/`preedit` 里决定（或 stevia 全局策略另行讨论，§6-Q6），
   避免把语言规则写进宿主。

## 6. 待上游定（对应 DESIGN §8）

Q1 落点（D-Bus completer / 入树引擎 / 可加载模块 #28）· Q2 请求-应答 vs 事件流 · Q3 命名（服务/接口/错误）·
Q4 点选通路（`Select` vs 合成 symbol）· Q5 `composes` 是能力位还是隐式 · Q6 自动空格决定权 · Q7 超时值与是否要 cancel ·
Q8 P1 是否带 `Learn`(#23)/候选注音。

## 7. 备选：若维护者要求 Wayland 层命名

若上游认为 completer 边界也应走 Wayland 协议，则最小形状是「把本文 §2 的 6 个方法拟成
`xx_ime_completer_unstable_v1` / `wp_input_method_completer_unstable_v1`（**名字与是否允许进
wayland-protocols 均待上游定**）」，由 stevia 作为 relay。本草案**不提供**该 XML：因为
（a）completer 是 IM 客户端内部的后端边界，Wayland 侧无第二个消费者；（b）「引擎独立成 IM 客户端」
这条更彻底的路已有 `zwp_input_method_v2` + phoc relay（+ `#77` popup），无需新协议。
